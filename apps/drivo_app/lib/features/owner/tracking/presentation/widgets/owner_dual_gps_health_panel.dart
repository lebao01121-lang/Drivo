import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../../dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../../domain/tracking_entities.dart';

/// Bảng sức khỏe Dual-GPS (`PRIMARY_WIRED` + `SECONDARY_HIDDEN_BATTERY`) & SOC L4 `< 10m` SLA
/// chỉ hiển thị cho Chủ xe & SOC 24/7 (V2.0 WS 2).
///
/// Tách riêng khỏi `OwnerGpsTrackingCard` để bảo toàn nguyên vẹn Golden V1.5,
/// đồng thời bảo đảm không lộ vị trí lắp thiết bị ẩn cho khách thuê và không ngắt máy từ xa.
class OwnerDualGpsHealthPanel extends StatelessWidget {
  const OwnerDualGpsHealthPanel({
    required this.health,
    required this.slaTargetMinutes,
    required this.onSimulateWireCut,
    required this.onAcknowledgeSocL4,
    required this.onExportPolicePack,
    super.key,
  });

  final DualGpsHealthSnapshot health;
  final int slaTargetMinutes;
  final VoidCallback onSimulateWireCut;
  final VoidCallback onAcknowledgeSocL4;
  final VoidCallback onExportPolicePack;

  @override
  Widget build(BuildContext context) {
    final primary = health.primaryWired;
    final secondary = health.secondaryHiddenBattery;
    final incident = health.activeSocIncident;
    final isTamperL4 = health.correlationVerdict.escalatesToL4;
    final nowUtc = DateTime.now().toUtc();

    return DrivoSectionCard(
      key: const Key('owner_dual_gps_health_panel'),
      title: 'Dual-GPS Thiết bị Kép & SOC 24/7',
      subtitle: 'Hiển thị độc quyền cho Chủ xe & Trung tâm SOC',
      icon: Icons.sensors_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DrivoTripStatusPill(
            label: health.correlationVerdict.apiValue,
            tone: isTamperL4 ? DrivoNoticeTone.danger : DrivoNoticeTone.emerald,
          ),
          const SizedBox(height: 8),
          Text(
            health.correlationSummaryVi,
            style: TextStyle(
              fontSize: 12.5,
              color: isTamperL4
                  ? DrivoOwnerTokens.dangerRed
                  : DrivoOwnerTokens.bodySlate,
              fontWeight: isTamperL4 ? FontWeight.w700 : FontWeight.w500,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          _DeviceHealthRow(
            key: const Key('dual_gps_primary_wired_row'),
            icon: Icons.cable_outlined,
            title: '${primary.role.labelVi} (${primary.deviceId})',
            statusLabel: primary.status.labelVi,
            details:
                'Nguồn ngoài: ${primary.externalPowerConnected ? "Cấp ổn định" : "MẤT NGUỒN"} · '
                'ACC: ${primary.accOn ? "BẬT" : "TẮT"} · '
                'Pin dự phòng: ${primary.batteryPercent.toStringAsFixed(0)}% · '
                'Nhịp tim: ${formatVietnamDateTime(primary.lastHeartbeatAtUtc)}',
            isCritical:
                !primary.externalPowerConnected ||
                primary.status == GpsDeviceHealthStatus.powerCut ||
                primary.status == GpsDeviceHealthStatus.jammed,
          ),
          const SizedBox(height: 8),
          _DeviceHealthRow(
            key: const Key('dual_gps_secondary_hidden_row'),
            icon: Icons.battery_charging_full_outlined,
            title: '${secondary.role.labelVi} (${secondary.deviceId})',
            statusLabel: secondary.highFrequencyWakeActive
                ? 'Đang đánh thức tần suất cao'
                : secondary.status.labelVi,
            details:
                'Pin: ${secondary.batteryPercent.toStringAsFixed(0)}% · '
                'Di chuyển: ${secondary.movingDetected ? "${secondary.speedKmh.toStringAsFixed(0)} km/h" : "Đứng yên"} · '
                'Nhịp tim: ${formatVietnamDateTime(secondary.lastHeartbeatAtUtc)}',
            isCritical: secondary.status == GpsDeviceHealthStatus.jammed,
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: DrivoOwnerTokens.iceTintBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF99E2EE)),
            ),
            child: Text(
              'Bảo mật thiết bị ẩn: Vị trí lắp đặt vật lý của GPS phụ (${secondary.role.apiValue}) '
              'được ẩn khỏi ứng dụng khách thuê. Chế độ làm mới P2P 15–30 phút vẫn giữ nguyên khi < L3.',
              key: const Key('dual_gps_hidden_privacy_notice'),
              style: const TextStyle(
                fontSize: 12,
                color: DrivoOwnerTokens.deepNavy,
                height: 1.35,
              ),
            ),
          ),
          if (incident != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              key: const Key('soc_l4_sla_tracker_card'),
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DrivoOwnerTokens.dangerSoftBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: DrivoOwnerTokens.dangerRed,
                  width: 1.2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        'Phiếu SOC L4: ${incident.ticketId}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: DrivoOwnerTokens.dangerRed,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      DrivoSlaCountdownBadge(
                        remainingMinutes: incident
                            .remainingSlaAt(nowUtc)
                            .inMinutes,
                        urgentThresholdMinutes: 5,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    incident.isAcknowledged
                        ? 'SOC 24/7 đã tiếp nhận sau ${incident.elapsedAt(nowUtc).inMinutes} phút '
                              '(${incident.isWithinSlaAt(nowUtc) ? "ĐẠT SLA < $slaTargetMinutes phút" : "Quá SLA"}).'
                        : 'Đang đếm ngược SLA phản hồi SOC: còn ${incident.remainingSlaAt(nowUtc).inMinutes} phút '
                              '(mục tiêu < $slaTargetMinutes phút). FCM khẩn + SMS đã gửi.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: DrivoOwnerTokens.bodyDark,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      FilledButton.icon(
                        key: const Key('soc_l4_ack_btn'),
                        style: FilledButton.styleFrom(
                          backgroundColor: DrivoOwnerTokens.deepNavy,
                          foregroundColor: DrivoOwnerTokens.surfaceWhite,
                          shape: const StadiumBorder(),
                        ),
                        onPressed: incident.isAcknowledged
                            ? null
                            : onAcknowledgeSocL4,
                        icon: const Icon(Icons.shield_outlined, size: 16),
                        label: Text(
                          incident.isAcknowledged
                              ? 'SOC đã tiếp nhận'
                              : 'Xác nhận tiếp nhận SOC L4',
                        ),
                      ),
                      OutlinedButton.icon(
                        key: const Key('soc_l4_export_police_pack_btn'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: DrivoOwnerTokens.dangerRed,
                          side: const BorderSide(
                            color: DrivoOwnerTokens.dangerRed,
                          ),
                          shape: const StadiumBorder(),
                        ),
                        onPressed: incident.policeLegalPackExported
                            ? null
                            : onExportPolicePack,
                        icon: const Icon(Icons.gavel_outlined, size: 16),
                        label: Text(
                          incident.policeLegalPackExported
                              ? 'Đã xuất Hồ sơ Công an'
                              : 'Xuất Hồ sơ Công an 1 chạm',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('tracking_sim_dual_gps_wirecut_btn'),
              style: OutlinedButton.styleFrom(
                foregroundColor: DrivoOwnerTokens.deepNavy,
                side: const BorderSide(color: DrivoOwnerTokens.electricTeal),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                shape: const StadiumBorder(),
              ),
              onPressed: onSimulateWireCut,
              icon: const Icon(Icons.electric_bolt_outlined, size: 18),
              label: const Text(
                'Giả lập cắt dây nguồn GPS Chính → SOC L4',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceHealthRow extends StatelessWidget {
  const _DeviceHealthRow({
    required this.icon,
    required this.title,
    required this.statusLabel,
    required this.details,
    required this.isCritical,
    super.key,
  });

  final IconData icon;
  final String title;
  final String statusLabel;
  final String details;
  final bool isCritical;

  @override
  Widget build(BuildContext context) {
    final accent = isCritical
        ? DrivoOwnerTokens.dangerRed
        : DrivoOwnerTokens.emeraldDark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: isCritical
            ? DrivoOwnerTokens.dangerSoftBg
            : DrivoOwnerTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: isCritical
              ? DrivoOwnerTokens.dangerSoftBorder
              : DrivoOwnerTokens.cardBorder,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: isCritical
                  ? DrivoOwnerTokens.dangerRed.withValues(alpha: 0.12)
                  : DrivoOwnerTokens.emeraldSoftBg,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 17, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: DrivoOwnerTokens.deepNavy,
                      ),
                    ),
                    Text(
                      '· $statusLabel',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  details,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: DrivoOwnerTokens.bodySlate,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
