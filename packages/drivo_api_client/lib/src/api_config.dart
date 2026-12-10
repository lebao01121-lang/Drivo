import 'package:drivo_core/drivo_core.dart';

/// Cấu hình kết nối REST API tới Backend Drivo.
final class DrivoApiConfig {
  const DrivoApiConfig({
    required this.baseUrl,
    this.connectTimeout = const Duration(seconds: 15),
    this.receiveTimeout = const Duration(seconds: 20),
  });

  factory DrivoApiConfig.fromEnv(AppEnv env) =>
      DrivoApiConfig(baseUrl: env.apiBaseUrl);

  final String baseUrl;
  final Duration connectTimeout;
  final Duration receiveTimeout;

  /// Tên header bắt buộc cho mọi lệnh tạo đơn / thanh toán để chống lặp giao dịch.
  static const String idempotencyKeyHeader = 'Idempotency-Key';
}
