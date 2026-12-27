import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/domain/session_state.dart';
import 'env/app_env.dart';
import 'router/app_router.dart';

/// Root widget của Drivo, tự động đổi màu nhấn theo vai trò Khách thuê / Chủ xe
/// và hỗ trợ chuyển đổi đa ngôn ngữ `vi` (mặc định) / `en`.
class DrivoApp extends ConsumerWidget {
  const DrivoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = ref.watch(appEnvProvider);
    final router = ref.watch(appRouterProvider);
    final activeRole = ref.watch(
      sessionProvider.select((state) => state.activeRole),
    );
    final locale = ref.watch(sessionProvider.select((state) => state.locale));
    final uiRole = activeRole == UserRole.owner
        ? DrivoUiRole.owner
        : DrivoUiRole.renter;

    return MaterialApp.router(
      title: env.appName,
      debugShowCheckedModeBanner: env.enableDebugBanner,
      theme: DrivoTheme.forRole(uiRole),
      darkTheme: DrivoTheme.forRole(uiRole, brightness: Brightness.dark),
      locale: locale,
      supportedLocales: DrivoLocales.supported,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        DrivoL10n.delegate,
        DrivoAppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      routerConfig: router,
    );
  }
}
