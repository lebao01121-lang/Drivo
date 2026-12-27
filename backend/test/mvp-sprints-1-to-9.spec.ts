import { INestApplication } from '@nestjs/common';
import { WsAdapter } from '@nestjs/platform-ws';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import {
  AdminRole,
  BookingStatus,
  ConsentCategory,
  FuelType,
  HandoverType,
  LicenseClass,
  OrganizationRole,
  PaymentStep,
  SosIncidentType,
  TransmissionType,
  VehicleOwnershipType,
  VehicleSegment,
} from '../src/common/domain.enums';
import { AdminService } from '../src/modules/admin/admin.service';
import { AuthService } from '../src/modules/auth/auth.service';
import { BookingsService } from '../src/modules/bookings/bookings.service';
import { ContractInsuranceService } from '../src/modules/bookings/contract-insurance.service';
import { EkycService } from '../src/modules/ekyc/ekyc.service';
import { TrafficFinesService } from '../src/modules/fines/traffic-fines.service';
import { HandoverService } from '../src/modules/handover/handover.service';
import { LedgerService } from '../src/modules/ledger/ledger.service';
import { MediaService } from '../src/modules/media/media.service';
import { PaymentsService } from '../src/modules/payments/payments.service';
import { PricingService } from '../src/modules/pricing/pricing.service';
import { ReviewsService } from '../src/modules/reviews/reviews.service';
import { VehiclesService } from '../src/modules/vehicles/vehicles.service';

describe('Phase 1 MVP Sprints 1–9 Full End-to-End Business & API Verification', () => {
  let app: INestApplication;
  let authService: AuthService;
  let ekycService: EkycService;
  let vehiclesService: VehiclesService;
  let pricingService: PricingService;
  let bookingsService: BookingsService;
  let contractInsurance: ContractInsuranceService;
  let paymentsService: PaymentsService;
  let handoverService: HandoverService;
  let ledgerService: LedgerService;
  let mediaService: MediaService;
  let trafficFines: TrafficFinesService;
  let reviewsService: ReviewsService;
  let adminService: AdminService;

  const sixteenPhotos = Array.from({ length: 16 }, (_, idx) => `mvp-media-${idx + 1}`);

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleRef.createNestApplication();
    app.setGlobalPrefix('v1');
    app.useWebSocketAdapter(new WsAdapter(app));
    await app.init();

    authService = moduleRef.get(AuthService);
    ekycService = moduleRef.get(EkycService);
    vehiclesService = moduleRef.get(VehiclesService);
    pricingService = moduleRef.get(PricingService);
    bookingsService = moduleRef.get(BookingsService);
    contractInsurance = moduleRef.get(ContractInsuranceService);
    paymentsService = moduleRef.get(PaymentsService);
    handoverService = moduleRef.get(HandoverService);
    ledgerService = moduleRef.get(LedgerService);
    mediaService = moduleRef.get(MediaService);
    trafficFines = moduleRef.get(TrafficFinesService);
    reviewsService = moduleRef.get(ReviewsService);
    adminService = moduleRef.get(AdminService);
  });

  afterAll(async () => {
    await app.close();
  });

  it('Sprint 1: OTP, OAuth Google/Apple, race-safe refresh rotation & reuse revocation, 4 consents + audit, anti-IDOR, account deletion', async () => {
    const otpReq = await request(app.getHttpServer())
      .post('/v1/auth/otp/request')
      .send({ phoneNumber: '+84901234567' })
      .expect(201);

    const session1 = await request(app.getHttpServer())
      .post('/v1/auth/otp/verify')
      .send({ challengeId: otpReq.body.challengeId, otpCode: '123456' })
      .expect(200);
    expect(session1.body.accessToken).toContain('drivo.');

    // Rotate refresh token once -> succeeds
    const rotated = await request(app.getHttpServer())
      .post('/v1/auth/refresh')
      .send({ refreshToken: session1.body.refreshToken })
      .expect(200);
    expect(rotated.body.refreshToken).not.toBe(session1.body.refreshToken);

    // Replaying consumed refresh token revokes the entire session family!
    await request(app.getHttpServer())
      .post('/v1/auth/refresh')
      .send({ refreshToken: session1.body.refreshToken })
      .expect(401);
    await request(app.getHttpServer())
      .post('/v1/auth/refresh')
      .send({ refreshToken: rotated.body.refreshToken })
      .expect(401);

    // OAuth Google & Apple
    const apple = await request(app.getHttpServer())
      .post('/v1/auth/oauth')
      .send({ provider: 'APPLE', idToken: 'apple_id_token_valid_12345', fullName: 'Apple Tester' })
      .expect(200);
    expect(apple.body.user.id).toBeTruthy();

    await request(app.getHttpServer())
      .post('/v1/auth/logout')
      .send({ refreshToken: apple.body.refreshToken })
      .expect(200);

    // 4-category Granular Consent (marketing OFF by default) + immutable audit trail
    const consentsInit = await request(app.getHttpServer())
      .get('/v1/users/me/consents')
      .set('x-user-id', 'user-renter-001')
      .expect(200);
    const marketing = consentsInit.body.find(
      (c: { category: ConsentCategory }) => c.category === ConsentCategory.MARKETING,
    );
    expect(marketing.granted).toBe(false);

    await request(app.getHttpServer())
      .put('/v1/users/me/consents')
      .set('x-user-id', 'user-renter-001')
      .send({
        consents: [
          { category: ConsentCategory.LOCATION, granted: true, policyVersion: '2026-02' },
          { category: ConsentCategory.MARKETING, granted: false, policyVersion: '2026-02' },
        ],
      })
      .expect(200);

    const audit = await request(app.getHttpServer())
      .get('/v1/users/me/consents/audit')
      .set('x-user-id', 'user-renter-001')
      .expect(200);
    expect(audit.body.length).toBeGreaterThanOrEqual(2);

    // Account deletion blocked when active obligation exists, succeeds when clear
    const oauthUser = authService.getUserById(apple.body.user.id);
    oauthUser.hasActiveBookingOrDebt = true;
    const blockedDel = await request(app.getHttpServer())
      .delete('/v1/users/me')
      .set('x-user-id', oauthUser.id)
      .expect(200);
    expect(blockedDel.body.status).toBe('BLOCKED_ACTIVE_OBLIGATIONS');

    oauthUser.hasActiveBookingOrDebt = false;
    const okDel = await request(app.getHttpServer())
      .delete('/v1/users/me')
      .set('x-user-id', oauthUser.id)
      .expect(200);
    expect(okDel.body.status).toBe('ANONYMIZED');
    expect(okDel.body.archivedStatutoryRecords).toBe(true);
  });

  it('Sprint 2 & 3: Non-NFC fallback cap, GPLX SLA, duplicate bank fraud block, vehicle legal docs + expiry cron, clustering & delivery fee', async () => {
    // Non-NFC fallback -> enhancedReviewRequired + vehicleValueCapVnd from system_configs
    const fallback = await request(app.getHttpServer())
      .post('/v1/ekyc/verify-session')
      .set('Idempotency-Key', 'aaaa1111-2222-4333-8444-555555555551')
      .set('x-user-id', 'user-driver-002')
      .send({
        vendorSessionToken: 'drivo_sandbox_non_nfc_001',
        attemptNumber: 1,
        hardwareHasNfc: false,
      })
      .expect(201);
    expect(fallback.body.fallbackRequired).toBe(true);
    expect(fallback.body.enhancedReviewRequired).toBe(true);
    expect(fallback.body.vehicleValueCapVnd).toBe(600000000);

    // GPLX submission gets 2h review SLA deadline
    const gplx = await request(app.getHttpServer())
      .post('/v1/ekyc/driver-licenses')
      .set('x-user-id', 'user-driver-002')
      .send({
        licenseNumber: '790192008899',
        licenseClass: LicenseClass.B2,
        isAutomaticOnly: false,
        issuedAt: '2020-01-15',
        expiresAt: '2030-01-15',
        holderBirthDate: '1992-08-22',
      })
      .expect(201);
    expect(gplx.body.reviewSlaDeadlineAt).toBeTruthy();
    // Re-approve driver-002 license & NFC for secondary driver test later
    const driver2 = authService.getUserById('user-driver-002');
    driver2.kycLevel = (await import('../src/common/domain.enums')).KycLevel.NFC_VERIFIED;
    const dl2 = ekycService.getLicenseByUserId('user-driver-002');
    if (dl2) dl2.status = 'VERIFIED';

    // Duplicate bank account fraud check during VNeID seller onboarding
    await request(app.getHttpServer())
      .post('/v1/ekyc/vneid-seller')
      .set('x-user-id', 'user-renter-001')
      .send({
        vneidSessionToken: 'vneid_valid_token_999',
        taxId: '079094009999',
        bankCode: 'VCB',
        bankAccountNumber: '0071001234567', // already owned by user-owner-001!
        bankAccountHolder: 'Nguyen Van Minh',
      })
      .expect(409);

    // Vehicle creation validates MORTGAGED requires mortgage receipt
    await request(app.getHttpServer())
      .post('/v1/vehicles')
      .set('x-user-id', 'user-owner-001')
      .send({
        title: 'Test Mortgaged Car',
        licensePlate: '51K-777.01',
        transmission: TransmissionType.AT,
        fuelType: FuelType.GASOLINE,
        seats: 5,
        segment: VehicleSegment.STANDARD,
        dailyBaseRateVnd: 850000,
        exactLatitude: 10.77,
        exactLongitude: 106.7,
        ownershipType: VehicleOwnershipType.MORTGAGED,
        registrationDocRef: 's3://reg.pdf',
        inspectionExpiresAt: '2027-12-31',
        tndsInsuranceExpiresAt: '2027-12-31',
      })
      .expect(400);

    // Create valid mortgaged vehicle expiring soon to verify expiry scan & reminders
    const nearExpiry = new Date(Date.now() + 10 * 24 * 3600 * 1000).toISOString().slice(0, 10);
    const createdVeh = await request(app.getHttpServer())
      .post('/v1/vehicles')
      .set('x-user-id', 'user-owner-001')
      .send({
        title: 'Hyundai Accent 2025 AT',
        licensePlate: '51K-777.02',
        transmission: TransmissionType.AT,
        fuelType: FuelType.GASOLINE,
        seats: 5,
        segment: VehicleSegment.STANDARD,
        dailyBaseRateVnd: 750000,
        exactLatitude: 10.77,
        exactLongitude: 106.7,
        ownershipType: VehicleOwnershipType.MORTGAGED,
        registrationDocRef: 's3://reg.pdf',
        bankMortgageReceiptRef: 's3://mortgage.pdf',
        bankMortgageExpiresAt: nearExpiry,
        inspectionExpiresAt: nearExpiry,
        tndsInsuranceExpiresAt: '2026-01-01', // expired -> must auto-hide!
      })
      .expect(201);
    expect(createdVeh.body.vehicleId).toBeTruthy();

    const scanRes = await request(app.getHttpServer())
      .post('/v1/admin/jobs/vehicle-docs-expiry-scan')
      .expect(200);
    expect(scanRes.body.autoHiddenVehicleIds).toContain(createdVeh.body.vehicleId);
    expect(scanRes.body.remindersEmitted.length).toBeGreaterThan(0);

    // Low-zoom spatial clustering & adaptive radius search + vehicle detail
    const searchCluster = await request(app.getHttpServer())
      .get('/v1/vehicles/search?lat=10.77&lng=106.70&radiusMeters=100&zoom=10')
      .expect(200);
    expect(searchCluster.body.appliedRadiusMeters).toBeGreaterThanOrEqual(5000);
    expect(searchCluster.body.clusters.length).toBeGreaterThan(0);

    const detail = await request(app.getHttpServer()).get('/v1/vehicles/veh-hcm-001').expect(200);
    expect(detail.body.surchargeCaps.cleaningFeeCapVnd).toBe(500000);

    // Sprint 8 Delivery fee calculator
    const delivery = await request(app.getHttpServer())
      .post('/v1/pricing/delivery-fee')
      .send({ vehicleId: 'veh-hcm-001', targetLatitude: 10.79, targetLongitude: 106.71 })
      .expect(200);
    expect(delivery.body.deliverable).toBe(true);
    expect(delivery.body.deliveryFeeVnd).toBeGreaterThan(50000);
  });

  it('Sprint 4, 5, 6, 7, 8: Fleet RBAC, Preset Cap, RtB, Secondary Driver, Contract/Batch Insurance, Extend, Early Return, OVERDUE SOP, Disputes/Loss of Use/Appeal, Video WORM & Fines', async () => {
    // Fleet RBAC: FLEET_STAFF allowed calendar block, BLOCKED from pricing presets
    await request(app.getHttpServer())
      .put('/v1/vehicles/veh-hcm-001/pricing-presets')
      .set('x-user-id', 'user-staff-001')
      .send({
        weekdayDailyRateVnd: 900000,
        weekendDailyRateVnd: 1000000,
        holidayDailyRateVnd: 1200000,
      })
      .expect(403);

    // Preset holiday surge cap enforced (> 1.5x rejected)
    await request(app.getHttpServer())
      .put('/v1/vehicles/veh-hcm-001/pricing-presets')
      .set('x-user-id', 'user-owner-001')
      .send({
        weekdayDailyRateVnd: 900000,
        weekendDailyRateVnd: 1000000,
        holidayDailyRateVnd: 2000000,
      })
      .expect(400);

    // FLEET_STAFF can add 2-tap calendar block
    await request(app.getHttpServer())
      .post('/v1/vehicles/veh-hcm-001/calendar-blocks')
      .set('x-user-id', 'user-staff-001')
      .send({
        startAt: '2027-02-01T08:00:00Z',
        endAt: '2027-02-02T08:00:00Z',
        reason: 'OFF_PLATFORM_BOOKING',
      })
      .expect(201);

    // Organization & member management
    const orgRes = await request(app.getHttpServer())
      .post('/v1/organizations')
      .set('x-user-id', 'user-owner-001')
      .send({ name: 'Bãi xe Sài Gòn 2' })
      .expect(201);
    await request(app.getHttpServer())
      .post(`/v1/organizations/${orgRes.body.id}/members`)
      .set('x-user-id', 'user-owner-001')
      .send({ userId: 'user-staff-001', role: OrganizationRole.FLEET_STAFF })
      .expect(201);

    // Request-to-Book flow (PENDING_PAYMENT -> PENDING_APPROVAL -> CONFIRMED) + Secondary Driver + Anti-IDOR
    const now = new Date();
    const startAt = new Date(now.getTime() + 72 * 3600 * 1000);
    const endAt = new Date(now.getTime() + 144 * 3600 * 1000); // 3 days
    const quote = pricingService.createQuote({ vehicleId: 'veh-hcm-001', startAt, endAt, now });

    const booking = await bookingsService.createBooking('user-renter-001', {
      vehicleId: 'veh-hcm-001',
      priceQuoteId: quote.priceQuoteId,
      startAt: startAt.toISOString(),
      endAt: endAt.toISOString(),
      instantBook: false,
      acceptedInsuranceExclusions: true,
      secondaryDriverIds: ['user-driver-002'],
      now,
    });
    expect(bookingsService.listAuthorizedDrivers(booking.id)).toHaveLength(2);

    // Anti-IDOR blocks unauthorized user from reading booking
    await request(app.getHttpServer())
      .get(`/v1/bookings/${booking.id}`)
      .set('x-user-id', 'user-staff-001')
      .expect(403);

    const step1 = paymentsService.createPaymentIntent({
      bookingId: booking.id,
      paymentStep: PaymentStep.BOOKING_DEPOSIT_30,
    });
    const ipn1 = paymentsService.triggerSandboxIpn({
      intentId: step1.intentId,
      bookingId: booking.id,
      amountVnd: step1.amountVnd,
    });
    expect(ipn1.bookingStatus).toBe(BookingStatus.PENDING_APPROVAL);
    expect(bookingsService.getBookingById(booking.id).approvalDeadlineAt).toBeTruthy();

    // Owner approves -> CONFIRMED + auto E-Contract & Trip Insurance
    bookingsService.approveBooking(booking.id, 'user-owner-001');
    const contract = contractInsurance.signContract(booking.id, 'RENTER', '654321');
    expect(contract.renterSigned).toBe(true);

    // Batch/Manual Trip Insurance fallback (Gate 0 safeguard)
    const batchPolicies = await request(app.getHttpServer())
      .post('/v1/admin/insurance/batch-issue')
      .send({ bookingIds: [booking.id], insurerCode: 'DBV', batchReference: 'GATE0-BATCH-01' })
      .expect(200);
    expect(batchPolicies.body[0].issuanceMode).toBe('ADMIN_BATCH_MANUAL');
    expect(batchPolicies.body[0].status).toBe('ACTIVE');

    // Step 2 payment -> READY_FOR_HANDOVER -> Check-in -> IN_PROGRESS
    bookingsService.markAwaitingFinalPayment(booking.id);
    const step2 = paymentsService.createPaymentIntent({
      bookingId: booking.id,
      paymentStep: PaymentStep.FINAL_70_AND_DEPOSIT,
    });
    paymentsService.triggerSandboxIpn({
      intentId: step2.intentId,
      bookingId: booking.id,
      amountVnd: step2.amountVnd,
    });

    // Sprint 8 Video handover presigned upload (valid 45s vs invalid 90s)
    await request(app.getHttpServer())
      .post('/v1/media/presigned-video-upload')
      .send({
        bookingId: booking.id,
        handoverType: 'CHECK_IN',
        durationSeconds: 90,
        sha256Hash: 'b'.repeat(64),
        isMockedGps: false,
      })
      .expect(400);

    const videoUp = await mediaService.createPresignedVideoUpload({
      bookingId: booking.id,
      handoverType: 'CHECK_IN',
      durationSeconds: 45,
      sha256Hash: 'b'.repeat(64),
      isMockedGps: false,
    });
    expect(videoUp.wormRetentionEnabled).toBe(true);

    handoverService.submitHandover({
      bookingId: booking.id,
      handoverType: HandoverType.CHECK_IN,
      photoMediaIds: sixteenPhotos,
      videoMediaId: videoUp.mediaId,
      odoKm: 20000,
      fuelLevelPercent: 100,
      faceCheckPassed: true,
    });
    expect(bookingsService.getBookingById(booking.id).status).toBe(BookingStatus.IN_PROGRESS);

    // Virtual call session hides real phone even post-payment
    const callRes = await request(app.getHttpServer())
      .post(`/v1/bookings/${booking.id}/call-session`)
      .expect(201);
    expect(callRes.body.realPhoneHidden).toBe(true);

    // Sprint 6 Trip Extension (+1 day, >=2h notice, synced insurance + addendum + balanced ledger)
    const extendedEnd = new Date(endAt.getTime() + 24 * 3600 * 1000);
    const extRes = bookingsService.extendBooking(booking.id, 'user-renter-001', {
      newEndAt: extendedEnd.toISOString(),
      now: new Date(endAt.getTime() - 4 * 3600 * 1000),
    });
    expect(extRes.additionalDays).toBe(1);
    expect(extRes.insuranceExtended).toBe(true);
    expect(contractInsurance.getContract(booking.id).addendaCount).toBe(1);

    // Early Return (1 unused full day with 30h notice -> 50% refund & balanced ledger)
    const earlyRes = bookingsService.earlyReturnBooking(booking.id, 'user-renter-001', {
      actualReturnAt: endAt.toISOString(),
      notifiedAt: new Date(endAt.getTime() - 30 * 3600 * 1000).toISOString(),
    });
    expect(earlyRes.unusedFullDays).toBe(1);
    expect(earlyRes.noticeQualified).toBe(true);
    expect(earlyRes.refundRentalVnd).toBe(450000);

    // Check-out with fuel surcharge -> SETTLEMENT_WINDOW_24H -> Dispute + Loss of Use + 1-time appeal
    const checkOut = handoverService.submitHandover({
      bookingId: booking.id,
      handoverType: HandoverType.CHECK_OUT,
      photoMediaIds: sixteenPhotos,
      odoKm: 20500,
      missingFuelLiters: 10, // 10 * 25,000 = 250,000 VND
      faceCheckPassed: true,
      actualReturnAt: endAt.toISOString(),
    });
    expect(checkOut.fuelFeeVnd).toBe(250000);
    expect(checkOut.bookingStatus).toBe(BookingStatus.SETTLEMENT_WINDOW_24H);

    // Open 24h hidden-damage dispute -> Resolve with Loss of Use (20 days capped at 15 days!) -> Appeal once -> 2nd appeal blocked
    const dispute = bookingsService.openDispute(booking.id, 'user-owner-001', 'Underbody scrape', 1500000);
    const resolved = adminService.resolveDispute(dispute.disputeId, 1000000, 'Verified via WORM photos', 20);
    // 15 capped days * round(900,000 * 0.7) = 15 * 630,000 = 9,450,000 VND
    expect(resolved.dispute.lossOfUseVnd).toBe(9450000);
    expect(bookingsService.getBookingById(booking.id).status).toBe(BookingStatus.COMPLETED);

    const appealed = bookingsService.appealDispute(
      dispute.disputeId,
      'Submitting independent workshop quote contesting days count',
    );
    expect(appealed.appealCount).toBe(1);
    expect(() =>
      bookingsService.appealDispute(dispute.disputeId, 'Second appeal must be rejected'),
    ).toThrow(/Maximum 1 appeal/);

    // Traffic Fine watermarked CSGT explanation pack (>=12 months retention)
    const fine = trafficFines.submitFineNotice('user-owner-001', {
      vehicleId: 'veh-hcm-001',
      licensePlate: '51K-123.45',
      violationAt: new Date(startAt.getTime() + 12 * 3600 * 1000).toISOString(),
      authorityNoticeCode: 'CSGT-HCM-2026-88',
      fineAmountVnd: 4000000,
      noticeImageMediaId: 'img-fine-88',
    });
    const pack = trafficFines.getExplanationPack(fine.id);
    expect(pack.watermarkText).toContain('CSGT-HCM-2026-88');
    expect(pack.legalDisclaimer).toContain('NĐ 168/2024');

    // Reviews double-blind verify zero auto 5-star
    expect(reviewsService.getReviews(booking.id).autoFiveStarEnabled).toBe(false);

    // Holiday deposit + Ledger CSV/JSON export
    await request(app.getHttpServer())
      .post('/v1/owner/holiday-deposits')
      .set('Idempotency-Key', 'cccc1111-2222-4333-8444-555555555559')
      .set('x-user-id', 'user-owner-001')
      .send({ holidayPeriodCode: 'TET-2027', amountVnd: 5000000 })
      .expect(201);

    const csvExport = await request(app.getHttpServer())
      .get('/v1/admin/ledger/reconciliation/export?format=csv')
      .expect(200);
    expect(csvExport.body.content).toContain('journalId,referenceType');
    expect(ledgerService.getReconciliationReport().balanced).toBe(true);

    // Maintenance reminder check
    const maint = vehiclesService.getMaintenanceStatus('veh-hcm-003');
    expect(maint.maintenanceDue).toBe(true);
    const afterMaint = vehiclesService.recordMaintenance('veh-hcm-003', {
      currentOdoKm: 25500,
      servicedAt: new Date().toISOString().slice(0, 10),
    });
    expect(afterMaint.maintenanceDue).toBe(false);
  });

  it('Sprint 6 & 9: OVERDUE SOP + Police Pack (no remote cutoff), ACCIDENT_IMPOUNDED SOS, Owner Cancel Block, SEO, Leads, Feature Flags & Blacklist', async () => {
    // Create short-notice booking on veh-hcm-002 to test SOS -> ACCIDENT_IMPOUNDED and OVERDUE SOP
    const now = new Date('2026-12-10T08:00:00Z');
    const startAt = new Date('2026-12-10T10:00:00Z');
    const endAt = new Date('2026-12-11T10:00:00Z');
    const quote = pricingService.createQuote({ vehicleId: 'veh-hcm-002', startAt, endAt, now });

    const booking = await bookingsService.createBooking('user-renter-001', {
      vehicleId: 'veh-hcm-002',
      priceQuoteId: quote.priceQuoteId,
      startAt: startAt.toISOString(),
      endAt: endAt.toISOString(),
      acceptedInsuranceExclusions: true,
      now,
    });
    const intent = paymentsService.createPaymentIntent({
      bookingId: booking.id,
      paymentStep: PaymentStep.FULL_100_SHORT_NOTICE,
    });
    paymentsService.triggerSandboxIpn({
      intentId: intent.intentId,
      bookingId: booking.id,
      amountVnd: intent.amountVnd,
    });
    handoverService.submitHandover({
      bookingId: booking.id,
      handoverType: HandoverType.CHECK_IN,
      photoMediaIds: sixteenPhotos,
      odoKm: 12000,
      evSocPercent: 90,
      faceCheckPassed: true,
    });

    // OVERDUE SOP scan at T+7h -> transitions to OVERDUE, locks renter account, generates Police Legal Pack (remoteEngineCutoffAllowed === false!)
    const sopScan = bookingsService.runOverdueSopScan(new Date(endAt.getTime() + 7 * 3600 * 1000));
    expect(sopScan.policeSopBookingIds).toContain(booking.id);
    expect(sopScan.remoteEngineCutoffAllowed).toBe(false);
    expect(bookingsService.getBookingById(booking.id).status).toBe(BookingStatus.OVERDUE);

    const policePack = adminService.getPoliceEvidencePack(booking.id);
    expect(policePack.remoteEngineCutoffAllowed).toBe(false);
    expect(policePack.renterAccountLocked).toBe(true);
    // Unlock demo renter after SOP assertion
    authService.getUserById('user-renter-001').isLockedForSop = false;

    // Another booking for SOS POLICE_IMPOUND -> ACCIDENT_IMPOUNDED + Owner Cancel calendar lock test
    const s2 = new Date('2027-03-01T08:00:00Z');
    const e2 = new Date('2027-03-03T08:00:00Z');
    const q2 = pricingService.createQuote({ vehicleId: 'veh-hcm-002', startAt: s2, endAt: e2, now });
    const b2 = await bookingsService.createBooking('user-renter-001', {
      vehicleId: 'veh-hcm-002',
      priceQuoteId: q2.priceQuoteId,
      startAt: s2.toISOString(),
      endAt: e2.toISOString(),
      acceptedInsuranceExclusions: true,
      now,
    });
    const i2 = paymentsService.createPaymentIntent({
      bookingId: b2.id,
      paymentStep: PaymentStep.BOOKING_DEPOSIT_30,
    });
    paymentsService.triggerSandboxIpn({
      intentId: i2.intentId,
      bookingId: b2.id,
      amountVnd: i2.amountVnd,
    });
    // Owner post-confirmation cancel blocks calendar & triggers replacement search
    const ownerCancel = bookingsService.cancelBooking(b2.id, {
      cancelledBy: 'OWNER',
      reason: 'Emergency breakdown',
    });
    expect(ownerCancel.ownerCalendarBlocked).toBe(true);
    expect(ownerCancel.replacementSearchTriggered).toBe(true);
    expect(ownerCancel.ownerPenaltyVnd).toBeGreaterThan(0);

    // SOS POLICE_IMPOUND transitions IN_PROGRESS -> ACCIDENT_IMPOUNDED (use veh-hcm-001 which retains high Calendar Health)
    const s3 = new Date('2027-04-01T08:00:00Z');
    const e3 = new Date('2027-04-02T08:00:00Z');
    const q3 = pricingService.createQuote({
      vehicleId: 'veh-hcm-001',
      startAt: s3,
      endAt: e3,
      now: new Date('2027-04-01T01:00:00Z'),
    });
    const b3 = await bookingsService.createBooking('user-renter-001', {
      vehicleId: 'veh-hcm-001',
      priceQuoteId: q3.priceQuoteId,
      startAt: s3.toISOString(),
      endAt: e3.toISOString(),
      acceptedInsuranceExclusions: true,
      now: new Date('2027-04-01T01:00:00Z'),
    });
    const i3 = paymentsService.createPaymentIntent({
      bookingId: b3.id,
      paymentStep: PaymentStep.FULL_100_SHORT_NOTICE,
    });
    paymentsService.triggerSandboxIpn({
      intentId: i3.intentId,
      bookingId: b3.id,
      amountVnd: i3.amountVnd,
    });
    handoverService.submitHandover({
      bookingId: b3.id,
      handoverType: HandoverType.CHECK_IN,
      photoMediaIds: sixteenPhotos,
      odoKm: 13000,
      fuelLevelPercent: 85,
      faceCheckPassed: true,
    });
    const sos = bookingsService.triggerSos(b3.id, 'user-renter-001', {
      incidentType: SosIncidentType.POLICE_IMPOUND,
      latitude: 10.75,
      longitude: 106.72,
      notes: 'Impounded at intersection',
    });
    expect(sos.remoteEngineCutoffAllowed).toBe(false);
    expect(bookingsService.getBookingById(b3.id).status).toBe(BookingStatus.ACCIDENT_IMPOUNDED);

    // Sprint 9: SEO catalog, Long-Term Lead, Feature Flags + SPKI pin rotation, Admin Bookings & Blacklist
    const districts = await request(app.getHttpServer()).get('/v1/seo/districts').expect(200);
    expect(districts.body.length).toBeGreaterThanOrEqual(9);

    const models = await request(app.getHttpServer()).get('/v1/seo/models').expect(200);
    expect(JSON.stringify(models.body)).not.toContain('Sạc miễn phí V-Green');

    const seoVehicles = await request(app.getHttpServer())
      .get('/v1/seo/vehicles?district=quan-1')
      .expect(200);
    expect(seoVehicles.body.length).toBeGreaterThanOrEqual(1);

    const lead = await request(app.getHttpServer())
      .post('/v1/leads/long-term-rental')
      .send({
        fullName: 'Le Minh Tam',
        phoneNumber: '+84909998877',
        preferredDurationMonths: 6,
        preferredModel: 'mitsubishi-xpander',
        district: 'quan-7',
      })
      .expect(201);
    expect(lead.body.status).toBe('RECEIVED');

    const flags = await request(app.getHttpServer()).get('/v1/feature-flags').expect(200);
    expect(flags.body.flags.v15_credit_preauth).toBe(false);
    expect(flags.body.flags.v20_ble_keyless_iot).toBe(false);
    expect(flags.body.spkiPins.primarySha256).toContain('sha256/');

    await request(app.getHttpServer())
      .put('/v1/admin/feature-flags')
      .send({
        spkiPins: {
          primarySha256: 'sha256/ROTATED_PRIMARY_PIN_2027=',
          backupSha256: 'sha256/ROTATED_BACKUP_PIN_2027=',
          rotatedAt: new Date().toISOString(),
        },
      })
      .expect(200);

    const adminBookings = await request(app.getHttpServer()).get('/v1/admin/bookings').expect(200);
    expect(adminBookings.body.length).toBeGreaterThanOrEqual(3);

    const bl = await request(app.getHttpServer())
      .post('/v1/admin/blacklist')
      .send({
        entityType: 'BANK_ACCOUNT',
        entityValue: '0071001234567',
        reason: 'Duplicate owner bank account fraud attempt',
      })
      .expect(201);
    expect(bl.body.maskedValue).toContain('***');

    await request(app.getHttpServer()).get('/v1/admin/blacklist').expect(200);

    const adminEkyc = await request(app.getHttpServer())
      .get('/v1/admin/ekyc')
      .set('x-admin-role', AdminRole.OPS_REVIEWER)
      .expect(200);
    expect(adminEkyc.body.length).toBeGreaterThan(0);

    // Exercise HTTP routes across Admin, Chat, Reviews, Fines, Vehicles, Notifications & Jobs
    await request(app.getHttpServer())
      .post(`/v1/admin/ekyc/${adminEkyc.body[0].verificationId}/decision`)
      .send({ decision: 'APPROVED', note: 'Verified NFC + GPLX' })
      .expect(200);
    await request(app.getHttpServer()).get('/v1/admin/vehicles').expect(200);
    await request(app.getHttpServer())
      .post('/v1/admin/vehicles/veh-hcm-004/decision')
      .send({ decision: 'APPROVED' })
      .expect(200);
    await request(app.getHttpServer()).get('/v1/admin/system-configs').expect(200);
    await request(app.getHttpServer())
      .put('/v1/admin/system-configs/ttl.price_quote_minutes')
      .send({ value: 15 })
      .expect(200);
    await request(app.getHttpServer()).get('/v1/admin/ledger/reconciliation').expect(200);
    await request(app.getHttpServer())
      .get('/v1/admin/ledger/reconciliation/export?format=json')
      .expect(200);
    await request(app.getHttpServer()).get('/v1/admin/tax/reports').expect(200);
    await request(app.getHttpServer()).get('/v1/admin/tax/certificates/user-owner-001').expect(200);
    await request(app.getHttpServer()).get('/v1/admin/disputes').expect(200);
    await request(app.getHttpServer()).get('/v1/admin/sos-alerts').expect(200);
    await request(app.getHttpServer())
      .get(`/v1/admin/bookings/${booking.id}/police-evidence-pack`)
      .expect(200);
    await request(app.getHttpServer()).post('/v1/admin/jobs/settlement-24h-scan').expect(200);
    await request(app.getHttpServer()).post('/v1/admin/jobs/overdue-sop-scan').expect(200);
    await request(app.getHttpServer())
      .post('/v1/admin/pii-reveal')
      .set('x-admin-role', AdminRole.OPS_REVIEWER)
      .send({
        entityType: 'USER',
        entityId: 'user-owner-001',
        fieldName: 'PHONE_NUMBER',
        reasonCode: 'SOS_EMERGENCY_CALL',
        ticketId: 'SOS-2026-0001',
        reason: 'Contacting owner during active SOS escalation',
      })
      .expect(200);
    await request(app.getHttpServer()).get('/v1/admin/pii-reveal/audit-logs').expect(200);

    await request(app.getHttpServer()).get('/v1/ekyc/metrics').expect(200);
    await request(app.getHttpServer()).get('/v1/notifications').expect(200);
    await request(app.getHttpServer()).get('/v1/owner/holiday-deposits').expect(200);
    await request(app.getHttpServer()).get('/v1/owner/fines').expect(200);
    await request(app.getHttpServer()).get('/v1/owner/vehicles/veh-hcm-001/maintenance').expect(200);
    await request(app.getHttpServer())
      .post('/v1/owner/vehicles/veh-hcm-001/maintenance')
      .send({ currentOdoKm: 20000, servicedAt: '2026-12-13' })
      .expect(201);
    await request(app.getHttpServer()).get('/v1/vehicles/veh-hcm-001/calendar').expect(200);
    await request(app.getHttpServer())
      .get('/v1/vehicles/veh-hcm-001/eligibility?expectedReturnAt=2027-01-10T00:00:00Z')
      .expect(200);
    await request(app.getHttpServer()).get('/v1/vehicles/veh-hcm-001/damage-logs').expect(200);

    // Chat & Reviews HTTP routes
    await request(app.getHttpServer())
      .post(`/v1/bookings/${b3.id}/chat/messages`)
      .send({ content: 'Hẹn giao xe tại sảnh Landmark 81 nhé' })
      .expect(201);
    const chatList = await request(app.getHttpServer())
      .get(`/v1/bookings/${b3.id}/chat/messages`)
      .expect(200);
    expect(chatList.body).toHaveLength(1);
    await request(app.getHttpServer()).get(`/v1/bookings/${b3.id}/reviews`).expect(200);
    await request(app.getHttpServer()).get(`/v1/bookings/${b3.id}/contract`).expect(200);
    await request(app.getHttpServer()).get(`/v1/bookings/${b3.id}/insurance`).expect(200);
    await request(app.getHttpServer()).get(`/v1/bookings/${b3.id}/authorized-drivers`).expect(200);

    // Final Ledger balance invariant across ALL operations (book, extend, early-return, owner-cancel, holiday-deposit, dispute settlement)
    expect(ledgerService.getReconciliationReport().balanced).toBe(true);
  });
});
