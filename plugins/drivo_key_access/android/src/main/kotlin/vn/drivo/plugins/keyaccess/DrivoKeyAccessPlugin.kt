package vn.drivo.plugins.keyaccess

import android.Manifest
import android.bluetooth.BluetoothManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.engine.plugins.FlutterPlugin
import java.security.KeyFactory
import java.security.KeyPair
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.MessageDigest
import java.security.PrivateKey
import java.security.SecureRandom
import java.security.Signature
import java.security.spec.ECGenParameterSpec
import java.security.spec.X509EncodedKeySpec
import java.util.Locale
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicReference
import kotlin.math.max

/**
 * Giao diện cầu nối SDK BLE cũ cho Dev Spike Lab (V1.5 backward-compatible).
 */
interface VendorBleSdkBridge {
    val engineName: String

    fun executeHandshake(
        request: BleHandshakeSpikeRequest,
        challengeSigner: (challengeNonceBase64: String) -> BleChallengeSignResult,
    ): BleHandshakeSpikeResult
}

/**
 * Phiên đọc thử thách & trạng thái tức thời từ hộp IoT BLE trên xe (Tier-2 V2.0).
 */
data class BleChallengeSession(
    val iotBoxId: String,
    val nonceBase64: String,
    val currentDoorLocked: Boolean,
    val batteryVolts: Double,
    val boxPublicKeySpkiBase64: String,
)

/**
 * Gói lệnh đã được ký bằng khóa phần cứng gửi xuống hộp IoT BLE.
 */
data class BleSignedCommandPayload(
    val bookingId: String,
    val vehicleId: String,
    val iotBoxId: String,
    val command: Tier2BleCommand,
    val nonceBase64: String,
    val monotonicTimestampMs: Long,
    val offlineTokenHashSha256: String,
    val offlineAccessToken: String,
    val clientSignatureBase64: String,
    val devicePublicKeySpkiBase64: String,
)

/**
 * Phản hồi ACK có chữ ký số từ hộp IoT BLE trên xe sau khi xác thực lệnh.
 */
data class BleBoxAckResponse(
    val accepted: Boolean,
    val doorLocked: Boolean,
    val batteryVolts: Double,
    val boxAckPayload: String,
    val boxAckSignatureBase64: String,
    val boxPublicKeySpkiBase64: String,
    val errorCode: String? = null,
    val errorMessage: String? = null,
)

/**
 * Giao diện cầu nối BLE IoT thương mại có thể cắm nóng (pluggable) cho V2.0 Production Tier-2.
 * Hỗ trợ tích hợp SDK vendor hộp IoT (hoặc universal_ble) mà không thay đổi Pigeon/Dart.
 */
interface VendorBleIoTAdapter {
    val adapterName: String
    val isMockAdapter: Boolean

    fun scanAndConnect(
        iotBoxId: String,
        vehicleId: String,
    ): BleChallengeSession

    fun sendSignedCommand(
        payload: BleSignedCommandPayload,
    ): BleBoxAckResponse
}

private data class MockBoxState(
    @Volatile var doorLocked: Boolean = true,
    @Volatile var batteryVolts: Double = 12.6,
    @Volatile var lastMonotonicMs: Long = 0L,
)

/**
 * Hộp IoT BLE mô phỏng tích hợp sẵn thực thi đầy đủ giao thức Challenge–Response chống replay:
 * 1) Quét encrypted beacon theo iotBoxId -> kết nối -> đọc nonce 32-byte + doorLocked + batteryVolts.
 * 2) Kiểm tra chống replay (nonce 1 lần + monotonicTimestampMs tăng nghiêm ngặt) & trạng thái OfflineAccessToken.
 * 3) Xác minh chữ ký ECDSA P-256 phần cứng của thiết bị thuê xe.
 * 4) Cập nhật trạng thái chốt cửa và ký ACK bằng cặp khóa ECDSA P-256 riêng của hộp IoT.
 */
class MockBleVehicleBox : VendorBleIoTAdapter {
    override val adapterName: String = "MockBleVehicleBox (Drivo V2.0 BLE Challenge-Response)"
    override val isMockAdapter: Boolean = true

    private val secureRandom = SecureRandom()
    private val boxStates = ConcurrentHashMap<String, MockBoxState>()
    private val activeNonces = ConcurrentHashMap<String, String>()
    private val consumedNonces = ConcurrentHashMap.newKeySet<String>()

    private val boxKeyPair: KeyPair by lazy {
        val kpg = KeyPairGenerator.getInstance("EC")
        kpg.initialize(ECGenParameterSpec("secp256r1"))
        kpg.generateKeyPair()
    }

    private val boxPublicKeySpkiBase64: String by lazy {
        Base64.encodeToString(boxKeyPair.public.encoded, Base64.NO_WRAP)
    }

    override fun scanAndConnect(
        iotBoxId: String,
        vehicleId: String,
    ): BleChallengeSession {
        val state = boxStates.computeIfAbsent(iotBoxId) { MockBoxState() }
        val nonceBytes = ByteArray(32)
        secureRandom.nextBytes(nonceBytes)
        val nonceBase64 = Base64.encodeToString(nonceBytes, Base64.NO_WRAP)
        activeNonces[nonceBase64] = iotBoxId
        return BleChallengeSession(
            iotBoxId = iotBoxId,
            nonceBase64 = nonceBase64,
            currentDoorLocked = state.doorLocked,
            batteryVolts = state.batteryVolts,
            boxPublicKeySpkiBase64 = boxPublicKeySpkiBase64,
        )
    }

    override fun sendSignedCommand(
        payload: BleSignedCommandPayload,
    ): BleBoxAckResponse {
        val state = boxStates.computeIfAbsent(payload.iotBoxId) { MockBoxState() }

        val tokenUpper = payload.offlineAccessToken.uppercase(Locale.US)
        if (payload.offlineAccessToken.isBlank()) {
            return reject(state, "INVALID_OFFLINE_TOKEN", "Offline access token is blank.")
        }
        if (tokenUpper.contains("REVOKED")) {
            return reject(state, "TOKEN_REVOKED", "Offline access token is present on IoT revocation list.")
        }
        if (tokenUpper.contains("EXPIRED")) {
            return reject(state, "TOKEN_EXPIRED", "Offline access token has expired.")
        }

        // Chống replay: nonce phải tồn tại đúng cho iotBoxId này và chưa từng được tiêu thụ.
        val expectedBox = activeNonces.remove(payload.nonceBase64)
        if (expectedBox != payload.iotBoxId || !consumedNonces.add(payload.nonceBase64)) {
            return reject(state, "REPLAY_NONCE_DETECTED", "Challenge nonce missing or already consumed.")
        }

        // Chống tua ngược đồng hồ đơn điệu.
        synchronized(state) {
            if (payload.monotonicTimestampMs <= state.lastMonotonicMs) {
                return reject(
                    state,
                    "MONOTONIC_ROLLBACK_DETECTED",
                    "Monotonic timestamp must strictly advance for anti-replay protection.",
                )
            }

            // Xác minh chữ ký ECDSA P-256 do Android Keystore / phần cứng tạo ra.
            val canonicalChallenge = buildCanonicalTier2BleChallenge(
                nonceBase64 = payload.nonceBase64,
                command = payload.command,
                monotonicTimestampMs = payload.monotonicTimestampMs,
                offlineTokenHashSha256 = payload.offlineTokenHashSha256,
            )
            val verifiedClientSig = verifyEcdsaSpkiSignature(
                spkiBase64 = payload.devicePublicKeySpkiBase64,
                payload = canonicalChallenge,
                signatureBase64 = payload.clientSignatureBase64,
            )
            if (!verifiedClientSig) {
                return reject(
                    state,
                    "CLIENT_SIGNATURE_INVALID",
                    "IoT box failed to verify device hardware ECDSA signature.",
                )
            }

            state.lastMonotonicMs = payload.monotonicTimestampMs
            when (payload.command) {
                Tier2BleCommand.UNLOCK -> {
                    state.doorLocked = false
                    state.batteryVolts = 12.6
                }
                Tier2BleCommand.LOCK -> {
                    state.doorLocked = true
                    state.batteryVolts = 12.5
                }
                Tier2BleCommand.STATUS -> {
                    // Giữ nguyên trạng thái khóa cửa hiện tại.
                }
            }

            val ackPayload =
                "drivo-iot-ack-v2|${payload.iotBoxId}|${payload.bookingId}|${payload.command.name}|" +
                    "${payload.nonceBase64}|${state.doorLocked}|${state.batteryVolts}|${payload.monotonicTimestampMs}"
            val ackSig = Signature.getInstance("SHA256withECDSA").apply {
                initSign(boxKeyPair.private)
                update(ackPayload.toByteArray(Charsets.UTF_8))
            }.sign()

            return BleBoxAckResponse(
                accepted = true,
                doorLocked = state.doorLocked,
                batteryVolts = state.batteryVolts,
                boxAckPayload = ackPayload,
                boxAckSignatureBase64 = Base64.encodeToString(ackSig, Base64.NO_WRAP),
                boxPublicKeySpkiBase64 = boxPublicKeySpkiBase64,
                errorCode = null,
                errorMessage = null,
            )
        }
    }

    private fun reject(
        state: MockBoxState,
        code: String,
        message: String,
    ): BleBoxAckResponse {
        return BleBoxAckResponse(
            accepted = false,
            doorLocked = state.doorLocked,
            batteryVolts = state.batteryVolts,
            boxAckPayload = "",
            boxAckSignatureBase64 = "",
            boxPublicKeySpkiBase64 = boxPublicKeySpkiBase64,
            errorCode = code,
            errorMessage = message,
        )
    }
}

/**
 * Bộ mô phỏng BLE Handshake tích hợp sẵn cho Dev Spike Lab (V1.5 backward-compatible).
 */
class SandboxBleHandshakeSimulator : VendorBleSdkBridge {
    override val engineName: String =
        "SandboxBleHandshakeSimulator (VendorBleSdkBridge — V1.5 Compatible)"

    private val secureRandom = SecureRandom()

    override fun executeHandshake(
        request: BleHandshakeSpikeRequest,
        challengeSigner: (challengeNonceBase64: String) -> BleChallengeSignResult,
    ): BleHandshakeSpikeResult {
        val startedMs = System.currentTimeMillis()
        val steps = mutableListOf<BleHandshakeStep>()

        steps.add(BleHandshakeStep.ADVERTISE)
        steps.add(BleHandshakeStep.CONNECT)

        if (request.offlineTokenJwt.isBlank() || request.validUntilEpochMs <= request.validFromEpochMs) {
            return BleHandshakeSpikeResult(
                success = false,
                deviceId = request.deviceId,
                completedSteps = steps,
                handshakeLatencyMs = max(1L, System.currentTimeMillis() - startedMs),
                challengeSignatureBase64 = "",
                bridgeEngineName = engineName,
                sandboxSimulated = true,
                errorCode = "INVALID_OFFLINE_TOKEN",
                errorMessage = "Offline token or time window is invalid.",
            )
        }
        steps.add(BleHandshakeStep.VERIFY_OFFLINE_TOKEN)

        val nonceBytes = ByteArray(32)
        secureRandom.nextBytes(nonceBytes)
        val nonceBase64 = Base64.encodeToString(nonceBytes, Base64.NO_WRAP)
        val signResult = challengeSigner(nonceBase64)
        if (!signResult.success) {
            return BleHandshakeSpikeResult(
                success = false,
                deviceId = request.deviceId,
                completedSteps = steps,
                handshakeLatencyMs = max(1L, System.currentTimeMillis() - startedMs),
                challengeSignatureBase64 = "",
                bridgeEngineName = engineName,
                sandboxSimulated = true,
                errorCode = signResult.errorCode ?: "CHALLENGE_SIGN_FAILED",
                errorMessage = signResult.errorMessage ?: "Hardware challenge signing failed.",
            )
        }
        steps.add(BleHandshakeStep.CHALLENGE_RESPONSE)
        steps.add(BleHandshakeStep.UNLOCK_ACK)

        return BleHandshakeSpikeResult(
            success = true,
            deviceId = request.deviceId,
            completedSteps = steps,
            handshakeLatencyMs = max(1L, System.currentTimeMillis() - startedMs),
            challengeSignatureBase64 = signResult.signatureBase64,
            bridgeEngineName = engineName,
            sandboxSimulated = true,
            errorCode = null,
            errorMessage = null,
        )
    }
}

internal fun buildCanonicalTier2BleChallenge(
    nonceBase64: String,
    command: Tier2BleCommand,
    monotonicTimestampMs: Long,
    offlineTokenHashSha256: String,
): String {
    return "drivo-tier2-ble-v2|$nonceBase64|${command.name}|$monotonicTimestampMs|$offlineTokenHashSha256"
}

internal fun verifyEcdsaSpkiSignature(
    spkiBase64: String,
    payload: String,
    signatureBase64: String,
): Boolean {
    return try {
        val spkiBytes = Base64.decode(spkiBase64, Base64.DEFAULT)
        val sigBytes = Base64.decode(signatureBase64, Base64.DEFAULT)
        val publicKey = KeyFactory.getInstance("EC").generatePublic(X509EncodedKeySpec(spkiBytes))
        Signature.getInstance("SHA256withECDSA").apply {
            initVerify(publicKey)
            update(payload.toByteArray(Charsets.UTF_8))
        }.verify(sigBytes)
    } catch (_: Throwable) {
        false
    }
}

/**
 * Phiên hiển thị mã PIN Smart Key-box Tier-1 lưu thuần trong RAM (không ghi ổ đĩa / SharedPreferences).
 */
private data class ActiveKeyboxSession(
    val bookingId: String,
    val vehicleId: String,
    val keyboxSerial: String,
    val pinChars: CharArray,
    val validFromEpochMs: Long,
    val validUntilEpochMs: Long,
) {
    fun wipe() {
        pinChars.fill('\u0000')
    }
}

/**
 * Plugin native `drivo_key_access` (V2.0 Production + V1.5 backward-compatible):
 * 1) V1.5 Tier-1 Smart Key-box PIN session thuần RAM tương thích FLAG_SECURE.
 * 2) V2.0 Tier-2 Digital Key BLE: Android Keystore ECDSA P-256 (StrongBox -> TEE fallback),
 *    xuất X.509 SPKI + SHA-256 fingerprint, giao thức BLE Challenge–Response qua VendorBleIoTAdapter
 *    + MockBleVehicleBox, và ký số biên bản trả xe Offline dưới tầng hầm chống chối bỏ.
 */
class DrivoKeyAccessPlugin :
    FlutterPlugin,
    KeyAccessHostApi {

    companion object {
        private const val ANDROID_KEYSTORE_PROVIDER = "AndroidKeyStore"

        @Volatile
        private var vendorBleBridge: VendorBleSdkBridge = SandboxBleHandshakeSimulator()

        @Volatile
        private var customVendorBleIoTAdapter: VendorBleIoTAdapter? = null

        fun registerVendorBleBridge(bridge: VendorBleSdkBridge) {
            vendorBleBridge = bridge
        }

        fun registerVendorBleIoTAdapter(adapter: VendorBleIoTAdapter?) {
            customVendorBleIoTAdapter = adapter
        }
    }

    private var applicationContext: Context? = null
    private val activeKeyboxSession = AtomicReference<ActiveKeyboxSession?>(null)
    private val keyStrongBoxFlags = ConcurrentHashMap<String, Boolean>()
    private val ephemeralFallbackKeys = ConcurrentHashMap<String, KeyPair>()
    private val mockBleVehicleBox = MockBleVehicleBox()
    private val lastMonotonicClockMs = AtomicLong(0L)

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        applicationContext = flutterPluginBinding.applicationContext
        KeyAccessHostApi.setUp(flutterPluginBinding.binaryMessenger, this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        clearKeyboxSession()
        applicationContext = null
        KeyAccessHostApi.setUp(binding.binaryMessenger, null)
    }

    override fun getKeyAccessCapability(): KeyAccessCapability {
        return KeyAccessCapability(
            activeTier = KeyAccessTier.TIER2BLE_IOT_V20,
            isTier1KeyboxReady = true,
            isBleImplemented = true,
            isDevBleSpikeAvailable = true,
            supportsHardwareKeystore = true,
            plannedRoadmapPhase = "V2.0 Production Tier-2 BLE IoT Digital Key + Tier-1 Key-box Fallback",
            notice = "Tier-2 BLE IoT Digital Key (StrongBox/TEE ECDSA P-256 + foreground BLUETOOTH_SCAN neverForLocation) & Tier-1 Smart Key-box PIN ready.",
        )
    }

    override fun getCapability(): KeyAccessCapability = getKeyAccessCapability()

    override suspend fun prepareKeyboxPinSession(
        request: KeyboxPinSessionRequest,
    ): KeyboxPinSessionResult {
        val nowMs = System.currentTimeMillis()
        if (!request.checkinCompleted) {
            return KeyboxPinSessionResult(
                active = false,
                bookingId = request.bookingId,
                keyboxSerial = request.keyboxSerial,
                maskedPinPreview = "",
                remainingSeconds = 0L,
                inMemoryOnly = true,
                requiresFlagSecure = true,
                errorCode = "CHECKIN_REQUIRED",
                errorMessage = "Complete 16+ point handover check-in before unlocking Key-box PIN.",
            )
        }
        if (!request.biometricVerified) {
            return KeyboxPinSessionResult(
                active = false,
                bookingId = request.bookingId,
                keyboxSerial = request.keyboxSerial,
                maskedPinPreview = "",
                remainingSeconds = 0L,
                inMemoryOnly = true,
                requiresFlagSecure = true,
                errorCode = "BIOMETRIC_REQUIRED",
                errorMessage = "Biometric re-authentication is required to reveal Key-box PIN.",
            )
        }
        if (request.oneTimePin.isBlank() || request.validUntilEpochMs <= nowMs) {
            return KeyboxPinSessionResult(
                active = false,
                bookingId = request.bookingId,
                keyboxSerial = request.keyboxSerial,
                maskedPinPreview = "",
                remainingSeconds = 0L,
                inMemoryOnly = true,
                requiresFlagSecure = true,
                errorCode = "PIN_EXPIRED_OR_EMPTY",
                errorMessage = "One-time Key-box PIN is empty or outside its valid time window.",
            )
        }

        clearKeyboxSession()
        val session = ActiveKeyboxSession(
            bookingId = request.bookingId,
            vehicleId = request.vehicleId,
            keyboxSerial = request.keyboxSerial,
            pinChars = request.oneTimePin.toCharArray(),
            validFromEpochMs = request.validFromEpochMs,
            validUntilEpochMs = request.validUntilEpochMs,
        )
        activeKeyboxSession.set(session)

        val suffix = if (request.oneTimePin.length >= 2) {
            request.oneTimePin.takeLast(2)
        } else {
            "**"
        }
        val remainingSec = max(0L, (request.validUntilEpochMs - nowMs) / 1000L)
        return KeyboxPinSessionResult(
            active = true,
            bookingId = request.bookingId,
            keyboxSerial = request.keyboxSerial,
            maskedPinPreview = "••••$suffix",
            remainingSeconds = remainingSec,
            inMemoryOnly = true,
            requiresFlagSecure = true,
            errorCode = null,
            errorMessage = null,
        )
    }

    override fun clearKeyboxSession() {
        val previous = activeKeyboxSession.getAndSet(null)
        previous?.wipe()
    }

    override suspend fun generateHardwareKeyPair(
        keyAlias: String,
    ): HardwareKeyPairResult {
        return ensureKeyPairSync(keyAlias)
    }

    override suspend fun signBleChallenge(
        request: BleChallengeSignRequest,
    ): BleChallengeSignResult {
        return signBleChallengeSync(request)
    }

    override suspend fun runBleHandshakeSpike(
        request: BleHandshakeSpikeRequest,
    ): BleHandshakeSpikeResult {
        if (!request.devModeAuthorized) {
            return BleHandshakeSpikeResult(
                success = false,
                deviceId = request.deviceId,
                completedSteps = emptyList(),
                handshakeLatencyMs = 0L,
                challengeSignatureBase64 = "",
                bridgeEngineName = vendorBleBridge.engineName,
                sandboxSimulated = true,
                errorCode = "BLE_SPIKE_DEV_ONLY",
                errorMessage = "BLE handshake spike is restricted to Dev Spike Lab (env == dev).",
            )
        }

        return vendorBleBridge.executeHandshake(request) { challengeNonceBase64 ->
            signBleChallengeSync(
                BleChallengeSignRequest(
                    keyAlias = request.keyAlias,
                    bookingId = request.bookingId,
                    deviceId = request.deviceId,
                    vehicleId = request.vehicleId,
                    validFromEpochMs = request.validFromEpochMs,
                    validUntilEpochMs = request.validUntilEpochMs,
                    challengeNonceBase64 = challengeNonceBase64,
                    offlineTokenJwt = request.offlineTokenJwt,
                ),
            )
        }
    }

    override suspend fun requestAccess(
        request: KeyAccessStubRequest,
    ): KeyAccessStubResult {
        return when (request.requestedTier) {
            KeyAccessTier.TIER1KEYBOX_PIN_V15 -> KeyAccessStubResult(
                supported = true,
                errorCode = "OK",
                message = "Use prepareKeyboxPinSession() after biometric auth & 16+ pt check-in for Tier-1 Key-box PIN.",
            )
            KeyAccessTier.TIER2BLE_IOT_V20 -> KeyAccessStubResult(
                supported = true,
                errorCode = "OK",
                message = "Use exportDevicePublicKey() and executeTier2BleCommand() for V2.0 Tier-2 BLE Digital Key.",
            )
            KeyAccessTier.TIER0MANUAL_HANDOVER -> KeyAccessStubResult(
                supported = true,
                errorCode = "OK",
                message = "Tier-0 manual handover uses physical key exchange with 16+ point handover evidence.",
            )
        }
    }

    override suspend fun exportDevicePublicKey(
        keyAlias: String,
    ): DevicePublicKeyResult {
        val ensured = ensureKeyPairSync(keyAlias)
        if (!ensured.success || ensured.publicKeySpkiBase64.isBlank()) {
            return DevicePublicKeyResult(
                success = false,
                keyAlias = ensured.keyAlias,
                algorithm = ensured.algorithm,
                publicKeySpkiBase64 = "",
                publicKeyFingerprintSha256 = "",
                backedByStrongBoxOrSecureEnclave = false,
                storageBackend = ensured.storageBackend,
                errorCode = ensured.errorCode ?: "KEY_EXPORT_FAILED",
                errorMessage = ensured.errorMessage ?: "Unable to export ECDSA P-256 device public key.",
            )
        }
        val spkiBytes = Base64.decode(ensured.publicKeySpkiBase64, Base64.DEFAULT)
        val fingerprintHex = sha256Hex(spkiBytes)
        return DevicePublicKeyResult(
            success = true,
            keyAlias = ensured.keyAlias,
            algorithm = ensured.algorithm,
            publicKeySpkiBase64 = ensured.publicKeySpkiBase64,
            publicKeyFingerprintSha256 = fingerprintHex,
            backedByStrongBoxOrSecureEnclave = ensured.backedByStrongBoxOrSecureEnclave,
            storageBackend = ensured.storageBackend,
            errorCode = null,
            errorMessage = null,
        )
    }

    override suspend fun executeTier2BleCommand(
        request: Tier2BleCommandRequest,
    ): Tier2BleCommandResult {
        val startedNs = System.nanoTime()
        val monotonicMs = nextMonotonicTimestampMs()

        if (
            request.bookingId.isBlank() ||
            request.vehicleId.isBlank() ||
            request.iotBoxId.isBlank() ||
            request.offlineAccessToken.isBlank()
        ) {
            return Tier2BleCommandResult(
                success = false,
                doorLocked = true,
                batteryVolts = 0.0,
                boxAckSignatureBase64 = "",
                latencyMs = elapsedMillisSince(startedNs),
                usedFallbackMock = false,
                errorCode = "INVALID_BLE_REQUEST",
                errorMessage = "bookingId, vehicleId, iotBoxId, and offlineAccessToken are required.",
                monotonicTimestampMs = monotonicMs,
                adapterName = "None",
            )
        }

        val resolvedAdapter = resolveBleAdapter(allowMock = request.allowMockVehicleBox)
        if (resolvedAdapter == null) {
            return Tier2BleCommandResult(
                success = false,
                doorLocked = true,
                batteryVolts = 0.0,
                boxAckSignatureBase64 = "",
                latencyMs = elapsedMillisSince(startedNs),
                usedFallbackMock = false,
                errorCode = "BLE_VENDOR_ADAPTER_REQUIRED",
                errorMessage = "No physical VendorBleIoTAdapter registered and allowMockVehicleBox is false.",
                monotonicTimestampMs = monotonicMs,
                adapterName = "Unregistered",
            )
        }

        val ensuredKey = ensureKeyPairSync(request.keyAlias)
        if (!ensuredKey.success) {
            return Tier2BleCommandResult(
                success = false,
                doorLocked = true,
                batteryVolts = 0.0,
                boxAckSignatureBase64 = "",
                latencyMs = elapsedMillisSince(startedNs),
                usedFallbackMock = resolvedAdapter.isMockAdapter,
                errorCode = ensuredKey.errorCode ?: "HARDWARE_KEY_UNAVAILABLE",
                errorMessage = ensuredKey.errorMessage ?: "Hardware signing key unavailable.",
                monotonicTimestampMs = monotonicMs,
                adapterName = resolvedAdapter.adapterName,
            )
        }

        return try {
            val session = resolvedAdapter.scanAndConnect(
                iotBoxId = request.iotBoxId,
                vehicleId = request.vehicleId,
            )
            val offlineTokenHash = sha256Hex(request.offlineAccessToken.toByteArray(Charsets.UTF_8))
            val canonicalChallenge = buildCanonicalTier2BleChallenge(
                nonceBase64 = session.nonceBase64,
                command = request.command,
                monotonicTimestampMs = monotonicMs,
                offlineTokenHashSha256 = offlineTokenHash,
            )
            val clientSignatureBase64 = signBytesWithHardwareKey(
                keyAlias = ensuredKey.keyAlias,
                payloadBytes = canonicalChallenge.toByteArray(Charsets.UTF_8),
            )
            val ack = resolvedAdapter.sendSignedCommand(
                BleSignedCommandPayload(
                    bookingId = request.bookingId,
                    vehicleId = request.vehicleId,
                    iotBoxId = request.iotBoxId,
                    command = request.command,
                    nonceBase64 = session.nonceBase64,
                    monotonicTimestampMs = monotonicMs,
                    offlineTokenHashSha256 = offlineTokenHash,
                    offlineAccessToken = request.offlineAccessToken,
                    clientSignatureBase64 = clientSignatureBase64,
                    devicePublicKeySpkiBase64 = ensuredKey.publicKeySpkiBase64,
                ),
            )

            if (!ack.accepted) {
                return Tier2BleCommandResult(
                    success = false,
                    doorLocked = ack.doorLocked,
                    batteryVolts = ack.batteryVolts,
                    boxAckSignatureBase64 = ack.boxAckSignatureBase64,
                    latencyMs = elapsedMillisSince(startedNs),
                    usedFallbackMock = resolvedAdapter.isMockAdapter,
                    errorCode = ack.errorCode ?: "IOT_BOX_REJECTED_COMMAND",
                    errorMessage = ack.errorMessage ?: "Vehicle IoT box rejected Tier-2 BLE command.",
                    monotonicTimestampMs = monotonicMs,
                    adapterName = resolvedAdapter.adapterName,
                )
            }

            // Bắt buộc xác minh chữ ký ACK từ hộp IoT trước khi báo thành công về UI.
            val ackSignatureValid = verifyEcdsaSpkiSignature(
                spkiBase64 = ack.boxPublicKeySpkiBase64,
                payload = ack.boxAckPayload,
                signatureBase64 = ack.boxAckSignatureBase64,
            )
            if (!ackSignatureValid) {
                return Tier2BleCommandResult(
                    success = false,
                    doorLocked = session.currentDoorLocked,
                    batteryVolts = session.batteryVolts,
                    boxAckSignatureBase64 = "",
                    latencyMs = elapsedMillisSince(startedNs),
                    usedFallbackMock = resolvedAdapter.isMockAdapter,
                    errorCode = "BOX_ACK_SIGNATURE_INVALID",
                    errorMessage = "Vehicle IoT box ACK signature failed cryptographic verification.",
                    monotonicTimestampMs = monotonicMs,
                    adapterName = resolvedAdapter.adapterName,
                )
            }

            Tier2BleCommandResult(
                success = true,
                doorLocked = ack.doorLocked,
                batteryVolts = ack.batteryVolts,
                boxAckSignatureBase64 = ack.boxAckSignatureBase64,
                latencyMs = elapsedMillisSince(startedNs),
                usedFallbackMock = resolvedAdapter.isMockAdapter,
                errorCode = null,
                errorMessage = null,
                monotonicTimestampMs = monotonicMs,
                adapterName = resolvedAdapter.adapterName,
            )
        } catch (t: Throwable) {
            Tier2BleCommandResult(
                success = false,
                doorLocked = true,
                batteryVolts = 0.0,
                boxAckSignatureBase64 = "",
                latencyMs = elapsedMillisSince(startedNs),
                usedFallbackMock = resolvedAdapter.isMockAdapter,
                errorCode = "BLE_COMMAND_EXCEPTION",
                errorMessage = t.message ?: "Unexpected BLE Tier-2 command failure.",
                monotonicTimestampMs = monotonicMs,
                adapterName = resolvedAdapter.adapterName,
            )
        }
    }

    override suspend fun signOfflineHandoverPayload(
        request: OfflineHandoverSignRequest,
    ): OfflineHandoverSignResult {
        if (
            request.bookingId.isBlank() ||
            request.payloadSha256.isBlank() ||
            request.monotonicTimestampMs <= 0L
        ) {
            return OfflineHandoverSignResult(
                success = false,
                bookingId = request.bookingId,
                keyAlias = request.keyAlias,
                algorithm = "SHA256withECDSA",
                signatureBase64 = "",
                publicKeySpkiBase64 = "",
                publicKeyFingerprintSha256 = "",
                signedPayloadHashSha256 = "",
                monotonicTimestampMs = request.monotonicTimestampMs,
                backedByStrongBoxOrSecureEnclave = false,
                errorCode = "INVALID_HANDOVER_PAYLOAD",
                errorMessage = "bookingId, payloadSha256, and positive monotonicTimestampMs are required.",
            )
        }

        val ensured = ensureKeyPairSync(request.keyAlias)
        if (!ensured.success) {
            return OfflineHandoverSignResult(
                success = false,
                bookingId = request.bookingId,
                keyAlias = request.keyAlias,
                algorithm = "SHA256withECDSA",
                signatureBase64 = "",
                publicKeySpkiBase64 = "",
                publicKeyFingerprintSha256 = "",
                signedPayloadHashSha256 = "",
                monotonicTimestampMs = request.monotonicTimestampMs,
                backedByStrongBoxOrSecureEnclave = false,
                errorCode = ensured.errorCode ?: "KEYPAIR_UNAVAILABLE",
                errorMessage = ensured.errorMessage ?: "Hardware keypair unavailable.",
            )
        }

        val canonicalHandover =
            "drivo-offline-handover-v2|${request.bookingId}|${request.payloadSha256}|${request.monotonicTimestampMs}"
        val canonicalBytes = canonicalHandover.toByteArray(Charsets.UTF_8)
        val signedHashHex = sha256Hex(canonicalBytes)
        val spkiBytes = Base64.decode(ensured.publicKeySpkiBase64, Base64.DEFAULT)
        val pubFingerprint = sha256Hex(spkiBytes)

        return try {
            val signatureBase64 = signBytesWithHardwareKey(ensured.keyAlias, canonicalBytes)
            OfflineHandoverSignResult(
                success = true,
                bookingId = request.bookingId,
                keyAlias = ensured.keyAlias,
                algorithm = "SHA256withECDSA",
                signatureBase64 = signatureBase64,
                publicKeySpkiBase64 = ensured.publicKeySpkiBase64,
                publicKeyFingerprintSha256 = pubFingerprint,
                signedPayloadHashSha256 = signedHashHex,
                monotonicTimestampMs = request.monotonicTimestampMs,
                backedByStrongBoxOrSecureEnclave = ensured.backedByStrongBoxOrSecureEnclave,
                errorCode = null,
                errorMessage = null,
            )
        } catch (t: Throwable) {
            OfflineHandoverSignResult(
                success = false,
                bookingId = request.bookingId,
                keyAlias = ensured.keyAlias,
                algorithm = "SHA256withECDSA",
                signatureBase64 = "",
                publicKeySpkiBase64 = ensured.publicKeySpkiBase64,
                publicKeyFingerprintSha256 = pubFingerprint,
                signedPayloadHashSha256 = signedHashHex,
                monotonicTimestampMs = request.monotonicTimestampMs,
                backedByStrongBoxOrSecureEnclave = ensured.backedByStrongBoxOrSecureEnclave,
                errorCode = "HANDOVER_SIGN_FAILED",
                errorMessage = t.message ?: "Failed to sign offline handover payload.",
            )
        }
    }

    private fun resolveBleAdapter(allowMock: Boolean): VendorBleIoTAdapter? {
        val custom = customVendorBleIoTAdapter
        if (custom != null) {
            if (custom.isMockAdapter || isForegroundBluetoothReady()) {
                return custom
            }
            return if (allowMock) mockBleVehicleBox else null
        }
        return if (allowMock) mockBleVehicleBox else null
    }

    private fun isForegroundBluetoothReady(): Boolean {
        val ctx = applicationContext ?: return false
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val scanGranted =
                    ctx.checkSelfPermission(Manifest.permission.BLUETOOTH_SCAN) ==
                        PackageManager.PERMISSION_GRANTED
                val connectGranted =
                    ctx.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) ==
                        PackageManager.PERMISSION_GRANTED
                if (!scanGranted || !connectGranted) {
                    return false
                }
            }
            val manager = ctx.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
            manager?.adapter?.isEnabled == true
        } catch (_: Throwable) {
            false
        }
    }

    private fun nextMonotonicTimestampMs(): Long {
        val rawElapsed = try {
            SystemClock.elapsedRealtime()
        } catch (_: Throwable) {
            System.nanoTime() / 1_000_000L
        }
        val candidate = max(1L, rawElapsed)
        return lastMonotonicClockMs.updateAndGet { prev ->
            if (candidate > prev) candidate else prev + 1L
        }
    }

    private fun elapsedMillisSince(startedNs: Long): Long {
        return max(1L, (System.nanoTime() - startedNs) / 1_000_000L)
    }

    private fun ensureKeyPairSync(rawAlias: String): HardwareKeyPairResult {
        val alias = rawAlias.ifBlank { "drivo_tier2_ble_default" }

        // 1. Thử sinh/đọc khóa ECDSA P-256 trong AndroidKeyStore (ưu tiên StrongBox trên API 28+, tự fallback TEE).
        try {
            val keyStore = KeyStore.getInstance(ANDROID_KEYSTORE_PROVIDER).apply { load(null) }
            if (keyStore.containsAlias(alias)) {
                val existingCert = keyStore.getCertificate(alias)
                val pubBytes = existingCert?.publicKey?.encoded
                if (pubBytes != null) {
                    val isStrongBox = keyStrongBoxFlags[alias] == true
                    return HardwareKeyPairResult(
                        success = true,
                        keyAlias = alias,
                        algorithm = "ECDSA_P256",
                        publicKeySpkiBase64 = Base64.encodeToString(pubBytes, Base64.NO_WRAP),
                        backedByStrongBoxOrSecureEnclave = isStrongBox,
                        storageBackend = if (isStrongBox) {
                            "AndroidKeyStore (StrongBox ECDSA P-256)"
                        } else {
                            "AndroidKeyStore (TEE ECDSA P-256)"
                        },
                    )
                }
            }

            var backedByStrongBox = false
            val keyPair: KeyPair = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                try {
                    val strongBoxSpec = KeyGenParameterSpec.Builder(
                        alias,
                        KeyProperties.PURPOSE_SIGN or KeyProperties.PURPOSE_VERIFY,
                    )
                        .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                        .setDigests(KeyProperties.DIGEST_SHA256)
                        .setIsStrongBoxBacked(true)
                        .build()
                    val kpg = KeyPairGenerator.getInstance(
                        KeyProperties.KEY_ALGORITHM_EC,
                        ANDROID_KEYSTORE_PROVIDER,
                    )
                    kpg.initialize(strongBoxSpec)
                    backedByStrongBox = true
                    kpg.generateKeyPair()
                } catch (_: Throwable) {
                    backedByStrongBox = false
                    generateTeeKeyPair(alias)
                }
            } else {
                generateTeeKeyPair(alias)
            }

            keyStrongBoxFlags[alias] = backedByStrongBox
            val spkiBase64 = Base64.encodeToString(keyPair.public.encoded, Base64.NO_WRAP)
            return HardwareKeyPairResult(
                success = true,
                keyAlias = alias,
                algorithm = "ECDSA_P256",
                publicKeySpkiBase64 = spkiBase64,
                backedByStrongBoxOrSecureEnclave = backedByStrongBox,
                storageBackend = if (backedByStrongBox) {
                    "AndroidKeyStore (StrongBox ECDSA P-256)"
                } else {
                    "AndroidKeyStore (TEE ECDSA P-256)"
                },
            )
        } catch (_: Throwable) {
            // Fallback trong môi trường kiểm thử/máy ảo không khởi tạo AndroidKeyStore.
            val fallbackPair = ephemeralFallbackKeys.computeIfAbsent(alias) {
                val kpg = KeyPairGenerator.getInstance("EC")
                kpg.initialize(ECGenParameterSpec("secp256r1"))
                kpg.generateKeyPair()
            }
            keyStrongBoxFlags[alias] = false
            return HardwareKeyPairResult(
                success = true,
                keyAlias = alias,
                algorithm = "ECDSA_P256",
                publicKeySpkiBase64 = Base64.encodeToString(fallbackPair.public.encoded, Base64.NO_WRAP),
                backedByStrongBoxOrSecureEnclave = false,
                storageBackend = "In-Memory ECDSA P-256 Fallback (Emulator/Test)",
            )
        }
    }

    private fun generateTeeKeyPair(alias: String): KeyPair {
        val teeSpec = KeyGenParameterSpec.Builder(
            alias,
            KeyProperties.PURPOSE_SIGN or KeyProperties.PURPOSE_VERIFY,
        )
            .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
            .setDigests(KeyProperties.DIGEST_SHA256)
            .build()
        val kpg = KeyPairGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_EC,
            ANDROID_KEYSTORE_PROVIDER,
        )
        kpg.initialize(teeSpec)
        return kpg.generateKeyPair()
    }

    private fun signBytesWithHardwareKey(
        keyAlias: String,
        payloadBytes: ByteArray,
    ): String {
        val privateKey = resolvePrivateKey(keyAlias)
            ?: throw IllegalStateException("Private key not found for alias $keyAlias")
        val signature = Signature.getInstance("SHA256withECDSA").apply {
            initSign(privateKey)
            update(payloadBytes)
        }.sign()
        return Base64.encodeToString(signature, Base64.NO_WRAP)
    }

    private fun signBleChallengeSync(request: BleChallengeSignRequest): BleChallengeSignResult {
        val nowMs = System.currentTimeMillis()
        if (request.validUntilEpochMs <= request.validFromEpochMs || nowMs > request.validUntilEpochMs) {
            return BleChallengeSignResult(
                success = false,
                keyAlias = request.keyAlias,
                algorithm = "SHA256withECDSA",
                signatureBase64 = "",
                signedPayloadHashSha256 = "",
                signedAtEpochMs = nowMs,
                backedByStrongBoxOrSecureEnclave = false,
                errorCode = "OFFLINE_TOKEN_EXPIRED",
                errorMessage = "BLE offline token window is invalid or expired.",
            )
        }

        val ensured = ensureKeyPairSync(request.keyAlias)
        if (!ensured.success) {
            return BleChallengeSignResult(
                success = false,
                keyAlias = request.keyAlias,
                algorithm = "SHA256withECDSA",
                signatureBase64 = "",
                signedPayloadHashSha256 = "",
                signedAtEpochMs = nowMs,
                backedByStrongBoxOrSecureEnclave = false,
                errorCode = ensured.errorCode ?: "KEYPAIR_UNAVAILABLE",
                errorMessage = ensured.errorMessage ?: "Hardware keypair unavailable.",
            )
        }

        val tokenHash = request.offlineTokenJwt?.let { sha256Hex(it.toByteArray(Charsets.UTF_8)) } ?: "none"
        val canonicalPayload =
            "drivo-ble-v2|${request.bookingId}|${request.deviceId}|${request.vehicleId}|" +
                "${request.validFromEpochMs}|${request.validUntilEpochMs}|" +
                "${request.challengeNonceBase64}|$tokenHash"
        val payloadBytes = canonicalPayload.toByteArray(Charsets.UTF_8)
        val payloadHashHex = sha256Hex(payloadBytes)

        return try {
            val signatureBase64 = signBytesWithHardwareKey(ensured.keyAlias, payloadBytes)
            BleChallengeSignResult(
                success = true,
                keyAlias = ensured.keyAlias,
                algorithm = "SHA256withECDSA",
                signatureBase64 = signatureBase64,
                signedPayloadHashSha256 = payloadHashHex,
                signedAtEpochMs = nowMs,
                backedByStrongBoxOrSecureEnclave = ensured.backedByStrongBoxOrSecureEnclave,
                errorCode = null,
                errorMessage = null,
            )
        } catch (t: Throwable) {
            BleChallengeSignResult(
                success = false,
                keyAlias = ensured.keyAlias,
                algorithm = "SHA256withECDSA",
                signatureBase64 = "",
                signedPayloadHashSha256 = payloadHashHex,
                signedAtEpochMs = nowMs,
                backedByStrongBoxOrSecureEnclave = false,
                errorCode = "SIGN_FAILED",
                errorMessage = t.message ?: "ECDSA challenge signing failed.",
            )
        }
    }

    private fun resolvePrivateKey(alias: String): PrivateKey? {
        ephemeralFallbackKeys[alias]?.let { return it.private }
        return try {
            val keyStore = KeyStore.getInstance(ANDROID_KEYSTORE_PROVIDER).apply { load(null) }
            val entry = keyStore.getEntry(alias, null) as? KeyStore.PrivateKeyEntry
            entry?.privateKey
        } catch (_: Throwable) {
            null
        }
    }

    private fun sha256Hex(bytes: ByteArray): String {
        val digest = MessageDigest.getInstance("SHA-256").digest(bytes)
        return digest.joinToString("") { "%02x".format(it) }
    }
}
