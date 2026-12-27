import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../../../core/network/api_client_provider.dart';
import '../domain/tracking_entities.dart';
import '../domain/tracking_repository.dart';
import '../domain/tracking_usecases.dart';

/// Ánh xạ tham số động GPS Anti-Theft từ `SystemConfigState` (BR-14).
final class TrackingPolicyMapper {
  const TrackingPolicyMapper();

  static const String _sandboxFallbackJson = '''
{
  "version": "owner-tracking-v20-fallback",
  "updatedAt": "2026-12-13T00:00:00.000Z",
  "configs": {
    "gps.p2p_coarse_refresh_min_minutes": 15,
    "gps.p2p_coarse_refresh_max_minutes": 30,
    "gps.realtime_min_severity_rank": 3,
    "gps.high_risk_score_threshold": 70,
    "soc.l4_response_sla_minutes": 10,
    "gps.secondary_battery_low_threshold_percent": 25,
    "gps.spoofed_mismatch_min_speed_kmh": 15
  }
}
''';

  static final PublicSystemConfigResponseDto _fallbackDto =
      PublicSystemConfigResponseDto.fromJson(
        jsonDecode(_sandboxFallbackJson) as Map<String, Object?>,
      );

  TrackingPolicyConfig fromSystemConfig(SystemConfigState state) {
    final dto = state.dto;
    final minMinutes =
        dto.readInt(const <String>['gps.p2p_coarse_refresh_min_minutes']) ??
        _fallbackDto.readInt(const <String>[
          'gps.p2p_coarse_refresh_min_minutes',
        ]) ??
        15;
    final maxMinutes =
        dto.readInt(const <String>['gps.p2p_coarse_refresh_max_minutes']) ??
        _fallbackDto.readInt(const <String>[
          'gps.p2p_coarse_refresh_max_minutes',
        ]) ??
        30;
    final configuredDefault = state.p2pGpsCoarseRefreshMinutes > 0
        ? state.p2pGpsCoarseRefreshMinutes
        : minMinutes;
    final realtimeRank =
        dto.readInt(const <String>['gps.realtime_min_severity_rank']) ??
        _fallbackDto.readInt(const <String>[
          'gps.realtime_min_severity_rank',
        ]) ??
        3;
    final highRiskThreshold =
        dto.readInt(const <String>['gps.high_risk_score_threshold']) ??
        _fallbackDto.readInt(const <String>['gps.high_risk_score_threshold']) ??
        70;
    final socSlaMinutes = state.socL4SlaTargetMinutes > 0
        ? state.socL4SlaTargetMinutes
        : (dto.readInt(const <String>[
                'soc.l4_sla_target_minutes',
                'soc.l4_response_sla_minutes',
              ]) ??
              _fallbackDto.readInt(const <String>[
                'soc.l4_response_sla_minutes',
              ]) ??
              10);
    final secondaryLowBat =
        dto.readInt(const <String>[
          'gps.secondary_battery_low_threshold_percent',
        ]) ??
        _fallbackDto.readInt(const <String>[
          'gps.secondary_battery_low_threshold_percent',
        ]) ??
        25;
    final spoofedSpeed =
        dto.readDouble(const <String>['gps.spoofed_mismatch_min_speed_kmh']) ??
        _fallbackDto.readDouble(const <String>[
          'gps.spoofed_mismatch_min_speed_kmh',
        ]) ??
        15.0;

    return TrackingPolicyConfig(
      coarseRefreshMinMinutes: minMinutes,
      coarseRefreshMaxMinutes: maxMinutes,
      defaultCoarseRefreshMinutes: configuredDefault.clamp(
        minMinutes,
        maxMinutes,
      ),
      realtimeMinSeverityRank: realtimeRank,
      highRiskScoreThreshold: highRiskThreshold,
      socL4SlaTargetMinutes: socSlaMinutes,
      secondaryBatteryLowThresholdPercent: secondaryLowBat,
      spoofedMismatchMinSpeedKmh: spoofedSpeed,
      // Chính sách bất biến: nghiêm cấm tắt máy từ xa.
      remoteEngineCutoffAllowed: false,
    );
  }
}

/// Triển khai Repository theo dõi an ninh GPS 4G & SOP cảnh báo L1–L4 (BR-14).
///
/// Khớp OpenAPI v1.5:
/// - `GET /bookings/{bookingId}/gps-tracking` (15–30m coarse `< L3`, realtime chỉ khi `≥ L3`)
/// - `POST /iot/telemetry`
final class OwnerTrackingRepositoryImpl implements OwnerTrackingRepository {
  OwnerTrackingRepositoryImpl({
    required this.apiClient,
    required this.policyReader,
    required this.isBackendLive,
    this.modeResolver = const ResolveTrackingRefreshModeUseCase(),
    this.dualGpsCorrelator = const CorrelateDualGpsHealthUseCase(),
  }) {
    _seedInitialVehicles();
  }

  final DrivoApiClient apiClient;
  final TrackingPolicyConfig Function() policyReader;
  final bool Function() isBackendLive;
  final ResolveTrackingRefreshModeUseCase modeResolver;
  final CorrelateDualGpsHealthUseCase dualGpsCorrelator;

  final List<VehicleTrackingSnapshot> _vehicles = <VehicleTrackingSnapshot>[];

  void _seedInitialVehicles() {
    final now = DateTime.now().toUtc();
    final policy = policyReader();

    final l0Decision = modeResolver(
      alertLevel: SecurityAlertLevel.l0,
      policy: policy,
    );
    final l2Decision = modeResolver(
      alertLevel: SecurityAlertLevel.l2,
      policy: policy,
    );

    _vehicles.addAll(<VehicleTrackingSnapshot>[
      VehicleTrackingSnapshot(
        vehicleId: 'veh-hcm-001',
        vehicleTitle: 'VinFast VF 8 Plus 2025',
        licensePlate: '51K-882.19',
        hasActiveGpsDevice: true,
        gpsDeviceId: 'GPS-4G-VF8-88219',
        activeBookingId: 'BK-2026-901',
        isOnActiveTrip: true,
        telemetry: VehicleTelemetryPoint(
          deviceId: 'GPS-4G-VF8-88219',
          vehicleId: 'veh-hcm-001',
          latitude: 10.7769,
          longitude: 106.7009,
          speedKmh: 34.0,
          accOn: true,
          batteryPercent: 86.0,
          signalLostMinutes: 0,
          tamperDetected: false,
          outsideBorderGeofence: false,
          zoneLabel: 'Khu vực Quận 1 · TP.HCM (làm mờ riêng tư P2P)',
          recordedAtUtc: now.subtract(const Duration(minutes: 12)),
        ),
        riskSummary: TheftRiskEvaluationSummary(
          vehicleId: 'veh-hcm-001',
          riskScore: 14,
          level: SecurityAlertLevel.l0,
          factors: const <String>[
            'Tín hiệu thiết bị 4G ổn định',
            'Trong vùng địa lý hợp đồng (TP.HCM)',
          ],
          smsFallbackTriggered: false,
          suppressedByRenter: false,
          evaluatedAtUtc: now.subtract(const Duration(minutes: 12)),
        ),
        refreshDecision: l0Decision,
        alerts: <SecurityAlertRecord>[
          SecurityAlertRecord(
            id: 'alt-vf8-001',
            vehicleId: 'veh-hcm-001',
            licensePlate: '51K-882.19',
            level: SecurityAlertLevel.l1,
            title: 'L1 · Mất tín hiệu ngắn tại tầng hầm',
            description: 'Thiết bị 4G giảm tín hiệu 8 phút; khách thuê đã xác nhận 1 chạm "Xe đang đỗ tầng hầm".',
            sopActionSummary: 'Đã ghi nhận miễn báo động giả (False Alarm).',
            createdAtUtc: now.subtract(const Duration(hours: 5)),
            acknowledged: true,
            resolved: true,
            suppressedFalseAlarm: true,
          ),
        ],
        dualGpsHealth: dualGpsCorrelator(
          vehicleId: 'veh-hcm-001',
          primaryWired: DualGpsDeviceTelemetry(
            deviceId: 'GPS-PRI-VF8-88219',
            role: GpsTrackerRole.primaryWired,
            status: GpsDeviceHealthStatus.healthy,
            externalPowerConnected: true,
            accOn: true,
            batteryPercent: 98.0,
            lastHeartbeatAtUtc: now.subtract(const Duration(minutes: 4)),
            movingDetected: true,
            speedKmh: 34.0,
          ),
          secondaryHiddenBattery: DualGpsDeviceTelemetry(
            deviceId: 'GPS-SEC-HID-88219',
            role: GpsTrackerRole.secondaryHiddenBattery,
            status: GpsDeviceHealthStatus.healthy,
            externalPowerConnected: false,
            accOn: false,
            batteryPercent: 89.0,
            lastHeartbeatAtUtc: now.subtract(const Duration(minutes: 6)),
            movingDetected: true,
            speedKmh: 33.5,
          ),
          policy: policy,
          nowUtc: now,
        ),
      ),
      VehicleTrackingSnapshot(
        vehicleId: 'veh-hcm-002',
        vehicleTitle: 'Mitsubishi Xpander Cross 2024',
        licensePlate: '51H-456.78',
        hasActiveGpsDevice: true,
        gpsDeviceId: 'GPS-4G-XP-45678',
        activeBookingId: 'BK-2026-884',
        isOnActiveTrip: true,
        telemetry: VehicleTelemetryPoint(
          deviceId: 'GPS-4G-XP-45678',
          vehicleId: 'veh-hcm-002',
          latitude: 10.8494,
          longitude: 106.7537,
          speedKmh: 48.0,
          accOn: true,
          batteryPercent: 78.0,
          signalLostMinutes: 2,
          tamperDetected: false,
          outsideBorderGeofence: false,
          zoneLabel: 'Khu vực TP. Thủ Đức · TP.HCM',
          recordedAtUtc: now.subtract(const Duration(minutes: 8)),
        ),
        riskSummary: TheftRiskEvaluationSummary(
          vehicleId: 'veh-hcm-002',
          riskScore: 46,
          level: SecurityAlertLevel.l2,
          factors: const <String>[
            'Di chuyển gần ranh giới địa lý theo dõi',
            'Vẫn dưới ngưỡng L3 — giữ chế độ riêng tư 15–30 phút',
          ],
          smsFallbackTriggered: false,
          suppressedByRenter: false,
          evaluatedAtUtc: now.subtract(const Duration(minutes: 8)),
        ),
        refreshDecision: l2Decision,
        alerts: <SecurityAlertRecord>[
          SecurityAlertRecord(
            id: 'alt-xp-002',
            vehicleId: 'veh-hcm-002',
            licensePlate: '51H-456.78',
            level: SecurityAlertLevel.l2,
            title: 'L2 · Tiềm ẩn trễ giờ trả xe (> 45 phút)',
            description: 'Hệ thống nhắc khách xác nhận gia hạn chuyến; chưa có dấu hiệu tháo thiết bị GPS.',
            sopActionSummary:
                'CSKH gửi thông báo nhắc lịch & theo dõi chu kỳ 15–30 phút.',
            createdAtUtc: now.subtract(const Duration(minutes: 20)),
          ),
        ],
        dualGpsHealth: dualGpsCorrelator(
          vehicleId: 'veh-hcm-002',
          primaryWired: DualGpsDeviceTelemetry(
            deviceId: 'GPS-PRI-XP-45678',
            role: GpsTrackerRole.primaryWired,
            status: GpsDeviceHealthStatus.healthy,
            externalPowerConnected: true,
            accOn: true,
            batteryPercent: 95.0,
            lastHeartbeatAtUtc: now.subtract(const Duration(minutes: 5)),
            movingDetected: true,
            speedKmh: 48.0,
          ),
          secondaryHiddenBattery: DualGpsDeviceTelemetry(
            deviceId: 'GPS-SEC-HID-45678',
            role: GpsTrackerRole.secondaryHiddenBattery,
            status: GpsDeviceHealthStatus.degraded,
            externalPowerConnected: false,
            accOn: false,
            batteryPercent: 22.0,
            lastHeartbeatAtUtc: now.subtract(const Duration(minutes: 9)),
            movingDetected: true,
            speedKmh: 47.0,
          ),
          policy: policy,
          nowUtc: now,
        ),
      ),
    ]);
  }

  @override
  Future<Result<List<VehicleTrackingSnapshot>>> fetchTrackedVehicles() async {
    return Success<List<VehicleTrackingSnapshot>>(
      List<VehicleTrackingSnapshot>.unmodifiable(_vehicles),
    );
  }

  @override
  Future<Result<VehicleTrackingSnapshot>> refreshVehicleCoarse({
    required String vehicleId,
  }) async {
    final idx = _vehicles.indexWhere((v) => v.vehicleId == vehicleId);
    if (idx < 0) {
      return const FailureResult<VehicleTrackingSnapshot>(
        ValidationFailure(
          code: 'TRACKED_VEHICLE_NOT_FOUND',
          message: 'Không tìm thấy thiết bị GPS của phương tiện.',
        ),
      );
    }

    final current = _vehicles[idx];
    final policy = policyReader();
    final now = DateTime.now().toUtc();

    if (isBackendLive() && current.activeBookingId != null) {
      try {
        await apiClient.dio.get<Object?>(
          '/bookings/${current.activeBookingId}/gps-tracking',
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final refreshedTelemetry = VehicleTelemetryPoint(
      deviceId: current.telemetry.deviceId,
      vehicleId: current.vehicleId,
      latitude: current.telemetry.latitude + 0.0008,
      longitude: current.telemetry.longitude + 0.0006,
      speedKmh: current.telemetry.speedKmh,
      accOn: current.telemetry.accOn,
      batteryPercent: math.max(15.0, current.telemetry.batteryPercent - 0.5),
      signalLostMinutes: 0,
      tamperDetected: current.telemetry.tamperDetected,
      outsideBorderGeofence: current.telemetry.outsideBorderGeofence,
      zoneLabel: current.telemetry.zoneLabel,
      recordedAtUtc: now,
    );

    final updated = current.copyWith(
      telemetry: refreshedTelemetry,
      refreshDecision: modeResolver(
        alertLevel: current.riskSummary.level,
        policy: policy,
      ),
    );
    _vehicles[idx] = updated;
    return Success<VehicleTrackingSnapshot>(updated);
  }

  @override
  Stream<VehicleTelemetryPoint> watchRealtimeSecurityStream({
    required String vehicleId,
  }) {
    final target = _vehicles.where((v) => v.vehicleId == vehicleId).firstOrNull;
    if (target == null) {
      return const Stream<VehicleTelemetryPoint>.empty();
    }

    var tick = 0;
    return Stream<VehicleTelemetryPoint>.periodic(const Duration(seconds: 3), (
      _,
    ) {
      tick++;
      final delta = tick * 0.0004;
      return VehicleTelemetryPoint(
        deviceId: target.telemetry.deviceId,
        vehicleId: target.vehicleId,
        latitude: target.telemetry.latitude + delta,
        longitude: target.telemetry.longitude + delta * 0.8,
        speedKmh: 52.0 + (tick % 4) * 3,
        accOn: true,
        batteryPercent: math.max(10.0, target.telemetry.batteryPercent - 0.2),
        signalLostMinutes: 0,
        tamperDetected: true,
        outsideBorderGeofence:
            target.riskSummary.level == SecurityAlertLevel.l4,
        zoneLabel: 'Luồng WebSocket Realtime (Cảnh báo ≥ L3)',
        recordedAtUtc: DateTime.now().toUtc(),
      );
    });
  }

  @override
  Future<Result<SecurityAlertRecord>> acknowledgeAlert({
    required String vehicleId,
    required String alertId,
  }) async {
    final vIdx = _vehicles.indexWhere((v) => v.vehicleId == vehicleId);
    if (vIdx < 0) {
      return const FailureResult<SecurityAlertRecord>(
        ValidationFailure(
          code: 'TRACKED_VEHICLE_NOT_FOUND',
          message: 'Không tìm thấy xe có cảnh báo này.',
        ),
      );
    }

    final vehicle = _vehicles[vIdx];
    final aIdx = vehicle.alerts.indexWhere((a) => a.id == alertId);
    if (aIdx < 0) {
      return const FailureResult<SecurityAlertRecord>(
        ValidationFailure(
          code: 'SECURITY_ALERT_NOT_FOUND',
          message: 'Không tìm thấy bản ghi cảnh báo an ninh.',
        ),
      );
    }

    final updatedAlert = vehicle.alerts[aIdx].copyWith(acknowledged: true);
    final nextAlerts = List<SecurityAlertRecord>.from(vehicle.alerts)
      ..[aIdx] = updatedAlert;
    _vehicles[vIdx] = vehicle.copyWith(
      alerts: List<SecurityAlertRecord>.unmodifiable(nextAlerts),
    );
    return Success<SecurityAlertRecord>(updatedAlert);
  }

  @override
  Future<Result<VehicleTrackingSnapshot>> evaluateSimulatedAlertLevel({
    required String vehicleId,
    required SecurityAlertLevel level,
  }) async {
    final idx = _vehicles.indexWhere((v) => v.vehicleId == vehicleId);
    if (idx < 0) {
      return const FailureResult<VehicleTrackingSnapshot>(
        ValidationFailure(
          code: 'TRACKED_VEHICLE_NOT_FOUND',
          message: 'Không tìm thấy phương tiện cần cập nhật mức cảnh báo.',
        ),
      );
    }

    final current = _vehicles[idx];
    final policy = policyReader();
    final now = DateTime.now().toUtc();
    final decision = modeResolver(alertLevel: level, policy: policy);

    final (
      score,
      factors,
      alertTitle,
      sopSummary,
      tamper,
      border,
    ) = switch (level) {
      SecurityAlertLevel.l0 => (
        12,
        const <String>[
          'Tín hiệu thiết bị 4G ổn định',
          'Hành trình bình thường',
        ],
        'L0 · Trạng thái ổn định',
        'Duy trì chế độ riêng tư P2P (làm mới 15–30 phút).',
        false,
        false,
      ),
      SecurityAlertLevel.l1 => (
        28,
        const <String>['Pin dự phòng GPS dưới 30%'],
        'L1 · Pin thiết bị GPS cần kiểm tra',
        'Nhắc kỹ thuật kiểm tra nguồn thiết bị sau khi kết thúc chuyến.',
        false,
        false,
      ),
      SecurityAlertLevel.l2 => (
        48,
        const <String>['Mất tín hiệu 15 phút hoặc trả xe trễ nhẹ'],
        'L2 · Cần theo dõi phản hồi khách',
        'Gửi xác nhận 1 chạm chống báo động giả; vẫn giữ chu kỳ 15–30 phút.',
        false,
        false,
      ),
      SecurityAlertLevel.l3 => (
        78,
        const <String>[
          'Phát hiện can thiệp tháo dây nguồn GPS (Tamper)',
          'Tự động nâng cấp WebSocket Realtime',
        ],
        'L3 · Nguy cơ cao — Can thiệp thiết bị GPS',
        'Mở WebSocket realtime + Gọi CSKH/SMS khẩn cấp (KHÔNG tắt máy từ xa).',
        true,
        false,
      ),
      SecurityAlertLevel.l4 => (
        94,
        const <String>[
          'Vượt ranh giới vùng cấm / biên giới + mất liên lạc kéo dài',
          'Kích hoạt SOP Khẩn cấp An ninh L4',
        ],
        'L4 · Khẩn cấp An ninh — Kích hoạt SOP phối hợp cơ quan chức năng',
        'Chuyển trực tiếp hồ sơ WORM & tọa độ realtime cho Trung tâm An ninh 24/7 (cấm tắt máy từ xa).',
        true,
        true,
      ),
    };

    final nextAlerts = <SecurityAlertRecord>[
      if (level != SecurityAlertLevel.l0)
        SecurityAlertRecord(
          id: 'alt-${level.apiValue.toLowerCase()}-${now.millisecondsSinceEpoch}',
          vehicleId: current.vehicleId,
          licensePlate: current.licensePlate,
          level: level,
          title: alertTitle,
          description: factors.join(' · '),
          sopActionSummary: sopSummary,
          createdAtUtc: now,
        ),
      ...current.alerts,
    ];

    final updated = current.copyWith(
      telemetry: VehicleTelemetryPoint(
        deviceId: current.telemetry.deviceId,
        vehicleId: current.vehicleId,
        latitude: current.telemetry.latitude,
        longitude: current.telemetry.longitude,
        speedKmh: current.telemetry.speedKmh,
        accOn: current.telemetry.accOn,
        batteryPercent: current.telemetry.batteryPercent,
        signalLostMinutes: level.severityRank >= 3 ? 18 : 0,
        tamperDetected: tamper,
        outsideBorderGeofence: border,
        zoneLabel: decision.realtimeStreamAuthorized
            ? 'WebSocket Realtime (${level.apiValue}) · Đang theo dõi liên tục'
            : 'Vùng riêng tư P2P (${level.apiValue}) · Làm mới ${decision.effectiveIntervalMinutes} phút',
        recordedAtUtc: now,
      ),
      riskSummary: TheftRiskEvaluationSummary(
        vehicleId: current.vehicleId,
        riskScore: score,
        level: level,
        factors: factors,
        smsFallbackTriggered: level.severityRank >= 3,
        suppressedByRenter: false,
        evaluatedAtUtc: now,
      ),
      refreshDecision: decision,
      alerts: List<SecurityAlertRecord>.unmodifiable(nextAlerts),
    );
    _vehicles[idx] = updated;
    return Success<VehicleTrackingSnapshot>(updated);
  }

  @override
  Future<Result<VehicleTrackingSnapshot>> simulateDualGpsWireCutTamper({
    required String vehicleId,
  }) async {
    final idx = _vehicles.indexWhere((v) => v.vehicleId == vehicleId);
    if (idx < 0) {
      return const FailureResult<VehicleTrackingSnapshot>(
        ValidationFailure(
          code: 'TRACKED_VEHICLE_NOT_FOUND',
          message: 'Không tìm thấy xe có Dual-GPS.',
        ),
      );
    }

    final current = _vehicles[idx];
    final policy = policyReader();
    final now = DateTime.now().toUtc();

    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/iot/dual-gps/correlate',
          data: <String, Object?>{
            'vehicleId': vehicleId,
            'primaryPowerConnected': false,
            'secondaryMoving': true,
          },
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final basePrimary =
        current.dualGpsHealth?.primaryWired ??
        DualGpsDeviceTelemetry(
          deviceId: 'GPS-PRI-$vehicleId',
          role: GpsTrackerRole.primaryWired,
          status: GpsDeviceHealthStatus.healthy,
          externalPowerConnected: true,
          accOn: true,
          batteryPercent: 90,
          lastHeartbeatAtUtc: now,
          movingDetected: true,
          speedKmh: 45,
        );
    final baseSecondary =
        current.dualGpsHealth?.secondaryHiddenBattery ??
        DualGpsDeviceTelemetry(
          deviceId: 'GPS-SEC-$vehicleId',
          role: GpsTrackerRole.secondaryHiddenBattery,
          status: GpsDeviceHealthStatus.healthy,
          externalPowerConnected: false,
          accOn: false,
          batteryPercent: 86,
          lastHeartbeatAtUtc: now,
          movingDetected: true,
          speedKmh: 58,
        );

    final correlated = dualGpsCorrelator(
      vehicleId: vehicleId,
      primaryWired: basePrimary.copyWith(
        status: GpsDeviceHealthStatus.powerCut,
        externalPowerConnected: false,
        accOn: false,
        movingDetected: false,
        speedKmh: 0,
        lastHeartbeatAtUtc: now,
      ),
      secondaryHiddenBattery: baseSecondary.copyWith(
        status: GpsDeviceHealthStatus.healthy,
        movingDetected: true,
        speedKmh: 62,
        lastHeartbeatAtUtc: now,
        highFrequencyWakeActive: true,
      ),
      policy: policy,
      nowUtc: now,
    );

    final decision = modeResolver(
      alertLevel: SecurityAlertLevel.l4,
      policy: policy,
    );
    final newAlert = SecurityAlertRecord(
      id: 'alt-dual-l4-${now.millisecondsSinceEpoch}',
      vehicleId: current.vehicleId,
      licensePlate: current.licensePlate,
      level: SecurityAlertLevel.l4,
      title: 'L4 · Đối chiếu chéo Dual-GPS: Cắt dây nguồn GPS Chính!',
      description: correlated.correlationSummaryVi,
      sopActionSummary:
          'Mở phiếu SOC L4 (< ${policy.socL4SlaTargetMinutes} phút), đánh thức GPS phụ ẩn tần suất cao, gửi FCM/SMS khẩn (cấm tắt máy từ xa).',
      createdAtUtc: now,
    );

    final updated = current.copyWith(
      telemetry: VehicleTelemetryPoint(
        deviceId: correlated.secondaryHiddenBattery.deviceId,
        vehicleId: current.vehicleId,
        latitude: current.telemetry.latitude,
        longitude: current.telemetry.longitude,
        speedKmh: 62,
        accOn: false,
        batteryPercent: correlated.secondaryHiddenBattery.batteryPercent,
        signalLostMinutes: 0,
        tamperDetected: true,
        outsideBorderGeofence: false,
        zoneLabel: 'WebSocket Realtime (L4 Dual-GPS · GPS ẩn đang truyền)',
        recordedAtUtc: now,
      ),
      riskSummary: TheftRiskEvaluationSummary(
        vehicleId: current.vehicleId,
        riskScore: 98,
        level: SecurityAlertLevel.l4,
        factors: const <String>[
          'PRIMARY_WIRED mất nguồn (cắt dây)',
          'SECONDARY_HIDDEN_BATTERY vẫn di chuyển 62 km/h',
          'SOC L4 < 10m SLA đang kích hoạt',
        ],
        smsFallbackTriggered: true,
        suppressedByRenter: false,
        evaluatedAtUtc: now,
      ),
      refreshDecision: decision,
      alerts: List<SecurityAlertRecord>.unmodifiable(<SecurityAlertRecord>[
        newAlert,
        ...current.alerts,
      ]),
      dualGpsHealth: correlated,
    );
    _vehicles[idx] = updated;
    return Success<VehicleTrackingSnapshot>(updated);
  }

  @override
  Future<Result<SocL4SlaIncident>> acknowledgeSocL4Incident({
    required String vehicleId,
    required String ticketId,
  }) async {
    final idx = _vehicles.indexWhere((v) => v.vehicleId == vehicleId);
    if (idx < 0) {
      return const FailureResult<SocL4SlaIncident>(
        ValidationFailure(
          code: 'TRACKED_VEHICLE_NOT_FOUND',
          message: 'Không tìm thấy xe có phiếu SOC L4.',
        ),
      );
    }
    final dual = _vehicles[idx].dualGpsHealth;
    final incident = dual?.activeSocIncident;
    if (dual == null || incident == null || incident.ticketId != ticketId) {
      return const FailureResult<SocL4SlaIncident>(
        ValidationFailure(
          code: 'SOC_L4_INCIDENT_NOT_FOUND',
          message: 'Không tìm thấy phiếu sự cố SOC L4 tương ứng.',
        ),
      );
    }

    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/admin/soc/incidents/$ticketId/acknowledge',
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final acked = incident.copyWith(acknowledgedAtUtc: DateTime.now().toUtc());
    _vehicles[idx] = _vehicles[idx].copyWith(
      dualGpsHealth: dual.copyWith(activeSocIncident: acked),
    );
    return Success<SocL4SlaIncident>(acked);
  }

  @override
  Future<Result<SocL4SlaIncident>> exportPoliceLegalPack({
    required String vehicleId,
    required String ticketId,
  }) async {
    final idx = _vehicles.indexWhere((v) => v.vehicleId == vehicleId);
    if (idx < 0) {
      return const FailureResult<SocL4SlaIncident>(
        ValidationFailure(
          code: 'TRACKED_VEHICLE_NOT_FOUND',
          message: 'Không tìm thấy xe có phiếu SOC L4.',
        ),
      );
    }
    final dual = _vehicles[idx].dualGpsHealth;
    final incident = dual?.activeSocIncident;
    if (dual == null || incident == null || incident.ticketId != ticketId) {
      return const FailureResult<SocL4SlaIncident>(
        ValidationFailure(
          code: 'SOC_L4_INCIDENT_NOT_FOUND',
          message: 'Không tìm thấy phiếu sự cố SOC L4 để xuất hồ sơ công an.',
        ),
      );
    }

    if (isBackendLive()) {
      try {
        await apiClient.dio.get<Object?>(
          '/admin/soc/incidents/$ticketId/police-pack',
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final exported = incident.copyWith(policeLegalPackExported: true);
    _vehicles[idx] = _vehicles[idx].copyWith(
      dualGpsHealth: dual.copyWith(activeSocIncident: exported),
    );
    return Success<SocL4SlaIncident>(exported);
  }
}

final trackingPolicyMapperProvider = Provider<TrackingPolicyMapper>(
  (ref) => const TrackingPolicyMapper(),
);

final ownerTrackingRepositoryProvider = Provider<OwnerTrackingRepository>((
  ref,
) {
  final apiClient = ref.watch(drivoApiClientProvider);
  final mapper = ref.watch(trackingPolicyMapperProvider);
  return OwnerTrackingRepositoryImpl(
    apiClient: apiClient,
    policyReader: () => mapper.fromSystemConfig(ref.read(systemConfigProvider)),
    isBackendLive: () =>
        ref.read(systemConfigProvider).source == SystemConfigSource.liveBackend,
  );
});
