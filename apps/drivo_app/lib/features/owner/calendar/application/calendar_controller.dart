import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../fleet/application/fleet_controller.dart';
import '../../fleet/domain/fleet_role.dart';
import '../data/calendar_repository_impl.dart';
import '../domain/calendar_entities.dart';
import '../domain/calendar_usecases.dart';

/// Trạng thái Lịch xe Gantt Mini-SaaS lưu offline `drift`, nhập lịch 2 chạm & Sức khỏe lịch.
final class OwnerCalendarState {
  const OwnerCalendarState({
    required this.policy,
    required this.activeRole,
    required this.schedules,
    required this.healthByVehicleId,
    this.selectedVehicleId,
    this.isLoading = false,
    this.isMutating = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final CalendarPolicyConfig policy;
  final FleetMemberRole activeRole;
  final List<VehicleCalendarSchedule> schedules;
  final Map<String, CalendarHealthEvaluation> healthByVehicleId;
  final String? selectedVehicleId;
  final bool isLoading;
  final bool isMutating;
  final String? errorMessage;
  final String? feedbackMessage;

  VehicleCalendarSchedule? get selectedSchedule {
    if (schedules.isEmpty) {
      return null;
    }
    if (selectedVehicleId == null) {
      return schedules.first;
    }
    return schedules
            .where((s) => s.vehicleId == selectedVehicleId)
            .firstOrNull ??
        schedules.first;
  }

  int get pendingOfflineBlocksCount {
    var count = 0;
    for (final schedule in schedules) {
      for (final block in schedule.blocks) {
        if (block.syncStatus != CalendarSyncStatus.synced) {
          count++;
        }
      }
    }
    return count;
  }

  OwnerCalendarState copyWith({
    CalendarPolicyConfig? policy,
    FleetMemberRole? activeRole,
    List<VehicleCalendarSchedule>? schedules,
    Map<String, CalendarHealthEvaluation>? healthByVehicleId,
    String? selectedVehicleId,
    bool? isLoading,
    bool? isMutating,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return OwnerCalendarState(
      policy: policy ?? this.policy,
      activeRole: activeRole ?? this.activeRole,
      schedules: schedules ?? this.schedules,
      healthByVehicleId: healthByVehicleId ?? this.healthByVehicleId,
      selectedVehicleId: selectedVehicleId ?? this.selectedVehicleId,
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

final calendarPolicyProvider = Provider.autoDispose<CalendarPolicyConfig>((
  ref,
) {
  final sysConfig = ref.watch(systemConfigProvider);
  final mapper = ref.watch(calendarPolicyMapperProvider);
  return mapper.fromSystemConfig(sysConfig);
});

/// Controller Riverpod 3.x (`autoDispose`) cho Lịch xe Gantt & nhập lịch ngoài sàn 2 chạm.
final class OwnerCalendarController extends Notifier<OwnerCalendarState> {
  static const Uuid _uuid = Uuid();
  static const EvaluateCalendarHealthUseCase _healthEvaluator =
      EvaluateCalendarHealthUseCase();
  static const ValidateCalendarBlockUseCase _blockValidator =
      ValidateCalendarBlockUseCase();
  static const ValidateBufferMinutesUseCase _bufferValidator =
      ValidateBufferMinutesUseCase();
  static const FleetPermissionPolicy _permissionPolicy =
      FleetPermissionPolicy();

  @override
  OwnerCalendarState build() {
    final policy = ref.watch(calendarPolicyProvider);
    final activeRole = ref.watch(ownerActiveFleetRoleProvider);
    Future<void>.microtask(loadSchedules);
    return OwnerCalendarState(
      policy: policy,
      activeRole: activeRole,
      schedules: const <VehicleCalendarSchedule>[],
      healthByVehicleId: const <String, CalendarHealthEvaluation>{},
      isLoading: true,
    );
  }

  Future<void> loadSchedules() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    final repo = ref.read(ownerCalendarRepositoryProvider);
    final result = await repo.fetchSchedules();
    if (!ref.mounted) {
      return;
    }
    result.when(
      success: (schedules) {
        final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
        final healthMap = _evaluateHealthMap(schedules, nowUtc);
        state = state.copyWith(
          schedules: schedules,
          healthByVehicleId: healthMap,
          selectedVehicleId:
              state.selectedVehicleId ??
              (schedules.isNotEmpty ? schedules.first.vehicleId : null),
          isLoading: false,
        );
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
      },
    );
  }

  void selectVehicle(String vehicleId) {
    state = state.copyWith(selectedVehicleId: vehicleId, clearMessages: true);
  }

  /// Nhập lịch bận ngoài sàn 2 chạm (lưu offline `drift` ngay lập tức + đồng bộ Backend).
  Future<Result<VehicleCalendarBlock>> addTwoTapBusyBlock({
    required String vehicleId,
    required DateTime startAtUtc,
    required DateTime endAtUtc,
    CalendarBlockReason reason = CalendarBlockReason.offPlatformBooking,
    String note = '',
  }) async {
    final schedule = state.schedules
        .where((s) => s.vehicleId == vehicleId)
        .firstOrNull;
    if (schedule == null) {
      const err = ValidationFailure(
        code: 'VEHICLE_CALENDAR_NOT_FOUND',
        message: 'Không tìm thấy lịch phương tiện.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<VehicleCalendarBlock>(err);
    }

    final validation = _blockValidator(
      schedule: schedule,
      startAtUtc: startAtUtc,
      endAtUtc: endAtUtc,
      actorRole: state.activeRole,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<VehicleCalendarBlock>(validation.error);
    }

    state = state.copyWith(isMutating: true, clearMessages: true);
    final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final candidate = VehicleCalendarBlock(
      id: 'blk-${_uuid.v4()}',
      vehicleId: vehicleId,
      startAtUtc: startAtUtc.toUtc(),
      endAtUtc: endAtUtc.toUtc(),
      reason: reason,
      note: note.trim().isEmpty ? reason.labelVi : note.trim(),
      syncStatus: CalendarSyncStatus.pendingSync,
      createdAtUtc: nowUtc,
    );

    final repo = ref.read(ownerCalendarRepositoryProvider);
    final result = await repo.createBusyBlock(
      block: candidate,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (saved) async {
        await loadSchedules();
        state = state.copyWith(
          isMutating: false,
          feedbackMessage: saved.syncStatus == CalendarSyncStatus.synced
              ? 'Đã khóa lịch 2 chạm và đồng bộ lên máy chủ.'
              : 'Đã lưu lịch bận vào bộ nhớ offline (Drift) — sẽ tự đồng bộ khi có mạng.',
        );
        return Success<VehicleCalendarBlock>(saved);
      },
      failure: (failure) {
        state = state.copyWith(
          isMutating: false,
          errorMessage: failure.message,
        );
        return FailureResult<VehicleCalendarBlock>(failure);
      },
    );
  }

  Future<Result<void>> removeBusyBlock({
    required String vehicleId,
    required String blockId,
  }) async {
    final schedule = state.schedules
        .where((s) => s.vehicleId == vehicleId)
        .firstOrNull;
    final targetBlock = schedule?.blocks
        .where((b) => b.id == blockId)
        .firstOrNull;
    if (targetBlock != null && targetBlock.isPlatformBooking) {
      const err = ValidationFailure(
        code: 'CANNOT_DELETE_PLATFORM_BOOKING',
        message: 'Không thể xóa trực tiếp khung lịch đơn Drivo đã xác nhận.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<void>(err);
    }

    final repo = ref.read(ownerCalendarRepositoryProvider);
    final result = await repo.deleteBusyBlock(
      vehicleId: vehicleId,
      blockId: blockId,
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (_) async {
        await loadSchedules();
        state = state.copyWith(feedbackMessage: 'Đã mở lại khung giờ trống.');
        return const Success<void>(null);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<void>(failure);
      },
    );
  }

  Future<Result<int>> updateBufferMinutes({
    required String vehicleId,
    required int bufferMinutes,
  }) async {
    final validation = _bufferValidator(
      bufferMinutes: bufferMinutes,
      policy: state.policy,
      actorRole: state.activeRole,
    );
    if (validation is FailureResult<int>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return validation;
    }

    final repo = ref.read(ownerCalendarRepositoryProvider);
    final result = await repo.updateBufferMinutes(
      vehicleId: vehicleId,
      bufferMinutes: bufferMinutes,
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (minutes) async {
        await loadSchedules();
        state = state.copyWith(
          feedbackMessage:
              'Đã cập nhật thời gian đệm giữa các chuyến: $minutes phút.',
        );
        return Success<int>(minutes);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<int>(failure);
      },
    );
  }

  Future<Result<bool>> toggleInstantBook({
    required String vehicleId,
    required bool enabled,
  }) async {
    final auth = _permissionPolicy.assertAuthorized(
      state.activeRole,
      OwnerModuleCapability.manageVehicles,
      customMessage: 'Chỉ Chủ bãi xe (FLEET_OWNER) mới được bật/tắt chế độ Đặt xe nhanh (Instant Book).',
    );
    if (auth is FailureResult<void>) {
      state = state.copyWith(errorMessage: auth.error.message);
      return FailureResult<bool>(auth.error);
    }

    final health = state.healthByVehicleId[vehicleId];
    if (enabled && (health == null || !health.instantBookEligible)) {
      final err = ValidationFailure(
        code: 'INSTANT_BOOK_HEALTH_BELOW_THRESHOLD',
        message: health != null && health.blockingReasons.isNotEmpty
            ? health.blockingReasons.first
            : 'Xe chưa đạt chuẩn Sức khỏe lịch để mở Đặt xe nhanh (BR-12).',
      );
      state = state.copyWith(errorMessage: err.message);
      return FailureResult<bool>(err);
    }

    final repo = ref.read(ownerCalendarRepositoryProvider);
    final result = await repo.setInstantBookEnabled(
      vehicleId: vehicleId,
      enabled: enabled,
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (value) async {
        await loadSchedules();
        state = state.copyWith(
          feedbackMessage: value
              ? 'Đã bật Instant Book cho xe đạt chuẩn Sức khỏe lịch.'
              : 'Đã tắt Instant Book (chuyển sang Request-to-Book).',
        );
        return Success<bool>(value);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<bool>(failure);
      },
    );
  }

  Future<void> syncPendingBlocks() async {
    state = state.copyWith(isMutating: true, clearMessages: true);
    final repo = ref.read(ownerCalendarRepositoryProvider);
    final result = await repo.syncPendingOfflineBlocks();
    if (!ref.mounted) {
      return;
    }
    await loadSchedules();
    if (!ref.mounted) {
      return;
    }
    result.when(
      success: (count) {
        state = state.copyWith(
          isMutating: false,
          feedbackMessage: count > 0
              ? 'Đã đồng bộ $count khối lịch offline lên máy chủ.'
              : 'Lịch offline đã lưu an toàn trong Drift (chờ kết nối máy chủ).',
        );
      },
      failure: (failure) {
        state = state.copyWith(
          isMutating: false,
          errorMessage: failure.message,
        );
      },
    );
  }

  Map<String, CalendarHealthEvaluation> _evaluateHealthMap(
    List<VehicleCalendarSchedule> schedules,
    DateTime nowUtc,
  ) {
    final map = <String, CalendarHealthEvaluation>{};
    for (final schedule in schedules) {
      map[schedule.vehicleId] = _healthEvaluator(
        schedule: schedule,
        policy: state.policy,
        serverNowUtc: nowUtc,
      );
    }
    return Map<String, CalendarHealthEvaluation>.unmodifiable(map);
  }
}

final ownerCalendarControllerProvider =
    NotifierProvider.autoDispose<OwnerCalendarController, OwnerCalendarState>(
      OwnerCalendarController.new,
    );
