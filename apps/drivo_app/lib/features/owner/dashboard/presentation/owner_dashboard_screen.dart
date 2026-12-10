import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/domain/session_state.dart';

/// Màn hình Tổng quan của Chủ xe (`/o/dashboard`) — dùng thuật ngữ "Thu nhập chờ thanh toán / Số dư đối soát".
class OwnerDashboardScreen extends ConsumerWidget {
  const OwnerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    const pendingSettlement = Money.vnd(6318000);
    const rollingReserve = Money.vnd(630000);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        DrivoRoleBanner(
          activeRole: DrivoUiRole.owner,
          onSwitchRole: () {
            ref.read(sessionProvider.notifier).switchRole(UserRole.renter);
          },
        ),
        const SizedBox(height: 16),
        Text(
          'Tổng quan Chủ xe · Mini-SaaS',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Thu nhập chờ thanh toán (Số dư đối soát)',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  pendingSettlement.format(),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tiền được giữ tại đối tác TGTT được NHNN cấp phép. '
                  'Chi trả T+1 sau cửa sổ khiếu nại 24h về tài khoản ngân hàng chính chủ.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const Expanded(
                      child: Text('Khoản dự phòng (Rolling reserve)'),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      rollingReserve.format(),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Text('Thuế GTGT/TNCN khấu trừ (NĐ 117/2025)'),
                    ),
                    SizedBox(width: 12),
                    Text(
                      'Cấu hình từ Backend',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
