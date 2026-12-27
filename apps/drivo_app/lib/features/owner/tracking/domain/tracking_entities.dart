/// Cấp độ cảnh báo an ninh GPS theo SOP 4 mức (khớp OpenAPI v1.5 `L0`..`L4` — BR-14).
enum SecurityAlertLevel {
  l0('L0', 'L0 · Bình thường', 'L0 · Normal', 0),
  l1('L1', 'L1 · Lưu ý kỹ thuật', 'L1 · Technical Notice', 1),
  l2('L2', 'L2 · Theo dõi cảnh báo', 'L2 · Watch Alert', 2),
  l3('L3', 'L3 · Nguy cơ cao (Realtime)', 'L3 · High Risk (Realtime)', 3),
  l4('L4', 'L4 · Khẩn cấp An ninh (SOP)', 'L4 · Security Emergency', 4);

  const SecurityAlertLevel(
    this.apiValue,
    this.labelVi,
    this.labelEn,
    this.severityRank,
  );

  final String apiValue;
  final String labelVi;
  final String labelEn;
  final int severityRank;

  /// Chỉ tự động chuyển sang theo dõi WebSocket realtime khi cảnh báo đạt từ L3 trở lên.
  bool get triggersRealtimeTracking => severityRank >= 3;

  static SecurityAlertLevel fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final level in SecurityAlertLevel.values) {
      if (level.apiValue == normalized) {
        return level;
      }
    }
    return SecurityAlertLevel.l0;
  }
}

/// Chế độ làm mới tọa độ GPS hiển thị cho Chủ xe (BR-14 — bảo vệ quyền riêng tư P2P).
enum TrackingRefreshMode {
  coarseP2pInterval(
    'COARSE_P2P_INTERVAL',
    'Làm mới định kỳ 15–30 phút (Bảo vệ quyền riêng tư P2P)',
    'Coarse 15–30 min refresh (P2P Privacy)',
  ),
  realtimeWebSocket(
    'REALTIME_WEBSOCKET',
    'Theo dõi thời gian thực WebSocket (Cảnh báo ≥ L3)',
    'Realtime WebSocket stream (Alert ≥ L3)',
  );

  const TrackingRefreshMode(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Tham số động cho Bản đồ An ninh GPS V1.5 + Dual-GPS SOC L4 V2.0 đọc từ `SystemConfig`.
final class TrackingPolicyConfig {
  const TrackingPolicyConfig({
    required this.coarseRefreshMinMinutes,
    required this.coarseRefreshMaxMinutes,
    required this.defaultCoarseRefreshMinutes,
    required this.realtimeMinSeverityRank,
    required this.highRiskScoreThreshold,
    this.socL4SlaTargetMinutes = 10,
    this.secondaryBatteryLowThresholdPercent = 25,
    this.spoofedMismatchMinSpeedKmh = 15,
    this.remoteEngineCutoffAllowed = false,
  });

  final int coarseRefreshMinMinutes;
  final int coarseRefreshMaxMinutes;
  final int defaultCoarseRefreshMinutes;
  final int realtimeMinSeverityRank;
  final int highRiskScoreThreshold;

  /// SLA phản hồi sự cố khẩn cấp L4 của Trung tâm An ninh SOC 24/7 (phút — đọc từ `SystemConfig`).
  final int socL4SlaTargetMinutes;

  /// Ngưỡng cảnh báo pin thấp của thiết bị GPS phụ ẩn (% — đọc từ `SystemConfig`).
  final int secondaryBatteryLowThresholdPercent;

  /// Ngưỡng tốc độ tối thiểu của thiết bị phụ khi thiết bị chính đứng yên để kết luận giả mạo (km/h).
  final double spoofedMismatchMinSpeedKmh;

  /// Theo chính sách an toàn giao thông & pháp lý BR-14, nghiêm cấm tắt máy từ xa.
  final bool remoteEngineCutoffAllowed;
}

/// Điểm dữ liệu viễn thông phát từ thiết bị GPS 4G gắn trên xe (KHÔNG lấy định vị nền từ điện thoại khách).
final class VehicleTelemetryPoint {
  const VehicleTelemetryPoint({
    required this.deviceId,
    required this.vehicleId,
    required this.latitude,
    required this.longitude,
    required this.speedKmh,
    required this.accOn,
    required this.batteryPercent,
    required this.signalLostMinutes,
    required this.tamperDetected,
    required this.outsideBorderGeofence,
    required this.zoneLabel,
    required this.recordedAtUtc,
    this.fromVehicleHardwareTracker = true,
  });

  final String deviceId;
  final String vehicleId;
  final double latitude;
  final double longitude;
  final double speedKmh;
  final bool accOn;
  final double batteryPercent;
  final int signalLostMinutes;
  final bool tamperDetected;
  final bool outsideBorderGeofence;
  final String zoneLabel;
  final DateTime recordedAtUtc;

  /// Khẳng định nguồn dữ liệu đến từ thiết bị phần cứng gắn trên xe.
  final bool fromVehicleHardwareTracker;
}

/// Kết quả chấm điểm nguy cơ chiếm đoạt xe (Theft Risk Score & SOP L1–L4).
final class TheftRiskEvaluationSummary {
  const TheftRiskEvaluationSummary({
    required this.vehicleId,
    required this.riskScore,
    required this.level,
    required this.factors,
    required this.smsFallbackTriggered,
    required this.suppressedByRenter,
    required this.evaluatedAtUtc,
    this.suppressionReasonLabel,
    this.remoteEngineCutoffAllowed = false,
  });

  final String vehicleId;
  final int riskScore;
  final SecurityAlertLevel level;
  final List<String> factors;
  final bool smsFallbackTriggered;
  final bool suppressedByRenter;
  final String? suppressionReasonLabel;
  final DateTime evaluatedAtUtc;

  /// Nghiêm cấm tính năng tắt máy từ xa — luôn bằng `false`.
  final bool remoteEngineCutoffAllowed;
}

/// Lịch sử một bản ghi cảnh báo an ninh (L1–L4) của xe.
final class SecurityAlertRecord {
  const SecurityAlertRecord({
    required this.id,
    required this.vehicleId,
    required this.licensePlate,
    required this.level,
    required this.title,
    required this.description,
    required this.sopActionSummary,
    required this.createdAtUtc,
    this.acknowledged = false,
    this.resolved = false,
    this.suppressedFalseAlarm = false,
  });

  final String id;
  final String vehicleId;
  final String licensePlate;
  final SecurityAlertLevel level;
  final String title;
  final String description;
  final String sopActionSummary;
  final DateTime createdAtUtc;
  final bool acknowledged;
  final bool resolved;
  final bool suppressedFalseAlarm;

  SecurityAlertRecord copyWith({bool? acknowledged, bool? resolved}) {
    return SecurityAlertRecord(
      id: id,
      vehicleId: vehicleId,
      licensePlate: licensePlate,
      level: level,
      title: title,
      description: description,
      sopActionSummary: sopActionSummary,
      createdAtUtc: createdAtUtc,
      acknowledged: acknowledged ?? this.acknowledged,
      resolved: resolved ?? this.resolved,
      suppressedFalseAlarm: suppressedFalseAlarm,
    );
  }
}

/// Quyết định chế độ làm mới GPS sau khi áp dụng luật bảo vệ quyền riêng tư P2P.
final class TrackingRefreshDecision {
  const TrackingRefreshDecision({
    required this.mode,
    required this.effectiveIntervalMinutes,
    required this.realtimeStreamAuthorized,
    required this.privacyShieldActive,
    required this.remoteEngineCutoffAllowed,
    required this.backgroundAppLocationRequested,
    required this.explanationVi,
    required this.explanationEn,
  });

  final TrackingRefreshMode mode;
  final int effectiveIntervalMinutes;
  final bool realtimeStreamAuthorized;
  final bool privacyShieldActive;
  final bool remoteEngineCutoffAllowed;
  final bool backgroundAppLocationRequested;
  final String explanationVi;
  final String explanationEn;
}

/// Vai trò thiết bị định vị trong kiến trúc Dual-GPS V2.0 (WS 2).
enum GpsTrackerRole {
  primaryWired(
    'PRIMARY_WIRED',
    'GPS Chính đấu nguồn (ACC)',
    'Primary Wired GPS (ACC)',
  ),
  secondaryHiddenBattery(
    'SECONDARY_HIDDEN_BATTERY',
    'GPS Phụ ẩn chạy pin dự phòng',
    'Secondary Hidden Battery GPS',
  );

  const GpsTrackerRole(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Trạng thái sức khỏe phần cứng của một thiết bị GPS trên xe.
enum GpsDeviceHealthStatus {
  healthy('HEALTHY', 'Ổn định', 'Healthy'),
  degraded('DEGRADED', 'Tín hiệu yếu / Pin thấp', 'Degraded / Low Battery'),
  powerCut('POWER_CUT', 'Mất nguồn / Cắt dây!', 'Power Cut / Tampered!'),
  jammed('JAMMED', 'Nghi phá sóng GSM/GPS!', 'GSM/GPS Jamming!'),
  offline('OFFLINE', 'Mất kết nối', 'Offline');

  const GpsDeviceHealthStatus(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Kết luận đối chiếu chéo 2 thiết bị Dual-GPS (`PRIMARY_WIRED` vs `SECONDARY_HIDDEN_BATTERY`).
enum DualGpsCorrelationVerdict {
  normal(
    'NORMAL',
    'Đồng bộ 2 thiết bị · Bình thường',
    'Dual-GPS Synchronized · Normal',
    false,
  ),
  secondaryBatteryLowL1(
    'SECONDARY_BATTERY_LOW_L1',
    'L1 · Pin thiết bị phụ cần bảo dưỡng',
    'L1 · Secondary Tracker Battery Low',
    false,
  ),
  primaryPowerCutTamperL4(
    'PRIMARY_POWER_CUT_TAMPER_L4',
    'L4 · CẮT DÂY NGUỒN GPS CHÍNH (GPS phụ đang di chuyển)',
    'L4 · PRIMARY WIRE-CUT TAMPER (Secondary Moving)',
    true,
  ),
  spoofedStationaryMismatchL4(
    'SPOOFED_STATIONARY_MISMATCH_L4',
    'L4 · Lệch tọa độ giả mạo (Chính đứng yên / Phụ di chuyển)',
    'L4 · Spoofed Stationary Mismatch',
    true,
  ),
  gsmGpsJammingL4(
    'GSM_GPS_JAMMING_L4',
    'L4 · Phát hiện dấu hiệu phá sóng GSM/GPS',
    'L4 · GSM/GPS Jamming Signature Detected',
    true,
  );

  const DualGpsCorrelationVerdict(
    this.apiValue,
    this.labelVi,
    this.labelEn,
    this.escalatesToL4,
  );

  final String apiValue;
  final String labelVi;
  final String labelEn;
  final bool escalatesToL4;
}

/// Thông số sức khỏe của 1 trong 2 thiết bị Dual-GPS dành riêng cho Chủ xe & SOC 24/7.
///
/// BẢO MẬT: KHÔNG BAO GIỜ chứa hoặc tiết lộ vị trí lắp đặt vật lý của thiết bị ẩn cho khách thuê.
final class DualGpsDeviceTelemetry {
  const DualGpsDeviceTelemetry({
    required this.deviceId,
    required this.role,
    required this.status,
    required this.externalPowerConnected,
    required this.accOn,
    required this.batteryPercent,
    required this.lastHeartbeatAtUtc,
    required this.movingDetected,
    required this.speedKmh,
    this.highFrequencyWakeActive = false,
    this.renterVisibilityMasked = true,
  });

  final String deviceId;
  final GpsTrackerRole role;
  final GpsDeviceHealthStatus status;
  final bool externalPowerConnected;
  final bool accOn;
  final double batteryPercent;
  final DateTime lastHeartbeatAtUtc;
  final bool movingDetected;
  final double speedKmh;
  final bool highFrequencyWakeActive;

  /// Bảo đảm bất biến: thông tin phần cứng & vị trí lắp thiết bị ẩn luôn được bảo mật khỏi khách thuê.
  final bool renterVisibilityMasked;

  DualGpsDeviceTelemetry copyWith({
    GpsDeviceHealthStatus? status,
    bool? externalPowerConnected,
    bool? accOn,
    double? batteryPercent,
    DateTime? lastHeartbeatAtUtc,
    bool? movingDetected,
    double? speedKmh,
    bool? highFrequencyWakeActive,
  }) {
    return DualGpsDeviceTelemetry(
      deviceId: deviceId,
      role: role,
      status: status ?? this.status,
      externalPowerConnected:
          externalPowerConnected ?? this.externalPowerConnected,
      accOn: accOn ?? this.accOn,
      batteryPercent: batteryPercent ?? this.batteryPercent,
      lastHeartbeatAtUtc: lastHeartbeatAtUtc ?? this.lastHeartbeatAtUtc,
      movingDetected: movingDetected ?? this.movingDetected,
      speedKmh: speedKmh ?? this.speedKmh,
      highFrequencyWakeActive:
          highFrequencyWakeActive ?? this.highFrequencyWakeActive,
      renterVisibilityMasked: true,
    );
  }
}

/// Hồ sơ sự cố An ninh SOC 24/7 L4 với bộ đếm SLA `< 10 phút` và xuất Hồ sơ Pháp lý Công an.
final class SocL4SlaIncident {
  const SocL4SlaIncident({
    required this.ticketId,
    required this.vehicleId,
    required this.correlationVerdict,
    required this.openedAtUtc,
    required this.slaTargetMinutes,
    this.acknowledgedAtUtc,
    this.policeLegalPackExported = false,
    this.hiddenTrackerWokenHighFreq = true,
    this.fcmCriticalAndSmsDispatched = true,
    this.remoteEngineCutoffAllowed = false,
  });

  final String ticketId;
  final String vehicleId;
  final DualGpsCorrelationVerdict correlationVerdict;
  final DateTime openedAtUtc;
  final int slaTargetMinutes;
  final DateTime? acknowledgedAtUtc;
  final bool policeLegalPackExported;
  final bool hiddenTrackerWokenHighFreq;
  final bool fcmCriticalAndSmsDispatched;

  /// Bất biến BR-14: nghiêm cấm tắt máy từ xa kể cả ở L4.
  final bool remoteEngineCutoffAllowed;

  bool get isAcknowledged => acknowledgedAtUtc != null;

  Duration elapsedAt(DateTime nowUtc) {
    final reference = acknowledgedAtUtc ?? nowUtc;
    final diff = reference.difference(openedAtUtc);
    return diff.isNegative ? Duration.zero : diff;
  }

  Duration remainingSlaAt(DateTime nowUtc) {
    final target = Duration(minutes: slaTargetMinutes);
    final rem = target - elapsedAt(nowUtc);
    return rem.isNegative ? Duration.zero : rem;
  }

  bool isWithinSlaAt(DateTime nowUtc) =>
      elapsedAt(nowUtc) < Duration(minutes: slaTargetMinutes);

  SocL4SlaIncident copyWith({
    DateTime? acknowledgedAtUtc,
    bool? policeLegalPackExported,
    bool? hiddenTrackerWokenHighFreq,
  }) {
    return SocL4SlaIncident(
      ticketId: ticketId,
      vehicleId: vehicleId,
      correlationVerdict: correlationVerdict,
      openedAtUtc: openedAtUtc,
      slaTargetMinutes: slaTargetMinutes,
      acknowledgedAtUtc: acknowledgedAtUtc ?? this.acknowledgedAtUtc,
      policeLegalPackExported:
          policeLegalPackExported ?? this.policeLegalPackExported,
      hiddenTrackerWokenHighFreq:
          hiddenTrackerWokenHighFreq ?? this.hiddenTrackerWokenHighFreq,
      fcmCriticalAndSmsDispatched: fcmCriticalAndSmsDispatched,
      remoteEngineCutoffAllowed: false,
    );
  }
}

/// Toàn cảnh sức khỏe Dual-GPS (`PRIMARY_WIRED` + `SECONDARY_HIDDEN_BATTERY`) & SOC L4 SLA (WS 2).
final class DualGpsHealthSnapshot {
  const DualGpsHealthSnapshot({
    required this.vehicleId,
    required this.primaryWired,
    required this.secondaryHiddenBattery,
    required this.correlationVerdict,
    required this.correlationSummaryVi,
    required this.correlationSummaryEn,
    this.activeSocIncident,
    this.hiddenLocationExposedToRenter = false,
    this.remoteEngineCutoffAllowed = false,
  });

  final String vehicleId;
  final DualGpsDeviceTelemetry primaryWired;
  final DualGpsDeviceTelemetry secondaryHiddenBattery;
  final DualGpsCorrelationVerdict correlationVerdict;
  final String correlationSummaryVi;
  final String correlationSummaryEn;
  final SocL4SlaIncident? activeSocIncident;

  /// Bất biến bảo mật: KHÔNG BAO GIỜ lộ vị trí lắp đặt GPS ẩn cho khách thuê.
  final bool hiddenLocationExposedToRenter;

  /// Bất biến an toàn BR-14: KHÔNG BAO GIỜ cho phép tắt máy từ xa.
  final bool remoteEngineCutoffAllowed;

  DualGpsHealthSnapshot copyWith({
    DualGpsDeviceTelemetry? primaryWired,
    DualGpsDeviceTelemetry? secondaryHiddenBattery,
    DualGpsCorrelationVerdict? correlationVerdict,
    String? correlationSummaryVi,
    String? correlationSummaryEn,
    SocL4SlaIncident? activeSocIncident,
    bool clearSocIncident = false,
  }) {
    return DualGpsHealthSnapshot(
      vehicleId: vehicleId,
      primaryWired: primaryWired ?? this.primaryWired,
      secondaryHiddenBattery:
          secondaryHiddenBattery ?? this.secondaryHiddenBattery,
      correlationVerdict: correlationVerdict ?? this.correlationVerdict,
      correlationSummaryVi: correlationSummaryVi ?? this.correlationSummaryVi,
      correlationSummaryEn: correlationSummaryEn ?? this.correlationSummaryEn,
      activeSocIncident: clearSocIncident
          ? null
          : (activeSocIncident ?? this.activeSocIncident),
      hiddenLocationExposedToRenter: false,
      remoteEngineCutoffAllowed: false,
    );
  }
}

/// Toàn cảnh trạng thái theo dõi an ninh GPS của một phương tiện trong đội xe.
final class VehicleTrackingSnapshot {
  const VehicleTrackingSnapshot({
    required this.vehicleId,
    required this.vehicleTitle,
    required this.licensePlate,
    required this.hasActiveGpsDevice,
    required this.isOnActiveTrip,
    required this.telemetry,
    required this.riskSummary,
    required this.refreshDecision,
    required this.alerts,
    this.activeBookingId,
    this.gpsDeviceId,
    this.dualGpsHealth,
  });

  final String vehicleId;
  final String vehicleTitle;
  final String licensePlate;
  final bool hasActiveGpsDevice;
  final String? gpsDeviceId;
  final String? activeBookingId;
  final bool isOnActiveTrip;
  final VehicleTelemetryPoint telemetry;
  final TheftRiskEvaluationSummary riskSummary;
  final TrackingRefreshDecision refreshDecision;
  final List<SecurityAlertRecord> alerts;

  /// Trạng thái sức khỏe 2 thiết bị Dual-GPS & SOC L4 `< 10m` SLA dành riêng cho Chủ xe (V2.0 WS 2).
  final DualGpsHealthSnapshot? dualGpsHealth;

  /// Bảo đảm nhất quán: không bao giờ hỗ trợ tắt máy từ xa.
  bool get remoteEngineCutoffSupported => false;

  VehicleTrackingSnapshot copyWith({
    VehicleTelemetryPoint? telemetry,
    TheftRiskEvaluationSummary? riskSummary,
    TrackingRefreshDecision? refreshDecision,
    List<SecurityAlertRecord>? alerts,
    DualGpsHealthSnapshot? dualGpsHealth,
  }) {
    return VehicleTrackingSnapshot(
      vehicleId: vehicleId,
      vehicleTitle: vehicleTitle,
      licensePlate: licensePlate,
      hasActiveGpsDevice: hasActiveGpsDevice,
      gpsDeviceId: gpsDeviceId,
      activeBookingId: activeBookingId,
      isOnActiveTrip: isOnActiveTrip,
      telemetry: telemetry ?? this.telemetry,
      riskSummary: riskSummary ?? this.riskSummary,
      refreshDecision: refreshDecision ?? this.refreshDecision,
      alerts: alerts ?? this.alerts,
      dualGpsHealth: dualGpsHealth ?? this.dualGpsHealth,
    );
  }
}
