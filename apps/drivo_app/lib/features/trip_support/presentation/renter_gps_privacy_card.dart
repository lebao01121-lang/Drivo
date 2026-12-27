import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/trip_support_controller.dart';
import '../domain/entities/trip_support_entities.dart';

/// Khu vực Quyền riêng tư GPS phần cứng & Thẻ Phản hồi Báo động giả 1 chạm cho Khách thuê (WS 5 — BR-14).
///
/// - Công bố minh bạch thiết bị GPS gắn trên xe trước chuyến đi (Switch đồng ý).
/// - Không xin quyền vị trí chạy nền trên app khách thuê & không ngắt máy từ xa.
/// - Thẻ phản hồi 1 chạm *"Xe đang đỗ tầng hầm"* / *"Đang rửa xe/bảo dưỡng"* khi có cảnh báo sớm L2/L3.
class RenterGpsPrivacySection extends ConsumerWidget {
  const RenterGpsPrivacySection({required this.bookingId, super.key});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: bookingId, activeRole: activeRole);
    final state = ref.watch(tripSupportControllerProvider(key));
    final controller = ref.read(tripSupportControllerProvider(key).notifier);

    final consent = state.gpsDisclosureConsent;
    final signalNotice = state.activeSignalLossNotice;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          key: const Key('gps_disclosure_consent_card'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: DrivoCheckoutTokens.emeraldSoftBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: DrivoCheckoutTokens.emeraldSoftBorder,
              width: 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: DrivoCheckoutTokens.emeraldBadgeBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.privacy_tip_outlined,
                      size: 19,
                      color: DrivoCheckoutTokens.emeraldDark,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Công bố thiết bị GPS gắn trên xe trước chuyến (BR-14)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: DrivoCheckoutTokens.deepNavy,
                            height: 1.25,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Quyền riêng tư khách thuê theo Luật 91/2025',
                          style: TextStyle(
                            fontSize: 11.8,
                            fontWeight: FontWeight.w600,
                            color: DrivoCheckoutTokens.emeraldDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  DrivoTripStatusPill(
                    label: 'Không xin quyền vị trí nền',
                    tone: DrivoNoticeTone.emerald,
                    icon: Icons.location_off_outlined,
                  ),
                  DrivoTripStatusPill(
                    label: 'Không ngắt động cơ từ xa',
                    tone: DrivoNoticeTone.emerald,
                    icon: Icons.verified_user_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                consent?.disclosureSummaryVi ?? 'Xe có gắn thiết bị GPS phần cứng từ chủ xe. Ứng dụng Drivo KHÔNG xin quyền vị trí nền trên điện thoại khách thuê và KHÔNG ngắt máy từ xa.',
                style: const TextStyle(
                  fontSize: 12.4,
                  color: DrivoCheckoutTokens.bodyDark,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              Material(
                color: DrivoCheckoutTokens.surfaceWhite,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(
                    color: DrivoCheckoutTokens.emeraldSoftBorder,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile(
                  key: const Key('gps_disclosure_consent_switch'),
                  activeThumbColor: DrivoCheckoutTokens.emeraldGreen,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  title: const Text(
                    'Tôi đã đọc & đồng ý công bố thiết bị GPS trên xe',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: DrivoCheckoutTokens.deepNavy,
                    ),
                  ),
                  subtitle: Text(
                    consent?.consentAccepted == true
                        ? 'Đã ghi nhận đồng ý trước chuyến (Luật 91/2025).'
                        : 'Cần xác nhận đồng ý trước khi khởi hành.',
                    style: TextStyle(
                      fontSize: 11.8,
                      fontWeight: FontWeight.w500,
                      color: consent?.consentAccepted == true
                          ? DrivoCheckoutTokens.emeraldDark
                          : DrivoCheckoutTokens.bodySlate,
                    ),
                  ),
                  value: consent?.consentAccepted ?? false,
                  onChanged: state.isBusy
                      ? null
                      : (v) =>
                            unawaited(controller.toggleGpsDisclosureConsent(v)),
                ),
              ),
            ],
          ),
        ),
        if (signalNotice != null) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            key: const Key('gps_false_alarm_response_card'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: signalNotice.suppressed
                  ? DrivoCheckoutTokens.emeraldSoftBg
                  : DrivoCheckoutTokens.warningAmberBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: signalNotice.suppressed
                    ? DrivoCheckoutTokens.emeraldSoftBorder
                    : DrivoCheckoutTokens.warningAmberBorder,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Icon(
                      signalNotice.suppressed
                          ? Icons.verified_user_outlined
                          : Icons.sensors_off_outlined,
                      size: 19,
                      color: signalNotice.suppressed
                          ? DrivoCheckoutTokens.emeraldDark
                          : DrivoCheckoutTokens.warningAmberText,
                    ),
                    const Text(
                      'Phản hồi nhanh 1 chạm',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: DrivoCheckoutTokens.deepNavy,
                      ),
                    ),
                    DrivoTripStatusPill(
                      label: signalNotice.alertLevel.labelVi,
                      tone: signalNotice.suppressed
                          ? DrivoNoticeTone.emerald
                          : DrivoNoticeTone.warning,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Khu vực ghi nhận gần nhất: ${signalNotice.lastKnownAreaVi}',
                  style: const TextStyle(
                    fontSize: 12.4,
                    color: DrivoCheckoutTokens.bodyDark,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                if (!signalNotice.suppressed)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final preset in RenterFalseAlarmPreset.values)
                        FilledButton.tonalIcon(
                          key: Key('gps_false_alarm_${preset.apiValue}'),
                          style: FilledButton.styleFrom(
                            backgroundColor: DrivoCheckoutTokens.surfaceWhite,
                            foregroundColor: DrivoCheckoutTokens.deepNavy,
                            elevation: 0,
                            side: const BorderSide(
                              color: DrivoCheckoutTokens.warningAmberBorder,
                            ),
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            textStyle: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: state.isBusy
                              ? null
                              : () => unawaited(
                                  controller.respondToFalseAlarm(preset),
                                ),
                          icon: Icon(
                            preset == RenterFalseAlarmPreset.parkedInBasement
                                ? Icons.local_parking_outlined
                                : Icons.local_car_wash_outlined,
                            size: 17,
                            color: DrivoCheckoutTokens.electricTealDark,
                          ),
                          label: Text(preset.labelVi),
                        ),
                    ],
                  )
                else if (signalNotice.auditRecord != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: DrivoCheckoutTokens.surfaceWhite,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: DrivoCheckoutTokens.emeraldSoftBorder,
                      ),
                    ),
                    child: Text(
                      'Đã xác nhận "${signalNotice.auditRecord!.preset.labelVi}" · '
                      'Nhật ký kiểm toán an ninh: ${signalNotice.auditRecord!.auditId} (đã chặn báo động giả).',
                      key: const Key('gps_false_alarm_audit_confirmation'),
                      style: const TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                        color: DrivoCheckoutTokens.emeraldDark,
                        height: 1.35,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
