import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  UnauthorizedException,
} from '@nestjs/common';
import { createHmac, randomUUID, timingSafeEqual } from 'node:crypto';
import { LedgerAccountCode, VehicleSegment } from '../../common/domain.enums';
import { BookingsService } from '../bookings/bookings.service';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import { LedgerService } from '../ledger/ledger.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { TrustScoreService } from '../trust-score/trust-score.service';
import { VehiclesService } from '../vehicles/vehicles.service';

export type PreauthStatus =
  | 'HOSTED_PENDING'
  | 'AUTHORIZED_HOLD'
  | 'CAPTURED'
  | 'VOIDED_RELEASED'
  | 'EXPIRY_WARNING';

export interface PreauthSessionRecord {
  preauthId: string;
  bookingId: string;
  userId: string;
  holdAmountVnd: number;
  capturedAmountVnd: number;
  status: PreauthStatus;
  hosted3ds2Url: string;
  cardTokenRef: string | null;
  maxHoldDays: number;
  expiresAt: string;
  createdAt: string;
}

export interface MitConsentRecord {
  mitConsentId: string;
  userId: string;
  cardTokenRef: string;
  scope: string;
  signatureProof: string;
  consentedAt: string;
}

export interface PreauthIpnPayload {
  pspTransactionId: string;
  preauthId: string;
  bookingId: string;
  amountVnd: number;
  event: 'AUTHORIZED' | 'CAPTURED' | 'VOIDED' | 'FAILED';
  cardTokenRef?: string;
  occurredAt: string;
}

const PCI_FORBIDDEN_FIELDS = ['cardNumber', 'pan', 'cvv', 'cvc', 'expiryMonth', 'expiryYear'];

@Injectable()
export class PaymentGuaranteeService {
  private readonly preauths = new Map<string, PreauthSessionRecord>();
  private readonly mitConsents = new Map<string, MitConsentRecord>();
  private readonly processedPreauthIpnTx = new Map<
    string,
    { preauthId: string; status: PreauthStatus; ledgerJournalId: string | null }
  >();

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly trustScoreService: TrustScoreService,
    private readonly vehiclesService: VehiclesService,
    private readonly bookingsService: BookingsService,
    private readonly ledgerService: LedgerService,
  ) {}

  assertPciSaqACompliance(rawPayload: Record<string, unknown>): void {
    for (const forbidden of PCI_FORBIDDEN_FIELDS) {
      if (rawPayload[forbidden] !== undefined && rawPayload[forbidden] !== null) {
        throw new BadRequestException({
          code: 'PCI_DSS_SAQ_A_VIOLATION',
          message: `Raw payment card field "${forbidden}" is strictly forbidden on Drivo servers. Use Hosted 3DS2 PSP session tokenization.`,
        });
      }
    }
  }

  getGuaranteeOptions(userId: string, vehicleId: string, rentalDays: number) {
    const vehicle = this.vehiclesService.getVehicleById(vehicleId);
    const maxHoldDays = this.systemConfigService.getInteger('preauth.max_hold_days');
    const preauthMin = this.systemConfigService.getInteger('preauth.min_hold_vnd');
    const preauthMax = this.systemConfigService.getInteger('preauth.max_hold_vnd');

    const baseDeposit =
      vehicle.segment === VehicleSegment.LUXURY
        ? this.systemConfigService.getInteger('pricing.deposit.luxury_vnd')
        : this.systemConfigService.getInteger('pricing.deposit.standard_vnd');

    const zeroDepositEval = this.trustScoreService.evaluateZeroDepositEligibility({
      userId,
      vehicleHasActiveGps: vehicle.hasActiveGps,
      ownerAllowZeroDepositOptIn: vehicle.allowZeroDepositOptIn,
    });

    // Platform floor adjusted by Trust Score (if LIVE_MODE), then owner custom deposit can ONLY tighten!
    const platformDeposit = zeroDepositEval.eligible
      ? 0
      : Math.round(baseDeposit * zeroDepositEval.profile.depositFactor);
    const bankDepositVnd = vehicle.customMinDepositVnd
      ? Math.max(platformDeposit, vehicle.customMinDepositVnd)
      : platformDeposit;

    const rawPreauth =
      vehicle.segment === VehicleSegment.LUXURY
        ? preauthMax
        : Math.max(preauthMin, Math.min(preauthMax, Math.round(preauthMax * zeroDepositEval.profile.depositFactor)));
    const preauthSupported =
      this.featureFlagsService.isEnabled('flag_v15_preauth_card') && rentalDays <= maxHoldDays;

    return {
      vehicleId,
      trustTier: zeroDepositEval.profile.tier,
      trustScoreMode: zeroDepositEval.profile.mode,
      bankDepositVnd,
      preauthSupported,
      preauthHoldAmountVnd: zeroDepositEval.eligible ? 0 : rawPreauth,
      preauthMaxHoldDays: maxHoldDays,
      zeroDepositEligible: zeroDepositEval.eligible,
      zeroDepositBlockReasons: zeroDepositEval.blockReasons,
      fineHoldNote:
        'Phong tỏa thẻ tín dụng có thời hạn tối đa 7 ngày và KHÔNG dùng để chờ phạt nguội 30 ngày.',
    };
  }

  createPreauthSession(
    userId: string,
    rawBody: Record<string, unknown> & {
      bookingId: string;
      holdAmountVnd: number;
      purpose: 'TRIP_SECURITY_HOLD' | 'TRAFFIC_FINE_30D';
    },
  ): PreauthSessionRecord {
    this.assertPciSaqACompliance(rawBody);

    if (!this.featureFlagsService.isEnabled('flag_v15_preauth_card')) {
      throw new ForbiddenException({
        code: 'PREAUTH_FLAG_DISABLED',
        message: 'Card Pre-authorization is currently disabled by feature flag.',
      });
    }

    if (rawBody.purpose === 'TRAFFIC_FINE_30D') {
      throw new BadRequestException({
        code: 'PREAUTH_FORBIDDEN_FOR_30D_TRAFFIC_FINE',
        message:
          'Credit card pre-authorization (<= 7 days hold) is strictly prohibited for 30-day traffic fine holds (BR-11).',
      });
    }

    const booking = this.bookingsService.getBookingById(rawBody.bookingId);
    const minHold = this.systemConfigService.getInteger('preauth.min_hold_vnd');
    const maxHold = this.systemConfigService.getInteger('preauth.max_hold_vnd');
    const maxHoldDays = this.systemConfigService.getInteger('preauth.max_hold_days');

    const holdAmount = Math.round(rawBody.holdAmountVnd);
    if (holdAmount < minHold || holdAmount > maxHold) {
      throw new BadRequestException({
        code: 'PREAUTH_AMOUNT_OUT_OF_RANGE',
        message: `Pre-auth hold must be within [${minHold}, ${maxHold}] VND.`,
      });
    }

    if (booking.rentalDays > maxHoldDays) {
      throw new BadRequestException({
        code: 'PREAUTH_EXCEEDS_7_DAY_LIMIT',
        message: `Pre-auth hold supports trips up to ${maxHoldDays} days only; use TGTT bank deposit for longer trips.`,
      });
    }

    const preauthId = randomUUID();
    const now = Date.now();
    const record: PreauthSessionRecord = {
      preauthId,
      bookingId: booking.id,
      userId,
      holdAmountVnd: holdAmount,
      capturedAmountVnd: 0,
      status: 'HOSTED_PENDING',
      hosted3ds2Url: `https://psp-sandbox.drivo.vn/hosted-3ds2/preauth/${preauthId}?return=drivo://payment/return?preauthId=${preauthId}`,
      cardTokenRef: null,
      maxHoldDays,
      expiresAt: new Date(now + maxHoldDays * 24 * 3600 * 1000).toISOString(),
      createdAt: new Date(now).toISOString(),
    };
    this.preauths.set(preauthId, record);
    return record;
  }

  listPreauthSessions(): PreauthSessionRecord[] {
    return Array.from(this.preauths.values());
  }

  getPreauth(preauthId: string, now: Date = new Date()): PreauthSessionRecord {
    const rec = this.preauths.get(preauthId);
    if (!rec) {
      throw new NotFoundException({
        code: 'PREAUTH_NOT_FOUND',
        message: `Pre-auth ${preauthId} not found.`,
      });
    }
    const warnHours = this.systemConfigService.getInteger('preauth.expiry_warning_hours_before');
    if (
      rec.status === 'AUTHORIZED_HOLD' &&
      new Date(rec.expiresAt).getTime() - now.getTime() <= warnHours * 3600 * 1000
    ) {
      rec.status = 'EXPIRY_WARNING';
    }
    return rec;
  }

  signPreauthIpn(payload: PreauthIpnPayload): string {
    const key = process.env.PSP_WEBHOOK_HMAC_KEY ?? 'local_dev_psp_hmac_placeholder_change_me';
    const canonical = [
      payload.pspTransactionId,
      payload.preauthId,
      payload.bookingId,
      String(payload.amountVnd),
      payload.event,
      payload.occurredAt,
    ].join('|');
    return createHmac('sha256', key).update(canonical).digest('hex');
  }

  verifyPreauthIpnSignature(payload: PreauthIpnPayload, sig?: string): boolean {
    if (!sig || !/^[a-f0-9]{64}$/i.test(sig.trim())) {
      return false;
    }
    const expected = Buffer.from(this.signPreauthIpn(payload), 'hex');
    const actual = Buffer.from(sig.trim().toLowerCase(), 'hex');
    return expected.length === actual.length && timingSafeEqual(expected, actual);
  }

  handlePreauthIpn(payload: PreauthIpnPayload, signature?: string) {
    if (!this.verifyPreauthIpnSignature(payload, signature)) {
      throw new UnauthorizedException({
        code: 'INVALID_PSP_SIGNATURE',
        message: 'Pre-auth IPN HMAC-SHA256 signature verification failed.',
      });
    }

    const dup = this.processedPreauthIpnTx.get(payload.pspTransactionId);
    if (dup) {
      return {
        accepted: true,
        duplicate: true,
        preauthId: dup.preauthId,
        status: dup.status,
        ledgerJournalId: dup.ledgerJournalId,
      };
    }

    const rec = this.getPreauth(payload.preauthId);
    let ledgerJournalId: string | null = null;

    if (payload.event === 'AUTHORIZED') {
      rec.status = 'AUTHORIZED_HOLD';
      rec.cardTokenRef = payload.cardTokenRef ?? `tok_card_${rec.preauthId.slice(0, 8)}`;
    } else if (payload.event === 'CAPTURED') {
      rec.status = 'CAPTURED';
      rec.capturedAmountVnd = Math.round(payload.amountVnd);
      const journal = this.ledgerService.postJournal({
        referenceType: 'PREAUTH_CAPTURE_IPN',
        referenceId: rec.bookingId,
        idempotencyKey: `preauth_ipn:${payload.pspTransactionId}`,
        description: `Pre-auth capture via PSP IPN (${payload.pspTransactionId})`,
        entries: [
          {
            accountCode: LedgerAccountCode.PSP_CLEARING_ACCOUNT,
            debitVnd: rec.capturedAmountVnd,
            creditVnd: 0,
            memo: 'Thu tiền từ lệnh capture phong tỏa thẻ tại TGTT',
          },
          {
            accountCode: LedgerAccountCode.RENTER_SECURITY_DEPOSIT_LIABILITY,
            debitVnd: 0,
            creditVnd: rec.capturedAmountVnd,
            memo: 'Ghi có nghĩa vụ bồi hoàn / phụ phí từ Pre-auth capture',
          },
        ],
      });
      ledgerJournalId = journal.id;
    } else if (payload.event === 'VOIDED') {
      rec.status = 'VOIDED_RELEASED';
    }

    this.processedPreauthIpnTx.set(payload.pspTransactionId, {
      preauthId: rec.preauthId,
      status: rec.status,
      ledgerJournalId,
    });

    return {
      accepted: true,
      duplicate: false,
      preauthId: rec.preauthId,
      status: rec.status,
      ledgerJournalId,
    };
  }

  captureHold(
    preauthId: string,
    input: { captureAmountVnd: number; reason: string; purpose?: string },
  ) {
    if (input.purpose === 'TRAFFIC_FINE_30D') {
      throw new BadRequestException({
        code: 'PREAUTH_FORBIDDEN_FOR_30D_TRAFFIC_FINE',
        message: 'Pre-auth hold cannot be used to settle 30-day traffic fines.',
      });
    }
    const rec = this.getPreauth(preauthId);
    if (rec.status !== 'AUTHORIZED_HOLD' && rec.status !== 'EXPIRY_WARNING') {
      throw new BadRequestException({
        code: 'PREAUTH_NOT_CAPTURABLE',
        message: `Pre-auth in status ${rec.status} cannot be captured.`,
      });
    }
    const amount = Math.round(input.captureAmountVnd);
    if (amount <= 0 || amount > rec.holdAmountVnd) {
      throw new BadRequestException({
        code: 'PREAUTH_CAPTURE_EXCEEDS_HOLD',
        message: `Capture amount ${amount} must be between 1 and ${rec.holdAmountVnd} VND.`,
      });
    }

    const payload: PreauthIpnPayload = {
      pspTransactionId: `preauth_cap_${randomUUID().slice(0, 12)}`,
      preauthId: rec.preauthId,
      bookingId: rec.bookingId,
      amountVnd: amount,
      event: 'CAPTURED',
      occurredAt: new Date().toISOString(),
    };
    this.handlePreauthIpn(payload, this.signPreauthIpn(payload));
    return this.getPreauth(preauthId);
  }

  voidHold(preauthId: string) {
    const rec = this.getPreauth(preauthId);
    rec.status = 'VOIDED_RELEASED';
    return rec;
  }

  createMitConsent(
    userId: string,
    input: { cardTokenRef: string; scope: string; signatureProof: string },
  ): MitConsentRecord {
    if (!input.cardTokenRef?.trim() || !input.signatureProof || input.signatureProof.trim().length < 6) {
      throw new BadRequestException({
        code: 'INVALID_MIT_CONSENT',
        message: 'Explicit tokenized card reference and consent signature proof are mandatory.',
      });
    }
    const record: MitConsentRecord = {
      mitConsentId: randomUUID(),
      userId,
      cardTokenRef: input.cardTokenRef.trim(),
      scope: input.scope.trim(),
      signatureProof: input.signatureProof.trim(),
      consentedAt: new Date().toISOString(),
    };
    this.mitConsents.set(record.mitConsentId, record);
    return record;
  }

  executeMitCharge(
    userId: string,
    input: { bookingId: string; mitConsentId?: string; amountVnd: number; reason: string },
  ) {
    if (!input.mitConsentId) {
      throw new ForbiddenException({
        code: 'MIT_CONSENT_REQUIRED',
        message: 'Merchant-Initiated Transaction (MIT) strictly requires a recorded mit_consent_id.',
      });
    }
    const consent = this.mitConsents.get(input.mitConsentId);
    if (!consent || consent.userId !== userId) {
      throw new ForbiddenException({
        code: 'INVALID_MIT_CONSENT',
        message: 'MIT consent not found or does not belong to this user.',
      });
    }

    const amount = Math.round(input.amountVnd);
    const chargeId = randomUUID();
    const journal = this.ledgerService.postJournal({
      referenceType: 'MIT_POST_TRIP_CHARGE',
      referenceId: input.bookingId,
      idempotencyKey: `mit_charge:${chargeId}`,
      description: `MIT charge (${input.reason}) authorized by ${consent.mitConsentId}`,
      entries: [
        {
          accountCode: LedgerAccountCode.PSP_CLEARING_ACCOUNT,
          debitVnd: amount,
          creditVnd: 0,
          memo: `Thu hộ MIT qua thẻ token ${consent.cardTokenRef}`,
        },
        {
          accountCode: LedgerAccountCode.RENTER_SECURITY_DEPOSIT_LIABILITY,
          debitVnd: 0,
          creditVnd: amount,
          memo: `Quyết toán phụ phí sau chuyến (${input.reason})`,
        },
      ],
    });

    return {
      chargeId,
      bookingId: input.bookingId,
      mitConsentId: consent.mitConsentId,
      amountVnd: amount,
      status: 'SUCCEEDED' as const,
      ledgerJournalId: journal.id,
    };
  }
}
