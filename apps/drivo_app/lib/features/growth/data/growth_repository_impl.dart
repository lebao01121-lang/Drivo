import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/growth_entities.dart';

final class GrowthRepositoryImpl implements GrowthRepository {
  @override
  List<VoucherOfferEntity> loadVoucherCatalog() {
    final expiry = DateTime.utc(2027, 6, 30);
    return <VoucherOfferEntity>[
      VoucherOfferEntity(
        code: 'DRIVO150K',
        titleVi: 'Giảm 150.000đ chuyến từ 2 ngày (TP.HCM & Hà Nội)',
        cityCodes: const <DrivoCityCode>[DrivoCityCode.sgn, DrivoCityCode.han],
        minRentalDays: 2,
        discountAmountVnd: 150000,
        minSubtotalVnd: 1200000,
        requiresNewUser: false,
        expiresAtUtc: expiry,
      ),
      VoucherOfferEntity(
        code: 'HANOI200K',
        titleVi: 'Ưu đãi mở rộng Hà Nội (Gate 1 · tối thiểu 3 ngày)',
        cityCodes: const <DrivoCityCode>[DrivoCityCode.han],
        minRentalDays: 3,
        discountAmountVnd: 200000,
        minSubtotalVnd: 1800000,
        requiresNewUser: false,
        expiresAtUtc: expiry,
      ),
      VoucherOfferEntity(
        code: 'WELCOME100K',
        titleVi: 'Chào bạn mới giảm 100.000đ chuyến đầu tiên',
        cityCodes: const <DrivoCityCode>[DrivoCityCode.sgn, DrivoCityCode.han],
        minRentalDays: 1,
        discountAmountVnd: 100000,
        minSubtotalVnd: 800000,
        requiresNewUser: true,
        expiresAtUtc: expiry,
      ),
    ];
  }

  @override
  Future<Result<VoucherApplyDecision>> validateAndApplyVoucher({
    required String code,
    required DrivoCityCode city,
    required int rentalDays,
    required int subtotalVnd,
    required int estimatedCmBeforePromoVnd,
    required bool isNewUser,
    bool simulateSelfDealing = false,
  }) async {
    const useCase = ApplyVoucherUseCase();
    return useCase.evaluate(
      rawCode: code,
      catalog: loadVoucherCatalog(),
      city: city,
      rentalDays: rentalDays,
      subtotalVnd: subtotalVnd,
      estimatedContributionMarginBeforePromoVnd: estimatedCmBeforePromoVnd,
      isNewUser: isNewUser,
      antiFraudSelfDealingDetected: simulateSelfDealing,
    );
  }

  @override
  ReferralProgramSummary loadReferralSummary({
    required int unlockDaysAfterComplete,
  }) {
    return ReferralProgramSummary(
      referralCode: 'DRIVO-MINHANH',
      shareUrl: 'https://drivo.vn/gioi-thieu?code=DRIVO-MINHANH',
      unlockDaysAfterCompletedTrip: unlockDaysAfterComplete,
      successfulReferrals: 2,
      pendingReferrals: 1,
      rewardPerValidTripVnd: 150000,
    );
  }
}

final growthRepositoryProvider = Provider<GrowthRepository>(
  (ref) => GrowthRepositoryImpl(),
);
