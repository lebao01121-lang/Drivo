import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/core/config/system_config_provider.dart';
import 'package:drivo_app/features/owner/calendar/application/calendar_controller.dart';
import 'package:drivo_app/features/owner/calendar/data/owner_calendar_drift_store.dart';
import 'package:drivo_app/features/owner/calendar/domain/calendar_entities.dart';
import 'package:drivo_app/features/owner/dashboard/application/dashboard_controller.dart';
import 'package:drivo_app/features/owner/earnings_tax/application/earnings_controller.dart';
import 'package:drivo_app/features/owner/fines_center/application/fines_controller.dart';
import 'package:drivo_app/features/owner/fines_center/domain/fines_entities.dart';
import 'package:drivo_app/features/owner/fleet/application/fleet_controller.dart';
import 'package:drivo_app/features/owner/fleet/domain/fleet_entities.dart';
import 'package:drivo_app/features/owner/fleet/domain/fleet_role.dart';
import 'package:drivo_app/features/owner/holiday_deposit/application/holiday_deposit_controller.dart';
import 'package:drivo_app/features/owner/holiday_deposit/domain/holiday_deposit_entities.dart';
import 'package:drivo_app/features/owner/onboarding_vneid/application/onboarding_controller.dart';
import 'package:drivo_app/features/owner/onboarding_vneid/data/onboarding_repository_impl.dart';
import 'package:drivo_app/features/owner/onboarding_vneid/domain/onboarding_entities.dart';
import 'package:drivo_app/features/owner/onboarding_vneid/domain/onboarding_repository.dart';
import 'package:drivo_app/features/owner/pricing/application/pricing_controller.dart';
import 'package:drivo_app/features/owner/requests/application/requests_controller.dart';
import 'package:drivo_app/features/owner/requests/domain/request_entities.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockBiometricGateway extends Mock implements BiometricReauthGateway {}

ProviderContainer _createOwnerContainer({
  BiometricReauthGateway? biometricGateway,
}) {
  return ProviderContainer(
    overrides: [
      ownerCalendarLocalStoreProvider.overrideWithValue(
        InMemoryOwnerCalendarStore(),
      ),
      if (biometricGateway != null)
        biometricReauthGatewayProvider.overrideWithValue(biometricGateway),
    ],
  );
}

void main() {
  group('Owner Application Notifiers (Riverpod 3.x autoDispose)', () {
    test('OwnerFleetController + OwnerActiveFleetRoleNotifier quản lý xe, bảo dưỡng, giao xe và nhân viên', () async {
      final container = _createOwnerContainer();
      addTearDown(container.dispose);

      final sub = container.listen(ownerFleetControllerProvider, (_, _) {});
      addTearDown(sub.close);

      final notifier = container.read(ownerFleetControllerProvider.notifier);
      await notifier.loadFleet();

      final initial = container.read(ownerFleetControllerProvider);
      expect(initial.vehicles.length, greaterThanOrEqualTo(3));
      expect(initial.organization, isNotNull);
      expect(initial.canManageVehicles, isTrue);

      final feeRes = notifier.estimateDeliveryFee(
        distanceKm: 6,
        config: initial.vehicles.first.deliveryConfig,
      );
      expect(feeRes.isSuccess, isTrue);

      final updateDelRes = await notifier.updateDeliveryConfig(
        vehicleId: initial.vehicles.first.id,
        config: const VehicleDeliveryConfig(
          enabled: true,
          maxRadiusKm: 12,
          feePerKm: Money.vnd(14000),
          freeRadiusKm: 2,
        ),
      );
      expect(updateDelRes.isSuccess, isTrue);

      final maintRes = await notifier.recordMaintenance(
        vehicleId: initial.vehicles.first.id,
        schedule: VehicleMaintenanceSchedule(
          currentOdoKm: 15100,
          nextServiceOdoKm: 20000,
          nextServiceDueAtUtc: DateTime.now().toUtc().add(
            const Duration(days: 90),
          ),
        ),
      );
      expect(maintRes.isSuccess, isTrue);

      final inviteRes = await notifier.inviteFleetStaff(
        fullName: 'Phạm Văn Bảo',
        phoneNumber: '0912345678',
      );
      expect(inviteRes.isSuccess, isTrue);
      final invitedId = inviteRes.when(
        success: (m) => m.id,
        failure: (_) => '',
      );
      expect((await notifier.removeFleetStaff(invitedId)).isSuccess, isTrue);

      // Kiểm thử submitNewVehicle hợp lệ & không hợp lệ + updateDeliveryConfig vượt trần
      final nowUtc = DateTime.now().toUtc();
      final newCar = OwnerVehicle(
        id: 'veh-new-01',
        licensePlate: '51L-999.11',
        make: 'Mazda',
        model: 'CX-5',
        year: 2025,
        transmission: VehicleTransmission.automatic,
        fuelType: VehicleFuelType.gasoline,
        seats: 5,
        ownershipType: VehicleOwnershipType.personal,
        approvalStatus: VehicleApprovalStatus.draft,
        dailyBaseRate: const Money.vnd(1100000),
        calendarHealthScore: 95,
        instantBookEnabled: false,
        deliveryConfig: const VehicleDeliveryConfig(
          enabled: true,
          maxRadiusKm: 10,
          feePerKm: Money.vnd(15000),
          freeRadiusKm: 2,
        ),
        legalDocuments: <VehicleLegalDocument>[
          const VehicleLegalDocument(
            id: 'd-reg',
            type: VehicleLegalDocType.registration,
            documentNumberMasked: 'CV-999',
            uploaded: true,
          ),
          VehicleLegalDocument(
            id: 'd-insp',
            type: VehicleLegalDocType.inspectionCertificate,
            documentNumberMasked: 'DK-999',
            uploaded: true,
            expiresAtUtc: nowUtc.add(const Duration(days: 120)),
          ),
          VehicleLegalDocument(
            id: 'd-tnds',
            type: VehicleLegalDocType.tndsInsurance,
            documentNumberMasked: 'TNDS-999',
            uploaded: true,
            expiresAtUtc: nowUtc.add(const Duration(days: 120)),
          ),
        ],
      );
      expect((await notifier.submitNewVehicle(newCar)).isSuccess, isTrue);
      expect(
        (await notifier.submitNewVehicle(newCar.copyWith(seats: 2))).isFailure,
        isTrue,
      );
      expect(
        (await notifier.updateDeliveryConfig(
          vehicleId: initial.vehicles.first.id,
          config: const VehicleDeliveryConfig(
            enabled: true,
            maxRadiusKm: 99,
            feePerKm: Money.vnd(10000),
            freeRadiusKm: 1,
          ),
        )).isFailure,
        isTrue,
      );
      expect(
        (await notifier.updateDeliveryConfig(
          vehicleId: initial.vehicles.first.id,
          config: const VehicleDeliveryConfig(
            enabled: true,
            maxRadiusKm: 10,
            feePerKm: Money.vnd(99000),
            freeRadiusKm: 1,
          ),
        )).isFailure,
        isTrue,
      );

      // Chuyển sang FLEET_STAFF -> chặn thêm nhân viên, gỡ nhân viên & sửa giao xe
      await container
          .read(ownerActiveFleetRoleProvider.notifier)
          .switchFleetRole(FleetMemberRole.fleetStaff);
      final staffState = container.read(ownerFleetControllerProvider);
      expect(staffState.activeRole, FleetMemberRole.fleetStaff);
      expect(staffState.canManageVehicles, isFalse);
      final staffNotifier = container.read(
        ownerFleetControllerProvider.notifier,
      );
      expect(
        (await staffNotifier.inviteFleetStaff(
          fullName: 'Test Staff',
          phoneNumber: '0987654321',
        )).isFailure,
        isTrue,
      );
      expect(
        (await staffNotifier.removeFleetStaff('mem-staff-1')).isFailure,
        isTrue,
      );
      expect(
        (await staffNotifier.updateDeliveryConfig(
          vehicleId: initial.vehicles.first.id,
          config: const VehicleDeliveryConfig(
            enabled: false,
            maxRadiusKm: 0,
            feePerKm: Money.zero,
            freeRadiusKm: 0,
          ),
        )).isFailure,
        isTrue,
      );
    });

    test('OwnerOnboardingController xác thực VNeID & đổi TK ngân hàng kích hoạt khóa chi trả động từ SystemConfig', () async {
      final mockBio = _MockBiometricGateway();
      when(
        () => mockBio.authenticateForBankChange(
          localizedReason: any(named: 'localizedReason'),
        ),
      ).thenAnswer(
        (_) async => const BiometricReauthResult(
          authenticated: true,
          proofToken: 'local_auth_verified_ok',
        ),
      );

      final container = _createOwnerContainer(biometricGateway: mockBio);
      addTearDown(container.dispose);

      // Đổi cấu hình động bank_change_payout_lock_hours từ 72 -> 48 để chứng minh không hard-code
      final currentConfigs = Map<String, Object?>.of(
        container.read(systemConfigProvider).dto.configs,
      )..['ttl.bank_change_payout_lock_hours'] = 48;
      container
          .read(systemConfigProvider.notifier)
          .applyRemoteDto(
            PublicSystemConfigResponseDto(
              version: 'test-mutated',
              updatedAt: DateTime.now().toUtc(),
              configs: currentConfigs,
            ),
          );

      final sub = container.listen(
        ownerOnboardingControllerProvider,
        (_, _) {},
      );
      addTearDown(sub.close);

      final notifier = container.read(
        ownerOnboardingControllerProvider.notifier,
      );
      await notifier.loadProfile();

      final submitRes = await notifier.submitVneidSellerOnboarding(
        const SubmitVneidOnboardingInput(
          vneidSessionToken: 'vneid_session_001',
          taxId: '079095891234',
          bankCode: 'VCB',
          bankName: 'Vietcombank',
          bankAccountNumber: '1020048899',
          bankAccountHolderName: 'NGUYEN MINH ANH',
        ),
      );
      expect(submitRes.isSuccess, isTrue);

      final changeRes = await notifier.changePrimaryBankAccount(
        bankCode: 'TCB',
        bankName: 'Techcombank',
        accountNumber: '19036888999',
        accountHolderName: 'NGUYEN MINH ANH',
      );
      expect(changeRes.isSuccess, isTrue);

      final nextState = container.read(ownerOnboardingControllerProvider);
      expect(nextState.policy.bankChangePayoutLockHours, 48);
      expect(nextState.payoutLockStatus.isLocked, isTrue);
      expect(
        nextState.payoutLockStatus.remaining.inHours,
        inInclusiveRange(46, 48),
      );
    });

    test(
      'OwnerRequestsController đếm SLA, duyệt & từ chối kèm Idempotency-Key',
      () async {
        final container = _createOwnerContainer();
        addTearDown(container.dispose);

        final sub = container.listen(
          ownerRequestsControllerProvider,
          (_, _) {},
        );
        addTearDown(sub.close);

        final notifier = container.read(
          ownerRequestsControllerProvider.notifier,
        );
        await notifier.loadRequests();
        notifier.refreshSlaCountdowns();

        final initial = container.read(ownerRequestsControllerProvider);
        expect(initial.requests.length, 2);
        expect(initial.pendingCount, 2);

        final approveRes = await notifier.approveRequest(
          initial.requests.first.bookingId,
        );
        expect(approveRes.isSuccess, isTrue);
        expect(
          container.read(ownerRequestsControllerProvider).requests.first.status,
          OwnerRequestStatus.approved,
        );

        final rejectRes = await notifier.rejectRequest(
          bookingId: initial.requests[1].bookingId,
          reason: 'Xe đang bảo dưỡng đột xuất',
        );
        expect(rejectRes.isSuccess, isTrue);
        expect(
          container.read(ownerRequestsControllerProvider).requests[1].status,
          OwnerRequestStatus.rejected,
        );
      },
    );

    test('OwnerCalendarController thêm lịch bận 2 chạm offline, chỉnh buffer & kiểm soát Instant Book (BR-12)', () async {
      final container = _createOwnerContainer();
      addTearDown(container.dispose);

      final sub = container.listen(ownerCalendarControllerProvider, (_, _) {});
      addTearDown(sub.close);

      final notifier = container.read(ownerCalendarControllerProvider.notifier);
      await notifier.loadSchedules();

      final initial = container.read(ownerCalendarControllerProvider);
      expect(initial.schedules.length, 3);
      final firstId = initial.schedules.first.vehicleId;

      final start = DateTime.now().toUtc().add(const Duration(days: 6));
      final addRes = await notifier.addTwoTapBusyBlock(
        vehicleId: firstId,
        startAtUtc: start,
        endAtUtc: start.add(const Duration(hours: 18)),
        reason: CalendarBlockReason.offPlatformBooking,
        note: 'Khách Zalo 2 chạm',
      );
      expect(addRes.isSuccess, isTrue);
      final blockId = addRes.when(success: (b) => b.id, failure: (_) => '');

      final bufferRes = await notifier.updateBufferMinutes(
        vehicleId: firstId,
        bufferMinutes: 180,
      );
      expect(bufferRes.isSuccess, isTrue);

      // Xe thứ 3 có Calendar Health = 76 < 85 -> không thể bật Instant Book!
      final lowHealthId = initial.schedules[2].vehicleId;
      final blockedToggle = await notifier.toggleInstantBook(
        vehicleId: lowHealthId,
        enabled: true,
      );
      expect(blockedToggle.isFailure, isTrue);

      await notifier.syncPendingBlocks();
      notifier.selectVehicle(initial.schedules[1].vehicleId);
      expect(
        container.read(ownerCalendarControllerProvider).selectedVehicleId,
        initial.schedules[1].vehicleId,
      );
      // Không cho xóa khối đơn đặt trên sàn Drivo
      expect(
        (await notifier.removeBusyBlock(
          vehicleId: firstId,
          blockId: 'blk-drivo-001',
        )).isFailure,
        isTrue,
      );
      // Lỗi khi buffer vượt khung hoặc trùng lịch hoặc không tìm thấy xe
      expect(
        (await notifier.updateBufferMinutes(
          vehicleId: firstId,
          bufferMinutes: 5,
        )).isFailure,
        isTrue,
      );
      expect(
        (await notifier.addTwoTapBusyBlock(
          vehicleId: 'veh-unknown',
          startAtUtc: start,
          endAtUtc: start.add(const Duration(hours: 6)),
        )).isFailure,
        isTrue,
      );
      expect(
        (await notifier.addTwoTapBusyBlock(
          vehicleId: firstId,
          startAtUtc: start,
          endAtUtc: start.add(const Duration(hours: 6)),
        )).isFailure,
        isTrue,
      );
      expect(
        (await notifier.toggleInstantBook(
          vehicleId: firstId,
          enabled: false,
        )).isSuccess,
        isTrue,
      );
      expect(
        (await notifier.removeBusyBlock(
          vehicleId: firstId,
          blockId: blockId,
        )).isSuccess,
        isTrue,
      );
    });

    test('OwnerPricingController lưu preset & phụ phí BR-03, chặn vượt trần động SystemConfig', () async {
      final container = _createOwnerContainer();
      addTearDown(container.dispose);

      final sub = container.listen(ownerPricingControllerProvider, (_, _) {});
      addTearDown(sub.close);

      final notifier = container.read(ownerPricingControllerProvider.notifier);
      await notifier.loadPricing();

      final profile = container
          .read(ownerPricingControllerProvider)
          .selectedProfile!;

      final validPreset = await notifier.savePresetPricing(
        profile.preset.copyWith(
          weekdayRate: const Money.vnd(1200000),
          weekendRate: const Money.vnd(1400000),
          holidayRate: const Money.vnd(2000000),
        ),
      );
      expect(validPreset.isSuccess, isTrue);

      final invalidHoliday = await notifier.savePresetPricing(
        profile.preset.copyWith(
          weekdayRate: const Money.vnd(1000000),
          holidayRate: const Money.vnd(3000000),
        ),
      );
      expect(invalidHoliday.isFailure, isTrue);

      final validSurcharge = await notifier.saveSurchargeSettings(
        profile.surcharges.copyWith(
          dailyKmLimit: 400,
          overKmRate: const Money.vnd(4000),
        ),
      );
      expect(validSurcharge.isSuccess, isTrue);

      final overCapSurcharge = await notifier.saveSurchargeSettings(
        profile.surcharges.copyWith(cleaningFee: const Money.vnd(999000)),
      );
      expect(overCapSurcharge.isFailure, isTrue);
    });

    test('OwnerEarningsController tải số dư đối soát động & chặn tuyệt đối FLEET_STAFF', () async {
      final container = _createOwnerContainer();
      addTearDown(container.dispose);

      final sub = container.listen(ownerEarningsControllerProvider, (_, _) {});
      addTearDown(sub.close);

      final notifier = container.read(ownerEarningsControllerProvider.notifier);
      await notifier.loadEarnings();

      final loaded = container.read(ownerEarningsControllerProvider);
      expect(loaded.summary, isNotNull);
      expect(loaded.taxCertificates, isNotEmpty);
      expect(loaded.platformInvoices, isNotEmpty);

      final downloadRes = await notifier.downloadDocument(
        documentId: loaded.taxCertificates.first.certificateNumber,
        documentType: 'TAX_CERT',
      );
      expect(downloadRes.isSuccess, isTrue);

      // Chuyển sang FLEET_STAFF -> chặn xem & tải chứng từ!
      await container
          .read(ownerActiveFleetRoleProvider.notifier)
          .switchFleetRole(FleetMemberRole.fleetStaff);
      final staffDownload = await container
          .read(ownerEarningsControllerProvider.notifier)
          .downloadDocument(documentId: 'cert-1', documentType: 'TAX_CERT');
      expect(staffDownload.isFailure, isTrue);
    });

    test('HolidayDepositController ký quỹ TGTT, xác nhận IPN & mở lịch Lễ Tết (BR-02)', () async {
      final container = _createOwnerContainer();
      addTearDown(container.dispose);

      final sub = container.listen(holidayDepositControllerProvider, (_, _) {});
      addTearDown(sub.close);

      final notifier = container.read(
        holidayDepositControllerProvider.notifier,
      );
      await notifier.loadDeposits();

      final tetDeposit = container
          .read(holidayDepositControllerProvider)
          .deposits
          .first;
      expect(tetDeposit.status, HolidayDepositStatus.notDeposited);

      // Chưa ký quỹ -> chặn mở lịch Lễ
      expect(
        (await notifier.toggleHolidayCalendar(
          depositId: tetDeposit.id,
          open: true,
        )).isFailure,
        isTrue,
      );

      // Nộp ký quỹ TGTT + xác nhận IPN -> mở lịch Lễ thành công
      final initRes = await notifier.initiateDeposit(
        periodId: tetDeposit.period.id,
        vehicleCount: tetDeposit.vehicleCount,
      );
      expect(initRes.isSuccess, isTrue);
      await notifier.confirmSandboxDepositIpn(tetDeposit.id);

      final openRes = await notifier.toggleHolidayCalendar(
        depositId: tetDeposit.id,
        open: true,
      );
      expect(openRes.isSuccess, isTrue);

      // Chưa đến ngày hoàn ký quỹ Tết 2027 -> chặn refund, và ID lạ -> lỗi
      expect((await notifier.requestRefund(tetDeposit.id)).isFailure, isTrue);
      expect((await notifier.requestRefund('unknown-id')).isFailure, isTrue);
      expect(
        (await notifier.toggleHolidayCalendar(
          depositId: 'unknown-id',
          open: true,
        )).isFailure,
        isTrue,
      );

      // FLEET_STAFF bị chặn thao tác Ký quỹ Lễ Tết
      await container
          .read(ownerActiveFleetRoleProvider.notifier)
          .switchFleetRole(FleetMemberRole.fleetStaff);
      final staffHoliday = container.read(
        holidayDepositControllerProvider.notifier,
      );
      expect(
        (await staffHoliday.initiateDeposit(
          periodId: tetDeposit.period.id,
          vehicleCount: 1,
        )).isFailure,
        isTrue,
      );
      expect(
        (await staffHoliday.confirmSandboxDepositIpn(tetDeposit.id)).isFailure,
        isTrue,
      );
      expect(
        (await staffHoliday.requestRefund(tetDeposit.id)).isFailure,
        isTrue,
      );
    });

    test('OwnerFinesController OCR gợi ý -> tự khớp hợp đồng -> sinh PDF CSGT -> thông báo & đối soát Fine_Hold_30d', () async {
      final container = _createOwnerContainer();
      addTearDown(container.dispose);

      final sub = container.listen(ownerFinesControllerProvider, (_, _) {});
      addTearDown(sub.close);

      final notifier = container.read(ownerFinesControllerProvider.notifier);
      await notifier.loadFines();

      final ocrRes = await notifier.scanNoticePhotoForOcr('vnt.jpg');
      expect(ocrRes.isSuccess, isTrue);
      final suggestion = ocrRes.when(success: (s) => s, failure: (_) => null)!;

      final submitRes = await notifier.submitFineNotice(
        vehicleId: 'veh-hcm-002',
        licensePlate: suggestion.suggestedPlate,
        source: TrafficFineSource.vneTraffic,
        authorityNoticeCode: suggestion.suggestedNoticeCode,
        violationAtUtc: suggestion.suggestedViolationAtUtc,
        fineAmount: suggestion.suggestedFineAmount,
        noticeImageMediaId: 'media-001',
      );
      expect(submitRes.isSuccess, isTrue);
      final created = submitRes.when(success: (f) => f, failure: (_) => null)!;
      expect(created.matchedBookingId, isNotNull);
      expect(created.dossier?.rawRenterIdImagesExcluded, isTrue);

      final notifyRes = await notifier.notifyRenterAndTrackOffset(created.id);
      expect(notifyRes.isSuccess, isTrue);
      final notified = notifyRes.when(success: (f) => f, failure: (_) => null)!;
      expect(notified.fineHoldOffsetAmount.amount, greaterThan(0));

      final pdfRes = await notifier.downloadCsgtDossierPdf(
        created.dossier!.dossierId,
      );
      expect(pdfRes.isSuccess, isTrue);

      // Preview auto-match & kiểm tra lỗi dữ liệu đầu vào + chặn FLEET_STAFF
      final preview = notifier.previewAutoMatch(
        licensePlate: suggestion.suggestedPlate,
        violationAtUtc: suggestion.suggestedViolationAtUtc,
      );
      expect(preview, isNotNull);
      expect(
        (await notifier.submitFineNotice(
          vehicleId: 'veh-hcm-002',
          licensePlate: '12',
          source: TrafficFineSource.csgtPaperNotice,
          authorityNoticeCode: 'A',
          violationAtUtc: suggestion.suggestedViolationAtUtc,
          fineAmount: Money.zero,
          noticeImageMediaId: '',
        )).isFailure,
        isTrue,
      );
      await container
          .read(ownerActiveFleetRoleProvider.notifier)
          .switchFleetRole(FleetMemberRole.fleetStaff);
      expect(
        (await container
                .read(ownerFinesControllerProvider.notifier)
                .notifyRenterAndTrackOffset(created.id))
            .isFailure,
        isTrue,
      );
    });

    test(
      'ownerDashboardSummaryProvider tổng hợp đủ dữ liệu từ mọi phân hệ Owner',
      () async {
        final container = _createOwnerContainer();
        addTearDown(container.dispose);

        final dashSub = container.listen(
          ownerDashboardSummaryProvider,
          (_, _) {},
        );
        addTearDown(dashSub.close);

        await container.read(ownerFleetControllerProvider.notifier).loadFleet();
        await container
            .read(ownerRequestsControllerProvider.notifier)
            .loadRequests();
        await container
            .read(ownerCalendarControllerProvider.notifier)
            .loadSchedules();
        await container
            .read(ownerEarningsControllerProvider.notifier)
            .loadEarnings();
        await container.read(ownerFinesControllerProvider.notifier).loadFines();
        await container
            .read(holidayDepositControllerProvider.notifier)
            .loadDeposits();

        final summary = container.read(ownerDashboardSummaryProvider);
        expect(summary.canViewFinanceSummary, isTrue);
        expect(summary.totalVehiclesCount, greaterThanOrEqualTo(3));
        expect(summary.pendingRequestsCount, 2);
        expect(summary.averageCalendarHealthScore, greaterThan(0));
      },
    );
  });
}
