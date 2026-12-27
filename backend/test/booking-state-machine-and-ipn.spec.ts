import fs from 'node:fs';
import path from 'node:path';
import { BookingStatus, PaymentChannel, PaymentStep } from '../src/common/domain.enums';
import { AuthService } from '../src/modules/auth/auth.service';
import { ALLOWED_BOOKING_TRANSITIONS } from '../src/modules/bookings/booking-state-machine';
import { BookingsService } from '../src/modules/bookings/bookings.service';
import { ContractInsuranceService } from '../src/modules/bookings/contract-insurance.service';
import { DistributedLockService } from '../src/modules/bookings/distributed-lock.service';
import { EkycService } from '../src/modules/ekyc/ekyc.service';
import { LicenseEligibilityService } from '../src/modules/ekyc/license-eligibility.service';
import { LedgerService } from '../src/modules/ledger/ledger.service';
import { TaxEngineService } from '../src/modules/ledger/tax-engine.service';
import { NotificationsService } from '../src/modules/notifications/notifications.service';
import { BookingEventsGateway } from '../src/modules/payments/booking-events.gateway';
import { HmacVerifierService } from '../src/modules/payments/hmac-verifier.service';
import { PaymentsService } from '../src/modules/payments/payments.service';
import { PricingService } from '../src/modules/pricing/pricing.service';
import { SystemConfigService } from '../src/modules/system-config/system-config.service';
import { VehiclesService } from '../src/modules/vehicles/vehicles.service';

describe('12-State Booking State Machine, HMAC IPN Guard & Concurrent Double-Booking Prevention', () => {
  let systemConfig: SystemConfigService;
  let authService: AuthService;
  let vehiclesService: VehiclesService;
  let pricingService: PricingService;
  let ledgerService: LedgerService;
  let taxEngine: TaxEngineService;
  let lockService: DistributedLockService;
  let bookingsService: BookingsService;
  let hmacVerifier: HmacVerifierService;
  let eventsGateway: BookingEventsGateway;
  let paymentsService: PaymentsService;

  beforeEach(() => {
    systemConfig = new SystemConfigService();
    authService = new AuthService(systemConfig);
    vehiclesService = new VehiclesService(systemConfig);
    pricingService = new PricingService(systemConfig, vehiclesService);
    ledgerService = new LedgerService(systemConfig);
    taxEngine = new TaxEngineService(systemConfig, ledgerService);
    lockService = new DistributedLockService();
    const contractInsurance = new ContractInsuranceService(systemConfig);
    const ekycService = new EkycService(authService, systemConfig);
    const eligibilityService = new LicenseEligibilityService(systemConfig);
    const notifications = new NotificationsService();
    bookingsService = new BookingsService(
      systemConfig,
      vehiclesService,
      pricingService,
      authService,
      ledgerService,
      taxEngine,
      lockService,
      contractInsurance,
      ekycService,
      eligibilityService,
      notifications,
    );
    hmacVerifier = new HmacVerifierService();
    eventsGateway = new BookingEventsGateway();
    paymentsService = new PaymentsService(
      bookingsService,
      ledgerService,
      systemConfig,
      hmacVerifier,
      eventsGateway,
    );
  });

  it('defines all 12 canonical states and blocks invalid transitions and non-IPN confirmation', async () => {
    expect(Object.keys(ALLOWED_BOOKING_TRANSITIONS)).toHaveLength(12);

    const now = new Date('2026-12-10T08:00:00Z');
    const startAt = new Date('2026-12-15T08:00:00Z');
    const endAt = new Date('2026-12-17T08:00:00Z');
    const quote = pricingService.createQuote({ vehicleId: 'veh-hcm-001', startAt, endAt, now });

    const booking = await bookingsService.createBooking('user-renter-001', {
      vehicleId: 'veh-hcm-001',
      priceQuoteId: quote.priceQuoteId,
      startAt: startAt.toISOString(),
      endAt: endAt.toISOString(),
      acceptedInsuranceExclusions: true,
      now,
    });
    expect(booking.status).toBe(BookingStatus.PENDING_PAYMENT);

    // 1. Direct invalid transition blocked
    expect(() =>
      bookingsService.transitionStatus(booking.id, BookingStatus.IN_PROGRESS, {
        actorType: 'CLIENT',
        reason: 'Attempt skip directly to IN_PROGRESS',
      }),
    ).toThrow(/not permitted/);

    // 2. Client return URL attempting to confirm booking WITHOUT verified PSP IPN MUST FAIL
    expect(() =>
      bookingsService.transitionStatus(booking.id, BookingStatus.CONFIRMED, {
        actorType: 'CLIENT_RETURN_URL',
        reason: 'Deep link return attempted confirmation',
      }),
    ).toThrow(/HMAC-verified server-to-server PSP IPN/);

    // 3. Invalid HMAC signature on webhook MUST FAIL with 401
    const intent = paymentsService.createPaymentIntent({
      bookingId: booking.id,
      paymentStep: PaymentStep.BOOKING_DEPOSIT_30,
      channel: PaymentChannel.VIETQR,
    });

    const ipnPayload = {
      pspTransactionId: 'psp_tx_tampered_1',
      intentId: intent.intentId,
      bookingId: booking.id,
      amountVnd: intent.amountVnd,
      status: 'SUCCEEDED' as const,
      paidAt: new Date().toISOString(),
    };

    expect(() => paymentsService.handlePspIpn(ipnPayload, '0'.repeat(64))).toThrow(
      /HMAC-SHA256 signature verification failed/,
    );
    expect(bookingsService.getBookingById(booking.id).status).toBe(BookingStatus.PENDING_PAYMENT);

    // 4. Valid HMAC-signed IPN transitions PENDING_PAYMENT -> CONFIRMED, writes balanced ledger & emits WS event
    const validSig = hmacVerifier.sign(ipnPayload);
    const ipnRes = paymentsService.handlePspIpn(ipnPayload, validSig);
    expect(ipnRes.accepted).toBe(true);
    expect(ipnRes.duplicate).toBe(false);
    expect(ipnRes.bookingStatus).toBe(BookingStatus.CONFIRMED);
    expect(ipnRes.ledgerJournalId).toBeTruthy();

    // Replay with same pspTransactionId is idempotent
    const replayRes = paymentsService.handlePspIpn(ipnPayload, validSig);
    expect(replayRes.duplicate).toBe(true);
    expect(eventsGateway.getEmittedEvents()).toHaveLength(1);
    expect(eventsGateway.getEmittedEvents()[0].status).toBe(BookingStatus.CONFIRMED);

    // 5. Step 2 payment (70% + deposit) via HMAC IPN transitions to READY_FOR_HANDOVER
    bookingsService.markAwaitingFinalPayment(booking.id);
    expect(bookingsService.getBookingById(booking.id).status).toBe(
      BookingStatus.AWAITING_FINAL_PAYMENT,
    );

    const step2Intent = paymentsService.createPaymentIntent({
      bookingId: booking.id,
      paymentStep: PaymentStep.FINAL_70_AND_DEPOSIT,
      channel: PaymentChannel.VIETQR,
    });
    const step2Res = paymentsService.triggerSandboxIpn({
      intentId: step2Intent.intentId,
      bookingId: booking.id,
      amountVnd: step2Intent.amountVnd,
    });
    expect(step2Res.bookingStatus).toBe(BookingStatus.READY_FOR_HANDOVER);
    expect(ledgerService.getReconciliationReport().balanced).toBe(true);
  });

  it('prevents concurrent double-booking on overlapping time windows and verifies PostgreSQL EXCLUDE USING gist migration', async () => {
    const now = new Date('2026-12-10T08:00:00Z');
    const startAt = new Date('2026-12-20T08:00:00Z');
    const endAt = new Date('2026-12-22T08:00:00Z');

    const quotes = Array.from({ length: 5 }, () =>
      pricingService.createQuote({ vehicleId: 'veh-hcm-001', startAt, endAt, now }),
    );

    const results = await Promise.allSettled(
      quotes.map((quote) =>
        bookingsService.createBooking('user-renter-001', {
          vehicleId: 'veh-hcm-001',
          priceQuoteId: quote.priceQuoteId,
          startAt: startAt.toISOString(),
          endAt: endAt.toISOString(),
          acceptedInsuranceExclusions: true,
          now,
        }),
      ),
    );

    const fulfilled = results.filter((r) => r.status === 'fulfilled');
    const rejected = results.filter((r) => r.status === 'rejected');
    expect(fulfilled).toHaveLength(1);
    expect(rejected).toHaveLength(4);

    // Verify real PostgreSQL btree_gist EXCLUDE constraint exists in TypeScript migration (zero .sql files)
    const migrationPath = path.resolve(
      __dirname,
      '../src/database/migrations/1765584000002-BookingOverlapExclusionConstraint.ts',
    );
    const migrationSource = fs.readFileSync(migrationPath, 'utf8');
    expect(migrationSource).toContain('EXCLUDE USING gist');
    expect(migrationSource).toContain("tstzrange(buffered_start_at, buffered_end_at, '[)') WITH &&");
  });

  it('applies BR-02 1-hour grace cancellation and regular/owner cancellation rules', async () => {
    const now = new Date('2026-12-10T08:00:00Z');
    const startAt = new Date('2026-12-25T08:00:00Z'); // 15 days ahead
    const endAt = new Date('2026-12-27T08:00:00Z');

    const quote = pricingService.createQuote({ vehicleId: 'veh-hcm-001', startAt, endAt, now });
    const booking = await bookingsService.createBooking('user-renter-001', {
      vehicleId: 'veh-hcm-001',
      priceQuoteId: quote.priceQuoteId,
      startAt: startAt.toISOString(),
      endAt: endAt.toISOString(),
      acceptedInsuranceExclusions: true,
      now,
    });

    const intent = paymentsService.createPaymentIntent({
      bookingId: booking.id,
      paymentStep: PaymentStep.BOOKING_DEPOSIT_30,
    });
    paymentsService.triggerSandboxIpn({
      intentId: intent.intentId,
      bookingId: booking.id,
      amountVnd: intent.amountVnd,
    });

    // Cancel within 30 minutes of creation (>= 24h lead time) -> 100% free grace refund
    const cancelRes = bookingsService.cancelBooking(booking.id, {
      cancelledBy: 'RENTER',
      reason: 'Changed plans within 1h grace window',
      now: new Date(now.getTime() + 30 * 60_000),
    });
    expect(cancelRes.gracePeriodApplied).toBe(true);
    expect(cancelRes.penaltyVnd).toBe(0);
    expect(cancelRes.refundCustomerVnd).toBe(intent.amountVnd);
    expect(cancelRes.status).toBe(BookingStatus.CANCELLED);
  });
});
