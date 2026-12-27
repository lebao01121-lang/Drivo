import 'package:drivo_app/core/config/feature_flags_provider.dart';
import 'package:drivo_app/features/owner/fines_center/application/fines_controller.dart';
import 'package:drivo_app/features/owner/fines_center/domain/fines_entities.dart';
import 'package:drivo_app/features/owner/fleet/application/fleet_v15_controller.dart';
import 'package:drivo_app/features/owner/fleet/domain/fleet_v15_entities.dart';
import 'package:drivo_app/features/owner/team/application/team_controller.dart';
import 'package:drivo_app/features/owner/team/data/foreground_location_gateway_impl.dart';
import 'package:drivo_app/features/owner/team/domain/fleet_team_role.dart';
import 'package:drivo_app/features/owner/team/domain/team_entities.dart';
import 'package:drivo_app/features/owner/team/domain/team_repository.dart';
import 'package:drivo_app/features/owner/tracking/application/tracking_controller.dart';
import 'package:drivo_app/features/owner/tracking/domain/tracking_entities.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final class _MockedGpsGateway implements ForegroundLocationGateway {
  const _MockedGpsGateway({this.isMocked = false});

  final bool isMocked;

  @override
  Future<Result<ForegroundGpsCheckIn>> captureForegroundCheckIn({
    required StaffCheckInStage stage,
  }) async {
    return Success<ForegroundGpsCheckIn>(
      ForegroundGpsCheckIn(
        stage: stage,
        latitude: 10.7769,
        longitude: 106.7009,
        accuracyMeters: 12,
        capturedAtUtc: DateTime.now().toUtc(),
        isMocked: isMocked,
        isForegroundOnly: true,
      ),
    );
  }
}

void main() {
  group(
    'OwnerTeamController (WS 3 — Multi-branch, 5-role RBAC & Foreground GPS)',
    () {
      test('loads branches, creates branch, dispatches task and checks in with foreground GPS', () async {
        final container = ProviderContainer(
          overrides: [
            foregroundLocationGatewayProvider.overrideWithValue(
              const _MockedGpsGateway(),
            ),
          ],
        );
        addTearDown(container.dispose);

        final sub = container.listen(ownerTeamControllerProvider, (_, _) {});
        addTearDown(sub.close);

        final ctrl = container.read(ownerTeamControllerProvider.notifier);
        await ctrl.loadTeamData();

        var state = container.read(ownerTeamControllerProvider);
        expect(state.branches.length, greaterThanOrEqualTo(2));
        expect(state.members.length, greaterThanOrEqualTo(5));
        final initialAuditCount = state.auditLogs.length;

        final branchRes = await ctrl.createBranch(
          name: 'Chi nhánh Hà Nội · Tây Hồ',
          cityCode: 'HAN',
          address: '15 Xuân Diệu, Tây Hồ, Hà Nội',
        );
        expect(branchRes.isSuccess, isTrue);

        final memberRes = await ctrl.assignRbacMember(
          fullName: 'Đỗ Hoàng Nam',
          phoneNumber: '0909887766',
          role: FleetTeamRole.handoverStaff,
          assignedBranchIds: const <String>['branch-sgn-q1'],
        );
        expect(memberRes.isSuccess, isTrue);

        state = container.read(ownerTeamControllerProvider);
        expect(state.auditLogs.length, greaterThan(initialAuditCount + 1));

        final staffMember = (memberRes as Success<FleetRbacMember>).value;
        final dispatchRes = await ctrl.dispatchStaffTask(
          branchId: 'branch-sgn-q1',
          assignee: staffMember,
          vehicleId: 'veh-hcm-001',
          vehicleTitle: 'VinFast VF 8 Plus 2025',
          licensePlate: '51K-882.19',
          taskType: StaffAssignmentType.deliveryCheckIn,
          scheduledAtUtc: DateTime.now().toUtc().add(const Duration(hours: 2)),
          locationLabel: 'Khu đô thị Sala',
        );
        expect(dispatchRes.isSuccess, isTrue);

        final createdTask = (dispatchRes as Success<StaffTaskAssignment>).value;
        final acceptRes = await ctrl.performForegroundGpsCheckIn(
          assignmentId: createdTask.id,
          stage: StaffCheckInStage.accepted,
        );
        expect(acceptRes.isSuccess, isTrue);
        expect(
          (acceptRes as Success<StaffTaskAssignment>).value.status,
          StaffAssignmentStatus.accepted,
        );

        final completeRes = await ctrl.performForegroundGpsCheckIn(
          assignmentId: createdTask.id,
          stage: StaffCheckInStage.completed,
        );
        expect(completeRes.isSuccess, isTrue);
        expect(
          (completeRes as Success<StaffTaskAssignment>).value.status,
          StaffAssignmentStatus.completed,
        );

        ctrl.selectBranchFilter('branch-sgn-q1');
        expect(
          container.read(ownerTeamControllerProvider).selectedBranchId,
          'branch-sgn-q1',
        );
        ctrl.selectBranchFilter(null);
        expect(
          container.read(ownerTeamControllerProvider).selectedBranchId,
          isNull,
        );
      });

      test(
        'blocks mocked GPS check-in and enforces accountant RBAC isolation',
        () async {
          final container = ProviderContainer(
            overrides: [
              foregroundLocationGatewayProvider.overrideWithValue(
                const _MockedGpsGateway(isMocked: true),
              ),
            ],
          );
          addTearDown(container.dispose);

          final sub = container.listen(ownerTeamControllerProvider, (_, _) {});
          addTearDown(sub.close);

          final ctrl = container.read(ownerTeamControllerProvider.notifier);
          await ctrl.loadTeamData();

          final pendingTask = container
              .read(ownerTeamControllerProvider)
              .assignments
              .firstWhere((a) => a.status == StaffAssignmentStatus.pending);

          final mockRes = await ctrl.performForegroundGpsCheckIn(
            assignmentId: pendingTask.id,
            stage: StaffCheckInStage.accepted,
          );
          expect(mockRes.isFailure, isTrue);
          expect(
            (mockRes as FailureResult<StaffTaskAssignment>).error.code,
            'MOCK_GPS_REJECTED',
          );

          await container
              .read(ownerActiveTeamRoleProvider.notifier)
              .switchRole(FleetTeamRole.accountant);
          final accountantState = container.read(ownerTeamControllerProvider);
          expect(accountantState.canViewAuditLogs, isTrue);
          expect(accountantState.canManageBranches, isFalse);
          expect(accountantState.canDispatchTasks, isFalse);

          final deniedBranch = await container
              .read(ownerTeamControllerProvider.notifier)
              .createBranch(
                name: 'Chi nhánh Test',
                cityCode: 'SGN',
                address: '123 Lê Lợi, Q1',
              );
          expect(deniedBranch.isFailure, isTrue);
        },
      );
    },
  );

  group('OwnerFleetV15Controller (WS 3 P&L, DPA + Private Orders & WS 1 Zero-Deposit)', () {
    test('enforces DPA before private orders, updates P&L, and gates Zero-Deposit on GPS', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sub = container.listen(ownerFleetV15ControllerProvider, (_, _) {});
      addTearDown(sub.close);

      final ctrl = container.read(ownerFleetV15ControllerProvider.notifier);
      await ctrl.loadFleetV15Data();

      final initialState = container.read(ownerFleetV15ControllerProvider);
      expect(initialState.pnlReports.length, greaterThanOrEqualTo(3));
      expect(initialState.totalFleetNetProfit.amount, greaterThan(0));
      expect(initialState.dpaAgreement?.signed, isFalse);

      // 1. Private order strictly blocked before DPA signing
      final now = DateTime.now().toUtc();
      final blockedBeforeDpa = await ctrl.createPrivateOrder(
        vehicleId: 'veh-hcm-001',
        licensePlate: '51K-882.19',
        vehicleTitle: 'VinFast VF 8 Plus 2025',
        customerName: 'Nguyễn Văn Khách',
        customerPhone: '0901122334',
        customerDataConsentGranted: true,
        startAtUtc: now.add(const Duration(days: 1)),
        endAtUtc: now.add(const Duration(days: 3)),
        totalRevenue: const Money.vnd(2400000),
      );
      expect(
        (blockedBeforeDpa as FailureResult<PrivateCustomerOrder>).error.code,
        'DPA_NOT_SIGNED',
      );

      // 2. Sign electronic DPA (Law 91/2025)
      final signRes = await ctrl.signDpaAgreement(
        signerFullName: 'Nguyễn Minh Quân',
        otpCode: '246810',
      );
      expect(signRes.isSuccess, isTrue);
      expect(
        container.read(ownerFleetV15ControllerProvider).dpaAgreement?.signed,
        isTrue,
      );

      // 3. Private order blocked without customer consent checkbox
      final blockedNoConsent = await ctrl.createPrivateOrder(
        vehicleId: 'veh-hcm-001',
        licensePlate: '51K-882.19',
        vehicleTitle: 'VinFast VF 8 Plus 2025',
        customerName: 'Nguyễn Văn Khách',
        customerPhone: '0901122334',
        customerDataConsentGranted: false,
        startAtUtc: now.add(const Duration(days: 1)),
        endAtUtc: now.add(const Duration(days: 3)),
        totalRevenue: const Money.vnd(2400000),
      );
      expect(
        (blockedNoConsent as FailureResult<PrivateCustomerOrder>).error.code,
        'CUSTOMER_DATA_CONSENT_REQUIRED',
      );

      // 4. Create valid private order -> increases vehicle off-platform revenue in P&L
      final beforeOffPlatform = container
          .read(ownerFleetV15ControllerProvider)
          .pnlReports
          .firstWhere((r) => r.vehicleId == 'veh-hcm-001')
          .offPlatformRevenue
          .amount;

      final okOrder = await ctrl.createPrivateOrder(
        vehicleId: 'veh-hcm-001',
        licensePlate: '51K-882.19',
        vehicleTitle: 'VinFast VF 8 Plus 2025',
        customerName: 'Nguyễn Văn Khách',
        customerPhone: '0901122334',
        customerDataConsentGranted: true,
        startAtUtc: now.add(const Duration(days: 1)),
        endAtUtc: now.add(const Duration(days: 3)),
        totalRevenue: const Money.vnd(2400000),
      );
      expect(okOrder.isSuccess, isTrue);

      final afterOffPlatform = container
          .read(ownerFleetV15ControllerProvider)
          .pnlReports
          .firstWhere((r) => r.vehicleId == 'veh-hcm-001')
          .offPlatformRevenue
          .amount;
      expect(afterOffPlatform, beforeOffPlatform + 2400000);

      // 5. Toggle Pro SaaS plan
      ctrl.toggleProSubscription(true);
      expect(
        container.read(ownerFleetV15ControllerProvider).saasPlanStatus.tier,
        FleetSaasPlanTier.proFleet,
      );

      // 6. Zero-Deposit Opt-In: blocked on non-GPS vehicle, blocked below platform floor, allowed to tighten on GPS vehicle
      final noGpsBlocked = await ctrl.updateZeroDepositPolicy(
        vehicleId: 'veh-hcm-003',
        allowZeroDepositOptIn: true,
        ownerMinDeposit: const Money.vnd(3000000),
      );
      expect(
        (noGpsBlocked as FailureResult<VehicleZeroDepositPolicy>).error.code,
        'GPS_REQUIRED_FOR_ZERO_DEPOSIT',
      );

      final belowFloorBlocked = await ctrl.updateZeroDepositPolicy(
        vehicleId: 'veh-hcm-002',
        allowZeroDepositOptIn: true,
        ownerMinDeposit: const Money.vnd(1000000),
      );
      expect(
        (belowFloorBlocked as FailureResult<VehicleZeroDepositPolicy>)
            .error
            .code,
        'OWNER_DEPOSIT_BELOW_PLATFORM_FLOOR',
      );

      final tightenedOk = await ctrl.updateZeroDepositPolicy(
        vehicleId: 'veh-hcm-002',
        allowZeroDepositOptIn: true,
        ownerMinDeposit: const Money.vnd(6000000),
      );
      expect(tightenedOk.isSuccess, isTrue);
    });
  });

  group('OwnerTrackingController (WS 5 — GPS Anti-Theft Coarse < L3 vs Realtime >= L3)', () {
    test(
      'keeps WebSocket disconnected at < L3 and auto-upgrades ONLY at >= L3',
      () async {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final sub = container.listen(
          ownerTrackingControllerProvider,
          (_, _) {},
        );
        addTearDown(sub.close);

        final ctrl = container.read(ownerTrackingControllerProvider.notifier);
        await ctrl.loadTrackedVehicles();

        var state = container.read(ownerTrackingControllerProvider);
        expect(state.vehicles.length, greaterThanOrEqualTo(2));
        expect(state.selectedVehicle?.riskSummary.level, SecurityAlertLevel.l0);
        expect(state.realtimeStreamConnected, isFalse);
        expect(state.selectedVehicle?.remoteEngineCutoffSupported, isFalse);

        final coarseRes = await ctrl.refreshCoarseNow();
        expect(coarseRes.isSuccess, isTrue);

        // Escalate to L3 -> auto-upgrades to realtime WebSocket stream
        final l3Res = await ctrl.simulateAlertLevel(SecurityAlertLevel.l3);
        expect(l3Res.isSuccess, isTrue);
        state = container.read(ownerTrackingControllerProvider);
        expect(state.realtimeStreamConnected, isTrue);
        expect(
          state.selectedVehicle?.refreshDecision.mode,
          TrackingRefreshMode.realtimeWebSocket,
        );

        // Acknowledge the new L3 alert
        final alertId = state.selectedVehicle!.alerts.first.id;
        final ackRes = await ctrl.acknowledgeAlert(alertId);
        expect(ackRes.isSuccess, isTrue);

        // Downgrade back to L0 -> automatically disconnects WebSocket & restores coarse privacy mode
        final l0Res = await ctrl.simulateAlertLevel(SecurityAlertLevel.l0);
        expect(l0Res.isSuccess, isTrue);
        state = container.read(ownerTrackingControllerProvider);
        expect(state.realtimeStreamConnected, isFalse);
        expect(
          state.selectedVehicle?.refreshDecision.mode,
          TrackingRefreshMode.coarseP2pInterval,
        );

        // Select second tracked vehicle (L2 < L3 -> still coarse privacy mode)
        ctrl.selectVehicle('veh-hcm-002');
        state = container.read(ownerTrackingControllerProvider);
        expect(state.selectedVehicle?.vehicleId, 'veh-hcm-002');
        expect(state.realtimeStreamConnected, isFalse);
      },
    );
  });

  group('OwnerFinesController V1.5 (WS 4 — OCR Auto-Fill & Fine Support Circuit Breaker)', () {
    test('submits fine support claim when active and auto-closes at loss_ratio > 80%', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sub = container.listen(ownerFinesControllerProvider, (_, _) {});
      addTearDown(sub.close);

      final ctrl = container.read(ownerFinesControllerProvider.notifier);
      await ctrl.loadFines();

      final initial = container.read(ownerFinesControllerProvider);
      expect(
        initial.pilotEvaluation.breakerStatus,
        FineSupportBreakerStatus.active,
      );
      expect(initial.pilotEvaluation.isAcceptingNewClaims, isTrue);

      final ocrRes = await ctrl.scanNoticePhotoForOcr('vneid_notice_001.jpg');
      expect(ocrRes.isSuccess, isTrue);
      expect(
        (ocrRes as Success<OcrFineSuggestion>).value.suggestedSource,
        TrafficFineSource.vneId,
      );

      final claimRes = await ctrl.requestFineSupportPilotClaim(
        initial.fines.first.id,
      );
      expect(claimRes.isSuccess, isTrue);
      expect(
        (claimRes as Success<FineSupportClaimResult>)
            .value
            .approvedSupportAmount
            .amount,
        greaterThan(0),
      );

      // Trip Circuit Breaker above 80% -> flag_v15_fine_support_pilot auto-closes!
      ctrl.updatePilotLossRatioPreview(0.85);
      final flags = container.read(featureFlagsProvider);
      expect(flags.isFineSupportPilotActive, isFalse);

      final afterTrip = container.read(ownerFinesControllerProvider);
      expect(afterTrip.pilotEvaluation.isAcceptingNewClaims, isFalse);

      final blockedClaim = await container
          .read(ownerFinesControllerProvider.notifier)
          .requestFineSupportPilotClaim(initial.fines.first.id);
      expect(blockedClaim.isFailure, isTrue);
      expect(
        (blockedClaim as FailureResult<FineSupportClaimResult>).error.code,
        'FINE_SUPPORT_PILOT_CLOSED',
      );
    });
  });
}
