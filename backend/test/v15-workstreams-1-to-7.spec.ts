import { INestApplication } from '@nestjs/common';
import { WsAdapter } from '@nestjs/platform-ws';
import { Test } from '@nestjs/testing';
import { createHash } from 'node:crypto';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { BookingStatus, HandoverType, PaymentStep } from '../src/common/domain.enums';
import { BookingsService } from '../src/modules/bookings/bookings.service';
import { ContractInsuranceService } from '../src/modules/bookings/contract-insurance.service';
import { FeatureFlagsService } from '../src/modules/feature-flags/feature-flags.service';
import { AntiFraudService } from '../src/modules/growth/antifraud.service';
import { GrowthService } from '../src/modules/growth/growth.service';
import { PaymentGuaranteeService } from '../src/modules/guarantee/payment-guarantee.service';
import { HandoverService } from '../src/modules/handover/handover.service';
import { LedgerService } from '../src/modules/ledger/ledger.service';
import { PaymentsService } from '../src/modules/payments/payments.service';
import { PricingService } from '../src/modules/pricing/pricing.service';

describe('Phase 2 — V1.5 Workstreams 1–7 Comprehensive Verification', () => {
  let app: INestApplication;
  let pricingService: PricingService;
  let bookingsService: BookingsService;
  let contractInsurance: ContractInsuranceService;
  let paymentsService: PaymentsService;
  let handoverService: HandoverService;
  let guaranteeService: PaymentGuaranteeService;
  let ledgerService: LedgerService;
  let featureFlags: FeatureFlagsService;
  let antiFraud: AntiFraudService;
  let growthService: GrowthService;

  const sixteenPhotos = Array.from({ length: 16 }, (_, idx) => `v15-photo-${idx + 1}`);

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleRef.createNestApplication();
    app.setGlobalPrefix('v1');
    app.useWebSocketAdapter(new WsAdapter(app));
    await app.init();

    pricingService = moduleRef.get(PricingService);
    bookingsService = moduleRef.get(BookingsService);
    contractInsurance = moduleRef.get(ContractInsuranceService);
    paymentsService = moduleRef.get(PaymentsService);
    handoverService = moduleRef.get(HandoverService);
    guaranteeService = moduleRef.get(PaymentGuaranteeService);
    ledgerService = moduleRef.get(LedgerService);
    featureFlags = moduleRef.get(FeatureFlagsService);
    antiFraud = moduleRef.get(AntiFraudService);
    growthService = moduleRef.get(GrowthService);
  });

  afterAll(async () => {
    await app.close();
  });

  it('WS 1: PCI SAQ-A Pre-auth (<=7d, never 30d fine), HMAC Pre-auth IPN, MIT Consent, Trust Score SHADOW->LIVE & 4-condition Zero Deposit', async () => {
    // Trust Score starts in SHADOW_MODE and refuses LIVE_MODE when operatingDays < 90
    const shadowProfile = await request(app.getHttpServer())
      .get('/v1/trust-score/me')
      .set('x-user-id', 'user-renter-001')
      .expect(200);
    expect(shadowProfile.body.mode).toBe('SHADOW_MODE');
    expect(shadowProfile.body.tier).toBe('S');
    expect(shadowProfile.body.depositFactor).toBe(1.0);
    expect(shadowProfile.body.usesExternalCreditData).toBe(false);

    await request(app.getHttpServer())
      .put('/v1/admin/trust-score/mode')
      .send({ mode: 'LIVE_MODE', operatingDaysVerified: 60 })
      .expect(400);

    // Enable LIVE_MODE after >= 90 operating days
    await request(app.getHttpServer())
      .put('/v1/admin/trust-score/mode')
      .send({ mode: 'LIVE_MODE', operatingDaysVerified: 95 })
      .expect(200);

    // Zero-deposit eligible on veh-hcm-001 (LIVE_MODE + Tier S + GPS + owner opt-in)
    const optsEligible = await request(app.getHttpServer())
      .get('/v1/guarantees/options?vehicleId=veh-hcm-001&rentalDays=3')
      .set('x-user-id', 'user-renter-001')
      .expect(200);
    expect(optsEligible.body.zeroDepositEligible).toBe(true);
    expect(optsEligible.body.bankDepositVnd).toBe(0);

    // Vehicle without GPS (veh-hcm-003) cannot enable zero-deposit opt-in
    await request(app.getHttpServer())
      .put('/v1/vehicles/veh-hcm-003/deposit-policy')
      .set('x-user-id', 'user-owner-001')
      .send({ allowZeroDepositOptIn: true })
      .expect(400);

    // Owner cannot loosen deposit below platform floor
    await request(app.getHttpServer())
      .put('/v1/vehicles/veh-hcm-002/deposit-policy')
      .set('x-user-id', 'user-owner-001')
      .send({ allowZeroDepositOptIn: false, customMinDepositVnd: 1000000 })
      .expect(400);

    // Owner CAN tighten deposit policy
    await request(app.getHttpServer())
      .put('/v1/vehicles/veh-hcm-002/deposit-policy')
      .set('x-user-id', 'user-owner-001')
      .send({ allowZeroDepositOptIn: false, customMinDepositVnd: 12000000 })
      .expect(200);

    // Law 91/2025 Trust Score Human Review Appeal
    const appeal = await request(app.getHttpServer())
      .post('/v1/trust-score/appeals')
      .set('x-user-id', 'user-driver-002')
      .send({ reason: 'Requesting human review of trip history under Law 91/2025' })
      .expect(201);
    await request(app.getHttpServer())
      .post(`/v1/admin/trust-score/appeals/${appeal.body.appealId}/decide`)
      .send({ decision: 'APPROVED', note: 'Reviewed manually by Ops Lead' })
      .expect(200);
    await request(app.getHttpServer()).get('/v1/admin/trust-score/governance').expect(200);

    // Create 3-day booking for Pre-auth + MIT testing
    const now = new Date('2027-05-01T08:00:00Z');
    const startAt = new Date('2027-05-05T08:00:00Z');
    const endAt = new Date('2027-05-08T08:00:00Z');
    const quote = pricingService.createQuote({ vehicleId: 'veh-hcm-002', startAt, endAt, now });
    const booking = await bookingsService.createBooking('user-renter-001', {
      vehicleId: 'veh-hcm-002',
      priceQuoteId: quote.priceQuoteId,
      startAt: startAt.toISOString(),
      endAt: endAt.toISOString(),
      acceptedInsuranceExclusions: true,
      now,
    });

    // PCI DSS SAQ-A: reject raw PAN/CVV!
    await request(app.getHttpServer())
      .post('/v1/guarantees/preauth/sessions')
      .set('Idempotency-Key', '10000000-0000-4000-8000-000000000001')
      .send({
        bookingId: booking.id,
        holdAmountVnd: 5000000,
        purpose: 'TRIP_SECURITY_HOLD',
        cardNumber: '4111111111111111',
      })
      .expect(400);

    // Strictly forbid Pre-auth for 30-day traffic fine hold!
    await request(app.getHttpServer())
      .post('/v1/guarantees/preauth/sessions')
      .set('Idempotency-Key', '10000000-0000-4000-8000-000000000002')
      .send({
        bookingId: booking.id,
        holdAmountVnd: 5000000,
        purpose: 'TRAFFIC_FINE_30D',
      })
      .expect(400);

    // Valid Hosted 3DS2 Pre-auth session (5,000,000 VND, <= 7d)
    const preauth = await request(app.getHttpServer())
      .post('/v1/guarantees/preauth/sessions')
      .set('Idempotency-Key', '10000000-0000-4000-8000-000000000003')
      .send({
        bookingId: booking.id,
        holdAmountVnd: 5000000,
        purpose: 'TRIP_SECURITY_HOLD',
      })
      .expect(201);
    expect(preauth.body.status).toBe('HOSTED_PENDING');
    expect(preauth.body.maxHoldDays).toBe(7);

    // Pre-auth IPN rejects bad HMAC, accepts valid HMAC & is idempotent on replay
    const authIpnPayload = {
      pspTransactionId: 'psp_preauth_auth_001',
      preauthId: preauth.body.preauthId,
      bookingId: booking.id,
      amountVnd: 5000000,
      event: 'AUTHORIZED' as const,
      cardTokenRef: 'tok_visa_9988',
      occurredAt: new Date().toISOString(),
    };
    await request(app.getHttpServer())
      .post('/v1/webhooks/psp/preauth-ipn')
      .set('X-Drivo-Signature', 'a'.repeat(64))
      .send(authIpnPayload)
      .expect(401);

    const validSig = guaranteeService.signPreauthIpn(authIpnPayload);
    const authRes = await request(app.getHttpServer())
      .post('/v1/webhooks/psp/preauth-ipn')
      .set('X-Drivo-Signature', validSig)
      .send(authIpnPayload)
      .expect(200);
    expect(authRes.body.status).toBe('AUTHORIZED_HOLD');

    const replay = await request(app.getHttpServer())
      .post('/v1/webhooks/psp/preauth-ipn')
      .set('X-Drivo-Signature', validSig)
      .send(authIpnPayload)
      .expect(200);
    expect(replay.body.duplicate).toBe(true);

    // EXPIRY_WARNING check 12h before 7-day expiry
    const nearExpiry = new Date(new Date(preauth.body.expiresAt).getTime() - 12 * 3600 * 1000);
    expect(guaranteeService.getPreauth(preauth.body.preauthId, nearExpiry).status).toBe(
      'EXPIRY_WARNING',
    );

    // Capture 1,200,000 VND for verified damage (rejects TRAFFIC_FINE_30D purpose)
    await request(app.getHttpServer())
      .post(`/v1/guarantees/preauth/${preauth.body.preauthId}/capture`)
      .set('Idempotency-Key', '10000000-0000-4000-8000-000000000004')
      .send({ captureAmountVnd: 1200000, reason: 'Traffic fine', purpose: 'TRAFFIC_FINE_30D' })
      .expect(400);

    const captured = await request(app.getHttpServer())
      .post(`/v1/guarantees/preauth/${preauth.body.preauthId}/capture`)
      .set('Idempotency-Key', '10000000-0000-4000-8000-000000000005')
      .send({ captureAmountVnd: 1200000, reason: 'Verified bumper damage', purpose: 'DAMAGE_SURCHARGE' })
      .expect(200);
    expect(captured.body.status).toBe('CAPTURED');

    // Void flow on a second hold
    const preauth2 = await request(app.getHttpServer())
      .post('/v1/guarantees/preauth/sessions')
      .set('Idempotency-Key', '10000000-0000-4000-8000-000000000006')
      .send({ bookingId: booking.id, holdAmountVnd: 3000000, purpose: 'TRIP_SECURITY_HOLD' })
      .expect(201);
    const voided = await request(app.getHttpServer())
      .post(`/v1/guarantees/preauth/${preauth2.body.preauthId}/void`)
      .expect(200);
    expect(voided.body.status).toBe('VOIDED_RELEASED');

    // MIT Charge blocked without explicit mit_consent_id; succeeds with consent
    await request(app.getHttpServer())
      .post('/v1/guarantees/mit-charges')
      .set('Idempotency-Key', '10000000-0000-4000-8000-000000000007')
      .send({ bookingId: booking.id, amountVnd: 350000, reason: 'ETC tolls' })
      .expect(403);

    const mitConsent = await request(app.getHttpServer())
      .post('/v1/guarantees/mit-consents')
      .set('x-user-id', 'user-renter-001')
      .send({
        cardTokenRef: 'tok_visa_9988',
        scope: 'POST_TRIP_SURCHARGES',
        signatureProof: 'otp_signed_mit_001',
      })
      .expect(201);

    const mitCharge = await request(app.getHttpServer())
      .post('/v1/guarantees/mit-charges')
      .set('Idempotency-Key', '10000000-0000-4000-8000-000000000008')
      .set('x-user-id', 'user-renter-001')
      .send({
        bookingId: booking.id,
        mitConsentId: mitConsent.body.mitConsentId,
        amountVnd: 350000,
        reason: 'ETC tolls VETC',
      })
      .expect(201);
    expect(mitCharge.body.status).toBe('SUCCEEDED');
    expect(ledgerService.getReconciliationReport().balanced).toBe(true);
  });

  it('WS 2 & 3: Multi-City SGN/HAN, EV Filters, Web eKYC Handoff, Voucher CM2 Guard, Anti-Fraud Graph, Referral Clawback & Fleet Mini-SaaS RBAC/DPA/P&L', async () => {
    // Cities + Hanoi EV advanced filter search
    const cities = await request(app.getHttpServer()).get('/v1/cities').expect(200);
    expect(cities.body.map((c: { cityCode: string }) => c.cityCode)).toEqual(['SGN', 'HAN']);

    const hanEvs = await request(app.getHttpServer())
      .get('/v1/vehicles/search?cityCode=HAN&minRangeKm=400&chargingPort=CCS2&minBatteryKwh=70')
      .expect(200);
    expect(hanEvs.body.items).toHaveLength(1);
    expect(hanEvs.body.items[0].id).toBe('veh-han-001');

    // Web-to-App eKYC handoff
    const handoff = await request(app.getHttpServer())
      .post('/v1/ekyc/web-handoff')
      .send({ userId: 'user-renter-001' })
      .expect(201);
    expect(handoff.body.deepLink).toContain('drivo://ekyc?webSession=');
    const poll = await request(app.getHttpServer())
      .get(`/v1/ekyc/web-handoff/${handoff.body.sessionId}`)
      .expect(200);
    expect(poll.body.status).toBe('VERIFIED');

    // Voucher Engine: valid DRIVO200K passes; MEGA500K blocked by CM2 Guard; shared device blocked by Anti-Fraud!
    await request(app.getHttpServer()).get('/v1/growth/vouchers?cityCode=HAN').expect(200);

    const okVoucher = await request(app.getHttpServer())
      .post('/v1/growth/vouchers/validate')
      .set('x-user-id', 'user-renter-001')
      .send({
        code: 'DRIVO200K',
        vehicleId: 'veh-han-001',
        cityCode: 'HAN',
        rentalDays: 3,
        rentalBaseVnd: 3300000,
        deviceFingerprint: 'dev-clean-renter-001',
      })
      .expect(200);
    expect(okVoucher.body.valid).toBe(true);
    expect(okVoucher.body.discountVnd).toBe(150000);

    const cm2Blocked = await request(app.getHttpServer())
      .post('/v1/growth/vouchers/validate')
      .set('x-user-id', 'user-renter-001')
      .send({
        code: 'MEGA500K',
        vehicleId: 'veh-hcm-001',
        cityCode: 'SGN',
        rentalDays: 2,
        rentalBaseVnd: 1800000,
      })
      .expect(200);
    expect(cm2Blocked.body.valid).toBe(false);
    expect(cm2Blocked.body.cm2GuardPassed).toBe(false);

    // Self-dealing shared device_fingerprint with owner-001 -> blocked & alert logged!
    const fraudVoucher = await request(app.getHttpServer())
      .post('/v1/growth/vouchers/validate')
      .set('x-user-id', 'user-renter-001')
      .send({
        code: 'DRIVO200K',
        vehicleId: 'veh-hcm-001',
        cityCode: 'SGN',
        rentalDays: 3,
        rentalBaseVnd: 2700000,
        deviceFingerprint: 'dev-owner-001-fp',
      })
      .expect(200);
    expect(fraudVoucher.body.valid).toBe(false);
    expect(fraudVoucher.body.fraudBlocked).toBe(true);

    // Referral self-dealing blocked vs clean referral unlocked at COMPLETED + 7d & clawback
    await request(app.getHttpServer())
      .post('/v1/growth/referrals/redeem')
      .set('x-user-id', 'user-driver-002')
      .send({ referralCode: 'DRIVO-NER001', deviceFingerprint: 'dev-owner-001-fp' })
      .expect(403);

    const refOk = await request(app.getHttpServer())
      .post('/v1/growth/referrals/redeem')
      .set('x-user-id', 'user-driver-002')
      .send({ referralCode: 'DRIVO-NER001', deviceFingerprint: 'dev-clean-driver-002' })
      .expect(201);
    const unlocked = growthService.evaluateReferralUnlock(refOk.body.referralId, {
      tripCompletedAt: new Date('2026-12-01T00:00:00Z'),
      hasDisputeOrChargeback: false,
      now: new Date('2026-12-10T00:00:00Z'),
    });
    expect(unlocked.status).toBe('UNLOCKED');
    await request(app.getHttpServer())
      .post(`/v1/admin/antifraud/referrals/${refOk.body.referralId}/clawback`)
      .expect(200);
    await request(app.getHttpServer()).get('/v1/growth/referrals/me').expect(200);

    // Repeat-renter discount boosted for same owner
    growthService.recordCompletedTripForRepeatDiscount('user-renter-001', 'user-owner-001');
    const repeat = await request(app.getHttpServer())
      .get('/v1/growth/repeat-discount?ownerId=user-owner-001&rentalBaseVnd=2700000')
      .set('x-user-id', 'user-renter-001')
      .expect(200);
    expect(repeat.body.tierLabel).toBe('REPEAT_SAME_OWNER');
    expect(repeat.body.discountRate).toBe(0.3);

    const clusters = await request(app.getHttpServer()).get('/v1/admin/antifraud/clusters').expect(200);
    expect(clusters.body.clusters.length).toBeGreaterThanOrEqual(2);
    expect(antiFraud.getPromoFraudRate()).toBeGreaterThan(0);

    // WS 3 Fleet Mini-SaaS: branches, 5-role RBAC, staff GPS dispatch, DPA gate, private order & P&L
    await request(app.getHttpServer())
      .post('/v1/fleet/org-fleet-001/branches')
      .set('x-user-id', 'user-owner-001')
      .send({ name: 'Chi nhánh Tân Bình', cityCode: 'SGN', address: '99 Cộng Hòa' })
      .expect(201);

    await request(app.getHttpServer())
      .post('/v1/fleet/org-fleet-001/rbac-members')
      .set('x-user-id', 'user-owner-001')
      .send({ userId: 'user-driver-002', role: 'ACCOUNTANT' })
      .expect(201);

    // HANDOVER_STAFF blocked from P&L (403); ACCOUNTANT allowed (200)
    await request(app.getHttpServer())
      .get('/v1/fleet/org-fleet-001/pnl')
      .set('x-user-id', 'user-staff-001')
      .expect(403);
    await request(app.getHttpServer())
      .get('/v1/fleet/org-fleet-001/pnl')
      .set('x-user-id', 'user-driver-002')
      .expect(200);

    // Private order strictly blocked BEFORE signing Law 91/2025 DPA!
    await request(app.getHttpServer())
      .post('/v1/fleet/org-fleet-001/private-orders')
      .set('x-user-id', 'user-owner-001')
      .send({
        vehicleId: 'veh-hcm-001',
        customerName: 'Nguyen Khach Ngoai',
        customerPhone: '+84905556677',
        customerDataConsentGranted: true,
        startAt: '2027-06-01T08:00:00Z',
        endAt: '2027-06-03T08:00:00Z',
        totalRevenueVnd: 1800000,
      })
      .expect(403);

    await request(app.getHttpServer())
      .post('/v1/fleet/org-fleet-001/dpa/sign')
      .set('x-user-id', 'user-owner-001')
      .send({ dpaVersion: 'DPA-2026-V1.5', signerFullName: 'Tran Quoc Bao', otpCode: '888888' })
      .expect(200);

    // Still blocked if private customer consent not granted
    await request(app.getHttpServer())
      .post('/v1/fleet/org-fleet-001/private-orders')
      .set('x-user-id', 'user-owner-001')
      .send({
        vehicleId: 'veh-hcm-001',
        customerName: 'Nguyen Khach Ngoai',
        customerPhone: '+84905556677',
        customerDataConsentGranted: false,
        startAt: '2027-06-01T08:00:00Z',
        endAt: '2027-06-03T08:00:00Z',
        totalRevenueVnd: 1800000,
      })
      .expect(400);

    const privOrder = await request(app.getHttpServer())
      .post('/v1/fleet/org-fleet-001/private-orders')
      .set('x-user-id', 'user-owner-001')
      .send({
        vehicleId: 'veh-hcm-001',
        customerName: 'Nguyen Khach Ngoai',
        customerPhone: '+84905556677',
        customerDataConsentGranted: true,
        startAt: '2027-06-01T08:00:00Z',
        endAt: '2027-06-03T08:00:00Z',
        totalRevenueVnd: 1800000,
      })
      .expect(201);
    expect(privOrder.body.saasFeeVnd).toBe(36000);

    // Staff task assignment + foreground GPS check-in
    const task = await request(app.getHttpServer())
      .post('/v1/fleet/org-fleet-001/assignments')
      .set('x-user-id', 'user-owner-001')
      .send({
        staffUserId: 'user-staff-001',
        vehicleId: 'veh-hcm-001',
        taskType: 'DELIVERY_CHECKIN',
        scheduledAt: '2027-06-01T07:30:00Z',
      })
      .expect(201);
    await request(app.getHttpServer())
      .post(`/v1/fleet/assignments/${task.body.assignmentId}/checkin-gps`)
      .set('x-user-id', 'user-staff-001')
      .send({ stage: 'ACCEPTED', latitude: 10.7769, longitude: 106.7009 })
      .expect(200);
    await request(app.getHttpServer())
      .post(`/v1/fleet/assignments/${task.body.assignmentId}/checkin-gps`)
      .set('x-user-id', 'user-staff-001')
      .send({ stage: 'COMPLETED', latitude: 10.781, longitude: 106.705 })
      .expect(200);

    const audits = await request(app.getHttpServer()).get('/v1/fleet/org-fleet-001/audit-logs').expect(200);
    expect(audits.body.length).toBeGreaterThanOrEqual(5);
  });

  it('WS 4, 5, 6, 7: Offer, Micro-Claim 2-Step + Exclusion Matrix, Multi-Car RtB Atomic Cancel, 12h/Monthly, Chat OCR, Fine Circuit Breaker >80%, IoT GPS L1-L4, Tier-1 Key-box, Dev BLE Spike & Unit Economics', async () => {
    // 1. Make an Offer (>= 4d weekdays only; hidden auto-accept & counter)
    // Reject < 4 days
    await request(app.getHttpServer())
      .post('/v1/offers')
      .set('Idempotency-Key', '20000000-0000-4000-8000-000000000001')
      .send({
        vehicleId: 'veh-hcm-001',
        startAt: '2027-07-05T08:00:00Z', // Monday
        endAt: '2027-07-07T08:00:00Z', // 2 days
        proposedDailyRateVnd: 850000,
      })
      .expect(400);

    // Reject holiday
    await request(app.getHttpServer())
      .post('/v1/offers')
      .set('Idempotency-Key', '20000000-0000-4000-8000-000000000002')
      .send({
        vehicleId: 'veh-hcm-001',
        startAt: '2027-07-05T08:00:00Z',
        endAt: '2027-07-10T08:00:00Z',
        proposedDailyRateVnd: 850000,
        isHolidayPeriod: true,
      })
      .expect(400);

    // Auto-accept when >= hiddenAutoAcceptOfferRateVnd (830k) -> generates priceQuoteId!
    const autoOffer = await request(app.getHttpServer())
      .post('/v1/offers')
      .set('Idempotency-Key', '20000000-0000-4000-8000-000000000003')
      .send({
        vehicleId: 'veh-hcm-001',
        startAt: '2027-07-05T08:00:00Z',
        endAt: '2027-07-09T08:00:00Z', // 4 days Mon-Fri
        proposedDailyRateVnd: 850000,
      })
      .expect(201);
    expect(autoOffer.body.status).toBe('ACCEPTED');
    expect(autoOffer.body.priceQuoteId).toBeTruthy();

    // Mid-range offer -> COUNTER -> ACCEPT
    const midOffer = await request(app.getHttpServer())
      .post('/v1/offers')
      .set('Idempotency-Key', '20000000-0000-4000-8000-000000000004')
      .send({
        vehicleId: 'veh-hcm-001',
        startAt: '2027-07-12T08:00:00Z',
        endAt: '2027-07-16T08:00:00Z',
        proposedDailyRateVnd: 780000,
      })
      .expect(201);
    expect(midOffer.body.status).toBe('OFFER_SENT');
    await request(app.getHttpServer())
      .post(`/v1/offers/${midOffer.body.offerId}/respond`)
      .send({ action: 'COUNTER', counterDailyRateVnd: 810000 })
      .expect(200);
    const acceptedOffer = await request(app.getHttpServer())
      .post(`/v1/offers/${midOffer.body.offerId}/respond`)
      .send({ action: 'ACCEPT' })
      .expect(200);
    expect(acceptedOffer.body.status).toBe('ACCEPTED');
    expect(acceptedOffer.body.priceQuoteId).toBeTruthy();

    // 2. Packages: reject 4h, reject non-staffed 12h, allow staffed 12h (CM1>0) & Monthly
    await request(app.getHttpServer())
      .post('/v1/pricing/packages')
      .send({ vehicleId: 'veh-hcm-002', packageType: 'PACKAGE_4H' })
      .expect(400);
    await request(app.getHttpServer())
      .post('/v1/pricing/packages')
      .send({ vehicleId: 'veh-hcm-003', packageType: 'PACKAGE_12H' })
      .expect(400);
    const pkg12h = await request(app.getHttpServer())
      .post('/v1/pricing/packages')
      .send({ vehicleId: 'veh-hcm-004', packageType: 'PACKAGE_12H' })
      .expect(200);
    expect(pkg12h.body.estimatedCm1Vnd).toBeGreaterThan(0);

    const pkgMonth = await request(app.getHttpServer())
      .post('/v1/pricing/packages')
      .send({ vehicleId: 'veh-hcm-001', packageType: 'MONTHLY_SIMPLE', months: 2 })
      .expect(200);
    expect(pkgMonth.body.discountRate).toBe(0.2);

    // 3. Multi-Car RtB (<= 3 cars) atomic winner confirmation & auto-cancel of 2 losers!
    const multiRtb = await request(app.getHttpServer())
      .post('/v1/bookings/multi-rtb')
      .set('Idempotency-Key', '20000000-0000-4000-8000-000000000005')
      .send({
        vehicleIds: ['veh-hcm-001', 'veh-hcm-002', 'veh-han-001'],
        startAt: '2027-08-01T08:00:00Z',
        endAt: '2027-08-03T08:00:00Z',
        acceptedInsuranceExclusions: true,
      })
      .expect(201);
    expect(multiRtb.body.bookingIds).toHaveLength(3);

    const rtbWin = await request(app.getHttpServer())
      .post(`/v1/bookings/multi-rtb/${multiRtb.body.groupId}/approve/${multiRtb.body.bookingIds[0]}`)
      .set('x-user-id', 'user-owner-001')
      .expect(200);
    expect(rtbWin.body.winnerBookingId).toBe(multiRtb.body.bookingIds[0]);
    expect(rtbWin.body.cancelledBookingIds).toHaveLength(2);
    expect(bookingsService.getBookingById(multiRtb.body.bookingIds[0]).status).toBe(BookingStatus.CONFIRMED);
    expect(bookingsService.getBookingById(multiRtb.body.bookingIds[1]).status).toBe(BookingStatus.CANCELLED);
    expect(bookingsService.getBookingById(multiRtb.body.bookingIds[2]).status).toBe(BookingStatus.CANCELLED);

    // 4. Advance winning booking to IN_PROGRESS for Key-box PIN, GPS L1-L4, Chat AI/OCR & Micro-Claim!
    const winId = multiRtb.body.bookingIds[0];
    const winBook = bookingsService.getBookingById(winId);
    contractInsurance.signContract(winId, 'RENTER', '112233');
    const step2 = paymentsService.createPaymentIntent({
      bookingId: winId,
      paymentStep: PaymentStep.FINAL_70_AND_DEPOSIT,
    });
    paymentsService.triggerSandboxIpn({ intentId: step2.intentId, bookingId: winId, amountVnd: step2.amountVnd });
    // Before Check-in, Tier-1 Key-box PIN is strictly blocked!
    await request(app.getHttpServer())
      .post('/v1/key-access/tier1/pin')
      .set('x-user-id', 'user-renter-001')
      .send({ bookingId: winId, biometricReauthProof: 'faceid_ok_99' })
      .expect(403);

    handoverService.submitHandover({
      bookingId: winId,
      handoverType: HandoverType.CHECK_IN,
      photoMediaIds: sixteenPhotos,
      odoKm: 19000,
      fuelLevelPercent: 100,
      faceCheckPassed: true,
    });

    // Now Tier-1 Smart Key-box PIN succeeds!
    const keyPin = await request(app.getHttpServer())
      .post('/v1/key-access/tier1/pin')
      .set('x-user-id', 'user-renter-001')
      .send({ bookingId: winId, biometricReauthProof: 'faceid_ok_99' })
      .expect(201);
    expect(keyPin.body.oneTimePin).toMatch(/^\d{6}$/);
    expect(keyPin.body.requiresFlagSecure).toBe(true);

    // Dev-only V2.0 BLE Spike Ed25519 offline token + challenge-response verification
    const clientPubHex = 'abcdef0123456789';
    const bleToken = await request(app.getHttpServer())
      .post('/v1/dev/ble-spike/offline-token')
      .send({ bookingId: winId, deviceId: 'ble-box-01', vehicleId: winBook.vehicleId, clientPublicKeyHex: clientPubHex })
      .expect(201);
    const nonce = 'nonce_42';
    const challengeSig = createHash('sha256')
      .update(`${bleToken.body.tokenId}|${nonce}|${clientPubHex}`)
      .digest('hex');
    const bleVerify = await request(app.getHttpServer())
      .post('/v1/dev/ble-spike/challenge-verify')
      .send({ tokenId: bleToken.body.tokenId, challengeNonce: nonce, signatureHex: challengeSig })
      .expect(200);
    expect(bleVerify.body.challengeVerified).toBe(true);

    // 5. IoT 4G GPS Gateway: normal < L3 gives 15-30m coarse interval; tamper/border L4 switches to realtime; 1-tap basement downgrades!
    await request(app.getHttpServer())
      .post('/v1/iot/telemetry')
      .send({
        deviceId: 'gps-001',
        vehicleId: winBook.vehicleId,
        bookingId: winId,
        latitude: 10.7769,
        longitude: 106.7009,
        speedKmh: 40,
        batteryPercent: 90,
        signalLostMinutes: 0,
        tamperDetected: false,
        timestamp: new Date().toISOString(),
      })
      .expect(200);
    const coarse = await request(app.getHttpServer())
      .get(`/v1/bookings/${winId}/gps-tracking`)
      .expect(200);
    expect(coarse.body.trackingMode).toBe('COARSE_PRIVACY_INTERVAL');
    expect(coarse.body.refreshIntervalMinutes).toBeGreaterThanOrEqual(15);

    const l4 = await request(app.getHttpServer())
      .post('/v1/iot/telemetry')
      .send({
        deviceId: 'gps-001',
        vehicleId: winBook.vehicleId,
        bookingId: winId,
        latitude: 10.9912,
        longitude: 106.1123,
        speedKmh: 80,
        batteryPercent: 10,
        signalLostMinutes: 50,
        tamperDetected: true,
        outsideBorderGeofence: true,
        timestamp: new Date().toISOString(),
      })
      .expect(200);
    expect(l4.body.level).toBe('L4');
    expect(l4.body.remoteEngineCutoffAllowed).toBe(false);
    expect(l4.body.smsFallbackTriggered).toBe(true);

    const realtime = await request(app.getHttpServer())
      .get(`/v1/bookings/${winId}/gps-tracking`)
      .expect(200);
    expect(realtime.body.trackingMode).toBe('REALTIME_ALERT_L3_PLUS');
    expect(realtime.body.remoteEngineCutoffAllowed).toBe(false);

    // 1-tap false-alarm suppression
    const suppressed = await request(app.getHttpServer())
      .post(`/v1/bookings/${winId}/gps-false-alarm-response`)
      .send({ reasonCode: 'UNDERGROUND_BASEMENT' })
      .expect(200);
    expect(suppressed.body.downgradedToLevel).toBe('L1');

    // 6. Chat AI/OCR attachment moderation (QR + phone OCR blocked)
    const qrMod = await request(app.getHttpServer())
      .post(`/v1/bookings/${winId}/chat/moderate-attachment`)
      .send({ extractedOcrText: 'Chuyển khoản QR', containsQrCode: true, qrPayloadSample: '000201010212' })
      .expect(200);
    expect(qrMod.body.blocked).toBe(true);

    // 7. Quick Micro-Claim 2-Step & Exclusion Matrix
    const mcValid1 = await request(app.getHttpServer())
      .post('/v1/micro-claims')
      .set('Idempotency-Key', '20000000-0000-4000-8000-000000000006')
      .send({
        bookingId: winId,
        damageZone: 'FRONT_BUMPER_LIGHT_SCRATCH',
        claimedAmountVnd: 500000,
        exclusions: {
          pearl3LayerPaint: false,
          metalDentTear: false,
          adasSensorCameraRadarZone: false,
          windshield: false,
        },
      })
      .expect(201);
    const mcStep1 = await request(app.getHttpServer())
      .post(`/v1/micro-claims/${mcValid1.body.claimId}/respond`)
      .send({ stepChoice: 'STEP1_INSTANT_SETTLE', biometricReauthProof: 'bio_ok_1' })
      .expect(200);
    expect(mcStep1.body.status).toBe('SETTLED_STEP1');

    const mcValid2 = await request(app.getHttpServer())
      .post('/v1/micro-claims')
      .set('Idempotency-Key', '20000000-0000-4000-8000-000000000007')
      .send({
        bookingId: winId,
        damageZone: 'REAR_BUMPER_SCRATCH',
        claimedAmountVnd: 800000,
        exclusions: {
          pearl3LayerPaint: false,
          metalDentTear: false,
          adasSensorCameraRadarZone: false,
          windshield: false,
        },
      })
      .expect(201);
    await request(app.getHttpServer())
      .post(`/v1/micro-claims/${mcValid2.body.claimId}/respond`)
      .send({ stepChoice: 'STEP2_HOLD_72H_GARAGE', biometricReauthProof: 'bio_ok_2' })
      .expect(200);
    const mcGarage = await request(app.getHttpServer())
      .post(`/v1/micro-claims/${mcValid2.body.claimId}/garage-invoice`)
      .send({ garageInvoiceAmountVnd: 2500000, invoiceMediaId: 'garage-inv-1' }) // capped at 2,000,000!
      .expect(200);
    expect(mcGarage.body.settledAmountVnd).toBe(2000000);

    // Exclusion Matrix (ADAS radar zone) escalates directly to Insurance/Dispute!
    const mcExcluded = await request(app.getHttpServer())
      .post('/v1/micro-claims')
      .set('Idempotency-Key', '20000000-0000-4000-8000-000000000008')
      .send({
        bookingId: winId,
        damageZone: 'FRONT_ADAS_RADAR',
        claimedAmountVnd: 900000,
        exclusions: {
          pearl3LayerPaint: false,
          metalDentTear: false,
          adasSensorCameraRadarZone: true,
          windshield: false,
        },
      })
      .expect(201);
    expect(mcExcluded.body.escalatedToDispute).toBe(true);
    expect(mcExcluded.body.disputeId).toBeTruthy();

    await request(app.getHttpServer()).post('/v1/admin/jobs/disputes-sla-scan').expect(200);

    // 8. Fine Support Pilot Circuit Breaker: trips flag_v15_fine_support_pilot OFF automatically at loss_ratio > 80%!
    // Funding pool = 20,000,000 VND; max cap per claim = 6,000,000 VND.
    // Claim 1: 6M (30%), Claim 2: 6M (60%), Claim 3: 3M (75% -> warning!), Claim 4: 2M (85% > 80% -> AUTO-TRIP OFF!)
    await request(app.getHttpServer())
      .post('/v1/fines/support-pilot/claim')
      .send({ fineId: 'f1', requestedSupportVnd: 6000000 })
      .expect(201);
    await request(app.getHttpServer())
      .post('/v1/fines/support-pilot/claim')
      .send({ fineId: 'f2', requestedSupportVnd: 6000000 })
      .expect(201);
    const warnClaim = await request(app.getHttpServer())
      .post('/v1/fines/support-pilot/claim')
      .send({ fineId: 'f3', requestedSupportVnd: 3000000 })
      .expect(201);
    expect(warnClaim.body.lossRatioAfterClaim).toBe(0.75);
    expect(warnClaim.body.circuitBreakerTripped).toBe(false);

    const tripClaim = await request(app.getHttpServer())
      .post('/v1/fines/support-pilot/claim')
      .send({ fineId: 'f4', requestedSupportVnd: 2000000 })
      .expect(201);
    expect(tripClaim.body.lossRatioAfterClaim).toBe(0.85);
    expect(tripClaim.body.circuitBreakerTripped).toBe(true);
    expect(featureFlags.isEnabled('flag_v15_fine_support_pilot')).toBe(false);

    // Subsequent claim strictly blocked by tripped Circuit Breaker!
    await request(app.getHttpServer())
      .post('/v1/fines/support-pilot/claim')
      .send({ fineId: 'f5', requestedSupportVnd: 1000000 })
      .expect(403);

    // 9. WS 7 Admin Unit Economics & Security GPS Desk + Final Ledger Balance Check
    const unitEcon = await request(app.getHttpServer()).get('/v1/admin/unit-economics').expect(200);
    expect(unitEcon.body.fineSupportLossRatio).toBe(0.85);
    expect(unitEcon.body.fineSupportCircuitBreaker.tripped).toBe(true);
    expect(unitEcon.body.byCity.SGN).toBeDefined();
    expect(unitEcon.body.byCity.HAN).toBeDefined();

    const secAlerts = await request(app.getHttpServer()).get('/v1/admin/security-gps/alerts').expect(200);
    expect(secAlerts.body.remoteEngineCutoffAllowed).toBe(false);
    expect(secAlerts.body.totalL3PlusAlerts).toBeGreaterThanOrEqual(1);

    expect(ledgerService.getReconciliationReport().balanced).toBe(true);
  });
});
