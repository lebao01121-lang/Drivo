import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/feature_flags_provider.dart';
import '../../../core/config/system_config_provider.dart';
import '../data/growth_repository_impl.dart';
import '../domain/growth_entities.dart';

/// Bộ quản lý Thành phố đang chọn (`SGN` TP.HCM / `HAN` Hà Nội — chia sẻ giữa Discovery & Growth).
final class SelectedCityNotifier extends Notifier<DrivoCityCode> {
  @override
  DrivoCityCode build() => DrivoCityCode.sgn;

  bool selectCity(DrivoCityCode city) {
    final flags = ref.read(featureFlagsProvider);
    if (city == DrivoCityCode.han && !flags.isHanoiExpansionEnabled) {
      return false;
    }
    state = city;
    return true;
  }
}

final selectedCityProvider =
    NotifierProvider<SelectedCityNotifier, DrivoCityCode>(
      SelectedCityNotifier.new,
    );

@immutable
final class GrowthUiState {
  const GrowthUiState({
    required this.activeCity,
    required this.hanoiEnabled,
    required this.vouchers,
    required this.referral,
    required this.repeatBenefit,
    this.appliedVoucher,
    this.isApplying = false,
    this.errorMessage,
  });

  final DrivoCityCode activeCity;
  final bool hanoiEnabled;
  final List<VoucherOfferEntity> vouchers;
  final ReferralProgramSummary referral;
  final RepeatRenterBenefit repeatBenefit;
  final VoucherApplyDecision? appliedVoucher;
  final bool isApplying;
  final String? errorMessage;

  GrowthUiState copyWith({
    DrivoCityCode? activeCity,
    bool? hanoiEnabled,
    List<VoucherOfferEntity>? vouchers,
    ReferralProgramSummary? referral,
    RepeatRenterBenefit? repeatBenefit,
    VoucherApplyDecision? appliedVoucher,
    bool? isApplying,
    String? errorMessage,
    bool clearError = false,
  }) {
    return GrowthUiState(
      activeCity: activeCity ?? this.activeCity,
      hanoiEnabled: hanoiEnabled ?? this.hanoiEnabled,
      vouchers: vouchers ?? this.vouchers,
      referral: referral ?? this.referral,
      repeatBenefit: repeatBenefit ?? this.repeatBenefit,
      appliedVoucher: appliedVoucher ?? this.appliedVoucher,
      isApplying: isApplying ?? this.isApplying,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final class GrowthNotifier extends Notifier<GrowthUiState> {
  @override
  GrowthUiState build() {
    final city = ref.watch(selectedCityProvider);
    final flags = ref.watch(featureFlagsProvider);
    final config = ref.watch(systemConfigProvider);
    final repo = ref.read(growthRepositoryProvider);

    return GrowthUiState(
      activeCity: city,
      hanoiEnabled: flags.isHanoiExpansionEnabled,
      vouchers: repo.loadVoucherCatalog(),
      referral: repo.loadReferralSummary(
        unlockDaysAfterComplete: config.referralUnlockDaysAfterComplete,
      ),
      repeatBenefit: RepeatRenterBenefit(
        completedTripsCount: 3,
        platformFeeDiscountRate: config.repeatRenterFeeDiscountRate,
        sameOwnerBoostedDiscountRate: config.sameOwnerRepeatDiscountRate,
        isSameOwnerBooking: true,
      ),
    );
  }

  void switchCity(DrivoCityCode city) {
    final ok = ref.read(selectedCityProvider.notifier).selectCity(city);
    if (!ok) {
      state = state.copyWith(
        errorMessage: 'Khu vực Hà Nội đang chờ mở cổng Gate 1 (flag_gate1_hanoi_expansion).',
      );
      return;
    }
    state = state.copyWith(activeCity: city, clearError: true);
  }

  Future<bool> applyVoucherCode(
    String code, {
    int rentalDays = 3,
    int subtotalVnd = 2970000,
    int estimatedCmBeforePromoVnd = 350000,
    bool isNewUser = false,
    bool simulateSelfDealing = false,
  }) async {
    final flags = ref.read(featureFlagsProvider);
    if (!flags.isVoucherReferralEnabled) {
      state = state.copyWith(
        errorMessage: 'Kho ưu đãi đang tạm khóa bởi Feature Flag Gate 1 (flag_gate1_voucher_referral_scale).',
      );
      return false;
    }

    state = state.copyWith(isApplying: true, clearError: true);
    final res = await ref
        .read(growthRepositoryProvider)
        .validateAndApplyVoucher(
          code: code,
          city: state.activeCity,
          rentalDays: rentalDays,
          subtotalVnd: subtotalVnd,
          estimatedCmBeforePromoVnd: estimatedCmBeforePromoVnd,
          isNewUser: isNewUser,
          simulateSelfDealing: simulateSelfDealing,
        );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (decision) {
        state = state.copyWith(
          isApplying: false,
          appliedVoucher: decision,
          errorMessage: decision.applied ? null : decision.messageVi,
        );
        return decision.applied;
      },
      failure: (failure) {
        state = state.copyWith(
          isApplying: false,
          errorMessage: failure.message,
        );
        return false;
      },
    );
  }
}

final growthNotifierProvider =
    NotifierProvider.autoDispose<GrowthNotifier, GrowthUiState>(
      GrowthNotifier.new,
    );
