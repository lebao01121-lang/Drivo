import 'package:drivo_app/features/owner/fines_center/domain/fines_entities.dart';
import 'package:drivo_app/features/owner/fines_center/domain/fines_usecases.dart';
import 'package:drivo_app/features/owner/fleet/domain/fleet_role.dart';
import 'package:drivo_app/features/owner/fleet/domain/fleet_v15_entities.dart';
import 'package:drivo_app/features/owner/fleet/domain/fleet_v15_usecases.dart';
import 'package:drivo_app/features/owner/team/domain/fleet_team_role.dart';
import 'package:drivo_app/features/owner/team/domain/team_entities.dart';
import 'package:drivo_app/features/owner/team/domain/team_usecases.dart';
import 'package:drivo_app/features/owner/tracking/domain/tracking_entities.dart';
import 'package:drivo_app/features/owner/tracking/domain/tracking_usecases.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WS 3 — Team 5-Role RBAC, Multi-Branch & Foreground GPS Check-In', () {
    const rbac = FleetTeamRbacPolicy();
    const teamPolicy = TeamPolicyConfig(
      maxBranchesPerOrg: 5,
      maxGpsCheckInAccuracyMeters: 150,
      auditLogRetentionDays: 365,
      supportedCityCodes: <String>['SGN', 'HAN'],
    );

    test('5-role RBAC capability matrix enforces strict isolation', () {
      expect(
        rbac.canPerform(FleetTeamRole.owner, TeamCapability.manageBankSettings),
        isTrue,
      );
      expect(
        rbac.canPerform(
          FleetTeamRole.branchManager,
          TeamCapability.manageBankSettings,
        ),
        isFalse,
      );
      expect(
        rbac.canPerform(
          FleetTeamRole.branchManager,
          TeamCapability.manageBranches,
        ),
        isTrue,
      );
      expect(
        rbac.canPerform(
          FleetTeamRole.dispatcher,
          TeamCapability.dispatchStaffTasks,
        ),
        isTrue,
      );
      expect(
        rbac.canPerform(
          FleetTeamRole.dispatcher,
          TeamCapability.viewPnlAndFinance,
        ),
        isFalse,
      );
      expect(
        rbac.canPerform(
          FleetTeamRole.handoverStaff,
          TeamCapability.executeAssignedTaskCheckIn,
        ),
        isTrue,
      );
      expect(
        rbac.canPerform(
          FleetTeamRole.handoverStaff,
          TeamCapability.viewAuditLogs,
        ),
        isFalse,
      );
      expect(
        rbac.canPerform(
          FleetTeamRole.accountant,
          TeamCapability.viewPnlAndFinance,
        ),
        isTrue,
      );
      expect(
        rbac.canPerform(
          FleetTeamRole.accountant,
          TeamCapability.dispatchStaffTasks,
        ),
        isFalse,
      );
      expect(
        rbac.toLegacyFleetRole(FleetTeamRole.owner),
        FleetMemberRole.fleetOwner,
      );
      expect(
        rbac.toLegacyFleetRole(FleetTeamRole.handoverStaff),
        FleetMemberRole.fleetStaff,
      );
      expect(
        FleetTeamRole.fromApiValue('ACCOUNTANT'),
        FleetTeamRole.accountant,
      );
    });

    test(
      'Branch scope isolation restricts branch manager to assigned branch',
      () {
        final denied = rbac.assertAuthorized(
          actorRole: FleetTeamRole.branchManager,
          capability: TeamCapability.dispatchStaffTasks,
          targetBranchId: 'branch-han-cg',
          actorAssignedBranchIds: const <String>['branch-sgn-q1'],
        );
        expect(denied.isFailure, isTrue);
        expect(
          (denied as FailureResult<void>).error.code,
          'FLEET_BRANCH_SCOPE_FORBIDDEN',
        );

        final allowed = rbac.assertAuthorized(
          actorRole: FleetTeamRole.owner,
          capability: TeamCapability.dispatchStaffTasks,
          targetBranchId: 'branch-han-cg',
          actorAssignedBranchIds: const <String>['branch-sgn-q1'],
        );
        expect(allowed.isSuccess, isTrue);
      },
    );

    test('ValidateBranchCreationUseCase enforces RBAC, city code and cap', () {
      const useCase = ValidateBranchCreationUseCase();
      final forbidden = useCase(
        actorRole: FleetTeamRole.dispatcher,
        branchName: 'Chi nhánh Cầu Giấy',
        cityCode: 'HAN',
        address: '68 Trần Thái Tông, Hà Nội',
        currentBranchCount: 1,
        policy: teamPolicy,
      );
      expect(forbidden.isFailure, isTrue);

      final badCity = useCase(
        actorRole: FleetTeamRole.owner,
        branchName: 'Chi nhánh Đà Nẵng',
        cityCode: 'DAD',
        address: '01 Bạch Đằng, Đà Nẵng',
        currentBranchCount: 1,
        policy: teamPolicy,
      );
      expect(
        (badCity as FailureResult<void>).error.code,
        'BRANCH_CITY_UNSUPPORTED',
      );

      final capReached = useCase(
        actorRole: FleetTeamRole.owner,
        branchName: 'Chi nhánh Quận 7',
        cityCode: 'SGN',
        address: '100 Nguyễn Lương Bằng, Quận 7',
        currentBranchCount: 5,
        policy: teamPolicy,
      );
      expect(
        (capReached as FailureResult<void>).error.code,
        'BRANCH_LIMIT_REACHED',
      );

      final valid = useCase(
        actorRole: FleetTeamRole.owner,
        branchName: 'Chi nhánh Hà Nội · Tây Hồ',
        cityCode: 'HAN',
        address: '12 Xuân Diệu, Tây Hồ, Hà Nội',
        currentBranchCount: 2,
        policy: teamPolicy,
      );
      expect(valid.isSuccess, isTrue);
    });

    test(
      'ValidateRbacMemberAssignmentUseCase prevents privilege escalation',
      () {
        const useCase = ValidateRbacMemberAssignmentUseCase();
        final escalated = useCase(
          actorRole: FleetTeamRole.branchManager,
          targetRole: FleetTeamRole.owner,
          fullName: 'Trần A',
          phoneNumber: '0901234567',
        );
        expect(
          (escalated as FailureResult<void>).error.code,
          'RBAC_PRIVILEGE_ESCALATION_BLOCKED',
        );

        final valid = useCase(
          actorRole: FleetTeamRole.branchManager,
          targetRole: FleetTeamRole.handoverStaff,
          fullName: 'Trần Minh Khôi',
          phoneNumber: '0901234567',
        );
        expect(valid.isSuccess, isTrue);
      },
    );

    test(
      'ValidateStaffAssignmentCreationUseCase rejects accountant assignee',
      () {
        const useCase = ValidateStaffAssignmentCreationUseCase();
        final now = DateTime.utc(2026, 12, 13);
        final accountant = FleetRbacMember(
          id: 'm1',
          userId: 'u1',
          fullName: 'Kế toán A',
          maskedPhone: '090***1111',
          role: FleetTeamRole.accountant,
          assignedBranchIds: const <String>[],
          invitedAtUtc: now,
        );
        final staff = FleetRbacMember(
          id: 'm2',
          userId: 'u2',
          fullName: 'Giao nhận B',
          maskedPhone: '090***2222',
          role: FleetTeamRole.handoverStaff,
          assignedBranchIds: const <String>['branch-sgn-q1'],
          invitedAtUtc: now,
        );

        final rejected = useCase(
          actorRole: FleetTeamRole.dispatcher,
          assignee: accountant,
          branchId: 'branch-sgn-q1',
          vehicleId: 'veh-001',
          locationLabel: 'Landmark 81',
        );
        expect(
          (rejected as FailureResult<void>).error.code,
          'ASSIGNEE_ROLE_INELIGIBLE',
        );

        final ok = useCase(
          actorRole: FleetTeamRole.dispatcher,
          assignee: staff,
          branchId: 'branch-sgn-q1',
          vehicleId: 'veh-001',
          locationLabel: 'Landmark 81',
        );
        expect(ok.isSuccess, isTrue);
      },
    );

    test('ValidateForegroundGpsCheckInUseCase rejects background & mocked GPS and enforces state flow', () {
      const useCase = ValidateForegroundGpsCheckInUseCase();
      final now = DateTime.utc(2026, 12, 13, 10);
      final pendingTask = StaffTaskAssignment(
        id: 't1',
        organizationId: 'org-1',
        branchId: 'b1',
        staffUserId: 'u2',
        staffName: 'Nhân viên B',
        vehicleId: 'veh-1',
        vehicleTitle: 'VinFast VF 8',
        licensePlate: '51K-882.19',
        taskType: StaffAssignmentType.deliveryCheckIn,
        scheduledAtUtc: now,
        locationLabel: 'Quận 1',
        status: StaffAssignmentStatus.pending,
      );

      final bgRejected = useCase(
        actorRole: FleetTeamRole.handoverStaff,
        assignment: pendingTask,
        checkIn: ForegroundGpsCheckIn(
          stage: StaffCheckInStage.accepted,
          latitude: 10.77,
          longitude: 106.70,
          accuracyMeters: 15,
          capturedAtUtc: now,
          isMocked: false,
          isForegroundOnly: false,
        ),
        policy: teamPolicy,
      );
      expect(
        (bgRejected as FailureResult<void>).error.code,
        'BACKGROUND_LOCATION_FORBIDDEN',
      );

      final mockRejected = useCase(
        actorRole: FleetTeamRole.handoverStaff,
        assignment: pendingTask,
        checkIn: ForegroundGpsCheckIn(
          stage: StaffCheckInStage.accepted,
          latitude: 10.77,
          longitude: 106.70,
          accuracyMeters: 15,
          capturedAtUtc: now,
          isMocked: true,
        ),
        policy: teamPolicy,
      );
      expect(
        (mockRejected as FailureResult<void>).error.code,
        'MOCK_GPS_REJECTED',
      );

      final invalidStage = useCase(
        actorRole: FleetTeamRole.handoverStaff,
        assignment: pendingTask,
        checkIn: ForegroundGpsCheckIn(
          stage: StaffCheckInStage.completed,
          latitude: 10.77,
          longitude: 106.70,
          accuracyMeters: 15,
          capturedAtUtc: now,
          isMocked: false,
        ),
        policy: teamPolicy,
      );
      expect(
        (invalidStage as FailureResult<void>).error.code,
        'ASSIGNMENT_INVALID_COMPLETE_STATE',
      );

      final validAccept = useCase(
        actorRole: FleetTeamRole.handoverStaff,
        assignment: pendingTask,
        checkIn: ForegroundGpsCheckIn(
          stage: StaffCheckInStage.accepted,
          latitude: 10.77,
          longitude: 106.70,
          accuracyMeters: 12,
          capturedAtUtc: now,
          isMocked: false,
        ),
        policy: teamPolicy,
      );
      expect(validAccept.isSuccess, isTrue);
    });
  });

  group(
    'WS 3 & WS 1 — Per-Vehicle P&L, Freemium, Law 91/2025 DPA & Zero-Deposit',
    () {
      const fleetPolicy = FleetV15PolicyConfig(
        ownerCommissionRate: 0.06,
        withholdingTaxRate: 0.10,
        freemiumMinOpenCalendarPercent: 65,
        proMonthlyFee: Money.vnd(399000),
        privateOrderServiceFeeRate: 0.015,
        platformDepositFloor: Money.vnd(3000000),
        zeroDepositMinTrustScore: 820,
        currentDpaVersion: 'DPA-2026-V1.5',
        miniSaasFullEnabled: true,
        trustScoreLiveEnabled: false,
      );

      test(
        'CalculateVehiclePnlUseCase computes exact integer VND net profit',
        () {
          const calculator = CalculateVehiclePnlUseCase();
          final report = calculator(
            input: const VehiclePnlInput(
              vehicleId: 'veh-1',
              vehicleTitle: 'VinFast VF 8 Plus',
              licensePlate: '51K-882.19',
              branchName: 'Quận 1',
              periodLabel: '12/2026',
              onPlatformRevenue: Money.vnd(20000000),
              offPlatformRevenue: Money.vnd(5000000),
              maintenanceCost: Money.vnd(1000000),
              inspectionCost: Money.vnd(340000),
              insuranceCost: Money.vnd(660000),
              bookedDays: 21,
              availableDays: 30,
              tripsCount: 8,
            ),
            policy: fleetPolicy,
          );

          expect(report.totalGrossRevenue.amount, 25000000);
          expect(report.platformCommission.amount, 1200000); // 6% of 20M
          expect(report.withholdingTaxNd117.amount, 2000000); // 10% of 20M
          expect(report.totalOperatingCosts.amount, 2000000);
          expect(report.netProfit.amount, 19800000);
          expect(report.utilizationPercent, closeTo(70.0, 0.01));
          expect(report.isProfitable, isTrue);
        },
      );

      test('EvaluateConditionalFreemiumUseCase gates on open calendar and holiday deposit', () {
        const evaluator = EvaluateConditionalFreemiumUseCase();
        final eligible = evaluator(
          platformOpenDaysPercent: 75,
          holidayCommitmentMet: true,
          holidayDepositHeld: const Money.vnd(5000000),
          subscribedToPro: false,
          policy: fleetPolicy,
        );
        expect(eligible.tier, FleetSaasPlanTier.conditionalFreemium);
        expect(eligible.freemiumEligible, isTrue);

        final restricted = evaluator(
          platformOpenDaysPercent: 50,
          holidayCommitmentMet: false,
          holidayDepositHeld: Money.zero,
          subscribedToPro: false,
          policy: fleetPolicy,
        );
        expect(restricted.tier, FleetSaasPlanTier.restrictedFreemium);
        expect(restricted.freemiumEligible, isFalse);

        final pro = evaluator(
          platformOpenDaysPercent: 50,
          holidayCommitmentMet: false,
          holidayDepositHeld: Money.zero,
          subscribedToPro: true,
          policy: fleetPolicy,
        );
        expect(pro.tier, FleetSaasPlanTier.proFleet);
      });

      test('ValidatePrivateCustomerOrderUseCase enforces signed DPA and Law 91/2025 customer consent', () {
        const useCase = ValidatePrivateCustomerOrderUseCase();
        final start = DateTime.utc(2026, 12, 20, 8);
        final end = DateTime.utc(2026, 12, 22, 8);
        const unsignedDpa = DpaConsentAgreement(
          agreementId: 'dpa-1',
          organizationId: 'org-1',
          dpaVersion: 'DPA-2026-V1.5',
          signed: false,
          legalSummaryVi: 'DPA',
        );
        final signedDpa = unsignedDpa.copyWith(
          signed: true,
          signerFullName: 'Nguyễn Minh Quân',
          signedAtUtc: DateTime.utc(2026, 12, 13),
        );

        final noDpa = useCase(
          actorRole: FleetTeamRole.owner,
          dpaAgreement: unsignedDpa,
          customerDataConsentGranted: true,
          customerName: 'Khách A',
          customerPhone: '0901234567',
          startAtUtc: start,
          endAtUtc: end,
          totalRevenue: const Money.vnd(2000000),
          policy: fleetPolicy,
        );
        expect((noDpa as FailureResult<Money>).error.code, 'DPA_NOT_SIGNED');

        final noConsent = useCase(
          actorRole: FleetTeamRole.owner,
          dpaAgreement: signedDpa,
          customerDataConsentGranted: false,
          customerName: 'Khách A',
          customerPhone: '0901234567',
          startAtUtc: start,
          endAtUtc: end,
          totalRevenue: const Money.vnd(2000000),
          policy: fleetPolicy,
        );
        expect(
          (noConsent as FailureResult<Money>).error.code,
          'CUSTOMER_DATA_CONSENT_REQUIRED',
        );

        final valid = useCase(
          actorRole: FleetTeamRole.owner,
          dpaAgreement: signedDpa,
          customerDataConsentGranted: true,
          customerName: 'Khách A',
          customerPhone: '0901234567',
          startAtUtc: start,
          endAtUtc: end,
          totalRevenue: const Money.vnd(2000000),
          policy: fleetPolicy,
        );
        expect((valid as Success<Money>).value.amount, 30000); // 1.5%
      });

      test('ValidateZeroDepositOptInUseCase requires active GPS and forbids loosening below platform floor', () {
        const useCase = ValidateZeroDepositOptInUseCase();
        const noGpsVehicle = VehicleZeroDepositPolicy(
          vehicleId: 'veh-no-gps',
          licensePlate: '51G-309.42',
          vehicleTitle: 'Hyundai Accent',
          hasActiveGpsDevice: false,
          allowZeroDepositOptIn: false,
          platformFloorDeposit: Money.vnd(3000000),
          ownerMinDeposit: Money.vnd(3000000),
          minTrustScoreRequired: 820,
        );
        const gpsVehicle = VehicleZeroDepositPolicy(
          vehicleId: 'veh-gps',
          licensePlate: '51K-882.19',
          vehicleTitle: 'VinFast VF 8',
          hasActiveGpsDevice: true,
          gpsDeviceId: 'GPS-01',
          allowZeroDepositOptIn: false,
          platformFloorDeposit: Money.vnd(3000000),
          ownerMinDeposit: Money.vnd(3000000),
          minTrustScoreRequired: 820,
        );

        final blockedNoGps = useCase(
          actorRole: FleetTeamRole.owner,
          currentPolicy: noGpsVehicle,
          requestedAllowZeroDepositOptIn: true,
          requestedOwnerMinDeposit: const Money.vnd(3000000),
        );
        expect(
          (blockedNoGps as FailureResult<void>).error.code,
          'GPS_REQUIRED_FOR_ZERO_DEPOSIT',
        );

        final blockedBelowFloor = useCase(
          actorRole: FleetTeamRole.owner,
          currentPolicy: gpsVehicle,
          requestedAllowZeroDepositOptIn: true,
          requestedOwnerMinDeposit: const Money.vnd(2000000),
        );
        expect(
          (blockedBelowFloor as FailureResult<void>).error.code,
          'OWNER_DEPOSIT_BELOW_PLATFORM_FLOOR',
        );

        final allowedTighten = useCase(
          actorRole: FleetTeamRole.owner,
          currentPolicy: gpsVehicle,
          requestedAllowZeroDepositOptIn: true,
          requestedOwnerMinDeposit: const Money.vnd(5000000),
        );
        expect(allowedTighten.isSuccess, isTrue);
      });
    },
  );

  group(
    'WS 5 & WS 4 — GPS Anti-Theft Privacy Modes & Fine Support Circuit Breaker',
    () {
      test('ResolveTrackingRefreshModeUseCase enforces 15-30m coarse < L3 and WS realtime >= L3 with ZERO engine cut-off', () {
        const resolver = ResolveTrackingRefreshModeUseCase();
        const policy = TrackingPolicyConfig(
          coarseRefreshMinMinutes: 15,
          coarseRefreshMaxMinutes: 30,
          defaultCoarseRefreshMinutes: 20,
          realtimeMinSeverityRank: 3,
          highRiskScoreThreshold: 70,
        );

        for (final level in <SecurityAlertLevel>[
          SecurityAlertLevel.l0,
          SecurityAlertLevel.l1,
          SecurityAlertLevel.l2,
        ]) {
          final decision = resolver(alertLevel: level, policy: policy);
          expect(decision.mode, TrackingRefreshMode.coarseP2pInterval);
          expect(decision.effectiveIntervalMinutes, inInclusiveRange(15, 30));
          expect(decision.realtimeStreamAuthorized, isFalse);
          expect(decision.privacyShieldActive, isTrue);
          expect(decision.remoteEngineCutoffAllowed, isFalse);
          expect(decision.backgroundAppLocationRequested, isFalse);
        }

        for (final level in <SecurityAlertLevel>[
          SecurityAlertLevel.l3,
          SecurityAlertLevel.l4,
        ]) {
          final decision = resolver(alertLevel: level, policy: policy);
          expect(decision.mode, TrackingRefreshMode.realtimeWebSocket);
          expect(decision.realtimeStreamAuthorized, isTrue);
          expect(decision.privacyShieldActive, isFalse);
          expect(decision.remoteEngineCutoffAllowed, isFalse);
          expect(decision.backgroundAppLocationRequested, isFalse);
        }
      });

      test('EvaluateFineSupportCircuitBreakerUseCase warns at >=70% and auto-closes at >80%', () {
        const evaluator = EvaluateFineSupportCircuitBreakerUseCase();
        const calculator = CalculateFinePilotSupportAmountUseCase();

        final activeEval = evaluator(
          policy: const FineSupportPilotPolicy(
            featureFlagEnabled: true,
            supportCapPerCase: Money.vnd(1500000),
            warningLossRatioPercent: 70,
            circuitBreakerLossRatioPercent: 80,
            currentLossRatioPercent: 45,
            fundedPoolAmount: Money.vnd(60000000),
            paidOutAmount: Money.vnd(27000000),
          ),
        );
        expect(activeEval.breakerStatus, FineSupportBreakerStatus.active);
        expect(activeEval.isAcceptingNewClaims, isTrue);

        final warningEval = evaluator(
          policy: const FineSupportPilotPolicy(
            featureFlagEnabled: true,
            supportCapPerCase: Money.vnd(1500000),
            warningLossRatioPercent: 70,
            circuitBreakerLossRatioPercent: 80,
            currentLossRatioPercent: 74,
            fundedPoolAmount: Money.vnd(60000000),
            paidOutAmount: Money.vnd(44400000),
          ),
        );
        expect(warningEval.breakerStatus, FineSupportBreakerStatus.warning);
        expect(warningEval.isAcceptingNewClaims, isTrue);

        final trippedEval = evaluator(
          policy: const FineSupportPilotPolicy(
            featureFlagEnabled: true,
            supportCapPerCase: Money.vnd(1500000),
            warningLossRatioPercent: 70,
            circuitBreakerLossRatioPercent: 80,
            currentLossRatioPercent: 82.5,
            fundedPoolAmount: Money.vnd(60000000),
            paidOutAmount: Money.vnd(49500000),
          ),
        );
        expect(
          trippedEval.breakerStatus,
          FineSupportBreakerStatus.trippedClosed,
        );
        expect(trippedEval.isAcceptingNewClaims, isFalse);
        expect(trippedEval.effectiveCapPerCase, Money.zero);

        final fineCase = TrafficFineCase(
          id: 'fine-1',
          vehicleId: 'veh-1',
          licensePlate: '51K-882.19',
          source: TrafficFineSource.vneTraffic,
          authorityNoticeCode: 'VNT-001',
          violationAtUtc: DateTime.utc(2026, 12, 10),
          fineAmount: const Money.vnd(4000000),
          noticeImageMediaId: 'img-1',
          status: TrafficFineStatus.matched,
          matchedBookingId: 'BK-001',
          fineHoldOffsetAmount: const Money.vnd(2000000),
          remainingFineHoldAmount: Money.zero,
          createdAtUtc: DateTime.utc(2026, 12, 12),
        );

        final eligible = calculator(
          fineCase: fineCase,
          pilotEvaluation: activeEval,
        );
        expect((eligible as Success<Money>).value.amount, 1500000); // capped

        final blocked = calculator(
          fineCase: fineCase,
          pilotEvaluation: trippedEval,
        );
        expect(
          (blocked as FailureResult<Money>).error.code,
          'FINE_SUPPORT_PILOT_CLOSED',
        );
      });
    },
  );
}
