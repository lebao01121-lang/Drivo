import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/drivo_local_database.dart';
import '../../../../core/storage/handover_store_provider.dart';
import '../domain/calendar_entities.dart';
import '../domain/calendar_repository.dart';

/// Bộ thích nghi nối [OwnerCalendarLocalStore] vào bảng `calendar_blocks_cache`
/// trong cơ sở dữ liệu `drift` hợp nhất (`DrivoLocalDatabase`).
final class DriftCalendarLocalStoreAdapter implements OwnerCalendarLocalStore {
  DriftCalendarLocalStoreAdapter(this._calendarStore);

  final CalendarLocalStore _calendarStore;
  final Map<String, int> _bufferMinutesByVehicle = <String, int>{};

  @override
  Future<List<VehicleCalendarBlock>> listBlocks(String vehicleId) async {
    final records = await _calendarStore.listCalendarBlocks(vehicleId);
    return records
        .map(
          (record) => VehicleCalendarBlock(
            id: record.id,
            vehicleId: record.vehicleId,
            startAtUtc: record.startAtUtc,
            endAtUtc: record.endAtUtc,
            reason: CalendarBlockReason.fromApiValue(record.reason),
            note: record.note ?? '',
            syncStatus: record.synced
                ? CalendarSyncStatus.synced
                : CalendarSyncStatus.pendingSync,
            createdAtUtc: record.startAtUtc,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> upsertBlock(VehicleCalendarBlock block) {
    return _calendarStore.upsertCalendarBlock(
      CalendarBlockCacheRecord(
        id: block.id,
        vehicleId: block.vehicleId,
        startAtUtc: block.startAtUtc,
        endAtUtc: block.endAtUtc,
        reason: block.reason.apiValue,
        synced: block.syncStatus == CalendarSyncStatus.synced,
        note: block.note,
      ),
    );
  }

  @override
  Future<void> deleteBlock(String blockId) {
    return _calendarStore.deleteCalendarBlock(blockId);
  }

  @override
  Future<int?> readBufferMinutes(String vehicleId) async {
    return _bufferMinutesByVehicle[vehicleId];
  }

  @override
  Future<void> saveBufferMinutes(String vehicleId, int bufferMinutes) async {
    _bufferMinutesByVehicle[vehicleId] = bufferMinutes;
  }

  @override
  Future<void> closeStore() async {}
}

/// Bản lưu bộ nhớ sạch dùng cho kiểm thử đơn vị không cần SQLite native.
final class InMemoryOwnerCalendarStore implements OwnerCalendarLocalStore {
  final Map<String, VehicleCalendarBlock> _blocks =
      <String, VehicleCalendarBlock>{};
  final Map<String, int> _bufferMinutes = <String, int>{};

  @override
  Future<List<VehicleCalendarBlock>> listBlocks(String vehicleId) async {
    final list =
        _blocks.values
            .where((block) => block.vehicleId == vehicleId)
            .toList(growable: false)
          ..sort((a, b) => a.startAtUtc.compareTo(b.startAtUtc));
    return list;
  }

  @override
  Future<void> upsertBlock(VehicleCalendarBlock block) async {
    _blocks[block.id] = block;
  }

  @override
  Future<void> deleteBlock(String blockId) async {
    _blocks.remove(blockId);
  }

  @override
  Future<int?> readBufferMinutes(String vehicleId) async {
    return _bufferMinutes[vehicleId];
  }

  @override
  Future<void> saveBufferMinutes(String vehicleId, int bufferMinutes) async {
    _bufferMinutes[vehicleId] = bufferMinutes;
  }

  @override
  Future<void> closeStore() async {}
}

final ownerCalendarLocalStoreProvider = Provider<OwnerCalendarLocalStore>((
  ref,
) {
  final calendarStore = ref.watch(calendarLocalStoreProvider);
  return DriftCalendarLocalStoreAdapter(calendarStore);
});
