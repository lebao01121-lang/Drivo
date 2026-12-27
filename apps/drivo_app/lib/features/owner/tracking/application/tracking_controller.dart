import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/feature_flags_provider.dart';
import '../../../../core/config/system_config_provider.dart';
import '../../team/application/team_controller.dart';
import '../../team/domain/fleet_team_role.dart';
import '../data/tracking_repository_impl.dart';
import '../domain/tracking_entities.dart';
import '../domain/tracking_usecases.dart';

/// Trạng thái phân hệ Bản đồ An ninh GPS chống trộm cho Chủ xe (`/o/tracking` — BR-14 + V2.0 Dual-GPS SOC L4).
final class OwnerTrackingState {
  const OwnerTrackingState({
    required this.policy,
    required this.activeRole,
    required this.vehicles,
    this.dualGpsSocEnabled = true,
    this.selectedVehicleId,
    this.realtimeStreamConnected = false,
    this.realtimePacketsReceived = 0,
    this.isLoading = false,
    this.isRefreshing = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final TrackingPolicyConfig policy;
  final FleetTeamRole activeRole;
  final List<VehicleTrackingSnapshot> vehicles;
  final bool dualGpsSocEnabled;
  final String? selectedVehicleId;
  final bool realtimeStreamConnected;
  final int realtimePacketsReceived;
  final bool isLoading;
  final bool isRefreshing;
  final String? errorMessage;
  final String? feedbackMessage;

  static const FleetTeamRbacPolicy _rbac = FleetTeamRbacPolicy();

  bool get canViewTracking =>
      _rbac.canPerform(activeRole, TeamCapability.viewGpsTracking);

  VehicleTrackingSnapshot? get selectedVehicle {
    if (vehicles.isEmpty) {
      return null;
    }
    if (selectedVehicleId == null) {
      return vehicles.first;
    }
    for (final v in vehicles) {
      if (v.vehicleId == selectedVehicleId) {
        return v;
      }
    }
    return vehicles.first;
  }

  OwnerTrackingState copyWith({
    TrackingPolicyConfig? policy,
    FleetTeamRole? activeRole,
    List<VehicleTrackingSnapshot>? vehicles,
    bool? dualGpsSocEnabled,
    String? selectedVehicleId,
    bool? realtimeStreamConnected,
    int? realtimePacketsReceived,
    bool? isLoading,
    bool? isRefreshing,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return OwnerTrackingState(
      policy: policy ?? this.policy,
      activeRole: activeRole ?? this.activeRole,
      vehicles: vehicles ?? this.vehicles,
      dualGpsSocEnabled: dualGpsSocEnabled ?? this.dualGpsSocEnabled,
      selectedVehicleId: selectedVehicleId ?? this.selectedVehicleId,
      realtimeStreamConnected:
          realtimeStreamConnected ?? this.realtimeStreamConnected,
      realtimePacketsReceived:
          realtimePacketsReceived ?? this.realtimePacketsReceived,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

final trackingPolicyProvider = Provider.autoDispose<TrackingPolicyConfig>((
  ref,
) {
  final sysConfig = ref.watch(systemConfigProvider);
  final mapper = ref.watch(trackingPolicyMapperProvider);
  return mapper.fromSystemConfig(sysConfig);
});

/// Controller Riverpod 3.x (`autoDispose`) cho Bản đồ An ninh GPS Chủ xe (WS 5 BR-14).
///
/// Đảm bảo quy tắc bảo vệ quyền riêng tư:
/// - Khi cảnh báo `< L3`: KHÔNG kết nối WebSocket realtime, giữ chu kỳ làm mới 15–30 phút.
/// - Khi cảnh báo `≥ L3`: tự động mở WebSocket realtime và tự hủy subscription khi đóng màn hình.
final class OwnerTrackingController extends Notifier<OwnerTrackingState> {
  static const ResolveTrackingRefreshModeUseCase _modeResolver =
      ResolveTrackingRefreshModeUseCase();
  static const ValidateSecurityAlertActionUseCase _alertValidator =
      ValidateSecurityAlertActionUseCase();
  static const ValidateSocL4IncidentActionUseCase _socValidator =
      ValidateSocL4IncidentActionUseCase();

  StreamSubscription<VehicleTelemetryPoint>? _realtimeSubscription;

  @override
  OwnerTrackingState build() {
    final policy = ref.watch(trackingPolicyProvider);
    final activeRole = ref.watch(ownerActiveTeamRoleProvider);
    final flags = ref.watch(featureFlagsProvider);
    final dualGpsEnabled = flags.isDualGpsSocEnabled;

    ref.onDispose(() {
      unawaited(_realtimeSubscription?.cancel());
      _realtimeSubscription = null;
    });

    Future<void>.microtask(loadTrackedVehicles);
    return OwnerTrackingState(
      policy: policy,
      activeRole: activeRole,
      vehicles: const <VehicleTrackingSnapshot>[],
      dualGpsSocEnabled: dualGpsEnabled,
      isLoading: true,
    );
  }

  Future<void> loadTrackedVehicles() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    final repo = ref.read(ownerTrackingRepositoryProvider);
    final result = await repo.fetchTrackedVehicles();
    if (!ref.mounted) {
      return;
    }

    result.when(
      success: (vehicles) {
        final normalized = vehicles
            .map(
              (v) => v.copyWith(
                refreshDecision: _modeResolver(
                  alertLevel: v.riskSummary.level,
                  policy: state.policy,
                ),
              ),
            )
            .toList(growable: false);
        final selectedId =
            state.selectedVehicleId ??
            (normalized.isNotEmpty ? normalized.first.vehicleId : null);
        state = state.copyWith(
          vehicles: normalized,
          selectedVehicleId: selectedId,
          isLoading: false,
        );
        _syncRealtimeStreamForSelectedVehicle();
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
      },
    );
  }

  void selectVehicle(String vehicleId) {
    state = state.copyWith(selectedVehicleId: vehicleId, clearMessages: true);
    _syncRealtimeStreamForSelectedVehicle();
  }

  Future<Result<VehicleTrackingSnapshot>> refreshCoarseNow() async {
    final selected = state.selectedVehicle;
    if (selected == null) {
      const err = ValidationFailure(
        code: 'NO_TRACKED_VEHICLE',
        message: 'Chưa có phương tiện gắn GPS nào được chọn.',
      );
      return const FailureResult<VehicleTrackingSnapshot>(err);
    }

    state = state.copyWith(isRefreshing: true, clearMessages: true);
    final repo = ref.read(ownerTrackingRepositoryProvider);
    final result = await repo.refreshVehicleCoarse(
      vehicleId: selected.vehicleId,
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (updated) {
        final nextList = state.vehicles
            .map((v) => v.vehicleId == updated.vehicleId ? updated : v)
            .toList(growable: false);
        state = state.copyWith(
          vehicles: nextList,
          isRefreshing: false,
          feedbackMessage: updated.refreshDecision.realtimeStreamAuthorized
              ? 'Đã đồng bộ tọa độ realtime (${updated.riskSummary.level.apiValue}).'
              : 'Đã cập nhật điểm vị trí định kỳ (${updated.refreshDecision.effectiveIntervalMinutes} phút/lần · chế độ P2P riêng tư).',
        );
        return Success<VehicleTrackingSnapshot>(updated);
      },
      failure: (failure) {
        state = state.copyWith(
          isRefreshing: false,
          errorMessage: failure.message,
        );
        return FailureResult<VehicleTrackingSnapshot>(failure);
      },
    );
  }

  Future<Result<SecurityAlertRecord>> acknowledgeAlert(String alertId) async {
    final selected = state.selectedVehicle;
    if (selected == null) {
      return const FailureResult<SecurityAlertRecord>(
        ValidationFailure(
          code: 'NO_TRACKED_VEHICLE',
          message: 'Không có phương tiện nào đang được chọn.',
        ),
      );
    }
    final targetAlert = selected.alerts
        .where((a) => a.id == alertId)
        .firstOrNull;
    if (targetAlert == null) {
      return const FailureResult<SecurityAlertRecord>(
        ValidationFailure(
          code: 'SECURITY_ALERT_NOT_FOUND',
          message: 'Không tìm thấy bản ghi cảnh báo.',
        ),
      );
    }

    final validation = _alertValidator(
      actorRole: state.activeRole,
      alert: targetAlert,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<SecurityAlertRecord>(validation.error);
    }

    final repo = ref.read(ownerTrackingRepositoryProvider);
    final result = await repo.acknowledgeAlert(
      vehicleId: selected.vehicleId,
      alertId: alertId,
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (updatedAlert) async {
        await loadTrackedVehicles();
        if (!ref.mounted) {
          return Success<SecurityAlertRecord>(updatedAlert);
        }
        state = state.copyWith(
          feedbackMessage:
              'Đã xác nhận tiếp nhận cảnh báo ${updatedAlert.level.apiValue}.',
        );
        return Success<SecurityAlertRecord>(updatedAlert);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<SecurityAlertRecord>(failure);
      },
    );
  }

  /// Chuyển mức cảnh báo an ninh (dùng trong sandbox DEV để kiểm chứng tự động bật/tắt WebSocket tại ngưỡng L3).
  Future<Result<VehicleTrackingSnapshot>> simulateAlertLevel(
    SecurityAlertLevel level,
  ) async {
    final selected = state.selectedVehicle;
    if (selected == null) {
      return const FailureResult<VehicleTrackingSnapshot>(
        ValidationFailure(
          code: 'NO_TRACKED_VEHICLE',
          message: 'Không có phương tiện nào đang được chọn.',
        ),
      );
    }

    final repo = ref.read(ownerTrackingRepositoryProvider);
    final result = await repo.evaluateSimulatedAlertLevel(
      vehicleId: selected.vehicleId,
      level: level,
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (updated) {
        final nextList = state.vehicles
            .map((v) => v.vehicleId == updated.vehicleId ? updated : v)
            .toList(growable: false);
        state = state.copyWith(
          vehicles: nextList,
          feedbackMessage: updated.refreshDecision.explanationVi,
        );
        _syncRealtimeStreamForSelectedVehicle();
        return Success<VehicleTrackingSnapshot>(updated);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<VehicleTrackingSnapshot>(failure);
      },
    );
  }

  /// Giả lập cắt dây nguồn GPS Chính trong khi GPS Phụ ẩn vẫn di chuyển -> L4 tức thì & mở SOC `< 10m` SLA.
  Future<Result<VehicleTrackingSnapshot>> simulateDualGpsWireCutTamper() async {
    final selected = state.selectedVehicle;
    if (selected == null) {
      return const FailureResult<VehicleTrackingSnapshot>(
        ValidationFailure(
          code: 'NO_TRACKED_VEHICLE',
          message: 'Không có phương tiện nào đang được chọn.',
        ),
      );
    }

    final repo = ref.read(ownerTrackingRepositoryProvider);
    final res = await repo.simulateDualGpsWireCutTamper(
      vehicleId: selected.vehicleId,
    );
    if (!ref.mounted) {
      return res;
    }

    return res.when(
      success: (updated) {
        final nextList = state.vehicles
            .map((v) => v.vehicleId == updated.vehicleId ? updated : v)
            .toList(growable: false);
        state = state.copyWith(
          vehicles: nextList,
          feedbackMessage:
              updated.dualGpsHealth?.correlationSummaryVi ??
              'Đã kích hoạt đối chiếu chéo Dual-GPS -> SOC L4 (< ${state.policy.socL4SlaTargetMinutes} phút).',
        );
        _syncRealtimeStreamForSelectedVehicle();
        return Success<VehicleTrackingSnapshot>(updated);
      },
      failure: (f) {
        state = state.copyWith(errorMessage: f.message);
        return FailureResult<VehicleTrackingSnapshot>(f);
      },
    );
  }

  /// Xác nhận tiếp nhận sự cố SOC L4 trong khung `< 10 phút` SLA.
  Future<Result<SocL4SlaIncident>> acknowledgeActiveSocL4Incident() async {
    final selected = state.selectedVehicle;
    final incident = selected?.dualGpsHealth?.activeSocIncident;
    final validation = _socValidator(
      actorRole: state.activeRole,
      incident: incident,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<SocL4SlaIncident>(validation.error);
    }

    final repo = ref.read(ownerTrackingRepositoryProvider);
    final res = await repo.acknowledgeSocL4Incident(
      vehicleId: selected!.vehicleId,
      ticketId: incident!.ticketId,
    );
    if (!ref.mounted) {
      return res;
    }

    return res.when(
      success: (acked) async {
        await loadTrackedVehicles();
        if (!ref.mounted) {
          return Success<SocL4SlaIncident>(acked);
        }
        state = state.copyWith(
          feedbackMessage:
              'SOC 24/7 đã tiếp nhận sự cố ${acked.ticketId} trong khung SLA < ${acked.slaTargetMinutes} phút.',
        );
        return Success<SocL4SlaIncident>(acked);
      },
      failure: (f) {
        state = state.copyWith(errorMessage: f.message);
        return FailureResult<SocL4SlaIncident>(f);
      },
    );
  }

  /// Xuất Hồ sơ Pháp lý Công an 1 chạm (WORM + lịch sử Dual-GPS — không tắt máy từ xa).
  Future<Result<SocL4SlaIncident>> exportActivePoliceLegalPack() async {
    final selected = state.selectedVehicle;
    final incident = selected?.dualGpsHealth?.activeSocIncident;
    final validation = _socValidator(
      actorRole: state.activeRole,
      incident: incident,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<SocL4SlaIncident>(validation.error);
    }

    final repo = ref.read(ownerTrackingRepositoryProvider);
    final res = await repo.exportPoliceLegalPack(
      vehicleId: selected!.vehicleId,
      ticketId: incident!.ticketId,
    );
    if (!ref.mounted) {
      return res;
    }

    return res.when(
      success: (exported) async {
        await loadTrackedVehicles();
        if (!ref.mounted) {
          return Success<SocL4SlaIncident>(exported);
        }
        state = state.copyWith(
          feedbackMessage:
              'Đã xuất Hồ sơ Pháp lý Công an (WORM + tọa độ Dual-GPS) cho phiếu ${exported.ticketId}.',
        );
        return Success<SocL4SlaIncident>(exported);
      },
      failure: (f) {
        state = state.copyWith(errorMessage: f.message);
        return FailureResult<SocL4SlaIncident>(f);
      },
    );
  }

  void _syncRealtimeStreamForSelectedVehicle() {
    unawaited(_realtimeSubscription?.cancel());
    _realtimeSubscription = null;

    final selected = state.selectedVehicle;
    if (selected == null ||
        !selected.refreshDecision.realtimeStreamAuthorized) {
      if (state.realtimeStreamConnected) {
        state = state.copyWith(realtimeStreamConnected: false);
      }
      return;
    }

    // CHỈ mở luồng WebSocket thời gian thực khi cảnh báo đạt ≥ L3.
    final repo = ref.read(ownerTrackingRepositoryProvider);
    final vehicleId = selected.vehicleId;
    state = state.copyWith(realtimeStreamConnected: true);
    _realtimeSubscription = repo
        .watchRealtimeSecurityStream(vehicleId: vehicleId)
        .listen((point) {
          if (!ref.mounted) {
            return;
          }
          final nextList = state.vehicles
              .map(
                (v) =>
                    v.vehicleId == vehicleId ? v.copyWith(telemetry: point) : v,
              )
              .toList(growable: false);
          state = state.copyWith(
            vehicles: nextList,
            realtimePacketsReceived: state.realtimePacketsReceived + 1,
          );
        });
  }
}

final ownerTrackingControllerProvider =
    NotifierProvider.autoDispose<OwnerTrackingController, OwnerTrackingState>(
      OwnerTrackingController.new,
    );
