import 'dart:async';

import 'package:dio/dio.dart';
import 'package:meta/meta.dart';

/// Cặp phiên truy cập (access/refresh) quản lý bởi `AuthRefreshInterceptor`.
@immutable
final class AuthSessionTokens {
  const AuthSessionTokens({
    required this.accessToken,
    required this.refreshToken,
    this.expiresAt,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime? expiresAt;
}

/// Giao diện lưu trữ phiên đăng nhập (Keystore/Keychain ở app thật, bộ nhớ tạm khi test).
abstract interface class AuthTokenStore {
  Future<String?> readAccessToken();
  Future<String?> readRefreshToken();
  Future<void> saveTokens(AuthSessionTokens tokens);
  Future<void> clearTokens();
}

/// Kho lưu trữ phiên trong bộ nhớ dùng cho sandbox & kiểm thử tự động.
final class InMemoryAuthTokenStore implements AuthTokenStore {
  InMemoryAuthTokenStore({AuthSessionTokens? initial}) : _tokens = initial;

  AuthSessionTokens? _tokens;

  @override
  Future<String?> readAccessToken() async => _tokens?.accessToken;

  @override
  Future<String?> readRefreshToken() async => _tokens?.refreshToken;

  @override
  Future<void> saveTokens(AuthSessionTokens tokens) async {
    _tokens = tokens;
  }

  @override
  Future<void> clearTokens() async {
    _tokens = null;
  }
}

/// Callback thực hiện gọi endpoint làm mới phiên ở Backend.
typedef AuthTokenRefresher = Future<AuthSessionTokens?> Function(
  String refreshToken,
);

/// Interceptor tự động gắn Bearer token và gom hàng đợi (deduplication queue)
/// khi nhiều request cùng nhận HTTP 401 để tránh gọi refresh token trùng lặp.
final class AuthRefreshInterceptor extends Interceptor {
  AuthRefreshInterceptor({
    required this.retryDio,
    required this.tokenStore,
    required this.onRefresh,
    this.onRefreshFailed,
  });

  static const String skipAuthExtraKey = 'drivo_skip_auth';
  static const String retriedExtraKey = 'drivo_auth_retried';

  final Dio retryDio;
  final AuthTokenStore tokenStore;
  final AuthTokenRefresher onRefresh;
  final VoidAsyncCallback? onRefreshFailed;

  Completer<AuthSessionTokens?>? _activeRefresh;
  int _refreshCallsCount = 0;

  /// Số lần thực sự gọi callback làm mới phiên (hữu ích cho đo đạc & kiểm thử).
  int get refreshCallsCount => _refreshCallsCount;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final skipAuth = options.extra[skipAuthExtraKey] == true;
    if (!skipAuth && !_hasAuthorizationHeader(options.headers)) {
      final accessToken = await tokenStore.readAccessToken();
      if (accessToken != null && accessToken.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $accessToken';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final requestOptions = err.requestOptions;
    final skipAuth = requestOptions.extra[skipAuthExtraKey] == true;
    final alreadyRetried = requestOptions.extra[retriedExtraKey] == true;

    if (statusCode != 401 || skipAuth || alreadyRetried) {
      handler.next(err);
      return;
    }

    final refreshed = await _refreshLocked();
    if (refreshed == null || refreshed.accessToken.isEmpty) {
      handler.next(err);
      return;
    }

    final retryHeaders = Map<String, Object?>.from(requestOptions.headers);
    retryHeaders.removeWhere((k, _) => k.toLowerCase() == 'authorization');
    retryHeaders['Authorization'] = 'Bearer ${refreshed.accessToken}';

    final retryExtra = Map<String, Object?>.from(requestOptions.extra)
      ..[retriedExtraKey] = true;

    final retryOptions = requestOptions.copyWith(
      headers: retryHeaders,
      extra: retryExtra,
    );

    try {
      final response = await retryDio.fetch<Object?>(retryOptions);
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  Future<AuthSessionTokens?> _refreshLocked() async {
    final inFlight = _activeRefresh;
    if (inFlight != null) {
      return inFlight.future;
    }

    final completer = Completer<AuthSessionTokens?>();
    _activeRefresh = completer;

    try {
      final refreshToken = await tokenStore.readRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        await tokenStore.clearTokens();
        await onRefreshFailed?.call();
        completer.complete(null);
        return null;
      }

      _refreshCallsCount++;
      final nextTokens = await onRefresh(refreshToken);
      if (nextTokens == null || nextTokens.accessToken.isEmpty) {
        await tokenStore.clearTokens();
        await onRefreshFailed?.call();
        completer.complete(null);
        return null;
      }

      await tokenStore.saveTokens(nextTokens);
      completer.complete(nextTokens);
      return nextTokens;
    } catch (_) {
      await tokenStore.clearTokens();
      await onRefreshFailed?.call();
      completer.complete(null);
      return null;
    } finally {
      _activeRefresh = null;
    }
  }

  bool _hasAuthorizationHeader(Map<String, Object?> headers) {
    return headers.keys.any((key) => key.toLowerCase() == 'authorization');
  }
}

typedef VoidAsyncCallback = Future<void> Function();
