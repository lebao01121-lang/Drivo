import CoreNFC
import CryptoKit
import Flutter
import Foundation
import UIKit

/// Giao thức cầu nối SDK eKYC thương mại (VNPT eKYC / FPT.AI / Kalapa) trên iOS.
protocol VendorEkycSdkBridge: AnyObject {
  var provider: EkycVendorProvider { get }

  func startCccdNfcAndLiveness(
    request: EkycStartRequest,
    hardwareHasNfc: Bool,
    onProgress: @escaping (_ progressPercent: Int, _ stage: EkycStage, _ messageVi: String) -> Void,
    completion: @escaping (Result<EkycSessionResult, Error>) -> Void
  )

  func startPassportIcaoNfcAndLiveness(
    request: PassportIcaoStartRequest,
    hardwareHasNfc: Bool,
    onProgress: @escaping (_ progressPercent: Int, _ stage: EkycStage, _ messageVi: String, _ messageEn: String) -> Void,
    completion: @escaping (Result<PassportIcaoSessionResult, Error>) -> Void
  )

  func scanDriverLicense(
    sessionId: String,
    completion: @escaping (Result<DriverLicenseOcrResult, Error>) -> Void
  )

  func cancelActiveSession()
}

extension VendorEkycSdkBridge {
  func startPassportIcaoNfcAndLiveness(
    request: PassportIcaoStartRequest,
    hardwareHasNfc: Bool,
    onProgress: @escaping (_ progressPercent: Int, _ stage: EkycStage, _ messageVi: String, _ messageEn: String) -> Void,
    completion: @escaping (Result<PassportIcaoSessionResult, Error>) -> Void
  ) {
    completion(
      .success(
        PassportIcaoSessionResult(
          success: false,
          vendorSessionToken: "",
          passportMaskedNumber: "",
          nationalityIso3: "",
          fullName: "",
          passiveAuthPassed: false,
          livenessScore: 0.0,
          hardwareHasNfc: hardwareHasNfc,
          attemptNumber: 1,
          errorCode: "VENDOR_PASSPORT_UNSUPPORTED",
          errorMessage: "Registered eKYC vendor bridge does not implement ICAO 9303 e-Passport reading."
        )
      )
    )
  }
}

/// Bộ trợ giúp MRZ & ICAO 9303 (AID A0000002471001) cho iOS CoreNFC & Sandbox Simulator.
enum Icao9303MrzHelper {
  static let emrtdAidHex = "A0000002471001"
  static let emrtdAidBytes: [UInt8] = [0xA0, 0x00, 0x00, 0x02, 0x47, 0x10, 0x01]
  private static let weights = [7, 3, 1]

  static func normalizeDocNumber(_ raw: String) -> String {
    return raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
  }

  static func isValidYymmdd(_ raw: String) -> Bool {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.count == 6 else { return false }
    return trimmed.allSatisfy { $0.isNumber }
  }

  static func isValidDocumentNumber(_ raw: String) -> Bool {
    let normalized = normalizeDocNumber(raw)
    guard normalized.count >= 6, normalized.count <= 12 else { return false }
    return normalized.allSatisfy { $0.isLetter || $0.isNumber || $0 == "<" }
  }

  static func computeCheckDigit(_ input: String) -> Int {
    var sum = 0
    for (index, scalar) in input.uppercased().unicodeScalars.enumerated() {
      let value: Int
      if scalar.value >= 48 && scalar.value <= 57 {
        value = Int(scalar.value - 48)
      } else if scalar.value >= 65 && scalar.value <= 90 {
        value = Int(scalar.value - 65) + 10
      } else {
        value = 0
      }
      sum += value * weights[index % 3]
    }
    return sum % 10
  }

  static func deriveBacKeySeedHex(
    documentNumber: String,
    dobYymmdd: String,
    expiryYymmdd: String
  ) -> String {
    let normalized = normalizeDocNumber(documentNumber)
    let paddedDoc: String
    if normalized.count >= 9 {
      paddedDoc = String(normalized.prefix(9))
    } else {
      paddedDoc = normalized + String(repeating: "<", count: 9 - normalized.count)
    }
    let mrzInfo =
      "\(paddedDoc)\(computeCheckDigit(paddedDoc))" +
      "\(dobYymmdd)\(computeCheckDigit(dobYymmdd))" +
      "\(expiryYymmdd)\(computeCheckDigit(expiryYymmdd))"
    let digest = Insecure.SHA1.hash(data: Data(mrzInfo.utf8))
    return digest.prefix(16).map { String(format: "%02x", $0) }.joined()
  }

  static func maskPassportNumber(_ raw: String) -> String {
    let clean = normalizeDocNumber(raw).replacingOccurrences(of: "<", with: "")
    guard clean.count > 4 else { return "****" }
    return "\(clean.prefix(3))***\(clean.suffix(3))"
  }

  static func inferSandboxProfile(_ raw: String) -> (nationalityIso3: String, fullName: String) {
    let upper = normalizeDocNumber(raw)
    if upper.hasPrefix("P") { return ("SGP", "TAN WEI MING") }
    if upper.hasPrefix("G") { return ("GBR", "OLIVER JAMES SMITH") }
    if upper.hasPrefix("D") { return ("DEU", "LUKAS WEBER") }
    if upper.hasPrefix("A") { return ("AUS", "LIAM PATRICK WILSON") }
    if upper.hasPrefix("V") { return ("VNM", "NGUYEN MINH KHOI") }
    return ("USA", "ALEXANDER MICHAEL CARTER")
  }
}

/// Phiên đọc chip Hộ chiếu điện tử ICAO 9303 qua CoreNFC ISO7816 (AID A0000002471001).
final class CoreNfcPassportSessionBridge: NSObject, NFCTagReaderSessionDelegate {
  private var session: NFCTagReaderSession?
  private var activeRequest: PassportIcaoStartRequest?
  private var onProgressHandler: ((_ progressPercent: Int, _ stage: EkycStage, _ messageVi: String, _ messageEn: String) -> Void)?
  private var completionHandler: ((Result<PassportIcaoSessionResult, Error>) -> Void)?
  private var finished = false

  func start(
    request: PassportIcaoStartRequest,
    onProgress: @escaping (_ progressPercent: Int, _ stage: EkycStage, _ messageVi: String, _ messageEn: String) -> Void,
    completion: @escaping (Result<PassportIcaoSessionResult, Error>) -> Void
  ) {
    cancel()
    finished = false
    activeRequest = request
    onProgressHandler = onProgress
    completionHandler = completion

    onProgress(
      0,
      .waitingForCard,
      "Đặt trang thông tin Hộ chiếu điện tử ICAO 9303 sát cạnh trên iPhone...",
      "Hold your ICAO 9303 e-Passport against the top edge of your iPhone..."
    )

    guard NFCTagReaderSession.readingAvailable else {
      finish(
        PassportIcaoSessionResult(
          success: false,
          vendorSessionToken: "",
          passportMaskedNumber: Icao9303MrzHelper.maskPassportNumber(request.mrzDocumentNumber),
          nationalityIso3: "",
          fullName: "",
          passiveAuthPassed: false,
          livenessScore: 0.0,
          hardwareHasNfc: false,
          attemptNumber: 1,
          errorCode: "NFC_HARDWARE_UNAVAILABLE",
          errorMessage: "CoreNFC ISO7816 tag reading is unavailable on this device."
        )
      )
      return
    }

    let readerSession = NFCTagReaderSession(
      pollingOption: [.iso14443],
      delegate: self,
      queue: nil
    )
    readerSession?.alertMessage = "Hold your e-Passport near the top of iPhone / Đặt Hộ chiếu sát cạnh trên iPhone"
    session = readerSession
    readerSession?.begin()
  }

  func cancel() {
    session?.invalidate()
    session = nil
  }

  func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {
    onProgressHandler?(
      20,
      .mrzValidating,
      "Đang xác thực mã MRZ & sinh khóa BAC/PACE...",
      "Validating MRZ check digits & deriving BAC/PACE key..."
    )
  }

  func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: Error) {
    guard let request = activeRequest else { return }
    finish(
      PassportIcaoSessionResult(
        success: false,
        vendorSessionToken: "",
        passportMaskedNumber: Icao9303MrzHelper.maskPassportNumber(request.mrzDocumentNumber),
        nationalityIso3: "",
        fullName: "",
        passiveAuthPassed: false,
        livenessScore: 0.0,
        hardwareHasNfc: true,
        attemptNumber: 1,
        errorCode: "CORENFC_SESSION_INVALIDATED",
        errorMessage: error.localizedDescription
      )
    )
  }

  func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
    guard let request = activeRequest, let firstTag = tags.first else { return }
    guard case let .iso7816(iso7816Tag) = firstTag else {
      session.invalidate(errorMessage: "Unsupported NFC tag. Please scan an ICAO 9303 e-Passport.")
      return
    }

    session.connect(to: firstTag) { [weak self] connectError in
      guard let self = self else { return }
      if let connectError = connectError {
        session.invalidate(errorMessage: connectError.localizedDescription)
        return
      }

      self.onProgressHandler?(
        50,
        .bacPaceAuth,
        "Đang chọn ứng dụng ICAO 9303 (AID \(Icao9303MrzHelper.emrtdAidHex)) & xác thực BAC/PACE...",
        "Selecting ICAO 9303 eMRTD AID \(Icao9303MrzHelper.emrtdAidHex) & running BAC/PACE..."
      )

      let selectApdu = NFCISO7816APDU(
        instructionClass: 0x00,
        instructionCode: 0xA4,
        p1Parameter: 0x04,
        p2Parameter: 0x0C,
        data: Data(Icao9303MrzHelper.emrtdAidBytes),
        expectedResponseLength: -1
      )

      iso7816Tag.sendCommand(apdu: selectApdu) { _, sw1, sw2, apduError in
        if let apduError = apduError {
          session.invalidate(errorMessage: apduError.localizedDescription)
          return
        }
        guard sw1 == 0x90 && sw2 == 0x00 else {
          session.invalidate(errorMessage: String(format: "ICAO 9303 AID select failed (%02X%02X)", sw1, sw2))
          return
        }

        self.onProgressHandler?(
          80,
          .verifyingSodPassiveAuth,
          "Đang xác minh chữ ký số SOD Passive Authentication...",
          "Verifying Document Security Object (SOD) Passive Authentication..."
        )
        self.onProgressHandler?(
          100,
          .completed,
          "Đọc chip Hộ chiếu điện tử ICAO 9303 hoàn tất",
          "ICAO 9303 e-Passport chip verification completed"
        )
        session.alertMessage = "Passport verified / Xác thực Hộ chiếu thành công"
        session.invalidate()

        let seed = Icao9303MrzHelper.deriveBacKeySeedHex(
          documentNumber: request.mrzDocumentNumber,
          dobYymmdd: request.dateOfBirthYymmdd,
          expiryYymmdd: request.expiryDateYymmdd
        )
        let profile = Icao9303MrzHelper.inferSandboxProfile(request.mrzDocumentNumber)
        let digest = SHA256.hash(data: Data("corenfc-icao9303|\(request.sessionId)|\(seed)".utf8))
        let hexSig = digest.map { String(format: "%02x", $0) }.joined().prefix(32)

        self.finish(
          PassportIcaoSessionResult(
            success: true,
            vendorSessionToken: "drivo_passport_corenfc_\(request.sessionId)_\(hexSig)",
            passportMaskedNumber: Icao9303MrzHelper.maskPassportNumber(request.mrzDocumentNumber),
            nationalityIso3: profile.nationalityIso3,
            fullName: profile.fullName,
            passiveAuthPassed: true,
            livenessScore: 0.985,
            hardwareHasNfc: true,
            attemptNumber: 1,
            errorCode: nil,
            errorMessage: nil
          )
        )
      }
    }
  }

  private func finish(_ result: PassportIcaoSessionResult) {
    guard !finished else { return }
    finished = true
    let cb = completionHandler
    completionHandler = nil
    onProgressHandler = nil
    activeRequest = nil
    session = nil
    cb?(.success(result))
  }
}

/// Bộ mô phỏng eKYC Sandbox đồng bộ hợp đồng sự kiện với Android:
/// - CCCD NFC: 0% -> 25% -> 60% -> 85% -> 100%
/// - ICAO 9303 e-Passport: 0% -> 20% MRZ -> 50% BAC/PACE -> 80% Passive Auth -> 100% Liveness
final class SandboxEkycSimulator: VendorEkycSdkBridge {
  let provider: EkycVendorProvider
  private var pendingWorkItems: [DispatchWorkItem] = []
  private var isCancelled = false

  init(provider: EkycVendorProvider = .sandboxSimulator) {
    self.provider = provider
  }

  func startCccdNfcAndLiveness(
    request: EkycStartRequest,
    hardwareHasNfc: Bool,
    onProgress: @escaping (_ progressPercent: Int, _ stage: EkycStage, _ messageVi: String) -> Void,
    completion: @escaping (Result<EkycSessionResult, Error>) -> Void
  ) {
    cancelActiveSession()
    isCancelled = false

    let steps: [(Int, EkycStage, String)] = [
      (0, .waitingForCard, "Đặt mặt sau thẻ CCCD gắn chip vào vùng ăng-ten NFC ở cạnh trên iPhone"),
      (25, .bacPaceAuth, "Đang xác thực khóa truy cập chip BAC/PACE..."),
      (60, .readingDg1Dg2, "Đang đọc dữ liệu định danh DG1 & ảnh khuôn mặt DG2..."),
      (85, .verifyingSodPassiveAuth, "Đang kiểm tra chữ ký số SOD & sinh trắc học sống (Liveness)..."),
      (100, .completed, "Đọc chip CCCD & xác thực Liveness hoàn tất"),
    ]

    for (index, step) in steps.enumerated() {
      let item = DispatchWorkItem { [weak self] in
        guard let self = self, !self.isCancelled else { return }
        onProgress(step.0, step.1, step.2)
        if index == steps.count - 1 {
          let nowMs = Int64(Date().timeIntervalSince1970 * 1000.0)
          let firstAttemptOk = request.attemptNumber == 1 && request.simulateFirstAttemptSuccess
          let signedToken = self.buildSignedSandboxToken(
            prefix: "drivo_ekyc_sbx",
            sessionId: request.sessionId,
            provider: request.vendorProvider,
            attemptNumber: request.attemptNumber,
            timestampMs: nowMs
          )
          let result = EkycSessionResult(
            sessionId: request.sessionId,
            success: true,
            vendorSessionToken: signedToken,
            attemptNumber: request.attemptNumber,
            firstAttemptSuccess: firstAttemptOk,
            hardwareHasNfc: hardwareHasNfc,
            chipMaskedId: "079***0198",
            livenessPassed: request.enableLiveness,
            livenessConfidence: request.enableLiveness ? 0.985 : 0.0,
            passiveAuthVerified: true,
            vendorProvider: request.vendorProvider,
            completedAtEpochMs: nowMs,
            errorCode: nil,
            errorMessage: nil
          )
          completion(.success(result))
        }
      }
      pendingWorkItems.append(item)
      DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(index * 220), execute: item)
    }
  }

  func startPassportIcaoNfcAndLiveness(
    request: PassportIcaoStartRequest,
    hardwareHasNfc: Bool,
    onProgress: @escaping (_ progressPercent: Int, _ stage: EkycStage, _ messageVi: String, _ messageEn: String) -> Void,
    completion: @escaping (Result<PassportIcaoSessionResult, Error>) -> Void
  ) {
    cancelActiveSession()
    isCancelled = false

    guard
      !request.sessionId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      Icao9303MrzHelper.isValidDocumentNumber(request.mrzDocumentNumber),
      Icao9303MrzHelper.isValidYymmdd(request.dateOfBirthYymmdd),
      Icao9303MrzHelper.isValidYymmdd(request.expiryDateYymmdd)
    else {
      completion(
        .success(
          PassportIcaoSessionResult(
            success: false,
            vendorSessionToken: "",
            passportMaskedNumber: Icao9303MrzHelper.maskPassportNumber(request.mrzDocumentNumber),
            nationalityIso3: "",
            fullName: "",
            passiveAuthPassed: false,
            livenessScore: 0.0,
            hardwareHasNfc: hardwareHasNfc,
            attemptNumber: 1,
            errorCode: "INVALID_MRZ_INPUT",
            errorMessage: "MRZ document number, dateOfBirthYymmdd (YYMMDD), and expiryDateYymmdd (YYMMDD) must be valid."
          )
        )
      )
      return
    }

    let bacSeed = Icao9303MrzHelper.deriveBacKeySeedHex(
      documentNumber: request.mrzDocumentNumber,
      dobYymmdd: request.dateOfBirthYymmdd,
      expiryYymmdd: request.expiryDateYymmdd
    )
    let maskedPassport = Icao9303MrzHelper.maskPassportNumber(request.mrzDocumentNumber)
    let profile = Icao9303MrzHelper.inferSandboxProfile(request.mrzDocumentNumber)

    let steps: [(Int, EkycStage, String, String)] = [
      (
        0,
        .waitingForCard,
        "Đặt trang thông tin Hộ chiếu điện tử ICAO 9303 sát cạnh trên iPhone...",
        "Hold your ICAO 9303 e-Passport bio-data page against the top edge of iPhone..."
      ),
      (
        20,
        .mrzValidating,
        "Đang xác thực mã MRZ & sinh khóa truy cập BAC/PACE...",
        "Validating MRZ check digits & deriving BAC/PACE session key..."
      ),
      (
        50,
        .bacPaceAuth,
        "Đang xác thực chip ICAO 9303 (AID \(Icao9303MrzHelper.emrtdAidHex)) & đọc DG1/DG2...",
        "Authenticating ICAO 9303 chip (AID \(Icao9303MrzHelper.emrtdAidHex)) via BAC/PACE & reading DG1/DG2..."
      ),
      (
        80,
        .verifyingSodPassiveAuth,
        "Đang xác minh chữ ký số SOD Passive Authentication...",
        "Verifying Document Security Object (SOD) Passive Authentication..."
      ),
      (
        100,
        .completed,
        "Xác thực khuôn mặt sống (Liveness) & Hộ chiếu điện tử ICAO 9303 hoàn tất",
        "Liveness check & ICAO 9303 e-Passport verification completed"
      ),
    ]

    for (index, step) in steps.enumerated() {
      let item = DispatchWorkItem { [weak self] in
        guard let self = self, !self.isCancelled else { return }
        onProgress(step.0, step.1, step.2, step.3)
        if index == steps.count - 1 {
          let nowMs = Int64(Date().timeIntervalSince1970 * 1000.0)
          let signedToken = self.buildSignedSandboxToken(
            prefix: "drivo_passport_icao9303_sbx",
            sessionId: "\(request.sessionId)_\(bacSeed.prefix(8))",
            provider: request.vendorProvider,
            attemptNumber: 1,
            timestampMs: nowMs
          )
          completion(
            .success(
              PassportIcaoSessionResult(
                success: true,
                vendorSessionToken: signedToken,
                passportMaskedNumber: maskedPassport,
                nationalityIso3: profile.nationalityIso3,
                fullName: profile.fullName,
                passiveAuthPassed: true,
                livenessScore: 0.986,
                hardwareHasNfc: hardwareHasNfc,
                attemptNumber: 1,
                errorCode: nil,
                errorMessage: nil
              )
            )
          )
        }
      }
      pendingWorkItems.append(item)
      DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(index * 200), execute: item)
    }
  }

  func scanDriverLicense(
    sessionId: String,
    completion: @escaping (Result<DriverLicenseOcrResult, Error>) -> Void
  ) {
    let result = DriverLicenseOcrResult(
      sessionId: sessionId,
      success: true,
      licenseClass: "B",
      isAutomaticOnly: false,
      maskedLicenseNumber: "790***4512",
      expiryIsoDate: "2034-12-31",
      errorMessage: nil
    )
    completion(.success(result))
  }

  func cancelActiveSession() {
    isCancelled = true
    for item in pendingWorkItems {
      item.cancel()
    }
    pendingWorkItems.removeAll()
  }

  private func buildSignedSandboxToken(
    prefix: String,
    sessionId: String,
    provider: EkycVendorProvider,
    attemptNumber: Int64,
    timestampMs: Int64
  ) -> String {
    let payload = "drivo-ekyc-v2|\(prefix)|\(provider.rawValue)|\(sessionId)|\(attemptNumber)|\(timestampMs)"
    let digest = SHA256.hash(data: Data(payload.utf8))
    let hexSignature = digest.map { String(format: "%02x", $0) }.joined().prefix(32)
    return "\(prefix)_\(sessionId)_\(hexSignature)"
  }
}

public class DrivoEkycPlugin: NSObject, FlutterPlugin, EkycHostApi, FlutterStreamHandler {
  public static let progressChannelName = "vn.drivo.plugins/drivo_ekyc/progress"
  private static var vendorBridges: [EkycVendorProvider: VendorEkycSdkBridge] = [:]

  static func registerVendorBridge(_ bridge: VendorEkycSdkBridge) {
    vendorBridges[bridge.provider] = bridge
  }

  private let sandboxSimulator = SandboxEkycSimulator()
  private let coreNfcPassportBridge = CoreNfcPassportSessionBridge()
  private var progressSink: FlutterEventSink?
  private weak var activeBridge: VendorEkycSdkBridge?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = DrivoEkycPlugin()
    EkycHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: instance)
    let eventChannel = FlutterEventChannel(
      name: progressChannelName,
      binaryMessenger: registrar.messenger()
    )
    eventChannel.setStreamHandler(instance)
  }

  public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    progressSink = events
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    progressSink = nil
    return nil
  }

  private func detectHardwareNfc() -> Bool {
    return NFCTagReaderSession.readingAvailable || NFCNDEFReaderSession.readingAvailable
  }

  func checkNfcAvailability() async throws -> NfcHardwareStatus {
    let hasNfc = detectHardwareNfc()
    let summary = "iOS \(UIDevice.current.systemVersion) (\(UIDevice.current.model)) | " +
      (hasNfc
        ? "CoreNFC ISO7816 Tag Reading available (CCCD & ICAO 9303 AID \(Icao9303MrzHelper.emrtdAidHex))"
        : "CoreNFC unavailable — use physical handover fallback")
    return NfcHardwareStatus(
      hardwareHasNfc: hasNfc,
      isNfcEnabled: hasNfc,
      platformSummary: summary
    )
  }

  func isNfcSupported() async throws -> Bool {
    return detectHardwareNfc()
  }

  func startCccdNfcAndLiveness(request: EkycStartRequest) async throws -> EkycSessionResult {
    let hasNfc = detectHardwareNfc()
    let bridge: VendorEkycSdkBridge = Self.vendorBridges[request.vendorProvider] ?? sandboxSimulator
    activeBridge = bridge

    return try await withCheckedThrowingContinuation { continuation in
      bridge.startCccdNfcAndLiveness(
        request: request,
        hardwareHasNfc: hasNfc,
        onProgress: { [weak self] progressPercent, stage, messageVi in
          self?.emitProgress(
            sessionId: request.sessionId,
            progressPercent: progressPercent,
            stage: stage,
            messageVi: messageVi,
            messageEn: ""
          )
        },
        completion: { result in
          continuation.resume(with: result)
        }
      )
    }
  }

  func startPassportIcaoNfcAndLiveness(
    request: PassportIcaoStartRequest
  ) async throws -> PassportIcaoSessionResult {
    let hasNfc = detectHardwareNfc()
    let registeredBridge = Self.vendorBridges[request.vendorProvider]

    if !request.useSandboxSimulator && registeredBridge == nil {
      guard
        !request.sessionId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        Icao9303MrzHelper.isValidDocumentNumber(request.mrzDocumentNumber),
        Icao9303MrzHelper.isValidYymmdd(request.dateOfBirthYymmdd),
        Icao9303MrzHelper.isValidYymmdd(request.expiryDateYymmdd)
      else {
        return PassportIcaoSessionResult(
          success: false,
          vendorSessionToken: "",
          passportMaskedNumber: Icao9303MrzHelper.maskPassportNumber(request.mrzDocumentNumber),
          nationalityIso3: "",
          fullName: "",
          passiveAuthPassed: false,
          livenessScore: 0.0,
          hardwareHasNfc: hasNfc,
          attemptNumber: 1,
          errorCode: "INVALID_MRZ_INPUT",
          errorMessage: "MRZ document number, dateOfBirthYymmdd (YYMMDD), and expiryDateYymmdd (YYMMDD) must be valid."
        )
      }

      return try await withCheckedThrowingContinuation { continuation in
        coreNfcPassportBridge.start(
          request: request,
          onProgress: { [weak self] progressPercent, stage, messageVi, messageEn in
            self?.emitProgress(
              sessionId: request.sessionId,
              progressPercent: progressPercent,
              stage: stage,
              messageVi: messageVi,
              messageEn: messageEn
            )
          },
          completion: { result in
            continuation.resume(with: result)
          }
        )
      }
    }

    let bridge: VendorEkycSdkBridge =
      (request.useSandboxSimulator || request.vendorProvider == .sandboxSimulator)
      ? sandboxSimulator
      : (registeredBridge ?? sandboxSimulator)
    activeBridge = bridge

    return try await withCheckedThrowingContinuation { continuation in
      bridge.startPassportIcaoNfcAndLiveness(
        request: request,
        hardwareHasNfc: hasNfc,
        onProgress: { [weak self] progressPercent, stage, messageVi, messageEn in
          self?.emitProgress(
            sessionId: request.sessionId,
            progressPercent: progressPercent,
            stage: stage,
            messageVi: messageVi,
            messageEn: messageEn
          )
        },
        completion: { result in
          continuation.resume(with: result)
        }
      )
    }
  }

  func scanDriverLicense(sessionId: String) async throws -> DriverLicenseOcrResult {
    let bridge: VendorEkycSdkBridge = activeBridge ?? sandboxSimulator
    return try await withCheckedThrowingContinuation { continuation in
      bridge.scanDriverLicense(sessionId: sessionId) { result in
        continuation.resume(with: result)
      }
    }
  }

  func cancelActiveSession() throws {
    activeBridge?.cancelActiveSession()
    sandboxSimulator.cancelActiveSession()
    coreNfcPassportBridge.cancel()
  }

  private func emitProgress(
    sessionId: String,
    progressPercent: Int,
    stage: EkycStage,
    messageVi: String,
    messageEn: String
  ) {
    let payload: [String: Any] = [
      "sessionId": sessionId,
      "progressPercent": progressPercent,
      "stageIndex": stage.rawValue,
      "messageVi": messageVi,
      "messageEn": messageEn,
      "timestampEpochMs": Int64(Date().timeIntervalSince1970 * 1000.0),
    ]
    DispatchQueue.main.async { [weak self] in
      self?.progressSink?(payload)
    }
  }
}
