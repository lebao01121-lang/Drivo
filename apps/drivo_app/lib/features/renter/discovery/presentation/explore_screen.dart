import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/env/app_env.dart';
import '../../../../shared/domain/session_state.dart';

/// Màn hình Khám phá của Khách thuê (`/r/explore`) — minh họa khung giá All-in 2 lớp & chuyển vai trò.
class ExploreScreen extends ConsumerWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final env = ref.watch(appEnvProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        DrivoRoleBanner(
          activeRole: DrivoUiRole.renter,
          onSwitchRole: () {
            ref.read(sessionProvider.notifier).switchRole(UserRole.owner);
          },
        ),
        const SizedBox(height: 16),
        Text(
          'Thuê xe tự lái tại TP.HCM',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          DrivoStrings.transparentPricingNote,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Mitsubishi Xpander AT · 7 chỗ (Mẫu)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Chip(
                      label: Text(env.environment.name.toUpperCase()),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Quận 7, TP.HCM · Vị trí chính xác mở sau khi đặt cọc',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                const DrivoPriceBadge(
                  dailyAllInPrice: Money.vnd(990000),
                  tripTotalPrice: Money.vnd(2970000),
                  days: 3,
                ),
                const SizedBox(height: 10),
                Text(
                  'Bảo hiểm vật chất theo chuyến · Phụ phí vượt km/quá giờ có trần công bố trước',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
