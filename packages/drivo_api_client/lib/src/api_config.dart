import 'package:drivo_core/drivo_core.dart';

/// Cấu hình kết nối REST API tới Backend Drivo.
final class DrivoApiConfig {
  const DrivoApiConfig({
    required this.baseUrl,
    this.localBaseUrl = '',
    this.connectTimeout = const Duration(seconds: 15),
    this.receiveTimeout = const Duration(seconds: 20),
    this.sendTimeout = const Duration(seconds: 20),
    this.enableRedactedLogging,
  });

  factory DrivoApiConfig.fromEnv(AppEnv env, {String localBaseUrl = ''}) =>
      DrivoApiConfig(
        baseUrl: env.apiBaseUrl,
        localBaseUrl: localBaseUrl,
        enableRedactedLogging: env.isDev,
      );

  final String baseUrl;
  final String localBaseUrl;
  final Duration connectTimeout;
  final Duration receiveTimeout;
  final Duration sendTimeout;
  final bool? enableRedactedLogging;

  /// Tên header bắt buộc cho mọi lệnh tạo đơn / thanh toán để chống lặp giao dịch.
  static const String idempotencyKeyHeader = 'Idempotency-Key';
}
