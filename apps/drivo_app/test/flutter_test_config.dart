import 'dart:async';

import 'package:alchemist/alchemist.dart';

/// Cấu hình Alchemist cho toàn bộ bộ Golden Test của `apps/drivo_app`:
/// bật CI goldens đa nền tảng (chạy nhất quán giữa Windows dev và Ubuntu CI).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  return AlchemistConfig.runWithConfig(
    config: const AlchemistConfig(
      platformGoldensConfig: PlatformGoldensConfig(enabled: false),
      ciGoldensConfig: CiGoldensConfig(enabled: true),
    ),
    run: testMain,
  );
}
