import 'package:material_ui/material_ui.dart';

import '../theme/drivo_theme.dart';

/// Thanh nhận diện vai trò hiện tại kèm nút chuyển nhanh Khách thuê ⇄ Chủ xe.
class DrivoRoleBanner extends StatelessWidget {
  const DrivoRoleBanner({
    required this.activeRole,
    required this.onSwitchRole,
    super.key,
  });

  final DrivoUiRole activeRole;
  final VoidCallback onSwitchRole;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final targetLabel = activeRole == DrivoUiRole.renter
        ? 'Chuyển sang Chủ xe'
        : 'Chuyển sang Khách thuê';

    return Card(
      color: colors.primaryContainer.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(
              activeRole == DrivoUiRole.renter
                  ? Icons.directions_car_filled_outlined
                  : Icons.garage_outlined,
              color: colors.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Chế độ hiện tại: ${activeRole.label}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    activeRole == DrivoUiRole.renter
                        ? 'Tìm xe tự lái minh bạch giá, thanh toán an toàn qua TGTT.'
                        : 'Quản lý đội xe, lịch bận/trống, thu nhập & thuế khấu trừ.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: onSwitchRole,
              child: Text(targetLabel),
            ),
          ],
        ),
      ),
    );
  }
}
