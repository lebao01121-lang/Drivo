import 'package:material_ui/material_ui.dart';

/// Huy hiệu Hạng Tín nhiệm Drivo (`Tier S / A / B / C`) thiết kế bằng `Container` nhẹ
/// tương thích tuyệt đối với bộ chụp ảnh Alchemist CI (không dùng `Chip`).
class DrivoTrustTierBadge extends StatelessWidget {
  const DrivoTrustTierBadge({
    required this.tierCode,
    this.isLiveMode = false,
    this.localeCode = 'vi',
    super.key,
  });

  final String tierCode;
  final bool isLiveMode;
  final String localeCode;

  bool get _en => localeCode.toLowerCase() == 'en';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final normalized = tierCode.trim().toUpperCase();
    final (Color bg, Color fg, String label) = switch (normalized) {
      'S' => (
        theme.colorScheme.primaryContainer,
        theme.colorScheme.onPrimaryContainer,
        _en ? 'Tier S · Trusted' : 'Hạng S · Tin cậy cao',
      ),
      'A' => (
        theme.colorScheme.secondaryContainer,
        theme.colorScheme.onSecondaryContainer,
        _en ? 'Tier A · Verified' : 'Hạng A · Ổn định',
      ),
      'B' => (
        theme.colorScheme.tertiaryContainer,
        theme.colorScheme.onTertiaryContainer,
        _en ? 'Tier B · Standard' : 'Hạng B · Tiêu chuẩn',
      ),
      _ => (
        theme.colorScheme.surfaceContainerHighest,
        theme.colorScheme.onSurfaceVariant,
        _en ? 'Tier C · Starter' : 'Hạng C · Mới tham gia',
      ),
    };

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isLiveMode
                ? theme.colorScheme.primary.withValues(alpha: 0.14)
                : theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            isLiveMode
                ? (_en ? 'LIVE MODE' : 'LIVE MODE')
                : (_en ? 'SHADOW MODE' : 'SHADOW MODE'),
            style: theme.textTheme.labelSmall?.copyWith(
              color: isLiveMode
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
