import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Siêu dữ liệu hiển thị cho từng trạng thái trong 12 trạng thái Booking State Machine.
final class TripStatusVisualMeta {
  const TripStatusVisualMeta({
    required this.labelVi,
    required this.tone,
    required this.icon,
  });

  final String labelVi;
  final DrivoNoticeTone tone;
  final IconData icon;
}

/// Ánh xạ 1-1 toàn bộ 12 trạng thái Booking State Machine sang nhãn & tông màu DRIVO.
TripStatusVisualMeta resolveTripStatusMeta(String statusApiValue) {
  return switch (statusApiValue.trim().toUpperCase()) {
    'PENDING_PAYMENT' => const TripStatusVisualMeta(
      labelVi: 'Chờ đặt cọc',
      tone: DrivoNoticeTone.info,
      icon: Icons.payments_outlined,
    ),
    'PENDING_APPROVAL' => const TripStatusVisualMeta(
      labelVi: 'Chờ Chủ xe duyệt',
      tone: DrivoNoticeTone.warning,
      icon: Icons.hourglass_top_rounded,
    ),
    'CONFIRMED' => const TripStatusVisualMeta(
      labelVi: 'Đã xác nhận',
      tone: DrivoNoticeTone.emerald,
      icon: Icons.verified_outlined,
    ),
    'AWAITING_FINAL_PAYMENT' => const TripStatusVisualMeta(
      labelVi: 'Chờ thanh toán đủ',
      tone: DrivoNoticeTone.warning,
      icon: Icons.account_balance_outlined,
    ),
    'READY_FOR_HANDOVER' => const TripStatusVisualMeta(
      labelVi: 'Sẵn sàng nhận xe',
      tone: DrivoNoticeTone.emerald,
      icon: Icons.key_rounded,
    ),
    'IN_PROGRESS' => const TripStatusVisualMeta(
      labelVi: 'Đang vận hành',
      tone: DrivoNoticeTone.info,
      icon: Icons.directions_car_filled_rounded,
    ),
    'OVERDUE' => const TripStatusVisualMeta(
      labelVi: 'Quá giờ trả xe',
      tone: DrivoNoticeTone.warning,
      icon: Icons.schedule_rounded,
    ),
    'ACCIDENT_IMPOUNDED' => const TripStatusVisualMeta(
      labelVi: 'Sự cố / Tạm giữ',
      tone: DrivoNoticeTone.danger,
      icon: Icons.warning_amber_rounded,
    ),
    'SETTLEMENT_WINDOW_24H' => const TripStatusVisualMeta(
      labelVi: 'Đối soát 24h',
      tone: DrivoNoticeTone.info,
      icon: Icons.receipt_long_rounded,
    ),
    'DISPUTED' => const TripStatusVisualMeta(
      labelVi: 'Đang khiếu nại',
      tone: DrivoNoticeTone.danger,
      icon: Icons.gavel_rounded,
    ),
    'COMPLETED' => const TripStatusVisualMeta(
      labelVi: 'Hoàn tất',
      tone: DrivoNoticeTone.emerald,
      icon: Icons.check_circle_rounded,
    ),
    'CANCELLED' => const TripStatusVisualMeta(
      labelVi: 'Đã hủy',
      tone: DrivoNoticeTone.danger,
      icon: Icons.cancel_outlined,
    ),
    _ => const TripStatusVisualMeta(
      labelVi: 'Đang xử lý',
      tone: DrivoNoticeTone.info,
      icon: Icons.info_outline_rounded,
    ),
  };
}

/// Kiểm tra chuyến có thuộc nhóm "Đang hoạt động" trên bộ lọc `RenterTripsScreen`.
bool isTripActiveStatus(String statusApiValue) {
  final normalized = statusApiValue.trim().toUpperCase();
  return normalized != 'COMPLETED' && normalized != 'CANCELLED';
}

/// Kiểm tra chuyến có thuộc nhóm "Hoàn tất" trên bộ lọc `RenterTripsScreen`.
bool isTripCompletedStatus(String statusApiValue) {
  final normalized = statusApiValue.trim().toUpperCase();
  return normalized == 'COMPLETED' || normalized == 'CANCELLED';
}

/// Chọn minh họa vector đồng bộ offline-first cho từng dòng xe trong chuyến đi.
DrivoCarIllustrationKind resolveTripCarKind({
  required String vehicleId,
  required String vehicleTitle,
  required bool isEvVehicle,
}) {
  final fingerprint =
      '${vehicleId.toLowerCase()} ${vehicleTitle.toLowerCase()}';
  if (fingerprint.contains('vf3') || fingerprint.contains('vf 3')) {
    return DrivoCarIllustrationKind.vf3YellowMiniSuv;
  }
  if (isEvVehicle ||
      fingerprint.contains('vf') ||
      fingerprint.contains('vinfast') ||
      fingerprint.contains('ev')) {
    return DrivoCarIllustrationKind.vf6BlueSuv;
  }
  return DrivoCarIllustrationKind.cx5WhiteCrossover;
}

/// Định dạng khung giờ nhận – trả xe theo giờ Việt Nam (`UTC+7`) gọn gàng.
String formatTripScheduleVi(DateTime startUtc, DateTime endUtc) {
  final start = startUtc.toUtc().add(const Duration(hours: 7));
  final end = endUtc.toUtc().add(const Duration(hours: 7));
  String two(int n) => n.toString().padLeft(2, '0');
  final s =
      '${two(start.hour)}:${two(start.minute)}, ${two(start.day)}/${two(start.month)}';
  final e =
      '${two(end.hour)}:${two(end.minute)}, ${two(end.day)}/${two(end.month)}';
  return '$s → $e';
}
