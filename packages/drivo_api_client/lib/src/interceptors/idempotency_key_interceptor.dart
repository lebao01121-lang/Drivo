import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../api_config.dart';

/// Interceptor tự động gắn header `Idempotency-Key` (UUID v4) cho mọi lệnh
/// thay đổi trạng thái hoặc giao dịch tài chính (`POST`, `PUT`, `PATCH`, `DELETE`)
/// nếu caller chưa truyền thủ công.
final class IdempotencyKeyInterceptor extends Interceptor {
  IdempotencyKeyInterceptor({String Function()? keyGenerator})
    : _keyGenerator = keyGenerator ?? _defaultUuid.v4;

  static const Uuid _defaultUuid = Uuid();

  static const Set<String> _mutatingMethods = <String>{
    'POST',
    'PUT',
    'PATCH',
    'DELETE',
  };

  final String Function() _keyGenerator;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final method = options.method.trim().toUpperCase();
    if (_mutatingMethods.contains(method) &&
        !_hasIdempotencyKey(options.headers)) {
      options.headers[DrivoApiConfig.idempotencyKeyHeader] = _keyGenerator();
    }
    handler.next(options);
  }

  bool _hasIdempotencyKey(Map<String, Object?> headers) {
    final target = DrivoApiConfig.idempotencyKeyHeader.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == target) {
        final value = entry.value;
        if (value is String && value.trim().isNotEmpty) {
          return true;
        }
      }
    }
    return false;
  }
}
