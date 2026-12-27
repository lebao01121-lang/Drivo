import 'dart:convert';
import 'dart:math' as math;

import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

/// Kênh điều khiển Chìa khóa số Tier-2 (WS 1 — V2.0).
enum KeylessAccessChannel {
  bleChallengeResponse('BLE_CHALLENGE_RESPONSE', 'Bluetooth BLE (Offline)'),
  remote4g('REMOTE_4G', 'Điều khiển từ xa 4G'),
  keypadOtpL2('KEYPAD_OTP_L2', 'Bàn phím OTP (Tầng 2)'),
  emergencyKeyboxL3('EMERGENCY_KEYBOX_L3', 'Hộp khóa vật lý khẩn cấp (Tầng 3)');

  const KeylessAccessChannel(this.apiValue, this.labelVi);
  final String apiValue;
  final String labelVi;
}

/// Dự phòng mở khóa 3 tầng (L1 BLE/4G -> L2 Keypad OTP -> L3 Hộp khóa khẩn cấp + Kỹ thuật <= 5p).
enum KeylessFallbackTier {
  l1BleOr4g('L1_BLE_4G', 'Tầng 1 · BLE / 4G', 'Tier 1 · BLE / 4G'),
  l2KeypadOtp(
    'L2_KEYPAD_OTP',
    'Tầng 2 · Mã OTP bàn phím',
    'Tier 2 · Keypad OTP',
  ),
  l3EmergencyKeyboxTech(
    'L3_EMERGENCY_KEYBOX_TECH',
    'Tầng 3 · Hộp khóa khẩn cấp & Kỹ thuật <= 5p',
    'Tier 3 · Emergency Key-box & <= 5m Tech',
  );

  const KeylessFallbackTier(this.apiValue, this.labelVi, this.labelEn);
  final String apiValue;
  final String labelVi;
  final String labelEn;

  KeylessFallbackTier get nextTier => switch (this) {
    KeylessFallbackTier.l1BleOr4g => KeylessFallbackTier.l2KeypadOtp,
    KeylessFallbackTier.l2KeypadOtp =>
      KeylessFallbackTier.l3EmergencyKeyboxTech,
    KeylessFallbackTier.l3EmergencyKeyboxTech =>
      KeylessFallbackTier.l3EmergencyKeyboxTech,
  };
}

/// Offline Access Token ký Ed25519 lưu trong `flutter_secure_storage`, gắn chặt khóa phần cứng thiết bị.
@immutable
final class OfflineAccessTokenEntity {
  const OfflineAccessTokenEntity({
    required this.tokenSerial,
    required this.bookingId,
    required this.userId,
    required this.vehicleId,
    required this.iotBoxId,
    required this.devicePublicKeyFingerprint,
    required this.validFromUtc,
    required this.validUntilUtc,
    required this.permissions,
    required this.payloadCanonical,
    required this.ed25519SignatureHex,
    required this.serverPublicKeyPem,
    this.revoked = false,
  });

  /// Bất biến an toàn Drivo: Nghiêm cấm lệnh ngắt máy xe từ xa trong mọi token.
  static const bool remoteEngineCutoffAllowed = false;

  final String tokenSerial;
  final String bookingId;
  final String userId;
  final String vehicleId;
  final String iotBoxId;
  final String devicePublicKeyFingerprint;
  final DateTime validFromUtc;
  final DateTime validUntilUtc;
  final List<String> permissions;
  final String payloadCanonical;
  final String ed25519SignatureHex;
  final String serverPublicKeyPem;
  final bool revoked;

  bool isValidAt(DateTime nowUtc) {
    if (revoked) {
      return false;
    }
    return !nowUtc.isBefore(validFromUtc) && !nowUtc.isAfter(validUntilUtc);
  }

  bool isExpiringWithin(DateTime nowUtc, Duration window) {
    if (!isValidAt(nowUtc)) {
      return true;
    }
    return validUntilUtc.difference(nowUtc) <= window;
  }

  String toSecureJsonString() {
    return jsonEncode(<String, Object?>{
      'tokenSerial': tokenSerial,
      'bookingId': bookingId,
      'userId': userId,
      'vehicleId': vehicleId,
      'iotBoxId': iotBoxId,
      'devicePublicKeyFingerprint': devicePublicKeyFingerprint,
      'validFromUtc': validFromUtc.toUtc().toIso8601String(),
      'validUntilUtc': validUntilUtc.toUtc().toIso8601String(),
      'permissions': permissions,
      'payloadCanonical': payloadCanonical,
      'ed25519SignatureHex': ed25519SignatureHex,
      'serverPublicKeyPem': serverPublicKeyPem,
      'revoked': revoked,
    });
  }

  static OfflineAccessTokenEntity? tryParseSecureJson(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<Object?, Object?>) {
        return null;
      }
      final validFrom = DateTime.tryParse('${decoded['validFromUtc']}');
      final validUntil = DateTime.tryParse('${decoded['validUntilUtc']}');
      if (validFrom == null || validUntil == null) {
        return null;
      }
      final rawPerms = decoded['permissions'] is List
          ? (decoded['permissions']! as List<Object?>)
                .map((e) => e.toString())
                .toList(growable: false)
          : const <String>['UNLOCK', 'LOCK', 'STATUS'];
      return OfflineAccessTokenEntity(
        tokenSerial: '${decoded['tokenSerial'] ?? ''}',
        bookingId: '${decoded['bookingId'] ?? ''}',
        userId: '${decoded['userId'] ?? ''}',
        vehicleId: '${decoded['vehicleId'] ?? ''}',
        iotBoxId: '${decoded['iotBoxId'] ?? ''}',
        devicePublicKeyFingerprint:
            '${decoded['devicePublicKeyFingerprint'] ?? ''}',
        validFromUtc: validFrom.toUtc(),
        validUntilUtc: validUntil.toUtc(),
        permissions: rawPerms,
        payloadCanonical: '${decoded['payloadCanonical'] ?? ''}',
        ed25519SignatureHex: '${decoded['ed25519SignatureHex'] ?? ''}',
        serverPublicKeyPem: '${decoded['serverPublicKeyPem'] ?? ''}',
        revoked: decoded['revoked'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}

@immutable
final class Tier2CommandExecutionResult {
  const Tier2CommandExecutionResult({
    required this.command,
    required this.success,
    required this.doorLocked,
    required this.batteryVolts,
    required this.boxAckSignatureBase64,
    required this.latencyMs,
    required this.monotonicTimestampMs,
    required this.channel,
    required this.usedFallbackMock,
    required this.adapterName,
    this.errorCode,
    this.errorMessage,
  });

  final String command;
  final bool success;
  final bool doorLocked;
  final double batteryVolts;
  final String boxAckSignatureBase64;
  final int latencyMs;
  final int monotonicTimestampMs;
  final KeylessAccessChannel channel;
  final bool usedFallbackMock;
  final String adapterName;
  final String? errorCode;
  final String? errorMessage;
}

@immutable
final class KeylessFallbackTicket {
  const KeylessFallbackTicket({
    required this.fallbackId,
    required this.bookingId,
    required this.tier,
    required this.techSupportTicketId,
    required this.techSlaMinutes,
    required this.instructionsVi,
    required this.instructionsEn,
    this.oneTimeKeypadOtp,
    this.emergencyKeyboxPin,
    this.expiresAtUtc,
  });

  final String fallbackId;
  final String bookingId;
  final KeylessFallbackTier tier;
  final String? oneTimeKeypadOtp;
  final String? emergencyKeyboxPin;
  final String techSupportTicketId;
  final int techSlaMinutes;
  final String instructionsVi;
  final String instructionsEn;
  final DateTime? expiresAtUtc;
}

@immutable
final class Tier2SlaHealthSnapshot {
  const Tier2SlaHealthSnapshot({
    required this.unlockSuccessRate,
    required this.slaTargetRate,
    required this.batteryVolts,
    required this.lowBatteryThresholdVolts,
  });

  final double unlockSuccessRate;
  final double slaTargetRate;
  final double batteryVolts;
  final double lowBatteryThresholdVolts;

  bool get slaMet => unlockSuccessRate >= slaTargetRate;
  bool get isLowBattery =>
      batteryVolts > 0 && batteryVolts < lowBatteryThresholdVolts;
}

@immutable
final class OfflineBasementReturnBundle {
  const OfflineBasementReturnBundle({
    required this.id,
    required this.bookingId,
    required this.vehicleId,
    required this.iotBoxId,
    required this.capturedPointCount,
    required this.odoKm,
    required this.payloadSha256,
    required this.monotonicTimestampMs,
    required this.hardwareSignatureBase64,
    required this.devicePublicKeyPem,
    required this.boxAckSignatureBase64,
    required this.doorsLockedConfirmed,
    required this.syncedToWorm,
    required this.createdAtUtc,
    this.evSocPercent,
    this.fuelLevelPercent,
    this.photoMediaIds = const <String>[],
    this.wormSyncedAtUtc,
  });

  final String id;
  final String bookingId;
  final String vehicleId;
  final String iotBoxId;
  final int capturedPointCount;
  final int odoKm;
  final double? evSocPercent;
  final int? fuelLevelPercent;
  final List<String> photoMediaIds;
  final String payloadSha256;
  final int monotonicTimestampMs;
  final String hardwareSignatureBase64;
  final String devicePublicKeyPem;
  final String boxAckSignatureBase64;
  final bool doorsLockedConfirmed;
  final bool syncedToWorm;
  final DateTime createdAtUtc;
  final DateTime? wormSyncedAtUtc;

  OfflineBasementReturnBundle copyWith({
    bool? syncedToWorm,
    DateTime? wormSyncedAtUtc,
  }) {
    return OfflineBasementReturnBundle(
      id: id,
      bookingId: bookingId,
      vehicleId: vehicleId,
      iotBoxId: iotBoxId,
      capturedPointCount: capturedPointCount,
      odoKm: odoKm,
      evSocPercent: evSocPercent,
      fuelLevelPercent: fuelLevelPercent,
      photoMediaIds: photoMediaIds,
      payloadSha256: payloadSha256,
      monotonicTimestampMs: monotonicTimestampMs,
      hardwareSignatureBase64: hardwareSignatureBase64,
      devicePublicKeyPem: devicePublicKeyPem,
      boxAckSignatureBase64: boxAckSignatureBase64,
      doorsLockedConfirmed: doorsLockedConfirmed,
      syncedToWorm: syncedToWorm ?? this.syncedToWorm,
      createdAtUtc: createdAtUtc,
      wormSyncedAtUtc: wormSyncedAtUtc ?? this.wormSyncedAtUtc,
    );
  }
}

@immutable
final class GeofenceTokenCheckResult {
  const GeofenceTokenCheckResult({
    required this.distanceMeters,
    required this.withinGeofence,
    required this.shouldRefreshToken,
  });

  final double distanceMeters;
  final bool withinGeofence;
  final bool shouldRefreshToken;
}

/// Nghiệp vụ thuần Dart tính khoảng cách địa lý foreground (Haversine) và quyết định
/// làm mới `OfflineAccessToken` trong bán kính 500m (KHÔNG dùng vị trí nền).
final class EvaluateTier2GeofenceAndTokenUseCase {
  const EvaluateTier2GeofenceAndTokenUseCase();

  double computeDistanceMeters({
    required double lat1,
    required double lng1,
    required double lat2,
    required double lng2,
  }) {
    const earthRadiusMeters = 6371000.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLng = _degToRad(lng2 - lng1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  GeofenceTokenCheckResult evaluate({
    required double userLat,
    required double userLng,
    required double vehicleLat,
    required double vehicleLng,
    required int geofenceRadiusMeters,
    required OfflineAccessTokenEntity? cachedToken,
    required DateTime nowUtc,
  }) {
    final safeRadius = geofenceRadiusMeters > 0 ? geofenceRadiusMeters : 500;
    final distance = computeDistanceMeters(
      lat1: userLat,
      lng1: userLng,
      lat2: vehicleLat,
      lng2: vehicleLng,
    );
    final within = distance <= safeRadius;
    final needsRefresh =
        cachedToken == null ||
        !cachedToken.isValidAt(nowUtc) ||
        cachedToken.isExpiringWithin(nowUtc, const Duration(minutes: 30));

    return GeofenceTokenCheckResult(
      distanceMeters: distance,
      withinGeofence: within,
      shouldRefreshToken: within && needsRefresh,
    );
  }

  double _degToRad(double deg) => deg * (math.pi / 180.0);
}

/// Nghiệp vụ thuần Dart kiểm tra điều kiện Trả xe Offline dưới tầng hầm (WS 1):
/// đủ 16+ điểm Check-out, ODO hợp lệ, chữ ký phần cứng & ACK khóa cửa hộp IoT.
final class ValidateOfflineBasementReturnUseCase {
  const ValidateOfflineBasementReturnUseCase();

  Result<void> validatePreSign({
    required int capturedPointCount,
    required int minRequiredPoints,
    required int checkInOdoKm,
    required int checkOutOdoKm,
  }) {
    final minPts = minRequiredPoints > 0 ? minRequiredPoints : 16;
    if (capturedPointCount < minPts) {
      return FailureResult<void>(
        ValidationFailure(
          message:
              'Cần chụp đủ tối thiểu $minPts điểm biên bản Check-out trước khi ký trả xe tầng hầm (hiện có $capturedPointCount/$minPts).',
          code: 'OFFLINE_RETURN_INCOMPLETE_POINTS',
        ),
      );
    }
    if (checkOutOdoKm < checkInOdoKm) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Chỉ số ODO trả xe không được nhỏ hơn ODO lúc nhận xe.',
          code: 'OFFLINE_RETURN_INVALID_ODO',
        ),
      );
    }
    return const Success<void>(null);
  }

  Result<void> validateSignedBundle(OfflineBasementReturnBundle bundle) {
    if (bundle.hardwareSignatureBase64.trim().isEmpty) {
      return const FailureResult<void>(
        ValidationFailure(
          message:
              'Thiếu chữ ký phần cứng Keystore/Secure Enclave cho gói trả xe.',
          code: 'OFFLINE_RETURN_MISSING_HW_SIG',
        ),
      );
    }
    if (!bundle.doorsLockedConfirmed ||
        bundle.boxAckSignatureBase64.trim().isEmpty) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Chưa xác nhận khóa cửa BLE và nhận chữ ký ACK từ hộp IoT trên xe.',
          code: 'OFFLINE_RETURN_MISSING_BOX_ACK',
        ),
      );
    }
    if (bundle.monotonicTimestampMs <= 0) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Dấu thời gian đơn điệu không hợp lệ.',
          code: 'OFFLINE_RETURN_INVALID_TIMESTAMP',
        ),
      );
    }
    return const Success<void>(null);
  }
}

abstract interface class Tier2DigitalKeyRepository {
  Future<bool> authenticateBiometricForDigitalKey({
    required String localizedReason,
  });

  Future<Result<OfflineAccessTokenEntity>> prefetchAndStoreOfflineToken({
    required String bookingId,
    required String vehicleId,
    required String iotBoxId,
  });

  Future<OfflineAccessTokenEntity?> loadCachedOfflineToken(String bookingId);

  Future<Result<Tier2CommandExecutionResult>> executeDigitalKeyCommand({
    required String bookingId,
    required String vehicleId,
    required String iotBoxId,
    required String command,
    required OfflineAccessTokenEntity token,
    bool simulateBleFailure = false,
  });

  Future<Result<KeylessFallbackTicket>> escalateThreeTierFallback({
    required String bookingId,
    required KeylessFallbackTier failedTier,
    required String failureReason,
    required int techSlaMinutes,
  });

  Future<Result<OfflineBasementReturnBundle>> signAndLockOfflineBasementReturn({
    required String bookingId,
    required String vehicleId,
    required String iotBoxId,
    required OfflineAccessTokenEntity token,
    required int capturedPointCount,
    required List<String> photoMediaIds,
    required int odoKm,
    double? evSocPercent,
    int? fuelLevelPercent,
  });

  Future<Result<OfflineBasementReturnBundle>> syncOfflineBasementReturnToWorm(
    OfflineBasementReturnBundle bundle,
  );

  Future<List<OfflineBasementReturnBundle>> listQueuedOfflineReturns(
    String bookingId,
  );
}
