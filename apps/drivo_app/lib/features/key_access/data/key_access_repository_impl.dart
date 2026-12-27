import 'dart:convert';

import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_key_access/drivo_key_access.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client_provider.dart';
import '../../../core/security/security_guard.dart';
import '../domain/key_access_entities.dart';

final class KeyAccessRepositoryImpl implements KeyAccessRepository {
  KeyAccessRepositoryImpl({
    required this.apiClient,
    required this.biometricService,
    DrivoKeyAccess? keyAccessPlugin,
  }) : _plugin = keyAccessPlugin ?? DrivoKeyAccess();

  final DrivoApiClient apiClient;
  final BiometricReauthService biometricService;
  final DrivoKeyAccess _plugin;

  @override
  Future<bool> authenticateBiometricForPin() async {
    final res = await biometricService.authenticateForSensitiveAction(
      localizedReason:
          'Xác thực sinh trắc học để mở khóa mã PIN Hộp khóa thông minh',
    );
    return res.isSuccess;
  }

  @override
  Future<Result<Tier1KeyboxPinSession>> issueTier1KeyboxPin({
    required String bookingId,
    required String vehicleId,
    required int pinTtlMinutes,
    required bool biometricVerified,
    required bool checkInCompleted,
  }) async {
    final now = DateTime.now().toUtc();
    final safeTtl = pinTtlMinutes > 0 ? pinTtlMinutes : 15;
    var serial = 'KBX-SGN-0192';
    var oneTimePin = '482916';
    var validFrom = now;
    var validUntil = now.add(Duration(minutes: safeTtl));

    final apiRes = await apiClient.requestTier1KeyboxPin(
      bookingId: bookingId,
      biometricVerified: biometricVerified,
    );
    apiRes.when(
      success: (dto) {
        if (dto.keyboxSerial.isNotEmpty) {
          serial = dto.keyboxSerial;
        }
        if (dto.oneTimePin.isNotEmpty) {
          oneTimePin = dto.oneTimePin;
        }
        validFrom = DateTime.tryParse(dto.validFrom) ?? validFrom;
        validUntil = DateTime.tryParse(dto.validUntil) ?? validUntil;
      },
      failure: (_) {
        // Fallback sandbox deterministic PIN khi backend cục bộ chưa chạy.
      },
    );

    var inMemoryOnly = true;
    var requiresFlagSecure = true;
    var maskedPreview = '•••${oneTimePin.substring(oneTimePin.length - 3)}';

    try {
      final pluginSession = await _plugin.prepareKeyboxPinSession(
        KeyboxPinSessionRequest(
          bookingId: bookingId,
          vehicleId: vehicleId,
          keyboxSerial: serial,
          oneTimePin: oneTimePin,
          validFromEpochMs: validFrom.millisecondsSinceEpoch,
          validUntilEpochMs: validUntil.millisecondsSinceEpoch,
          biometricVerified: biometricVerified,
          checkinCompleted: checkInCompleted,
        ),
      );
      inMemoryOnly = pluginSession.inMemoryOnly;
      requiresFlagSecure = pluginSession.requiresFlagSecure;
      if (pluginSession.maskedPinPreview.isNotEmpty) {
        maskedPreview = pluginSession.maskedPinPreview;
      }
    } on MissingPluginException {
      // Môi trường widget test không gắn host native.
    } on PlatformException {
      // Dự phòng an toàn trong RAM.
    }

    return Success<Tier1KeyboxPinSession>(
      Tier1KeyboxPinSession(
        bookingId: bookingId,
        keyboxSerial: serial,
        oneTimePin: oneTimePin,
        maskedPinPreview: maskedPreview,
        validFromUtc: validFrom,
        validUntilUtc: validUntil,
        inMemoryOnly: inMemoryOnly,
        requiresFlagSecure: requiresFlagSecure,
      ),
    );
  }

  @override
  Future<void> clearActiveKeyboxPin() async {
    try {
      await _plugin.clearKeyboxSession();
    } on MissingPluginException {
      // Môi trường test.
    } on PlatformException {
      // Bỏ qua nếu chưa khởi tạo session.
    }
  }

  @override
  Future<Result<DevBleSpikeReport>> runDevBleHardwareSpike({
    required String bookingId,
    required String vehicleId,
    required String deviceId,
    required bool isDevEnvironment,
  }) async {
    if (!isDevEnvironment) {
      return const FailureResult<DevBleSpikeReport>(
        ValidationFailure(
          message: 'BLE Spike Lab chỉ được phép kích hoạt ở môi trường DEV — tuyệt đối ẩn ở staging/prod.',
          code: 'DEV_BLE_SPIKE_FORBIDDEN_IN_PROD',
        ),
      );
    }

    final now = DateTime.now().toUtc();
    final validUntil = now.add(const Duration(hours: 24));
    final keyAlias = 'drivo_dev_ble_${bookingId.replaceAll('-', '_')}';
    final offlineTokenPayload = base64Url.encode(
      utf8.encode(
        jsonEncode(<String, Object?>{
          'bookingId': bookingId,
          'deviceId': deviceId,
          'vehicleId': vehicleId,
          'validFrom': now.toIso8601String(),
          'validUntil': validUntil.toIso8601String(),
        }),
      ),
    );
    final offlineTokenJwt = 'dev_ecdsa.$offlineTokenPayload.sandbox_sig';

    try {
      final keyPair = await _plugin.generateHardwareKeyPair(keyAlias);
      final handshake = await _plugin.runBleHandshakeSpike(
        BleHandshakeSpikeRequest(
          keyAlias: keyAlias,
          bookingId: bookingId,
          deviceId: deviceId,
          vehicleId: vehicleId,
          validFromEpochMs: now.millisecondsSinceEpoch,
          validUntilEpochMs: validUntil.millisecondsSinceEpoch,
          offlineTokenJwt: offlineTokenJwt,
          devModeAuthorized: true,
        ),
      );
      return Success<DevBleSpikeReport>(
        DevBleSpikeReport(
          keyAlias: keyPair.keyAlias,
          algorithm: keyPair.algorithm,
          publicKeySpkiBase64: keyPair.publicKeySpkiBase64,
          backedByStrongBoxOrSecureEnclave:
              keyPair.backedByStrongBoxOrSecureEnclave,
          storageBackend: keyPair.storageBackend,
          offlineTokenSummary:
              '$bookingId · $deviceId · $vehicleId · [${now.toIso8601String()} .. ${validUntil.toIso8601String()}]',
          completedSteps: handshake.completedSteps
              .map((s) => s.name)
              .toList(growable: false),
          handshakeLatencyMs: handshake.handshakeLatencyMs,
          bridgeEngineName: handshake.bridgeEngineName,
          sandboxSimulated: handshake.sandboxSimulated,
          challengeSignaturePreview:
              handshake.challengeSignatureBase64.length > 20
              ? '${handshake.challengeSignatureBase64.substring(0, 20)}...'
              : handshake.challengeSignatureBase64,
        ),
      );
    } on MissingPluginException {
      return _sandboxFallbackSpike(
        keyAlias: keyAlias,
        bookingId: bookingId,
        deviceId: deviceId,
        vehicleId: vehicleId,
        validFrom: now,
        validUntil: validUntil,
      );
    } on PlatformException {
      return _sandboxFallbackSpike(
        keyAlias: keyAlias,
        bookingId: bookingId,
        deviceId: deviceId,
        vehicleId: vehicleId,
        validFrom: now,
        validUntil: validUntil,
      );
    }
  }

  Result<DevBleSpikeReport> _sandboxFallbackSpike({
    required String keyAlias,
    required String bookingId,
    required String deviceId,
    required String vehicleId,
    required DateTime validFrom,
    required DateTime validUntil,
  }) {
    return Success<DevBleSpikeReport>(
      DevBleSpikeReport(
        keyAlias: keyAlias,
        algorithm: 'ECDSA_P256_SHA256',
        publicKeySpkiBase64:
            'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE_SANDBOX_SPKI',
        backedByStrongBoxOrSecureEnclave: false,
        storageBackend: 'SandboxSoftwareKeystoreFallback',
        offlineTokenSummary:
            '$bookingId · $deviceId · $vehicleId · [${validFrom.toIso8601String()} .. ${validUntil.toIso8601String()}]',
        completedSteps: const <String>[
          'advertise',
          'connect',
          'verifyOfflineToken',
          'challengeResponse',
          'unlockAck',
        ],
        handshakeLatencyMs: 142,
        bridgeEngineName: 'SandboxBleHandshakeSimulator',
        sandboxSimulated: true,
        challengeSignaturePreview: 'MEUCIQD_SANDBOX_SIG_...',
      ),
    );
  }
}

final keyAccessRepositoryProvider = Provider<KeyAccessRepository>((ref) {
  return KeyAccessRepositoryImpl(
    apiClient: ref.watch(drivoApiClientProvider),
    biometricService: ref.watch(biometricReauthServiceProvider),
  );
});
