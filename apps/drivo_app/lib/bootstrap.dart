import 'dart:async';

import 'package:background_downloader/background_downloader.dart';
import 'package:drivo_analytics/drivo_analytics.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/env/app_env.dart';
import 'core/config/feature_flags_provider.dart';
import 'core/config/system_config_provider.dart';
import 'core/network/api_client_provider.dart';
import 'core/security/security_guard.dart';
import 'core/startup/startup_optimizer.dart';
import 'features/dev_poc_lab/poc2_map/map_adapter.dart';
import 'shared/domain/session_state.dart';

/// Điểm khởi chạy tập trung cho mọi flavor (`dev`, `staging`, `prod`).
///
/// Tối ưu KPI Cold Start `< 2.5s` (Phase 4):
/// - Trước `runApp()` chỉ khởi tạo tối thiểu: binding, tắt hoàn toàn debug console khi `kReleaseMode`,
///   gắn `RedactingAnalyticsTracker` (100% qua `PiiRedactor`), tạo `ProviderContainer`.
/// - Toàn bộ tác vụ nặng (khởi tạo bảo mật runtime `freerasp`, đồng bộ `SystemConfig`,
///   Remote Config Feature Flags & SPKI Pin Rotation, xả hàng đợi Crashlytics, làm ấm `MapAdapter`,
///   nối lại hàng đợi `background_downloader`) được trì hoãn sang `addPostFrameCallback`.
Future<void> bootstrap({AppEnv? envOverride}) async {
  final startupOptimizer = StartupOptimizer()..markBootstrapStarted();
  WidgetsFlutterBinding.ensureInitialized();

  // Tắt hoàn toàn console log trong bản phát hành release (tuân thủ Luật BVDLCN 91/2025).
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }

  final env = envOverride ?? AppEnv.fromCompileTime();
  final analytics = RedactingAnalyticsTracker(isReleaseMode: kReleaseMode);
  final securityGuard = RuntimeSecurityGuard(
    initialEnvironment: env.environment,
  );

  FlutterError.onError = (details) {
    analytics.recordError(
      details.exception,
      details.stack ?? StackTrace.current,
      reason: 'FlutterError',
    );
    if (kDebugMode && !kReleaseMode) {
      FlutterError.presentError(details);
    }
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    analytics.recordError(error, stack, reason: 'PlatformDispatcher');
    return true;
  };

  SecureAuthTokenStore? realAppTokenStore;
  AuthSessionTokens? persistedTokens;
  if (envOverride == null) {
    final tokenStore = SecureAuthTokenStore();
    realAppTokenStore = tokenStore;
    try {
      persistedTokens = await tokenStore.readTokens().timeout(
        const Duration(milliseconds: 350),
        onTimeout: () => null,
      );
    } on MissingPluginException {
      persistedTokens = null;
    } on PlatformException {
      persistedTokens = null;
    } on Object {
      persistedTokens = null;
    }
  }

  final hasPersistedAccessToken =
      persistedTokens != null && persistedTokens.accessToken.trim().isNotEmpty;

  final container = ProviderContainer(
    overrides: [
      appEnvProvider.overrideWithValue(env),
      analyticsTrackerProvider.overrideWithValue(analytics),
      securityGuardProvider.overrideWithValue(securityGuard),
      startupOptimizerProvider.overrideWithValue(startupOptimizer),
      if (realAppTokenStore != null) ...[
        authTokenStoreProvider.overrideWithValue(realAppTokenStore),
        if (!hasPersistedAccessToken)
          initialSessionStateProvider.overrideWithValue(
            SessionState.unauthenticated(),
          ),
      ],
    ],
  );

  startupOptimizer.scheduleNamedAfterFirstFrame(
    <DeferredStartupTask>[
      DeferredStartupTask(
        name: 'runtime_security_init',
        run: () => securityGuard.initialize(env),
      ),
      DeferredStartupTask(
        name: 'remote_config_flags_and_spki_sync',
        run: () =>
            container.read(featureFlagsProvider.notifier).syncFromRemote(),
      ),
      DeferredStartupTask(
        name: 'system_config_sync',
        run: () =>
            container.read(systemConfigProvider.notifier).refreshFromBackend(),
      ),
      DeferredStartupTask(
        name: 'crashlytics_analytics_flush',
        run: () async {
          await analytics.flushPendingReports();
        },
      ),
      DeferredStartupTask(
        name: 'map_adapter_warmup',
        run: () async {
          // Làm ấm cấu hình MapAdapter mà không chặn luồng vẽ khung hình đầu tiên.
          final mapToken = container.read(mapVendorTokenProvider);
          final adapter = VietmapSpatialClusterEngine(
            styleUrl: env.mapStyleUrl,
            vendorToken: mapToken,
          );
          adapter.clusterForViewport(
            vehicles: const <MapVehiclePin>[],
            viewport: MapCameraViewport.hcmcDefault(),
          );
        },
      ),
      DeferredStartupTask(
        name: 'background_downloader_resume',
        run: () async {
          try {
            await FileDownloader().resumeFromBackground();
          } on MissingPluginException {
            // Môi trường unit/widget test.
          } on PlatformException {
            // Bỏ qua an toàn khi nền tảng chưa đăng ký background service.
          } catch (_) {
            // Giữ ổn định khởi động nếu chưa có hàng đợi nền.
          }
        },
      ),
    ],
    onTelemetryReady: (snapshot) {
      analytics.trackEvent(
        'app_cold_start_metrics',
        parameters: snapshot.toTelemetryMap(),
      );
    },
  );

  runApp(
    UncontrolledProviderScope(container: container, child: const DrivoApp()),
  );
}
