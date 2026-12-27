import 'package:drivo_core/drivo_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/chauffeur_entities.dart';

/// Thẻ Chuyến Có tài xế biển vàng / Empty-Leg nguyên xe chuẩn Alchemist Golden (V2.0 WS 3).
///
/// Tuân thủ NĐ 158/2024:
/// - Hiển thị rõ biển vàng KDVT, GPKD đơn vị vận tải & phù hiệu xe hợp đồng.
/// - Bắt buộc `WHOLE_VEHICLE_CHARTER_ONLY` (nghiêm cấm bán ghế lẻ / đi ghép).
/// - Hiển thị chế độ `MANUAL_CONCIERGE_PILOT` / `AUTO_MATCH`, mức tiết kiệm so với chiều đi
///   và trạng thái tuân thủ giới hạn lái xe 4h liên tục / 10h ngày.
/// - Thiết kế chống tràn (overflow-safe) ở chiều rộng 344px, cỡ chữ 1.35x, Sáng/Tối, VI/EN.
class ChauffeurEmptyLegCard extends StatelessWidget {
  const ChauffeurEmptyLegCard({
    required this.routeTitle,
    required this.dropoffSubtitle,
    required this.vehicleTitle,
    required this.licensePlate,
    required this.enterpriseName,
    required this.gpkdNumber,
    required this.contractBadgeCode,
    required this.driverName,
    required this.driverContinuousMinutes,
    required this.driverDailyMinutes,
    required this.outboundStandardFare,
    required this.emptyLegCharterFare,
    required this.matchMode,
    required this.seatsCapacity,
    required this.departureWindowLabel,
    this.reserved = false,
    this.localeCode = 'vi',
    this.onBookCharter,
    super.key,
  });

  factory ChauffeurEmptyLegCard.fromDeal(
    EmptyLegDeal deal, {
    required String departureWindowLabel,
    String localeCode = 'vi',
    VoidCallback? onBookCharter,
    Key? key,
  }) {
    final isEn = localeCode.toLowerCase().startsWith('en');
    return ChauffeurEmptyLegCard(
      key: key,
      routeTitle: isEn ? deal.originCityLabelEn : deal.originCityLabelVi,
      dropoffSubtitle: isEn
          ? deal.destinationCityLabelEn
          : deal.destinationCityLabelVi,
      vehicleTitle: deal.vehicle.vehicleTitle,
      licensePlate: deal.vehicle.licensePlate,
      enterpriseName: deal.vehicle.enterprise.companyName,
      gpkdNumber: deal.vehicle.enterprise.gpkdNumber,
      contractBadgeCode: deal.vehicle.contractBadgeCode,
      driverName: deal.driver.fullName,
      driverContinuousMinutes: deal.driver.continuousDrivingMinutes,
      driverDailyMinutes: deal.driver.dailyDrivingMinutes,
      outboundStandardFare: deal.outboundStandardFare,
      emptyLegCharterFare: deal.emptyLegCharterFare,
      matchMode: deal.matchMode,
      seatsCapacity: deal.vehicle.seatClass,
      departureWindowLabel: departureWindowLabel,
      reserved: deal.reserved,
      localeCode: localeCode,
      onBookCharter: onBookCharter,
    );
  }

  final String routeTitle;
  final String dropoffSubtitle;
  final String vehicleTitle;
  final String licensePlate;
  final String enterpriseName;
  final String gpkdNumber;
  final String contractBadgeCode;
  final String driverName;
  final int driverContinuousMinutes;
  final int driverDailyMinutes;
  final Money outboundStandardFare;
  final Money emptyLegCharterFare;
  final EmptyLegMatchMode matchMode;
  final int seatsCapacity;
  final String departureWindowLabel;
  final bool reserved;
  final String localeCode;
  final VoidCallback? onBookCharter;

  bool get _isEn => localeCode.toLowerCase().startsWith('en');

  int get _discountPercent {
    if (outboundStandardFare.amount <= 0 ||
        emptyLegCharterFare.amount >= outboundStandardFare.amount) {
      return 0;
    }
    return ((outboundStandardFare.amount - emptyLegCharterFare.amount) *
            100 /
            outboundStandardFare.amount)
        .round();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final discount = _discountPercent;
    const yellowPlateBg = Color(0xFFFFD54F);
    const yellowPlateFg = Color(0xFF1A1A1A);
    final driverCompliant =
        driverContinuousMinutes < 240 && driverDailyMinutes < 600;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: yellowPlateBg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: yellowPlateFg, width: 1.2),
                  ),
                  child: Text(
                    licensePlate,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: yellowPlateFg,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    matchMode.apiValue,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (discount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.tertiaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _isEn
                          ? '-$discount% vs outbound'
                          : 'Giảm $discount% chiều về',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onTertiaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              routeTitle,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$dropoffSubtitle · $departureWindowLabel',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.secondaryContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.directions_car_filled_outlined,
                    size: 18,
                    color: scheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _isEn
                              ? 'WHOLE_VEHICLE_CHARTER_ONLY ($seatsCapacity-seat car)'
                              : 'THUÊ NGUYÊN XE TRỌN CHUYẾN ($seatsCapacity chỗ)',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isEn
                              ? 'Single-seat sales or multi-renter pooling are strictly prohibited under Decree 158/2024.'
                              : 'Không bán ghế lẻ hoặc đi ghép nhiều khách theo NĐ 158/2024.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              vehicleTitle,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$enterpriseName · $gpkdNumber · $contractBadgeCode',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                _CompactPill(icon: Icons.badge_outlined, label: driverName),
                _CompactPill(
                  icon: driverCompliant
                      ? Icons.verified_user_outlined
                      : Icons.warning_amber_outlined,
                  label: _isEn
                      ? '${(driverContinuousMinutes / 60).toStringAsFixed(1)}h/4h · ${(driverDailyMinutes / 60).toStringAsFixed(1)}h/10h'
                      : 'Lái ${(driverContinuousMinutes / 60).toStringAsFixed(1)}h/4h · ${(driverDailyMinutes / 60).toStringAsFixed(1)}h/10h',
                ),
              ],
            ),
            const Divider(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      _isEn
                          ? 'Outbound: ${outboundStandardFare.format()}'
                          : 'Giá chiều đi: ${outboundStandardFare.format()}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        decoration: TextDecoration.lineThrough,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      '${emptyLegCharterFare.format()} · All-in',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ),
                if (onBookCharter != null)
                  FilledButton.icon(
                    onPressed: reserved ? null : onBookCharter,
                    icon: Icon(
                      reserved ? Icons.check_circle_outline : Icons.lock_clock,
                      size: 16,
                    ),
                    label: Text(
                      reserved
                          ? (_isEn ? 'Chartered' : 'Đã đặt nguyên xe')
                          : (_isEn ? 'Charter Vehicle' : 'Đặt nguyên xe'),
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

class _CompactPill extends StatelessWidget {
  const _CompactPill({required this.icon, required this.label});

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
          Flexible(child: Text(label, style: theme.textTheme.labelSmall)),
        ],
      ),
    );
  }
}
