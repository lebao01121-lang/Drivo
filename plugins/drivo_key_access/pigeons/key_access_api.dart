import 'package:pigeon/pigeon.dart';

/// Giao diện Pigeon cho Drivo Key Access (V1.5 + V2.0 Production):
/// - Tier-1 (V1.5+): Smart Key-box mã PIN một lần trong RAM + FLAG_SECURE.
/// - Tier-2 (V2.0 Production): Digital Key BLE Challenge–Response với khóa ECDSA P-256
///   không thể xuất trong Android Keystore (StrongBox -> TEE) / iOS Secure Enclave (Keychain fallback),
///   cầu nối VendorBleIoTAdapter + MockBleVehicleBox, và ký biên bản trả xe Offline dưới tầng hầm.
/// - Giữ tương thích ngược 100% với mọi API V1.5 & Dev BLE Spike.
@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'drivo_key_access',
    dartOut: 'lib/src/key_access_api.g.dart',
    kotlinOut:
        'android/src/main/kotlin/vn/drivo/plugins/keyaccess/KeyAccessApi.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'vn.drivo.plugins.keyaccess',
      errorClassName: 'DrivoKeyAccessFlutterError',
    ),
    swiftOut:
        'ios/drivo_key_access/Sources/drivo_key_access/KeyAccessApi.g.swift',
    swiftOptions: SwiftOptions(errorClassName: 'DrivoKeyAccessPigeonError'),
  ),
)
enum KeyAccessTier { tier0ManualHandover, tier1KeyboxPinV15, tier2BleIotV20 }

enum BleHandshakeStep {
  advertise,
  connect,
  verifyOfflineToken,
  challengeResponse,
  unlockAck,
}

class KeyAccessCapability {
  KeyAccessCapability({
    required this.activeTier,
    this.isTier1KeyboxReady = true,
    required this.isBleImplemented,
    this.isDevBleSpikeAvailable = true,
    this.supportsHardwareKeystore = true,
    required this.plannedRoadmapPhase,
    required this.notice,
  });

  final KeyAccessTier activeTier;
  final bool isTier1KeyboxReady;
  final bool isBleImplemented;
  final bool isDevBleSpikeAvailable;
  final bool supportsHardwareKeystore;
  final String plannedRoadmapPhase;
  final String notice;
}

class KeyboxPinSessionRequest {
  KeyboxPinSessionRequest({
    required this.bookingId,
    required this.vehicleId,
    required this.keyboxSerial,
    required this.oneTimePin,
    required this.validFromEpochMs,
    required this.validUntilEpochMs,
    required this.biometricVerified,
    required this.checkinCompleted,
  });

  final String bookingId;
  final String vehicleId;
  final String keyboxSerial;
  final String oneTimePin;
  final int validFromEpochMs;
  final int validUntilEpochMs;
  final bool biometricVerified;
  final bool checkinCompleted;
}

class KeyboxPinSessionResult {
  KeyboxPinSessionResult({
    required this.active,
    required this.bookingId,
    required this.keyboxSerial,
    required this.maskedPinPreview,
    required this.remainingSeconds,
    required this.inMemoryOnly,
    required this.requiresFlagSecure,
    this.errorCode,
    this.errorMessage,
  });

  final bool active;
  final String bookingId;
  final String keyboxSerial;
  final String maskedPinPreview;
  final int remainingSeconds;
  final bool inMemoryOnly;
  final bool requiresFlagSecure;
  final String? errorCode;
  final String? errorMessage;
}

class HardwareKeyPairResult {
  HardwareKeyPairResult({
    required this.success,
    required this.keyAlias,
    required this.algorithm,
    required this.publicKeySpkiBase64,
    required this.backedByStrongBoxOrSecureEnclave,
    required this.storageBackend,
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final String keyAlias;
  final String algorithm;
  final String publicKeySpkiBase64;
  final bool backedByStrongBoxOrSecureEnclave;
  final String storageBackend;
  final String? errorCode;
  final String? errorMessage;
}

class BleChallengeSignRequest {
  BleChallengeSignRequest({
    required this.keyAlias,
    required this.bookingId,
    required this.deviceId,
    required this.vehicleId,
    required this.validFromEpochMs,
    required this.validUntilEpochMs,
    required this.challengeNonceBase64,
    this.offlineTokenJwt,
  });

  final String keyAlias;
  final String bookingId;
  final String deviceId;
  final String vehicleId;
  final int validFromEpochMs;
  final int validUntilEpochMs;
  final String challengeNonceBase64;
  final String? offlineTokenJwt;
}

class BleChallengeSignResult {
  BleChallengeSignResult({
    required this.success,
    required this.keyAlias,
    required this.algorithm,
    required this.signatureBase64,
    required this.signedPayloadHashSha256,
    required this.signedAtEpochMs,
    required this.backedByStrongBoxOrSecureEnclave,
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final String keyAlias;
  final String algorithm;
  final String signatureBase64;
  final String signedPayloadHashSha256;
  final int signedAtEpochMs;
  final bool backedByStrongBoxOrSecureEnclave;
  final String? errorCode;
  final String? errorMessage;
}

class BleHandshakeSpikeRequest {
  BleHandshakeSpikeRequest({
    required this.keyAlias,
    required this.bookingId,
    required this.deviceId,
    required this.vehicleId,
    required this.validFromEpochMs,
    required this.validUntilEpochMs,
    required this.offlineTokenJwt,
    this.devModeAuthorized = false,
  });

  final String keyAlias;
  final String bookingId;
  final String deviceId;
  final String vehicleId;
  final int validFromEpochMs;
  final int validUntilEpochMs;
  final String offlineTokenJwt;
  final bool devModeAuthorized;
}

class BleHandshakeSpikeResult {
  BleHandshakeSpikeResult({
    required this.success,
    required this.deviceId,
    required this.completedSteps,
    required this.handshakeLatencyMs,
    required this.challengeSignatureBase64,
    required this.bridgeEngineName,
    required this.sandboxSimulated,
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final String deviceId;
  final List<BleHandshakeStep> completedSteps;
  final int handshakeLatencyMs;
  final String challengeSignatureBase64;
  final String bridgeEngineName;
  final bool sandboxSimulated;
  final String? errorCode;
  final String? errorMessage;
}

class KeyAccessStubRequest {
  KeyAccessStubRequest({
    required this.bookingId,
    required this.vehicleId,
    required this.requestedTier,
  });

  final String bookingId;
  final String vehicleId;
  final KeyAccessTier requestedTier;
}

class KeyAccessStubResult {
  KeyAccessStubResult({
    required this.supported,
    required this.errorCode,
    required this.message,
  });

  final bool supported;
  final String errorCode;
  final String message;
}

/// Lệnh điều khiển cửa / trạng thái hộp IoT Tier-2 BLE (V2.0 Production).
enum Tier2BleCommand { unlock, lock, status }

/// Khóa công khai ECDSA P-256 X.509 SPKI và dấu vân tay SHA-256 trích xuất từ phần cứng.
class DevicePublicKeyResult {
  DevicePublicKeyResult({
    required this.success,
    required this.keyAlias,
    required this.algorithm,
    required this.publicKeySpkiBase64,
    required this.publicKeyFingerprintSha256,
    required this.backedByStrongBoxOrSecureEnclave,
    required this.storageBackend,
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final String keyAlias;
  final String algorithm;
  final String publicKeySpkiBase64;
  final String publicKeyFingerprintSha256;
  final bool backedByStrongBoxOrSecureEnclave;
  final String storageBackend;
  final String? errorCode;
  final String? errorMessage;
}

/// Yêu cầu thực thi lệnh BLE Challenge–Response chống replay với hộp IoT Tier-2.
class Tier2BleCommandRequest {
  Tier2BleCommandRequest({
    required this.bookingId,
    required this.vehicleId,
    required this.iotBoxId,
    required this.command,
    required this.offlineAccessToken,
    required this.keyAlias,
    this.allowMockVehicleBox = true,
  });

  final String bookingId;
  final String vehicleId;
  final String iotBoxId;
  final Tier2BleCommand command;
  final String offlineAccessToken;
  final String keyAlias;
  final bool allowMockVehicleBox;
}

/// Kết quả thực thi lệnh BLE Tier-2 kèm trạng thái cửa, điện áp ắc-quy và chữ ký ACK từ hộp IoT.
class Tier2BleCommandResult {
  Tier2BleCommandResult({
    required this.success,
    required this.doorLocked,
    required this.batteryVolts,
    required this.boxAckSignatureBase64,
    required this.latencyMs,
    required this.usedFallbackMock,
    this.errorCode,
    this.errorMessage,
    this.monotonicTimestampMs = 0,
    this.adapterName = '',
  });

  final bool success;
  final bool doorLocked;
  final double batteryVolts;
  final String boxAckSignatureBase64;
  final int latencyMs;
  final bool usedFallbackMock;
  final String? errorCode;
  final String? errorMessage;
  final int monotonicTimestampMs;
  final String adapterName;
}

/// Yêu cầu ký số biên bản trả xe Offline dưới tầng hầm bằng khóa phần cứng chống chối bỏ.
class OfflineHandoverSignRequest {
  OfflineHandoverSignRequest({
    required this.bookingId,
    required this.keyAlias,
    required this.payloadSha256,
    required this.monotonicTimestampMs,
  });

  final String bookingId;
  final String keyAlias;
  final String payloadSha256;
  final int monotonicTimestampMs;
}

/// Kết quả ký số biên bản trả xe Offline dưới tầng hầm để Backend đối chiếu khi đồng bộ.
class OfflineHandoverSignResult {
  OfflineHandoverSignResult({
    required this.success,
    required this.bookingId,
    required this.keyAlias,
    required this.algorithm,
    required this.signatureBase64,
    required this.publicKeySpkiBase64,
    required this.publicKeyFingerprintSha256,
    required this.signedPayloadHashSha256,
    required this.monotonicTimestampMs,
    required this.backedByStrongBoxOrSecureEnclave,
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final String bookingId;
  final String keyAlias;
  final String algorithm;
  final String signatureBase64;
  final String publicKeySpkiBase64;
  final String publicKeyFingerprintSha256;
  final String signedPayloadHashSha256;
  final int monotonicTimestampMs;
  final bool backedByStrongBoxOrSecureEnclave;
  final String? errorCode;
  final String? errorMessage;
}

@HostApi()
abstract class KeyAccessHostApi {
  KeyAccessCapability getKeyAccessCapability();

  KeyAccessCapability getCapability();

  @async
  KeyboxPinSessionResult prepareKeyboxPinSession(
    KeyboxPinSessionRequest request,
  );

  void clearKeyboxSession();

  @async
  HardwareKeyPairResult generateHardwareKeyPair(String keyAlias);

  @async
  BleChallengeSignResult signBleChallenge(BleChallengeSignRequest request);

  @async
  BleHandshakeSpikeResult runBleHandshakeSpike(
    BleHandshakeSpikeRequest request,
  );

  @async
  KeyAccessStubResult requestAccess(KeyAccessStubRequest request);

  @async
  DevicePublicKeyResult exportDevicePublicKey(String keyAlias);

  @async
  Tier2BleCommandResult executeTier2BleCommand(Tier2BleCommandRequest request);

  @async
  OfflineHandoverSignResult signOfflineHandoverPayload(
    OfflineHandoverSignRequest request,
  );
}
