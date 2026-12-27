package vn.drivo.plugins.ekyc

import android.content.Context
import android.nfc.NfcAdapter
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import kotlinx.coroutines.suspendCancellableCoroutine
import java.security.MessageDigest
import java.util.Locale
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.coroutines.resume

/**
 * Giao diện cầu nối SDK eKYC thương mại (VNPT eKYC / FPT.AI / Kalapa / C06-RAR).
 * Tầng ứng dụng hoặc module tích hợp vendor chỉ cần đăng ký implementation vào
 * [DrivoEkycPlugin.registerVendorBridge] mà không sửa Pigeon/Dart.
 */
interface VendorEkycSdkBridge {
    val provider: EkycVendorProvider

    fun startCccdNfcAndLiveness(
        context: Context,
        request: EkycStartRequest,
        hardwareHasNfc: Boolean,
        onProgress: (progressPercent: Int, stage: EkycStage, messageVi: String) -> Unit,
        onComplete: (Result<EkycSessionResult>) -> Unit,
    )

    fun startPassportIcaoNfcAndLiveness(
        context: Context,
        request: PassportIcaoStartRequest,
        hardwareHasNfc: Boolean,
        onProgress: (progressPercent: Int, stage: EkycStage, messageVi: String, messageEn: String) -> Unit,
        onComplete: (Result<PassportIcaoSessionResult>) -> Unit,
    ) {
        onComplete(
            Result.success(
                PassportIcaoSessionResult(
                    success = false,
                    vendorSessionToken = "",
                    passportMaskedNumber = "",
                    nationalityIso3 = "",
                    fullName = "",
                    passiveAuthPassed = false,
                    livenessScore = 0.0,
                    hardwareHasNfc = hardwareHasNfc,
                    attemptNumber = 1L,
                    errorCode = "VENDOR_PASSPORT_UNSUPPORTED",
                    errorMessage = "Registered eKYC vendor bridge does not implement ICAO 9303 e-Passport reading.",
                ),
            ),
        )
    }

    fun scanDriverLicense(
        context: Context,
        sessionId: String,
        onComplete: (Result<DriverLicenseOcrResult>) -> Unit,
    )

    fun cancelActiveSession()
}

/**
 * Bộ trợ giúp chuẩn hóa MRZ & tính toán K_seed BAC/PACE theo ICAO 9303 (AID A0000002471001).
 */
internal object Icao9303MrzHelper {
    const val EMRTD_AID_HEX = "A0000002471001"
    private val weights = intArrayOf(7, 3, 1)

    fun isValidYymmdd(value: String): Boolean {
        val trimmed = value.trim()
        return trimmed.length == 6 && trimmed.all { it.isDigit() }
    }

    fun isValidDocumentNumber(value: String): Boolean {
        val normalized = normalizeDocNumber(value)
        return normalized.length in 6..12 && normalized.all { it.isLetterOrDigit() || it == '<' }
    }

    fun normalizeDocNumber(value: String): String {
        return value.trim().uppercase(Locale.US)
    }

    fun computeCheckDigit(input: String): Int {
        var sum = 0
        input.uppercase(Locale.US).forEachIndexed { idx, ch ->
            val v = when {
                ch in '0'..'9' -> ch - '0'
                ch in 'A'..'Z' -> (ch - 'A') + 10
                else -> 0
            }
            sum += v * weights[idx % 3]
        }
        return sum % 10
    }

    fun deriveBacKeySeedHex(
        documentNumber: String,
        dobYymmdd: String,
        expiryYymmdd: String,
    ): String {
        val docPadded = normalizeDocNumber(documentNumber).padEnd(9, '<').take(9)
        val mrzInfo =
            "$docPadded${computeCheckDigit(docPadded)}" +
                "$dobYymmdd${computeCheckDigit(dobYymmdd)}" +
                "$expiryYymmdd${computeCheckDigit(expiryYymmdd)}"
        val sha1 = MessageDigest.getInstance("SHA-1").digest(mrzInfo.toByteArray(Charsets.UTF_8))
        return sha1.take(16).joinToString("") { "%02x".format(it) }
    }

    fun maskPassportNumber(documentNumber: String): String {
        val clean = normalizeDocNumber(documentNumber).replace("<", "")
        if (clean.length <= 4) {
            return "****"
        }
        return "${clean.take(3)}***${clean.takeLast(3)}"
    }

    fun inferSandboxProfile(documentNumber: String): Pair<String, String> {
        val upper = normalizeDocNumber(documentNumber)
        return when {
            upper.startsWith("P") -> "SGP" to "TAN WEI MING"
            upper.startsWith("G") -> "GBR" to "OLIVER JAMES SMITH"
            upper.startsWith("D") -> "DEU" to "LUKAS WEBER"
            upper.startsWith("A") -> "AUS" to "LIAM PATRICK WILSON"
            upper.startsWith("V") -> "VNM" to "NGUYEN MINH KHOI"
            else -> "USA" to "ALEXANDER MICHAEL CARTER"
        }
    }
}

/**
 * Bộ mô phỏng eKYC Sandbox tích hợp sẵn cho CCCD NFC (V1.0+) & ICAO 9303 e-Passport NFC (V2.0).
 */
class SandboxEkycSimulator(
    override val provider: EkycVendorProvider = EkycVendorProvider.SANDBOX_SIMULATOR,
    private val mainHandler: Handler = Handler(Looper.getMainLooper()),
) : VendorEkycSdkBridge {

    private val cancelled = AtomicBoolean(false)
    private val scheduledRunnables = mutableListOf<Runnable>()

    override fun startCccdNfcAndLiveness(
        context: Context,
        request: EkycStartRequest,
        hardwareHasNfc: Boolean,
        onProgress: (progressPercent: Int, stage: EkycStage, messageVi: String) -> Unit,
        onComplete: (Result<EkycSessionResult>) -> Unit,
    ) {
        cancelActiveSession()
        cancelled.set(false)

        val steps = listOf(
            Triple(0, EkycStage.WAITING_FOR_CARD, "Đặt mặt sau thẻ CCCD gắn chip vào vùng ăng-ten NFC"),
            Triple(25, EkycStage.BAC_PACE_AUTH, "Đang xác thực khóa truy cập chip BAC/PACE..."),
            Triple(60, EkycStage.READING_DG1DG2, "Đang đọc dữ liệu định danh DG1 & ảnh khuôn mặt DG2..."),
            Triple(85, EkycStage.VERIFYING_SOD_PASSIVE_AUTH, "Đang kiểm tra chữ ký số SOD & sinh trắc học sống (Liveness)..."),
            Triple(100, EkycStage.COMPLETED, "Đọc chip CCCD & xác thực Liveness hoàn tất"),
        )

        steps.forEachIndexed { index, (percent, stage, message) ->
            val delayMs = index * 220L
            val runnable = Runnable {
                if (cancelled.get()) {
                    return@Runnable
                }
                onProgress(percent, stage, message)
                if (index == steps.lastIndex) {
                    val nowMs = System.currentTimeMillis()
                    val firstAttemptOk =
                        request.attemptNumber == 1L && request.simulateFirstAttemptSuccess
                    val signedToken = buildSignedSandboxToken(
                        prefix = "drivo_ekyc_sbx",
                        sessionId = request.sessionId,
                        provider = request.vendorProvider,
                        attemptNumber = request.attemptNumber,
                        timestampMs = nowMs,
                    )
                    val result = EkycSessionResult(
                        sessionId = request.sessionId,
                        success = true,
                        vendorSessionToken = signedToken,
                        attemptNumber = request.attemptNumber,
                        firstAttemptSuccess = firstAttemptOk,
                        hardwareHasNfc = hardwareHasNfc,
                        chipMaskedId = "079***0198",
                        livenessPassed = request.enableLiveness,
                        livenessConfidence = if (request.enableLiveness) 0.985 else 0.0,
                        passiveAuthVerified = true,
                        vendorProvider = request.vendorProvider,
                        completedAtEpochMs = nowMs,
                        errorCode = null,
                        errorMessage = null,
                    )
                    onComplete(Result.success(result))
                }
            }
            scheduledRunnables.add(runnable)
            mainHandler.postDelayed(runnable, delayMs)
        }
    }

    override fun startPassportIcaoNfcAndLiveness(
        context: Context,
        request: PassportIcaoStartRequest,
        hardwareHasNfc: Boolean,
        onProgress: (progressPercent: Int, stage: EkycStage, messageVi: String, messageEn: String) -> Unit,
        onComplete: (Result<PassportIcaoSessionResult>) -> Unit,
    ) {
        cancelActiveSession()
        cancelled.set(false)

        if (
            request.sessionId.isBlank() ||
            !Icao9303MrzHelper.isValidDocumentNumber(request.mrzDocumentNumber) ||
            !Icao9303MrzHelper.isValidYymmdd(request.dateOfBirthYymmdd) ||
            !Icao9303MrzHelper.isValidYymmdd(request.expiryDateYymmdd)
        ) {
            onComplete(
                Result.success(
                    PassportIcaoSessionResult(
                        success = false,
                        vendorSessionToken = "",
                        passportMaskedNumber = Icao9303MrzHelper.maskPassportNumber(request.mrzDocumentNumber),
                        nationalityIso3 = "",
                        fullName = "",
                        passiveAuthPassed = false,
                        livenessScore = 0.0,
                        hardwareHasNfc = hardwareHasNfc,
                        attemptNumber = 1L,
                        errorCode = "INVALID_MRZ_INPUT",
                        errorMessage = "MRZ document number, dateOfBirthYymmdd (YYMMDD), and expiryDateYymmdd (YYMMDD) must be valid.",
                    ),
                ),
            )
            return
        }

        val bacKeySeed = Icao9303MrzHelper.deriveBacKeySeedHex(
            documentNumber = request.mrzDocumentNumber,
            dobYymmdd = request.dateOfBirthYymmdd,
            expiryYymmdd = request.expiryDateYymmdd,
        )
        val maskedPassport = Icao9303MrzHelper.maskPassportNumber(request.mrzDocumentNumber)
        val (nationalityIso3, fullName) = Icao9303MrzHelper.inferSandboxProfile(request.mrzDocumentNumber)

        // Chuỗi tiến trình chuẩn V2.0 ICAO 9303: 0% -> 20% MRZ -> 50% BAC/PACE -> 80% Passive Auth -> 100% Liveness
        data class PassportStep(
            val percent: Int,
            val stage: EkycStage,
            val messageVi: String,
            val messageEn: String,
        )

        val steps = listOf(
            PassportStep(
                0,
                EkycStage.WAITING_FOR_CARD,
                "Đặt trang thông tin Hộ chiếu điện tử ICAO 9303 sát ăng-ten NFC...",
                "Hold your ICAO 9303 e-Passport bio-data page against the NFC antenna...",
            ),
            PassportStep(
                20,
                EkycStage.MRZ_VALIDATING,
                "Đang xác thực mã MRZ & sinh khóa truy cập BAC/PACE...",
                "Validating MRZ check digits & deriving BAC/PACE session key...",
            ),
            PassportStep(
                50,
                EkycStage.BAC_PACE_AUTH,
                "Đang xác thực chip ICAO 9303 (AID ${Icao9303MrzHelper.EMRTD_AID_HEX}) & đọc DG1/DG2...",
                "Authenticating ICAO 9303 chip (AID ${Icao9303MrzHelper.EMRTD_AID_HEX}) via BAC/PACE & reading DG1/DG2...",
            ),
            PassportStep(
                80,
                EkycStage.VERIFYING_SOD_PASSIVE_AUTH,
                "Đang xác minh chữ ký số SOD Passive Authentication...",
                "Verifying Document Security Object (SOD) Passive Authentication...",
            ),
            PassportStep(
                100,
                EkycStage.COMPLETED,
                "Xác thực khuôn mặt sống (Liveness) & Hộ chiếu điện tử ICAO 9303 hoàn tất",
                "Liveness check & ICAO 9303 e-Passport verification completed",
            ),
        )

        steps.forEachIndexed { index, step ->
            val delayMs = index * 200L
            val runnable = Runnable {
                if (cancelled.get()) {
                    return@Runnable
                }
                onProgress(step.percent, step.stage, step.messageVi, step.messageEn)
                if (index == steps.lastIndex) {
                    val nowMs = System.currentTimeMillis()
                    val signedToken = buildSignedSandboxToken(
                        prefix = "drivo_passport_icao9303_sbx",
                        sessionId = "${request.sessionId}_${bacKeySeed.take(8)}",
                        provider = request.vendorProvider,
                        attemptNumber = 1L,
                        timestampMs = nowMs,
                    )
                    onComplete(
                        Result.success(
                            PassportIcaoSessionResult(
                                success = true,
                                vendorSessionToken = signedToken,
                                passportMaskedNumber = maskedPassport,
                                nationalityIso3 = nationalityIso3,
                                fullName = fullName,
                                passiveAuthPassed = true,
                                livenessScore = 0.986,
                                hardwareHasNfc = hardwareHasNfc,
                                attemptNumber = 1L,
                                errorCode = null,
                                errorMessage = null,
                            ),
                        ),
                    )
                }
            }
            scheduledRunnables.add(runnable)
            mainHandler.postDelayed(runnable, delayMs)
        }
    }

    override fun scanDriverLicense(
        context: Context,
        sessionId: String,
        onComplete: (Result<DriverLicenseOcrResult>) -> Unit,
    ) {
        val result = DriverLicenseOcrResult(
            sessionId = sessionId,
            success = true,
            licenseClass = "B",
            isAutomaticOnly = false,
            maskedLicenseNumber = "790***4512",
            expiryIsoDate = "2034-12-31",
            errorMessage = null,
        )
        onComplete(Result.success(result))
    }

    override fun cancelActiveSession() {
        cancelled.set(true)
        scheduledRunnables.forEach { mainHandler.removeCallbacks(it) }
        scheduledRunnables.clear()
    }

    private fun buildSignedSandboxToken(
        prefix: String,
        sessionId: String,
        provider: EkycVendorProvider,
        attemptNumber: Long,
        timestampMs: Long,
    ): String {
        val payload = "drivo-ekyc-v2|$prefix|${provider.name}|$sessionId|$attemptNumber|$timestampMs"
        val digest = MessageDigest.getInstance("SHA-256").digest(payload.toByteArray(Charsets.UTF_8))
        val hexSignature = digest.joinToString("") { "%02x".format(it) }.take(32)
        return "${prefix}_${sessionId}_$hexSignature"
    }
}

class DrivoEkycPlugin :
    FlutterPlugin,
    EkycHostApi,
    EventChannel.StreamHandler {

    companion object {
        const val PROGRESS_CHANNEL_NAME = "vn.drivo.plugins/drivo_ekyc/progress"
        private val vendorBridges = ConcurrentHashMap<EkycVendorProvider, VendorEkycSdkBridge>()

        fun registerVendorBridge(bridge: VendorEkycSdkBridge) {
            vendorBridges[bridge.provider] = bridge
        }
    }

    private lateinit var applicationContext: Context
    private val mainHandler = Handler(Looper.getMainLooper())
    private val sandboxSimulator = SandboxEkycSimulator(mainHandler = mainHandler)
    private var progressChannel: EventChannel? = null
    private var progressSink: EventChannel.EventSink? = null
    private var activeBridge: VendorEkycSdkBridge? = null

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        applicationContext = flutterPluginBinding.applicationContext
        EkycHostApi.setUp(flutterPluginBinding.binaryMessenger, this)
        progressChannel = EventChannel(flutterPluginBinding.binaryMessenger, PROGRESS_CHANNEL_NAME)
        progressChannel?.setStreamHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        cancelActiveSession()
        EkycHostApi.setUp(binding.binaryMessenger, null)
        progressChannel?.setStreamHandler(null)
        progressChannel = null
        progressSink = null
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        progressSink = events
    }

    override fun onCancel(arguments: Any?) {
        progressSink = null
    }

    override suspend fun checkNfcAvailability(): NfcHardwareStatus {
        val adapter = NfcAdapter.getDefaultAdapter(applicationContext)
        val hasNfc = adapter != null
        val isEnabled = adapter?.isEnabled == true
        val summary = "Android ${Build.VERSION.RELEASE} (${Build.MANUFACTURER} ${Build.MODEL}) | " +
            if (hasNfc) {
                if (isEnabled) {
                    "NFC hardware ready (CCCD & ICAO 9303 e-Passport AID ${Icao9303MrzHelper.EMRTD_AID_HEX})"
                } else {
                    "NFC hardware present but disabled"
                }
            } else {
                "NFC hardware unavailable — use physical handover fallback"
            }
        return NfcHardwareStatus(
            hardwareHasNfc = hasNfc,
            isNfcEnabled = isEnabled,
            platformSummary = summary,
        )
    }

    override suspend fun isNfcSupported(): Boolean {
        return NfcAdapter.getDefaultAdapter(applicationContext) != null
    }

    override suspend fun startCccdNfcAndLiveness(
        request: EkycStartRequest,
    ): EkycSessionResult {
        val hasNfc = NfcAdapter.getDefaultAdapter(applicationContext) != null
        val bridge = vendorBridges[request.vendorProvider] ?: sandboxSimulator
        activeBridge = bridge

        return suspendCancellableCoroutine { continuation ->
            val finished = AtomicBoolean(false)
            continuation.invokeOnCancellation {
                bridge.cancelActiveSession()
            }
            bridge.startCccdNfcAndLiveness(
                context = applicationContext,
                request = request,
                hardwareHasNfc = hasNfc,
                onProgress = { progressPercent, stage, messageVi ->
                    emitProgress(
                        sessionId = request.sessionId,
                        progressPercent = progressPercent,
                        stage = stage,
                        messageVi = messageVi,
                        messageEn = "",
                    )
                },
                onComplete = { result ->
                    if (finished.compareAndSet(false, true) && continuation.isActive) {
                        result.fold(
                            onSuccess = { continuation.resume(it) },
                            onFailure = { error ->
                                continuation.resume(
                                    EkycSessionResult(
                                        sessionId = request.sessionId,
                                        success = false,
                                        vendorSessionToken = "",
                                        attemptNumber = request.attemptNumber,
                                        firstAttemptSuccess = false,
                                        hardwareHasNfc = hasNfc,
                                        chipMaskedId = "",
                                        livenessPassed = false,
                                        livenessConfidence = 0.0,
                                        passiveAuthVerified = false,
                                        vendorProvider = request.vendorProvider,
                                        completedAtEpochMs = System.currentTimeMillis(),
                                        errorCode = "EKYC_SESSION_FAILED",
                                        errorMessage = error.message ?: "CCCD NFC session failed.",
                                    ),
                                )
                            },
                        )
                    }
                },
            )
        }
    }

    override suspend fun startPassportIcaoNfcAndLiveness(
        request: PassportIcaoStartRequest,
    ): PassportIcaoSessionResult {
        val adapter = NfcAdapter.getDefaultAdapter(applicationContext)
        val hasNfc = adapter != null
        val isNfcEnabled = adapter?.isEnabled == true

        val registeredBridge = vendorBridges[request.vendorProvider]
        if (!request.useSandboxSimulator && registeredBridge == null) {
            if (!hasNfc) {
                return PassportIcaoSessionResult(
                    success = false,
                    vendorSessionToken = "",
                    passportMaskedNumber = Icao9303MrzHelper.maskPassportNumber(request.mrzDocumentNumber),
                    nationalityIso3 = "",
                    fullName = "",
                    passiveAuthPassed = false,
                    livenessScore = 0.0,
                    hardwareHasNfc = false,
                    attemptNumber = 1L,
                    errorCode = "NFC_HARDWARE_UNAVAILABLE",
                    errorMessage = "Device does not have NFC hardware for ICAO 9303 e-Passport reading.",
                )
            }
            if (!isNfcEnabled) {
                return PassportIcaoSessionResult(
                    success = false,
                    vendorSessionToken = "",
                    passportMaskedNumber = Icao9303MrzHelper.maskPassportNumber(request.mrzDocumentNumber),
                    nationalityIso3 = "",
                    fullName = "",
                    passiveAuthPassed = false,
                    livenessScore = 0.0,
                    hardwareHasNfc = true,
                    attemptNumber = 1L,
                    errorCode = "NFC_DISABLED",
                    errorMessage = "NFC is disabled in Android Settings. Please enable NFC to scan your e-Passport.",
                )
            }
            return PassportIcaoSessionResult(
                success = false,
                vendorSessionToken = "",
                passportMaskedNumber = Icao9303MrzHelper.maskPassportNumber(request.mrzDocumentNumber),
                nationalityIso3 = "",
                fullName = "",
                passiveAuthPassed = false,
                livenessScore = 0.0,
                hardwareHasNfc = true,
                attemptNumber = 1L,
                errorCode = "VENDOR_PASSPORT_SDK_NOT_REGISTERED",
                errorMessage = "No commercial VendorEkycSdkBridge registered for ${request.vendorProvider.name}; enable useSandboxSimulator for sandbox verification.",
            )
        }

        val bridge = if (request.useSandboxSimulator || request.vendorProvider == EkycVendorProvider.SANDBOX_SIMULATOR) {
            sandboxSimulator
        } else {
            registeredBridge ?: sandboxSimulator
        }
        activeBridge = bridge

        return suspendCancellableCoroutine { continuation ->
            val finished = AtomicBoolean(false)
            continuation.invokeOnCancellation {
                bridge.cancelActiveSession()
            }
            bridge.startPassportIcaoNfcAndLiveness(
                context = applicationContext,
                request = request,
                hardwareHasNfc = hasNfc,
                onProgress = { progressPercent, stage, messageVi, messageEn ->
                    emitProgress(
                        sessionId = request.sessionId,
                        progressPercent = progressPercent,
                        stage = stage,
                        messageVi = messageVi,
                        messageEn = messageEn,
                    )
                },
                onComplete = { result ->
                    if (finished.compareAndSet(false, true) && continuation.isActive) {
                        result.fold(
                            onSuccess = { continuation.resume(it) },
                            onFailure = { error ->
                                continuation.resume(
                                    PassportIcaoSessionResult(
                                        success = false,
                                        vendorSessionToken = "",
                                        passportMaskedNumber = Icao9303MrzHelper.maskPassportNumber(request.mrzDocumentNumber),
                                        nationalityIso3 = "",
                                        fullName = "",
                                        passiveAuthPassed = false,
                                        livenessScore = 0.0,
                                        hardwareHasNfc = hasNfc,
                                        attemptNumber = 1L,
                                        errorCode = "PASSPORT_NFC_FAILED",
                                        errorMessage = error.message ?: "ICAO 9303 e-Passport NFC session failed.",
                                    ),
                                )
                            },
                        )
                    }
                },
            )
        }
    }

    override suspend fun scanDriverLicense(sessionId: String): DriverLicenseOcrResult {
        val bridge = activeBridge ?: sandboxSimulator
        return suspendCancellableCoroutine { continuation ->
            val finished = AtomicBoolean(false)
            bridge.scanDriverLicense(applicationContext, sessionId) { result ->
                if (finished.compareAndSet(false, true) && continuation.isActive) {
                    result.fold(
                        onSuccess = { continuation.resume(it) },
                        onFailure = { error ->
                            continuation.resume(
                                DriverLicenseOcrResult(
                                    sessionId = sessionId,
                                    success = false,
                                    licenseClass = "",
                                    isAutomaticOnly = false,
                                    maskedLicenseNumber = "",
                                    expiryIsoDate = "",
                                    errorMessage = error.message ?: "Driver license OCR failed.",
                                ),
                            )
                        },
                    )
                }
            }
        }
    }

    override fun cancelActiveSession() {
        activeBridge?.cancelActiveSession()
        sandboxSimulator.cancelActiveSession()
    }

    private fun emitProgress(
        sessionId: String,
        progressPercent: Int,
        stage: EkycStage,
        messageVi: String,
        messageEn: String,
    ) {
        val payload = mapOf<String, Any>(
            "sessionId" to sessionId,
            "progressPercent" to progressPercent,
            "stageIndex" to stage.raw,
            "messageVi" to messageVi,
            "messageEn" to messageEn,
            "timestampEpochMs" to System.currentTimeMillis(),
        )
        mainHandler.post {
            progressSink?.success(payload)
        }
    }
}
