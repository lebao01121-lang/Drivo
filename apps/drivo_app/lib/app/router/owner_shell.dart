import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/domain/session_state.dart';
import '../env/app_env.dart';

/// Shell điều hướng riêng cho vai trò **Chủ xe** (`/o/*`).
class OwnerShellScaffold extends ConsumerWidget {
  const OwnerShellScaffold({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = ref.watch(appEnvProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('${env.appName} · Chủ xe'),
        actions: <Widget>[
          TextButton.icon(
            key: const Key('appbar_switch_to_renter'),
            onPressed: () {
              ref.read(sessionProvider.notifier).switchRole(UserRole.renter);
            },
            icon: const Icon(Icons.swap_horiz),
            label: const Text('Khách thuê'),
          ),
        ],
      ),
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Tổng quan',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Lịch xe',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Yêu cầu',
          ),
          NavigationDestination(
            icon: Icon(Icons.garage_outlined),
            selectedIcon: Icon(Icons.garage),
            label: 'Đội xe',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_outlined),
            selectedIcon: Icon(Icons.account_balance),
            label: 'Thu nhập',
          ),
        ],
      ),
    );
  }
}
