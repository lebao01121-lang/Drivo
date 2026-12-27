import 'package:drivo_core/drivo_core.dart';
import 'package:material_ui/material_ui.dart';

/// Thẻ cây giá All-in 2 lớp chuẩn MVP (hiển thị rõ R, c_r, I, D, Cọc bảo đảm
/// và khẩu hiệu pháp lý chuẩn hóa, hỗ trợ cả `vi` và `en`).
class DrivoAllInPriceCard extends StatelessWidget {
  const DrivoAllInPriceCard({
    required this.dailyAllInPrice,
    required this.tripTotalPrice,
    required this.days,
    required this.rentalBasePrice,
    required this.serviceFeePrice,
    required this.insuranceFeePrice,
    required this.securityDepositPrice,
    this.deliveryFeePrice = Money.zero,
    this.fineHold30dPrice = Money.zero,
    this.localeCode = 'vi',
    super.key,
  });

  final Money dailyAllInPrice;
  final Money tripTotalPrice;
  final int days;
  final Money rentalBasePrice;
  final Money serviceFeePrice;
  final Money insuranceFeePrice;
  final Money deliveryFeePrice;
  final Money securityDepositPrice;
  final Money fineHold30dPrice;
  final String localeCode;

  bool get _en => localeCode.toLowerCase() == 'en';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Text(
                  dailyAllInPrice.format(withSpace: false),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  _en ? '/day (All-in)' : '/ngày (All-in)',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _en
                  ? 'Standard $days-day trip total: ${tripTotalPrice.format(withSpace: false)}'
                  : 'Tổng chuyến $days ngày: ${tripTotalPrice.format(withSpace: false)}',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const Divider(height: 20),
            _PriceRow(
              label: _en ? 'Owner rental base (R)' : 'Tiền thuê xe chủ xe (R)',
              value: rentalBasePrice.format(withSpace: false),
            ),
            _PriceRow(
              label: _en
                  ? 'Platform service fee (c_r)'
                  : 'Phí dịch vụ sàn (c_r)',
              value: serviceFeePrice.format(withSpace: false),
            ),
            _PriceRow(
              label: _en
                  ? 'Trip material insurance (I)'
                  : 'Bảo hiểm vật chất chuyến (I)',
              value: insuranceFeePrice.format(withSpace: false),
            ),
            if (!deliveryFeePrice.isZero)
              _PriceRow(
                label: _en ? 'Delivery fee (D)' : 'Phí giao nhận xe (D)',
                value: deliveryFeePrice.format(withSpace: false),
              ),
            const Divider(height: 16),
            _PriceRow(
              label: _en
                  ? 'Guarantee deposit (via licensed PSP/Bank)'
                  : 'Cọc bảo đảm chuyến (tại đối tác TGTT)',
              value: securityDepositPrice.format(withSpace: false),
              emphasize: true,
            ),
            if (!fineHold30dPrice.isZero)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _en
                      ? 'Includes up to ${fineHold30dPrice.format(withSpace: false)} held <= 30d at PSP for traffic fine checks.'
                      : 'Gồm tối đa ${fineHold30dPrice.format(withSpace: false)} giữ ≤ 30 ngày tại TGTT đối soát phạt nguội.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.primaryContainer.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _en
                    ? 'Displayed price includes platform fee & basic trip insurance — any post-trip surcharges are disclosed upfront with caps.'
                    : 'Giá hiển thị đã gồm phí sàn & bảo hiểm cơ bản — phụ phí phát sinh (nếu có) được công bố minh bạch trước khi đặt.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final style = emphasize
        ? Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w700)
        : Theme.of(context).textTheme.bodySmall;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 12),
          Text(value, style: style?.copyWith(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
