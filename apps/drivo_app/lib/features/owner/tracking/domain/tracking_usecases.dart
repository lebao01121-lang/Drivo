import 'package:drivo_core/drivo_core.dart';

import '../../team/domain/fleet_team_role.dart';
import 'tracking_entities.dart';

/// Quyết định chế độ làm mới bản đồ GPS cho Chủ xe (BR-14):
/// - Khi cảnh báo `< L3` (`L0`/`L1`/`L2`): bắt buộc giữ chế độ làm mới định kỳ 15–30 phút
///   để bảo vệ quyền riêng tư của khách thuê P2P.
/// - Chỉ tự động nâng cấp sang luồng WebSocket thời gian thực khi cảnh báo `≥ L3` (`L3`/`L4`).
/// - Nghiêm cấm tắt máy từ xa và nghiêm cấm xin quyền định vị nền trên app.
final class ResolveTrackingRefreshModeUseCase {
  const ResolveTrackingRefreshModeUseCase();

  TrackingRefreshDecision call({
    required SecurityAlertLevel alertLevel,
    required TrackingPolicyConfig policy,
  }) {
    final minMinutes = policy.coarseRefreshMinMinutes < 15
        ? 15
        : policy.coarseRefreshMinMinutes;
    final maxMinutes = policy.coarseRefreshMaxMinutes < minMinutes
        ? 30
        : policy.coarseRefreshMaxMinutes;
    final clampedInterval = policy.defaultCoarseRefreshMinutes.clamp(
      minMinutes,
      maxMinutes,
    );
    final realtimeThreshold = policy.realtimeMinSeverityRank < 3
        ? 3
        : policy.realtimeMinSeverityRank;

    if (alertLevel.severityRank >= realtimeThreshold) {
      return TrackingRefreshDecision(
        mode: TrackingRefreshMode.realtimeWebSocket,
        effectiveIntervalMinutes: 0,
        realtimeStreamAuthorized: true,
        privacyShieldActive: false,
        remoteEngineCutoffAllowed: false,
        backgroundAppLocationRequested: false,
        explanationVi:
            'Cảnh báo ${alertLevel.apiValue} (≥ L3): đã tự động mở luồng WebSocket thời gian thực '
            'và kích hoạt SOP an ninh 24/7. Không hỗ trợ tắt máy từ xa.',
        explanationEn:
            'Alert ${alertLevel.apiValue} (≥ L3): upgraded to realtime WebSocket tracking '
            'under 24/7 Security SOP. Remote engine cut-off is prohibited.',
      );
    }

    return TrackingRefreshDecision(
      mode: TrackingRefreshMode.coarseP2pInterval,
      effectiveIntervalMinutes: clampedInterval,
      realtimeStreamAuthorized: false,
      privacyShieldActive: true,
      remoteEngineCutoffAllowed: false,
      backgroundAppLocationRequested: false,
      explanationVi:
          'Chế độ P2P riêng tư (${alertLevel.apiValue} < L3): vị trí làm mới định kỳ mỗi '
          '$clampedInterval phút (khung $minMinutes–$maxMinutes phút). Chỉ mở realtime khi cảnh báo ≥ L3.',
      explanationEn:
          'P2P Privacy Mode (${alertLevel.apiValue} < L3): coarse refresh every '
          '$clampedInterval min ($minMinutes–$maxMinutes min window). Realtime opens only at ≥ L3.',
    );
  }
}

/// Kiểm tra quyền xác nhận cảnh báo an ninh GPS (RBAC 5 vai trò).
final class ValidateSecurityAlertActionUseCase {
  const ValidateSecurityAlertActionUseCase({
    this.rbacPolicy = const FleetTeamRbacPolicy(),
  });

  final FleetTeamRbacPolicy rbacPolicy;

  Result<void> call({
    required FleetTeamRole actorRole,
    required SecurityAlertRecord alert,
  }) {
    final auth = rbacPolicy.assertAuthorized(
      actorRole: actorRole,
      capability: TeamCapability.viewGpsTracking,
    );
    if (auth.isFailure) {
      return auth;
    }

    if (alert.resolved) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'SECURITY_ALERT_ALREADY_RESOLVED',
          message: 'Cảnh báo an ninh này đã được đóng xử lý trước đó.',
        ),
      );
    }

    return const Success<void>(null);
  }
}

/// Đối chiếu chéo 2 thiết bị Dual-GPS (`PRIMARY_WIRED` + `SECONDARY_HIDDEN_BATTERY`) — WS 2:
/// - Phát hiện cắt dây nguồn thiết bị chính hoặc giả mạo đứng yên trong khi GPS ẩn di chuyển -> L4 tức thì.
/// - Phát hiện phá sóng GSM/GPS -> L4 tức thì + đánh thức GPS ẩn sang tần suất cao + mở ticket SOC `< 10m` SLA.
/// - Nghiêm cấm tắt máy từ xa và KHÔNG tiết lộ vị trí gắn thiết bị ẩn cho khách thuê.
final class CorrelateDualGpsHealthUseCase {
  const CorrelateDualGpsHealthUseCase();

  DualGpsHealthSnapshot call({
    required String vehicleId,
    required DualGpsDeviceTelemetry primaryWired,
    required DualGpsDeviceTelemetry secondaryHiddenBattery,
    required TrackingPolicyConfig policy,
    required DateTime nowUtc,
    String? existingTicketId,
  }) {
    final slaMinutes = policy.socL4SlaTargetMinutes;

    final primaryPowerLost =
        !primaryWired.externalPowerConnected ||
        primaryWired.status == GpsDeviceHealthStatus.powerCut;
    final jammed =
        primaryWired.status == GpsDeviceHealthStatus.jammed ||
        secondaryHiddenBattery.status == GpsDeviceHealthStatus.jammed;
    final spoofedMismatch =
        !primaryWired.movingDetected &&
        secondaryHiddenBattery.movingDetected &&
        secondaryHiddenBattery.speedKmh >= policy.spoofedMismatchMinSpeedKmh;

    if (jammed) {
      final wokenSecondary = secondaryHiddenBattery.copyWith(
        highFrequencyWakeActive: true,
      );
      return DualGpsHealthSnapshot(
        vehicleId: vehicleId,
        primaryWired: primaryWired,
        secondaryHiddenBattery: wokenSecondary,
        correlationVerdict: DualGpsCorrelationVerdict.gsmGpsJammingL4,
        correlationSummaryVi:
            'Phát hiện dấu hiệu phá sóng GSM/GPS trên cụm Dual-GPS. Đã đánh thức thiết bị phụ tần suất cao & mở phiếu SOC L4 (< $slaMinutes phút). Không hỗ trợ tắt máy từ xa.',
        correlationSummaryEn:
            'GSM/GPS jamming signature detected on Dual-GPS pair. Hidden tracker woken to high-frequency mode & SOC L4 ticket opened (< ${slaMinutes}m SLA). Remote cut-off prohibited.',
        activeSocIncident: SocL4SlaIncident(
          ticketId:
              existingTicketId ?? 'SOC-L4-${nowUtc.millisecondsSinceEpoch}',
          vehicleId: vehicleId,
          correlationVerdict: DualGpsCorrelationVerdict.gsmGpsJammingL4,
          openedAtUtc: nowUtc,
          slaTargetMinutes: slaMinutes,
        ),
      );
    }

    if (primaryPowerLost) {
      final wokenSecondary = secondaryHiddenBattery.copyWith(
        highFrequencyWakeActive: true,
      );
      return DualGpsHealthSnapshot(
        vehicleId: vehicleId,
        primaryWired: primaryWired,
        secondaryHiddenBattery: wokenSecondary,
        correlationVerdict: DualGpsCorrelationVerdict.primaryPowerCutTamperL4,
        correlationSummaryVi:
            'CẮT NGUỒN GPS CHÍNH (${primaryWired.deviceId}) trong khi GPS Phụ ẩn vẫn truyền nhịp tim (${secondaryHiddenBattery.batteryPercent.toStringAsFixed(0)}% pin). '
            'Đã kích hoạt Khẩn cấp L4, đánh thức GPS ẩn & mở SLA SOC 24/7 < $slaMinutes phút (cấm tắt máy từ xa).',
        correlationSummaryEn:
            'PRIMARY WIRED GPS POWER CUT (${primaryWired.deviceId}) while hidden battery tracker reports heartbeat (${secondaryHiddenBattery.batteryPercent.toStringAsFixed(0)}% bat). '
            'Escalated to L4, hidden tracker woken & SOC < ${slaMinutes}m SLA opened (no remote cut-off).',
        activeSocIncident: SocL4SlaIncident(
          ticketId:
              existingTicketId ?? 'SOC-L4-${nowUtc.millisecondsSinceEpoch}',
          vehicleId: vehicleId,
          correlationVerdict: DualGpsCorrelationVerdict.primaryPowerCutTamperL4,
          openedAtUtc: nowUtc,
          slaTargetMinutes: slaMinutes,
        ),
      );
    }

    if (spoofedMismatch) {
      final wokenSecondary = secondaryHiddenBattery.copyWith(
        highFrequencyWakeActive: true,
      );
      return DualGpsHealthSnapshot(
        vehicleId: vehicleId,
        primaryWired: primaryWired,
        secondaryHiddenBattery: wokenSecondary,
        correlationVerdict:
            DualGpsCorrelationVerdict.spoofedStationaryMismatchL4,
        correlationSummaryVi:
            'Bất thường đối chiếu chéo: GPS Chính báo đứng yên nhưng GPS Phụ ẩn đang di chuyển (${secondaryHiddenBattery.speedKmh.toStringAsFixed(0)} km/h). '
            'Kích hoạt SOC L4 (< $slaMinutes phút) & bảo mật nghiêm ngặt vị trí gắn thiết bị phụ.',
        correlationSummaryEn:
            'Cross-correlation anomaly: Primary reports stationary while hidden tracker moves at ${secondaryHiddenBattery.speedKmh.toStringAsFixed(0)} km/h. '
            'SOC L4 (< ${slaMinutes}m SLA) triggered; hidden mount location never exposed to renters.',
        activeSocIncident: SocL4SlaIncident(
          ticketId:
              existingTicketId ?? 'SOC-L4-${nowUtc.millisecondsSinceEpoch}',
          vehicleId: vehicleId,
          correlationVerdict:
              DualGpsCorrelationVerdict.spoofedStationaryMismatchL4,
          openedAtUtc: nowUtc,
          slaTargetMinutes: slaMinutes,
        ),
      );
    }

    if (secondaryHiddenBattery.batteryPercent <
        policy.secondaryBatteryLowThresholdPercent) {
      return DualGpsHealthSnapshot(
        vehicleId: vehicleId,
        primaryWired: primaryWired,
        secondaryHiddenBattery: secondaryHiddenBattery,
        correlationVerdict: DualGpsCorrelationVerdict.secondaryBatteryLowL1,
        correlationSummaryVi:
            'GPS Phụ ẩn còn ${secondaryHiddenBattery.batteryPercent.toStringAsFixed(0)}% pin (dưới ${policy.secondaryBatteryLowThresholdPercent}%). Lên lịch kiểm tra pin sau chuyến; giữ chế độ riêng tư P2P 15–30 phút.',
        correlationSummaryEn:
            'Hidden battery tracker at ${secondaryHiddenBattery.batteryPercent.toStringAsFixed(0)}% (<${policy.secondaryBatteryLowThresholdPercent}%). Schedule post-trip battery check; P2P 15–30m privacy preserved.',
      );
    }

    return DualGpsHealthSnapshot(
      vehicleId: vehicleId,
      primaryWired: primaryWired,
      secondaryHiddenBattery: secondaryHiddenBattery,
      correlationVerdict: DualGpsCorrelationVerdict.normal,
      correlationSummaryVi:
          '2 thiết bị Dual-GPS đồng bộ ổn định (Chính cấp nguồn ACC · Phụ pin ${secondaryHiddenBattery.batteryPercent.toStringAsFixed(0)}%). '
          'Vị trí lắp đặt thiết bị ẩn chỉ dành cho Chủ xe & SOC, không lộ cho khách thuê.',
      correlationSummaryEn:
          'Dual-GPS pair healthy & synchronized (Primary ACC powered · Hidden battery ${secondaryHiddenBattery.batteryPercent.toStringAsFixed(0)}%). '
          'Hidden mount location is strictly Owner/SOC-only.',
    );
  }
}

/// Kiểm tra quyền thao tác sự cố SOC L4 (xác nhận tiếp nhận & xuất Hồ sơ Pháp lý Công an).
final class ValidateSocL4IncidentActionUseCase {
  const ValidateSocL4IncidentActionUseCase({
    this.rbacPolicy = const FleetTeamRbacPolicy(),
  });

  final FleetTeamRbacPolicy rbacPolicy;

  Result<void> call({
    required FleetTeamRole actorRole,
    required SocL4SlaIncident? incident,
  }) {
    final auth = rbacPolicy.assertAuthorized(
      actorRole: actorRole,
      capability: TeamCapability.viewGpsTracking,
    );
    if (auth.isFailure) {
      return auth;
    }

    if (incident == null) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'SOC_L4_INCIDENT_NOT_ACTIVE',
          message: 'Không có sự cố Khẩn cấp SOC L4 nào đang mở cho xe này.',
        ),
      );
    }

    return const Success<void>(null);
  }
}
