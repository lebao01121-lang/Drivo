/// Lý do khóa khung giờ trên lịch xe Mini-SaaS (BR-12).
enum CalendarBlockReason {
  offPlatformBooking('OFF_PLATFORM_BOOKING', 'Khách ngoài sàn (2 chạm)'),
  maintenance('MAINTENANCE', 'Bảo dưỡng / Đăng kiểm'),
  ownerUse('OWNER_USE', 'Chủ xe tự sử dụng'),
  platformBooking('PLATFORM_BOOKING', 'Đơn trên Drivo');

  const CalendarBlockReason(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;

  static CalendarBlockReason fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final value in CalendarBlockReason.values) {
      if (value.apiValue == normalized) {
        return value;
      }
    }
    return CalendarBlockReason.offPlatformBooking;
  }
}

/// Trạng thái đồng bộ khối lịch lưu offline trong `drift` với Backend.
enum CalendarSyncStatus {
  synced('Đã đồng bộ'),
  pendingSync('Lưu offline · Chờ đồng bộ'),
  syncFailed('Đồng bộ lỗi · Chạm để thử lại');

  const CalendarSyncStatus(this.labelVi);

  final String labelVi;
}

/// Tham số động cho Lịch xe & Sức khỏe lịch đọc từ `SystemConfig` (BR-12).
final class CalendarPolicyConfig {
  const CalendarPolicyConfig({
    required this.defaultBufferMinutes,
    required this.minBufferMinutes,
    required this.maxBufferMinutes,
    required this.instantBookMinHealthScore,
    required this.maxCancellationRatePercent,
    required this.staleCalendarHoursThreshold,
  });

  final int defaultBufferMinutes;
  final int minBufferMinutes;
  final int maxBufferMinutes;
  final double instantBookMinHealthScore;
  final double maxCancellationRatePercent;
  final int staleCalendarHoursThreshold;
}

/// Một khối lịch bận/đơn trên biểu đồ Gantt xe (hỗ trợ lưu offline `drift`).
final class VehicleCalendarBlock {
  const VehicleCalendarBlock({
    required this.id,
    required this.vehicleId,
    required this.startAtUtc,
    required this.endAtUtc,
    required this.reason,
    required this.syncStatus,
    required this.createdAtUtc,
    this.note = '',
    this.bookingId,
  });

  final String id;
  final String vehicleId;
  final DateTime startAtUtc;
  final DateTime endAtUtc;
  final CalendarBlockReason reason;
  final CalendarSyncStatus syncStatus;
  final DateTime createdAtUtc;
  final String note;
  final String? bookingId;

  bool get isPlatformBooking => reason == CalendarBlockReason.platformBooking;

  VehicleCalendarBlock copyWith({
    DateTime? startAtUtc,
    DateTime? endAtUtc,
    CalendarBlockReason? reason,
    CalendarSyncStatus? syncStatus,
    String? note,
  }) {
    return VehicleCalendarBlock(
      id: id,
      vehicleId: vehicleId,
      startAtUtc: startAtUtc ?? this.startAtUtc,
      endAtUtc: endAtUtc ?? this.endAtUtc,
      reason: reason ?? this.reason,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAtUtc: createdAtUtc,
      note: note ?? this.note,
      bookingId: bookingId,
    );
  }
}

/// Toàn bộ trạng thái lịch & sức khỏe lịch của một phương tiện.
final class VehicleCalendarSchedule {
  const VehicleCalendarSchedule({
    required this.vehicleId,
    required this.vehicleTitle,
    required this.licensePlate,
    required this.bufferMinutes,
    required this.calendarHealthScore,
    required this.cancellationRatePercent,
    required this.lastCalendarUpdatedAtUtc,
    required this.instantBookEnabled,
    required this.blocks,
  });

  final String vehicleId;
  final String vehicleTitle;
  final String licensePlate;
  final int bufferMinutes;
  final double calendarHealthScore;
  final double cancellationRatePercent;
  final DateTime lastCalendarUpdatedAtUtc;
  final bool instantBookEnabled;
  final List<VehicleCalendarBlock> blocks;

  VehicleCalendarSchedule copyWith({
    int? bufferMinutes,
    double? calendarHealthScore,
    double? cancellationRatePercent,
    DateTime? lastCalendarUpdatedAtUtc,
    bool? instantBookEnabled,
    List<VehicleCalendarBlock>? blocks,
  }) {
    return VehicleCalendarSchedule(
      vehicleId: vehicleId,
      vehicleTitle: vehicleTitle,
      licensePlate: licensePlate,
      bufferMinutes: bufferMinutes ?? this.bufferMinutes,
      calendarHealthScore: calendarHealthScore ?? this.calendarHealthScore,
      cancellationRatePercent:
          cancellationRatePercent ?? this.cancellationRatePercent,
      lastCalendarUpdatedAtUtc:
          lastCalendarUpdatedAtUtc ?? this.lastCalendarUpdatedAtUtc,
      instantBookEnabled: instantBookEnabled ?? this.instantBookEnabled,
      blocks: blocks ?? this.blocks,
    );
  }
}

/// Kết quả đánh giá Sức khỏe lịch (`Calendar Health`) & điều kiện bật `Instant Book` (BR-12).
final class CalendarHealthEvaluation {
  const CalendarHealthEvaluation({
    required this.score,
    required this.instantBookEligible,
    required this.isStale,
    required this.blockingReasons,
  });

  final double score;
  final bool instantBookEligible;
  final bool isStale;
  final List<String> blockingReasons;
}
