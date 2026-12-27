import 'dart:async';
import 'dart:io';

import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../app/env/app_env.dart';
import '../network/api_client_provider.dart';

/// Hàm mở `dart:io` `WebSocket` (mặc định gọi `WebSocket.connect`, có thể tiêm giả lập khi kiểm thử).
typedef PinnedWebSocketOpener = Future<WebSocket> Function(
  String url, {
  Iterable<String>? protocols,
  Map<String, dynamic>? headers,
  HttpClient? customClient,
});

/// Lỗi bảo mật kết nối WebSocket (chặn `ws://` không mã hóa trên staging/prod hoặc sai SPKI pin).
@immutable
final class SpkiPinnedWebSocketException implements Exception {
  const SpkiPinnedWebSocketException({
    required this.code,
    required this.message,
    this.host,
  });

  final String code;
  final String message;
  final String? host;

  @override
  String toString() =>
      'SpkiPinnedWebSocketException($code${host != null ? ' [$host]' : ''}): $message';
}

/// Kết nối WebSocket realtime (`wss://ws.drivo.vn` / `wss://ws-stg.drivo.vn`) bắt buộc
/// xác thực chứng chỉ SPKI SHA-256 (pin chính + pin dự phòng) qua `dart:io` `HttpClient`
/// và tự động kế thừa mọi bản xoay vòng pin khẩn cấp từ `FeatureFlagsController` / Remote Config.
final class SpkiPinnedWebSocketConnector {
  SpkiPinnedWebSocketConnector({
    required this.pinningConfigurator,
    required this.enforceStrictTls,
    this.connectTimeout = const Duration(seconds: 10),
    this.httpClientFactory,
    this.webSocketOpener,
  });

  final SpkiPinningConfigurator pinningConfigurator;
  final bool enforceStrictTls;
  final Duration connectTimeout;
  final HttpClient Function()? httpClientFactory;
  final PinnedWebSocketOpener? webSocketOpener;

  /// Kiểm tra chính sách vận chuyển & cấu hình pin trước khi mở socket.
  /// - Trên `staging` & `prod` (`enforceStrictTls == true`): chặn cứng `ws://` (không TLS)
  ///   và chặn mọi host chưa có bộ pin SPKI (trừ `bypassHosts` cục bộ).
  void validateEndpointPolicy(Uri uri) {
    final host = uri.host.trim().toLowerCase();
    if (host.isEmpty) {
      throw const SpkiPinnedWebSocketException(
        code: 'INVALID_WS_URI',
        message: 'URI WebSocket không hợp lệ (thiếu host).',
      );
    }

    if (pinningConfigurator.isBypassHost(host)) {
      return;
    }

    final scheme = uri.scheme.trim().toLowerCase();
    if (enforceStrictTls && scheme != 'wss') {
      throw SpkiPinnedWebSocketException(
        code: 'INSECURE_WS_SCHEME_BLOCKED',
        host: host,
        message: 'Bắt buộc dùng wss:// (TLS + SPKI Pinning) trên môi trường staging/prod.',
      );
    }

    if (enforceStrictTls) {
      final pinSet = pinningConfigurator.resolvePinSet(host);
      if (pinSet == null || pinSet.allPins.isEmpty) {
        throw SpkiPinnedWebSocketException(
          code: 'MISSING_HOST_PIN',
          host: host,
          message:
              'Không có bộ mã băm SPKI SHA-256 hợp lệ cho WebSocket host $host.',
        );
      }
    }
  }

  /// Tạo `dart:io` `HttpClient` đã gắn `badCertificateCallback` đối chiếu trực tiếp
  /// với `SpkiPinningConfigurator` (dùng `SecurityContext(withTrustedRoots: false)`
  /// trên host cần pin nghiêm ngặt để mọi chứng chỉ TLS đều phải qua kiểm tra SPKI).
  HttpClient buildPinnedHttpClient({String? expectedHost}) {
    final bypass =
        expectedHost != null && pinningConfigurator.isBypassHost(expectedHost);
    return pinningConfigurator.createPinnedHttpClient(
      httpClientFactory: httpClientFactory,
      connectionTimeout: connectTimeout,
      requireStrictUntrustedRoot: enforceStrictTls && !bypass,
    );
  }

  /// Đánh giá chứng chỉ X.509 của WebSocket server theo tập pin hiện hành (kể cả sau xoay vòng Remote Config).
  bool validateServerCertificate(X509Certificate? cert, String host, int port) {
    return pinningConfigurator.validateCertificate(cert, host, port);
  }

  /// Xác thực mã băm SHA-256 SPKI ứng viên cho WebSocket host.
  bool verifyPinForHost(String host, String candidateSpkiSha256Base64) {
    return pinningConfigurator.verifyPin(host, candidateSpkiSha256Base64);
  }

  /// Mở kênh `IOWebSocketChannel` đã gắn SPKI Pinning qua `dart:io` `HttpClient`.
  Future<WebSocketChannel> connect(
    Uri uri, {
    Iterable<String>? protocols,
    Map<String, dynamic>? headers,
    Duration? pingInterval,
  }) async {
    validateEndpointPolicy(uri);
    final client = buildPinnedHttpClient(expectedHost: uri.host);
    try {
      final opener = webSocketOpener ?? _defaultWebSocketOpener;
      // Quyền sở hữu & đóng WebSocket được bàn giao trực tiếp cho IOWebSocketChannel.
      // ignore: close_sinks
      final socket = await opener(
        uri.toString(),
        protocols: protocols,
        headers: headers,
        customClient: client,
      );
      if (pingInterval != null) {
        socket.pingInterval = pingInterval;
      }
      return IOWebSocketChannel(socket);
    } on HandshakeException catch (error) {
      client.close(force: true);
      throw SpkiPinnedWebSocketException(
        code: 'SPKI_PIN_VALIDATION_FAILED',
        host: uri.host,
        message: 'Từ chối kết nối WebSocket do không khớp SPKI Pin: $error',
      );
    } catch (_) {
      client.close(force: true);
      rethrow;
    }
  }

  static Future<WebSocket> _defaultWebSocketOpener(
    String url, {
    Iterable<String>? protocols,
    Map<String, dynamic>? headers,
    HttpClient? customClient,
  }) {
    return WebSocket.connect(
      url,
      protocols: protocols,
      headers: headers,
      customClient: customClient,
    );
  }
}

/// Provider kết nối WebSocket SPKI Pinning dùng chung bảng pin & xoay vòng Remote Config với Dio REST.
final spkiPinnedWebSocketConnectorProvider =
    Provider<SpkiPinnedWebSocketConnector>((ref) {
      final env = ref.watch(appEnvProvider);
      final pinning = ref.watch(spkiPinningConfiguratorProvider);
      return SpkiPinnedWebSocketConnector(
        pinningConfigurator: pinning,
        enforceStrictTls: !env.isDev,
      );
    });
