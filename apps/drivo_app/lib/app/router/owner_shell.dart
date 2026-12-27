import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/domain/session_state.dart';
import '../env/app_env.dart';

/// Shell điều hướng Material 3 gồm 5 tab riêng cho vai trò **Chủ xe** (`/o/*`):
/// 1. `Tổng quan` (`/o/dashboard`)
/// 2. `Lịch xe` (`/o/calendar`)
/// 3. `Yêu cầu` (`/o/requests`)
/// 4. `Đội xe` (`/o/fleet`)
/// 5. `Thu nhập` (`/o/earnings`)
class OwnerShellScaffold extends ConsumerWidget {
  const OwnerShellScaffold({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = ref.watch(appEnvProvider);

    return Scaffold(
      backgroundColor: DrivoOwnerTokens.surfaceMuted,
      appBar: AppBar(
        backgroundColor: DrivoOwnerTokens.surfaceWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 16,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: DrivoOwnerTokens.cardBorder,
          ),
        ),
        title: Text(
          '${env.appName} · Chủ xe',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: DrivoOwnerTokens.deepNavy,
            letterSpacing: -0.2,
          ),
        ),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              key: const Key('appbar_switch_to_renter'),
              style: TextButton.styleFrom(
                backgroundColor: DrivoOwnerTokens.iceTintBg,
                foregroundColor: DrivoOwnerTokens.deepNavy,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: const StadiumBorder(
                  side: BorderSide(color: Color(0xFF99E2EE)),
                ),
                textStyle: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () {
                ref.read(sessionProvider.notifier).switchRole(UserRole.renter);
              },
              icon: const Icon(
                Icons.swap_horiz_rounded,
                size: 16,
                color: DrivoOwnerTokens.electricTealDark,
              ),
              label: const Text('Khách thuê'),
            ),
          ),
        ],
      ),
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: DrivoOwnerTokens.surfaceWhite,
          border: Border(
            top: BorderSide(color: DrivoOwnerTokens.cardBorder, width: 1.0),
          ),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: DrivoOwnerTokens.surfaceWhite,
            surfaceTintColor: Colors.transparent,
            indicatorColor: DrivoOwnerTokens.iceTintBg,
            indicatorShape: const StadiumBorder(),
            height: 66,
            elevation: 0,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
              final selected = states.contains(WidgetState.selected);
              return IconThemeData(
                size: 22,
                color: selected
                    ? DrivoOwnerTokens.deepNavy
                    : DrivoOwnerTokens.mutedGray,
              );
            }),
            labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((
              states,
            ) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? DrivoOwnerTokens.deepNavy
                    : DrivoOwnerTokens.mutedGray,
              );
            }),
          ),
          child: NavigationBar(
            key: const Key('owner_bottom_nav_bar'),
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
                selectedIcon: Icon(Icons.dashboard_rounded),
                label: 'Tổng quan',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month_rounded),
                label: 'Lịch xe',
              ),
              NavigationDestination(
                icon: Icon(Icons.assignment_outlined),
                selectedIcon: Icon(Icons.assignment_rounded),
                label: 'Yêu cầu',
              ),
              NavigationDestination(
                icon: Icon(Icons.garage_outlined),
                selectedIcon: Icon(Icons.garage_rounded),
                label: 'Đội xe',
              ),
              NavigationDestination(
                icon: Icon(Icons.account_balance_outlined),
                selectedIcon: Icon(Icons.account_balance_rounded),
                label: 'Thu nhập',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
