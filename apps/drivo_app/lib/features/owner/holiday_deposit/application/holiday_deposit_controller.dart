import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../fleet/application/fleet_controller.dart';
import '../../fleet/domain/fleet_role.dart';
import '../data/holiday_deposit_repository_impl.dart';
import '../domain/holiday_deposit_entities.dart';
import '../domain/holiday_deposit_usecases.dart';

/// Trạng thái quản lý Ký quỹ cam kết Lễ Tết qua đối tác TGTT (BR-02).
final class HolidayDepositState {
  const HolidayDepositState({
    required this.policy,
    required this.activeRole,
    required this.deposits,
    required this.eligibilityByDepositId,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final HolidayDepositPolicy policy;
  final FleetMemberRole activeRole;
  final List<HolidayCommitmentDeposit> deposits;
  final Map<String, HolidayCalendarEligibility> eligibilityByDepositId;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? feedbackMessage;

  bool get canManageHolidayDeposit => const FleetPermissionPolicy().canPerform(
    activeRole,
    OwnerModuleCapability.manageHolidayDeposit,
  );

  HolidayDepositState copyWith({
    HolidayDepositPolicy? policy,
    FleetMemberRole? activeRole,
    List<HolidayCommitmentDeposit>? deposits,
    Map<String, HolidayCalendarEligibility>? eligibilityByDepositId,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return HolidayDepositState(
      policy: policy ?? this.policy,
      activeRole: activeRole ?? this.activeRole,
      deposits: deposits ?? this.deposits,
      eligibilityByDepositId:
          eligibilityByDepositId ?? this.eligibilityByDepositId,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

final holidayDepositPolicyProvider = Provider.autoDispose<HolidayDepositPolicy>(
  (ref) {
    final sysConfig = ref.watch(systemConfigProvider);
    final mapper = ref.watch(holidayDepositPolicyMapperProvider);
    return mapper.fromSystemConfig(sysConfig);
  },
);

/// Controller Riverpod 3.x (`autoDispose`) cho Ký quỹ cam kết Lễ Tết (BR-02).
final class HolidayDepositController extends Notifier<HolidayDepositState> {
  static const Uuid _uuid = Uuid();
  static const EvaluateHolidayAvailabilityUseCase _evaluator =
      EvaluateHolidayAvailabilityUseCase();
  static const FleetPermissionPolicy _permissionPolicy =
      FleetPermissionPolicy();

  @override
  HolidayDepositState build() {
    final policy = ref.watch(holidayDepositPolicyProvider);
    final activeRole = ref.watch(ownerActiveFleetRoleProvider);
    Future<void>.microtask(loadDeposits);
    return HolidayDepositState(
      policy: policy,
      activeRole: activeRole,
      deposits: const <HolidayCommitmentDeposit>[],
      eligibilityByDepositId: const <String, HolidayCalendarEligibility>{},
      isLoading: true,
    );
  }

  Future<void> loadDeposits() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    final repo = ref.read(holidayDepositRepositoryProvider);
    final result = await repo.fetchHolidayDeposits(policy: state.policy);
    if (!ref.mounted) {
      return;
    }
    result.when(
      success: (deposits) {
        state = state.copyWith(
          deposits: deposits,
          eligibilityByDepositId: _computeEligibilityMap(deposits),
          isLoading: false,
        );
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
      },
    );
  }

  Future<Result<HolidayCommitmentDeposit>> initiateDeposit({
    required String periodId,
    required int vehicleCount,
  }) async {
    final auth = _permissionPolicy.assertAuthorized(
      state.activeRole,
      OwnerModuleCapability.manageHolidayDeposit,
      customMessage: 'Nhân viên giao nhận (FLEET_STAFF) không có quyền thực hiện Ký quỹ cam kết Lễ Tết.',
    );
    if (auth is FailureResult<void>) {
      state = state.copyWith(errorMessage: auth.error.message);
      return FailureResult<HolidayCommitmentDeposit>(auth.error);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final requiredAmount = state.policy.requiredTotalForVehicles(vehicleCount);
    final repo = ref.read(holidayDepositRepositoryProvider);
    final result = await repo.initiateDepositViaTgtt(
      periodId: periodId,
      vehicleCount: vehicleCount,
      amount: requiredAmount,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (updated) async {
        await loadDeposits();
        state = state.copyWith(
          isSubmitting: false,
          feedbackMessage:
              updated.status == HolidayDepositStatus.activeHeldAtTgtt
              ? 'TGTT đã xác nhận Ký quỹ cam kết Lễ Tết (${requiredAmount.format()}). Bạn có thể mở lịch Lễ Tết ngay.'
              : 'Đã tạo mã VietQR ký quỹ tại đối tác TGTT (${requiredAmount.format()}). Lịch mở ngay khi TGTT gửi IPN xác nhận.',
        );
        return Success<HolidayCommitmentDeposit>(updated);
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<HolidayCommitmentDeposit>(failure);
      },
    );
  }

  Future<Result<HolidayCommitmentDeposit>> confirmSandboxDepositIpn(
    String depositId,
  ) async {
    final auth = _permissionPolicy.assertAuthorized(
      state.activeRole,
      OwnerModuleCapability.manageHolidayDeposit,
    );
    if (auth is FailureResult<void>) {
      state = state.copyWith(errorMessage: auth.error.message);
      return FailureResult<HolidayCommitmentDeposit>(auth.error);
    }

    final repo = ref.read(holidayDepositRepositoryProvider);
    final result = await repo.confirmSandboxDepositIpn(
      depositId: depositId,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (updated) async {
        await loadDeposits();
        state = state.copyWith(
          feedbackMessage: 'Đã nhận IPN xác nhận ký quỹ Lễ Tết tại TGTT — đủ điều kiện mở lịch Lễ Tết.',
        );
        return Success<HolidayCommitmentDeposit>(updated);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<HolidayCommitmentDeposit>(failure);
      },
    );
  }

  Future<Result<HolidayCommitmentDeposit>> toggleHolidayCalendar({
    required String depositId,
    required bool open,
  }) async {
    final target = state.deposits.where((d) => d.id == depositId).firstOrNull;
    if (target == null) {
      const err = ValidationFailure(
        code: 'HOLIDAY_DEPOSIT_NOT_FOUND',
        message: 'Không tìm thấy đợt Lễ Tết.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<HolidayCommitmentDeposit>(err);
    }

    final check = _evaluator.assertCanToggleHolidayCalendar(
      deposit: target,
      policy: state.policy,
      actorRole: state.activeRole,
      open: open,
    );
    if (check is FailureResult<void>) {
      state = state.copyWith(errorMessage: check.error.message);
      return FailureResult<HolidayCommitmentDeposit>(check.error);
    }

    final repo = ref.read(holidayDepositRepositoryProvider);
    final result = await repo.setHolidayCalendarOpen(
      depositId: depositId,
      open: open,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (updated) async {
        await loadDeposits();
        state = state.copyWith(
          feedbackMessage: open
              ? 'Đã mở lịch cho thuê ${updated.period.name} theo cam kết BR-02.'
              : 'Đã tạm đóng lịch cho thuê ${updated.period.name}.',
        );
        return Success<HolidayCommitmentDeposit>(updated);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<HolidayCommitmentDeposit>(failure);
      },
    );
  }

  Future<Result<HolidayCommitmentDeposit>> requestRefund(
    String depositId,
  ) async {
    final target = state.deposits.where((d) => d.id == depositId).firstOrNull;
    if (target == null) {
      const err = ValidationFailure(
        code: 'HOLIDAY_DEPOSIT_NOT_FOUND',
        message: 'Không tìm thấy khoản ký quỹ Lễ Tết.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<HolidayCommitmentDeposit>(err);
    }

    final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final check = _evaluator.assertCanRequestRefund(
      deposit: target,
      actorRole: state.activeRole,
      serverNowUtc: nowUtc,
    );
    if (check is FailureResult<void>) {
      state = state.copyWith(errorMessage: check.error.message);
      return FailureResult<HolidayCommitmentDeposit>(check.error);
    }

    final repo = ref.read(holidayDepositRepositoryProvider);
    final result = await repo.requestRefundAfterHoliday(
      depositId: depositId,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (updated) async {
        await loadDeposits();
        state = state.copyWith(
          feedbackMessage: 'Đã gửi lệnh hoàn Ký quỹ Lễ Tết về tài khoản ngân hàng chính chủ qua TGTT.',
        );
        return Success<HolidayCommitmentDeposit>(updated);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<HolidayCommitmentDeposit>(failure);
      },
    );
  }

  Map<String, HolidayCalendarEligibility> _computeEligibilityMap(
    List<HolidayCommitmentDeposit> deposits,
  ) {
    final map = <String, HolidayCalendarEligibility>{};
    for (final deposit in deposits) {
      map[deposit.id] = _evaluator.evaluate(
        deposit: deposit,
        policy: state.policy,
      );
    }
    return Map<String, HolidayCalendarEligibility>.unmodifiable(map);
  }
}

final holidayDepositControllerProvider =
    NotifierProvider.autoDispose<HolidayDepositController, HolidayDepositState>(
      HolidayDepositController.new,
    );
