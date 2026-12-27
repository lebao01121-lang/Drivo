import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/system_config_provider.dart';
import '../application/renter_trips_notifier.dart';
import '../domain/renter_trips_entities.dart';
import 'widgets/trip_visual_helpers.dart';

/// Màn hình Tổng quan Chi tiết Chuyến đi 12 trạng thái (`/trips/:bookingId`).
///
/// Hợp nhất toàn bộ hành trình Khách thuê trên một bảng điều khiển DRIVO duy nhất:
/// - Thẻ tóm tắt xe, lịch nhận/trả, tổng chi phí All-in, cọc TGTT & khoản giữ phạt nguội.
/// - Dòng thời gian 12 trạng thái Booking State Machine ([DrivoLifecycleTimeline12]).
/// - 4 nhóm thao tác nhanh truy cập trực tiếp mọi bước vòng đời (bao gồm Trả xe sớm).
class TripDetailScreen extends ConsumerWidget {
  const TripDetailScreen({
    required this.bookingId,
    this.initialStatusApi,
    super.key,
  });

  final String bookingId;

  /// Ghi đè trạng thái API tùy chọn (hữu ích cho kiểm thử 12 trạng thái & deep link).
  final String? initialStatusApi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(renterTripsNotifierProvider);
    final config = ref.watch(systemConfigProvider);

    RenterTripItem? matched;
    for (final item in trips) {
      if (item.bookingId == bookingId) {
        matched = item;
        break;
      }
    }

    final trip =
        matched ??
        RenterTripItem(
          bookingId: bookingId,
          vehicleId: 'veh_hcmc_vf6_01',
          vehicleTitle: 'VinFast VF 6 Plus · 5 chỗ EV',
          statusApiValue: initialStatusApi ?? 'READY_FOR_HANDOVER',
          startAtUtc: DateTime.utc(2026, 12, 20, 2, 0),
          endAtUtc: DateTime.utc(2026, 12, 23, 2, 0),
          totalCustomerVnd: 2970000,
          securityDepositVnd: config.securityDepositSampleVnd.amount,
          isEvVehicle: true,
        );

    final effectiveStatusApi = initialStatusApi ?? trip.statusApiValue;
    final statusMeta = resolveTripStatusMeta(effectiveStatusApi);
    final carKind = resolveTripCarKind(
      vehicleId: trip.vehicleId,
      vehicleTitle: trip.vehicleTitle,
      isEvVehicle: trip.isEvVehicle,
    );
    final scheduleText = formatTripScheduleVi(trip.startAtUtc, trip.endAtUtc);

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
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                'Chi tiết chuyến đi',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: DrivoCheckoutTokens.deepNavy,
                  height: 1.15,
                ),
              ),
              Text(
                '#$bookingId',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: DrivoCheckoutTokens.mutedGray,
                  height: 1.15,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: DrivoTripStatusPill(
                  key: const Key('trip_detail_appbar_status_pill'),
                  label: statusMeta.labelVi,
                  tone: statusMeta.tone,
                  icon: statusMeta.icon,
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          key: const Key('trip_detail_scroll_list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: <Widget>[
            // 1. Hero Summary Card
            DrivoSectionCard(
              key: const Key('trip_detail_hero_card'),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      DrivoVehicleGalleryArtwork(
                        carKind: carKind,
                        angle: DrivoVehicleGalleryAngle.frontThreeQuarter,
                        width: 102,
                        height: 74,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              trip.vehicleTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: DrivoCheckoutTokens.deepNavy,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 5,
                              children: <Widget>[
                                DrivoTripStatusPill(
                                  label: statusMeta.labelVi,
                                  tone: statusMeta.tone,
                                  icon: statusMeta.icon,
                                ),
                                if (trip.isEvVehicle)
                                  const DrivoTripStatusPill(
                                    label: 'Xe điện EV',
                                    tone: DrivoNoticeTone.emerald,
                                    icon: Icons.bolt_rounded,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: DrivoCheckoutTokens.surfaceMuted,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: DrivoCheckoutTokens.cardBorder),
                    ),
                    child: Column(
                      children: <Widget>[
                        _SummaryMetricRow(
                          icon: Icons.event_available_outlined,
                          label: 'Lịch trình nhận – trả',
                          value: scheduleText,
                        ),
                        const Divider(
                          height: 14,
                          color: DrivoCheckoutTokens.cardBorder,
                        ),
                        _SummaryMetricRow(
                          icon: Icons.receipt_outlined,
                          label: 'Tổng chi phí All-in',
                          value: Money.vnd(trip.totalCustomerVnd).format(),
                          emphasize: true,
                        ),
                        const SizedBox(height: 6),
                        _SummaryMetricRow(
                          icon: Icons.shield_outlined,
                          label: 'Cọc bảo đảm (TGTT)',
                          value: Money.vnd(trip.securityDepositVnd).format(),
                        ),
                        const SizedBox(height: 6),
                        _SummaryMetricRow(
                          icon: Icons.gavel_outlined,
                          label:
                              'Giữ đối soát phạt nguội (<= ${config.trafficFineHoldDays} ngày)',
                          value: config.fineDepositHoldAmountVnd.format(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 2. 12-State Booking State Machine Timeline
            DrivoSectionCard(
              key: const Key('trip_detail_timeline_card'),
              title: 'Tiến trình chuyến đi (12 trạng thái)',
              subtitle: 'Trạng thái hệ thống: $effectiveStatusApi',
              icon: Icons.timeline_rounded,
              child: DrivoLifecycleTimeline12(
                key: const Key('trip_detail_lifecycle_timeline'),
                currentStatusApi: effectiveStatusApi,
              ),
            ),
            const SizedBox(height: 14),

            // 3. Nhóm 1: Tài chính & Pháp lý
            _ActionGroupCard(
              cardKey: const Key('trip_detail_group_finance'),
              title: 'Thanh toán, Bảo đảm & Pháp lý',
              subtitle: 'Dòng tiền bảo vệ qua đối tác TGTT · Hợp đồng CA & bảo hiểm MIC',
              icon: Icons.account_balance_outlined,
              actions: <_TripQuickAction>[
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_payment'),
                  label: 'Thanh toán TGTT',
                  subtitle: 'VietQR & 2 nhịp',
                  icon: Icons.qr_code_2_rounded,
                  onTap: () => context.push('/trips/$bookingId/payment'),
                ),
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_guarantee'),
                  label: 'Bảo đảm / Pre-auth',
                  subtitle: 'PCI DSS SAQ-A',
                  icon: Icons.credit_score_outlined,
                  onTap: () => context.push('/trips/$bookingId/guarantee'),
                ),
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_contract'),
                  label: 'Hợp đồng điện tử',
                  subtitle: 'Ký OTP · CA',
                  icon: Icons.description_outlined,
                  onTap: () => context.push('/trips/$bookingId/contract'),
                ),
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_insurance'),
                  label: 'Bảo hiểm chuyến',
                  subtitle: 'Chứng nhận MIC',
                  icon: Icons.verified_user_outlined,
                  onTap: () => context.push('/trips/$bookingId/insurance'),
                ),
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_offer'),
                  label: 'Đề xuất giá',
                  subtitle: 'Chuyến dài ngày',
                  icon: Icons.handshake_outlined,
                  onTap: () => context.push('/trips/$bookingId/offer'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 4. Nhóm 2: Bàn giao 16+ điểm & Chìa khóa
            _ActionGroupCard(
              cardKey: const Key('trip_detail_group_handover'),
              title: 'Bàn giao & Mở khóa xe',
              subtitle:
                  'Biên bản ${config.minHandoverPoints}+ điểm WORM SHA-256 · BLE & Hộp khóa PIN',
              icon: Icons.key_rounded,
              actions: <_TripQuickAction>[
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_checkin'),
                  label: 'Nhận xe ${config.minHandoverPoints}+ điểm',
                  subtitle: 'Check-in WORM',
                  icon: Icons.fact_check_outlined,
                  onTap: () => context.push('/trips/$bookingId/check-in'),
                ),
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_checkout'),
                  label: 'Trả xe & Quyết toán',
                  subtitle: 'Check-out BR-03',
                  icon: Icons.assignment_turned_in_outlined,
                  onTap: () => context.push('/trips/$bookingId/check-out'),
                ),
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_digital_key'),
                  label: 'Chìa khóa số',
                  subtitle: 'BLE / 4G Tier-2',
                  icon: Icons.bluetooth_connected_rounded,
                  onTap: () => context.push('/trips/$bookingId/digital-key'),
                ),
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_keybox'),
                  label: 'Hộp khóa PIN',
                  subtitle: 'PIN 1 lần Tier-1',
                  icon: Icons.vpn_key_outlined,
                  onTap: () => context.push('/trips/$bookingId/keybox'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 5. Nhóm 3: Hỗ trợ trong chuyến (gồm Trả xe sớm)
            _ActionGroupCard(
              cardKey: const Key('trip_detail_group_support'),
              title: 'Hỗ trợ trong hành trình',
              subtitle: 'Liên lạc số ảo, điều chỉnh lịch trình và cứu hộ 24/7',
              icon: Icons.support_agent_rounded,
              actions: <_TripQuickAction>[
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_chat'),
                  label: 'Chat số ảo',
                  subtitle: 'Bảo vệ SĐT riêng',
                  icon: Icons.chat_bubble_outline_rounded,
                  onTap: () => context.push('/trips/$bookingId/chat'),
                ),
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_extend'),
                  label: 'Gia hạn chuyến',
                  subtitle: 'Thêm thời gian thuê',
                  icon: Icons.more_time_rounded,
                  onTap: () => context.push('/trips/$bookingId/extend'),
                ),
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_early_return'),
                  label: 'Trả xe sớm',
                  subtitle: 'Hoàn trả trước hạn',
                  icon: Icons.event_repeat_rounded,
                  onTap: () => context.push('/trips/$bookingId/early-return'),
                ),
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_sos'),
                  label: 'SOS 24/7',
                  subtitle: 'Khẩn cấp hiện trường',
                  icon: Icons.sos_rounded,
                  tone: DrivoNoticeTone.danger,
                  onTap: () => context.push('/trips/$bookingId/sos'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 6. Nhóm 4: Sau chuyến, Đối soát & Hủy
            _ActionGroupCard(
              cardKey: const Key('trip_detail_group_aftertrip'),
              title: 'Sau chuyến & Đối soát',
              subtitle:
                  'Đối soát EV, khung khiếu nại ${config.settlementWindowHours}h và đánh giá ẩn ${config.reviewWindowDays} ngày',
              icon: Icons.analytics_outlined,
              actions: <_TripQuickAction>[
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_ev'),
                  label: 'Đối soát EV',
                  subtitle: 'Pin %SoC & BR-13',
                  icon: Icons.electric_car_outlined,
                  onTap: () => context.push('/trips/$bookingId/ev'),
                ),
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_dispute'),
                  label: 'Khiếu nại ${config.settlementWindowHours}h',
                  subtitle: 'Chứng cứ WORM',
                  icon: Icons.gavel_rounded,
                  onTap: () => context.push('/trips/$bookingId/dispute'),
                ),
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_micro_claim'),
                  label: 'Micro-Claim',
                  subtitle: 'Chốt nhanh < 2tr',
                  icon: Icons.build_circle_outlined,
                  onTap: () => context.push('/trips/$bookingId/micro-claim'),
                ),
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_review'),
                  label: 'Đánh giá ${config.reviewWindowDays} ngày',
                  subtitle: 'Ẩn hai chiều BR-10',
                  icon: Icons.star_outline_rounded,
                  onTap: () => context.push('/trips/$bookingId/review'),
                ),
                _TripQuickAction(
                  buttonKey: const Key('trip_detail_action_cancel'),
                  label: 'Hủy chuyến',
                  subtitle: 'Chính sách BR-02',
                  icon: Icons.cancel_outlined,
                  tone: DrivoNoticeTone.warning,
                  onTap: () => context.push('/trips/$bookingId/cancel'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryMetricRow extends StatelessWidget {
  const _SummaryMetricRow({
    required this.icon,
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(
            icon,
            size: 15,
            color: emphasize
                ? DrivoCheckoutTokens.electricTealDark
                : DrivoCheckoutTokens.mutedGray,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              color: emphasize
                  ? DrivoCheckoutTokens.deepNavy
                  : DrivoCheckoutTokens.bodySlate,
              height: 1.3,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: emphasize ? 13 : 12,
              fontWeight: emphasize ? FontWeight.w800 : FontWeight.w700,
              color: DrivoCheckoutTokens.deepNavy,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

class _TripQuickAction {
  const _TripQuickAction({
    required this.buttonKey,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.tone = DrivoNoticeTone.info,
  });

  final Key buttonKey;
  final String label;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final DrivoNoticeTone tone;
}

class _ActionGroupCard extends StatelessWidget {
  const _ActionGroupCard({
    required this.cardKey,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.actions,
  });

  final Key cardKey;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<_TripQuickAction> actions;

  @override
  Widget build(BuildContext context) {
    return DrivoSectionCard(
      key: cardKey,
      title: title,
      subtitle: subtitle,
      icon: icon,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          const double spacing = 8;
          final double itemWidth = constraints.maxWidth >= 260
              ? (constraints.maxWidth - spacing) / 2
              : constraints.maxWidth;

          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: <Widget>[
              for (final action in actions)
                SizedBox(
                  width: itemWidth,
                  child: _QuickActionTile(action: action),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({required this.action});

  final _TripQuickAction action;

  @override
  Widget build(BuildContext context) {
    final (
      Color bg,
      Color border,
      Color iconBg,
      Color iconFg,
    ) = switch (action.tone) {
      DrivoNoticeTone.danger => (
        DrivoCheckoutTokens.dangerSoftBg,
        DrivoCheckoutTokens.dangerSoftBorder,
        DrivoCheckoutTokens.surfaceWhite,
        DrivoCheckoutTokens.dangerRed,
      ),
      DrivoNoticeTone.warning => (
        DrivoCheckoutTokens.warningAmberBg,
        DrivoCheckoutTokens.warningAmberBorder,
        DrivoCheckoutTokens.surfaceWhite,
        DrivoCheckoutTokens.warningAmberText,
      ),
      DrivoNoticeTone.emerald => (
        DrivoCheckoutTokens.emeraldSoftBg,
        DrivoCheckoutTokens.emeraldSoftBorder,
        DrivoCheckoutTokens.surfaceWhite,
        DrivoCheckoutTokens.emeraldDark,
      ),
      DrivoNoticeTone.info => (
        DrivoCheckoutTokens.surfaceMuted,
        DrivoCheckoutTokens.cardBorder,
        DrivoCheckoutTokens.iceTintBg,
        DrivoCheckoutTokens.electricTealDark,
      ),
    };

    return Material(
      key: action.buttonKey,
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: action.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: <Widget>[
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: Icon(action.icon, size: 17, color: iconFg),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      action.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w800,
                        color: DrivoCheckoutTokens.deepNavy,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      action.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.8,
                        fontWeight: FontWeight.w500,
                        color: DrivoCheckoutTokens.bodySlate,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
