import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'drivo_ekyc',
    dartOut: 'lib/src/ekyc_api.g.dart',
    kotlinOut: 'android/src/main/kotlin/vn/drivo/plugins/ekyc/EkycApi.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'vn.drivo.plugins.ekyc',
      errorClassName: 'DrivoEkycFlutterError',
    ),
    swiftOut: 'ios/drivo_ekyc/Sources/drivo_ekyc/EkycApi.g.swift',
    swiftOptions: SwiftOptions(errorClassName: 'DrivoEkycPigeonError'),
  ),
)
enum EkycVendorProvider { sandboxSimulator, vnptEkyc, fptAi, kalapa }

enum EkycStage {
  idle,
  waitingForCard,
  bacPaceAuth,
  readingDg1Dg2,
  verifyingSodPassiveAuth,
  livenessCheck,
  completed,
  failed,
  mrzValidating,
}

class NfcHardwareStatus {
  NfcHardwareStatus({
    required this.hardwareHasNfc,
    required this.isNfcEnabled,
    required this.platformSummary,
  });

  final bool hardwareHasNfc;
  final bool isNfcEnabled;
  final String platformSummary;
}

class EkycStartRequest {
  EkycStartRequest({
    required this.sessionId,
    required this.vendorProvider,
    this.mrzKey,
    this.attemptNumber = 1,
    this.enableLiveness = true,
    this.simulateFirstAttemptSuccess = true,
    this.deviceModelHint,
  });

  final String sessionId;
  final EkycVendorProvider vendorProvider;
  final String? mrzKey;
  final int attemptNumber;
  final bool enableLiveness;
  final bool simulateFirstAttemptSuccess;
  final String? deviceModelHint;
}

class EkycSessionResult {
  EkycSessionResult({
    required this.sessionId,
    required this.success,
    required this.vendorSessionToken,
    required this.attemptNumber,
    required this.firstAttemptSuccess,
    required this.hardwareHasNfc,
    required this.chipMaskedId,
    required this.livenessPassed,
    required this.livenessConfidence,
    required this.passiveAuthVerified,
    required this.vendorProvider,
    required this.completedAtEpochMs,
    this.errorCode,
    this.errorMessage,
  });

  final String sessionId;
  final bool success;
  final String vendorSessionToken;
  final int attemptNumber;
  final bool firstAttemptSuccess;
  final bool hardwareHasNfc;
  final String chipMaskedId;
  final bool livenessPassed;
  final double livenessConfidence;
  final bool passiveAuthVerified;
  final EkycVendorProvider vendorProvider;
  final int completedAtEpochMs;
  final String? errorCode;
  final String? errorMessage;
}

class DriverLicenseOcrResult {
  DriverLicenseOcrResult({
    required this.sessionId,
    required this.success,
    required this.licenseClass,
    required this.isAutomaticOnly,
    required this.maskedLicenseNumber,
    required this.expiryIsoDate,
    this.errorMessage,
  });

  final String sessionId;
  final bool success;
  final String licenseClass;
  final bool isAutomaticOnly;
  final String maskedLicenseNumber;
  final String expiryIsoDate;
  final String? errorMessage;
}

/// Yêu cầu đọc chip Hộ chiếu điện tử ICAO 9303 (BAC/PACE + Passive Auth + Liveness) cho V2.0.
class PassportIcaoStartRequest {
  PassportIcaoStartRequest({
    required this.sessionId,
    required this.mrzDocumentNumber,
    required this.dateOfBirthYymmdd,
    required this.expiryDateYymmdd,
    required this.vendorProvider,
    this.useSandboxSimulator = true,
  });

  final String sessionId;
  final String mrzDocumentNumber;
  final String dateOfBirthYymmdd;
  final String expiryDateYymmdd;
  final EkycVendorProvider vendorProvider;
  final bool useSandboxSimulator;
}

/// Kết quả phiên đọc chip Hộ chiếu điện tử ICAO 9303 + Liveness.
class PassportIcaoSessionResult {
  PassportIcaoSessionResult({
    required this.success,
    required this.vendorSessionToken,
    required this.passportMaskedNumber,
    required this.nationalityIso3,
    required this.fullName,
    required this.passiveAuthPassed,
    required this.livenessScore,
    required this.hardwareHasNfc,
    required this.attemptNumber,
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final String vendorSessionToken;
  final String passportMaskedNumber;
  final String nationalityIso3;
  final String fullName;
  final bool passiveAuthPassed;
  final double livenessScore;
  final bool hardwareHasNfc;
  final int attemptNumber;
  final String? errorCode;
  final String? errorMessage;
}

@HostApi()
abstract class EkycHostApi {
  @async
  NfcHardwareStatus checkNfcAvailability();

  @async
  bool isNfcSupported();

  @async
  EkycSessionResult startCccdNfcAndLiveness(EkycStartRequest request);

  @async
  DriverLicenseOcrResult scanDriverLicense(String sessionId);

  void cancelActiveSession();

  @async
  PassportIcaoSessionResult startPassportIcaoNfcAndLiveness(
    PassportIcaoStartRequest request,
  );
}
