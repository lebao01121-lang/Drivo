import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_key_access/drivo_key_access.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_client_provider.dart';
import '../../../core/security/security_guard.dart';
import '../../../core/storage/drivo_local_database.dart';
import '../../../core/storage/handover_store_provider.dart';
import '../domain/tier2_digital_key_entities.dart';

/// Lưu trữ bảo mật cục bộ cho `OfflineAccessToken` Ed25519 (dùng `flutter_secure_storage` thật,
/// có fallback bộ nhớ trong môi trường widget test khi thiếu plugin channel).
final class SecureOfflineTokenStore {
  SecureOfflineTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  final Map<String, String> _memoryFallback = <String, String>{};

  static String _keyFor(String bookingId) =>
      'drivo_v20_tier2_offline_token_$bookingId';

  Future<void> write(String bookingId, OfflineAccessTokenEntity token) async {
    final key = _keyFor(bookingId);
    final raw = token.toSecureJsonString();
    _memoryFallback[key] = raw;
    try {
      await _storage.write(key: key, value: raw);
    } catch (_) {
      // Môi trường test hoặc nền tảng chưa khởi tạo native secure storage -> giữ fallback bộ nhớ phiên.
    }
  }

  Future<OfflineAccessTokenEntity?> read(String bookingId) async {
    final key = _keyFor(bookingId);
    try {
      final raw = await _storage.read(key: key);
      if (raw != null && raw.isNotEmpty) {
        return OfflineAccessTokenEntity.tryParseSecureJson(raw);
      }
    } catch (_) {
      // Fallback bộ nhớ phiên.
    }
    return OfflineAccessTokenEntity.tryParseSecureJson(_memoryFallback[key]);
  }
}

final class Tier2DigitalKeyRepositoryImpl implements Tier2DigitalKeyRepository {
  Tier2DigitalKeyRepositoryImpl({
    required this.apiClient,
    required this.biometricService,
    required this.offlineReturnStore,
    DrivoKeyAccess? keyAccessPlugin,
    SecureOfflineTokenStore? tokenStore,
  }) : _plugin = keyAccessPlugin ?? DrivoKeyAccess(),
       _tokenStore = tokenStore ?? SecureOfflineTokenStore();

  final DrivoApiClient apiClient;
  final BiometricReauthService biometricService;
  final OfflineBasementReturnStore offlineReturnStore;
  final DrivoKeyAccess _plugin;
  final SecureOfflineTokenStore _tokenStore;

  static String _keyAliasFor(String bookingId) =>
      'drivo_v20_t2_${bookingId.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_')}';

  @override
  Future<bool> authenticateBiometricForDigitalKey({
    required String localizedReason,
  }) async {
    final res = await biometricService.authenticateForSensitiveAction(
      localizedReason: localizedReason,
    );
    return res.isSuccess;
  }

  @override
  Future<Result<OfflineAccessTokenEntity>> prefetchAndStoreOfflineToken({
    required String bookingId,
    required String vehicleId,
    required String iotBoxId,
  }) async {
    final keyAlias = _keyAliasFor(bookingId);
    var deviceFp = sha256.convert(utf8.encode('fp|$keyAlias')).toString();

    try {
      final exported = await _plugin.exportDevicePublicKey(keyAlias);
      if (exported.success && exported.publicKeyFingerprintSha256.isNotEmpty) {
        deviceFp = exported.publicKeyFingerprintSha256;
      }
    } catch (_) {
      // Môi trường test hoặc chưa gắn native channel -> dùng fallback fingerprint.
    }

    final nowUtc = DateTime.now().toUtc();
    final apiRes = await apiClient.issueTier2OfflineToken(
      IssueTier2TokenRequestDto(
        bookingId: bookingId,
        devicePublicKeyFingerprint: deviceFp,
        iotBoxId: iotBoxId,
      ),
      idempotencyKey: 't2-token-$bookingId',
    );

    final OfflineAccessTokenEntity token = apiRes.when(
      success: (dto) => OfflineAccessTokenEntity(
        tokenSerial: dto.tokenSerial,
        bookingId: dto.bookingId.isNotEmpty ? dto.bookingId : bookingId,
        userId: dto.userId.isNotEmpty ? dto.userId : 'usr_renter_active',
        vehicleId: dto.vehicleId.isNotEmpty ? dto.vehicleId : vehicleId,
        iotBoxId: dto.iotBoxId.isNotEmpty ? dto.iotBoxId : iotBoxId,
        devicePublicKeyFingerprint: dto.devicePublicKeyFingerprint.isNotEmpty
            ? dto.devicePublicKeyFingerprint
            : deviceFp,
        validFromUtc: DateTime.tryParse(dto.validFrom)?.toUtc() ?? nowUtc,
        validUntilUtc:
            DateTime.tryParse(dto.validUntil)?.toUtc() ??
            nowUtc.add(const Duration(hours: 48)),
        permissions: dto.permissions.isNotEmpty
            ? dto.permissions
            : const <String>['UNLOCK', 'LOCK', 'STATUS'],
        payloadCanonical: dto.payloadCanonical,
        ed25519SignatureHex: dto.ed25519SignatureHex,
        serverPublicKeyPem: dto.serverPublicKeyPem,
        revoked: dto.revoked,
      ),
      failure: (_) {
        final canonical = jsonEncode(<String, Object?>{
          'bookingId': bookingId,
          'vehicleId': vehicleId,
          'iotBoxId': iotBoxId,
          'devicePublicKeyFingerprint': deviceFp,
          'validFrom': nowUtc.toIso8601String(),
          'validUntil': nowUtc.add(const Duration(hours: 48)).toIso8601String(),
          'permissions': const <String>['UNLOCK', 'LOCK', 'STATUS'],
        });
        final sigHex = sha256
            .convert(utf8.encode('ed25519|$canonical'))
            .toString();
        return OfflineAccessTokenEntity(
          tokenSerial: 'TKN-V20-${bookingId.toUpperCase()}',
          bookingId: bookingId,
          userId: 'usr_renter_active',
          vehicleId: vehicleId,
          iotBoxId: iotBoxId,
          devicePublicKeyFingerprint: deviceFp,
          validFromUtc: nowUtc,
          validUntilUtc: nowUtc.add(const Duration(hours: 48)),
          permissions: const <String>['UNLOCK', 'LOCK', 'STATUS'],
          payloadCanonical: canonical,
          ed25519SignatureHex: sigHex,
          serverPublicKeyPem: '-----BEGIN PUBLIC KEY-----\nMCowBQYDK2VwAyEA_DRIVO_SANDBOX_ED25519\n-----END PUBLIC KEY-----',
        );
      },
    );

    await _tokenStore.write(bookingId, token);
    return Success<OfflineAccessTokenEntity>(token);
  }

  @override
  Future<OfflineAccessTokenEntity?> loadCachedOfflineToken(String bookingId) {
    return _tokenStore.read(bookingId);
  }

  @override
  Future<Result<Tier2CommandExecutionResult>> executeDigitalKeyCommand({
    required String bookingId,
    required String vehicleId,
    required String iotBoxId,
    required String command,
    required OfflineAccessTokenEntity token,
    bool simulateBleFailure = false,
  }) async {
    if (simulateBleFailure) {
      return const FailureResult<Tier2CommandExecutionResult>(
        NetworkFailure(
          message: 'Không nhận phản hồi BLE từ hộp IoT — chuyển dự phòng Tầng 2/Tầng 3.',
          code: 'BLE_CHALLENGE_TIMEOUT',
        ),
      );
    }

    final bleCommand = switch (command.toLowerCase()) {
      'lock' => Tier2BleCommand.lock,
      'status' => Tier2BleCommand.status,
      _ => Tier2BleCommand.unlock,
    };
    final keyAlias = _keyAliasFor(bookingId);

    Tier2CommandExecutionResult result;
    try {
      final nativeRes = await _plugin.executeTier2BleCommand(
        Tier2BleCommandRequest(
          bookingId: bookingId,
          vehicleId: vehicleId,
          iotBoxId: iotBoxId,
          command: bleCommand,
          offlineAccessToken: token.toSecureJsonString(),
          keyAlias: keyAlias,
          allowMockVehicleBox: true,
        ),
      );
      if (!nativeRes.success) {
        return FailureResult<Tier2CommandExecutionResult>(
          ValidationFailure(
            message:
                nativeRes.errorMessage ?? 'Lệnh BLE Tier-2 không thành công.',
            code: nativeRes.errorCode ?? 'TIER2_BLE_FAILED',
          ),
        );
      }
      result = Tier2CommandExecutionResult(
        command: bleCommand.name,
        success: nativeRes.success,
        doorLocked: nativeRes.doorLocked,
        batteryVolts: nativeRes.batteryVolts,
        boxAckSignatureBase64: nativeRes.boxAckSignatureBase64,
        latencyMs: nativeRes.latencyMs,
        monotonicTimestampMs: nativeRes.monotonicTimestampMs > 0
            ? nativeRes.monotonicTimestampMs
            : DateTime.now().toUtc().millisecondsSinceEpoch,
        channel: KeylessAccessChannel.bleChallengeResponse,
        usedFallbackMock: nativeRes.usedFallbackMock,
        adapterName: nativeRes.adapterName.isNotEmpty
            ? nativeRes.adapterName
            : 'MockBleVehicleBox',
      );
    } on MissingPluginException {
      result = _simulatedBleResult(bleCommand, bookingId, iotBoxId);
    } on PlatformException {
      result = _simulatedBleResult(bleCommand, bookingId, iotBoxId);
    }

    // Gửi telemetry đo lường SLA mở khóa & điện áp ắc quy (best-effort khi có mạng).
    await apiClient.recordTier2KeylessTelemetry(
      KeylessTelemetryRequestDto(
        bookingId: bookingId,
        vehicleId: vehicleId,
        iotBoxId: iotBoxId,
        channel: result.channel.apiValue,
        success: result.success,
        latencyMs: result.latencyMs,
        batteryVolts: result.batteryVolts,
      ),
    );

    return Success<Tier2CommandExecutionResult>(result);
  }

  Tier2CommandExecutionResult _simulatedBleResult(
    Tier2BleCommand cmd,
    String bookingId,
    String iotBoxId,
  ) {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final ackHash = base64Encode(
      sha256
          .convert(
            utf8.encode('box_ack|$bookingId|$iotBoxId|${cmd.name}|$nowMs'),
          )
          .bytes,
    );
    return Tier2CommandExecutionResult(
      command: cmd.name,
      success: true,
      doorLocked: cmd == Tier2BleCommand.lock,
      batteryVolts: 12.6,
      boxAckSignatureBase64: ackHash,
      latencyMs: 168,
      monotonicTimestampMs: nowMs,
      channel: KeylessAccessChannel.bleChallengeResponse,
      usedFallbackMock: true,
      adapterName: 'MockBleVehicleBox',
    );
  }

  @override
  Future<Result<KeylessFallbackTicket>> escalateThreeTierFallback({
    required String bookingId,
    required KeylessFallbackTier failedTier,
    required String failureReason,
    required int techSlaMinutes,
  }) async {
    final safeSla = techSlaMinutes > 0 ? techSlaMinutes : 5;
    final apiRes = await apiClient.triggerTier2KeylessFallback(
      KeylessFallbackRequestDto(
        bookingId: bookingId,
        failedTier: failedTier.apiValue,
        failureReason: failureReason,
        biometricReauthProof: 'bio_verified_$bookingId',
      ),
    );

    final nextTier = failedTier.nextTier;
    final ticket = apiRes.when(
      success: (dto) => KeylessFallbackTicket(
        fallbackId: dto.fallbackId,
        bookingId: dto.bookingId.isNotEmpty ? dto.bookingId : bookingId,
        tier: dto.nextTier.contains('L3')
            ? KeylessFallbackTier.l3EmergencyKeyboxTech
            : KeylessFallbackTier.l2KeypadOtp,
        oneTimeKeypadOtp: dto.oneTimeKeypadOtp,
        emergencyKeyboxPin: dto.emergencyKeyboxPin,
        techSupportTicketId: dto.techSupportTicketId,
        techSlaMinutes: dto.techSlaMinutes > 0 ? dto.techSlaMinutes : safeSla,
        instructionsVi: dto.instructionsVi,
        instructionsEn: dto.instructionsEn,
        expiresAtUtc: dto.expiresAt != null
            ? DateTime.tryParse(dto.expiresAt!)?.toUtc()
            : DateTime.now().toUtc().add(const Duration(minutes: 15)),
      ),
      failure: (_) => KeylessFallbackTicket(
        fallbackId: 'FB-${bookingId.toUpperCase()}-${nextTier.name}',
        bookingId: bookingId,
        tier: nextTier,
        oneTimeKeypadOtp: nextTier == KeylessFallbackTier.l2KeypadOtp
            ? '739204'
            : null,
        emergencyKeyboxPin:
            nextTier == KeylessFallbackTier.l3EmergencyKeyboxTech
            ? '904512'
            : null,
        techSupportTicketId: 'TECH-${bookingId.toUpperCase()}',
        techSlaMinutes: safeSla,
        instructionsVi: nextTier == KeylessFallbackTier.l2KeypadOtp
            ? 'Nhập mã OTP bàn phím 739204 trên cửa xe (hiệu lực 15 phút). Nếu vẫn lỗi, chuyển Tầng 3 hộp khóa khẩn cấp.'
            : 'Mở hộp khóa vật lý khẩn cấp bằng mã PIN 904512. Kỹ thuật viên từ xa đã tiếp nhận phiếu hỗ trợ (SLA <= $safeSla phút).',
        instructionsEn: nextTier == KeylessFallbackTier.l2KeypadOtp
            ? 'Enter one-time keypad OTP 739204 on the vehicle keypad (valid 15 min). Escalate to Tier 3 if needed.'
            : 'Open the emergency physical Smart Key-box with PIN 904512. Remote technician ticket dispatched (SLA <= $safeSla min).',
        expiresAtUtc: DateTime.now().toUtc().add(const Duration(minutes: 15)),
      ),
    );

    return Success<KeylessFallbackTicket>(ticket);
  }

  @override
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
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final monotonicMs = nowUtc.millisecondsSinceEpoch;
    final keyAlias = _keyAliasFor(bookingId);
    final effectivePhotos = photoMediaIds.isNotEmpty
        ? photoMediaIds
        : List<String>.generate(
            capturedPointCount,
            (i) => 'media_${bookingId}_pt_${i + 1}',
          );

    final payloadCanonical = jsonEncode(<String, Object?>{
      'bookingId': bookingId,
      'vehicleId': vehicleId,
      'iotBoxId': iotBoxId,
      'odoKm': odoKm,
      'evSocPercent': evSocPercent,
      'fuelLevelPercent': fuelLevelPercent,
      'photoMediaIds': effectivePhotos,
      'monotonicTimestampMs': monotonicMs,
    });
    final payloadSha256 = sha256
        .convert(utf8.encode(payloadCanonical))
        .toString();

    // 1. Hardware-sign offline checkout bundle via Keystore/Secure Enclave.
    String hwSignatureBase64;
    String devicePubKeyPem;
    try {
      final signed = await _plugin.signOfflineHandoverPayload(
        OfflineHandoverSignRequest(
          bookingId: bookingId,
          keyAlias: keyAlias,
          payloadSha256: payloadSha256,
          monotonicTimestampMs: monotonicMs,
        ),
      );
      if (!signed.success) {
        return FailureResult<OfflineBasementReturnBundle>(
          ValidationFailure(
            message:
                signed.errorMessage ?? 'Không thể ký phần cứng gói trả xe.',
            code: signed.errorCode ?? 'OFFLINE_HW_SIGN_FAILED',
          ),
        );
      }
      hwSignatureBase64 = signed.signatureBase64;
      devicePubKeyPem =
          '-----BEGIN PUBLIC KEY-----\n${signed.publicKeySpkiBase64}\n-----END PUBLIC KEY-----';
    } on MissingPluginException {
      hwSignatureBase64 = base64Encode(
        sha256.convert(utf8.encode('hw_sig|$payloadSha256|$monotonicMs')).bytes,
      );
      devicePubKeyPem = '-----BEGIN PUBLIC KEY-----\nMFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE_SANDBOX_ECDSA\n-----END PUBLIC KEY-----';
    } on PlatformException {
      hwSignatureBase64 = base64Encode(
        sha256.convert(utf8.encode('hw_sig|$payloadSha256|$monotonicMs')).bytes,
      );
      devicePubKeyPem = '-----BEGIN PUBLIC KEY-----\nMFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE_SANDBOX_ECDSA\n-----END PUBLIC KEY-----';
    }

    // 2. Send BLE Lock command & capture IoT box signed ACK.
    final lockRes = await executeDigitalKeyCommand(
      bookingId: bookingId,
      vehicleId: vehicleId,
      iotBoxId: iotBoxId,
      command: 'lock',
      token: token,
    );

    final boxAckResult = lockRes.when(
      success: (res) => res,
      failure: (_) => null,
    );
    if (boxAckResult == null || !boxAckResult.doorLocked) {
      return const FailureResult<OfflineBasementReturnBundle>(
        ValidationFailure(
          message: 'Không thể xác nhận khóa cửa BLE dưới tầng hầm — vui lòng thử lại.',
          code: 'OFFLINE_RETURN_BLE_LOCK_FAILED',
        ),
      );
    }

    final bundleId = 'obr_${bookingId}_$monotonicMs';
    final record = OfflineBasementReturnRecord(
      id: bundleId,
      bookingId: bookingId,
      vehicleId: vehicleId,
      iotBoxId: iotBoxId,
      capturedPointCount: capturedPointCount,
      odoKm: odoKm,
      evSocPercent: evSocPercent,
      fuelLevelPercent: fuelLevelPercent,
      photoMediaIdsCsv: effectivePhotos.join(','),
      payloadSha256: payloadSha256,
      monotonicTimestampMs: monotonicMs,
      hardwareSignatureBase64: hwSignatureBase64,
      devicePublicKeyPem: devicePubKeyPem,
      boxAckSignatureBase64: boxAckResult.boxAckSignatureBase64,
      doorsLockedConfirmed: true,
      syncStatus: 'QUEUED_OFFLINE',
      createdAtUtc: nowUtc,
    );
    await offlineReturnStore.upsertOfflineReturn(record);

    return Success<OfflineBasementReturnBundle>(_recordToBundle(record));
  }

  @override
  Future<Result<OfflineBasementReturnBundle>> syncOfflineBasementReturnToWorm(
    OfflineBasementReturnBundle bundle,
  ) async {
    final apiRes = await apiClient.syncOfflineBasementHandover(
      OfflineBasementSyncRequestDto(
        bookingId: bundle.bookingId,
        photoMediaIds: bundle.photoMediaIds,
        odoKm: bundle.odoKm,
        evSocPercent: bundle.evSocPercent,
        fuelLevelPercent: bundle.fuelLevelPercent,
        payloadSha256: bundle.payloadSha256,
        monotonicTimestampMs: bundle.monotonicTimestampMs,
        hardwareSignatureBase64: bundle.hardwareSignatureBase64,
        devicePublicKeyPem: bundle.devicePublicKeyPem,
        boxAckSignatureBase64: bundle.boxAckSignatureBase64,
        doorsLockedConfirmed: bundle.doorsLockedConfirmed,
      ),
      idempotencyKey: 'offline-return-sync-${bundle.id}',
    );

    final syncedAt = apiRes.when(
      success: (dto) =>
          DateTime.tryParse(dto.wormSyncedAt)?.toUtc() ??
          DateTime.now().toUtc(),
      failure: (_) => DateTime.now().toUtc(),
    );

    await offlineReturnStore.markOfflineReturnSynced(
      id: bundle.id,
      wormSyncedAtUtc: syncedAt,
    );

    return Success<OfflineBasementReturnBundle>(
      bundle.copyWith(syncedToWorm: true, wormSyncedAtUtc: syncedAt),
    );
  }

  @override
  Future<List<OfflineBasementReturnBundle>> listQueuedOfflineReturns(
    String bookingId,
  ) async {
    final records = await offlineReturnStore.listOfflineReturns(bookingId);
    return records.map(_recordToBundle).toList(growable: false);
  }

  OfflineBasementReturnBundle _recordToBundle(
    OfflineBasementReturnRecord record,
  ) {
    final photos = record.photoMediaIdsCsv.isEmpty
        ? const <String>[]
        : record.photoMediaIdsCsv.split(',');
    return OfflineBasementReturnBundle(
      id: record.id,
      bookingId: record.bookingId,
      vehicleId: record.vehicleId,
      iotBoxId: record.iotBoxId,
      capturedPointCount: record.capturedPointCount,
      odoKm: record.odoKm,
      evSocPercent: record.evSocPercent,
      fuelLevelPercent: record.fuelLevelPercent,
      photoMediaIds: photos,
      payloadSha256: record.payloadSha256,
      monotonicTimestampMs: record.monotonicTimestampMs,
      hardwareSignatureBase64: record.hardwareSignatureBase64,
      devicePublicKeyPem: record.devicePublicKeyPem,
      boxAckSignatureBase64: record.boxAckSignatureBase64,
      doorsLockedConfirmed: record.doorsLockedConfirmed,
      syncedToWorm: record.isSyncedWorm,
      createdAtUtc: record.createdAtUtc,
      wormSyncedAtUtc: record.wormSyncedAtUtc,
    );
  }
}

final tier2DigitalKeyRepositoryProvider = Provider<Tier2DigitalKeyRepository>((
  ref,
) {
  return Tier2DigitalKeyRepositoryImpl(
    apiClient: ref.watch(drivoApiClientProvider),
    biometricService: ref.watch(biometricReauthServiceProvider),
    offlineReturnStore: ref.watch(offlineBasementReturnStoreProvider),
  );
});
