import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../application/tracking_controller.dart';
import '../domain/tracking_entities.dart';
import 'widgets/owner_dual_gps_health_panel.dart';
import 'widgets/owner_gps_tracking_card.dart';
import 'widgets/owner_tracking_map_canvas.dart';

/// Màn hình Bản đồ An ninh GPS chống trộm cho Chủ xe (`/o/tracking` — WS 5 BR-14).
///
/// Thực thi nghiêm quy chuẩn BR-14:
/// - Khi cảnh báo `< L3`: làm mới định kỳ 15–30 phút (bảo vệ quyền riêng tư P2P).
/// - Chỉ tự động nâng cấp sang luồng WebSocket realtime khi cảnh báo `≥ L3`.
/// - Nghiêm cấm tính năng ngắt máy xe từ xa và không xin định vị nền từ điện thoại.
class OwnerTrackingScreen extends ConsumerWidget {
  const OwnerTrackingScreen({super.key});

  PreferredSizeWidget _buildAppBar({List<Widget>? actions}) {
    return AppBar(
      backgroundColor: DrivoOwnerTokens.surfaceWhite,
      surfaceTintColor: Colors.transparent,
      foregroundColor: DrivoOwnerTokens.deepNavy,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: const Text(
        'Bản đồ An ninh GPS (BR-14)',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 16.5,
          fontWeight: FontWeight.w800,
          color: DrivoOwnerTokens.deepNavy,
        ),
      ),
      actions: actions,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(
          height: 1,
          thickness: 1,
          color: DrivoOwnerTokens.cardBorder,
        ),
      ),
    );
  }

  DrivoNoticeTone _alertLevelTone(SecurityAlertLevel level) {
    return switch (level) {
      SecurityAlertLevel.l0 => DrivoNoticeTone.emerald,
      SecurityAlertLevel.l1 => DrivoNoticeTone.info,
      SecurityAlertLevel.l2 => DrivoNoticeTone.warning,
      SecurityAlertLevel.l3 || SecurityAlertLevel.l4 => DrivoNoticeTone.danger,
    };
  }

  Color _levelChipBg(SecurityAlertLevel level, bool selected) {
    if (!selected) {
      return DrivoOwnerTokens.surfaceWhite;
    }
    return switch (level) {
      SecurityAlertLevel.l0 => DrivoOwnerTokens.emeraldSoftBg,
      SecurityAlertLevel.l1 => DrivoOwnerTokens.iceTintBg,
      SecurityAlertLevel.l2 => DrivoOwnerTokens.warningAmberBg,
      SecurityAlertLevel.l3 ||
      SecurityAlertLevel.l4 => DrivoOwnerTokens.dangerSoftBg,
    };
  }

  Color _levelChipFg(SecurityAlertLevel level, bool selected) {
    if (!selected) {
      return DrivoOwnerTokens.deepNavy;
    }
    return switch (level) {
      SecurityAlertLevel.l0 => DrivoOwnerTokens.emeraldDark,
      SecurityAlertLevel.l1 => DrivoOwnerTokens.electricTealDark,
      SecurityAlertLevel.l2 => DrivoOwnerTokens.warningAmberText,
      SecurityAlertLevel.l3 ||
      SecurityAlertLevel.l4 => DrivoOwnerTokens.dangerRed,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(ownerTrackingControllerProvider);
    final controller = ref.read(ownerTrackingControllerProvider.notifier);
    final selected = state.selectedVehicle;

    if (!state.canViewTracking) {
      return Scaffold(
        backgroundColor: DrivoOwnerTokens.surfaceMuted,
        appBar: _buildAppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.danger,
              icon: Icons.lock_outline_rounded,
              title: 'Quyền truy cập Bản đồ An ninh GPS bị giới hạn',
              message:
                  'Vai trò ${state.activeRole.labelVi} (${state.activeRole.apiValue}) '
                  'không có quyền theo dõi Bản đồ An ninh GPS.',
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: DrivoOwnerTokens.surfaceMuted,
      appBar: _buildAppBar(
        actions: <Widget>[
          IconButton(
            key: const Key('tracking_refresh_coarse_btn'),
            tooltip: 'Làm mới vị trí định kỳ',
            onPressed: state.isRefreshing ? null : controller.refreshCoarseNow,
            icon: const Icon(
              Icons.refresh_rounded,
              color: DrivoOwnerTokens.deepNavy,
            ),
          ),
        ],
      ),
      body: state.isLoading && selected == null
          ? const Center(
              child: CircularProgressIndicator(
                color: DrivoOwnerTokens.electricTeal,
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                if (selected != null) ...<Widget>[
                  _SocDualGpsSecurityHeader(
                    snapshot: selected,
                    realtimeConnected: state.realtimeStreamConnected,
                    socSlaMinutes: state.policy.socL4SlaTargetMinutes,
                    alertTone: _alertLevelTone(selected.riskSummary.level),
                  ),
                  const SizedBox(height: 10),
                ],
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: state.vehicles
                        .map((vehicle) {
                          final isSelected =
                              selected?.vehicleId == vehicle.vehicleId;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              key: Key('tracking_vehicle_${vehicle.vehicleId}'),
                              selected: isSelected,
                              selectedColor: DrivoOwnerTokens.iceTintBg,
                              backgroundColor: DrivoOwnerTokens.surfaceWhite,
                              checkmarkColor: DrivoOwnerTokens.electricTealDark,
                              side: BorderSide(
                                color: isSelected
                                    ? DrivoOwnerTokens.electricTeal
                                    : DrivoOwnerTokens.cardBorder,
                              ),
                              labelStyle: TextStyle(
                                fontSize: 12.5,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? DrivoOwnerTokens.electricTealDark
                                    : DrivoOwnerTokens.deepNavy,
                              ),
                              label: Text(
                                '${vehicle.licensePlate} · ${vehicle.riskSummary.level.apiValue}',
                              ),
                              onSelected: (_) =>
                                  controller.selectVehicle(vehicle.vehicleId),
                            ),
                          );
                        })
                        .toList(growable: false),
                  ),
                ),
                const SizedBox(height: 10),
                OwnerStatusMessageBanner(
                  errorMessage: state.errorMessage,
                  feedbackMessage: state.feedbackMessage,
                ),
                if (selected != null) ...<Widget>[
                  OwnerTrackingMapCanvas(snapshot: selected),
                  const SizedBox(height: 10),
                  Container(
                    key: const Key('tracking_gps_card_frame'),
                    decoration: BoxDecoration(
                      color: DrivoOwnerTokens.surfaceWhite,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: DrivoOwnerTokens.cardBorder),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x0D0F2336),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(6),
                    child: OwnerGpsTrackingCard.fromSnapshot(selected),
                  ),
                  const SizedBox(height: 12),
                  const DrivoTrustNoticeBanner(
                    key: Key('tracking_no_engine_cutoff_banner'),
                    tone: DrivoNoticeTone.danger,
                    icon: Icons.no_crash_outlined,
                    title: 'Không hỗ trợ ngắt máy xe từ xa khi đang di chuyển',
                    message:
                        'Cảnh báo an toàn giao thông (BR-14): Hệ thống nghiêm cấm và không cung cấp tính năng '
                        'tắt máy từ xa. Khi có sự cố L3/L4, Trung tâm An ninh SOC 24/7 phối hợp cơ quan chức năng '
                        'trên tọa độ realtime & hồ sơ hợp đồng WORM.',
                  ),
                  const SizedBox(height: 12),
                  DrivoSectionCard(
                    title: 'Chuyển chế độ SOP L0–L4',
                    subtitle: 'Coarse 15–30p (< L3) ⇄ WS Realtime (≥ L3)',
                    icon: Icons.radar_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          state.realtimeStreamConnected
                              ? 'Trạng thái WebSocket: ĐÃ KẾT NỐI REALTIME (gói tin nhận: ${state.realtimePacketsReceived}).'
                              : 'Trạng thái WebSocket: ĐANG TẮT (bảo vệ quyền riêng tư P2P khi < L3).',
                          key: const Key('tracking_ws_status_text'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: state.realtimeStreamConnected
                                ? DrivoOwnerTokens.dangerRed
                                : DrivoOwnerTokens.electricTealDark,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: SecurityAlertLevel.values
                              .map((level) {
                                final isSelected =
                                    selected.riskSummary.level == level;
                                final fg = _levelChipFg(level, isSelected);
                                return ChoiceChip(
                                  key: Key(
                                    'tracking_sim_level_${level.apiValue}',
                                  ),
                                  selected: isSelected,
                                  selectedColor: _levelChipBg(
                                    level,
                                    isSelected,
                                  ),
                                  backgroundColor:
                                      DrivoOwnerTokens.surfaceWhite,
                                  checkmarkColor: fg,
                                  side: BorderSide(
                                    color: isSelected
                                        ? fg
                                        : DrivoOwnerTokens.cardBorder,
                                  ),
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: fg,
                                  ),
                                  label: Text(level.apiValue),
                                  onSelected: (_) =>
                                      controller.simulateAlertLevel(level),
                                );
                              })
                              .toList(growable: false),
                        ),
                      ],
                    ),
                  ),
                  if (state.dualGpsSocEnabled &&
                      selected.dualGpsHealth != null) ...<Widget>[
                    const SizedBox(height: 12),
                    OwnerDualGpsHealthPanel(
                      health: selected.dualGpsHealth!,
                      slaTargetMinutes: state.policy.socL4SlaTargetMinutes,
                      onSimulateWireCut:
                          controller.simulateDualGpsWireCutTamper,
                      onAcknowledgeSocL4:
                          controller.acknowledgeActiveSocL4Incident,
                      onExportPolicePack:
                          controller.exportActivePoliceLegalPack,
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    'Lịch sử cảnh báo an ninh L1–L4 (${selected.alerts.length})',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: DrivoOwnerTokens.deepNavy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (selected.alerts.isEmpty)
                    const DrivoSectionCard(
                      padding: EdgeInsets.all(14),
                      child: Text(
                        'Chưa ghi nhận cảnh báo an ninh nào.',
                        style: TextStyle(
                          fontSize: 13,
                          color: DrivoOwnerTokens.bodySlate,
                        ),
                      ),
                    )
                  else
                    ...selected.alerts.map(
                      (alert) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: DrivoSectionCard(
                          padding: const EdgeInsets.all(14),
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
                                    alert.title,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: DrivoOwnerTokens.deepNavy,
                                    ),
                                  ),
                                  DrivoTripStatusPill(
                                    label: alert.level.apiValue,
                                    tone: _alertLevelTone(alert.level),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                alert.description,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: DrivoOwnerTokens.bodyDark,
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'SOP: ${alert.sopActionSummary}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: DrivoOwnerTokens.mutedGray,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  Text(
                                    formatVietnamDateTime(alert.createdAtUtc),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: DrivoOwnerTokens.mutedGray,
                                    ),
                                  ),
                                  if (!alert.acknowledged && !alert.resolved)
                                    OutlinedButton.icon(
                                      key: Key('ack_alert_${alert.id}'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            DrivoOwnerTokens.electricTealDark,
                                        side: const BorderSide(
                                          color: DrivoOwnerTokens.electricTeal,
                                        ),
                                        shape: const StadiumBorder(),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: () =>
                                          controller.acknowledgeAlert(alert.id),
                                      icon: const Icon(
                                        Icons.done_all_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Xác nhận đã xem'),
                                    )
                                  else
                                    DrivoTripStatusPill(
                                      label: alert.suppressedFalseAlarm
                                          ? 'Miễn báo động giả'
                                          : 'Đã tiếp nhận',
                                      tone: DrivoNoticeTone.emerald,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}

class _SocDualGpsSecurityHeader extends StatelessWidget {
  const _SocDualGpsSecurityHeader({
    required this.snapshot,
    required this.realtimeConnected,
    required this.socSlaMinutes,
    required this.alertTone,
  });

  final VehicleTrackingSnapshot snapshot;
  final bool realtimeConnected;
  final int socSlaMinutes;
  final DrivoNoticeTone alertTone;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('tracking_soc_security_header'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: DrivoOwnerTokens.ownerHeroGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x22083A4F),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: DrivoOwnerTokens.surfaceWhite.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.shield_outlined,
                  size: 19,
                  color: DrivoOwnerTokens.iceTintBg,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'DRIVO SOC 24/7 · Dual-GPS Security',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: DrivoOwnerTokens.surfaceWhite,
                      ),
                    ),
                    Text(
                      '${snapshot.licensePlate} · ${snapshot.vehicleTitle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: DrivoOwnerTokens.iceTintBg.withValues(
                          alpha: 0.9,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              DrivoTripStatusPill(
                label: snapshot.riskSummary.level.labelVi,
                tone: alertTone,
              ),
              DrivoTripStatusPill(
                label: realtimeConnected
                    ? 'WS Realtime ≥ L3'
                    : 'P2P Coarse 15–30p',
                tone: realtimeConnected
                    ? DrivoNoticeTone.danger
                    : DrivoNoticeTone.emerald,
              ),
              DrivoTripStatusPill(
                label: 'SOC L4 SLA < $socSlaMinutes phút',
                tone: DrivoNoticeTone.info,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
