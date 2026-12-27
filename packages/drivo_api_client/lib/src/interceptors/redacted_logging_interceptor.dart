import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import 'package:drivo_analytics/drivo_analytics.dart';

/// Interceptor ghi log mạng luôn đi qua `PiiRedactor` của `drivo_analytics`
/// và tự động tắt hoàn toàn ở bản phát hành release (`dart.vm.product`).
final class RedactedLoggingInterceptor extends Interceptor {
  RedactedLoggingInterceptor({bool? enabled, this.logSink})
    : enabled = enabled ?? !const bool.fromEnvironment('dart.vm.product');

  final bool enabled;
  final void Function(String message)? logSink;

  static const Set<String> _redactedHeaders = <String>{
    'authorization',
    'cookie',
    'set-cookie',
    'x-signature',
    'x-drivo-signature',
    'x-hub-signature-256',
    'x-psp-signature',
  };

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (enabled) {
      final safeHeaders = sanitizeHeaders(options.headers);
      final safeQuery = sanitizeValue(options.queryParameters);
      final safeBody = sanitizeValue(options.data);
      final safeUri = PiiRedactor.sanitizeText(options.uri.toString());
      _emit(
        '[HTTP ->] ${options.method} $safeUri | '
        'headers=$safeHeaders | query=$safeQuery | body=$safeBody',
      );
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response<Object?> response,
    ResponseInterceptorHandler handler,
  ) {
    if (enabled) {
      final safeUri = PiiRedactor.sanitizeText(
        response.requestOptions.uri.toString(),
      );
      final safeData = sanitizeValue(response.data);
      _emit('[HTTP <-] ${response.statusCode} $safeUri | body=$safeData');
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (enabled) {
      final safeUri = PiiRedactor.sanitizeText(
        err.requestOptions.uri.toString(),
      );
      final safeMessage = PiiRedactor.sanitizeText(err.message ?? '');
      final safeData = sanitizeValue(err.response?.data);
      _emit(
        '[HTTP !!] ${err.response?.statusCode ?? 'ERR'} $safeUri | '
        'message=$safeMessage | body=$safeData',
      );
    }
    handler.next(err);
  }

  /// Che các header xác thực/chữ ký và mọi giá trị nhạy cảm trong header.
  static Map<String, Object?> sanitizeHeaders(Map<String, Object?> headers) {
    final result = <String, Object?>{};
    for (final entry in headers.entries) {
      final lower = entry.key.toLowerCase();
      if (_redactedHeaders.contains(lower)) {
        result[entry.key] = '[REDACTED]';
      } else {
        result[entry.key] = sanitizeValue(entry.value);
      }
    }
    return result;
  }

  /// Đệ quy che toàn bộ PII (CCCD, SĐT, email, biển số, token, TK ngân hàng) trong payload.
  static Object? sanitizeValue(Object? value) {
    if (value == null) {
      return null;
    }
    if (value is String) {
      return PiiRedactor.sanitizeText(value);
    }
    if (value is Map) {
      final normalized = <String, Object?>{};
      for (final entry in value.entries) {
        final key = entry.key.toString();
        normalized[key] = entry.value;
      }
      final shallowRedacted = PiiRedactor.sanitizeMap(normalized);
      final deep = <String, Object?>{};
      for (final entry in shallowRedacted.entries) {
        if (entry.value == '[REDACTED]') {
          deep[entry.key] = '[REDACTED]';
        } else {
          deep[entry.key] = sanitizeValue(entry.value);
        }
      }
      return deep;
    }
    if (value is List) {
      return value.map<Object?>(sanitizeValue).toList(growable: false);
    }
    return value;
  }

  void _emit(String line) {
    final sink = logSink;
    if (sink != null) {
      sink(line);
      return;
    }
    if (const bool.fromEnvironment('dart.vm.product')) {
      return;
    }
    developer.log(line, name: 'DrivoApiClient');
  }
}
