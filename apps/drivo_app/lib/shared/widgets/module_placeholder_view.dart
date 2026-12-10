import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/session_state.dart';

/// Khung hiển thị chuẩn cho các phân hệ đang xây dựng theo từng Sprint MVP.
class ModulePlaceholderView extends ConsumerWidget {
  const ModulePlaceholderView({
    required this.title,
    required this.subtitle,
    required this.phaseLabel,
    required this.highlights,
    super.key,
  });

  final String title;
  final String subtitle;
  final String phaseLabel;
  final List<String> highlights;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final session = ref.watch(sessionProvider);
    final uiRole = session.activeRole == UserRole.owner
        ? DrivoUiRole.owner
        : DrivoUiRole.renter;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        DrivoRoleBanner(
          activeRole: uiRole,
          onSwitchRole: () {
            ref.read(sessionProvider.notifier).toggleRole();
          },
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Chip(label: Text(phaseLabel)),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                for (final item in highlights)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          Icons.check_circle_outline,
                          size: 18,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(item)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
