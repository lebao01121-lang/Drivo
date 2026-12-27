import 'dart:convert';

import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../../../core/network/api_client_provider.dart';
import '../domain/calendar_entities.dart';
import '../domain/calendar_repository.dart';
import 'owner_calendar_drift_store.dart';

/// Đọc tham số động cho Lịch xe & Sức khỏe lịch từ `SystemConfig`.
final class CalendarPolicyMapper {
  const CalendarPolicyMapper();

  static const String _sandboxFallbackJson = '''
{
  "version": "owner-calendar-fallback-v1",
  "updatedAt": "2026-12-13T00:00:00.000Z",
  "configs": {
    "calendar.min_buffer_minutes": 30,
    "calendar.max_buffer_minutes": 360,
    "calendar.max_cancellation_rate_percent": 3.0,
    "calendar.stale_hours_threshold": 48
  }
}
''';

  static final PublicSystemConfigResponseDto _fallbackDto =
      PublicSystemConfigResponseDto.fromJson(
        jsonDecode(_sandboxFallbackJson) as Map<String, Object?>,
      );

  CalendarPolicyConfig fromSystemConfig(SystemConfigState state) {
    final dto = state.dto;
    int readInt(List<String> keys) =>
        dto.readInt(keys) ?? _fallbackDto.readInt(keys) ?? 0;
    double readDouble(List<String> keys) =>
        dto.readDouble(keys) ?? _fallbackDto.readDouble(keys) ?? 0;

    return CalendarPolicyConfig(
      defaultBufferMinutes: state.bookingBufferMinutes,
      minBufferMinutes: readInt(const <String>['calendar.min_buffer_minutes']),
      maxBufferMinutes: readInt(const <String>['calendar.max_buffer_minutes']),
      instantBookMinHealthScore: state.instantBookMinCalendarHealth,
      maxCancellationRatePercent: readDouble(const <String>[
        'calendar.max_cancellation_rate_percent',
      ]),
      staleCalendarHoursThreshold: readInt(const <String>[
        'calendar.stale_hours_threshold',
      ]),
    );
  }
}

/// Repository Lịch xe Gantt offline-first lưu trước vào `drift` rồi đồng bộ lên Backend.
final class OwnerCalendarRepositoryImpl implements OwnerCalendarRepository {
  OwnerCalendarRepositoryImpl({
    required this.apiClient,
    required this.localStore,
    required this.policyReader,
    required this.isBackendLive,
  });

  final DrivoApiClient apiClient;
  final OwnerCalendarLocalStore localStore;
  final CalendarPolicyConfig Function() policyReader;
  final bool Function() isBackendLive;

  bool _seeded = false;
  final List<VehicleCalendarSchedule> _schedules = <VehicleCalendarSchedule>[];

  Future<void> _ensureSeeded() async {
    if (_seeded) {
      return;
    }
    _seeded = true;
    final policy = policyReader();
    final now = DateTime.now().toUtc();
    final todayStart = DateTime.utc(now.year, now.month, now.day, 2);

    final initialVehicles = <VehicleCalendarSchedule>[
      VehicleCalendarSchedule(
        vehicleId: 'veh-hcm-001',
        vehicleTitle: 'VinFast VF 8 Plus 2025',
        licensePlate: '51K-882.19',
        bufferMinutes: policy.defaultBufferMinutes,
        calendarHealthScore: 94,
        cancellationRatePercent: 1.2,
        lastCalendarUpdatedAtUtc: now.subtract(const Duration(hours: 3)),
        instantBookEnabled: true,
        blocks: <VehicleCalendarBlock>[
          VehicleCalendarBlock(
            id: 'blk-drivo-001',
            vehicleId: 'veh-hcm-001',
            startAtUtc: todayStart.add(const Duration(days: 1)),
            endAtUtc: todayStart.add(const Duration(days: 3)),
            reason: CalendarBlockReason.platformBooking,
            note: 'Đơn #BK-8821 · Đã xác nhận TGTT',
            syncStatus: CalendarSyncStatus.synced,
            bookingId: 'BK-8821',
            createdAtUtc: now.subtract(const Duration(days: 2)),
          ),
        ],
      ),
      VehicleCalendarSchedule(
        vehicleId: 'veh-hcm-002',
        vehicleTitle: 'Mitsubishi Xpander Cross 2024',
        licensePlate: '51H-456.78',
        bufferMinutes: policy.defaultBufferMinutes,
        calendarHealthScore: 89,
        cancellationRatePercent: 2.0,
        lastCalendarUpdatedAtUtc: now.subtract(const Duration(hours: 6)),
        instantBookEnabled: true,
        blocks: <VehicleCalendarBlock>[
          VehicleCalendarBlock(
            id: 'blk-off-002',
            vehicleId: 'veh-hcm-002',
            startAtUtc: todayStart.add(const Duration(days: 2)),
            endAtUtc: todayStart.add(const Duration(days: 3)),
            reason: CalendarBlockReason.offPlatformBooking,
            note: 'Khách quen gọi Zalo (nhập 2 chạm)',
            syncStatus: CalendarSyncStatus.synced,
            createdAtUtc: now.subtract(const Duration(hours: 6)),
          ),
        ],
      ),
      VehicleCalendarSchedule(
        vehicleId: 'veh-hcm-003',
        vehicleTitle: 'Hyundai Accent MT 2023',
        licensePlate: '51G-309.42',
        bufferMinutes: policy.defaultBufferMinutes,
        calendarHealthScore: 76,
        cancellationRatePercent: 4.5,
        lastCalendarUpdatedAtUtc: now.subtract(const Duration(hours: 60)),
        instantBookEnabled: false,
        blocks: const <VehicleCalendarBlock>[],
      ),
    ];

    for (final vehicle in initialVehicles) {
      final persistedBlocks = await localStore.listBlocks(vehicle.vehicleId);
      final persistedBuffer = await localStore.readBufferMinutes(
        vehicle.vehicleId,
      );

      if (persistedBlocks.isEmpty && vehicle.blocks.isNotEmpty) {
        for (final seedBlock in vehicle.blocks) {
          await localStore.upsertBlock(seedBlock);
        }
      }
      final mergedBlocks = persistedBlocks.isNotEmpty
          ? persistedBlocks
          : vehicle.blocks;
      _schedules.add(
        vehicle.copyWith(
          bufferMinutes: persistedBuffer ?? vehicle.bufferMinutes,
          blocks: mergedBlocks,
        ),
      );
    }
  }

  @override
  Future<Result<List<VehicleCalendarSchedule>>> fetchSchedules() async {
    await _ensureSeeded();
    final refreshed = <VehicleCalendarSchedule>[];
    for (final schedule in _schedules) {
      final blocks = await localStore.listBlocks(schedule.vehicleId);
      final buffer =
          await localStore.readBufferMinutes(schedule.vehicleId) ??
          schedule.bufferMinutes;
      refreshed.add(schedule.copyWith(blocks: blocks, bufferMinutes: buffer));
    }
    _schedules
      ..clear()
      ..addAll(refreshed);
    return Success<List<VehicleCalendarSchedule>>(
      List<VehicleCalendarSchedule>.unmodifiable(_schedules),
    );
  }

  @override
  Future<Result<VehicleCalendarBlock>> createBusyBlock({
    required VehicleCalendarBlock block,
    required String idempotencyKey,
  }) async {
    await _ensureSeeded();
    var savedBlock = block.copyWith(syncStatus: CalendarSyncStatus.pendingSync);
    await localStore.upsertBlock(savedBlock);

    if (isBackendLive()) {
      final remoteResult = await apiClient.createCalendarBlock(
        vehicleId: block.vehicleId,
        startAt: block.startAtUtc,
        endAt: block.endAtUtc,
        reason: block.reason.apiValue,
        note: block.note,
      );
      if (remoteResult.isSuccess) {
        savedBlock = savedBlock.copyWith(syncStatus: CalendarSyncStatus.synced);
        await localStore.upsertBlock(savedBlock);
      }
    }

    final idx = _schedules.indexWhere((s) => s.vehicleId == block.vehicleId);
    if (idx >= 0) {
      final blocks = await localStore.listBlocks(block.vehicleId);
      _schedules[idx] = _schedules[idx].copyWith(
        blocks: blocks,
        lastCalendarUpdatedAtUtc: DateTime.now().toUtc(),
      );
    }
    return Success<VehicleCalendarBlock>(savedBlock);
  }

  @override
  Future<Result<void>> deleteBusyBlock({
    required String vehicleId,
    required String blockId,
  }) async {
    await _ensureSeeded();
    await localStore.deleteBlock(blockId);
    final idx = _schedules.indexWhere((s) => s.vehicleId == vehicleId);
    if (idx >= 0) {
      final blocks = await localStore.listBlocks(vehicleId);
      _schedules[idx] = _schedules[idx].copyWith(
        blocks: blocks,
        lastCalendarUpdatedAtUtc: DateTime.now().toUtc(),
      );
    }
    return const Success<void>(null);
  }

  @override
  Future<Result<int>> updateBufferMinutes({
    required String vehicleId,
    required int bufferMinutes,
  }) async {
    await _ensureSeeded();
    await localStore.saveBufferMinutes(vehicleId, bufferMinutes);
    final idx = _schedules.indexWhere((s) => s.vehicleId == vehicleId);
    if (idx >= 0) {
      _schedules[idx] = _schedules[idx].copyWith(bufferMinutes: bufferMinutes);
    }
    return Success<int>(bufferMinutes);
  }

  @override
  Future<Result<bool>> setInstantBookEnabled({
    required String vehicleId,
    required bool enabled,
  }) async {
    await _ensureSeeded();
    final idx = _schedules.indexWhere((s) => s.vehicleId == vehicleId);
    if (idx >= 0) {
      _schedules[idx] = _schedules[idx].copyWith(instantBookEnabled: enabled);
    }
    return Success<bool>(enabled);
  }

  @override
  Future<Result<int>> syncPendingOfflineBlocks() async {
    await _ensureSeeded();
    var syncedCount = 0;
    for (var i = 0; i < _schedules.length; i++) {
      final schedule = _schedules[i];
      final blocks = await localStore.listBlocks(schedule.vehicleId);
      for (final block in blocks) {
        if (block.syncStatus == CalendarSyncStatus.synced) {
          continue;
        }
        if (!isBackendLive()) {
          continue;
        }
        final result = await apiClient.createCalendarBlock(
          vehicleId: block.vehicleId,
          startAt: block.startAtUtc,
          endAt: block.endAtUtc,
          reason: block.reason.apiValue,
          note: block.note,
        );
        if (result.isSuccess) {
          await localStore.upsertBlock(
            block.copyWith(syncStatus: CalendarSyncStatus.synced),
          );
          syncedCount++;
        }
      }
      final updatedBlocks = await localStore.listBlocks(schedule.vehicleId);
      _schedules[i] = schedule.copyWith(blocks: updatedBlocks);
    }
    return Success<int>(syncedCount);
  }
}

final calendarPolicyMapperProvider = Provider<CalendarPolicyMapper>(
  (ref) => const CalendarPolicyMapper(),
);

final ownerCalendarRepositoryProvider = Provider<OwnerCalendarRepository>((
  ref,
) {
  final apiClient = ref.watch(drivoApiClientProvider);
  final localStore = ref.watch(ownerCalendarLocalStoreProvider);
  final mapper = ref.watch(calendarPolicyMapperProvider);
  return OwnerCalendarRepositoryImpl(
    apiClient: apiClient,
    localStore: localStore,
    policyReader: () => mapper.fromSystemConfig(ref.read(systemConfigProvider)),
    isBackendLive: () =>
        ref.read(systemConfigProvider).source == SystemConfigSource.liveBackend,
  );
});
