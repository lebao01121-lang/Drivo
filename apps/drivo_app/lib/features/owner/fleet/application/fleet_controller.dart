import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../../../shared/domain/session_state.dart' as app_session;
import '../data/fleet_repository_impl.dart';
import '../domain/fleet_entities.dart';
import '../domain/fleet_role.dart';
import '../domain/fleet_usecases.dart';

/// Trạng thái quản lý Đội xe, giấy tờ pháp lý & Tổ chức (`FLEET_OWNER` / `FLEET_STAFF`).
final class OwnerFleetState {
  const OwnerFleetState({
    required this.policy,
    required this.activeRole,
    required this.vehicles,
    required this.complianceByVehicleId,
    required this.maintenanceByVehicleId,
    this.organization,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final FleetPolicyConfig policy;
  final FleetMemberRole activeRole;
  final List<OwnerVehicle> vehicles;
  final Map<String, VehicleComplianceReport> complianceByVehicleId;
  final Map<String, MaintenanceReminderStatus> maintenanceByVehicleId;
  final FleetOrganization? organization;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? feedbackMessage;

  bool get canManageVehicles => const FleetPermissionPolicy().canPerform(
    activeRole,
    OwnerModuleCapability.manageVehicles,
  );

  bool get canManageStaff => const FleetPermissionPolicy().canPerform(
    activeRole,
    OwnerModuleCapability.manageFleetStaff,
  );

  OwnerFleetState copyWith({
    FleetPolicyConfig? policy,
    FleetMemberRole? activeRole,
    List<OwnerVehicle>? vehicles,
    Map<String, VehicleComplianceReport>? complianceByVehicleId,
    Map<String, MaintenanceReminderStatus>? maintenanceByVehicleId,
    FleetOrganization? organization,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return OwnerFleetState(
      policy: policy ?? this.policy,
      activeRole: activeRole ?? this.activeRole,
      vehicles: vehicles ?? this.vehicles,
      complianceByVehicleId:
          complianceByVehicleId ?? this.complianceByVehicleId,
      maintenanceByVehicleId:
          maintenanceByVehicleId ?? this.maintenanceByVehicleId,
      organization: organization ?? this.organization,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

/// Quản lý vai trò nội bộ Đội xe (`FLEET_OWNER` / `FLEET_STAFF`), đồng bộ hai chiều với `sessionProvider`.
class OwnerActiveFleetRoleNotifier extends Notifier<FleetMemberRole> {
  @override
  FleetMemberRole build() {
    final sessionFleetRole = ref.watch(
      app_session.sessionProvider.select((s) => s.fleetRole),
    );
    return sessionFleetRole == app_session.FleetMemberRole.fleetStaff
        ? FleetMemberRole.fleetStaff
        : FleetMemberRole.fleetOwner;
  }

  Future<void> switchFleetRole(FleetMemberRole nextRole) async {
    final repo = ref.read(fleetRepositoryProvider);
    await repo.setActiveFleetRole(nextRole);
    final currentSession = ref.read(app_session.sessionProvider);
    ref
        .read(app_session.sessionProvider.notifier)
        .updateOwnerStatus(
          currentSession.ownerStatus,
          fleetRole: nextRole == FleetMemberRole.fleetStaff
              ? app_session.FleetMemberRole.fleetStaff
              : app_session.FleetMemberRole.fleetOwner,
        );
    state = nextRole;
  }
}

final ownerActiveFleetRoleProvider =
    NotifierProvider.autoDispose<OwnerActiveFleetRoleNotifier, FleetMemberRole>(
      OwnerActiveFleetRoleNotifier.new,
    );

final fleetPolicyProvider = Provider.autoDispose<FleetPolicyConfig>((ref) {
  final sysConfig = ref.watch(systemConfigProvider);
  final mapper = ref.watch(fleetPolicyMapperProvider);
  return mapper.fromSystemConfig(sysConfig);
});

/// Controller Riverpod 3.x (`autoDispose`) cho phân hệ Đội xe & Hồ sơ pháp lý.
final class OwnerFleetController extends Notifier<OwnerFleetState> {
  static const Uuid _uuid = Uuid();
  static const EvaluateVehicleLegalComplianceUseCase _complianceUseCase =
      EvaluateVehicleLegalComplianceUseCase();
  static const ValidateVehicleOnboardingUseCase _onboardingValidator =
      ValidateVehicleOnboardingUseCase();
  static const CalculateDeliveryFeeUseCase _deliveryFeeCalculator =
      CalculateDeliveryFeeUseCase();
  static const EvaluateMaintenanceReminderUseCase _maintenanceEvaluator =
      EvaluateMaintenanceReminderUseCase();
  static const FleetPermissionPolicy _permissionPolicy =
      FleetPermissionPolicy();

  @override
  OwnerFleetState build() {
    final policy = ref.watch(fleetPolicyProvider);
    final activeRole = ref.watch(ownerActiveFleetRoleProvider);
    Future<void>.microtask(loadFleet);
    return OwnerFleetState(
      policy: policy,
      activeRole: activeRole,
      vehicles: const <OwnerVehicle>[],
      complianceByVehicleId: const <String, VehicleComplianceReport>{},
      maintenanceByVehicleId: const <String, MaintenanceReminderStatus>{},
      isLoading: true,
    );
  }

  Future<void> loadFleet() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    final repo = ref.read(fleetRepositoryProvider);
    final vehiclesResult = await repo.fetchVehicles();
    final orgResult = await repo.fetchOrganization();
    if (!ref.mounted) {
      return;
    }

    vehiclesResult.when(
      success: (vehicles) {
        final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
        final compliance = <String, VehicleComplianceReport>{};
        final maintenance = <String, MaintenanceReminderStatus>{};
        final normalizedVehicles = <OwnerVehicle>[];

        for (final vehicle in vehicles) {
          final report = _complianceUseCase(
            vehicle: vehicle,
            policy: state.policy,
            nowUtc: nowUtc,
          );
          compliance[vehicle.id] = report;
          if (vehicle.maintenanceSchedule != null) {
            maintenance[vehicle.id] = _maintenanceEvaluator(
              schedule: vehicle.maintenanceSchedule!,
              policy: state.policy,
              nowUtc: nowUtc,
            );
          }
          normalizedVehicles.add(
            vehicle.copyWith(
              autoHidden: vehicle.autoHidden || report.shouldAutoHide,
              autoHiddenReason: report.shouldAutoHide
                  ? (report.alertMessages.isNotEmpty
                        ? report.alertMessages.first
                        : 'Giấy tờ đăng kiểm / TNDS đã hết hạn.')
                  : vehicle.autoHiddenReason,
            ),
          );
        }

        final org = orgResult.when(success: (o) => o, failure: (_) => null);
        state = state.copyWith(
          vehicles: List<OwnerVehicle>.unmodifiable(normalizedVehicles),
          complianceByVehicleId:
              Map<String, VehicleComplianceReport>.unmodifiable(compliance),
          maintenanceByVehicleId:
              Map<String, MaintenanceReminderStatus>.unmodifiable(maintenance),
          organization: org,
          isLoading: false,
        );
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
      },
    );
  }

  Future<Result<OwnerVehicle>> submitNewVehicle(OwnerVehicle vehicle) async {
    final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final validation = _onboardingValidator(
      vehicle: vehicle,
      actorRole: state.activeRole,
      policy: state.policy,
      nowUtc: nowUtc,
    );
    if (validation is FailureResult<VehicleComplianceReport>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<OwnerVehicle>(validation.error);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final repo = ref.read(fleetRepositoryProvider);
    final result = await repo.submitVehicle(
      vehicle,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (created) async {
        await loadFleet();
        state = state.copyWith(
          isSubmitting: false,
          feedbackMessage:
              'Đã gửi hồ sơ xe ${created.displayTitle} (${created.licensePlate}) chờ kiểm định.',
        );
        return Success<OwnerVehicle>(created);
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<OwnerVehicle>(failure);
      },
    );
  }

  Future<Result<OwnerVehicle>> updateDeliveryConfig({
    required String vehicleId,
    required VehicleDeliveryConfig config,
  }) async {
    final auth = _permissionPolicy.assertAuthorized(
      state.activeRole,
      OwnerModuleCapability.manageVehicles,
      customMessage: 'Nhân viên giao nhận (FLEET_STAFF) không có quyền sửa cấu hình phí giao xe.',
    );
    if (auth is FailureResult<void>) {
      state = state.copyWith(errorMessage: auth.error.message);
      return FailureResult<OwnerVehicle>(auth.error);
    }
    if (config.enabled &&
        config.maxRadiusKm > state.policy.maxDeliveryRadiusKm) {
      final err = ValidationFailure(
        code: 'DELIVERY_RADIUS_EXCEEDED',
        message:
            'Bán kính giao xe vượt tối đa ${state.policy.maxDeliveryRadiusKm} km.',
      );
      state = state.copyWith(errorMessage: err.message);
      return FailureResult<OwnerVehicle>(err);
    }
    if (config.enabled &&
        config.feePerKm.amount > state.policy.maxDeliveryFeePerKm.amount) {
      final err = ValidationFailure(
        code: 'DELIVERY_FEE_CAP_EXCEEDED',
        message:
            'Phí giao xe vượt trần ${state.policy.maxDeliveryFeePerKm.format()}/km.',
      );
      state = state.copyWith(errorMessage: err.message);
      return FailureResult<OwnerVehicle>(err);
    }

    final repo = ref.read(fleetRepositoryProvider);
    final result = await repo.updateDeliveryConfig(
      vehicleId: vehicleId,
      config: config,
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (updated) async {
        await loadFleet();
        state = state.copyWith(
          feedbackMessage: 'Đã cập nhật cấu hình giao xe tận nơi.',
        );
        return Success<OwnerVehicle>(updated);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<OwnerVehicle>(failure);
      },
    );
  }

  Result<Money> estimateDeliveryFee({
    required double distanceKm,
    required VehicleDeliveryConfig config,
  }) {
    return _deliveryFeeCalculator(
      distanceKm: distanceKm,
      config: config,
      policy: state.policy,
    );
  }

  Future<Result<OwnerVehicle>> recordMaintenance({
    required String vehicleId,
    required VehicleMaintenanceSchedule schedule,
  }) async {
    final repo = ref.read(fleetRepositoryProvider);
    final result = await repo.updateMaintenanceSchedule(
      vehicleId: vehicleId,
      schedule: schedule,
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (updated) async {
        await loadFleet();
        state = state.copyWith(
          feedbackMessage: 'Đã lưu lịch bảo dưỡng định kỳ cho xe.',
        );
        return Success<OwnerVehicle>(updated);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<OwnerVehicle>(failure);
      },
    );
  }

  Future<Result<FleetMember>> inviteFleetStaff({
    required String fullName,
    required String phoneNumber,
  }) async {
    final auth = _permissionPolicy.assertAuthorized(
      state.activeRole,
      OwnerModuleCapability.manageFleetStaff,
      customMessage: 'Chỉ Chủ bãi xe (FLEET_OWNER) mới được mời Nhân viên giao nhận (FLEET_STAFF).',
    );
    if (auth is FailureResult<void>) {
      state = state.copyWith(errorMessage: auth.error.message);
      return FailureResult<FleetMember>(auth.error);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final repo = ref.read(fleetRepositoryProvider);
    final result = await repo.inviteFleetStaff(
      fullName: fullName,
      phoneNumber: phoneNumber,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (member) async {
        await loadFleet();
        state = state.copyWith(
          isSubmitting: false,
          feedbackMessage:
              'Đã thêm nhân viên giao nhận ${member.fullName} (FLEET_STAFF).',
        );
        return Success<FleetMember>(member);
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<FleetMember>(failure);
      },
    );
  }

  Future<Result<void>> removeFleetStaff(String memberId) async {
    final auth = _permissionPolicy.assertAuthorized(
      state.activeRole,
      OwnerModuleCapability.manageFleetStaff,
    );
    if (auth is FailureResult<void>) {
      state = state.copyWith(errorMessage: auth.error.message);
      return auth;
    }

    final repo = ref.read(fleetRepositoryProvider);
    final result = await repo.removeFleetStaff(memberId: memberId);
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (_) async {
        await loadFleet();
        state = state.copyWith(
          feedbackMessage: 'Đã gỡ quyền nhân viên giao nhận khỏi đội xe.',
        );
        return const Success<void>(null);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<void>(failure);
      },
    );
  }
}

final ownerFleetControllerProvider =
    NotifierProvider.autoDispose<OwnerFleetController, OwnerFleetState>(
      OwnerFleetController.new,
    );
