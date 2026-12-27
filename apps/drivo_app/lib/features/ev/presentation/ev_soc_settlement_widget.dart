import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/ev_settlement_controller.dart';
import '../domain/entities/ev_settlement_entities.dart';

/// Hộp thoại cảnh báo pháp lý về chính sách sạc V-Green cho xe VinFast biển trắng (`BR-13`).
///
/// Bất biến: Không gắn huy hiệu miễn phí sạc V-Green mặc định.
class EvVGreenComplianceDialog extends StatelessWidget {
  const EvVGreenComplianceDialog({
    required this.notice,
    this.onAcknowledge,
    super.key,
  });

  final EvVGreenComplianceNotice notice;
  final VoidCallback? onAcknowledge;

  static Future<bool?> show(
    BuildContext context, {
    required EvVGreenComplianceNotice notice,
    VoidCallback? onAcknowledge,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (_) => EvVGreenComplianceDialog(
        notice: notice,
        onAcknowledge: onAcknowledge,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('ev_vgreen_compliance_dialog'),
      backgroundColor: DrivoCheckoutTokens.surfaceWhite,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      icon: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: DrivoCheckoutTokens.iceTintBg,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: const Icon(
          Icons.ev_station_outlined,
          color: DrivoCheckoutTokens.electricTealDark,
          size: 24,
        ),
      ),
      title: Text(
        notice.titleVi,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: DrivoCheckoutTokens.deepNavy,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              notice.summaryVi,
              style: const TextStyle(
                fontSize: 13,
                color: DrivoCheckoutTokens.bodyDark,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            for (final bullet in notice.bulletPointsVi)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Padding(
                      padding: EdgeInsets.only(top: 5),
                      child: Icon(
                        Icons.circle,
                        size: 6,
                        color: DrivoCheckoutTokens.electricTealDark,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        bullet,
                        style: const TextStyle(
                          fontSize: 12.2,
                          color: DrivoCheckoutTokens.bodySlate,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(
            'Đóng',
            style: TextStyle(color: DrivoCheckoutTokens.bodySlate),
          ),
        ),
        FilledButton(
          key: const Key('ev_vgreen_acknowledge_button'),
          style: FilledButton.styleFrom(
            backgroundColor: DrivoCheckoutTokens.electricTeal,
            foregroundColor: DrivoCheckoutTokens.surfaceWhite,
            shape: const StadiumBorder(),
          ),
          onPressed: () {
            onAcknowledge?.call();
            Navigator.of(context).pop(true);
          },
          child: const Text('Đã hiểu & xác nhận'),
        ),
      ],
    );
  }
}

/// Widget đối soát chênh lệch pin EV (`ΔSoC`, `BR-13`) có thể nhúng trực tiếp vào Check-out.
class EvSocSettlementWidget extends ConsumerStatefulWidget {
  const EvSocSettlementWidget({
    required this.bookingId,
    this.onFeeCalculated,
    super.key,
  });

  final String bookingId;
  final ValueChanged<Money>? onFeeCalculated;

  @override
  ConsumerState<EvSocSettlementWidget> createState() =>
      _EvSocSettlementWidgetState();
}

class _EvSocSettlementWidgetState extends ConsumerState<EvSocSettlementWidget> {
  late final TextEditingController _capacityCtrl;
  late final TextEditingController _socInCtrl;
  late final TextEditingController _socOutCtrl;

  @override
  void initState() {
    super.initState();
    _capacityCtrl = TextEditingController(text: '87.7');
    _socInCtrl = TextEditingController(text: '85');
    _socOutCtrl = TextEditingController(text: '70');
  }

  @override
  void dispose() {
    _capacityCtrl.dispose();
    _socInCtrl.dispose();
    _socOutCtrl.dispose();
    super.dispose();
  }

  Future<void> _recalculate(EvSettlementKey key) async {
    final capacity = double.tryParse(_capacityCtrl.text.trim()) ?? 0;
    final socIn = double.tryParse(_socInCtrl.text.trim()) ?? -1;
    final socOut = double.tryParse(_socOutCtrl.text.trim()) ?? -1;
    await ref
        .read(evSettlementControllerProvider(key).notifier)
        .recalculate(
          batteryCapacityKwh: capacity,
          socInPercent: socIn,
          socOutPercent: socOut,
        );
    final updated = ref.read(evSettlementControllerProvider(key)).result;
    if (updated != null) {
      widget.onFeeCalculated?.call(updated.evBatteryFee);
    }
  }

  InputDecoration _compactNumericDecoration(String labelText) {
    return DrivoCheckoutTokens.floatingInputDecoration(
      labelText: labelText,
    ).copyWith(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      labelStyle: const TextStyle(
        color: DrivoCheckoutTokens.bodySlate,
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: widget.bookingId, activeRole: activeRole);
    final state = ref.watch(evSettlementControllerProvider(key));
    final result = state.result;

    return DrivoSectionCard(
      key: const Key('ev_soc_settlement_card'),
      title: 'Đối soát chênh lệch pin EV (ΔSoC · BR-13)',
      subtitle:
          'SystemConfig: dung sai ±${state.policy.socTolerancePercent.toStringAsFixed(0)}% · '
          '${state.policy.kwhUnitPriceVnd.format(withSpace: false)}/kWh',
      icon: Icons.battery_charging_full_rounded,
      trailing: IconButton(
        key: const Key('ev_open_vgreen_notice_button'),
        tooltip: 'Lưu ý pháp lý sạc V-Green',
        visualDensity: VisualDensity.compact,
        onPressed: () {
          unawaited(
            EvVGreenComplianceDialog.show(
              context,
              notice: state.vGreenNotice,
              onAcknowledge: () {
                unawaited(
                  ref
                      .read(evSettlementControllerProvider(key).notifier)
                      .acknowledgeVGreenLegalNotice(),
                );
              },
            ),
          );
        },
        icon: const Icon(
          Icons.info_outline_rounded,
          color: DrivoCheckoutTokens.electricTealDark,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DrivoEvBatteryGauge(
            key: const Key('ev_battery_gauge'),
            startSocPercent: state.socInPercent,
            endSocPercent: state.socOutPercent,
            tolerancePercent: state.policy.socTolerancePercent,
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const Key('ev_capacity_field'),
                  controller: _capacityCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: _compactNumericDecoration('Pin (kWh)'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('ev_soc_in_field'),
                  controller: _socInCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: _compactNumericDecoration('%SoC Nhận'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('ev_soc_out_field'),
                  controller: _socOutCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: _compactNumericDecoration('%SoC Trả'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              final Widget calcBtn = DrivoGradientPillButton(
                buttonKey: const Key('ev_recalculate_button'),
                icon: Icons.calculate_outlined,
                height: 44,
                label: 'Tính phí ΔSoC',
                onPressed: state.isSubmitting ? null : () => _recalculate(key),
              );
              final Widget noticeLink = TextButton.icon(
                key: const Key('ev_vgreen_reminder_link'),
                style: TextButton.styleFrom(
                  foregroundColor: DrivoCheckoutTokens.electricTealDark,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  unawaited(
                    EvVGreenComplianceDialog.show(
                      context,
                      notice: state.vGreenNotice,
                      onAcknowledge: () {
                        unawaited(
                          ref
                              .read(
                                evSettlementControllerProvider(key).notifier,
                              )
                              .acknowledgeVGreenLegalNotice(),
                        );
                      },
                    ),
                  );
                },
                icon: Icon(
                  state.vGreenAcknowledged
                      ? Icons.check_circle_outline_rounded
                      : Icons.info_outline_rounded,
                  size: 16,
                ),
                label: Text(
                  state.vGreenAcknowledged
                      ? 'Đã xem lưu ý V-Green'
                      : 'Lưu ý sạc V-Green',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );

              if (box.maxWidth >= 340) {
                return Row(
                  children: <Widget>[
                    Expanded(child: calcBtn),
                    const SizedBox(width: 8),
                    noticeLink,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  calcBtn,
                  const SizedBox(height: 4),
                  Align(alignment: Alignment.centerRight, child: noticeLink),
                ],
              );
            },
          ),
          if (state.errorMessage != null) ...<Widget>[
            const SizedBox(height: 8),
            DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.danger,
              icon: Icons.error_outline_rounded,
              title: 'Thông số pin chưa hợp lệ',
              message: state.errorMessage,
            ),
          ],
          if (result != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: const Key('ev_settlement_breakdown_table'),
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: result.withinTolerance
                    ? DrivoCheckoutTokens.emeraldSoftBg
                    : DrivoCheckoutTokens.surfaceMuted,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: result.withinTolerance
                      ? DrivoCheckoutTokens.emeraldSoftBorder
                      : DrivoCheckoutTokens.cardBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _tableRow(
                    label: 'Dung sai áp dụng (SystemConfig)',
                    value:
                        '±${result.tolerancePercentApplied.toStringAsFixed(0)}%',
                  ),
                  const SizedBox(height: 3),
                  _tableRow(
                    label: 'Đơn giá quy đổi',
                    value:
                        '${result.kwhUnitPriceApplied.format(withSpace: false)}/kWh',
                  ),
                  const SizedBox(height: 3),
                  _tableRow(
                    label: result.withinTolerance
                        ? 'Trạng thái pin'
                        : 'Thiếu hụt điện năng',
                    value: result.withinTolerance
                        ? 'Trong ngưỡng dung sai'
                        : '${result.energyDeficitKwh.toStringAsFixed(2)} kWh (${result.chargeableDeltaSocPercent.toStringAsFixed(1)}%)',
                  ),
                  const Divider(
                    height: 14,
                    color: DrivoCheckoutTokens.cardBorder,
                  ),
                  Row(
                    children: <Widget>[
                      const Expanded(
                        child: Text(
                          'Phí đối soát ΔSoC',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: DrivoCheckoutTokens.deepNavy,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        result.evBatteryFee.format(withSpace: false),
                        key: const Key('ev_fee_result_text'),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: result.evBatteryFee.amount == 0
                              ? DrivoCheckoutTokens.emeraldDark
                              : DrivoCheckoutTokens.electricTealDark,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _tableRow({required String label, required String value}) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11.8,
              color: DrivoCheckoutTokens.bodySlate,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: DrivoCheckoutTokens.deepNavy,
          ),
        ),
      ],
    );
  }
}

/// Thẻ hiển thị tiêu chí kỹ thuật nâng cao của xe điện EV (WS 6 — BR-13):
/// Tầm hoạt động WLTP (km), chuẩn cổng sạc AC/DC, dung lượng pin kWh & chính sách sạc của chủ xe.
/// Bất biến: KHÔNG gắn huy hiệu miễn phí sạc V-Green mặc định.
class EvAdvancedCriteriaCard extends StatelessWidget {
  const EvAdvancedCriteriaCard({required this.spec, super.key});

  final EvAdvancedSpec spec;

  @override
  Widget build(BuildContext context) {
    return DrivoSectionCard(
      key: const Key('ev_advanced_criteria_card'),
      title: 'Thông số kỹ thuật EV nâng cao · ${spec.vehicleName}',
      subtitle: 'Chuẩn cổng sạc, dung lượng pin & chính sách chủ xe khai báo',
      icon: Icons.electric_car_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _specPill(
                icon: Icons.route_outlined,
                label: 'Tầm hoạt động: ${spec.wltpRangeKm} km',
              ),
              _specPill(
                icon: Icons.ev_station_outlined,
                label: spec.chargingPortType.labelVi,
              ),
              _specPill(
                icon: Icons.battery_std_outlined,
                label: 'Pin: ${spec.batteryCapacityKwh.toStringAsFixed(1)} kWh',
              ),
              _specPill(
                icon: Icons.bolt_outlined,
                label:
                    'Sạc nhanh 10–80%: ~${spec.fastCharge10To80Minutes} phút',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: DrivoCheckoutTokens.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: DrivoCheckoutTokens.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Chính sách sạc do chủ xe khai báo:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  spec.ownerChargingPolicyVi,
                  key: const Key('ev_owner_charging_policy_text'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: DrivoCheckoutTokens.bodySlate,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _specPill({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: const ShapeDecoration(
        color: DrivoCheckoutTokens.iceTintBg,
        shape: StadiumBorder(
          side: BorderSide(color: DrivoCheckoutTokens.cardBorder),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: DrivoCheckoutTokens.electricTealDark),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11.8,
                fontWeight: FontWeight.w700,
                color: DrivoCheckoutTokens.deepNavy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Màn hình độc lập Đối soát pin EV & Lưu ý pháp lý V-Green (`/trips/:bookingId/ev`).
class EvSettlementScreen extends ConsumerWidget {
  const EvSettlementScreen({required this.bookingId, super.key});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = DrivoL10n.of(context);
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: bookingId, activeRole: activeRole);
    final state = ref.watch(evSettlementControllerProvider(key));
    final controller = ref.read(evSettlementControllerProvider(key).notifier);
    final oem = state.oemTelemetry;

    Widget buildOemCard() {
      return DrivoSectionCard(
        key: const Key('ev_oem_oauth_card'),
        title: l10n.evOemConsentTitle,
        subtitle: l10n.evOemConsentSubtitle,
        icon: Icons.cloud_sync_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                DrivoTripStatusPill(
                  key: const Key('ev_mlkit_ocr_pill'),
                  label: oem?.isOemLive == true
                      ? 'OEM OAuth2 · Đã đồng bộ'
                      : 'ML Kit OCR Táp-lô · Sẵn sàng',
                  tone: oem?.isOemLive == true
                      ? DrivoNoticeTone.emerald
                      : DrivoNoticeTone.info,
                  icon: Icons.document_scanner_outlined,
                ),
              ],
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              key: const Key('ev_oem_consent_switch'),
              dense: true,
              visualDensity: VisualDensity.compact,
              contentPadding: EdgeInsets.zero,
              activeThumbColor: DrivoCheckoutTokens.surfaceWhite,
              activeTrackColor: DrivoCheckoutTokens.electricTeal,
              title: Text(
                l10n.isEnglish
                    ? 'Owner grants OAuth2 telemetry read access (${state.oemProvider})'
                    : 'Chủ xe cấp quyền đọc Telemetry OAuth2 (${state.oemProvider})',
                style: const TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w600,
                  color: DrivoCheckoutTokens.deepNavy,
                ),
              ),
              value: state.oemOwnerConsentGranted,
              onChanged: controller.setOemOwnerConsentGranted,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  key: const Key('ev_oem_connect_btn'),
                  style: FilledButton.styleFrom(
                    backgroundColor: DrivoCheckoutTokens.electricTeal,
                    foregroundColor: DrivoCheckoutTokens.surfaceWhite,
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: state.isConnectingOem
                      ? null
                      : () => unawaited(controller.connectEvOemOAuth()),
                  icon: const Icon(Icons.link, size: 16),
                  label: Text(
                    l10n.evOemConnectCta,
                    style: const TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('ev_oem_fallback_ocr_btn'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DrivoCheckoutTokens.deepNavy,
                    side: const BorderSide(
                      color: DrivoCheckoutTokens.outlineBorder,
                    ),
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: state.isConnectingOem
                      ? null
                      : () => unawaited(
                          controller.refreshEvOemOrFallback(
                            simulateOemOutage: true,
                          ),
                        ),
                  icon: const Icon(Icons.document_scanner_outlined, size: 16),
                  label: Text(
                    l10n.isEnglish ? 'Fallback OCR' : 'Dự phòng OCR',
                    style: const TextStyle(fontSize: 12.2),
                  ),
                ),
                FilledButton.tonalIcon(
                  key: const Key('ev_oem_sync_invoice_btn'),
                  style: FilledButton.styleFrom(
                    backgroundColor: DrivoCheckoutTokens.iceTintBg,
                    foregroundColor: DrivoCheckoutTokens.electricTealDark,
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: state.isSubmitting
                      ? null
                      : () =>
                            unawaited(controller.syncPartnerChargingInvoice()),
                  icon: const Icon(Icons.receipt_long_outlined, size: 16),
                  label: Text(
                    l10n.evOemPartnerInvoiceSyncLabel,
                    style: const TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.evOemFallbackOcrNotice,
              style: const TextStyle(
                fontSize: 11.2,
                color: DrivoCheckoutTokens.mutedGray,
                height: 1.3,
              ),
            ),
            if (oem != null) ...<Widget>[
              const Divider(height: 16, color: DrivoCheckoutTokens.cardBorder),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  DrivoTripStatusPill(
                    key: const Key('ev_oem_source_chip'),
                    label: l10n.isEnglish
                        ? oem.source.labelEn
                        : oem.source.labelVi,
                    tone: oem.isOemLive
                        ? DrivoNoticeTone.emerald
                        : DrivoNoticeTone.info,
                  ),
                  DrivoTripStatusPill(
                    label:
                        '${l10n.evOemLiveSocLabel}: ${oem.socPercent.toStringAsFixed(1)}%',
                    tone: DrivoNoticeTone.info,
                  ),
                  DrivoTripStatusPill(
                    label:
                        '${l10n.evOemEstimatedRangeLabel}: ${oem.estimatedRangeKm} km',
                    tone: DrivoNoticeTone.info,
                  ),
                  DrivoTripStatusPill(
                    label:
                        '${l10n.evOemChargingStatusLabel}: ${oem.chargingStatus}',
                    tone: DrivoNoticeTone.emerald,
                  ),
                ],
              ),
            ],
            if (state.partnerInvoices.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              for (final inv in state.partnerInvoices)
                Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: DrivoCheckoutTokens.emeraldSoftBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: DrivoCheckoutTokens.emeraldSoftBorder,
                    ),
                  ),
                  child: Text(
                    '${inv.partnerStationNetwork} · ${inv.kwhDelivered.toStringAsFixed(1)} kWh = ${inv.totalVnd.format()}',
                    key: const Key('ev_partner_invoice_text'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: DrivoCheckoutTokens.emeraldDark,
                    ),
                  ),
                ),
            ],
          ],
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        appBar: AppBar(
          backgroundColor: DrivoCheckoutTokens.surfaceWhite,
          foregroundColor: DrivoCheckoutTokens.deepNavy,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          iconTheme: const IconThemeData(color: DrivoCheckoutTokens.deepNavy),
          title: Text(
            'Đối soát pin EV · $bookingId',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
          actions: const <Widget>[
            Padding(
              padding: EdgeInsets.only(right: 12),
              child: Center(
                child: DrivoTripStatusPill(
                  label: 'BR-13 EV',
                  tone: DrivoNoticeTone.emerald,
                  icon: Icons.bolt_rounded,
                ),
              ),
            ),
          ],
        ),
        body: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isWideViewport = constraints.maxWidth >= 680;
            return ListView(
              key: const Key('ev_settlement_scroll'),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: <Widget>[
                if (isWideViewport)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        flex: 11,
                        child: EvSocSettlementWidget(bookingId: bookingId),
                      ),
                      const SizedBox(width: 12),
                      Expanded(flex: 9, child: buildOemCard()),
                    ],
                  )
                else ...<Widget>[
                  EvSocSettlementWidget(bookingId: bookingId),
                  const SizedBox(height: 12),
                  buildOemCard(),
                ],
                const SizedBox(height: 12),
                EvAdvancedCriteriaCard(spec: state.evSpec),
                const SizedBox(height: 12),
                DrivoTrustNoticeBanner(
                  key: const Key('ev_br13_vgreen_compliance_banner'),
                  tone: DrivoNoticeTone.info,
                  icon: Icons.ev_station_outlined,
                  title: state.vGreenNotice.titleVi,
                  message: state.vGreenNotice.summaryVi,
                ),
                const SizedBox(height: 8),
                DrivoSectionCard(
                  key: const Key('ev_vgreen_bullets_card'),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (
                        int i = 0;
                        i < state.vGreenNotice.bulletPointsVi.length;
                        i++
                      ) ...<Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Padding(
                              padding: EdgeInsets.only(top: 5),
                              child: Icon(
                                Icons.circle,
                                size: 6,
                                color: DrivoCheckoutTokens.electricTealDark,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                state.vGreenNotice.bulletPointsVi[i],
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: DrivoCheckoutTokens.bodySlate,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (i < state.vGreenNotice.bulletPointsVi.length - 1)
                          const SizedBox(height: 6),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
