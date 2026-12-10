import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/domain/session_state.dart';
import '../env/app_env.dart';

/// Shell điều hướng riêng cho vai trò **Khách thuê** (`/r/*`).
class RenterShellScaffold extends ConsumerWidget {
  const RenterShellScaffold({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = ref.watch(appEnvProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('${env.appName} · Khách thuê'),
        actions: <Widget>[
          TextButton.icon(
            key: const Key('appbar_switch_to_owner'),
            onPressed: () {
              ref.read(sessionProvider.notifier).switchRole(UserRole.owner);
            },
            icon: const Icon(Icons.swap_horiz),
            label: const Text('Chủ xe'),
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
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search),
            label: 'Khám phá',
          ),
          NavigationDestination(
            icon: Icon(Icons.directions_car_outlined),
            selectedIcon: Icon(Icons.directions_car),
            label: 'Chuyến đi',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Tin nhắn',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Tài khoản',
          ),
        ],
      ),
    );
  }
}
