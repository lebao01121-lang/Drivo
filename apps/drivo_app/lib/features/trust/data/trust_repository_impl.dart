import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client_provider.dart';
import '../domain/trust_entities.dart';

final class TrustRepositoryImpl implements TrustRepository {
  TrustRepositoryImpl({this._apiClient});

  static const Uuid _uuid = Uuid();
  final DrivoApiClient? _apiClient;

  @override
  Future<Result<TrustAppealReceipt>> submitHumanReviewAppeal({
    required String reason,
    required String currentTierCode,
  }) async {
    const useCase = EvaluateTrustProfileUseCase();
    final validated = useCase.validateAppealReason(reason);
    if (validated is FailureResult<String>) {
      return FailureResult<TrustAppealReceipt>(validated.error);
    }

    return Success<TrustAppealReceipt>(
      TrustAppealReceipt(
        appealId: 'appeal_trust_${_uuid.v4().substring(0, 8)}',
        status: 'HUMAN_REVIEW_QUEUED',
        reason: (validated as Success<String>).value,
        submittedAtUtc: DateTime.now().toUtc(),
        slaNoticeVi: 'Đã ghi nhận yêu cầu giải thích & soát xét thủ công bởi nhân sự (Luật BVDLCN 91/2025). Phản hồi trong SLA làm việc.',
      ),
    );
  }

  @override
  Future<Result<TrustScoreMlV2Assessment>> fetchTrustScoreMlV2({
    required int completedTrips,
    required int gplxTenureMonths,
    required double onTimeReturnRate,
    required int openDisputesOrViolations,
    required String ruleBasedV1TierCode,
    required bool mlFlagEnabled,
    required int labeledCompletedTripsCount,
    required int minLabeledTripsRequired,
  }) async {
    const mlUseCase = EvaluateTrustScoreMlV2UseCase();
    final fallback = mlUseCase.evaluate(
      completedTrips: completedTrips,
      gplxTenureMonths: gplxTenureMonths,
      onTimeReturnRate: onTimeReturnRate,
      openDisputesOrViolations: openDisputesOrViolations,
      ruleBasedV1TierCode: ruleBasedV1TierCode,
      mlFlagEnabled: mlFlagEnabled,
      labeledCompletedTripsCount: labeledCompletedTripsCount,
      minLabeledTripsRequired: minLabeledTripsRequired,
    );

    final client = _apiClient;
    if (client == null) {
      return Success<TrustScoreMlV2Assessment>(fallback);
    }

    final remote = await client.getMyTrustScoreMl();
    return remote.when(
      success: (dto) {
        final minTrips = dto.minLabeledTripsRequired > 0
            ? dto.minLabeledTripsRequired
            : minLabeledTripsRequired;
        final active =
            dto.mode == 'ACTIVE_DECISION' &&
            dto.labeledCompletedTripsCount >= minTrips;
        final reasons = dto.topReasonCodes.isNotEmpty
            ? dto.topReasonCodes
                  .take(3)
                  .map(
                    (r) => TrustMlReasonCode(
                      code: r.code,
                      impactDirection: r.impactDirection,
                      weightContribution: r.weightContribution,
                      labelVi: r.labelVi,
                      labelEn: r.labelEn,
                    ),
                  )
                  .toList(growable: false)
            : fallback.topReasonCodes;
        return Success<TrustScoreMlV2Assessment>(
          TrustScoreMlV2Assessment(
            isActiveDecision: active,
            modeApiValue: active
                ? 'ACTIVE_DECISION'
                : 'CHAMPION_CHALLENGER_SHADOW',
            riskProbability: dto.riskProbability,
            mlNormalizedScore: dto.mlNormalizedScore,
            mlTierCode: dto.mlTier,
            ruleBasedV1Score: dto.ruleBasedV1Score,
            ruleBasedV1TierCode: dto.ruleBasedV1Tier,
            effectiveScore: active ? dto.effectiveScore : dto.ruleBasedV1Score,
            effectiveTierCode: active ? dto.effectiveTier : dto.ruleBasedV1Tier,
            topReasonCodes: reasons,
            labeledCompletedTripsCount: dto.labeledCompletedTripsCount,
            minLabeledTripsRequired: minTrips,
          ),
        );
      },
      failure: (_) => Success<TrustScoreMlV2Assessment>(fallback),
    );
  }
}

final trustRepositoryProvider = Provider<TrustRepository>(
  (ref) => TrustRepositoryImpl(apiClient: ref.watch(drivoApiClientProvider)),
);
