import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/dashboard_entities.dart';
import '../domain/dashboard_repository.dart';

/// Repository tải danh sách chuyến đi diễn ra trong ngày hôm nay cho Tổng quan Chủ xe.
final class OwnerDashboardRepositoryImpl implements OwnerDashboardRepository {
  const OwnerDashboardRepositoryImpl();

  @override
  Future<Result<List<OwnerTodayTrip>>> fetchTodayTrips() async {
    final now = DateTime.now().toUtc();
    return Success<List<OwnerTodayTrip>>(<OwnerTodayTrip>[
      OwnerTodayTrip(
        bookingId: 'BK-8821',
        vehicleId: 'veh-hcm-001',
        vehicleTitle: 'VinFast VF 8 Plus 2025',
        licensePlate: '51K-882.19',
        renterDisplayName: 'Đặng Minh Tuấn',
        pickupAtUtc: now.add(const Duration(hours: 2)),
        returnAtUtc: now.add(const Duration(days: 2, hours: 2)),
        statusLabel: 'Sẵn sàng bàn giao (Check-in)',
        actionType: 'CHECK_IN',
      ),
      OwnerTodayTrip(
        bookingId: 'BK-8802',
        vehicleId: 'veh-hcm-002',
        vehicleTitle: 'Mitsubishi Xpander Cross 2024',
        licensePlate: '51H-456.78',
        renterDisplayName: 'Trần Mỹ Linh',
        pickupAtUtc: now.subtract(const Duration(days: 2)),
        returnAtUtc: now.add(const Duration(hours: 5)),
        statusLabel: 'Đang trong chuyến · Chuẩn bị Check-out',
        actionType: 'CHECK_OUT',
      ),
    ]);
  }
}

final ownerDashboardRepositoryProvider = Provider<OwnerDashboardRepository>(
  (ref) => const OwnerDashboardRepositoryImpl(),
);
