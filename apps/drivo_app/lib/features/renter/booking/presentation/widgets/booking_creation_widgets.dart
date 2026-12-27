import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../../discovery/domain/discovery_entities.dart';
import '../../domain/booking_creation_entities.dart';

/// Ánh xạ sạch mẫu minh họa vector theo mã/tên xe (offline-first, 0 asset cục bộ).
DrivoCarIllustrationKind resolveBookingCarIllustrationKind(
  DiscoveryVehicle vehicle,
) {
  final probe = '${vehicle.id} ${vehicle.title}'.toLowerCase();
  if (probe.contains('vf3') || probe.contains('vf 3')) {
    return DrivoCarIllustrationKind.vf3YellowMiniSuv;
  }
  if (probe.contains('vf6') ||
      probe.contains('vf 6') ||
      probe.contains('vf8') ||
      probe.contains('vf 8') ||
      probe.contains('vf9') ||
      probe.contains('vf 9') ||
      vehicle.isEv) {
    return DrivoCarIllustrationKind.vf6BlueSuv;
  }
  return DrivoCarIllustrationKind.cx5WhiteCrossover;
}

/// Tạo mã định danh xe chuẩn DRIVO hiển thị trên phụ đề AppBar.
String resolveBookingVehicleCode(DiscoveryVehicle vehicle) {
  final probe = '${vehicle.id} ${vehicle.title}'.toLowerCase();
  if (probe.contains('vf6') || probe.contains('vf 6')) {
    return '#DRIVO-VF6';
  }
  if (probe.contains('vf3') || probe.contains('vf 3')) {
    return '#DRIVO-VF3';
  }
  if (probe.contains('cx5') || probe.contains('cx-5')) {
    return '#DRIVO-CX5';
  }
  if (probe.contains('vf8') || probe.contains('vf 8')) {
    return '#DRIVO-VF8';
  }
  if (probe.contains('vf9') || probe.contains('vf 9')) {
    return '#DRIVO-VF9';
  }
  if (probe.contains('xpander')) {
    return '#DRIVO-XP01';
  }
  if (probe.contains('accent')) {
    return '#DRIVO-ACMT';
  }
  if (probe.contains('carnival')) {
    return '#DRIVO-CRV4';
  }
  final normalized = vehicle.id.replaceAll(RegExp('[^a-zA-Z0-9]'), '');
  final tail = normalized.length > 6
      ? normalized.substring(normalized.length - 6)
      : normalized;
  return '#DRIVO-${tail.toUpperCase()}';
}

/// Thẻ tóm tắt xe & chế độ khớp lệnh BR-12 (`Instant Book` / `Request-to-Book`)
/// kèm thông tin khóa lịch tạm và tỷ lệ cọc TGTT đọc động từ `SystemConfig`.
class BookingVehicleHeroCard extends StatelessWidget {
  const BookingVehicleHeroCard({
    required this.vehicle,
    required this.instantEligible,
    required this.minCalendarHealth,
    required this.ownerApprovalMinutes,
    required this.bookingHoldTtlMinutes,
    required this.bookingDepositRatePercent,
    super.key,
  });

  final DiscoveryVehicle vehicle;
  final bool instantEligible;
  final double minCalendarHealth;
  final int ownerApprovalMinutes;
  final int bookingHoldTtlMinutes;
  final int bookingDepositRatePercent;

  @override
  Widget build(BuildContext context) {
    final badgeBg = instantEligible
        ? DrivoCheckoutTokens.emeraldBadgeBg
        : DrivoCheckoutTokens.iceTintBg;
    final badgeFg = instantEligible
        ? DrivoCheckoutTokens.emeraldDark
        : DrivoCheckoutTokens.electricTealDark;
    final badgeIcon = instantEligible
        ? Icons.bolt_rounded
        : Icons.hourglass_top_rounded;
    final modePillText = instantEligible
        ? 'Instant Book · Calendar Health '
              '${vehicle.calendarHealthScore.toStringAsFixed(0)} ≥ '
              '${minCalendarHealth.toStringAsFixed(0)}'
        : 'Request-to-Book 1 xe · Chủ xe duyệt trong ${ownerApprovalMinutes}p';

    return DrivoSectionCard(
      key: const Key('booking_vehicle_hero_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DrivoVehicleGalleryArtwork(
                carKind: resolveBookingCarIllustrationKind(vehicle),
                angle: DrivoVehicleGalleryAngle.frontThreeQuarter,
                width: 96,
                height: 64,
                borderRadius: BorderRadius.circular(10),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      vehicle.title,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: DrivoCheckoutTokens.deepNavy,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        const Icon(
                          Icons.location_on_outlined,
                          size: 13.5,
                          color: DrivoCheckoutTokens.mutedGray,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            '${vehicle.district} · ${vehicle.cityCode} · '
                            '${vehicle.seats} chỗ',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: DrivoCheckoutTokens.mutedGray,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(
                        children: <InlineSpan>[
                          TextSpan(
                            text: Money.vnd(vehicle.dailyAllInVnd).format(),
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: DrivoCheckoutTokens.electricTealDark,
                            ),
                          ),
                          const TextSpan(
                            text: ' / ngày (All-in)',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: DrivoCheckoutTokens.mutedGray,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(badgeIcon, size: 15, color: badgeFg),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    modePillText,
                    style: TextStyle(
                      fontSize: 11.8,
                      fontWeight: FontWeight.w700,
                      color: badgeFg,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: DrivoCheckoutTokens.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: DrivoCheckoutTokens.cardBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.timer_outlined,
                    size: 16,
                    color: DrivoCheckoutTokens.electricTealDark,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Khóa lịch tạm: $bookingHoldTtlMinutes phút · '
                    'Thanh toán trực tuyến toàn bộ qua TGTT '
                    '($bookingDepositRatePercent% cọc đặt chỗ khi tạo đơn).',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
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
    );
  }
}

/// Thanh hành động cố định đáy màn hình Tạo đơn đặt xe, hiển thị đơn giá/gói đang chọn
/// và nút CTA gradient bọc `FilledButton(key: Key('booking_create_submit_btn'))`.
class BookingStickyBottomBar extends StatelessWidget {
  const BookingStickyBottomBar({
    required this.dailyAllInVnd,
    required this.packageType,
    required this.voucherDiscountVnd,
    required this.isSubmitting,
    required this.onSubmit,
    super.key,
  });

  final int dailyAllInVnd;
  final RentalPackageType packageType;
  final int voucherDiscountVnd;
  final bool isSubmitting;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: DrivoCheckoutTokens.surfaceWhite,
        border: Border(top: BorderSide(color: DrivoCheckoutTokens.cardBorder)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x140F2336),
            blurRadius: 12,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Flexible(
                    flex: 5,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            Money.vnd(dailyAllInVnd).format(),
                            key: const Key('booking_sticky_daily_price'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: DrivoCheckoutTokens.deepNavy,
                            ),
                          ),
                          const Text(
                            ' / ngày',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: DrivoCheckoutTokens.mutedGray,
                            ),
                          ),
                          if (voucherDiscountVnd > 0) ...<Widget>[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: DrivoCheckoutTokens.emeraldBadgeBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '-${Money.vnd(voucherDiscountVnd).format()}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: DrivoCheckoutTokens.emeraldDark,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 5,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: DrivoCheckoutTokens.iceTintBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          packageType.labelVi,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: DrivoCheckoutTokens.electricTealDark,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DrivoGradientPillButton(
                buttonKey: const Key('booking_create_submit_btn'),
                icon: Icons.lock_clock_outlined,
                height: 48,
                label: isSubmitting
                    ? 'Đang giữ lịch (Idempotency-Key)...'
                    : 'Tạo đơn PENDING_PAYMENT & Sang Thanh toán TGTT',
                onPressed: isSubmitting ? null : onSubmit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
