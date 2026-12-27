import 'package:drivo_app/features/owner/calendar/domain/calendar_entities.dart';
import 'package:drivo_app/features/owner/calendar/domain/calendar_usecases.dart';
import 'package:drivo_app/features/owner/dashboard/domain/dashboard_entities.dart';
import 'package:drivo_app/features/owner/dashboard/domain/dashboard_usecases.dart';
import 'package:drivo_app/features/owner/earnings_tax/domain/earnings_entities.dart';
import 'package:drivo_app/features/owner/earnings_tax/domain/earnings_usecases.dart';
import 'package:drivo_app/features/owner/fines_center/domain/fines_entities.dart';
import 'package:drivo_app/features/owner/fines_center/domain/fines_usecases.dart';
import 'package:drivo_app/features/owner/fleet/domain/fleet_entities.dart';
import 'package:drivo_app/features/owner/fleet/domain/fleet_role.dart';
import 'package:drivo_app/features/owner/fleet/domain/fleet_usecases.dart';
import 'package:drivo_app/features/owner/holiday_deposit/domain/holiday_deposit_entities.dart';
import 'package:drivo_app/features/owner/holiday_deposit/domain/holiday_deposit_usecases.dart';
import 'package:drivo_app/features/owner/onboarding_vneid/domain/onboarding_entities.dart';
import 'package:drivo_app/features/owner/onboarding_vneid/domain/onboarding_repository.dart';
import 'package:drivo_app/features/owner/onboarding_vneid/domain/onboarding_usecases.dart';
import 'package:drivo_app/features/owner/pricing/domain/pricing_entities.dart';
import 'package:drivo_app/features/owner/pricing/domain/pricing_usecases.dart';
import 'package:drivo_app/features/owner/requests/domain/request_entities.dart';
import 'package:drivo_app/features/owner/requests/domain/request_usecases.dart';
import 'package:drivo_app/features/owner/requests/domain/requests_repository.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockOnboardingRepo extends Mock implements OwnerOnboardingRepository {}

class _MockBiometricGateway extends Mock implements BiometricReauthGateway {}

class _MockRequestsRepo extends Mock implements OwnerRequestsRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const ChangeBankAccountInput(
        bankCode: 'VCB',
        bankName: 'Vietcombank',
        accountNumber: '1234567890',
        accountHolderName: 'NGUYEN MINH ANH',
        biometricReauthProof: 'proof',
      ),
    );
  });

  group('Fleet Domain & RBAC (FLEET_OWNER vs FLEET_STAFF)', () {
    const permissionPolicy = FleetPermissionPolicy();
    const complianceUseCase = EvaluateVehicleLegalComplianceUseCase();
    const onboardingUseCase = ValidateVehicleOnboardingUseCase();
    const deliveryFeeUseCase = CalculateDeliveryFeeUseCase();
    const maintenanceUseCase = EvaluateMaintenanceReminderUseCase();

    const fleetPolicy = FleetPolicyConfig(
      expiryAlertThresholdsDays: <int>[30, 15, 7],
      maxDeliveryRadiusKm: 20,
      maxDeliveryFeePerKm: Money.vnd(20000),
      maintenanceReminderDays: 14,
      maintenanceReminderKmBuffer: 500,
      minCarSeats: 4,
      maxCarSeats: 8,
    );

    final nowUtc = DateTime.utc(2026, 12, 13, 10);

    OwnerVehicle buildVehicle({
      VehicleOwnershipType ownership = VehicleOwnershipType.personal,
      VehicleFuelType fuel = VehicleFuelType.gasoline,
      double? batteryKwh,
      int seats = 5,
      List<VehicleLegalDocument>? docs,
      VehicleDeliveryConfig? delivery,
    }) {
      return OwnerVehicle(
        id: 'veh-1',
        licensePlate: '51K-123.45',
        make: 'VinFast',
        model: 'VF 8',
        year: 2025,
        transmission: VehicleTransmission.automatic,
        fuelType: fuel,
        seats: seats,
        batteryCapacityKwh: batteryKwh,
        ownershipType: ownership,
        approvalStatus: VehicleApprovalStatus.approved,
        dailyBaseRate: const Money.vnd(1200000),
        calendarHealthScore: 92,
        instantBookEnabled: true,
        deliveryConfig:
            delivery ??
            const VehicleDeliveryConfig(
              enabled: true,
              maxRadiusKm: 15,
              feePerKm: Money.vnd(15000),
              freeRadiusKm: 3,
            ),
        legalDocuments:
            docs ??
            <VehicleLegalDocument>[
              const VehicleLegalDocument(
                id: 'd1',
                type: VehicleLegalDocType.registration,
                documentNumberMasked: 'CV-1',
                uploaded: true,
              ),
              VehicleLegalDocument(
                id: 'd2',
                type: VehicleLegalDocType.inspectionCertificate,
                documentNumberMasked: 'DK-1',
                uploaded: true,
                expiresAtUtc: nowUtc.add(const Duration(days: 60)),
              ),
              VehicleLegalDocument(
                id: 'd3',
                type: VehicleLegalDocType.tndsInsurance,
                documentNumberMasked: 'TNDS-1',
                uploaded: true,
                expiresAtUtc: nowUtc.add(const Duration(days: 60)),
              ),
            ],
      );
    }

    test('FLEET_STAFF chỉ được xem/sửa lịch và bàn giao, khóa giá/tài chính/ngân hàng', () {
      expect(
        permissionPolicy.canPerform(
          FleetMemberRole.fleetStaff,
          OwnerModuleCapability.viewCalendar,
        ),
        isTrue,
      );
      expect(
        permissionPolicy.canPerform(
          FleetMemberRole.fleetStaff,
          OwnerModuleCapability.manageCalendarBlocks,
        ),
        isTrue,
      );
      expect(
        permissionPolicy.canPerform(
          FleetMemberRole.fleetStaff,
          OwnerModuleCapability.executeHandover,
        ),
        isTrue,
      );

      for (final locked in const <OwnerModuleCapability>[
        OwnerModuleCapability.managePricing,
        OwnerModuleCapability.viewEarningsAndTax,
        OwnerModuleCapability.manageBankSettings,
        OwnerModuleCapability.manageHolidayDeposit,
        OwnerModuleCapability.manageTrafficFines,
        OwnerModuleCapability.manageFleetStaff,
        OwnerModuleCapability.decideRequests,
      ]) {
        expect(
          permissionPolicy.canPerform(FleetMemberRole.fleetStaff, locked),
          isFalse,
        );
        expect(
          permissionPolicy
              .assertAuthorized(FleetMemberRole.fleetStaff, locked)
              .isFailure,
          isTrue,
        );
        expect(
          permissionPolicy.canPerform(FleetMemberRole.fleetOwner, locked),
          isTrue,
        );
      }

      expect(
        FleetMemberRole.fromApiValue('FLEET_STAFF'),
        FleetMemberRole.fleetStaff,
      );
      expect(
        FleetMemberRole.fromApiValue('unknown'),
        FleetMemberRole.fleetOwner,
      );
    });

    test('kiểm tra giấy tờ bắt buộc theo từng loại sở hữu và mốc cảnh báo 30/15/7d + tự ẩn', () {
      final mortgagedMissingBank = buildVehicle(
        ownership: VehicleOwnershipType.mortgaged,
      );
      final reportMortgaged = complianceUseCase(
        vehicle: mortgagedMissingBank,
        policy: fleetPolicy,
        nowUtc: nowUtc,
      );
      expect(
        reportMortgaged.missingDocTypes,
        contains(VehicleLegalDocType.bankMortgageReceipt),
      );
      expect(reportMortgaged.isCompliantForSubmission, isFalse);

      expect(
        complianceUseCase.requiredDocsFor(VehicleOwnershipType.authorized),
        contains(VehicleLegalDocType.notarizedAuthorization),
      );
      expect(
        complianceUseCase.requiredDocsFor(VehicleOwnershipType.corporate),
        contains(VehicleLegalDocType.corporateBusinessLicense),
      );

      // 25 ngày -> alert30Days; 10 ngày -> alert15Days; 4 ngày -> alert7Days; -1 ngày -> expiredAutoHidden
      final vehicleAlerts = buildVehicle(
        docs: <VehicleLegalDocument>[
          const VehicleLegalDocument(
            id: 'r',
            type: VehicleLegalDocType.registration,
            documentNumberMasked: 'CV',
            uploaded: true,
          ),
          VehicleLegalDocument(
            id: 'i',
            type: VehicleLegalDocType.inspectionCertificate,
            documentNumberMasked: 'DK',
            uploaded: true,
            expiresAtUtc: nowUtc.add(const Duration(days: 10)),
          ),
          VehicleLegalDocument(
            id: 't',
            type: VehicleLegalDocType.tndsInsurance,
            documentNumberMasked: 'TNDS',
            uploaded: true,
            expiresAtUtc: nowUtc.add(const Duration(days: 5)),
          ),
        ],
      );
      final alertReport = complianceUseCase(
        vehicle: vehicleAlerts,
        policy: fleetPolicy,
        nowUtc: nowUtc,
      );
      expect(
        alertReport.inspectionAlertLevel,
        DocumentExpiryAlertLevel.alert15Days,
      );
      expect(alertReport.tndsAlertLevel, DocumentExpiryAlertLevel.alert7Days);
      expect(alertReport.shouldAutoHide, isFalse);
      expect(alertReport.hasAnyWarning, isTrue);

      final expiredVehicle = buildVehicle(
        docs: <VehicleLegalDocument>[
          const VehicleLegalDocument(
            id: 'r',
            type: VehicleLegalDocType.registration,
            documentNumberMasked: 'CV',
            uploaded: true,
          ),
          VehicleLegalDocument(
            id: 'i',
            type: VehicleLegalDocType.inspectionCertificate,
            documentNumberMasked: 'DK',
            uploaded: true,
            expiresAtUtc: nowUtc.subtract(const Duration(hours: 2)),
          ),
          VehicleLegalDocument(
            id: 't',
            type: VehicleLegalDocType.tndsInsurance,
            documentNumberMasked: 'TNDS',
            uploaded: true,
            expiresAtUtc: nowUtc.add(const Duration(days: 25)),
          ),
        ],
      );
      final expiredReport = complianceUseCase(
        vehicle: expiredVehicle,
        policy: fleetPolicy,
        nowUtc: nowUtc,
      );
      expect(expiredReport.shouldAutoHide, isTrue);
      expect(
        expiredReport.inspectionAlertLevel,
        DocumentExpiryAlertLevel.expiredAutoHidden,
      );
      expect(
        expiredReport.tndsAlertLevel,
        DocumentExpiryAlertLevel.alert30Days,
      );
    });

    test('ValidateVehicleOnboardingUseCase chặn xe máy, EV thiếu kWh, phí vượt trần và FLEET_STAFF', () {
      final motorbike = buildVehicle(seats: 2);
      expect(
        onboardingUseCase(
          vehicle: motorbike,
          actorRole: FleetMemberRole.fleetOwner,
          policy: fleetPolicy,
          nowUtc: nowUtc,
        ).isFailure,
        isTrue,
      );

      final evMissingKwh = buildVehicle(
        fuel: VehicleFuelType.ev,
        batteryKwh: null,
      );
      expect(evMissingKwh.vGreenFreeChargingBadgeAllowed, isFalse);
      expect(
        onboardingUseCase(
          vehicle: evMissingKwh,
          actorRole: FleetMemberRole.fleetOwner,
          policy: fleetPolicy,
          nowUtc: nowUtc,
        ).isFailure,
        isTrue,
      );

      final validEv = buildVehicle(fuel: VehicleFuelType.ev, batteryKwh: 87.7);
      expect(
        onboardingUseCase(
          vehicle: validEv,
          actorRole: FleetMemberRole.fleetOwner,
          policy: fleetPolicy,
          nowUtc: nowUtc,
        ).isSuccess,
        isTrue,
      );
      expect(
        onboardingUseCase(
          vehicle: validEv,
          actorRole: FleetMemberRole.fleetStaff,
          policy: fleetPolicy,
          nowUtc: nowUtc,
        ).isFailure,
        isTrue,
      );
    });

    test('CalculateDeliveryFeeUseCase & EvaluateMaintenanceReminderUseCase tính đúng', () {
      const config = VehicleDeliveryConfig(
        enabled: true,
        maxRadiusKm: 15,
        feePerKm: Money.vnd(15000),
        freeRadiusKm: 3,
      );
      final freeRes = deliveryFeeUseCase(
        distanceKm: 2.5,
        config: config,
        policy: fleetPolicy,
      );
      expect(freeRes.when(success: (m) => m, failure: (_) => null), Money.zero);

      final paidRes = deliveryFeeUseCase(
        distanceKm: 8.2,
        config: config,
        policy: fleetPolicy,
      );
      // ceil(8.2 - 3) = 6 km * 15000 = 90000
      expect(
        paidRes.when(success: (m) => m, failure: (_) => null),
        const Money.vnd(90000),
      );

      expect(
        deliveryFeeUseCase(
          distanceKm: 18,
          config: config,
          policy: fleetPolicy,
        ).isFailure,
        isTrue,
      );

      final dueSoon = maintenanceUseCase(
        schedule: VehicleMaintenanceSchedule(
          currentOdoKm: 14700,
          nextServiceOdoKm: 15000,
          nextServiceDueAtUtc: nowUtc.add(const Duration(days: 20)),
        ),
        policy: fleetPolicy,
        nowUtc: nowUtc,
      );
      expect(dueSoon.isDueSoon, isTrue);
      expect(dueSoon.isOverdue, isFalse);

      final overdue = maintenanceUseCase(
        schedule: VehicleMaintenanceSchedule(
          currentOdoKm: 15200,
          nextServiceOdoKm: 15000,
          nextServiceDueAtUtc: nowUtc.add(const Duration(days: 5)),
        ),
        policy: fleetPolicy,
        nowUtc: nowUtc,
      );
      expect(overdue.isOverdue, isTrue);
    });
  });

  group('Onboarding VNeID & 72h Bank Change Payout Lock', () {
    const validator = ValidateOwnerOnboardingUseCase();
    const lockEvaluator = EvaluatePayoutLockUseCase();
    const policy = OwnerOnboardingPolicy(bankChangePayoutLockHours: 72);
    final nowUtc = DateTime.utc(2026, 12, 13, 10);

    final baseProfile = OwnerOnboardingProfile(
      userId: 'u1',
      ekycFullName: 'NGUYỄN MINH ANH',
      ekycNfcVerified: true,
      vneidStatus: VneidVerificationStatus.verified,
      onboardingStatus: OwnerOnboardingStatus.approved,
      bankAccount: OwnerBankAccount(
        bankCode: 'VCB',
        bankName: 'Vietcombank',
        maskedAccountNumber: '102***8899',
        accountHolderName: 'NGUYEN MINH ANH',
        matchesEkycName: true,
        updatedAtUtc: nowUtc.subtract(const Duration(days: 5)),
      ),
    );

    test(
      'so khớp tên tiếng Việt không dấu/khoảng trắng và kiểm tra MST/CCCD',
      () {
        expect(
          validator.doesBankHolderMatchEkyc(
            ekycFullName: 'Nguyễn  Minh   Ánh',
            bankAccountHolderName: 'NGUYEN MINH ANH',
          ),
          isTrue,
        );
        expect(
          validator.doesBankHolderMatchEkyc(
            ekycFullName: 'Đặng Quốc Đạt',
            bankAccountHolderName: 'DANG QUOC DAT',
          ),
          isTrue,
        );
        expect(
          validator.doesBankHolderMatchEkyc(
            ekycFullName: 'Nguyễn Minh Anh',
            bankAccountHolderName: 'TRAN VAN B',
          ),
          isFalse,
        );

        expect(validator.isValidTaxId('0312345678'), isTrue);
        expect(validator.isValidTaxId('0312345678-001'), isTrue);
        expect(validator.isValidTaxId('079095891234'), isTrue);
        expect(validator.isValidTaxId('12345'), isFalse);

        final okSub = validator.validateSubmission(
          currentProfile: baseProfile,
          input: const SubmitVneidOnboardingInput(
            vneidSessionToken: 'vneid_token_valid_123',
            taxId: '079095891234',
            bankCode: 'VCB',
            bankName: 'Vietcombank',
            bankAccountNumber: '1020048899',
            bankAccountHolderName: 'NGUYEN MINH ANH',
          ),
        );
        expect(okSub.isSuccess, isTrue);

        final mismatchSub = validator.validateSubmission(
          currentProfile: baseProfile,
          input: const SubmitVneidOnboardingInput(
            vneidSessionToken: 'vneid_token_valid_123',
            taxId: '079095891234',
            bankCode: 'VCB',
            bankName: 'Vietcombank',
            bankAccountNumber: '1020048899',
            bankAccountHolderName: 'LE THI KHAC',
          ),
        );
        expect(mismatchSub.isFailure, isTrue);
      },
    );

    test('ChangePrimaryBankAccountUseCase bắt buộc sinh trắc, khóa FLEET_STAFF và áp 72h lock', () async {
      final repo = _MockOnboardingRepo();
      final bio = _MockBiometricGateway();
      final useCase = ChangePrimaryBankAccountUseCase(
        repository: repo,
        biometricGateway: bio,
      );

      final staffBlocked = await useCase(
        actorRole: FleetMemberRole.fleetStaff,
        profile: baseProfile,
        bankCode: 'TCB',
        bankName: 'Techcombank',
        accountNumber: '19036888999',
        accountHolderName: 'NGUYEN MINH ANH',
        idempotencyKey: 'key-1',
      );
      expect(staffBlocked.isFailure, isTrue);
      verifyNever(
        () => bio.authenticateForBankChange(
          localizedReason: any(named: 'localizedReason'),
        ),
      );

      when(
        () => bio.authenticateForBankChange(
          localizedReason: any(named: 'localizedReason'),
        ),
      ).thenAnswer(
        (_) async => const BiometricReauthResult(
          authenticated: false,
          errorMessage: 'Đã hủy sinh trắc',
        ),
      );
      final bioFailed = await useCase(
        actorRole: FleetMemberRole.fleetOwner,
        profile: baseProfile,
        bankCode: 'TCB',
        bankName: 'Techcombank',
        accountNumber: '19036888999',
        accountHolderName: 'NGUYEN MINH ANH',
        idempotencyKey: 'key-2',
      );
      expect(bioFailed.isFailure, isTrue);

      final unlockAt = lockEvaluator.computeNextUnlockUtc(
        changedAtUtc: nowUtc,
        policy: policy,
      );
      when(
        () => bio.authenticateForBankChange(
          localizedReason: any(named: 'localizedReason'),
        ),
      ).thenAnswer(
        (_) async => const BiometricReauthResult(
          authenticated: true,
          proofToken: 'proof_ok',
        ),
      );
      when(
        () => repo.updatePrimaryBankAccount(
          any(),
          idempotencyKey: any(named: 'idempotencyKey'),
        ),
      ).thenAnswer(
        (_) async => Success<OwnerBankAccount>(
          OwnerBankAccount(
            bankCode: 'TCB',
            bankName: 'Techcombank',
            maskedAccountNumber: '190***8999',
            accountHolderName: 'NGUYEN MINH ANH',
            matchesEkycName: true,
            updatedAtUtc: nowUtc,
            payoutLockedUntilUtc: unlockAt,
          ),
        ),
      );

      final success = await useCase(
        actorRole: FleetMemberRole.fleetOwner,
        profile: baseProfile,
        bankCode: 'TCB',
        bankName: 'Techcombank',
        accountNumber: '19036888999',
        accountHolderName: 'NGUYEN MINH ANH',
        idempotencyKey: 'key-3',
      );
      expect(success.isSuccess, isTrue);

      final lockStatus = lockEvaluator(
        payoutLockedUntilUtc: unlockAt,
        serverNowUtc: nowUtc.add(const Duration(hours: 2)),
      );
      expect(lockStatus.isLocked, isTrue);
      expect(lockStatus.remaining.inHours, 70);

      final unlockedStatus = lockEvaluator(
        payoutLockedUntilUtc: unlockAt,
        serverNowUtc: nowUtc.add(const Duration(hours: 73)),
      );
      expect(unlockedStatus.isLocked, isFalse);
    });
  });

  group('Requests SLA 15m + Night Window & Idempotency', () {
    const slaEvaluator = EvaluateRequestSlaUseCase();
    const policy = RequestSlaPolicy(
      approvalSlaMinutes: 15,
      urgentThresholdMinutes: 5,
      nightWindowStartHourVn: 22,
      nightWindowEndHourVn: 7,
    );

    OwnerBookingRequest buildRequest(DateTime createdAtUtc) {
      return OwnerBookingRequest(
        bookingId: 'bk-1',
        vehicleId: 'v-1',
        vehicleTitle: 'VF 8',
        licensePlate: '51K-882.19',
        renterDisplayName: 'Lê Nam',
        renterKycVerified: true,
        renterLicenseClass: 'B',
        startAtUtc: createdAtUtc.add(const Duration(days: 1)),
        endAtUtc: createdAtUtc.add(const Duration(days: 3)),
        createdAtUtc: createdAtUtc,
        rentalBase: const Money.vnd(2400000),
        ownerEstimatedNet: const Money.vnd(1800000),
        deliveryRequested: false,
        status: OwnerRequestStatus.pendingApproval,
      );
    }

    test('đếm ngược 15p khung ngày, cảnh báo gấp, hết hạn và tạm dừng khung đêm UTC+7', () {
      // 10:00 giờ VN = 03:00 UTC
      final dayCreated = DateTime.utc(2026, 12, 13, 3, 0);
      final reqDay = buildRequest(dayCreated);

      final active = slaEvaluator(
        request: reqDay,
        policy: policy,
        serverNowUtc: dayCreated.add(const Duration(minutes: 6)),
      );
      expect(active.status, RequestSlaStatus.active);
      expect(active.remaining.inMinutes, 9);

      final urgent = slaEvaluator(
        request: reqDay,
        policy: policy,
        serverNowUtc: dayCreated.add(const Duration(minutes: 12)),
      );
      expect(urgent.status, RequestSlaStatus.urgent);

      final expired = slaEvaluator(
        request: reqDay,
        policy: policy,
        serverNowUtc: dayCreated.add(const Duration(minutes: 16)),
      );
      expect(expired.status, RequestSlaStatus.expired);
      expect(expired.isExpired, isTrue);

      // 23:00 giờ VN = 16:00 UTC -> deadline hiệu lực phải là 07:15 giờ VN ngày hôm sau (= 00:15 UTC)
      final nightCreated = DateTime.utc(2026, 12, 13, 16, 0);
      final reqNight = buildRequest(nightCreated);
      final nightSnapshot = slaEvaluator(
        request: reqNight,
        policy: policy,
        serverNowUtc: nightCreated.add(const Duration(minutes: 30)),
      );
      expect(nightSnapshot.status, RequestSlaStatus.nightPaused);
      expect(nightSnapshot.isNightWindowActive, isTrue);
      expect(
        nightSnapshot.effectiveDeadlineUtc,
        DateTime.utc(2026, 12, 14, 0, 15),
      );
    });

    test(
      'DecideBookingRequestUseCase kiểm tra quyền, quá hạn và lý do từ chối',
      () async {
        final repo = _MockRequestsRepo();
        final useCase = DecideBookingRequestUseCase(repository: repo);
        final dayCreated = DateTime.utc(2026, 12, 13, 3, 0);
        final req = buildRequest(dayCreated);

        final expiredRes = await useCase.approve(
          request: req,
          actorRole: FleetMemberRole.fleetOwner,
          policy: policy,
          serverNowUtc: dayCreated.add(const Duration(minutes: 20)),
          idempotencyKey: 'idem-1',
        );
        expect(expiredRes.isFailure, isTrue);

        when(
          () =>
              repo.approveRequest(bookingId: 'bk-1', idempotencyKey: 'idem-2'),
        ).thenAnswer(
          (_) async => Success<OwnerBookingRequest>(
            req.copyWith(status: OwnerRequestStatus.approved),
          ),
        );
        final okApprove = await useCase.approve(
          request: req,
          actorRole: FleetMemberRole.fleetOwner,
          policy: policy,
          serverNowUtc: dayCreated.add(const Duration(minutes: 5)),
          idempotencyKey: 'idem-2',
        );
        expect(okApprove.isSuccess, isTrue);

        final shortReasonReject = await useCase.reject(
          request: req,
          actorRole: FleetMemberRole.fleetOwner,
          reason: 'bận',
          idempotencyKey: 'idem-3',
        );
        expect(shortReasonReject.isFailure, isTrue);
      },
    );
  });

  group('Calendar Health, 2-Tap Buffer Overlap & Pricing BR-03 Caps', () {
    const calHealthUseCase = EvaluateCalendarHealthUseCase();
    const blockValidator = ValidateCalendarBlockUseCase();
    const bufferValidator = ValidateBufferMinutesUseCase();
    const presetValidator = ValidatePresetPricingUseCase();
    const surchargeValidator = ValidateSurchargeSettingsUseCase();

    const calPolicy = CalendarPolicyConfig(
      defaultBufferMinutes: 120,
      minBufferMinutes: 30,
      maxBufferMinutes: 360,
      instantBookMinHealthScore: 85,
      maxCancellationRatePercent: 3.0,
      staleCalendarHoursThreshold: 48,
    );

    const pricingPolicy = PricingPolicyConfig(
      minDailyRate: Money.vnd(400000),
      maxDailyRate: Money.vnd(10000000),
      weekendMaxMultiplier: 1.3,
      holidayMaxMultiplier: 1.8,
      kmLimitMinPerDay: 300,
      kmLimitMaxPerDay: 500,
      overKmRateCap: Money.vnd(5000),
      lateHourlyRateCap: Money.vnd(150000),
      cleaningFeeCap: Money.vnd(500000),
      lateGraceMinutes: 30,
      lateFullDayThresholdHours: 5,
      maxDeliveryFeePerKm: Money.vnd(20000),
    );

    final nowUtc = DateTime.utc(2026, 12, 13, 10);

    test(
      'BR-12 Calendar Health & chặn chồng lấn có tính thời gian đệm (buffer)',
      () {
        final schedule = VehicleCalendarSchedule(
          vehicleId: 'v-1',
          vehicleTitle: 'VF 8',
          licensePlate: '51K-882.19',
          bufferMinutes: 120,
          calendarHealthScore: 92,
          cancellationRatePercent: 1.0,
          lastCalendarUpdatedAtUtc: nowUtc.subtract(const Duration(hours: 2)),
          instantBookEnabled: true,
          blocks: <VehicleCalendarBlock>[
            VehicleCalendarBlock(
              id: 'b-1',
              vehicleId: 'v-1',
              startAtUtc: DateTime.utc(2026, 12, 15, 8),
              endAtUtc: DateTime.utc(2026, 12, 16, 8),
              reason: CalendarBlockReason.platformBooking,
              syncStatus: CalendarSyncStatus.synced,
              createdAtUtc: nowUtc,
            ),
          ],
        );

        final healthy = calHealthUseCase(
          schedule: schedule,
          policy: calPolicy,
          serverNowUtc: nowUtc,
        );
        expect(healthy.instantBookEligible, isTrue);

        final unhealthy = calHealthUseCase(
          schedule: schedule.copyWith(
            calendarHealthScore: 70,
            cancellationRatePercent: 5.0,
            lastCalendarUpdatedAtUtc: nowUtc.subtract(
              const Duration(hours: 72),
            ),
          ),
          policy: calPolicy,
          serverNowUtc: nowUtc,
        );
        expect(unhealthy.instantBookEligible, isFalse);
        expect(unhealthy.blockingReasons.length, 3);

        // Kết thúc khối cũ ở 08:00, đệm 120p -> bắt đầu ở 09:00 bị xung đột!
        expect(
          blockValidator(
            schedule: schedule,
            startAtUtc: DateTime.utc(2026, 12, 16, 9),
            endAtUtc: DateTime.utc(2026, 12, 17, 9),
            actorRole: FleetMemberRole.fleetStaff,
          ).isFailure,
          isTrue,
        );

        // Bắt đầu từ 12:00 trở đi (cách >= 2*buffer) -> hợp lệ cho cả FLEET_STAFF!
        expect(
          blockValidator(
            schedule: schedule,
            startAtUtc: DateTime.utc(2026, 12, 16, 13),
            endAtUtc: DateTime.utc(2026, 12, 17, 13),
            actorRole: FleetMemberRole.fleetStaff,
          ).isSuccess,
          isTrue,
        );

        expect(
          bufferValidator(
            bufferMinutes: 180,
            policy: pricingPolicy.lateGraceMinutes == 30
                ? calPolicy
                : calPolicy,
            actorRole: FleetMemberRole.fleetOwner,
          ).isSuccess,
          isTrue,
        );
        expect(
          bufferValidator(
            bufferMinutes: 10,
            policy: calPolicy,
            actorRole: FleetMemberRole.fleetOwner,
          ).isFailure,
          isTrue,
        );
      },
    );

    test('ValidatePresetPricingUseCase & ValidateSurchargeSettingsUseCase giữ đúng trần BR-03 & SystemConfig', () {
      final preset = VehiclePresetPricing(
        vehicleId: 'v-1',
        vehicleTitle: 'VF 8',
        licensePlate: '51K-882.19',
        weekdayRate: const Money.vnd(1000000),
        weekendRate: const Money.vnd(1250000),
        holidayRate: const Money.vnd(1800000),
        lockedActiveBookingsCount: 2,
        updatedAtUtc: nowUtc,
      );
      expect(
        presetValidator(
          pricing: preset,
          policy: pricingPolicy,
          actorRole: FleetMemberRole.fleetOwner,
        ).isSuccess,
        isTrue,
      );

      // Vượt trần Lễ Tết (1.8x = 1.800.000đ) -> bị chặn!
      expect(
        presetValidator(
          pricing: preset.copyWith(holidayRate: const Money.vnd(1850000)),
          policy: pricingPolicy,
          actorRole: FleetMemberRole.fleetOwner,
        ).isFailure,
        isTrue,
      );

      // FLEET_STAFF bị chặn sửa giá!
      expect(
        presetValidator(
          pricing: preset,
          policy: pricingPolicy,
          actorRole: FleetMemberRole.fleetStaff,
        ).isFailure,
        isTrue,
      );

      const surcharges = VehicleSurchargeSettings(
        vehicleId: 'v-1',
        dailyKmLimit: 350,
        overKmRate: Money.vnd(5000),
        lateHourlyRate: Money.vnd(150000),
        cleaningFee: Money.vnd(400000),
        deliveryFeePerKm: Money.vnd(15000),
      );
      expect(
        surchargeValidator(
          settings: surcharges,
          policy: pricingPolicy,
          actorRole: FleetMemberRole.fleetOwner,
        ).isSuccess,
        isTrue,
      );
      expect(
        surchargeValidator(
          settings: surcharges.copyWith(overKmRate: const Money.vnd(6000)),
          policy: pricingPolicy,
          actorRole: FleetMemberRole.fleetOwner,
        ).isFailure,
        isTrue,
      );
      expect(
        surchargeValidator(
          settings: surcharges.copyWith(cleaningFee: const Money.vnd(600000)),
          policy: pricingPolicy,
          actorRole: FleetMemberRole.fleetOwner,
        ).isFailure,
        isTrue,
      );
    });
  });

  group('Earnings & Tax ND 117/2025, Holiday Deposit BR-02, Fines BR-08 & Dashboard', () {
    const settlementUseCase = ComputeOwnerTripSettlementUseCase();
    const holidayUseCase = EvaluateHolidayAvailabilityUseCase();
    const fineMatcher = MatchFineToBookingUseCase();
    const fineOffsetUseCase = CalculateFineHoldOffsetUseCase();
    const fineValidator = ValidateTrafficFineSubmissionUseCase();
    const dashboardUseCase = BuildOwnerDashboardSummaryUseCase();

    final nowUtc = DateTime.utc(2026, 12, 13, 10);

    test('ComputeOwnerTripSettlementUseCase tính chính xác từng VND theo BRS §5.1 & thay đổi động theo SystemConfig', () {
      const policy = OwnerEarningsPolicy(
        vatRate: 0.05,
        pitRate: 0.05,
        ownerCommissionRate: 0.06,
        newOwnerReserveRate: 0.10,
        newOwnerReserveHoldDays: 30,
        trustedOwnerReserveRate: 0.03,
        trustedOwnerReserveHoldDays: 30,
        reserveCap: Money.vnd(10000000),
        settlementWindowHours: 24,
        bankChangePayoutLockHours: 72,
      );

      final stNew = settlementUseCase(
        bookingId: 'BK-1',
        vehicleTitle: 'VF 8',
        tripPeriodLabel: '3 ngày',
        completedAtUtc: nowUtc,
        rentalBase: const Money.vnd(3000000),
        deliveryFee: const Money.vnd(200000),
        trustTier: OwnerTrustTier.newOwner,
        policy: policy,
        existingNegativeBalance: const Money.vnd(150000),
        payoutStatus: TripPayoutStatus.scheduledTPlus1,
      );

      // Owner_Gross = 3,200,000; Tax 10% = 320,000 (160k VAT + 160k PIT);
      // Commission 6% * R (3,000,000) = 180,000; Reserve 10% * 3,200,000 = 320,000;
      // Pre-offset = 2,380,000; Offset = 150,000 -> Net = 2,230,000
      expect(stNew.ownerGross, const Money.vnd(3200000));
      expect(stNew.vatWithheld, const Money.vnd(160000));
      expect(stNew.pitWithheld, const Money.vnd(160000));
      expect(stNew.taxWithheldTotal, const Money.vnd(320000));
      expect(stNew.platformCommission, const Money.vnd(180000));
      expect(stNew.rollingReserveHeld, const Money.vnd(320000));
      expect(stNew.negativeBalanceOffset, const Money.vnd(150000));
      expect(stNew.netPayout, const Money.vnd(2230000));

      // Chủ xe uy tín: Rolling Reserve = 3%
      final stTrusted = settlementUseCase(
        bookingId: 'BK-2',
        vehicleTitle: 'VF 8',
        tripPeriodLabel: '3 ngày',
        completedAtUtc: nowUtc,
        rentalBase: const Money.vnd(3000000),
        deliveryFee: const Money.vnd(200000),
        trustTier: OwnerTrustTier.trustedOwner,
        policy: policy,
        existingNegativeBalance: Money.zero,
        payoutStatus: TripPayoutStatus.scheduledTPlus1,
      );
      expect(stTrusted.rollingReserveHeld, const Money.vnd(96000));
      expect(stTrusted.netPayout, const Money.vnd(2604000));
    });

    test('Holiday Commitment Deposit BR-02 chặn mở lịch Lễ khi chưa giữ đủ tiền tại TGTT', () {
      const policy = HolidayDepositPolicy(
        requiredDepositPerVehicle: Money.vnd(3000000),
        ownerCancelDepositPenaltyRate: 1.0,
        ownerCancelPenaltyCap: Money.vnd(5000000),
        releaseDaysAfterHoliday: 7,
      );

      final period = HolidayPeriodSlot(
        id: 'TET-2027',
        name: 'Tết 2027',
        startAtUtc: DateTime.utc(2027, 2, 4),
        endAtUtc: DateTime.utc(2027, 2, 14),
        calendarOpen: false,
      );

      final notDeposited = HolidayCommitmentDeposit(
        id: 'hd-1',
        ownerId: 'u1',
        period: period,
        vehicleCount: 2,
        requiredAmount: const Money.vnd(6000000),
        heldAmount: Money.zero,
        deductedPenaltyAmount: Money.zero,
        status: HolidayDepositStatus.notDeposited,
        tgttAccountReference: 'VA-1',
      );
      expect(
        holidayUseCase
            .assertCanToggleHolidayCalendar(
              deposit: notDeposited,
              policy: policy,
              actorRole: FleetMemberRole.fleetOwner,
              open: true,
            )
            .isFailure,
        isTrue,
      );

      final activeFull = notDeposited.copyWith(
        heldAmount: const Money.vnd(6000000),
        status: HolidayDepositStatus.activeHeldAtTgtt,
        releaseEligibleAtUtc: DateTime.utc(2027, 2, 21),
      );
      expect(
        holidayUseCase
            .assertCanToggleHolidayCalendar(
              deposit: activeFull,
              policy: policy,
              actorRole: FleetMemberRole.fleetOwner,
              open: true,
            )
            .isSuccess,
        isTrue,
      );
      expect(
        holidayUseCase
            .assertCanToggleHolidayCalendar(
              deposit: activeFull,
              policy: policy,
              actorRole: FleetMemberRole.fleetStaff,
              open: true,
            )
            .isFailure,
        isTrue,
      );
      expect(
        holidayUseCase
            .assertCanRequestRefund(
              deposit: activeFull,
              actorRole: FleetMemberRole.fleetOwner,
              serverNowUtc: DateTime.utc(2027, 2, 18),
            )
            .isFailure,
        isTrue,
      );
      expect(
        holidayUseCase
            .assertCanRequestRefund(
              deposit: activeFull,
              actorRole: FleetMemberRole.fleetOwner,
              serverNowUtc: DateTime.utc(2027, 2, 22),
            )
            .isSuccess,
        isTrue,
      );
    });

    test('Traffic Fines Center BR-08 tự khớp [start_at, end_at], tính bù trừ Fine_Hold_30d & lưu >= 12 tháng', () {
      final window = OwnerBookingFineWindow(
        bookingId: 'BK-8810',
        vehicleId: 'v-1',
        licensePlate: '51K-882.19',
        vehicleTitle: 'VF 8',
        renterDisplayName: 'Nguyễn Quốc Bảo',
        startAtUtc: DateTime.utc(2026, 12, 1, 8),
        endAtUtc: DateTime.utc(2026, 12, 4, 8),
        fineHold30dRemaining: const Money.vnd(2000000),
        fineHoldExpiresAtUtc: DateTime.utc(2027, 1, 3, 8),
      );

      final matched = fineMatcher(
        licensePlate: '51k 88219',
        violationAtUtc: DateTime.utc(2026, 12, 2, 15, 30),
        candidateWindows: <OwnerBookingFineWindow>[window],
      );
      expect(matched?.bookingId, 'BK-8810');

      final unmatched = fineMatcher(
        licensePlate: '51K-882.19',
        violationAtUtc: DateTime.utc(2026, 12, 5, 1),
        candidateWindows: <OwnerBookingFineWindow>[window],
      );
      expect(unmatched, isNull);

      final offset = fineOffsetUseCase(
        fineAmount: const Money.vnd(2500000),
        bookingWindow: window,
        serverNowUtc: DateTime.utc(2026, 12, 15),
      );
      expect(offset.holdActive, isTrue);
      expect(offset.offsetFromFineHold, const Money.vnd(2000000));
      expect(offset.remainingFineHoldAfterOffset, Money.zero);
      expect(offset.uncoveredBalanceToCollect, const Money.vnd(500000));

      final expiredOffset = fineOffsetUseCase(
        fineAmount: const Money.vnd(1000000),
        bookingWindow: window,
        serverNowUtc: DateTime.utc(2027, 1, 5),
      );
      expect(expiredOffset.holdActive, isFalse);
      expect(expiredOffset.offsetFromFineHold, Money.zero);

      final retention = fineValidator.computeRetentionUntilUtc(
        generatedAtUtc: DateTime.utc(2026, 12, 13),
        policy: const FinesPolicyConfig(
          depositHoldAmount: Money.vnd(2000000),
          depositHoldDays: 30,
          evidenceRetentionMonths:
              6, // Phải tự kẹp tối thiểu >= 12 tháng theo NĐ 168
        ),
      );
      expect(retention, DateTime.utc(2027, 12, 13));
    });

    test('BuildOwnerDashboardSummaryUseCase ẩn hoàn toàn số liệu tài chính đối với FLEET_STAFF', () {
      const earnings = OwnerEarningsSummary(
        ownerId: 'u1',
        trustTier: OwnerTrustTier.newOwner,
        pendingEarnings: Money.vnd(5500000),
        reconciliationBalance: Money.vnd(8000000),
        negativeBalance: Money.zero,
        rollingReserveHeld: Money.vnd(800000),
        totalTaxWithheld: Money.vnd(900000),
        holidayDepositHeld: Money.vnd(3000000),
        payoutCycleCode: 'T+1_AFTER_24H_WINDOW',
        primaryBankMasked: 'VCB 102***8899',
        statements: <TripEarningsStatement>[],
      );

      final staffSummary = dashboardUseCase(
        activeFleetRole: FleetMemberRole.fleetStaff,
        onboardingStatus: OwnerOnboardingStatus.approved,
        todayTrips: const <OwnerTodayTrip>[],
        vehicles: const <OwnerVehicle>[],
        requests: const <OwnerBookingRequest>[],
        schedules: const <VehicleCalendarSchedule>[],
        fines: const <TrafficFineCase>[],
        holidayDeposits: const <HolidayCommitmentDeposit>[],
        earningsSummary: earnings,
        fleetPolicy: const FleetPolicyConfig(
          expiryAlertThresholdsDays: <int>[30, 15, 7],
          maxDeliveryRadiusKm: 20,
          maxDeliveryFeePerKm: Money.vnd(20000),
          maintenanceReminderDays: 14,
          maintenanceReminderKmBuffer: 500,
          minCarSeats: 4,
          maxCarSeats: 8,
        ),
        requestSlaPolicy: const RequestSlaPolicy(
          approvalSlaMinutes: 15,
          urgentThresholdMinutes: 5,
          nightWindowStartHourVn: 22,
          nightWindowEndHourVn: 7,
        ),
        calendarPolicy: const CalendarPolicyConfig(
          defaultBufferMinutes: 120,
          minBufferMinutes: 30,
          maxBufferMinutes: 360,
          instantBookMinHealthScore: 85,
          maxCancellationRatePercent: 3.0,
          staleCalendarHoursThreshold: 48,
        ),
        serverNowUtc: nowUtc,
      );

      expect(staffSummary.canViewFinanceSummary, isFalse);
      expect(staffSummary.pendingEarnings, Money.zero);
      expect(staffSummary.reconciliationBalance, Money.zero);
      expect(staffSummary.rollingReserveHeld, Money.zero);
    });
  });
}
