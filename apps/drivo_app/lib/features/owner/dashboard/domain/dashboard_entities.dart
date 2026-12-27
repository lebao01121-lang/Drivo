import 'package:drivo_core/drivo_core.dart';

import '../../fleet/domain/fleet_role.dart';
import '../../onboarding_vneid/domain/onboarding_entities.dart';

/// Chuyến đi diễn ra trong ngày hôm nay hiển thị ở màn hình Tổng quan Chủ xe.
final class OwnerTodayTrip {
  const OwnerTodayTrip({
    required this.bookingId,
    required this.vehicleId,
    required this.vehicleTitle,
    required this.licensePlate,
    required this.renterDisplayName,
    required this.pickupAtUtc,
    required this.returnAtUtc,
    required this.statusLabel,
    required this.actionType,
  });

  final String bookingId;
  final String vehicleId;
  final String vehicleTitle;
  final String licensePlate;
  final String renterDisplayName;
  final DateTime pickupAtUtc;
  final DateTime returnAtUtc;
  final String statusLabel;

  /// Hành động tiếp theo (`CHECK_IN`, `CHECK_OUT`, `MONITOR`).
  final String actionType;
}

/// Bản tổng hợp Tổng quan Chủ xe (`/o/dashboard`).
///
/// Tuân thủ nghiêm ngặt thuật ngữ "Thu nhập chờ thanh toán" / "Số dư đối soát",
/// và tự động che giấu thông tin tài chính nếu vai trò đang hoạt động là `FLEET_STAFF`.
final class OwnerDashboardSummary {
  const OwnerDashboardSummary({
    required this.activeFleetRole,
    required this.onboardingStatus,
    required this.canViewFinanceSummary,
    required this.pendingEarnings,
    required this.reconciliationBalance,
    required this.rollingReserveHeld,
    required this.todayTrips,
    required this.pendingRequestsCount,
    required this.urgentSlaRequestsCount,
    required this.averageCalendarHealthScore,
    required this.instantBookEligibleVehiclesCount,
    required this.totalVehiclesCount,
    required this.expiringDocumentsCount,
    required this.autoHiddenVehiclesCount,
    required this.openTrafficFinesCount,
    required this.holidayDepositActive,
    this.payoutLockedUntilUtc,
  });

  final FleetMemberRole activeFleetRole;
  final OwnerOnboardingStatus onboardingStatus;
  final bool canViewFinanceSummary;

  /// Thu nhập chờ thanh toán (`pending_earnings`).
  final Money pendingEarnings;

  /// Số dư đối soát tại TGTT (`reconciliation_balance`).
  final Money reconciliationBalance;

  /// Khoản dự phòng Rolling Reserve giữ có thời hạn tại TGTT.
  final Money rollingReserveHeld;

  final List<OwnerTodayTrip> todayTrips;
  final int pendingRequestsCount;
  final int urgentSlaRequestsCount;
  final double averageCalendarHealthScore;
  final int instantBookEligibleVehiclesCount;
  final int totalVehiclesCount;
  final int expiringDocumentsCount;
  final int autoHiddenVehiclesCount;
  final int openTrafficFinesCount;
  final bool holidayDepositActive;
  final DateTime? payoutLockedUntilUtc;
}
