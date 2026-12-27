import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../../../shared/domain/session_state.dart';
import '../../discovery/data/discovery_repository_impl.dart';
import '../../discovery/domain/discovery_entities.dart';
import '../data/vehicle_detail_repository_impl.dart';
import '../domain/br01_eligibility_use_case.dart';

/// Đầu vào GPLX cho kiểm tra quy tắc **BR-01** trên màn hình Chi tiết xe.
/// Mặc định đồng bộ trực tiếp từ `sessionProvider`, có thể override gọn trong test.
final vehicleDetailLicenseInputProvider = Provider<DriverLicenseInput?>((ref) {
  final session = ref.watch(sessionProvider);
  final lic = session.driverLicense;
  if (lic == null) {
    return null;
  }
  return DriverLicenseInput(
    licenseClass: lic.licenseClass,
    isAutomaticOnly: lic.isAutomaticOnly,
    issuedAtUtc: lic.issuedAt,
    expiresAtUtc: lic.expiresAt,
    holderBirthDateUtc: lic.holderBirthDate,
  );
});

/// Cờ xác thực eKYC NFC / fallback cho **BR-01**, đồng bộ từ `sessionProvider`.
final vehicleDetailKycVerifiedProvider = Provider<bool>((ref) {
  final session = ref.watch(sessionProvider);
  return session.kycLevel == KycLevel.nfcVerified ||
      session.nonNfcFallbackFlagged;
});

/// Tóm tắt điểm tín nhiệm eKYC & trạng thái Zero Cọc từ máy chủ (có thể override trong test).
final vehicleDetailTrustSummaryProvider = Provider<UserTrustSummary>((ref) {
  return ref.watch(discoveryRepositoryProvider).getUserTrustSummary();
});

@immutable
final class VehicleDetailState {
  const VehicleDetailState({
    required this.detail,
    required this.pricingQuote,
    required this.licenseEligibility,
    required this.currentPhotoIndex,
    required this.isFavorite,
    required this.cancelGraceMinutes,
    required this.cancelGraceMinLeadHours,
    required this.minHandoverPoints,
    required this.vehicle,
    required this.eligibility,
    required this.breakdown,
    required this.acceptedInsuranceExclusions,
    required this.insuranceExclusions,
  });

  final VehicleDetail detail;
  final PricingQuote pricingQuote;
  final LicenseEligibilityResult licenseEligibility;
  final int currentPhotoIndex;
  final bool isFavorite;
  final int cancelGraceMinutes;
  final int cancelGraceMinLeadHours;
  final int minHandoverPoints;

  /// Các trường bảo toàn tương thích ngược với `BookingCreationNotifier` & luồng cũ.
  final DiscoveryVehicle vehicle;
  final Br01EligibilityDecision eligibility;
  final VehicleAllInPriceBreakdown breakdown;
  final bool acceptedInsuranceExclusions;
  final List<String> insuranceExclusions;

  bool get canProceedToBook => licenseEligibility.isEligible;

  String get photoCounterLabel =>
      '${currentPhotoIndex + 1} / ${detail.photos.length}';

  String get cancelGracePolicyLabel {
    final hours = cancelGraceMinutes >= 60 && cancelGraceMinutes % 60 == 0
        ? '${cancelGraceMinutes ~/ 60} giờ'
        : '$cancelGraceMinutes phút';
    return 'Miễn phí hủy chuyến trong $hours đầu (khi giờ nhận xe còn ≥ ${cancelGraceMinLeadHours}h)';
  }

  String get handoverPolicyLabel =>
      'Nghiệm thu điện tử $minHandoverPoints+ điểm minh bạch • Hỗ trợ bàn giao nhanh';

  VehicleDetailState copyWith({
    int? currentPhotoIndex,
    bool? isFavorite,
    bool? acceptedInsuranceExclusions,
  }) {
    return VehicleDetailState(
      detail: detail,
      pricingQuote: pricingQuote,
      licenseEligibility: licenseEligibility,
      currentPhotoIndex: currentPhotoIndex ?? this.currentPhotoIndex,
      isFavorite: isFavorite ?? this.isFavorite,
      cancelGraceMinutes: cancelGraceMinutes,
      cancelGraceMinLeadHours: cancelGraceMinLeadHours,
      minHandoverPoints: minHandoverPoints,
      vehicle: vehicle,
      eligibility: eligibility,
      breakdown: breakdown,
      acceptedInsuranceExclusions:
          acceptedInsuranceExclusions ?? this.acceptedInsuranceExclusions,
      insuranceExclusions: insuranceExclusions,
    );
  }
}

/// Riverpod 3.x `.autoDispose.family` Notifier cho màn hình Chi tiết xe (`/r/vehicles/:vehicleId`).
final class VehicleDetailNotifier extends Notifier<VehicleDetailState> {
  VehicleDetailNotifier(this.vehicleId);

  final String vehicleId;

  static const CheckLicenseEligibilityUseCase _eligibilityUseCase =
      CheckLicenseEligibilityUseCase();

  @override
  VehicleDetailState build() {
    final config = ref.watch(systemConfigProvider);
    final license = ref.watch(vehicleDetailLicenseInputProvider);
    final kycVerified = ref.watch(vehicleDetailKycVerifiedProvider);
    final trustSummary = ref.watch(vehicleDetailTrustSummaryProvider);
    final repo = ref.watch(vehicleDetailRepositoryProvider);

    final nowUtc = config.serverAdjustedNowUtc;
    final quoteParams = VehicleDetailQuoteRequestParams(
      standardTripDays: config.standardTripDays > 0
          ? config.standardTripDays
          : 3,
      quoteTtlMinutes: config.quoteTtlMinutes > 0 ? config.quoteTtlMinutes : 15,
      renterServiceFeeRate: config.renterServiceFeeRate,
      dailyInsuranceRateVnd: config.dailyInsuranceRateVnd,
      insuranceDeductibleVnd: config.insuranceDeductibleVnd > 0
          ? config.insuranceDeductibleVnd
          : 2000000,
      standardDepositVnd: config.securityDepositSampleVnd.amount,
      luxuryDepositVnd: config.luxurySecurityDepositVnd.amount,
      fineHold30dVnd: config.fineDepositHoldAmountVnd.amount,
      bookingDepositRatio: config.bookingDepositRate,
      lateGraceMinutes: config.lateGraceMinutes,
      lateHourlyCapVnd: config.lateHourlyCapVnd,
      lateFullDayThresholdHours: config.lateFullDayThresholdHours,
      kmLimitPerDayDefault: config.kmLimitPerDayDefault,
      overKmRateCapVnd: config.overKmRateCapVnd,
      cleaningFeeCapVnd: config.cleaningFeeCapVnd,
      evSocTolerancePercent: config.evSocTolerancePercent,
      evKwhRateVnd: config.evKwhRateVnd,
      fuelUnitPriceVnd: config.fuelUnitPriceVnd,
      p2pBlurRadiusMeters: config.p2pPrivacyBlurRadiusMeters > 0
          ? config.p2pPrivacyBlurRadiusMeters
          : 500,
      cancelGracePeriodMinutes: config.cancelGracePeriodMinutes > 0
          ? config.cancelGracePeriodMinutes
          : 60,
      cancelGraceMinLeadRegularHours: config.cancelGraceMinLeadRegularHours > 0
          ? config.cancelGraceMinLeadRegularHours
          : 24,
      minHandoverPoints: config.minHandoverPoints > 0
          ? config.minHandoverPoints
          : 16,
      nowUtc: nowUtc,
    );

    final bundle = repo.loadDetailBundleSync(
      vehicleId: vehicleId,
      configParams: quoteParams,
      userEkycTrustScore: trustSummary.ekycTrustScore,
      userZeroDepositUnlocked: trustSummary.isZeroDepositUnlocked,
    );

    final eligibilityParams = EligibilityAndPricingParams(
      standardMinAgeYears: config.standardMinAgeYears > 0
          ? config.standardMinAgeYears
          : 21,
      standardMinTenureMonths: config.standardMinTenureMonths > 0
          ? config.standardMinTenureMonths
          : 12,
      luxuryMinAgeYears: config.luxuryMinAgeYears > 0
          ? config.luxuryMinAgeYears
          : 25,
      luxuryMinTenureMonths: config.luxuryMinTenureMonths > 0
          ? config.luxuryMinTenureMonths
          : 24,
      renterServiceFeeRate: config.renterServiceFeeRate,
      dailyInsuranceRateVnd: config.dailyInsuranceRateVnd,
      standardDepositVnd: config.securityDepositSampleVnd.amount,
      luxuryDepositVnd: config.luxurySecurityDepositVnd.amount,
      fineHold30dVnd: config.fineDepositHoldAmountVnd.amount,
      bookingDepositRatio: config.bookingDepositRate,
    );

    final licenseResult = _eligibilityUseCase.execute(
      kycVerifiedOrFallbackAllowed: kycVerified,
      license: license,
      vehicleTransmission: bundle.detail.transmission,
      vehicleSegment: bundle.detail.segment,
      expectedReturnAtUtc: bundle.pricingQuote.expectedReturnAtUtc,
      nowUtc: nowUtc,
      params: eligibilityParams,
    );

    final quote = bundle.pricingQuote;
    final step1Deposit = (quote.totalAmount.amount * config.bookingDepositRate)
        .round();
    final breakdown = VehicleAllInPriceBreakdown(
      days: quote.rentalDays,
      rentalBaseVnd: quote.rentalBaseAmount.amount,
      serviceFeeVnd: quote.serviceFeeAmount.amount,
      insuranceFeeVnd: quote.insuranceFeeAmount.amount,
      deliveryFeeVnd: quote.deliveryFeeAmount.amount,
      totalCustomerVnd: quote.totalAmount.amount,
      dailyAllInVnd: (quote.totalAmount.amount / quote.rentalDays).round(),
      securityDepositVnd: quote.depositPolicy.securityDeposit.amount,
      fineHold30dVnd: quote.depositPolicy.fineHold30d.amount,
      bookingDepositStep1Vnd: step1Deposit,
    );

    return VehicleDetailState(
      detail: bundle.detail,
      pricingQuote: quote,
      licenseEligibility: licenseResult,
      currentPhotoIndex: 0,
      isFavorite: false,
      cancelGraceMinutes: quoteParams.cancelGracePeriodMinutes,
      cancelGraceMinLeadHours: quoteParams.cancelGraceMinLeadRegularHours,
      minHandoverPoints: quoteParams.minHandoverPoints,
      vehicle: bundle.discoveryVehicle,
      eligibility: Br01EligibilityDecision(
        eligible: licenseResult.isEligible,
        blockingReasons: licenseResult.blockingReasons,
      ),
      breakdown: breakdown,
      acceptedInsuranceExclusions: true,
      insuranceExclusions: quote.insuranceExclusions
          .map((item) => item.description)
          .toList(growable: false),
    );
  }

  void setPhotoIndex(int index) {
    final maxIdx = state.detail.photos.length - 1;
    if (maxIdx < 0) {
      return;
    }
    final clamped = index.clamp(0, maxIdx);
    if (clamped == state.currentPhotoIndex) {
      return;
    }
    state = state.copyWith(currentPhotoIndex: clamped);
  }

  void toggleFavorite() {
    state = state.copyWith(isFavorite: !state.isFavorite);
  }

  void setAcceptedInsuranceExclusions(bool accepted) {
    state = state.copyWith(acceptedInsuranceExclusions: accepted);
  }
}

final vehicleDetailNotifierProvider = NotifierProvider.autoDispose
    .family<VehicleDetailNotifier, VehicleDetailState, String>(
      VehicleDetailNotifier.new,
    );
