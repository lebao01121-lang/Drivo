import CryptoKit
import Flutter
import Foundation
import Security

/// Giao thức cầu nối SDK BLE cũ cho Dev Spike Lab (V1.5 backward-compatible).
protocol VendorBleSdkBridge: AnyObject {
  var engineName: String { get }

  func executeHandshake(
    request: BleHandshakeSpikeRequest,
    challengeSigner: (_ challengeNonceBase64: String) -> BleChallengeSignResult
  ) -> BleHandshakeSpikeResult
}

/// Phiên đọc thử thách & trạng thái tức thời từ hộp IoT BLE trên xe (Tier-2 V2.0).
public struct BleChallengeSession {
  public let iotBoxId: String
  public let nonceBase64: String
  public let currentDoorLocked: Bool
  public let batteryVolts: Double
  public let boxPublicKeySpkiBase64: String

  public init(
    iotBoxId: String,
    nonceBase64: String,
    currentDoorLocked: Bool,
    batteryVolts: Double,
    boxPublicKeySpkiBase64: String
  ) {
    self.iotBoxId = iotBoxId
    self.nonceBase64 = nonceBase64
    self.currentDoorLocked = currentDoorLocked
    self.batteryVolts = batteryVolts
    self.boxPublicKeySpkiBase64 = boxPublicKeySpkiBase64
  }
}

/// Gói lệnh đã được ký bằng Secure Enclave / Keychain gửi xuống hộp IoT BLE.
public struct BleSignedCommandPayload {
  public let bookingId: String
  public let vehicleId: String
  public let iotBoxId: String
  public let commandName: String
  public let nonceBase64: String
  public let monotonicTimestampMs: Int64
  public let offlineTokenHashSha256: String
  public let offlineAccessToken: String
  public let clientSignatureBase64: String
  public let devicePublicKeySpkiBase64: String

  public init(
    bookingId: String,
    vehicleId: String,
    iotBoxId: String,
    commandName: String,
    nonceBase64: String,
    monotonicTimestampMs: Int64,
    offlineTokenHashSha256: String,
    offlineAccessToken: String,
    clientSignatureBase64: String,
    devicePublicKeySpkiBase64: String
  ) {
    self.bookingId = bookingId
    self.vehicleId = vehicleId
    self.iotBoxId = iotBoxId
    self.commandName = commandName
    self.nonceBase64 = nonceBase64
    self.monotonicTimestampMs = monotonicTimestampMs
    self.offlineTokenHashSha256 = offlineTokenHashSha256
    self.offlineAccessToken = offlineAccessToken
    self.clientSignatureBase64 = clientSignatureBase64
    self.devicePublicKeySpkiBase64 = devicePublicKeySpkiBase64
  }
}

/// Phản hồi ACK có chữ ký số từ hộp IoT BLE trên xe.
public struct BleBoxAckResponse {
  public let accepted: Bool
  public let doorLocked: Bool
  public let batteryVolts: Double
  public let boxAckPayload: String
  public let boxAckSignatureBase64: String
  public let boxPublicKeySpkiBase64: String
  public let errorCode: String?
  public let errorMessage: String?

  public init(
    accepted: Bool,
    doorLocked: Bool,
    batteryVolts: Double,
    boxAckPayload: String,
    boxAckSignatureBase64: String,
    boxPublicKeySpkiBase64: String,
    errorCode: String? = nil,
    errorMessage: String? = nil
  ) {
    self.accepted = accepted
    self.doorLocked = doorLocked
    self.batteryVolts = batteryVolts
    self.boxAckPayload = boxAckPayload
    self.boxAckSignatureBase64 = boxAckSignatureBase64
    self.boxPublicKeySpkiBase64 = boxPublicKeySpkiBase64
    self.errorCode = errorCode
    self.errorMessage = errorMessage
  }
}

/// Giao thức cầu nối BLE IoT thương mại có thể cắm nóng cho V2.0 Production Tier-2 trên iOS.
public protocol VendorBleIoTAdapter: AnyObject {
  var adapterName: String { get }
  var isMockAdapter: Bool { get }

  func scanAndConnect(iotBoxId: String, vehicleId: String) -> BleChallengeSession
  func sendSignedCommand(_ payload: BleSignedCommandPayload) -> BleBoxAckResponse
}

private final class MockBoxState {
  var doorLocked: Bool = true
  var batteryVolts: Double = 12.6
  var lastMonotonicMs: Int64 = 0
}

/// Hộp IoT BLE mô phỏng tích hợp sẵn trên iOS thực thi đầy đủ Challenge–Response ECDSA P-256 chống replay.
public final class MockBleVehicleBox: VendorBleIoTAdapter {
  public let adapterName = "MockBleVehicleBox (Drivo V2.0 BLE Challenge-Response)"
  public let isMockAdapter = true

  private let lock = NSLock()
  private var boxStates: [String: MockBoxState] = [:]
  private var activeNonces: [String: String] = [:]
  private var consumedNonces: Set<String> = []
  private var cachedBoxKey: SecKey?
  private var cachedBoxSpkiBase64: String = ""

  public init() {}

  private func ensureBoxKeyPair() -> (privateKey: SecKey, spkiBase64: String)? {
    if let existing = cachedBoxKey, !cachedBoxSpkiBase64.isEmpty {
      return (existing, cachedBoxSpkiBase64)
    }
    let attrs: [String: Any] = [
      kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
      kSecAttrKeySizeInBits as String: 256,
    ]
    var err: Unmanaged<CFError>?
    guard
      let key = SecKeyCreateRandomKey(attrs as CFDictionary, &err),
      let spki = DrivoKeyAccessCrypto.exportSpkiBase64(from: key)
    else {
      return nil
    }
    cachedBoxKey = key
    cachedBoxSpkiBase64 = spki
    return (key, spki)
  }

  public func scanAndConnect(iotBoxId: String, vehicleId: String) -> BleChallengeSession {
    lock.lock()
    defer { lock.unlock() }

    let state = boxStates[iotBoxId] ?? {
      let created = MockBoxState()
      boxStates[iotBoxId] = created
      return created
    }()
    var nonceBytes = [UInt8](repeating: 0, count: 32)
    _ = SecRandomCopyBytes(kSecRandomDefault, nonceBytes.count, &nonceBytes)
    let nonceBase64 = Data(nonceBytes).base64EncodedString()
    activeNonces[nonceBase64] = iotBoxId
    let boxSpki = ensureBoxKeyPair()?.spkiBase64 ?? ""

    return BleChallengeSession(
      iotBoxId: iotBoxId,
      nonceBase64: nonceBase64,
      currentDoorLocked: state.doorLocked,
      batteryVolts: state.batteryVolts,
      boxPublicKeySpkiBase64: boxSpki
    )
  }

  public func sendSignedCommand(_ payload: BleSignedCommandPayload) -> BleBoxAckResponse {
    lock.lock()
    defer { lock.unlock() }

    let state = boxStates[payload.iotBoxId] ?? {
      let created = MockBoxState()
      boxStates[payload.iotBoxId] = created
      return created
    }()
    guard let boxPair = ensureBoxKeyPair() else {
      return reject(state, spki: "", code: "BOX_KEY_UNAVAILABLE", message: "Mock IoT box keypair unavailable.")
    }

    let tokenUpper = payload.offlineAccessToken.uppercased()
    if payload.offlineAccessToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return reject(state, spki: boxPair.spkiBase64, code: "INVALID_OFFLINE_TOKEN", message: "Offline access token is blank.")
    }
    if tokenUpper.contains("REVOKED") {
      return reject(state, spki: boxPair.spkiBase64, code: "TOKEN_REVOKED", message: "Offline access token is present on IoT revocation list.")
    }
    if tokenUpper.contains("EXPIRED") {
      return reject(state, spki: boxPair.spkiBase64, code: "TOKEN_EXPIRED", message: "Offline access token has expired.")
    }

    let expectedBox = activeNonces.removeValue(forKey: payload.nonceBase64)
    if expectedBox != payload.iotBoxId || consumedNonces.contains(payload.nonceBase64) {
      return reject(state, spki: boxPair.spkiBase64, code: "REPLAY_NONCE_DETECTED", message: "Challenge nonce missing or already consumed.")
    }
    consumedNonces.insert(payload.nonceBase64)

    if payload.monotonicTimestampMs <= state.lastMonotonicMs {
      return reject(
        state,
        spki: boxPair.spkiBase64,
        code: "MONOTONIC_ROLLBACK_DETECTED",
        message: "Monotonic timestamp must strictly advance for anti-replay protection."
      )
    }

    let canonicalChallenge = DrivoKeyAccessCrypto.buildCanonicalTier2BleChallenge(
      nonceBase64: payload.nonceBase64,
      commandName: payload.commandName,
      monotonicTimestampMs: payload.monotonicTimestampMs,
      offlineTokenHashSha256: payload.offlineTokenHashSha256
    )
    let clientSigOk = DrivoKeyAccessCrypto.verifyEcdsaSpkiSignature(
      spkiBase64: payload.devicePublicKeySpkiBase64,
      payload: canonicalChallenge,
      signatureBase64: payload.clientSignatureBase64
    )
    if !clientSigOk {
      return reject(
        state,
        spki: boxPair.spkiBase64,
        code: "CLIENT_SIGNATURE_INVALID",
        message: "IoT box failed to verify device hardware ECDSA signature."
      )
    }

    state.lastMonotonicMs = payload.monotonicTimestampMs
    switch payload.commandName {
    case "UNLOCK":
      state.doorLocked = false
      state.batteryVolts = 12.6
    case "LOCK":
      state.doorLocked = true
      state.batteryVolts = 12.5
    default:
      break
    }

    let ackPayload =
      "drivo-iot-ack-v2|\(payload.iotBoxId)|\(payload.bookingId)|\(payload.commandName)|" +
      "\(payload.nonceBase64)|\(state.doorLocked)|\(state.batteryVolts)|\(payload.monotonicTimestampMs)"
    var signErr: Unmanaged<CFError>?
    guard
      let ackSig = SecKeyCreateSignature(
        boxPair.privateKey,
        .ecdsaSignatureMessageX962SHA256,
        Data(ackPayload.utf8) as CFData,
        &signErr
      ) as Data?
    else {
      return reject(
        state,
        spki: boxPair.spkiBase64,
        code: "BOX_ACK_SIGN_FAILED",
        message: signErr?.takeRetainedValue().localizedDescription ?? "Mock box ACK signing failed."
      )
    }

    return BleBoxAckResponse(
      accepted: true,
      doorLocked: state.doorLocked,
      batteryVolts: state.batteryVolts,
      boxAckPayload: ackPayload,
      boxAckSignatureBase64: ackSig.base64EncodedString(),
      boxPublicKeySpkiBase64: boxPair.spkiBase64,
      errorCode: nil,
      errorMessage: nil
    )
  }

  private func reject(
    _ state: MockBoxState,
    spki: String,
    code: String,
    message: String
  ) -> BleBoxAckResponse {
    return BleBoxAckResponse(
      accepted: false,
      doorLocked: state.doorLocked,
      batteryVolts: state.batteryVolts,
      boxAckPayload: "",
      boxAckSignatureBase64: "",
      boxPublicKeySpkiBase64: spki,
      errorCode: code,
      errorMessage: message
    )
  }
}

final class SandboxBleHandshakeSimulator: VendorBleSdkBridge {
  let engineName = "SandboxBleHandshakeSimulator (VendorBleSdkBridge — V1.5 Compatible)"

  func executeHandshake(
    request: BleHandshakeSpikeRequest,
    challengeSigner: (_ challengeNonceBase64: String) -> BleChallengeSignResult
  ) -> BleHandshakeSpikeResult {
    let startTime = Date()
    var steps: [BleHandshakeStep] = [.advertise, .connect]

    guard !request.offlineTokenJwt.isEmpty, request.validUntilEpochMs > request.validFromEpochMs else {
      return BleHandshakeSpikeResult(
        success: false,
        deviceId: request.deviceId,
        completedSteps: steps,
        handshakeLatencyMs: max(1, Int64(Date().timeIntervalSince(startTime) * 1000.0)),
        challengeSignatureBase64: "",
        bridgeEngineName: engineName,
        sandboxSimulated: true,
        errorCode: "INVALID_OFFLINE_TOKEN",
        errorMessage: "Offline token or time window is invalid."
      )
    }
    steps.append(.verifyOfflineToken)

    var nonceBytes = [UInt8](repeating: 0, count: 32)
    _ = SecRandomCopyBytes(kSecRandomDefault, nonceBytes.count, &nonceBytes)
    let nonceBase64 = Data(nonceBytes).base64EncodedString()

    let signResult = challengeSigner(nonceBase64)
    guard signResult.success else {
      return BleHandshakeSpikeResult(
        success: false,
        deviceId: request.deviceId,
        completedSteps: steps,
        handshakeLatencyMs: max(1, Int64(Date().timeIntervalSince(startTime) * 1000.0)),
        challengeSignatureBase64: "",
        bridgeEngineName: engineName,
        sandboxSimulated: true,
        errorCode: signResult.errorCode ?? "CHALLENGE_SIGN_FAILED",
        errorMessage: signResult.errorMessage ?? "Secure Enclave challenge signing failed."
      )
    }
    steps.append(.challengeResponse)
    steps.append(.unlockAck)

    return BleHandshakeSpikeResult(
      success: true,
      deviceId: request.deviceId,
      completedSteps: steps,
      handshakeLatencyMs: max(1, Int64(Date().timeIntervalSince(startTime) * 1000.0)),
      challengeSignatureBase64: signResult.signatureBase64,
      bridgeEngineName: engineName,
      sandboxSimulated: true,
      errorCode: nil,
      errorMessage: nil
    )
  }
}

enum DrivoKeyAccessCrypto {
  // Header DER X.509 SPKI chuẩn cho khóa công khai NIST P-256 uncompressed (65 bytes).
  static let p256SpkiHeader: [UInt8] = [
    0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2A, 0x86,
    0x48, 0xCE, 0x3D, 0x02, 0x01, 0x06, 0x08, 0x2A,
    0x86, 0x48, 0xCE, 0x3D, 0x03, 0x01, 0x07, 0x03,
    0x42, 0x00,
  ]

  static func exportSpkiBase64(from privateKey: SecKey) -> String? {
    guard let publicKey = SecKeyCopyPublicKey(privateKey) else { return nil }
    var error: Unmanaged<CFError>?
    guard let rawX963 = SecKeyCopyExternalRepresentation(publicKey, &error) as Data? else {
      return nil
    }
    var spki = Data(p256SpkiHeader)
    spki.append(rawX963)
    return spki.base64EncodedString()
  }

  static func buildCanonicalTier2BleChallenge(
    nonceBase64: String,
    commandName: String,
    monotonicTimestampMs: Int64,
    offlineTokenHashSha256: String
  ) -> String {
    return "drivo-tier2-ble-v2|\(nonceBase64)|\(commandName)|\(monotonicTimestampMs)|\(offlineTokenHashSha256)"
  }

  static func verifyEcdsaSpkiSignature(
    spkiBase64: String,
    payload: String,
    signatureBase64: String
  ) -> Bool {
    guard
      let spkiData = Data(base64Encoded: spkiBase64),
      let sigData = Data(base64Encoded: signatureBase64),
      spkiData.count > p256SpkiHeader.count
    else {
      return false
    }
    let rawX963 = spkiData.subdata(in: p256SpkiHeader.count..<spkiData.count)
    let attrs: [String: Any] = [
      kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
      kSecAttrKeyClass as String: kSecAttrKeyClassPublic,
      kSecAttrKeySizeInBits as String: 256,
    ]
    var keyErr: Unmanaged<CFError>?
    guard let pubKey = SecKeyCreateWithData(rawX963 as CFData, attrs as CFDictionary, &keyErr) else {
      return false
    }
    var verifyErr: Unmanaged<CFError>?
    return SecKeyVerifySignature(
      pubKey,
      .ecdsaSignatureMessageX962SHA256,
      Data(payload.utf8) as CFData,
      sigData as CFData,
      &verifyErr
    )
  }

  static func sha256Hex(_ data: Data) -> String {
    let digest = SHA256.hash(data: data)
    return digest.map { String(format: "%02x", $0) }.joined()
  }
}

private struct ActiveKeyboxSession {
  let bookingId: String
  let vehicleId: String
  let keyboxSerial: String
  var oneTimePin: String
  let validFromEpochMs: Int64
  let validUntilEpochMs: Int64
}

/// Plugin native `drivo_key_access` trên iOS (V2.0 Production + V1.5 backward-compatible):
/// - V1.5 Tier-1 Smart Key-box mã PIN một lần lưu thuần trong RAM.
/// - V2.0 Tier-2 Digital Key BLE: Secure Enclave (Keychain fallback) ECDSA P-256,
///   xuất X.509 SPKI + SHA-256 fingerprint, Challenge–Response anti-replay và ký biên bản trả xe Offline.
public class DrivoKeyAccessPlugin: NSObject, FlutterPlugin, KeyAccessHostApi {
  private static var vendorBleBridge: VendorBleSdkBridge = SandboxBleHandshakeSimulator()
  private static var customVendorBleIoTAdapter: VendorBleIoTAdapter?

  static func registerVendorBleBridge(_ bridge: VendorBleSdkBridge) {
    vendorBleBridge = bridge
  }

  public static func registerVendorBleIoTAdapter(_ adapter: VendorBleIoTAdapter?) {
    customVendorBleIoTAdapter = adapter
  }

  private var activeKeyboxSession: ActiveKeyboxSession?
  private var secureEnclaveFlags: [String: Bool] = [:]
  private var ephemeralFallbackKeys: [String: SecKey] = [:]
  private let mockBleVehicleBox = MockBleVehicleBox()
  private let monotonicLock = NSLock()
  private var lastMonotonicClockMs: Int64 = 0

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = DrivoKeyAccessPlugin()
    KeyAccessHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: instance)
  }

  deinit {
    activeKeyboxSession = nil
  }

  func getKeyAccessCapability() throws -> KeyAccessCapability {
    return KeyAccessCapability(
      activeTier: .tier2BleIotV20,
      isTier1KeyboxReady: true,
      isBleImplemented: true,
      isDevBleSpikeAvailable: true,
      supportsHardwareKeystore: true,
      plannedRoadmapPhase: "V2.0 Production Tier-2 BLE IoT Digital Key + Tier-1 Key-box Fallback",
      notice: "Tier-2 BLE IoT Digital Key (Secure Enclave ECDSA P-256 + foreground CoreBluetooth) & Tier-1 Smart Key-box PIN ready."
    )
  }

  func getCapability() throws -> KeyAccessCapability {
    return try getKeyAccessCapability()
  }

  func prepareKeyboxPinSession(
    request: KeyboxPinSessionRequest
  ) async throws -> KeyboxPinSessionResult {
    let nowMs = Int64(Date().timeIntervalSince1970 * 1000.0)
    guard request.checkinCompleted else {
      return KeyboxPinSessionResult(
        active: false,
        bookingId: request.bookingId,
        keyboxSerial: request.keyboxSerial,
        maskedPinPreview: "",
        remainingSeconds: 0,
        inMemoryOnly: true,
        requiresFlagSecure: true,
        errorCode: "CHECKIN_REQUIRED",
        errorMessage: "Complete 16+ point handover check-in before unlocking Key-box PIN."
      )
    }
    guard request.biometricVerified else {
      return KeyboxPinSessionResult(
        active: false,
        bookingId: request.bookingId,
        keyboxSerial: request.keyboxSerial,
        maskedPinPreview: "",
        remainingSeconds: 0,
        inMemoryOnly: true,
        requiresFlagSecure: true,
        errorCode: "BIOMETRIC_REQUIRED",
        errorMessage: "Biometric re-authentication is required to reveal Key-box PIN."
      )
    }
    guard !request.oneTimePin.isEmpty, request.validUntilEpochMs > nowMs else {
      return KeyboxPinSessionResult(
        active: false,
        bookingId: request.bookingId,
        keyboxSerial: request.keyboxSerial,
        maskedPinPreview: "",
        remainingSeconds: 0,
        inMemoryOnly: true,
        requiresFlagSecure: true,
        errorCode: "PIN_EXPIRED_OR_EMPTY",
        errorMessage: "One-time Key-box PIN is empty or outside its valid time window."
      )
    }

    activeKeyboxSession = ActiveKeyboxSession(
      bookingId: request.bookingId,
      vehicleId: request.vehicleId,
      keyboxSerial: request.keyboxSerial,
      oneTimePin: request.oneTimePin,
      validFromEpochMs: request.validFromEpochMs,
      validUntilEpochMs: request.validUntilEpochMs
    )

    let suffix = request.oneTimePin.count >= 2 ? String(request.oneTimePin.suffix(2)) : "**"
    let remainingSec = max(0, (request.validUntilEpochMs - nowMs) / 1000)
    return KeyboxPinSessionResult(
      active: true,
      bookingId: request.bookingId,
      keyboxSerial: request.keyboxSerial,
      maskedPinPreview: "••••\(suffix)",
      remainingSeconds: remainingSec,
      inMemoryOnly: true,
      requiresFlagSecure: true,
      errorCode: nil,
      errorMessage: nil
    )
  }

  func clearKeyboxSession() throws {
    activeKeyboxSession = nil
  }

  func generateHardwareKeyPair(keyAlias: String) async throws -> HardwareKeyPairResult {
    return ensureKeyPairSync(rawAlias: keyAlias)
  }

  func signBleChallenge(request: BleChallengeSignRequest) async throws -> BleChallengeSignResult {
    return signBleChallengeSync(request: request)
  }

  func runBleHandshakeSpike(
    request: BleHandshakeSpikeRequest
  ) async throws -> BleHandshakeSpikeResult {
    guard request.devModeAuthorized else {
      return BleHandshakeSpikeResult(
        success: false,
        deviceId: request.deviceId,
        completedSteps: [],
        handshakeLatencyMs: 0,
        challengeSignatureBase64: "",
        bridgeEngineName: Self.vendorBleBridge.engineName,
        sandboxSimulated: true,
        errorCode: "BLE_SPIKE_DEV_ONLY",
        errorMessage: "BLE handshake spike is restricted to Dev Spike Lab (env == dev)."
      )
    }

    return Self.vendorBleBridge.executeHandshake(request: request) { nonceBase64 in
      return self.signBleChallengeSync(
        request: BleChallengeSignRequest(
          keyAlias: request.keyAlias,
          bookingId: request.bookingId,
          deviceId: request.deviceId,
          vehicleId: request.vehicleId,
          validFromEpochMs: request.validFromEpochMs,
          validUntilEpochMs: request.validUntilEpochMs,
          challengeNonceBase64: nonceBase64,
          offlineTokenJwt: request.offlineTokenJwt
        )
      )
    }
  }

  func requestAccess(request: KeyAccessStubRequest) async throws -> KeyAccessStubResult {
    switch request.requestedTier {
    case .tier1KeyboxPinV15:
      return KeyAccessStubResult(
        supported: true,
        errorCode: "OK",
        message: "Use prepareKeyboxPinSession() after biometric auth & 16+ pt check-in for Tier-1 Key-box PIN."
      )
    case .tier2BleIotV20:
      return KeyAccessStubResult(
        supported: true,
        errorCode: "OK",
        message: "Use exportDevicePublicKey() and executeTier2BleCommand() for V2.0 Tier-2 BLE Digital Key."
      )
    case .tier0ManualHandover:
      return KeyAccessStubResult(
        supported: true,
        errorCode: "OK",
        message: "Tier-0 manual handover uses physical key exchange with 16+ point handover evidence."
      )
    }
  }

  func exportDevicePublicKey(keyAlias: String) async throws -> DevicePublicKeyResult {
    let ensured = ensureKeyPairSync(rawAlias: keyAlias)
    guard
      ensured.success,
      let spkiData = Data(base64Encoded: ensured.publicKeySpkiBase64),
      !spkiData.isEmpty
    else {
      return DevicePublicKeyResult(
        success: false,
        keyAlias: ensured.keyAlias,
        algorithm: ensured.algorithm,
        publicKeySpkiBase64: "",
        publicKeyFingerprintSha256: "",
        backedByStrongBoxOrSecureEnclave: false,
        storageBackend: ensured.storageBackend,
        errorCode: ensured.errorCode ?? "KEY_EXPORT_FAILED",
        errorMessage: ensured.errorMessage ?? "Unable to export ECDSA P-256 device public key."
      )
    }

    return DevicePublicKeyResult(
      success: true,
      keyAlias: ensured.keyAlias,
      algorithm: ensured.algorithm,
      publicKeySpkiBase64: ensured.publicKeySpkiBase64,
      publicKeyFingerprintSha256: DrivoKeyAccessCrypto.sha256Hex(spkiData),
      backedByStrongBoxOrSecureEnclave: ensured.backedByStrongBoxOrSecureEnclave,
      storageBackend: ensured.storageBackend,
      errorCode: nil,
      errorMessage: nil
    )
  }

  func executeTier2BleCommand(
    request: Tier2BleCommandRequest
  ) async throws -> Tier2BleCommandResult {
    let startedAt = Date()
    let monotonicMs = nextMonotonicTimestampMs()

    if
      request.bookingId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
      request.vehicleId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
      request.iotBoxId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
      request.offlineAccessToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    {
      return Tier2BleCommandResult(
        success: false,
        doorLocked: true,
        batteryVolts: 0.0,
        boxAckSignatureBase64: "",
        latencyMs: elapsedMillis(since: startedAt),
        usedFallbackMock: false,
        errorCode: "INVALID_BLE_REQUEST",
        errorMessage: "bookingId, vehicleId, iotBoxId, and offlineAccessToken are required.",
        monotonicTimestampMs: monotonicMs,
        adapterName: "None"
      )
    }

    let adapter: VendorBleIoTAdapter
    if let custom = Self.customVendorBleIoTAdapter {
      adapter = custom
    } else if request.allowMockVehicleBox {
      adapter = mockBleVehicleBox
    } else {
      return Tier2BleCommandResult(
        success: false,
        doorLocked: true,
        batteryVolts: 0.0,
        boxAckSignatureBase64: "",
        latencyMs: elapsedMillis(since: startedAt),
        usedFallbackMock: false,
        errorCode: "BLE_VENDOR_ADAPTER_REQUIRED",
        errorMessage: "No physical VendorBleIoTAdapter registered and allowMockVehicleBox is false.",
        monotonicTimestampMs: monotonicMs,
        adapterName: "Unregistered"
      )
    }

    let ensuredKey = ensureKeyPairSync(rawAlias: request.keyAlias)
    guard ensuredKey.success, let privateKey = lookupPrivateKey(alias: ensuredKey.keyAlias) else {
      return Tier2BleCommandResult(
        success: false,
        doorLocked: true,
        batteryVolts: 0.0,
        boxAckSignatureBase64: "",
        latencyMs: elapsedMillis(since: startedAt),
        usedFallbackMock: adapter.isMockAdapter,
        errorCode: ensuredKey.errorCode ?? "HARDWARE_KEY_UNAVAILABLE",
        errorMessage: ensuredKey.errorMessage ?? "Hardware signing key unavailable.",
        monotonicTimestampMs: monotonicMs,
        adapterName: adapter.adapterName
      )
    }

    let session = adapter.scanAndConnect(iotBoxId: request.iotBoxId, vehicleId: request.vehicleId)
    let commandName = canonicalCommandName(request.command)
    let offlineTokenHash = DrivoKeyAccessCrypto.sha256Hex(Data(request.offlineAccessToken.utf8))
    let canonicalChallenge = DrivoKeyAccessCrypto.buildCanonicalTier2BleChallenge(
      nonceBase64: session.nonceBase64,
      commandName: commandName,
      monotonicTimestampMs: monotonicMs,
      offlineTokenHashSha256: offlineTokenHash
    )

    var signError: Unmanaged<CFError>?
    guard
      let clientSig = SecKeyCreateSignature(
        privateKey,
        .ecdsaSignatureMessageX962SHA256,
        Data(canonicalChallenge.utf8) as CFData,
        &signError
      ) as Data?
    else {
      return Tier2BleCommandResult(
        success: false,
        doorLocked: session.currentDoorLocked,
        batteryVolts: session.batteryVolts,
        boxAckSignatureBase64: "",
        latencyMs: elapsedMillis(since: startedAt),
        usedFallbackMock: adapter.isMockAdapter,
        errorCode: "SIGN_FAILED",
        errorMessage: signError?.takeRetainedValue().localizedDescription ?? "Hardware challenge signing failed.",
        monotonicTimestampMs: monotonicMs,
        adapterName: adapter.adapterName
      )
    }

    let ack = adapter.sendSignedCommand(
      BleSignedCommandPayload(
        bookingId: request.bookingId,
        vehicleId: request.vehicleId,
        iotBoxId: request.iotBoxId,
        commandName: commandName,
        nonceBase64: session.nonceBase64,
        monotonicTimestampMs: monotonicMs,
        offlineTokenHashSha256: offlineTokenHash,
        offlineAccessToken: request.offlineAccessToken,
        clientSignatureBase64: clientSig.base64EncodedString(),
        devicePublicKeySpkiBase64: ensuredKey.publicKeySpkiBase64
      )
    )

    guard ack.accepted else {
      return Tier2BleCommandResult(
        success: false,
        doorLocked: ack.doorLocked,
        batteryVolts: ack.batteryVolts,
        boxAckSignatureBase64: ack.boxAckSignatureBase64,
        latencyMs: elapsedMillis(since: startedAt),
        usedFallbackMock: adapter.isMockAdapter,
        errorCode: ack.errorCode ?? "IOT_BOX_REJECTED_COMMAND",
        errorMessage: ack.errorMessage ?? "Vehicle IoT box rejected Tier-2 BLE command.",
        monotonicTimestampMs: monotonicMs,
        adapterName: adapter.adapterName
      )
    }

    let ackValid = DrivoKeyAccessCrypto.verifyEcdsaSpkiSignature(
      spkiBase64: ack.boxPublicKeySpkiBase64,
      payload: ack.boxAckPayload,
      signatureBase64: ack.boxAckSignatureBase64
    )
    guard ackValid else {
      return Tier2BleCommandResult(
        success: false,
        doorLocked: session.currentDoorLocked,
        batteryVolts: session.batteryVolts,
        boxAckSignatureBase64: "",
        latencyMs: elapsedMillis(since: startedAt),
        usedFallbackMock: adapter.isMockAdapter,
        errorCode: "BOX_ACK_SIGNATURE_INVALID",
        errorMessage: "Vehicle IoT box ACK signature failed cryptographic verification.",
        monotonicTimestampMs: monotonicMs,
        adapterName: adapter.adapterName
      )
    }

    return Tier2BleCommandResult(
      success: true,
      doorLocked: ack.doorLocked,
      batteryVolts: ack.batteryVolts,
      boxAckSignatureBase64: ack.boxAckSignatureBase64,
      latencyMs: elapsedMillis(since: startedAt),
      usedFallbackMock: adapter.isMockAdapter,
      errorCode: nil,
      errorMessage: nil,
      monotonicTimestampMs: monotonicMs,
      adapterName: adapter.adapterName
    )
  }

  func signOfflineHandoverPayload(
    request: OfflineHandoverSignRequest
  ) async throws -> OfflineHandoverSignResult {
    if
      request.bookingId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
      request.payloadSha256.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
      request.monotonicTimestampMs <= 0
    {
      return OfflineHandoverSignResult(
        success: false,
        bookingId: request.bookingId,
        keyAlias: request.keyAlias,
        algorithm: "SHA256withECDSA",
        signatureBase64: "",
        publicKeySpkiBase64: "",
        publicKeyFingerprintSha256: "",
        signedPayloadHashSha256: "",
        monotonicTimestampMs: request.monotonicTimestampMs,
        backedByStrongBoxOrSecureEnclave: false,
        errorCode: "INVALID_HANDOVER_PAYLOAD",
        errorMessage: "bookingId, payloadSha256, and positive monotonicTimestampMs are required."
      )
    }

    let ensured = ensureKeyPairSync(rawAlias: request.keyAlias)
    guard
      ensured.success,
      let privateKey = lookupPrivateKey(alias: ensured.keyAlias),
      let spkiData = Data(base64Encoded: ensured.publicKeySpkiBase64)
    else {
      return OfflineHandoverSignResult(
        success: false,
        bookingId: request.bookingId,
        keyAlias: request.keyAlias,
        algorithm: "SHA256withECDSA",
        signatureBase64: "",
        publicKeySpkiBase64: "",
        publicKeyFingerprintSha256: "",
        signedPayloadHashSha256: "",
        monotonicTimestampMs: request.monotonicTimestampMs,
        backedByStrongBoxOrSecureEnclave: false,
        errorCode: ensured.errorCode ?? "KEYPAIR_UNAVAILABLE",
        errorMessage: ensured.errorMessage ?? "Hardware keypair unavailable."
      )
    }

    let canonicalHandover =
      "drivo-offline-handover-v2|\(request.bookingId)|\(request.payloadSha256)|\(request.monotonicTimestampMs)"
    let payloadData = Data(canonicalHandover.utf8)
    let signedHashHex = DrivoKeyAccessCrypto.sha256Hex(payloadData)
    let pubFingerprint = DrivoKeyAccessCrypto.sha256Hex(spkiData)

    var signError: Unmanaged<CFError>?
    guard
      let signature = SecKeyCreateSignature(
        privateKey,
        .ecdsaSignatureMessageX962SHA256,
        payloadData as CFData,
        &signError
      ) as Data?
    else {
      return OfflineHandoverSignResult(
        success: false,
        bookingId: request.bookingId,
        keyAlias: ensured.keyAlias,
        algorithm: "SHA256withECDSA",
        signatureBase64: "",
        publicKeySpkiBase64: ensured.publicKeySpkiBase64,
        publicKeyFingerprintSha256: pubFingerprint,
        signedPayloadHashSha256: signedHashHex,
        monotonicTimestampMs: request.monotonicTimestampMs,
        backedByStrongBoxOrSecureEnclave: ensured.backedByStrongBoxOrSecureEnclave,
        errorCode: "HANDOVER_SIGN_FAILED",
        errorMessage: signError?.takeRetainedValue().localizedDescription ?? "Failed to sign offline handover payload."
      )
    }

    return OfflineHandoverSignResult(
      success: true,
      bookingId: request.bookingId,
      keyAlias: ensured.keyAlias,
      algorithm: "SHA256withECDSA",
      signatureBase64: signature.base64EncodedString(),
      publicKeySpkiBase64: ensured.publicKeySpkiBase64,
      publicKeyFingerprintSha256: pubFingerprint,
      signedPayloadHashSha256: signedHashHex,
      monotonicTimestampMs: request.monotonicTimestampMs,
      backedByStrongBoxOrSecureEnclave: ensured.backedByStrongBoxOrSecureEnclave,
      errorCode: nil,
      errorMessage: nil
    )
  }

  private func canonicalCommandName(_ command: Tier2BleCommand) -> String {
    switch command {
    case .unlock:
      return "UNLOCK"
    case .lock:
      return "LOCK"
    case .status:
      return "STATUS"
    }
  }

  private func nextMonotonicTimestampMs() -> Int64 {
    monotonicLock.lock()
    defer { monotonicLock.unlock() }
    let uptimeMs = max(1, Int64(ProcessInfo.processInfo.systemUptime * 1000.0))
    if uptimeMs > lastMonotonicClockMs {
      lastMonotonicClockMs = uptimeMs
    } else {
      lastMonotonicClockMs += 1
    }
    return lastMonotonicClockMs
  }

  private func elapsedMillis(since startedAt: Date) -> Int64 {
    return max(1, Int64(Date().timeIntervalSince(startedAt) * 1000.0))
  }

  private func tagData(for alias: String) -> Data {
    return Data("vn.drivo.keyaccess.\(alias)".utf8)
  }

  private func lookupPrivateKey(alias: String) -> SecKey? {
    if let ephemeral = ephemeralFallbackKeys[alias] {
      return ephemeral
    }
    let query: [String: Any] = [
      kSecClass as String: kSecClassKey,
      kSecAttrApplicationTag as String: tagData(for: alias),
      kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
      kSecReturnRef as String: true,
    ]
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecSuccess, let ref = item {
      return (ref as! SecKey)
    }
    return nil
  }

  private func ensureKeyPairSync(rawAlias: String) -> HardwareKeyPairResult {
    let alias = rawAlias.isEmpty ? "drivo_tier2_ble_default" : rawAlias
    if let existing = lookupPrivateKey(alias: alias),
      let spki = DrivoKeyAccessCrypto.exportSpkiBase64(from: existing)
    {
      let isSe = secureEnclaveFlags[alias] ?? false
      return HardwareKeyPairResult(
        success: true,
        keyAlias: alias,
        algorithm: "ECDSA_P256",
        publicKeySpkiBase64: spki,
        backedByStrongBoxOrSecureEnclave: isSe,
        storageBackend: isSe ? "iOS Secure Enclave (ECDSA P-256)" : "iOS Keychain (ECDSA P-256)",
        errorCode: nil,
        errorMessage: nil
      )
    }

    let tag = tagData(for: alias)
    var accessError: Unmanaged<CFError>?
    if let accessControl = SecAccessControlCreateWithFlags(
      kCFAllocatorDefault,
      kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
      .privateKeyUsage,
      &accessError
    ) {
      let seAttrs: [String: Any] = [
        kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
        kSecAttrKeySizeInBits as String: 256,
        kSecAttrTokenID as String: kSecAttrTokenIDSecureEnclave,
        kSecPrivateKeyAttrs as String: [
          kSecAttrIsPermanent as String: true,
          kSecAttrApplicationTag as String: tag,
          kSecAttrAccessControl as String: accessControl,
        ],
      ]
      var seError: Unmanaged<CFError>?
      if let seKey = SecKeyCreateRandomKey(seAttrs as CFDictionary, &seError),
        let spki = DrivoKeyAccessCrypto.exportSpkiBase64(from: seKey)
      {
        secureEnclaveFlags[alias] = true
        return HardwareKeyPairResult(
          success: true,
          keyAlias: alias,
          algorithm: "ECDSA_P256",
          publicKeySpkiBase64: spki,
          backedByStrongBoxOrSecureEnclave: true,
          storageBackend: "iOS Secure Enclave (ECDSA P-256)",
          errorCode: nil,
          errorMessage: nil
        )
      }
    }

    // Fallback Keychain (hoạt động trên iOS Simulator / thiết bị không có Secure Enclave).
    let kcAttrs: [String: Any] = [
      kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
      kSecAttrKeySizeInBits as String: 256,
      kSecPrivateKeyAttrs as String: [
        kSecAttrIsPermanent as String: true,
        kSecAttrApplicationTag as String: tag,
        kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
      ],
    ]
    var kcError: Unmanaged<CFError>?
    if let kcKey = SecKeyCreateRandomKey(kcAttrs as CFDictionary, &kcError),
      let spki = DrivoKeyAccessCrypto.exportSpkiBase64(from: kcKey)
    {
      secureEnclaveFlags[alias] = false
      return HardwareKeyPairResult(
        success: true,
        keyAlias: alias,
        algorithm: "ECDSA_P256",
        publicKeySpkiBase64: spki,
        backedByStrongBoxOrSecureEnclave: false,
        storageBackend: "iOS Keychain (ECDSA P-256)",
        errorCode: nil,
        errorMessage: nil
      )
    }

    // Fallback tạm trong RAM khi chạy CI không có Keychain sharing entitlement.
    let memAttrs: [String: Any] = [
      kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
      kSecAttrKeySizeInBits as String: 256,
    ]
    var memError: Unmanaged<CFError>?
    if let memKey = SecKeyCreateRandomKey(memAttrs as CFDictionary, &memError),
      let spki = DrivoKeyAccessCrypto.exportSpkiBase64(from: memKey)
    {
      ephemeralFallbackKeys[alias] = memKey
      secureEnclaveFlags[alias] = false
      return HardwareKeyPairResult(
        success: true,
        keyAlias: alias,
        algorithm: "ECDSA_P256",
        publicKeySpkiBase64: spki,
        backedByStrongBoxOrSecureEnclave: false,
        storageBackend: "In-Memory ECDSA P-256 Fallback (Simulator/CI)",
        errorCode: nil,
        errorMessage: nil
      )
    }

    return HardwareKeyPairResult(
      success: false,
      keyAlias: alias,
      algorithm: "ECDSA_P256",
      publicKeySpkiBase64: "",
      backedByStrongBoxOrSecureEnclave: false,
      storageBackend: "Unavailable",
      errorCode: "KEYGEN_FAILED",
      errorMessage: "Failed to generate ECDSA P-256 keypair."
    )
  }

  private func signBleChallengeSync(request: BleChallengeSignRequest) -> BleChallengeSignResult {
    let nowMs = Int64(Date().timeIntervalSince1970 * 1000.0)
    guard request.validUntilEpochMs > request.validFromEpochMs, nowMs <= request.validUntilEpochMs else {
      return BleChallengeSignResult(
        success: false,
        keyAlias: request.keyAlias,
        algorithm: "SHA256withECDSA",
        signatureBase64: "",
        signedPayloadHashSha256: "",
        signedAtEpochMs: nowMs,
        backedByStrongBoxOrSecureEnclave: false,
        errorCode: "OFFLINE_TOKEN_EXPIRED",
        errorMessage: "BLE offline token window is invalid or expired."
      )
    }

    let ensured = ensureKeyPairSync(rawAlias: request.keyAlias)
    guard ensured.success, let privateKey = lookupPrivateKey(alias: ensured.keyAlias) else {
      return BleChallengeSignResult(
        success: false,
        keyAlias: request.keyAlias,
        algorithm: "SHA256withECDSA",
        signatureBase64: "",
        signedPayloadHashSha256: "",
        signedAtEpochMs: nowMs,
        backedByStrongBoxOrSecureEnclave: false,
        errorCode: ensured.errorCode ?? "KEYPAIR_UNAVAILABLE",
        errorMessage: ensured.errorMessage ?? "Hardware keypair unavailable."
      )
    }

    let tokenHash: String
    if let jwt = request.offlineTokenJwt, !jwt.isEmpty {
      tokenHash = DrivoKeyAccessCrypto.sha256Hex(Data(jwt.utf8))
    } else {
      tokenHash = "none"
    }

    let canonicalPayload =
      "drivo-ble-v2|\(request.bookingId)|\(request.deviceId)|\(request.vehicleId)|" +
      "\(request.validFromEpochMs)|\(request.validUntilEpochMs)|" +
      "\(request.challengeNonceBase64)|\(tokenHash)"
    let payloadData = Data(canonicalPayload.utf8)
    let payloadHashHex = DrivoKeyAccessCrypto.sha256Hex(payloadData)

    var signError: Unmanaged<CFError>?
    guard
      let signature = SecKeyCreateSignature(
        privateKey,
        .ecdsaSignatureMessageX962SHA256,
        payloadData as CFData,
        &signError
      ) as Data?
    else {
      return BleChallengeSignResult(
        success: false,
        keyAlias: ensured.keyAlias,
        algorithm: "SHA256withECDSA",
        signatureBase64: "",
        signedPayloadHashSha256: payloadHashHex,
        signedAtEpochMs: nowMs,
        backedByStrongBoxOrSecureEnclave: false,
        errorCode: "SIGN_FAILED",
        errorMessage: signError?.takeRetainedValue().localizedDescription ?? "ECDSA signing failed."
      )
    }

    return BleChallengeSignResult(
      success: true,
      keyAlias: ensured.keyAlias,
      algorithm: "SHA256withECDSA",
      signatureBase64: signature.base64EncodedString(),
      signedPayloadHashSha256: payloadHashHex,
      signedAtEpochMs: nowMs,
      backedByStrongBoxOrSecureEnclave: ensured.backedByStrongBoxOrSecureEnclave,
      errorCode: nil,
      errorMessage: nil
    )
  }
}
