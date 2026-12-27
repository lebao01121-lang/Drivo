import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  UnauthorizedException,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import {
  BookingStatus,
  PaymentChannel,
  PaymentIntentStatus,
  PaymentStep,
} from '../../common/domain.enums';
import { BookingsService } from '../bookings/bookings.service';
import { LedgerService } from '../ledger/ledger.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { BookingEventsGateway } from './booking-events.gateway';
import { HmacVerifierService, PspIpnSignablePayload } from './hmac-verifier.service';

export interface PaymentIntentRecord {
  intentId: string;
  bookingId: string;
  paymentStep: PaymentStep;
  channel: PaymentChannel;
  amountVnd: number;
  status: PaymentIntentStatus;
  pspTransactionId: string | null;
  vietQrPayload: string;
  returnDeepLink: string;
  expiresAt: string;
}

@Injectable()
export class PaymentsService {
  private readonly intents = new Map<string, PaymentIntentRecord>();
  private readonly processedIpnTxIds = new Map<
    string,
    { bookingId: string; bookingStatus: BookingStatus; ledgerJournalId: string | null }
  >();

  constructor(
    private readonly bookingsService: BookingsService,
    private readonly ledgerService: LedgerService,
    private readonly systemConfigService: SystemConfigService,
    private readonly hmacVerifier: HmacVerifierService,
    private readonly eventsGateway: BookingEventsGateway,
  ) {}

  createPaymentIntent(input: {
    bookingId: string;
    paymentStep: PaymentStep;
    channel?: PaymentChannel;
  }): PaymentIntentRecord {
    const booking = this.bookingsService.getBookingById(input.bookingId);
    const channel = input.channel ?? PaymentChannel.VIETQR;

    let amountVnd: number;
    if (input.paymentStep === PaymentStep.FULL_100_SHORT_NOTICE) {
      amountVnd = booking.totalCustomerVnd + booking.securityDepositVnd;
    } else if (input.paymentStep === PaymentStep.BOOKING_DEPOSIT_30) {
      amountVnd = booking.isShortNoticeFullPayment
        ? booking.totalCustomerVnd + booking.securityDepositVnd
        : booking.bookingDeposit30Vnd;
    } else if (input.paymentStep === PaymentStep.FINAL_70_AND_DEPOSIT) {
      const remainingRental = Math.max(0, booking.totalCustomerVnd - booking.paidRentalVnd);
      const remainingDeposit = Math.max(0, booking.securityDepositVnd - booking.paidDepositVnd);
      amountVnd = remainingRental + remainingDeposit;
    } else {
      throw new BadRequestException({
        code: 'UNSUPPORTED_PAYMENT_STEP',
        message: `Unsupported paymentStep: ${String(input.paymentStep)}`,
      });
    }

    const holdMinutes = this.systemConfigService.getInteger('ttl.booking_hold_minutes');
    const intentId = randomUUID();
    const vietQrPayload = this.buildVietQrPayload(intentId, booking.id, amountVnd);

    const record: PaymentIntentRecord = {
      intentId,
      bookingId: booking.id,
      paymentStep: input.paymentStep,
      channel,
      amountVnd,
      status: PaymentIntentStatus.PENDING_IPN,
      pspTransactionId: null,
      vietQrPayload,
      returnDeepLink: `drivo://payment/return?orderId=${booking.id}&intentId=${intentId}`,
      expiresAt: new Date(Date.now() + holdMinutes * 60 * 1000).toISOString(),
    };

    this.intents.set(intentId, record);
    return record;
  }

  handlePspIpn(payload: PspIpnSignablePayload, signatureHeader: string | undefined) {
    if (!this.hmacVerifier.verify(payload, signatureHeader)) {
      throw new UnauthorizedException({
        code: 'INVALID_PSP_SIGNATURE',
        message: 'PSP IPN HMAC-SHA256 signature verification failed.',
      });
    }

    const existing = this.processedIpnTxIds.get(payload.pspTransactionId);
    if (existing) {
      return {
        accepted: true,
        duplicate: true,
        bookingId: existing.bookingId,
        bookingStatus: existing.bookingStatus,
        ledgerJournalId: existing.ledgerJournalId,
      };
    }

    const intent = this.intents.get(payload.intentId);
    if (!intent) {
      throw new NotFoundException({
        code: 'PAYMENT_INTENT_NOT_FOUND',
        message: `Payment intent ${payload.intentId} not found.`,
      });
    }
    if (intent.bookingId !== payload.bookingId || intent.amountVnd !== payload.amountVnd) {
      throw new BadRequestException({
        code: 'IPN_AMOUNT_OR_BOOKING_MISMATCH',
        message: 'IPN payload bookingId or amountVnd does not match payment intent.',
      });
    }

    const booking = this.bookingsService.getBookingById(payload.bookingId);

    if (payload.status === 'FAILED') {
      intent.status = PaymentIntentStatus.FAILED;
      intent.pspTransactionId = payload.pspTransactionId;
      this.processedIpnTxIds.set(payload.pspTransactionId, {
        bookingId: booking.id,
        bookingStatus: booking.status,
        ledgerJournalId: null,
      });
      return {
        accepted: true,
        duplicate: false,
        bookingId: booking.id,
        bookingStatus: booking.status,
        ledgerJournalId: null,
      };
    }

    intent.status = PaymentIntentStatus.SUCCEEDED;
    intent.pspTransactionId = payload.pspTransactionId;

    // Split integer VND payment across rental, renter platform fee, insurance, and security deposit
    let depositPortion = 0;
    let rentalTotalPortion = payload.amountVnd;
    if (
      intent.paymentStep === PaymentStep.FINAL_70_AND_DEPOSIT ||
      intent.paymentStep === PaymentStep.FULL_100_SHORT_NOTICE ||
      (intent.paymentStep === PaymentStep.BOOKING_DEPOSIT_30 && booking.isShortNoticeFullPayment)
    ) {
      depositPortion = Math.min(
        Math.max(0, booking.securityDepositVnd - booking.paidDepositVnd),
        payload.amountVnd,
      );
      rentalTotalPortion = payload.amountVnd - depositPortion;
    }

    // Proportional allocation of rentalTotalPortion across Owner Pending Earnings, Renter Fee, Insurance
    const totalCustomer = Math.max(1, booking.totalCustomerVnd);
    const feePortion = Math.round((rentalTotalPortion * booking.renterServiceFeeVnd) / totalCustomer);
    const insurancePortion = Math.round(
      (rentalTotalPortion * booking.insuranceFeeVnd) / totalCustomer,
    );
    const ownerRentalPortion = Math.max(0, rentalTotalPortion - feePortion - insurancePortion);

    const journal = this.ledgerService.recordPspCustomerPayment({
      pspTransactionId: payload.pspTransactionId,
      bookingId: booking.id,
      ownerId: booking.ownerId,
      rentalPortionVnd: ownerRentalPortion,
      renterFeePortionVnd: feePortion,
      insurancePortionVnd: insurancePortion,
      securityDepositPortionVnd: depositPortion,
    });

    booking.paidRentalVnd += rentalTotalPortion;
    booking.paidDepositVnd += depositPortion;

    const ipnCtx = {
      verifiedByPspIpn: true,
      pspTransactionId: payload.pspTransactionId,
      actorType: 'PSP_IPN_WEBHOOK',
      reason: `Verified HMAC-SHA256 IPN (${payload.pspTransactionId}) for ${intent.paymentStep}`,
    };

    if (booking.status === BookingStatus.PENDING_PAYMENT) {
      if (booking.instantBook) {
        this.bookingsService.transitionStatus(booking.id, BookingStatus.CONFIRMED, ipnCtx);
        if (
          booking.paidRentalVnd >= booking.totalCustomerVnd &&
          booking.paidDepositVnd >= booking.securityDepositVnd
        ) {
          this.bookingsService.transitionStatus(
            booking.id,
            BookingStatus.READY_FOR_HANDOVER,
            ipnCtx,
          );
        }
      } else {
        this.bookingsService.transitionStatus(booking.id, BookingStatus.PENDING_APPROVAL, ipnCtx);
      }
    } else if (
      booking.status === BookingStatus.CONFIRMED ||
      booking.status === BookingStatus.AWAITING_FINAL_PAYMENT
    ) {
      if (
        booking.paidRentalVnd >= booking.totalCustomerVnd &&
        booking.paidDepositVnd >= booking.securityDepositVnd
      ) {
        this.bookingsService.transitionStatus(
          booking.id,
          BookingStatus.READY_FOR_HANDOVER,
          ipnCtx,
        );
      }
    }

    this.processedIpnTxIds.set(payload.pspTransactionId, {
      bookingId: booking.id,
      bookingStatus: booking.status,
      ledgerJournalId: journal.id,
    });

    this.eventsGateway.emitBookingStatusChanged({
      bookingId: booking.id,
      status: booking.status,
      pspTransactionId: payload.pspTransactionId,
      ledgerJournalId: journal.id,
    });

    return {
      accepted: true,
      duplicate: false,
      bookingId: booking.id,
      bookingStatus: booking.status,
      ledgerJournalId: journal.id,
    };
  }

  triggerSandboxIpn(input: {
    intentId: string;
    bookingId: string;
    amountVnd: number;
    status?: 'SUCCEEDED' | 'FAILED';
  }) {
    const isProd = process.env.NODE_ENV === 'production';
    const sandboxDisabled = process.env.ENABLE_SANDBOX_IPN === 'false';
    if (isProd || sandboxDisabled) {
      throw new ForbiddenException({
        code: 'SANDBOX_IPN_DISABLED',
        message: 'Sandbox IPN trigger is strictly disabled outside development/sandbox environments.',
      });
    }

    const payload: PspIpnSignablePayload = {
      pspTransactionId: `psp_sbx_${randomUUID().slice(0, 12)}`,
      intentId: input.intentId,
      bookingId: input.bookingId,
      amountVnd: Math.round(input.amountVnd),
      status: input.status ?? 'SUCCEEDED',
      paidAt: new Date().toISOString(),
    };

    const signature = this.hmacVerifier.sign(payload);
    return this.handlePspIpn(payload, signature);
  }

  private buildVietQrPayload(intentId: string, bookingId: string, amountVnd: number): string {
    // EMVCo / VietQR deterministic payload for sandbox QR rendering via qr_flutter
    return `00020101021238570010A000000727012700069704360113DRIVO_TGTT_010208QRIBFTTA5303704540${amountVnd}5802VN62200816DRIVO-${bookingId.slice(0, 8)}-${intentId.slice(0, 4)}6304`;
  }
}
