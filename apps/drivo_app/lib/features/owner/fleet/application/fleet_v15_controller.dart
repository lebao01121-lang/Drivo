import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/feature_flags_provider.dart';
import '../../../../core/config/system_config_provider.dart';
import '../../calendar/application/calendar_controller.dart';
import '../../holiday_deposit/application/holiday_deposit_controller.dart';
import '../../holiday_deposit/domain/holiday_deposit_entities.dart';
import '../../team/application/team_controller.dart';
import '../../team/domain/fleet_team_role.dart';
import '../data/fleet_v15_repository_impl.dart';
import '../domain/fleet_v15_entities.dart';
import '../domain/fleet_v15_usecases.dart';

/// Trạng thái phân hệ P&L theo xe, Freemium có điều kiện, DPA + Đơn khách riêng & Zero-Deposit (V1.5).
final class OwnerFleetV15State {
  const OwnerFleetV15State({
    required this.orgId,
    required this.policy,
    required this.activeRole,
    required this.pnlReports,
    required this.saasPlanStatus,
    required this.dpaAgreement,
    required this.privateOrders,
    required this.zeroDepositPolicies,
    this.subscribedToPro = false,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final String orgId;
  final FleetV15PolicyConfig policy;
  final FleetTeamRole activeRole;
  final List<VehiclePnlReport> pnlReports;
  final FleetSaasPlanStatus saasPlanStatus;
  final DpaConsentAgreement? dpaAgreement;
  final List<PrivateCustomerOrder> privateOrders;
  final List<VehicleZeroDepositPolicy> zeroDepositPolicies;
  final bool subscribedToPro;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? feedbackMessage;

  static const FleetTeamRbacPolicy _rbac = FleetTeamRbacPolicy();

  bool get canViewPnl =>
      _rbac.canPerform(activeRole, TeamCapability.viewPnlAndFinance);
  bool get canManageDpaAndPrivateOrders =>
      _rbac.canPerform(activeRole, TeamCapability.manageDpaAndPrivateOrders);
  bool get canManageZeroDeposit =>
      _rbac.canPerform(activeRole, TeamCapability.manageZeroDepositPolicy);

  Money get totalFleetNetProfit =>
      Money.vnd(pnlReports.fold<int>(0, (sum, r) => sum + r.netProfit.amount));

  Money get totalFleetGrossRevenue => Money.vnd(
    pnlReports.fold<int>(0, (sum, r) => sum + r.totalGrossRevenue.amount),
  );

  double get averageUtilizationPercent {
    if (pnlReports.isEmpty) {
      return 0;
    }
    final total = pnlReports.fold<double>(
      0,
      (sum, r) => sum + r.utilizationPercent,
    );
    return total / pnlReports.length;
  }

  OwnerFleetV15State copyWith({
    FleetV15PolicyConfig? policy,
    FleetTeamRole? activeRole,
    List<VehiclePnlReport>? pnlReports,
    FleetSaasPlanStatus? saasPlanStatus,
    DpaConsentAgreement? dpaAgreement,
    List<PrivateCustomerOrder>? privateOrders,
    List<VehicleZeroDepositPolicy>? zeroDepositPolicies,
    bool? subscribedToPro,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return OwnerFleetV15State(
      orgId: orgId,
      policy: policy ?? this.policy,
      activeRole: activeRole ?? this.activeRole,
      pnlReports: pnlReports ?? this.pnlReports,
      saasPlanStatus: saasPlanStatus ?? this.saasPlanStatus,
      dpaAgreement: dpaAgreement ?? this.dpaAgreement,
      privateOrders: privateOrders ?? this.privateOrders,
      zeroDepositPolicies: zeroDepositPolicies ?? this.zeroDepositPolicies,
      subscribedToPro: subscribedToPro ?? this.subscribedToPro,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

final fleetV15PolicyProvider = Provider.autoDispose<FleetV15PolicyConfig>((
  ref,
) {
  final sysConfig = ref.watch(systemConfigProvider);
  final flags = ref.watch(featureFlagsProvider);
  final mapper = ref.watch(fleetV15PolicyMapperProvider);
  return mapper.fromSystemConfig(sysConfig, flags: flags);
});

/// Controller Riverpod 3.x (`autoDispose`) cho P&L theo xe, Freemium, DPA + Đơn khách riêng & Zero-Deposit.
final class OwnerFleetV15Controller extends Notifier<OwnerFleetV15State> {
  static const String _defaultOrgId = 'org-saigon-fleet-01';
  static const CalculateVehiclePnlUseCase _pnlCalculator =
      CalculateVehiclePnlUseCase();
  static const EvaluateConditionalFreemiumUseCase _freemiumEvaluator =
      EvaluateConditionalFreemiumUseCase();
  static const ValidateDpaSigningUseCase _dpaValidator =
      ValidateDpaSigningUseCase();
  static const ValidatePrivateCustomerOrderUseCase _privateOrderValidator =
      ValidatePrivateCustomerOrderUseCase();
  static const ValidateZeroDepositOptInUseCase _zeroDepositValidator =
      ValidateZeroDepositOptInUseCase();

  @override
  OwnerFleetV15State build() {
    final policy = ref.watch(fleetV15PolicyProvider);
    final activeRole = ref.watch(ownerActiveTeamRoleProvider);

    final initialHoliday = ref.read(holidayDepositControllerProvider);
    final initialCalendar = ref.read(ownerCalendarControllerProvider);
    final planStatus = _buildSaasPlanStatus(
      holidayState: initialHoliday,
      calendarState: initialCalendar,
      policy: policy,
      subscribedToPro: false,
    );

    ref.listen<HolidayDepositState>(holidayDepositControllerProvider, (
      _,
      nextHoliday,
    ) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        saasPlanStatus: _buildSaasPlanStatus(
          holidayState: nextHoliday,
          calendarState: ref.read(ownerCalendarControllerProvider),
          policy: state.policy,
          subscribedToPro: state.subscribedToPro,
        ),
      );
    });

    ref.listen<OwnerCalendarState>(ownerCalendarControllerProvider, (
      _,
      nextCalendar,
    ) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        saasPlanStatus: _buildSaasPlanStatus(
          holidayState: ref.read(holidayDepositControllerProvider),
          calendarState: nextCalendar,
          policy: state.policy,
          subscribedToPro: state.subscribedToPro,
        ),
      );
    });

    Future<void>.microtask(loadFleetV15Data);
    return OwnerFleetV15State(
      orgId: _defaultOrgId,
      policy: policy,
      activeRole: activeRole,
      pnlReports: const <VehiclePnlReport>[],
      saasPlanStatus: planStatus,
      dpaAgreement: null,
      privateOrders: const <PrivateCustomerOrder>[],
      zeroDepositPolicies: const <VehicleZeroDepositPolicy>[],
      isLoading: true,
    );
  }

  FleetSaasPlanStatus _buildSaasPlanStatus({
    required HolidayDepositState holidayState,
    required OwnerCalendarState calendarState,
    required FleetV15PolicyConfig policy,
    required bool subscribedToPro,
  }) {
    final activeHolidayDeposit = holidayState.deposits
        .where((d) => d.status == HolidayDepositStatus.activeHeldAtTgtt)
        .firstOrNull;
    final openPercent = _computeCalendarOpennessPercent(calendarState);
    return _freemiumEvaluator(
      platformOpenDaysPercent: openPercent,
      holidayCommitmentMet: activeHolidayDeposit != null,
      holidayDepositHeld: activeHolidayDeposit?.heldAmount ?? Money.zero,
      subscribedToPro: subscribedToPro,
      policy: policy,
    );
  }

  double _computeCalendarOpennessPercent(OwnerCalendarState calendarState) {
    if (calendarState.schedules.isEmpty) {
      return 78.0;
    }
    final avgHealth =
        calendarState.schedules.fold<double>(
          0,
          (sum, s) => sum + s.calendarHealthScore,
        ) /
        calendarState.schedules.length;
    return avgHealth.clamp(0.0, 100.0);
  }

  Future<void> loadFleetV15Data() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    final repo = ref.read(fleetV15RepositoryProvider);
    final pnlInputsRes = await repo.fetchVehiclePnlInputs(
      orgId: state.orgId,
      periodCode: '2026-12',
    );
    final dpaRes = await repo.fetchDpaAgreement(orgId: state.orgId);
    final ordersRes = await repo.fetchPrivateOrders(orgId: state.orgId);
    final zeroDepositRes = await repo.fetchZeroDepositPolicies();
    if (!ref.mounted) {
      return;
    }

    final pnlReports = pnlInputsRes.when(
      success: (inputs) => inputs
          .map((input) => _pnlCalculator(input: input, policy: state.policy))
          .toList(growable: false),
      failure: (_) => state.pnlReports,
    );

    state = state.copyWith(
      pnlReports: pnlReports,
      dpaAgreement: dpaRes.when(
        success: (dpa) => dpa,
        failure: (_) => state.dpaAgreement,
      ),
      privateOrders: ordersRes.when(
        success: (orders) => orders,
        failure: (_) => state.privateOrders,
      ),
      zeroDepositPolicies: zeroDepositRes.when(
        success: (policies) => policies,
        failure: (_) => state.zeroDepositPolicies,
      ),
      isLoading: false,
    );
  }

  void toggleProSubscription(bool enabled) {
    final nextPlan = _freemiumEvaluator(
      platformOpenDaysPercent: state.saasPlanStatus.platformOpenDaysPercent,
      holidayCommitmentMet: state.saasPlanStatus.holidayCommitmentMet,
      holidayDepositHeld: state.saasPlanStatus.holidayDepositHeld,
      subscribedToPro: enabled,
      policy: state.policy,
    );
    state = state.copyWith(
      subscribedToPro: enabled,
      saasPlanStatus: nextPlan,
      feedbackMessage: enabled
          ? 'Đã chuyển sang gói Mini-SaaS Pro (${state.policy.proMonthlyFee.format()}/tháng).'
          : 'Đã quay về chế độ Freemium có điều kiện theo BR-12.',
    );
  }

  Future<Result<DpaConsentAgreement>> signDpaAgreement({
    required String signerFullName,
    required String otpCode,
  }) async {
    final validation = _dpaValidator(
      actorRole: state.activeRole,
      signerFullName: signerFullName,
      otpCode: otpCode,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<DpaConsentAgreement>(validation.error);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final repo = ref.read(fleetV15RepositoryProvider);
    final result = await repo.signDpaAgreement(
      orgId: state.orgId,
      dpaVersion: state.policy.currentDpaVersion,
      signerFullName: signerFullName,
      otpCode: otpCode,
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (signedDpa) {
        state = state.copyWith(
          dpaAgreement: signedDpa,
          isSubmitting: false,
          feedbackMessage:
              'Đã ký Thỏa thuận Xử lý Dữ liệu điện tử DPA (${signedDpa.dpaVersion}) tuân thủ Luật 91/2025.',
        );
        return Success<DpaConsentAgreement>(signedDpa);
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<DpaConsentAgreement>(failure);
      },
    );
  }

  Future<Result<PrivateCustomerOrder>> createPrivateOrder({
    required String vehicleId,
    required String licensePlate,
    required String vehicleTitle,
    required String customerName,
    required String customerPhone,
    required bool customerDataConsentGranted,
    required DateTime startAtUtc,
    required DateTime endAtUtc,
    required Money totalRevenue,
    String note = '',
  }) async {
    final dpa = state.dpaAgreement;
    if (dpa == null) {
      const err = ValidationFailure(
        code: 'DPA_NOT_LOADED',
        message: 'Chưa tải được trạng thái DPA Luật 91/2025.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<PrivateCustomerOrder>(err);
    }

    final feeValidation = _privateOrderValidator(
      actorRole: state.activeRole,
      dpaAgreement: dpa,
      customerDataConsentGranted: customerDataConsentGranted,
      customerName: customerName,
      customerPhone: customerPhone,
      startAtUtc: startAtUtc,
      endAtUtc: endAtUtc,
      totalRevenue: totalRevenue,
      policy: state.policy,
    );
    if (feeValidation is FailureResult<Money>) {
      state = state.copyWith(errorMessage: feeValidation.error.message);
      return FailureResult<PrivateCustomerOrder>(feeValidation.error);
    }

    final saasFee = (feeValidation as Success<Money>).value;
    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final repo = ref.read(fleetV15RepositoryProvider);
    final result = await repo.createPrivateOrder(
      orgId: state.orgId,
      vehicleId: vehicleId,
      licensePlate: licensePlate,
      vehicleTitle: vehicleTitle,
      customerName: customerName,
      customerPhone: customerPhone,
      customerDataConsentGranted: customerDataConsentGranted,
      dpaAgreementId: dpa.agreementId,
      startAtUtc: startAtUtc,
      endAtUtc: endAtUtc,
      totalRevenue: totalRevenue,
      saasServiceFee: saasFee,
      note: note,
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (order) async {
        await loadFleetV15Data();
        if (!ref.mounted) {
          return Success<PrivateCustomerOrder>(order);
        }
        state = state.copyWith(
          isSubmitting: false,
          feedbackMessage:
              'Đã tạo Đơn khách riêng cho xe ${order.licensePlate} (phí Mini-SaaS ${order.saasServiceFee.format()}) và cập nhật P&L.',
        );
        return Success<PrivateCustomerOrder>(order);
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<PrivateCustomerOrder>(failure);
      },
    );
  }

  Future<Result<VehicleZeroDepositPolicy>> updateZeroDepositPolicy({
    required String vehicleId,
    required bool allowZeroDepositOptIn,
    required Money ownerMinDeposit,
  }) async {
    final current = state.zeroDepositPolicies
        .where((p) => p.vehicleId == vehicleId)
        .firstOrNull;
    if (current == null) {
      const err = ValidationFailure(
        code: 'VEHICLE_DEPOSIT_POLICY_NOT_FOUND',
        message: 'Không tìm thấy phương tiện cần cập nhật chính sách cọc.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<VehicleZeroDepositPolicy>(err);
    }

    final validation = _zeroDepositValidator(
      actorRole: state.activeRole,
      currentPolicy: current,
      requestedAllowZeroDepositOptIn: allowZeroDepositOptIn,
      requestedOwnerMinDeposit: ownerMinDeposit,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<VehicleZeroDepositPolicy>(validation.error);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final repo = ref.read(fleetV15RepositoryProvider);
    final result = await repo.updateZeroDepositPolicy(
      vehicleId: vehicleId,
      allowZeroDepositOptIn: allowZeroDepositOptIn,
      ownerMinDeposit: ownerMinDeposit,
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (updated) async {
        await loadFleetV15Data();
        if (!ref.mounted) {
          return Success<VehicleZeroDepositPolicy>(updated);
        }
        state = state.copyWith(
          isSubmitting: false,
          feedbackMessage: updated.allowZeroDepositOptIn
              ? 'Đã bật tham gia Miễn thế chấp (Zero-Deposit Opt-In) cho xe ${updated.licensePlate} · Sàn cọc chủ xe ${updated.ownerMinDeposit.format()}.'
              : 'Đã cập nhật sàn cọc tối thiểu ${updated.ownerMinDeposit.format()} cho xe ${updated.licensePlate}.',
        );
        return Success<VehicleZeroDepositPolicy>(updated);
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<VehicleZeroDepositPolicy>(failure);
      },
    );
  }
}

final ownerFleetV15ControllerProvider =
    NotifierProvider.autoDispose<OwnerFleetV15Controller, OwnerFleetV15State>(
      OwnerFleetV15Controller.new,
    );
