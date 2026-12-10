import 'dart:async';

import 'package:drivo_analytics/drivo_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/env/app_env.dart';
import 'core/security/security_guard.dart';

/// Điểm khởi chạy tập trung cho mọi flavor (`dev`, `staging`, `prod`).
Future<void> bootstrap({AppEnv? envOverride}) async {
  WidgetsFlutterBinding.ensureInitialized();

  final env = envOverride ?? AppEnv.fromCompileTime();
  const analytics = NoopAnalyticsTracker();
  const securityGuard = NoopSecurityGuard();

  await securityGuard.initialize(env);

  FlutterError.onError = (details) {
    analytics.recordError(
      details.exception,
      details.stack ?? StackTrace.current,
      reason: 'FlutterError',
    );
    if (kDebugMode) {
      FlutterError.presentError(details);
    }
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    analytics.recordError(error, stack, reason: 'PlatformDispatcher');
    return true;
  };

  runApp(
    ProviderScope(
      overrides: [
        appEnvProvider.overrideWithValue(env),
        analyticsTrackerProvider.overrideWithValue(analytics),
      ],
      child: const DrivoApp(),
    ),
  );
}
