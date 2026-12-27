import 'package:drivo_core/drivo_core.dart';

import 'calendar_entities.dart';

/// Giao diện lưu trữ cục bộ lịch xe offline (`drift` SQLite adapter ở tầng `data/`).
abstract interface class OwnerCalendarLocalStore {
  Future<List<VehicleCalendarBlock>> listBlocks(String vehicleId);

  Future<void> upsertBlock(VehicleCalendarBlock block);

  Future<void> deleteBlock(String blockId);

  Future<int?> readBufferMinutes(String vehicleId);

  Future<void> saveBufferMinutes(String vehicleId, int bufferMinutes);

  Future<void> closeStore();
}

/// Hợp đồng truy xuất & đồng bộ lịch xe Mini-SaaS (offline-first với `drift`).
abstract interface class OwnerCalendarRepository {
  Future<Result<List<VehicleCalendarSchedule>>> fetchSchedules();

  Future<Result<VehicleCalendarBlock>> createBusyBlock({
    required VehicleCalendarBlock block,
    required String idempotencyKey,
  });

  Future<Result<void>> deleteBusyBlock({
    required String vehicleId,
    required String blockId,
  });

  Future<Result<int>> updateBufferMinutes({
    required String vehicleId,
    required int bufferMinutes,
  });

  Future<Result<bool>> setInstantBookEnabled({
    required String vehicleId,
    required bool enabled,
  });

  Future<Result<int>> syncPendingOfflineBlocks();
}
