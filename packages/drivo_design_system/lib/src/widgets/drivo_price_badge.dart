import 'package:drivo_core/drivo_core.dart';
import 'package:material_ui/material_ui.dart';

/// Thẻ hiển thị giá All-in 2 lớp: đơn giá/ngày đã gồm phí sàn + bảo hiểm cơ bản,
/// kèm tổng chuyến tiêu chuẩn và chú thích phụ phí minh bạch.
class DrivoPriceBadge extends StatelessWidget {
  const DrivoPriceBadge({
    required this.dailyAllInPrice,
    this.tripTotalPrice,
    this.days,
    super.key,
  });

  final Money dailyAllInPrice;
  final Money? tripTotalPrice;
  final int? days;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                dailyAllInPrice.format(withSpace: false),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '/ngày',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (tripTotalPrice != null && days != null) ...[
            const SizedBox(height: 2),
            Text(
              'Tổng $days ngày: ${tripTotalPrice!.format(withSpace: false)} (đã gồm phí sàn & BH)',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
