import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/feature_flags_provider.dart';
import '../../../core/config/system_config_provider.dart';
import '../data/trust_repository_impl.dart';
import '../domain/trust_entities.dart';

@immutable
final class TrustUiState {
  const TrustUiState({
    required this.profile,
    this.mlAssessment,
    this.isSubmittingAppeal = false,
    this.appealReceipt,
    this.errorMessage,
  });

  final TrustProfileEntity profile;
  final TrustScoreMlV2Assessment? mlAssessment;
  final bool isSubmittingAppeal;
  final TrustAppealReceipt? appealReceipt;
  final String? errorMessage;

  TrustUiState copyWith({
    TrustProfileEntity? profile,
    TrustScoreMlV2Assessment? mlAssessment,
    bool? isSubmittingAppeal,
    TrustAppealReceipt? appealReceipt,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TrustUiState(
      profile: profile ?? this.profile,
      mlAssessment: mlAssessment ?? this.mlAssessment,
      isSubmittingAppeal: isSubmittingAppeal ?? this.isSubmittingAppeal,
      appealReceipt: appealReceipt ?? this.appealReceipt,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final class TrustNotifier extends Notifier<TrustUiState> {
  @override
  TrustUiState build() {
    final config = ref.watch(systemConfigProvider);
    final flags = ref.watch(featureFlagsProvider);
    final profile = const EvaluateTrustProfileUseCase().evaluate(
      completedTrips: 5,
      gplxTenureMonths: 36,
      onTimeReturnRate: 0.96,
      openDisputesOrViolations: 0,
      isLiveMode: flags.isTrustScoreLive,
      operatingDaysCollected: flags.operatingDaysData,
      minOperatingDaysRequired: config.trustMinOperatingDaysForLive,
      tierSCapVnd: config.trustTierSVehicleCapVnd,
      tierACapVnd: config.trustTierAVehicleCapVnd,
      tierBCapVnd: config.trustTierBVehicleCapVnd,
      tierCCapVnd: config.trustTierCVehicleCapVnd,
      tierSFactor: config.trustTierSDepositFactor,
      tierAFactor: config.trustTierADepositFactor,
      tierBFactor: config.trustTierBDepositFactor,
      tierCFactor: config.trustTierCDepositFactor,
      vehicleHasActiveGps: true,
      ownerZeroDepositOptIn: true,
    );
    final mlAssessment = const EvaluateTrustScoreMlV2UseCase().evaluate(
      completedTrips: 5,
      gplxTenureMonths: 36,
      onTimeReturnRate: 0.96,
      openDisputesOrViolations: 0,
      ruleBasedV1TierCode: profile.tierCode,
      mlFlagEnabled: flags.isTrustScoreMlEnabled,
      labeledCompletedTripsCount: flags.mlLabeledTripsCount,
      minLabeledTripsRequired: config.trustMlMinLabeledTrips > 0
          ? config.trustMlMinLabeledTrips
          : 10000,
    );
    return TrustUiState(profile: profile, mlAssessment: mlAssessment);
  }

  Future<void> refreshMlAssessment() async {
    final config = ref.read(systemConfigProvider);
    final flags = ref.read(featureFlagsProvider);
    final res = await ref
        .read(trustRepositoryProvider)
        .fetchTrustScoreMlV2(
          completedTrips: 5,
          gplxTenureMonths: 36,
          onTimeReturnRate: 0.96,
          openDisputesOrViolations: 0,
          ruleBasedV1TierCode: state.profile.tierCode,
          mlFlagEnabled: flags.isTrustScoreMlEnabled,
          labeledCompletedTripsCount: flags.mlLabeledTripsCount,
          minLabeledTripsRequired: config.trustMlMinLabeledTrips > 0
              ? config.trustMlMinLabeledTrips
              : 10000,
        );
    if (!ref.mounted) {
      return;
    }
    res.when(
      success: (assessment) {
        state = state.copyWith(mlAssessment: assessment, clearError: true);
      },
      failure: (err) {
        state = state.copyWith(errorMessage: err.message);
      },
    );
  }

  Future<bool> submitHumanReviewAppeal(String reason) async {
    state = state.copyWith(isSubmittingAppeal: true, clearError: true);
    final result = await ref
        .read(trustRepositoryProvider)
        .submitHumanReviewAppeal(
          reason: reason,
          currentTierCode: state.profile.tierCode,
        );
    if (!ref.mounted) {
      return false;
    }
    return result.when(
      success: (receipt) {
        state = state.copyWith(
          isSubmittingAppeal: false,
          appealReceipt: receipt,
        );
        return true;
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmittingAppeal: false,
          errorMessage: failure.message,
        );
        return false;
      },
    );
  }
}

final trustNotifierProvider =
    NotifierProvider.autoDispose<TrustNotifier, TrustUiState>(
      TrustNotifier.new,
    );
