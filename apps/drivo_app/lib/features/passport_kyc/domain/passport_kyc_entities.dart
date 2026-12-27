import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

/// Phân loại bằng lái quốc tế mở rộng quy tắc BR-01 cho khách du lịch nước ngoài tại Việt Nam.
enum InternationalLicenseType {
  vnConvertedLicense(
    'VN_CONVERTED_LICENSE',
    'GPLX Việt Nam đã chuyển đổi',
    'Converted Vietnamese Driver License',
  ),
  vienna1968Idp(
    'VIENNA_1968_IDP',
    'IDP Công ước Vienna 1968 (+ Bằng gốc)',
    'Vienna 1968 Convention IDP (+ Home License)',
  ),
  geneva1949Idp(
    'GENEVA_1949_IDP',
    'IDP Công ước Geneva 1949',
    'Geneva 1949 Convention IDP',
  ),
  rawForeignLicenseOnly(
    'RAW_FOREIGN_LICENSE_ONLY',
    'Bằng lái nước ngoài chưa chuyển đổi',
    'Raw Foreign License (No 1968 IDP)',
  );

  const InternationalLicenseType(this.apiValue, this.labelVi, this.labelEn);
  final String apiValue;
  final String labelVi;
  final String labelEn;

  String labelForLocale(String languageCode) =>
      languageCode.toLowerCase() == 'en' ? labelEn : labelVi;
}

@immutable
final class PassportMrzInput {
  const PassportMrzInput({
    required this.mrzDocumentNumber,
    required this.dateOfBirthYymmdd,
    required this.expiryDateYymmdd,
    this.nationalityIso3 = 'GBR',
  });

  final String mrzDocumentNumber;
  final String dateOfBirthYymmdd;
  final String expiryDateYymmdd;
  final String nationalityIso3;
}

@immutable
final class PassportNfcVerificationResult {
  const PassportNfcVerificationResult({
    required this.verificationId,
    required this.passportMaskedNumber,
    required this.nationalityIso3,
    required this.fullName,
    required this.icao9303Verified,
    required this.passiveAuthPassed,
    required this.livenessScore,
    required this.hardwareHasNfc,
    required this.verifiedAtUtc,
  });

  final String verificationId;
  final String passportMaskedNumber;
  final String nationalityIso3;
  final String fullName;
  final bool icao9303Verified;
  final bool passiveAuthPassed;
  final double livenessScore;
  final bool hardwareHasNfc;
  final DateTime verifiedAtUtc;
}

@immutable
final class InternationalLicenseEligibilityResult {
  const InternationalLicenseEligibilityResult({
    required this.selfDriveEligible,
    required this.licenseType,
    required this.reasonCode,
    required this.explanationVi,
    required this.explanationEn,
    this.chauffeurRedirectRoute = '/r/chauffeur',
    this.chauffeurCtaLabelVi = 'Đặt dịch vụ Xe có tài xế (Biển vàng)',
    this.chauffeurCtaLabelEn = 'Book Chauffeur Service',
  });

  final bool selfDriveEligible;
  final InternationalLicenseType licenseType;
  final String reasonCode;
  final String explanationVi;
  final String explanationEn;
  final String chauffeurRedirectRoute;
  final String chauffeurCtaLabelVi;
  final String chauffeurCtaLabelEn;

  bool get selfDriveLocked => !selfDriveEligible;

  String explanationForLocale(String languageCode) =>
      languageCode.toLowerCase() == 'en' ? explanationEn : explanationVi;

  String chauffeurCtaForLocale(String languageCode) =>
      languageCode.toLowerCase() == 'en'
      ? chauffeurCtaLabelEn
      : chauffeurCtaLabelVi;
}

/// Nghiệp vụ thuần Dart xác thực đầu vào MRZ ICAO 9303 & đánh giá quyền lái xe tự lái (BR-01 Quốc tế).
final class EvaluateInternationalLicenseBr01UseCase {
  const EvaluateInternationalLicenseBr01UseCase();

  static final RegExp _yymmddRegex = RegExp(r'^\d{6}$');

  Result<PassportMrzInput> validateMrz(PassportMrzInput input) {
    final doc = input.mrzDocumentNumber.trim().toUpperCase();
    final dob = input.dateOfBirthYymmdd.trim();
    final exp = input.expiryDateYymmdd.trim();
    if (doc.length < 6) {
      return const FailureResult<PassportMrzInput>(
        ValidationFailure(
          message: 'Số hộ chiếu MRZ phải có tối thiểu 6 ký tự.',
          code: 'INVALID_MRZ_DOCUMENT_NUMBER',
        ),
      );
    }
    if (!_yymmddRegex.hasMatch(dob) || !_yymmddRegex.hasMatch(exp)) {
      return const FailureResult<PassportMrzInput>(
        ValidationFailure(
          message:
              'Ngày sinh và ngày hết hạn MRZ phải theo định dạng 6 số YYMMDD.',
          code: 'INVALID_MRZ_DATE_FORMAT',
        ),
      );
    }
    return Success<PassportMrzInput>(
      PassportMrzInput(
        mrzDocumentNumber: doc,
        dateOfBirthYymmdd: dob,
        expiryDateYymmdd: exp,
        nationalityIso3: input.nationalityIso3.trim().toUpperCase(),
      ),
    );
  }

  InternationalLicenseEligibilityResult evaluateLicense({
    required InternationalLicenseType licenseType,
    required bool homeLicenseValid,
    required DateTime licenseExpiresAtUtc,
    required DateTime expectedReturnAtUtc,
  }) {
    if (!licenseExpiresAtUtc.isAfter(expectedReturnAtUtc)) {
      return InternationalLicenseEligibilityResult(
        selfDriveEligible: false,
        licenseType: licenseType,
        reasonCode: 'LICENSE_EXPIRES_BEFORE_RETURN',
        explanationVi: 'Bằng lái hết hạn trước thời điểm dự kiến trả xe — hệ thống khóa thuê xe tự lái. Bạn có thể chuyển sang đặt Xe có tài xế (Biển vàng).',
        explanationEn: 'Your driving license expires before the planned trip return date — self-drive booking is locked. Please book our licensed yellow-plate Chauffeur Service instead.',
      );
    }

    switch (licenseType) {
      case InternationalLicenseType.vnConvertedLicense:
        return const InternationalLicenseEligibilityResult(
          selfDriveEligible: true,
          licenseType: InternationalLicenseType.vnConvertedLicense,
          reasonCode: 'VN_CONVERTED_LICENSE_APPROVED',
          explanationVi: 'GPLX Việt Nam đã chuyển đổi hợp lệ — đủ điều kiện thuê ô tô tự lái theo BR-01.',
          explanationEn: 'Valid converted Vietnamese driver license — approved for self-drive car rental under Vietnam traffic law.',
        );
      case InternationalLicenseType.vienna1968Idp:
        if (!homeLicenseValid) {
          return const InternationalLicenseEligibilityResult(
            selfDriveEligible: false,
            licenseType: InternationalLicenseType.vienna1968Idp,
            reasonCode: 'VIENNA_1968_MISSING_VALID_HOME_LICENSE',
            explanationVi: 'IDP Công ước Vienna 1968 chỉ có hiệu lực khi xuất trình kèm bằng lái gốc còn hạn tại quốc gia cấp. Tạm khóa tự lái — mời bạn chọn Xe có tài xế.',
            explanationEn: 'A Vienna 1968 IDP is only legally valid in Vietnam when accompanied by your valid national home license. Self-drive is locked; you may Book Chauffeur Service.',
          );
        }
        return const InternationalLicenseEligibilityResult(
          selfDriveEligible: true,
          licenseType: InternationalLicenseType.vienna1968Idp,
          reasonCode: 'VIENNA_1968_IDP_APPROVED',
          explanationVi: 'IDP Công ước Vienna 1968 kèm bằng lái gốc còn hạn hợp lệ tại Việt Nam — mở khóa đặt ô tô tự lái.',
          explanationEn: 'Vienna 1968 Convention IDP with valid home driver license is recognized in Vietnam — self-drive booking unlocked.',
        );
      case InternationalLicenseType.geneva1949Idp:
        return const InternationalLicenseEligibilityResult(
          selfDriveEligible: false,
          licenseType: InternationalLicenseType.geneva1949Idp,
          reasonCode: 'GENEVA_1949_NOT_RECOGNIZED_IN_VIETNAM',
          explanationVi: 'Luật Giao thông đường bộ Việt Nam không công nhận IDP Công ước Geneva 1949 để lái xe tự lái (chỉ chấp nhận GPLX Việt Nam hoặc IDP Vienna 1968 kèm bằng gốc). Hệ thống tự động khóa đặt xe tự lái — vui lòng đặt dịch vụ Xe có tài xế.',
          explanationEn: 'Under Vietnam Road Traffic Law, Geneva 1949 Convention IDPs are NOT valid for self-drive rentals (only a Vietnamese license or Vienna 1968 IDP + valid home license is accepted). Self-drive booking is locked — please Book Chauffeur Service instead.',
        );
      case InternationalLicenseType.rawForeignLicenseOnly:
        return const InternationalLicenseEligibilityResult(
          selfDriveEligible: false,
          licenseType: InternationalLicenseType.rawForeignLicenseOnly,
          reasonCode: 'RAW_FOREIGN_LICENSE_NOT_VALID',
          explanationVi: 'Bằng lái nước ngoài chưa chuyển đổi sang GPLX Việt Nam và không kèm IDP Vienna 1968 không được phép tự lái tại Việt Nam. Hệ thống khóa đặt tự lái — mời bạn chuyển sang Xe có tài xế.',
          explanationEn: 'An unconverted foreign driver license without a Vienna 1968 IDP is not legally valid for self-drive in Vietnam. Self-drive booking is locked — please Book Chauffeur Service.',
        );
    }
  }
}

abstract interface class PassportKycRepository {
  Future<Result<PassportNfcVerificationResult>> readPassportIcaoNfcAndVerify({
    required PassportMrzInput mrzInput,
    bool useSandboxSimulator = true,
  });

  Future<Result<InternationalLicenseEligibilityResult>>
  checkInternationalLicense({
    required InternationalLicenseType licenseType,
    required bool homeLicenseValid,
    required DateTime licenseExpiresAtUtc,
    required DateTime expectedReturnAtUtc,
    String? issuingCountryIso3,
  });
}
