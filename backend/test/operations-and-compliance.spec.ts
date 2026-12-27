import {
  AdminRole,
  BookingStatus,
  HandoverType,
  PaymentStep,
  PiiAccessReasonCode,
} from '../src/common/domain.enums';
import { AdminService } from '../src/modules/admin/admin.service';
import { AuthService } from '../src/modules/auth/auth.service';
import { BookingsService } from '../src/modules/bookings/bookings.service';
import { ContractInsuranceService } from '../src/modules/bookings/contract-insurance.service';
import { DistributedLockService } from '../src/modules/bookings/distributed-lock.service';
import { ChatModerationService } from '../src/modules/chat/chat-moderation.service';
import { EkycService } from '../src/modules/ekyc/ekyc.service';
import { LicenseEligibilityService } from '../src/modules/ekyc/license-eligibility.service';
import { TrafficFinesService } from '../src/modules/fines/traffic-fines.service';
import { HandoverService } from '../src/modules/handover/handover.service';
import { LedgerService } from '../src/modules/ledger/ledger.service';
import { TaxEngineService } from '../src/modules/ledger/tax-engine.service';
import { MediaService } from '../src/modules/media/media.service';
import { NotificationsService } from '../src/modules/notifications/notifications.service';
import { BookingEventsGateway } from '../src/modules/payments/booking-events.gateway';
import { HmacVerifierService } from '../src/modules/payments/hmac-verifier.service';
import { PaymentsService } from '../src/modules/payments/payments.service';
import { PricingService } from '../src/modules/pricing/pricing.service';
import { ReviewsService } from '../src/modules/reviews/reviews.service';
import { SystemConfigService } from '../src/modules/system-config/system-config.service';
import { VehiclesService } from '../src/modules/vehicles/vehicles.service';

describe('Chat Moderation, Handover ΔSoC 3%, Double-Blind Reviews, Traffic Fines & Compliance', () => {
  let systemConfig: SystemConfigService;
  let authService: AuthService;
  let ekycService: EkycService;
  let vehiclesService: VehiclesService;
  let pricingService: PricingService;
  let ledgerService: LedgerService;
  let taxEngine: TaxEngineService;
  let bookingsService: BookingsService;
  let paymentsService: PaymentsService;
  let handoverService: HandoverService;
  let chatModeration: ChatModerationService;
  let reviewsService: ReviewsService;
  let trafficFines: TrafficFinesService;
  let mediaService: MediaService;
  let adminService: AdminService;

  const sixteenPhotos = Array.from({ length: 16 }, (_, idx) => `media-${idx + 1}`);

  beforeEach(() => {
    systemConfig = new SystemConfigService();
    authService = new AuthService(systemConfig);
    ekycService = new EkycService(authService, systemConfig);
    vehiclesService = new VehiclesService(systemConfig);
    pricingService = new PricingService(systemConfig, vehiclesService);
    ledgerService = new LedgerService(systemConfig);
    taxEngine = new TaxEngineService(systemConfig, ledgerService);
    const contractInsurance = new ContractInsuranceService(systemConfig);
    const eligibilityService = new LicenseEligibilityService(systemConfig);
    const notifications = new NotificationsService();
    bookingsService = new BookingsService(
      systemConfig,
      vehiclesService,
      pricingService,
      authService,
      ledgerService,
      taxEngine,
      new DistributedLockService(),
      contractInsurance,
      ekycService,
      eligibilityService,
      notifications,
    );
    paymentsService = new PaymentsService(
      bookingsService,
      ledgerService,
      systemConfig,
      new HmacVerifierService(),
      new BookingEventsGateway(),
    );
    handoverService = new HandoverService(systemConfig, bookingsService, vehiclesService);
    chatModeration = new ChatModerationService();
    reviewsService = new ReviewsService(bookingsService, systemConfig);
    mediaService = new MediaService(systemConfig);
    trafficFines = new TrafficFinesService(
      bookingsService,
      systemConfig,
      contractInsurance,
      mediaService,
    );
    adminService = new AdminService(
      systemConfig,
      authService,
      ekycService,
      vehiclesService,
      ledgerService,
      taxEngine,
      bookingsService,
      contractInsurance,
      mediaService,
    );
  });

  it('blocks numeric phone numbers, Vietnamese word phone numbers, and social links in chat (BR-09)', () => {
    expect(chatModeration.moderate('Gọi mình số 0901.234.567 nhé').blocked).toBe(true);
    expect(chatModeration.moderate('Số mình +84 98 765 4321').blocked).toBe(true);
    expect(
      chatModeration.moderate('không chín không một hai ba bốn năm sáu bảy nha bạn').blocked,
    ).toBe(true);
    expect(chatModeration.moderate('Nhắn qua zalo.me/090123 nhé').blocked).toBe(true);
    expect(chatModeration.moderate('Kết bạn facebook.com/drivo.user').blocked).toBe(true);

    const safe = chatModeration.moderate('Mình nhận xe lúc 8h sáng tại Quận 1 được không?');
    expect(safe.blocked).toBe(false);
    expect(safe.reason).toBeNull();
  });

  it('enforces 16+ handover points, late grace 30m, >5h full day, and EV ΔSoC 3% tolerance (BR-03/06/13)', async () => {
    // EV ΔSoC tolerance checks directly
    expect(handoverService.calculateEvBatteryFeeVnd(80, 77, 87.7)).toBe(0); // Δ = 3% <= 3% tolerance
    expect(handoverService.calculateEvBatteryFeeVnd(80, 82, 87.7)).toBe(0); // Returned higher
    // Δ = 30% on 87.7 kWh at 3,858 VND/kWh = round(0.30 * 87.7 * 3858) = 101,504 VND
    expect(handoverService.calculateEvBatteryFeeVnd(80, 50, 87.7)).toBe(101504);

    // Late fee checks (BR-03)
    expect(handoverService.calculateLateFeeVnd(30, 1200000, 150000)).toBe(0); // <= 30m free
    expect(handoverService.calculateLateFeeVnd(90, 1200000, 150000)).toBe(300000); // ceil(1.5h)=2 * 150k
    expect(handoverService.calculateLateFeeVnd(360, 1200000, 150000)).toBe(1200000); // 6h > 5h -> 1 full day

    // Full Check-in -> Check-out flow on EV veh-hcm-002
    const now = new Date('2026-12-10T08:00:00Z');
    const startAt = new Date('2026-12-10T20:00:00Z'); // short notice < 24h -> 100% immediate
    const endAt = new Date('2026-12-11T20:00:00Z');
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

    // Reject < 16 points
    expect(() =>
      handoverService.submitHandover({
        bookingId: booking.id,
        handoverType: HandoverType.CHECK_IN,
        photoMediaIds: ['m1', 'm2'],
        odoKm: 10000,
        evSocPercent: 85,
        faceCheckPassed: true,
      }),
    ).toThrow(/At least 16/);

    // Check-in OK
    const checkIn = handoverService.submitHandover({
      bookingId: booking.id,
      handoverType: HandoverType.CHECK_IN,
      photoMediaIds: sixteenPhotos,
      odoKm: 10000,
      evSocPercent: 85,
      faceCheckPassed: true,
    });
    expect(checkIn.bookingStatus).toBe(BookingStatus.IN_PROGRESS);

    // Check-out: 450 km (50 km over 400 limit * 4000 = 200,000), SoC 85% -> 65% (20% * 87.7 * 3858 = 67,669)
    const checkOut = handoverService.submitHandover({
      bookingId: booking.id,
      handoverType: HandoverType.CHECK_OUT,
      photoMediaIds: sixteenPhotos,
      odoKm: 10450,
      evSocPercent: 65,
      faceCheckPassed: true,
      actualReturnAt: endAt.toISOString(),
    });
    expect(checkOut.bookingStatus).toBe(BookingStatus.SETTLEMENT_WINDOW_24H);
    expect(checkOut.overKmFeeVnd).toBe(200000);
    expect(checkOut.evBatteryFeeVnd).toBe(Math.round(0.2 * 87.7 * 3858));
    expect(checkOut.fineHold30dVnd).toBe(2000000);
    expect(checkOut.depositRefundNowVnd).toBe(
      15000000 - checkOut.totalSurchargeVnd - checkOut.fineHold30dVnd,
    );

    // Traffic fine matching [start_at, end_at] (BR-08)
    const matchedFine = trafficFines.submitFineNotice('user-owner-001', {
      vehicleId: 'veh-hcm-002',
      licensePlate: '51K-888.99',
      violationAt: '2026-12-11T08:30:00Z',
      authorityNoticeCode: 'VNETRAFFIC-2026-0091',
      fineAmountVnd: 5000000,
      noticeImageMediaId: 'fine-img-1',
    });
    expect(matchedFine.matchedBookingId).toBe(booking.id);
    expect(matchedFine.explanationPackageReady).toBe(true);

    // Complete booking & test 7-day double-blind reviews with NO auto 5-star (BR-10)
    const completed = bookingsService.completeAndSettleBooking(booking.id);
    const completedDate = new Date(completed.booking.completedAt!);

    const afterRenterReview = reviewsService.submitReview(booking.id, 'user-renter-001', {
      reviewerRole: 'RENTER',
      rating: 4,
      comment: 'Xe sạch, giao đúng giờ',
      now: new Date(completedDate.getTime() + 1 * 24 * 3600 * 1000),
    });
    // Still hidden until Owner submits or 7 days pass!
    expect(afterRenterReview.revealed).toBe(false);
    expect(afterRenterReview.autoFiveStarEnabled).toBe(false);
    expect(afterRenterReview.reviews.find((r) => r.reviewerRole === 'RENTER')?.rating).toBeNull();

    // After 7 days, renter's review reveals, owner's missing review stays NULL (STRICTLY NO auto 5-star!)
    const afterDeadline = reviewsService.getReviews(
      booking.id,
      new Date(completedDate.getTime() + 8 * 24 * 3600 * 1000),
    );
    expect(afterDeadline.revealed).toBe(true);
    expect(afterDeadline.autoFiveStarEnabled).toBe(false);
    expect(afterDeadline.reviews.find((r) => r.reviewerRole === 'RENTER')?.rating).toBe(4);
    expect(afterDeadline.reviews.find((r) => r.reviewerRole === 'OWNER')?.submitted).toBe(false);
    expect(afterDeadline.reviews.find((r) => r.reviewerRole === 'OWNER')?.rating).toBeNull();
  });

  it('tracks eKYC PoC 1 metrics, auto-hides expired vehicle docs, and logs immutable JIT PII reveals', () => {
    const verifyRes = ekycService.verifySession('user-renter-001', {
      vendorSessionToken: 'drivo_sandbox_nfc_ok_002',
      attemptNumber: 1,
      hardwareHasNfc: true,
      livenessScore: 0.95,
    });
    expect(verifyRes.verified).toBe(true);
    expect(verifyRes.firstAttemptSuccess).toBe(true);
    expect(ekycService.getMetrics().meetsPocTarget).toBe(true);

    // Vehicle auto-hide when inspection expired
    const expiredVeh = vehiclesService.evaluateDocumentCompliance(
      'veh-hcm-001',
      new Date('2028-01-01T00:00:00Z'),
    );
    expect(expiredVeh.isListed).toBe(false);
    expect(expiredVeh.autoHiddenReason).toContain('Đăng kiểm');

    // JIT PII reveal requires valid reasonCode, ticketId, and >= 10 char reason and appends immutable audit log
    expect(() =>
      adminService.revealPiiJit('admin-1', AdminRole.OPS_REVIEWER, {
        entityType: 'VEHICLE',
        entityId: 'veh-hcm-001',
        fieldName: 'LICENSE_PLATE',
        reasonCode: PiiAccessReasonCode.DISPUTE_INVESTIGATION,
        ticketId: 'FINE-2026-0091',
        reason: 'short',
      }),
    ).toThrow(/reason/i);

    const reveal = adminService.revealPiiJit('admin-1', AdminRole.OPS_REVIEWER, {
      entityType: 'VEHICLE',
      entityId: 'veh-hcm-001',
      fieldName: 'LICENSE_PLATE',
      reasonCode: PiiAccessReasonCode.DISPUTE_INVESTIGATION,
      ticketId: 'FINE-2026-0091',
      reason: 'Verifying traffic fine notice VNeTraffic #2026-0091',
    });
    expect(reveal.revealedValue).toBe('51K-123.45');
    expect(reveal.expiresAt).toBeTruthy();
    expect(adminService.listPiiAuditLogs()).toHaveLength(1);
    expect(adminService.listPiiAuditLogs()[0].operatorRole).toBe(AdminRole.OPS_REVIEWER);
    expect(adminService.listPiiAuditLogs()[0].reasonCode).toBe(
      PiiAccessReasonCode.DISPUTE_INVESTIGATION,
    );
    expect(adminService.listPiiAuditLogs()[0].ticketId).toBe('FINE-2026-0091');
  });
});
