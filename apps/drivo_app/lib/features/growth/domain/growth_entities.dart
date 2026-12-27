import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

/// Thành phố triển khai V1.5 (WS 2 — Multi-City: TP.HCM `SGN` & Hà Nội `HAN`).
enum DrivoCityCode {
  sgn('SGN', 'TP. Hồ Chí Minh', 10.7769, 106.7009),
  han('HAN', 'Hà Nội', 21.0285, 105.8542);

  const DrivoCityCode(
    this.apiCode,
    this.displayNameVi,
    this.centerLat,
    this.centerLng,
  );
  final String apiCode;
  final String displayNameVi;
  final double centerLat;
  final double centerLng;

  static DrivoCityCode fromCode(String raw) {
    return raw.trim().toUpperCase() == 'HAN'
        ? DrivoCityCode.han
        : DrivoCityCode.sgn;
  }
}

/// Mã ưu đãi trong "Kho ưu đãi / Mã giảm giá" (tuyệt đối KHÔNG gọi là "Ví").
@immutable
final class VoucherOfferEntity {
  const VoucherOfferEntity({
    required this.code,
    required this.titleVi,
    required this.cityCodes,
    required this.minRentalDays,
    required this.discountAmountVnd,
    required this.minSubtotalVnd,
    required this.requiresNewUser,
    required this.expiresAtUtc,
    this.cm2GuardPassed = true,
  });

  final String code;
  final String titleVi;
  final List<DrivoCityCode> cityCodes;
  final int minRentalDays;
  final int discountAmountVnd;
  final int minSubtotalVnd;
  final bool requiresNewUser;
  final DateTime expiresAtUtc;
  final bool cm2GuardPassed;
}

@immutable
final class VoucherApplyDecision {
  const VoucherApplyDecision({
    required this.applied,
    required this.code,
    required this.discountVnd,
    required this.messageVi,
    this.blockedByAntiFraud = false,
    this.blockedByCm2Guard = false,
  });

  final bool applied;
  final String code;
  final int discountVnd;
  final String messageVi;
  final bool blockedByAntiFraud;
  final bool blockedByCm2Guard;
}

@immutable
final class ReferralProgramSummary {
  const ReferralProgramSummary({
    required this.referralCode,
    required this.shareUrl,
    required this.unlockDaysAfterCompletedTrip,
    required this.successfulReferrals,
    required this.pendingReferrals,
    required this.rewardPerValidTripVnd,
  });

  final String referralCode;
  final String shareUrl;
  final int unlockDaysAfterCompletedTrip;
  final int successfulReferrals;
  final int pendingReferrals;
  final int rewardPerValidTripVnd;
}

@immutable
final class RepeatRenterBenefit {
  const RepeatRenterBenefit({
    required this.completedTripsCount,
    required this.platformFeeDiscountRate,
    required this.sameOwnerBoostedDiscountRate,
    required this.isSameOwnerBooking,
  });

  final int completedTripsCount;
  final double platformFeeDiscountRate;
  final double sameOwnerBoostedDiscountRate;
  final bool isSameOwnerBooking;

  double get effectiveDiscountRate => completedTripsCount <= 0
      ? 0
      : (isSameOwnerBooking
            ? sameOwnerBoostedDiscountRate
            : platformFeeDiscountRate);

  int computeFeeSavingVnd(int rentalBaseVnd) =>
      (rentalBaseVnd * effectiveDiscountRate).round();
}

/// Nghiệp vụ thuần Dart đánh giá điều kiện Voucher (thành phố, ngày tối thiểu, CM2 Guard, Anti-Fraud).
final class ApplyVoucherUseCase {
  const ApplyVoucherUseCase();

  Result<VoucherApplyDecision> evaluate({
    required String rawCode,
    required List<VoucherOfferEntity> catalog,
    required DrivoCityCode city,
    required int rentalDays,
    required int subtotalVnd,
    required int estimatedContributionMarginBeforePromoVnd,
    required bool isNewUser,
    required bool antiFraudSelfDealingDetected,
    DateTime? nowUtc,
  }) {
    final normalized = rawCode.trim().toUpperCase();
    if (normalized.isEmpty) {
      return const FailureResult<VoucherApplyDecision>(
        ValidationFailure(
          message: 'Vui lòng nhập mã giảm giá từ Kho ưu đãi.',
          code: 'EMPTY_VOUCHER_CODE',
        ),
      );
    }

    if (antiFraudSelfDealingDetected) {
      return Success<VoucherApplyDecision>(
        VoucherApplyDecision(
          applied: false,
          code: normalized,
          discountVnd: 0,
          blockedByAntiFraud: true,
          messageVi: 'Hệ thống Anti-Fraud phát hiện dấu hiệu trùng thiết bị/liên kết bất thường — tạm từ chối áp dụng ưu đãi.',
        ),
      );
    }

    VoucherOfferEntity? match;
    for (final offer in catalog) {
      if (offer.code.toUpperCase() == normalized) {
        match = offer;
        break;
      }
    }
    if (match == null) {
      return FailureResult<VoucherApplyDecision>(
        ValidationFailure(
          message: 'Không tìm thấy mã ưu đãi "$normalized" trong Kho ưu đãi.',
          code: 'VOUCHER_NOT_FOUND',
        ),
      );
    }

    final checkNow = nowUtc ?? DateTime.now().toUtc();
    if (checkNow.isAfter(match.expiresAtUtc)) {
      return FailureResult<VoucherApplyDecision>(
        ValidationFailure(
          message: 'Mã ưu đãi $normalized đã hết hạn sử dụng.',
          code: 'VOUCHER_EXPIRED',
        ),
      );
    }
    if (!match.cityCodes.contains(city)) {
      return FailureResult<VoucherApplyDecision>(
        ValidationFailure(
          message: 'Mã $normalized chưa áp dụng tại ${city.displayNameVi}.',
          code: 'VOUCHER_CITY_MISMATCH',
        ),
      );
    }
    if (rentalDays < match.minRentalDays) {
      return FailureResult<VoucherApplyDecision>(
        ValidationFailure(
          message:
              'Mã $normalized yêu cầu chuyến tối thiểu ${match.minRentalDays} ngày.',
          code: 'VOUCHER_MIN_DAYS',
        ),
      );
    }
    if (subtotalVnd < match.minSubtotalVnd) {
      return FailureResult<VoucherApplyDecision>(
        ValidationFailure(
          message:
              'Đơn chưa đạt giá trị tối thiểu ${Money.vnd(match.minSubtotalVnd).format()} để dùng mã $normalized.',
          code: 'VOUCHER_MIN_SUBTOTAL',
        ),
      );
    }
    if (match.requiresNewUser && !isNewUser) {
      return FailureResult<VoucherApplyDecision>(
        ValidationFailure(
          message: 'Mã $normalized chỉ dành cho chuyến đi đầu tiên.',
          code: 'VOUCHER_NEW_USER_ONLY',
        ),
      );
    }
    // CM2 Guard: không trợ giá âm biên đóng góp CM2.
    if (!match.cm2GuardPassed ||
        match.discountAmountVnd > estimatedContributionMarginBeforePromoVnd) {
      return Success<VoucherApplyDecision>(
        VoucherApplyDecision(
          applied: false,
          code: normalized,
          discountVnd: 0,
          blockedByCm2Guard: true,
          messageVi:
              'Mã $normalized vượt ngưỡng bảo vệ biên CM2 cho chuyến này — vui lòng chọn ưu đãi phù hợp.',
        ),
      );
    }

    return Success<VoucherApplyDecision>(
      VoucherApplyDecision(
        applied: true,
        code: normalized,
        discountVnd: match.discountAmountVnd,
        messageVi:
            'Đã áp dụng mã $normalized (-${Money.vnd(match.discountAmountVnd).format()}) từ Kho ưu đãi.',
      ),
    );
  }
}

abstract interface class GrowthRepository {
  List<VoucherOfferEntity> loadVoucherCatalog();

  Future<Result<VoucherApplyDecision>> validateAndApplyVoucher({
    required String code,
    required DrivoCityCode city,
    required int rentalDays,
    required int subtotalVnd,
    required int estimatedCmBeforePromoVnd,
    required bool isNewUser,
    bool simulateSelfDealing = false,
  });

  ReferralProgramSummary loadReferralSummary({
    required int unlockDaysAfterComplete,
  });
}
