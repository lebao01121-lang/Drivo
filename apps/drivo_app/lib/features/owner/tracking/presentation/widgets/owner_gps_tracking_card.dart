import 'package:material_ui/material_ui.dart';

import '../../../dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../../domain/tracking_entities.dart';

/// Thẻ Theo dõi An ninh GPS chống trộm cho Chủ xe chuẩn Alchemist Golden (V1.5 WS 5 BR-14).
///
/// Thể hiện rõ:
/// - Chế độ làm mới 15–30 phút bảo vệ quyền riêng tư P2P khi cảnh báo `< L3`.
/// - Tự động chuyển luồng WebSocket thời gian thực chỉ khi cảnh báo `≥ L3`.
/// - Điểm nguy cơ chiếm đoạt (`Theft Risk Score`) và lưu ý nghiêm cấm tắt máy từ xa.
class OwnerGpsTrackingCard extends StatelessWidget {
  const OwnerGpsTrackingCard({
    required this.vehicleTitle,
    required this.licensePlate,
    required this.gpsDeviceId,
    required this.alertLevel,
    required this.theftRiskScore,
    required this.refreshMode,
    required this.coarseRefreshMinutes,
    required this.zoneLabel,
    required this.speedKmh,
    required this.batteryPercent,
    required this.lastUpdatedLabel,
    this.localeCode = 'vi',
    super.key,
  });

  factory OwnerGpsTrackingCard.fromSnapshot(
    VehicleTrackingSnapshot snapshot, {
    String localeCode = 'vi',
    Key? key,
  }) {
    return OwnerGpsTrackingCard(
      key: key,
      vehicleTitle: snapshot.vehicleTitle,
      licensePlate: snapshot.licensePlate,
      gpsDeviceId: snapshot.gpsDeviceId ?? snapshot.telemetry.deviceId,
      alertLevel: snapshot.riskSummary.level,
      theftRiskScore: snapshot.riskSummary.riskScore,
      refreshMode: snapshot.refreshDecision.mode,
      coarseRefreshMinutes: snapshot.refreshDecision.effectiveIntervalMinutes,
      zoneLabel: snapshot.telemetry.zoneLabel,
      speedKmh: snapshot.telemetry.speedKmh,
      batteryPercent: snapshot.telemetry.batteryPercent,
      lastUpdatedLabel: formatVietnamDateTime(snapshot.telemetry.recordedAtUtc),
      localeCode: localeCode,
    );
  }

  final String vehicleTitle;
  final String licensePlate;
  final String gpsDeviceId;
  final SecurityAlertLevel alertLevel;
  final int theftRiskScore;
  final TrackingRefreshMode refreshMode;
  final int coarseRefreshMinutes;
  final String zoneLabel;
  final double speedKmh;
  final double batteryPercent;
  final String lastUpdatedLabel;
  final String localeCode;

  bool get _isEn => localeCode.toLowerCase().startsWith('en');

  bool get _isRealtime => refreshMode == TrackingRefreshMode.realtimeWebSocket;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isHighSeverity = alertLevel.triggersRealtimeTracking;
    final badgeBg = isHighSeverity
        ? scheme.errorContainer
        : alertLevel.severityRank >= 2
        ? scheme.tertiaryContainer
        : scheme.primaryContainer;
    final badgeFg = isHighSeverity
        ? scheme.onErrorContainer
        : alertLevel.severityRank >= 2
        ? scheme.onTertiaryContainer
        : scheme.onPrimaryContainer;
    final clampedRisk = theftRiskScore.clamp(0, 100);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      vehicleTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '$licensePlate · $gpsDeviceId',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _isEn ? alertLevel.labelEn : alertLevel.labelVi,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: badgeFg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _isRealtime
                    ? scheme.errorContainer.withValues(alpha: 0.7)
                    : scheme.secondaryContainer.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    _isRealtime
                        ? Icons.sensors_outlined
                        : Icons.privacy_tip_outlined,
                    size: 18,
                    color: _isRealtime
                        ? scheme.onErrorContainer
                        : scheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _isRealtime
                              ? (_isEn
                                    ? 'Realtime WebSocket Active (Alert ≥ L3)'
                                    : 'Đang theo dõi WebSocket Realtime (Cảnh báo ≥ L3)')
                              : (_isEn
                                    ? 'P2P Privacy Shield · Refresh every $coarseRefreshMinutes min'
                                    : 'Quyền riêng tư P2P · Làm mới mỗi $coarseRefreshMinutes phút'),
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: _isRealtime
                                ? scheme.onErrorContainer
                                : scheme.onSecondaryContainer,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isRealtime
                              ? (_isEn
                                    ? 'Upgraded automatically from vehicle 4G tracker; no background phone GPS.'
                                    : 'Tự động nâng cấp từ thiết bị GPS 4G gắn xe; không thu thập vị trí nền từ điện thoại.')
                              : (_isEn
                                    ? '15–30 min coarse interval while alert < L3. Realtime unlocks only at ≥ L3.'
                                    : 'Chu kỳ 15–30 phút khi cảnh báo < L3. Chỉ mở realtime khi đạt ≥ L3.'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: _isRealtime
                                ? scheme.onErrorContainer
                                : scheme.onSecondaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _isEn ? 'Theft Risk Score' : 'Điểm nguy cơ an ninh (SOP)',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '$clampedRisk/100',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isHighSeverity ? scheme.error : scheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: clampedRisk / 100.0,
                minHeight: 8,
                color: isHighSeverity ? scheme.error : scheme.primary,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                _TelemetryPill(
                  icon: Icons.speed_outlined,
                  label: '${speedKmh.toStringAsFixed(0)} km/h',
                ),
                _TelemetryPill(
                  icon: Icons.battery_std_outlined,
                  label:
                      '${_isEn ? 'GPS Bat' : 'Pin GPS'} ${batteryPercent.toStringAsFixed(0)}%',
                ),
                _TelemetryPill(
                  icon: Icons.schedule_outlined,
                  label: lastUpdatedLabel,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              zoneLabel,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const Divider(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.gpp_good_outlined,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _isEn
                        ? 'Safety policy (BR-14): Remote engine cut-off is strictly prohibited; handled via 4-tier Security SOP.'
                        : 'Chính sách an toàn (BR-14): Nghiêm cấm tắt máy xe từ xa khi đang lưu thông; xử lý qua SOP 4 mức.',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TelemetryPill extends StatelessWidget {
  const _TelemetryPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: theme.colorScheme.primary),
          const SizedBox(width: 4),
          Text(label, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}
