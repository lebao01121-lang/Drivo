import 'package:drivo_core/drivo_core.dart';

/// Trạng thái Ký quỹ cam kết Lễ Tết gửi tại tổ chức TGTT được NHNN cấp phép (BR-02).
enum HolidayDepositStatus {
  notDeposited('NOT_DEPOSITED', 'Chưa ký quỹ Lễ Tết'),
  pendingIpn('PENDING_IPN', 'Chờ xác nhận IPN từ TGTT'),
  activeHeldAtTgtt(
    'ACTIVE_HELD_AT_TGTT',
    'Đang giữ tại TGTT · Đủ điều kiện mở lịch',
  ),
  partiallyDeducted('PARTIALLY_DEDUCTED', 'Đã khấu trừ một phần do hủy chuyến'),
  refunded('REFUNDED', 'Đã hoàn về TK chính chủ');

  const HolidayDepositStatus(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Tham số động Ký quỹ cam kết Lễ Tết & phạt bùng kèo đọc từ `SystemConfig` (BR-02).
final class HolidayDepositPolicy {
  const HolidayDepositPolicy({
    required this.requiredDepositPerVehicle,
    required this.ownerCancelDepositPenaltyRate,
    required this.ownerCancelPenaltyCap,
    required this.releaseDaysAfterHoliday,
  });

  final Money requiredDepositPerVehicle;
  final double ownerCancelDepositPenaltyRate;
  final Money ownerCancelPenaltyCap;
  final int releaseDaysAfterHoliday;

  Money requiredTotalForVehicles(int vehicleCount) {
    final normalizedCount = vehicleCount < 1 ? 1 : vehicleCount;
    return requiredDepositPerVehicle.multiply(normalizedCount);
  }
}

/// Đợt Lễ Tết cần ký quỹ cam kết trước khi mở lịch cho thuê.
final class HolidayPeriodSlot {
  const HolidayPeriodSlot({
    required this.id,
    required this.name,
    required this.startAtUtc,
    required this.endAtUtc,
    required this.calendarOpen,
  });

  final String id;
  final String name;
  final DateTime startAtUtc;
  final DateTime endAtUtc;
  final bool calendarOpen;

  HolidayPeriodSlot copyWith({bool? calendarOpen}) {
    return HolidayPeriodSlot(
      id: id,
      name: name,
      startAtUtc: startAtUtc,
      endAtUtc: endAtUtc,
      calendarOpen: calendarOpen ?? this.calendarOpen,
    );
  }
}

/// Hồ sơ Ký quỹ cam kết Lễ Tết của Chủ xe tại TGTT (không lưu ở tài khoản sàn).
final class HolidayCommitmentDeposit {
  const HolidayCommitmentDeposit({
    required this.id,
    required this.ownerId,
    required this.period,
    required this.vehicleCount,
    required this.requiredAmount,
    required this.heldAmount,
    required this.deductedPenaltyAmount,
    required this.status,
    required this.tgttAccountReference,
    this.vietQrPayload,
    this.depositedAtUtc,
    this.releaseEligibleAtUtc,
  });

  final String id;
  final String ownerId;
  final HolidayPeriodSlot period;
  final int vehicleCount;
  final Money requiredAmount;
  final Money heldAmount;
  final Money deductedPenaltyAmount;
  final HolidayDepositStatus status;
  final String tgttAccountReference;
  final String? vietQrPayload;
  final DateTime? depositedAtUtc;
  final DateTime? releaseEligibleAtUtc;

  HolidayCommitmentDeposit copyWith({
    HolidayPeriodSlot? period,
    int? vehicleCount,
    Money? requiredAmount,
    Money? heldAmount,
    Money? deductedPenaltyAmount,
    HolidayDepositStatus? status,
    String? vietQrPayload,
    DateTime? depositedAtUtc,
    DateTime? releaseEligibleAtUtc,
  }) {
    return HolidayCommitmentDeposit(
      id: id,
      ownerId: ownerId,
      period: period ?? this.period,
      vehicleCount: vehicleCount ?? this.vehicleCount,
      requiredAmount: requiredAmount ?? this.requiredAmount,
      heldAmount: heldAmount ?? this.heldAmount,
      deductedPenaltyAmount:
          deductedPenaltyAmount ?? this.deductedPenaltyAmount,
      status: status ?? this.status,
      tgttAccountReference: tgttAccountReference,
      vietQrPayload: vietQrPayload ?? this.vietQrPayload,
      depositedAtUtc: depositedAtUtc ?? this.depositedAtUtc,
      releaseEligibleAtUtc: releaseEligibleAtUtc ?? this.releaseEligibleAtUtc,
    );
  }
}

/// Kết quả đánh giá điều kiện mở lịch Lễ Tết (BR-02).
final class HolidayCalendarEligibility {
  const HolidayCalendarEligibility({
    required this.canOpenHolidayCalendar,
    required this.shortfallAmount,
    required this.reasonMessage,
  });

  final bool canOpenHolidayCalendar;
  final Money shortfallAmount;
  final String reasonMessage;
}
