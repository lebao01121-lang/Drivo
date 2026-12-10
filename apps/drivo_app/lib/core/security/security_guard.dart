import 'package:drivo_core/drivo_core.dart';

/// Giao diện bảo vệ runtime (Sprint 6 gắn `freerasp` + `firebase_app_check` + `drivo_secure_screen`).
abstract interface class SecurityGuard {
  Future<void> initialize(AppEnv env);
}

final class NoopSecurityGuard implements SecurityGuard {
  const NoopSecurityGuard();

  @override
  Future<void> initialize(AppEnv env) async {}
}
