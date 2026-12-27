import 'package:drivo_core/drivo_core.dart';

/// Trạng thái xử lý yêu cầu đặt xe (Request-to-Book 1 xe/lần ở MVP).
enum OwnerRequestStatus {
  pendingApproval('PENDING_APPROVAL', 'Chờ duyệt'),
  approved('CONFIRMED', 'Đã duyệt'),
  rejected('CANCELLED', 'Đã từ chối'),
  expired('EXPIRED', 'Quá hạn SLA');

  const OwnerRequestStatus(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Trạng thái bộ đếm SLA duyệt đơn 15 phút (có xử lý khung giờ đêm).
enum RequestSlaStatus {
  active('Đang đếm ngược SLA'),
  urgent('Sắp hết hạn duyệt'),
  nightPaused('Tạm dừng khung giờ đêm'),
  expired('Đã hết hạn SLA — tự hoàn tiền giữ chỗ');

  const RequestSlaStatus(this.labelVi);

  final String labelVi;
}

/// Tham số động SLA duyệt yêu cầu đặt xe đọc từ `SystemConfig`.
final class RequestSlaPolicy {
  const RequestSlaPolicy({
    required this.approvalSlaMinutes,
    required this.urgentThresholdMinutes,
    required this.nightWindowStartHourVn,
    required this.nightWindowEndHourVn,
  });

  /// Thời hạn duyệt đơn chuẩn khung ngày (VD 15 phút từ `ttl.owner_approval_minutes`).
  final int approvalSlaMinutes;

  /// Ngưỡng phút cảnh báo gấp.
  final int urgentThresholdMinutes;

  /// Giờ bắt đầu khung đêm theo giờ Việt Nam UTC+7 (VD 22h).
  final int nightWindowStartHourVn;

  /// Giờ kết thúc khung đêm theo giờ Việt Nam UTC+7 (VD 7h sáng).
  final int nightWindowEndHourVn;
}

/// Ảnh chụp trạng thái đếm ngược SLA tại một thời điểm server.
final class RequestSlaSnapshot {
  const RequestSlaSnapshot({
    required this.status,
    required this.remaining,
    required this.effectiveDeadlineUtc,
    required this.isNightWindowActive,
  });

  final RequestSlaStatus status;
  final Duration remaining;
  final DateTime effectiveDeadlineUtc;
  final bool isNightWindowActive;

  bool get isExpired => status == RequestSlaStatus.expired;
}

/// Yêu cầu đặt xe gửi tới Chủ xe (`PENDING_APPROVAL` sau khi đã nhận IPN cọc 30%).
final class OwnerBookingRequest {
  const OwnerBookingRequest({
    required this.bookingId,
    required this.vehicleId,
    required this.vehicleTitle,
    required this.licensePlate,
    required this.renterDisplayName,
    required this.renterKycVerified,
    required this.renterLicenseClass,
    required this.startAtUtc,
    required this.endAtUtc,
    required this.createdAtUtc,
    required this.rentalBase,
    required this.ownerEstimatedNet,
    required this.deliveryRequested,
    required this.status,
    this.deliveryAreaMasked,
    this.slaDeadlineOverrideUtc,
    this.decidedAtUtc,
    this.rejectionReason,
  });

  final String bookingId;
  final String vehicleId;
  final String vehicleTitle;
  final String licensePlate;
  final String renterDisplayName;
  final bool renterKycVerified;
  final String renterLicenseClass;
  final DateTime startAtUtc;
  final DateTime endAtUtc;
  final DateTime createdAtUtc;
  final Money rentalBase;
  final Money ownerEstimatedNet;
  final bool deliveryRequested;
  final String? deliveryAreaMasked;
  final OwnerRequestStatus status;
  final DateTime? slaDeadlineOverrideUtc;
  final DateTime? decidedAtUtc;
  final String? rejectionReason;

  int get rentalDays {
    final hours = endAtUtc.toUtc().difference(startAtUtc.toUtc()).inHours;
    return hours <= 0 ? 1 : (hours / 24).ceil();
  }

  OwnerBookingRequest copyWith({
    OwnerRequestStatus? status,
    DateTime? decidedAtUtc,
    String? rejectionReason,
  }) {
    return OwnerBookingRequest(
      bookingId: bookingId,
      vehicleId: vehicleId,
      vehicleTitle: vehicleTitle,
      licensePlate: licensePlate,
      renterDisplayName: renterDisplayName,
      renterKycVerified: renterKycVerified,
      renterLicenseClass: renterLicenseClass,
      startAtUtc: startAtUtc,
      endAtUtc: endAtUtc,
      createdAtUtc: createdAtUtc,
      rentalBase: rentalBase,
      ownerEstimatedNet: ownerEstimatedNet,
      deliveryRequested: deliveryRequested,
      deliveryAreaMasked: deliveryAreaMasked,
      status: status ?? this.status,
      slaDeadlineOverrideUtc: slaDeadlineOverrideUtc,
      decidedAtUtc: decidedAtUtc ?? this.decidedAtUtc,
      rejectionReason: rejectionReason ?? this.rejectionReason,
    );
  }
}
