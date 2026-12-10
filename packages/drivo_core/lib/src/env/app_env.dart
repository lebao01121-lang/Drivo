/// Môi trường chạy ứng dụng được nạp từ `--dart-define-from-file`.
enum AppEnvironment {
  dev,
  staging,
  prod;

  static AppEnvironment parse(String raw) {
    return switch (raw.trim().toLowerCase()) {
      'prod' || 'production' => AppEnvironment.prod,
      'staging' || 'stg' => AppEnvironment.staging,
      _ => AppEnvironment.dev,
    };
  }
}

/// Cấu hình công khai của ứng dụng (TUYỆT ĐỐI KHÔNG chứa bí mật).
final class AppEnv {
  const AppEnv({
    required this.environment,
    required this.appName,
    required this.apiBaseUrl,
    required this.wsUrl,
    required this.mapStyleUrl,
    required this.supportHotline,
    required this.enableDebugBanner,
  });

  /// Đọc cấu hình biên dịch từ `--dart-define-from-file=config/<env>.json`.
  factory AppEnv.fromCompileTime() {
    const rawEnv = String.fromEnvironment('ENV', defaultValue: 'dev');
    return AppEnv(
      environment: AppEnvironment.parse(rawEnv),
      appName: const String.fromEnvironment(
        'APP_NAME',
        defaultValue: 'Drivo DEV',
      ),
      apiBaseUrl: const String.fromEnvironment(
        'API_BASE_URL',
        defaultValue: 'https://api-dev.drivo.vn/v1',
      ),
      wsUrl: const String.fromEnvironment(
        'WS_URL',
        defaultValue: 'wss://ws-dev.drivo.vn/v1',
      ),
      mapStyleUrl: const String.fromEnvironment(
        'MAP_STYLE_URL',
        defaultValue: 'https://maps-dev.drivo.vn/style.json',
      ),
      supportHotline: const String.fromEnvironment(
        'SUPPORT_HOTLINE',
        defaultValue: '1900-0000-00',
      ),
      enableDebugBanner: const bool.fromEnvironment(
        'ENABLE_DEBUG_BANNER',
        defaultValue: true,
      ),
    );
  }

  final AppEnvironment environment;
  final String appName;
  final String apiBaseUrl;
  final String wsUrl;
  final String mapStyleUrl;
  final String supportHotline;
  final bool enableDebugBanner;

  bool get isDev => environment == AppEnvironment.dev;
  bool get isStaging => environment == AppEnvironment.staging;
  bool get isProd => environment == AppEnvironment.prod;
}
