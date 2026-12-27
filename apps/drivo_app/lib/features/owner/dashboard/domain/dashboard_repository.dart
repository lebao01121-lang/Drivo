import 'package:drivo_core/drivo_core.dart';

import 'dashboard_entities.dart';

/// Hợp đồng tải danh sách chuyến đi hôm nay cho màn hình Tổng quan Chủ xe.
abstract interface class OwnerDashboardRepository {
  Future<Result<List<OwnerTodayTrip>>> fetchTodayTrips();
}
