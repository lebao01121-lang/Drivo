import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

import '../../discovery/domain/discovery_entities.dart';
import 'vehicle_detail_entities.dart';

export 'vehicle_detail_entities.dart';

/// Hồ sơ GPLX đầu vào cho Rule Engine BR-01 (thuần Dart, không phụ thuộc Flutter).
@immutable
final class DriverLicenseInput {
  const DriverLicenseInput({
    required this.licenseClass,
    required this.isAutomaticOnly,
    required this.issuedAtUtc,
    required this.expiresAtUtc,
    required this.holderBirthDateUtc,
  });

  final String licenseClass;
  final bool isAutomaticOnly;
  final DateTime issuedAtUtc;
  final DateTime expiresAtUtc;
  final DateTime holderBirthDateUtc;
}

/// Tham số động lấy từ `SystemConfig` phục vụ đánh giá BR-01 & tính cây giá All-in 2 lớp.
@immutable
final class EligibilityAndPricingParams {
  const EligibilityAndPricingParams({
    required this.standardMinAgeYears,
    required this.standardMinTenureMonths,
    required this.luxuryMinAgeYears,
    required this.luxuryMinTenureMonths,
    required this.renterServiceFeeRate,
    required this.dailyInsuranceRateVnd,
    required this.standardDepositVnd,
    required this.luxuryDepositVnd,
    required this.fineHold30dVnd,
    required this.bookingDepositRatio,
  });

  final int standardMinAgeYears;
  final int standardMinTenureMonths;
  final int luxuryMinAgeYears;
  final int luxuryMinTenureMonths;
  final double renterServiceFeeRate;
  final int dailyInsuranceRateVnd;
  final int standardDepositVnd;
  final int luxuryDepositVnd;
  final int fineHold30dVnd;
  final double bookingDepositRatio;
}

@immutable
final class Br01EligibilityDecision {
  const Br01EligibilityDecision({
    required this.eligible,
    required this.blockingReasons,
  });

  final bool eligible;
  final List<String> blockingReasons;
}

@immutable
final class VehicleAllInPriceBreakdown {
  const VehicleAllInPriceBreakdown({
    required this.days,
    required this.rentalBaseVnd,
    required this.serviceFeeVnd,
    required this.insuranceFeeVnd,
    required this.deliveryFeeVnd,
    required this.totalCustomerVnd,
    required this.dailyAllInVnd,
    required this.securityDepositVnd,
    required this.fineHold30dVnd,
    required this.bookingDepositStep1Vnd,
  });

  final int days;
  final int rentalBaseVnd;
  final int serviceFeeVnd;
  final int insuranceFeeVnd;
  final int deliveryFeeVnd;
  final int totalCustomerVnd;
  final int dailyAllInVnd;
  final int securityDepositVnd;
  final int fineHold30dVnd;
  final int bookingDepositStep1Vnd;
}

/// Rule Engine **BR-01** chuẩn hóa trả về [LicenseEligibilityResult]:
/// - Hạng `B` sau 01/01/2025 có `isAutomaticOnly = true` -> KHÓA xe số sàn (`MT`).
/// - Hạng cũ `B1_AT` -> KHÓA xe số sàn (`MT`).
/// - Hạng `B` thường, `B2`, `C1`, `C`, `D1`, `D2`, `D`, `LEGACY_C/D/E` -> cho phép cả `AT` & `MT`.
/// - GPLX hết hạn `<= expectedReturnAtUtc` -> KHÓA đặt xe.
/// - Độ tuổi tối thiểu & thâm niên lái xe theo phân khúc (đọc động từ `SystemConfig`).
final class CheckLicenseEligibilityUseCase {
  const CheckLicenseEligibilityUseCase();

  static const Set<String> _manualAllowedClasses = <String>{
    'B',
    'B2',
    'C1',
    'C',
    'D1',
    'D2',
    'D',
    'LEGACY_C',
    'LEGACY_D',
    'LEGACY_E',
  };

  LicenseEligibilityResult execute({
    required bool kycVerifiedOrFallbackAllowed,
    required DriverLicenseInput? license,
    required VehicleTransmission vehicleTransmission,
    required VehicleSegmentType vehicleSegment,
    required DateTime expectedReturnAtUtc,
    required DateTime nowUtc,
    required EligibilityAndPricingParams params,
  }) {
    final reasons = <String>[];
    String? primaryCode;

    if (!kycVerifiedOrFallbackAllowed) {
      primaryCode ??= 'EKYC_REQUIRED';
      reasons.add('Chưa hoàn tất eKYC định danh CCCD gắn chip + Liveness.');
    }

    if (license == null) {
      primaryCode ??= 'LICENSE_MISSING';
      reasons.add('Chưa có hồ sơ GPLX hợp lệ trong tài khoản.');
      return LicenseEligibilityResult(
        isEligible: false,
        blockingReasons: List<String>.unmodifiable(reasons),
        primaryBlockingCode: primaryCode,
      );
    }

    final cls = license.licenseClass.trim().toUpperCase();
    if (vehicleTransmission == VehicleTransmission.mt) {
      if (cls == 'B1_AT') {
        primaryCode ??= 'LICENSE_AT_ONLY_FOR_MT';
        reasons.add(
          'GPLX hạng B1_AT chỉ được điều khiển xe số tự động (AT), không thể đặt xe số sàn (MT).',
        );
      } else if (cls == 'B' && license.isAutomaticOnly) {
        primaryCode ??= 'LICENSE_AT_ONLY_FOR_MT';
        reasons.add(
          'GPLX hạng B (chỉ số tự động sau 01/01/2025) không đủ điều kiện lái xe số sàn (MT).',
        );
      } else if (!_manualAllowedClasses.contains(cls)) {
        primaryCode ??= 'LICENSE_CLASS_UNSUPPORTED';
        reasons.add('Hạng GPLX $cls không phù hợp với dòng xe số sàn này.');
      }
    }

    if (!license.expiresAtUtc.isAfter(expectedReturnAtUtc)) {
      primaryCode ??= 'LICENSE_EXPIRED';
      reasons.add(
        'GPLX sẽ hết hạn trước hoặc vào ngày trả xe dự kiến (BR-01).',
      );
    }

    final minAge = vehicleSegment == VehicleSegmentType.luxury
        ? params.luxuryMinAgeYears
        : params.standardMinAgeYears;
    final minTenure = vehicleSegment == VehicleSegmentType.luxury
        ? params.luxuryMinTenureMonths
        : params.standardMinTenureMonths;

    final ageYears =
        nowUtc.difference(license.holderBirthDateUtc).inDays ~/ 365;
    if (ageYears < minAge) {
      primaryCode ??= 'AGE_BELOW_MIN';
      reasons.add(
        'Phân khúc ${vehicleSegment.name.toUpperCase()} yêu cầu người lái tối thiểu $minAge tuổi (hiện tại $ageYears tuổi).',
      );
    }

    final tenureMonths = nowUtc.difference(license.issuedAtUtc).inDays ~/ 30;
    if (tenureMonths < minTenure) {
      primaryCode ??= 'TENURE_BELOW_MIN';
      reasons.add(
        'Phân khúc ${vehicleSegment.name.toUpperCase()} yêu cầu thâm niên GPLX tối thiểu $minTenure tháng (hiện tại $tenureMonths tháng).',
      );
    }

    return LicenseEligibilityResult(
      isEligible: reasons.isEmpty,
      blockingReasons: List<String>.unmodifiable(reasons),
      primaryBlockingCode: primaryCode,
    );
  }
}

/// Rule Engine **BR-01** tương thích ngược cho các bài test và luồng hiện hữu (`EvaluateBr01EligibilityUseCase`).
final class EvaluateBr01EligibilityUseCase {
  const EvaluateBr01EligibilityUseCase();

  static const CheckLicenseEligibilityUseCase _delegate =
      CheckLicenseEligibilityUseCase();

  Br01EligibilityDecision evaluate({
    required bool kycVerifiedOrFallbackAllowed,
    required DriverLicenseInput? license,
    required DiscoveryVehicle vehicle,
    required DateTime expectedReturnAtUtc,
    required DateTime nowUtc,
    required EligibilityAndPricingParams params,
  }) {
    final result = _delegate.execute(
      kycVerifiedOrFallbackAllowed: kycVerifiedOrFallbackAllowed,
      license: license,
      vehicleTransmission: vehicle.transmission,
      vehicleSegment: vehicle.segment,
      expectedReturnAtUtc: expectedReturnAtUtc,
      nowUtc: nowUtc,
      params: params,
    );
    return Br01EligibilityDecision(
      eligible: result.isEligible,
      blockingReasons: result.blockingReasons,
    );
  }
}

/// Tính hiển thị cây giá All-in 2 lớp dựa hoàn toàn vào tham số `SystemConfig`
/// (chỉ dùng xem trước khi chờ `POST /v1/pricing/quotes` từ Backend).
final class ComputeAllInPreviewUseCase {
  const ComputeAllInPreviewUseCase();

  VehicleAllInPriceBreakdown execute({
    required DiscoveryVehicle vehicle,
    required int days,
    required int deliveryFeeVnd,
    required EligibilityAndPricingParams params,
  }) {
    final safeDays = days < 1 ? 1 : days;
    final rentalBase = vehicle.dailyBaseRateVnd * safeDays;
    final serviceFee = (rentalBase * params.renterServiceFeeRate).round();
    final insuranceFee = params.dailyInsuranceRateVnd * safeDays;
    final totalCustomer =
        rentalBase + serviceFee + insuranceFee + deliveryFeeVnd;
    final dailyAllIn = (totalCustomer / safeDays).round();
    final securityDeposit = vehicle.segment == VehicleSegmentType.luxury
        ? params.luxuryDepositVnd
        : params.standardDepositVnd;
    final step1Deposit = (totalCustomer * params.bookingDepositRatio).round();

    return VehicleAllInPriceBreakdown(
      days: safeDays,
      rentalBaseVnd: rentalBase,
      serviceFeeVnd: serviceFee,
      insuranceFeeVnd: insuranceFee,
      deliveryFeeVnd: deliveryFeeVnd,
      totalCustomerVnd: totalCustomer,
      dailyAllInVnd: dailyAllIn,
      securityDepositVnd: securityDeposit,
      fineHold30dVnd: params.fineHold30dVnd,
      bookingDepositStep1Vnd: step1Deposit,
    );
  }
}

abstract interface class VehicleDetailRepository {
  DiscoveryVehicle? findByIdSync(String vehicleId);

  Future<Result<DiscoveryVehicle>> loadVehicleById(String vehicleId);

  VehicleDetailBundle loadDetailBundleSync({
    required String vehicleId,
    required VehicleDetailQuoteRequestParams configParams,
    required int userEkycTrustScore,
    required bool userZeroDepositUnlocked,
  });

  Future<Result<VehicleDetailBundle>> loadDetailBundle({
    required String vehicleId,
    required VehicleDetailQuoteRequestParams configParams,
    required int userEkycTrustScore,
    required bool userZeroDepositUnlocked,
  });
}
