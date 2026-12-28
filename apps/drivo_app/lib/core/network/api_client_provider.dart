import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../app/env/app_env.dart';

/// Lưu trữ access/refresh token an toàn bằng Keystore (Android) / Keychain (iOS),
/// tự động hạ cấp sang bộ nhớ tạm nếu đang chạy trong môi trường widget test.
final class SecureAuthTokenStore implements AuthTokenStore {
  SecureAuthTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const String _accessKey = 'drivo_auth_access_token';
  static const String _refreshKey = 'drivo_auth_refresh_token';

  final FlutterSecureStorage _storage;
  final InMemoryAuthTokenStore _fallback = InMemoryAuthTokenStore();

  @override
  Future<String?> readAccessToken() async {
    try {
      return await _storage.read(key: _accessKey) ??
          await _fallback.readAccessToken();
    } on MissingPluginException {
      return _fallback.readAccessToken();
    } on PlatformException {
      return _fallback.readAccessToken();
    }
  }

  @override
  Future<String?> readRefreshToken() async {
    try {
      return await _storage.read(key: _refreshKey) ??
          await _fallback.readRefreshToken();
    } on MissingPluginException {
      return _fallback.readRefreshToken();
    } on PlatformException {
      return _fallback.readRefreshToken();
    }
  }

  /// Đọc cặp token đã lưu trong Keystore/Keychain (trả về `null` nếu chưa có phiên hợp lệ).
  Future<AuthSessionTokens?> readTokens() async {
    final accessToken = await readAccessToken();
    if (accessToken == null || accessToken.trim().isEmpty) {
      return null;
    }
    final refreshToken = await readRefreshToken() ?? '';
    return AuthSessionTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }

  @override
  Future<void> saveTokens(AuthSessionTokens tokens) async {
    await _fallback.saveTokens(tokens);
    try {
      await _storage.write(key: _accessKey, value: tokens.accessToken);
      await _storage.write(key: _refreshKey, value: tokens.refreshToken);
    } on MissingPluginException {
      // Môi trường test không gắn channel native.
    } on PlatformException {
      // Bỏ qua lỗi Keystore trên emulator không cấu hình lockscreen.
    }
  }

  @override
  Future<void> clearTokens() async {
    await _fallback.clearTokens();
    try {
      await _storage.delete(key: _accessKey);
      await _storage.delete(key: _refreshKey);
    } on MissingPluginException {
      // Môi trường test không gắn channel native.
    } on PlatformException {
      // Bỏ qua khi không có plugin.
    }
  }
}

/// URL Backend cục bộ nạp từ `config/dev.json` (`--dart-define-from-file`).
final localApiBaseUrlProvider = Provider<String>((ref) {
  final env = ref.watch(appEnvProvider);
  if (!env.isDev) {
    return '';
  }
  return const String.fromEnvironment(
    'LOCAL_API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3001/v1',
  );
});

/// URL WebSocket cục bộ nạp từ `config/dev.json` (`--dart-define-from-file`).
final localWsUrlProvider = Provider<String>((ref) {
  final env = ref.watch(appEnvProvider);
  if (!env.isDev) {
    return '';
  }
  return const String.fromEnvironment(
    'LOCAL_WS_URL',
    defaultValue: 'ws://10.0.2.2:3001/ws',
  );
});

/// Khóa cấu hình bản đồ Vietmap đọc từ `--dart-define-from-file` (mặc định rỗng).
final mapVendorTokenProvider = Provider<String>((ref) {
  return const String.fromEnvironment('VIETMAP_API_KEY');
});

/// Cấu hình API gốc đọc từ `appEnvProvider` (đồng bộ với `DrivoApiClient`).
final apiConfigProvider = Provider<DrivoApiConfig>((ref) {
  final env = ref.watch(appEnvProvider);
  final localUrl = ref.watch(localApiBaseUrlProvider);
  final effectiveBaseUrl = env.isDev && localUrl.isNotEmpty
      ? localUrl
      : env.apiBaseUrl;
  return DrivoApiConfig(
    baseUrl: effectiveBaseUrl,
    localBaseUrl: localUrl,
    connectTimeout: const Duration(seconds: 4),
    receiveTimeout: const Duration(seconds: 8),
    enableRedactedLogging: env.isDev,
  );
});

final authTokenStoreProvider = Provider<AuthTokenStore>(
  (ref) => SecureAuthTokenStore(),
);

/// Hook cấu hình SPKI Pinning hợp nhất cho cả Dio REST (`api*.drivo.vn`)
/// và WebSocket (`ws*.drivo.vn`), hỗ trợ pin chính + dự phòng và xoay vòng khẩn cấp qua Remote Config.
final spkiPinningConfiguratorProvider = Provider<SpkiPinningConfigurator>((
  ref,
) {
  final env = ref.watch(appEnvProvider);
  const prodPrimaryOverride = String.fromEnvironment(
    'DRIVO_PROD_SPKI_PRIMARY_SHA256',
  );
  const prodBackupOverride = String.fromEnvironment(
    'DRIVO_PROD_SPKI_BACKUP_SHA256',
  );
  const stgPrimaryOverride = String.fromEnvironment(
    'DRIVO_STG_SPKI_PRIMARY_SHA256',
  );
  const stgBackupOverride = String.fromEnvironment(
    'DRIVO_STG_SPKI_BACKUP_SHA256',
  );

  final prodPinSet = SpkiPinSet(
    primaryPinSha256: prodPrimaryOverride.isNotEmpty
        ? prodPrimaryOverride
        : 'DRIVO_PROD_PRIMARY_SPKI_SHA256_PLACEHOLDER=',
    backupPinsSha256: <String>[
      if (prodBackupOverride.isNotEmpty)
        prodBackupOverride
      else
        'DRIVO_PROD_BACKUP_SPKI_SHA256_PLACEHOLDER=',
    ],
    version: 'phase4-bootstrap-prod',
  );
  final stgPinSet = SpkiPinSet(
    primaryPinSha256: stgPrimaryOverride.isNotEmpty
        ? stgPrimaryOverride
        : 'DRIVO_STG_PRIMARY_SPKI_SHA256_PLACEHOLDER=',
    backupPinsSha256: <String>[
      if (stgBackupOverride.isNotEmpty)
        stgBackupOverride
      else
        'DRIVO_STG_BACKUP_SPKI_SHA256_PLACEHOLDER=',
    ],
    version: 'phase4-bootstrap-stg',
  );

  return SpkiPinningConfigurator(
    initialPinsByHost: <String, SpkiPinSet>{
      'api.drivo.vn': prodPinSet,
      'ws.drivo.vn': prodPinSet,
      'api-stg.drivo.vn': stgPinSet,
      'ws-stg.drivo.vn': stgPinSet,
    },
    enforceStrict: !env.isDev,
  );
});

/// HTTP Client chính toàn ứng dụng gắn đủ interceptors chuẩn Drivo.
final drivoApiClientProvider = Provider<DrivoApiClient>((ref) {
  final config = ref.watch(apiConfigProvider);
  final tokenStore = ref.watch(authTokenStoreProvider);
  final pinning = ref.watch(spkiPinningConfiguratorProvider);
  return DrivoApiClient(
    config: config,
    tokenStore: tokenStore,
    spkiPinningConfigurator: pinning,
  );
});
