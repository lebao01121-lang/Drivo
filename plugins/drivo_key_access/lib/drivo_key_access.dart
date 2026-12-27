import 'src/key_access_api.g.dart';

export 'src/key_access_api.g.dart';

/// Giao diện chuẩn cho mô hình Keyless phân tầng Drivo:
/// - Tier 0 (MVP): Giao nhận chìa khóa trực tiếp.
/// - Tier 1 (V1.5+): Smart Key-box mã PIN một lần lưu thuần trong RAM + FLAG_SECURE.
/// - Tier 2 (V2.0 Production): Digital Key BLE Challenge–Response với Android Keystore
///   (StrongBox -> TEE) / iOS Secure Enclave (Keychain fallback), hỗ trợ ký biên bản trả xe Offline.
abstract interface class KeyAccessProvider {
  Future<KeyAccessCapability> getKeyAccessCapability();

  Future<KeyAccessCapability> getCapability();

  Future<KeyboxPinSessionResult> prepareKeyboxPinSession(
    KeyboxPinSessionRequest request,
  );

  Future<void> clearKeyboxSession();

  Future<HardwareKeyPairResult> generateHardwareKeyPair(String keyAlias);

  Future<BleChallengeSignResult> signBleChallenge(
    BleChallengeSignRequest request,
  );

  Future<BleHandshakeSpikeResult> runBleHandshakeSpike(
    BleHandshakeSpikeRequest request,
  );

  Future<KeyAccessStubResult> requestAccess(KeyAccessStubRequest request);

  Future<DevicePublicKeyResult> exportDevicePublicKey(String keyAlias);

  Future<Tier2BleCommandResult> executeTier2BleCommand(
    Tier2BleCommandRequest request,
  );

  Future<OfflineHandoverSignResult> signOfflineHandoverPayload(
    OfflineHandoverSignRequest request,
  );
}

/// Lớp bọc Dart chuẩn cho plugin native `drivo_key_access` (V2.0 Production + V1.5 backward-compatible).
class DrivoKeyAccess implements KeyAccessProvider {
  DrivoKeyAccess({KeyAccessHostApi? hostApi})
    : _hostApi = hostApi ?? KeyAccessHostApi();

  final KeyAccessHostApi _hostApi;

  @override
  Future<KeyAccessCapability> getKeyAccessCapability() {
    return _hostApi.getKeyAccessCapability();
  }

  @override
  Future<KeyAccessCapability> getCapability() {
    return _hostApi.getCapability();
  }

  @override
  Future<KeyboxPinSessionResult> prepareKeyboxPinSession(
    KeyboxPinSessionRequest request,
  ) {
    return _hostApi.prepareKeyboxPinSession(request);
  }

  @override
  Future<void> clearKeyboxSession() {
    return _hostApi.clearKeyboxSession();
  }

  @override
  Future<HardwareKeyPairResult> generateHardwareKeyPair(String keyAlias) {
    return _hostApi.generateHardwareKeyPair(keyAlias);
  }

  @override
  Future<BleChallengeSignResult> signBleChallenge(
    BleChallengeSignRequest request,
  ) {
    return _hostApi.signBleChallenge(request);
  }

  @override
  Future<BleHandshakeSpikeResult> runBleHandshakeSpike(
    BleHandshakeSpikeRequest request,
  ) {
    return _hostApi.runBleHandshakeSpike(request);
  }

  @override
  Future<KeyAccessStubResult> requestAccess(KeyAccessStubRequest request) {
    return _hostApi.requestAccess(request);
  }

  @override
  Future<DevicePublicKeyResult> exportDevicePublicKey(String keyAlias) {
    return _hostApi.exportDevicePublicKey(keyAlias);
  }

  @override
  Future<Tier2BleCommandResult> executeTier2BleCommand(
    Tier2BleCommandRequest request,
  ) {
    return _hostApi.executeTier2BleCommand(request);
  }

  @override
  Future<OfflineHandoverSignResult> signOfflineHandoverPayload(
    OfflineHandoverSignRequest request,
  ) {
    return _hostApi.signOfflineHandoverPayload(request);
  }
}
