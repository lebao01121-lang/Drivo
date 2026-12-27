import 'package:drivo_core/drivo_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/fleet_v15_entities.dart';

/// Thẻ Báo cáo Lãi/Lỗ (P&L) theo từng xe chuẩn Alchemist Golden (V1.5 WS 3).
///
/// Hỗ trợ song ngữ `vi`/`en`, chế độ Sáng/Tối và cỡ chữ lớn `1.35x` không tràn bố cục.
class OwnerPnlDashboardCard extends StatelessWidget {
  const OwnerPnlDashboardCard({
    required this.vehicleTitle,
    required this.licensePlate,
    required this.periodLabel,
    required this.onPlatformRevenue,
    required this.offPlatformRevenue,
    required this.platformCommission,
    required this.withholdingTaxNd117,
    required this.operatingCosts,
    required this.netProfit,
    required this.utilizationPercent,
    required this.bookedDays,
    required this.availableDays,
    this.branchName,
    this.tripsCount = 0,
    this.localeCode = 'vi',
    super.key,
  });

  factory OwnerPnlDashboardCard.fromReport(
    VehiclePnlReport report, {
    String localeCode = 'vi',
    Key? key,
  }) {
    return OwnerPnlDashboardCard(
      key: key,
      vehicleTitle: report.vehicleTitle,
      licensePlate: report.licensePlate,
      periodLabel: report.periodLabel,
      branchName: report.branchName,
      onPlatformRevenue: report.onPlatformRevenue,
      offPlatformRevenue: report.offPlatformRevenue,
      platformCommission: report.platformCommission,
      withholdingTaxNd117: report.withholdingTaxNd117,
      operatingCosts: report.totalOperatingCosts,
      netProfit: report.netProfit,
      utilizationPercent: report.utilizationPercent,
      bookedDays: report.bookedDays,
      availableDays: report.availableDays,
      tripsCount: report.tripsCount,
      localeCode: localeCode,
    );
  }

  final String vehicleTitle;
  final String licensePlate;
  final String periodLabel;
  final String? branchName;
  final Money onPlatformRevenue;
  final Money offPlatformRevenue;
  final Money platformCommission;
  final Money withholdingTaxNd117;
  final Money operatingCosts;
  final Money netProfit;
  final double utilizationPercent;
  final int bookedDays;
  final int availableDays;
  final int tripsCount;
  final String localeCode;

  bool get _isEn => localeCode.toLowerCase().startsWith('en');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final grossTotal = Money.vnd(
      onPlatformRevenue.amount + offPlatformRevenue.amount,
    );
    final positiveProfit = netProfit.amount >= 0;

    final grossBase = grossTotal.amount <= 0 ? 1 : grossTotal.amount;
    final netFlex = positiveProfit
        ? ((netProfit.amount * 100) ~/ grossBase).clamp(1, 100)
        : 0;
    final commissionFlex = ((platformCommission.amount * 100) ~/ grossBase)
        .clamp(0, 100);
    final taxFlex = ((withholdingTaxNd117.amount * 100) ~/ grossBase).clamp(
      0,
      100,
    );
    final opsFlex = ((operatingCosts.amount * 100) ~/ grossBase).clamp(0, 100);
    final hasSegments = (netFlex + commissionFlex + taxFlex + opsFlex) > 0;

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
                      branchName != null && branchName!.isNotEmpty
                          ? '$licensePlate · $branchName · $periodLabel'
                          : '$licensePlate · $periodLabel',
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
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _isEn
                        ? 'Util ${utilizationPercent.toStringAsFixed(0)}% ($bookedDays/${availableDays}d)'
                        : 'Khai thác ${utilizationPercent.toStringAsFixed(0)}% ($bookedDays/$availableDays ngày)',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: positiveProfit
                    ? scheme.primaryContainer.withValues(alpha: 0.5)
                    : scheme.errorContainer.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _isEn
                        ? 'Estimated Net Profit (Vehicle P&L)'
                        : 'Lợi nhuận ròng ước tính theo xe (P&L)',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: positiveProfit
                          ? scheme.onPrimaryContainer
                          : scheme.onErrorContainer,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    netProfit.format(),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: positiveProfit ? scheme.primary : scheme.error,
                    ),
                  ),
                  if (tripsCount > 0) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      _isEn
                          ? '$tripsCount trips · Gross ${grossTotal.format()}'
                          : '$tripsCount chuyến · Tổng doanh thu gộp ${grossTotal.format()}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 10,
                child: hasSegments
                    ? Row(
                        children: <Widget>[
                          if (netFlex > 0)
                            Expanded(
                              flex: netFlex,
                              child: Container(color: scheme.primary),
                            ),
                          if (commissionFlex > 0)
                            Expanded(
                              flex: commissionFlex,
                              child: Container(color: scheme.tertiary),
                            ),
                          if (taxFlex > 0)
                            Expanded(
                              flex: taxFlex,
                              child: Container(color: scheme.secondary),
                            ),
                          if (opsFlex > 0)
                            Expanded(
                              flex: opsFlex,
                              child: Container(color: scheme.error),
                            ),
                        ],
                      )
                    : Container(color: scheme.surfaceContainerHighest),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: <Widget>[
                _BarLegendDot(
                  color: scheme.primary,
                  label: _isEn ? 'Net profit' : 'Lãi ròng',
                ),
                _BarLegendDot(
                  color: scheme.tertiary,
                  label: _isEn ? 'Platform fee' : 'Hoa hồng',
                ),
                _BarLegendDot(
                  color: scheme.secondary,
                  label: _isEn ? 'ND 117 tax' : 'Thuế NĐ 117',
                ),
                _BarLegendDot(
                  color: scheme.error,
                  label: _isEn ? 'Maintenance & Ins.' : 'Bảo dưỡng & BH',
                ),
              ],
            ),
            const Divider(height: 18),
            _PnlMetricRow(
              label: _isEn ? 'On-platform revenue' : 'Doanh thu trên sàn Drivo',
              value: onPlatformRevenue.format(),
            ),
            _PnlMetricRow(
              label: _isEn
                  ? 'Off-platform / private orders'
                  : 'Doanh thu ngoài sàn / khách riêng',
              value: offPlatformRevenue.format(),
            ),
            _PnlMetricRow(
              label: _isEn ? 'Platform commission' : 'Hoa hồng sàn',
              value: '-${platformCommission.format()}',
              isDeduction: true,
            ),
            _PnlMetricRow(
              label: _isEn
                  ? 'Withholding tax (ND 117/2025)'
                  : 'Thuế khấu trừ (NĐ 117/2025)',
              value: '-${withholdingTaxNd117.format()}',
              isDeduction: true,
            ),
            _PnlMetricRow(
              label: _isEn
                  ? 'Maintenance, inspection & insurance'
                  : 'Bảo dưỡng, đăng kiểm & bảo hiểm',
              value: '-${operatingCosts.format()}',
              isDeduction: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _BarLegendDot extends StatelessWidget {
  const _BarLegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _PnlMetricRow extends StatelessWidget {
  const _PnlMetricRow({
    required this.label,
    required this.value,
    this.isDeduction = false,
  });

  final String label;
  final String value;
  final bool isDeduction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: isDeduction
                  ? theme.colorScheme.error
                  : theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
