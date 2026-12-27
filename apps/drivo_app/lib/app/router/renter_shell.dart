import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/domain/session_state.dart';
import '../env/app_env.dart';

/// Shell điều hướng Material 3 gồm 5 tab riêng cho vai trò **Khách thuê** (`/r/*`):
/// 1. `Trang chủ` (`/r/explore`)
/// 2. `Bản đồ` (`/r/map`)
/// 3. `Chuyến đi` (`/r/trips`)
/// 4. `Ưu đãi` (`/r/growth`)
/// 5. `Cá nhân` (`/r/account` — bảo toàn nút chuyển vai trò kép sang Chủ xe `/o/dashboard`).
class RenterShellScaffold extends ConsumerWidget {
  const RenterShellScaffold({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  bool get _showsShellAppBar =>
      navigationShell.currentIndex == 2 || navigationShell.currentIndex == 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = ref.watch(appEnvProvider);

    return Scaffold(
      backgroundColor: DrivoHomeTokens.surfaceWhite,
      appBar: _showsShellAppBar
          ? AppBar(
              backgroundColor: DrivoCheckoutTokens.surfaceWhite,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              titleSpacing: 16,
              bottom: const PreferredSize(
                preferredSize: Size.fromHeight(1),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: DrivoCheckoutTokens.cardBorder,
                ),
              ),
              title: Text(
                '${env.appName} · Khách thuê',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: DrivoCheckoutTokens.deepNavy,
                  letterSpacing: -0.2,
                ),
              ),
              actions: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: TextButton.icon(
                    key: const Key('appbar_switch_to_owner'),
                    style: TextButton.styleFrom(
                      backgroundColor: DrivoCheckoutTokens.iceTintBg,
                      foregroundColor: DrivoCheckoutTokens.deepNavy,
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
                      final session = ref.read(sessionProvider);
                      if (session.canAccessOwnerShell) {
                        ref
                            .read(sessionProvider.notifier)
                            .switchRole(UserRole.owner);
                        return;
                      }
                      if (session.ownerStatus == OwnerStatus.pendingReview ||
                          session.ownerStatus == OwnerStatus.suspended) {
                        context.push('/role/owner-pending');
                      } else {
                        context.push('/role/become-owner');
                      }
                    },
                    icon: const Icon(
                      Icons.swap_horiz_rounded,
                      size: 16,
                      color: DrivoCheckoutTokens.electricTealDark,
                    ),
                    label: const Text('Chủ xe'),
                  ),
                ),
              ],
            )
          : null,
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: DrivoHomeTokens.surfaceWhite,
          border: Border(
            top: BorderSide(color: DrivoHomeTokens.cardBorder, width: 1.0),
          ),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: DrivoHomeTokens.surfaceWhite,
            surfaceTintColor: Colors.transparent,
            indicatorColor: DrivoHomeTokens.navIndicatorIce,
            indicatorShape: const StadiumBorder(),
            height: 66,
            elevation: 0,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
              final selected = states.contains(WidgetState.selected);
              return IconThemeData(
                size: 22,
                color: selected
                    ? DrivoHomeTokens.deepNavy
                    : DrivoHomeTokens.mutedGray,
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
                    ? DrivoHomeTokens.deepNavy
                    : DrivoHomeTokens.mutedGray,
              );
            }),
          ),
          child: NavigationBar(
            key: const Key('renter_bottom_nav_bar'),
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: (index) {
              navigationShell.goBranch(
                index,
                initialLocation: index == navigationShell.currentIndex,
              );
            },
            destinations: const <NavigationDestination>[
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Trang chủ',
              ),
              NavigationDestination(
                icon: Icon(Icons.location_on_outlined),
                selectedIcon: Icon(Icons.location_on_rounded),
                label: 'Bản đồ',
              ),
              NavigationDestination(
                icon: Icon(Icons.directions_car_outlined),
                selectedIcon: Icon(Icons.directions_car_rounded),
                label: 'Chuyến đi',
              ),
              NavigationDestination(
                icon: Icon(Icons.card_giftcard_outlined),
                selectedIcon: Icon(Icons.card_giftcard_rounded),
                label: 'Ưu đãi',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Cá nhân',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
