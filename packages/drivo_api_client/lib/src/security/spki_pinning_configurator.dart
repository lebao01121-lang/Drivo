import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/io.dart';
import 'package:meta/meta.dart';

/// Tập mã băm SHA-256 SPKI (pin chính + danh sách pin dự phòng để xoay vòng không gián đoạn).
@immutable
final class SpkiPinSet {
  const SpkiPinSet({
    required this.primaryPinSha256,
    this.backupPinsSha256 = const <String>[],
    this.version = 'v1',
    this.rotatedAt,
  });

  final String primaryPinSha256;
  final List<String> backupPinsSha256;
  final String version;
  final DateTime? rotatedAt;

  Set<String> get allPins => <String>{
    primaryPinSha256.trim(),
    ...backupPinsSha256.map((pin) => pin.trim()),
  }..removeWhere((pin) => pin.isEmpty);

  bool matches(String candidatePin) => allPins.contains(candidatePin.trim());
}

/// Callback trả về cấu hình pin mới nhất từ Remote Config theo từng host.
typedef SpkiRemoteConfigProvider = SpkiPinSet? Function(String host);

/// Hàm trích xuất SHA-256 SPKI base64 từ chứng chỉ `X509Certificate`.
/// Có thể tiêm implementation native ASN.1 SPKI extractor hoặc mock trong kiểm thử.
typedef CertificatePinExtractor = String Function(X509Certificate cert);

/// Callback ghi nhận sự kiện xoay vòng pin hoặc cảnh báo pin mismatch.
typedef SpkiPinEventCallback = void Function(
  String host,
  bool matched,
  String pinVersion,
);

/// Callback thông báo mỗi khi Remote Config đẩy bản xoay vòng pin SPKI mới.
typedef SpkiRotationListener = void Function(Map<String, SpkiPinSet> rotated);

/// Bộ cấu hình SPKI Pinning hợp nhất cho cả Dio REST (`IOHttpClientAdapter`)
/// và WebSocket (`dart:io` `HttpClient`), hỗ trợ pin chính + pin dự phòng
/// và xoay vòng khẩn cấp qua Remote Config mà không cần phát hành lại app.
final class SpkiPinningConfigurator {
  SpkiPinningConfigurator({
    Map<String, SpkiPinSet>? initialPinsByHost,
    this.remoteConfigProvider,
    this.certificatePinExtractor,
    this.onPinEvaluated,
    this.bypassHosts = const <String>{'localhost', '127.0.0.1', '10.0.2.2'},
    this.enforceStrict = true,
  }) : _pinsByHost = <String, SpkiPinSet>{
         for (final entry
             in (initialPinsByHost ?? const <String, SpkiPinSet>{}).entries)
           entry.key.trim().toLowerCase(): entry.value,
       };

  final Map<String, SpkiPinSet> _pinsByHost;
  final List<SpkiRotationListener> _rotationListeners =
      <SpkiRotationListener>[];
  final SpkiRemoteConfigProvider? remoteConfigProvider;
  final CertificatePinExtractor? certificatePinExtractor;
  final SpkiPinEventCallback? onPinEvaluated;
  final Set<String> bypassHosts;
  final bool enforceStrict;

  int _rotationCount = 0;
  DateTime? _lastRotatedAt;

  Set<String> get pinnedHosts => Set<String>.unmodifiable(_pinsByHost.keys);
  int get rotationCount => _rotationCount;
  DateTime? get lastRotatedAt => _lastRotatedAt;

  bool isBypassHost(String host) =>
      bypassHosts.contains(host.trim().toLowerCase());

  void addRotationListener(SpkiRotationListener listener) {
    if (!_rotationListeners.contains(listener)) {
      _rotationListeners.add(listener);
    }
  }

  void removeRotationListener(SpkiRotationListener listener) {
    _rotationListeners.remove(listener);
  }

  /// Cập nhật/xoay vòng pin cho một host cụ thể khi Remote Config đẩy cấu hình mới.
  void rotatePinsForHost(String host, SpkiPinSet nextPins) {
    final normalized = host.trim().toLowerCase();
    _pinsByHost[normalized] = nextPins;
    _rotationCount++;
    _lastRotatedAt = nextPins.rotatedAt ?? DateTime.now().toUtc();
    _notifyRotation(<String, SpkiPinSet>{normalized: nextPins});
  }

  /// Xoay vòng hàng loạt pin theo map nhận từ Remote Config.
  void applyRemoteConfigRotation(Map<String, SpkiPinSet> rotatedPins) {
    if (rotatedPins.isEmpty) {
      return;
    }
    final normalizedMap = <String, SpkiPinSet>{};
    DateTime? newestRotatedAt;
    for (final entry in rotatedPins.entries) {
      final key = entry.key.trim().toLowerCase();
      _pinsByHost[key] = entry.value;
      normalizedMap[key] = entry.value;
      final candidateAt = entry.value.rotatedAt;
      if (candidateAt != null &&
          (newestRotatedAt == null || candidateAt.isAfter(newestRotatedAt))) {
        newestRotatedAt = candidateAt;
      }
    }
    _rotationCount++;
    _lastRotatedAt = newestRotatedAt ?? DateTime.now().toUtc();
    _notifyRotation(normalizedMap);
  }

  void _notifyRotation(Map<String, SpkiPinSet> rotated) {
    if (_rotationListeners.isEmpty) {
      return;
    }
    final immutable = Map<String, SpkiPinSet>.unmodifiable(rotated);
    for (final listener in List<SpkiRotationListener>.of(_rotationListeners)) {
      listener(immutable);
    }
  }

  /// Lấy tập pin hiệu lực cho host (ưu tiên Remote Config provider, fallback bảng nội bộ).
  SpkiPinSet? resolvePinSet(String host) {
    final normalized = host.trim().toLowerCase();
    final remote = remoteConfigProvider?.call(normalized);
    if (remote != null) {
      return remote;
    }
    return _pinsByHost[normalized] ?? _pinsByHost['*'];
  }

  /// Kiểm tra mã băm SHA-256 SPKI ứng viên với pin chính/dự phòng của host.
  bool verifyPin(String host, String candidateSha256Base64) {
    final normalized = host.trim().toLowerCase();
    if (isBypassHost(normalized)) {
      onPinEvaluated?.call(normalized, true, 'bypass-local');
      return true;
    }

    final pinSet = resolvePinSet(normalized);
    if (pinSet == null || pinSet.allPins.isEmpty) {
      final allowed = !enforceStrict;
      onPinEvaluated?.call(normalized, allowed, 'unconfigured');
      return allowed;
    }

    final matched = pinSet.matches(candidateSha256Base64);
    onPinEvaluated?.call(normalized, matched, pinSet.version);
    return matched;
  }

  /// Trích xuất mã băm SHA-256 base64 của `SubjectPublicKeyInfo` (ASN.1 DER) từ chứng chỉ X.509.
  /// Nếu chứng chỉ kiểm thử không theo cấu trúc X.509 chuẩn, fallback an toàn sang SHA-256 toàn DER.
  String extractPin(X509Certificate cert) {
    final customExtractor = certificatePinExtractor;
    if (customExtractor != null) {
      return customExtractor(cert);
    }
    return computeSpkiPinFromDer(cert.der);
  }

  /// Tính SHA-256 base64 từ khối ASN.1 DER `SubjectPublicKeyInfo` (RFC 5280),
  /// fallback sang SHA-256 toàn DER nếu bytes không phải X.509 đầy đủ.
  static String computeSpkiPinFromDer(Uint8List certDer) {
    final spkiBytes = tryExtractSpkiDerBytes(certDer);
    final digest = sha256.convert(spkiBytes ?? certDer);
    return base64Encode(digest.bytes);
  }

  /// Phân tích cấu trúc ASN.1 DER X.509 Certificate -> TBSCertificate -> SubjectPublicKeyInfo (TLV nguyên vẹn).
  static Uint8List? tryExtractSpkiDerBytes(Uint8List certDer) {
    final outer = _readAsn1Element(certDer, 0);
    if (outer == null || outer.tag != 0x30) {
      return null;
    }
    final tbs = _readAsn1Element(certDer, outer.contentStart);
    if (tbs == null || tbs.tag != 0x30 || tbs.end > outer.end) {
      return null;
    }

    var cursor = tbs.contentStart;
    final tbsEnd = tbs.end;

    // 1. Optional [0] EXPLICIT Version (tag 0xA0)
    final first = _readAsn1Element(certDer, cursor);
    if (first == null || first.end > tbsEnd) {
      return null;
    }
    if (first.tag == 0xA0) {
      cursor = first.end;
    }

    // 2..6: serialNumber, signature, issuer, validity, subject (5 phần tử liên tiếp)
    for (var i = 0; i < 5; i++) {
      final field = _readAsn1Element(certDer, cursor);
      if (field == null || field.end > tbsEnd) {
        return null;
      }
      cursor = field.end;
    }

    // 7. SubjectPublicKeyInfo MUST be a DER SEQUENCE (tag 0x30)
    final spki = _readAsn1Element(certDer, cursor);
    if (spki == null || spki.tag != 0x30 || spki.end > tbsEnd) {
      return null;
    }
    return Uint8List.sublistView(certDer, spki.start, spki.end);
  }

  static _Asn1Element? _readAsn1Element(Uint8List data, int offset) {
    if (offset < 0 || offset + 2 > data.length) {
      return null;
    }
    final tag = data[offset];
    final lenByte = data[offset + 1];
    int length;
    int contentStart;
    if ((lenByte & 0x80) == 0) {
      length = lenByte;
      contentStart = offset + 2;
    } else {
      final numBytes = lenByte & 0x7F;
      if (numBytes == 0 ||
          numBytes > 4 ||
          offset + 2 + numBytes > data.length) {
        return null;
      }
      length = 0;
      for (var i = 0; i < numBytes; i++) {
        length = (length << 8) | data[offset + 2 + i];
      }
      contentStart = offset + 2 + numBytes;
    }
    final end = contentStart + length;
    if (length < 0 || end > data.length) {
      return null;
    }
    return _Asn1Element(
      tag: tag,
      start: offset,
      contentStart: contentStart,
      end: end,
    );
  }

  /// Xác thực chứng chỉ máy chủ trong luồng TLS handshake của REST (`Dio`) và WebSocket (`dart:io`).
  bool validateCertificate(X509Certificate? cert, String host, int port) {
    final normalized = host.trim().toLowerCase();
    if (isBypassHost(normalized)) {
      onPinEvaluated?.call(normalized, true, 'bypass-local');
      return true;
    }
    if (cert == null) {
      onPinEvaluated?.call(normalized, false, 'missing-cert');
      return false;
    }
    final candidatePin = extractPin(cert);
    return verifyPin(normalized, candidatePin);
  }

  /// Khởi tạo `dart:io` `HttpClient` đã gắn kiểm tra SPKI Pinning bắt buộc.
  /// Khi `requireStrictUntrustedRoot == true` (mặc định khi `enforceStrict` bật),
  /// sử dụng `SecurityContext(withTrustedRoots: false)` để ép mọi chứng chỉ TLS
  /// (kể cả chứng chỉ được CA khác ký) đều phải đi qua `validateCertificate`.
  HttpClient createPinnedHttpClient({
    HttpClient Function()? httpClientFactory,
    Duration? connectionTimeout,
    bool? requireStrictUntrustedRoot,
  }) {
    final forceStrictContext = requireStrictUntrustedRoot ?? enforceStrict;
    final client =
        httpClientFactory?.call() ??
        (forceStrictContext
            ? HttpClient(context: SecurityContext(withTrustedRoots: false))
            : HttpClient());
    if (connectionTimeout != null) {
      client.connectionTimeout = connectionTimeout;
    }
    client.badCertificateCallback = (cert, host, port) {
      return validateCertificate(cert, host, port);
    };
    return client;
  }

  /// Gắn cơ chế xác thực chứng chỉ SPKI vào `IOHttpClientAdapter` của Dio.
  IOHttpClientAdapter createPinnedAdapter({
    HttpClient Function()? httpClientFactory,
    Duration? connectionTimeout,
  }) {
    return IOHttpClientAdapter(
      createHttpClient: () => createPinnedHttpClient(
        httpClientFactory: httpClientFactory,
        connectionTimeout: connectionTimeout,
      ),
      validateCertificate: validateCertificate,
    );
  }
}

@immutable
final class _Asn1Element {
  const _Asn1Element({
    required this.tag,
    required this.start,
    required this.contentStart,
    required this.end,
  });

  final int tag;
  final int start;
  final int contentStart;
  final int end;
}
