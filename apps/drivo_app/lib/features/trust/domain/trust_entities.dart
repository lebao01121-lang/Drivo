import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

/// Tiêu chí công khai, minh bạch từ dữ liệu hợp pháp nội sàn Drivo (BR-11).
///
/// Bất biến: KHÔNG dùng BHXH/CIC/dữ liệu tín dụng bên thứ ba; KHÔNG lộ công thức trọng số chống gian lận nội bộ.
@immutable
final class TrustCriterionProgress {
  const TrustCriterionProgress({
    required this.code,
    required this.titleVi,
    required this.summaryVi,
    required this.progress,
    required this.met,
  });

  final String code;
  final String titleVi;
  final String summaryVi;
  final double progress;
  final bool met;
}

@immutable
final class TrustProfileEntity {
  const TrustProfileEntity({
    required this.tierCode,
    required this.tierLabelVi,
    required this.isLiveMode,
    required this.operatingDaysCollected,
    required this.minOperatingDaysRequired,
    required this.unlockedVehicleValueCapVnd,
    required this.depositFactor,
    required this.criteria,
    required this.zeroDepositConditionsMet,
    required this.zeroDepositExplanationsVi,
  });

  /// Bất biến pháp lý: Chỉ dùng tín hiệu nội sàn hợp pháp (KHÔNG CIC / BHXH).
  static const bool usesExternalCreditBureauData = false;

  final String tierCode;
  final String tierLabelVi;
  final bool isLiveMode;
  final int operatingDaysCollected;
  final int minOperatingDaysRequired;
  final int unlockedVehicleValueCapVnd;
  final double depositFactor;
  final List<TrustCriterionProgress> criteria;
  final bool zeroDepositConditionsMet;
  final List<String> zeroDepositExplanationsVi;
}

@immutable
final class TrustAppealReceipt {
  const TrustAppealReceipt({
    required this.appealId,
    required this.status,
    required this.reason,
    required this.submittedAtUtc,
    required this.slaNoticeVi,
  });

  final String appealId;
  final String status;
  final String reason;
  final DateTime submittedAtUtc;
  final String slaNoticeVi;
}

/// Mã lý do giải thích minh bạch cho mô hình Trust Score ML v2 (WS 5 — Luật 91/2025).
@immutable
final class TrustMlReasonCode {
  const TrustMlReasonCode({
    required this.code,
    required this.impactDirection,
    required this.weightContribution,
    required this.labelVi,
    required this.labelEn,
  });

  final String code;
  final String impactDirection;
  final double weightContribution;
  final String labelVi;
  final String labelEn;

  String labelForLocale(String languageCode) =>
      languageCode.toLowerCase() == 'en' ? labelEn : labelVi;
}

/// Hồ sơ đánh giá Trust Score ML v2 (Champion–Challenger Shadow vs Active Decision >= 10,000 chuyến).
@immutable
final class TrustScoreMlV2Assessment {
  const TrustScoreMlV2Assessment({
    required this.isActiveDecision,
    required this.modeApiValue,
    required this.riskProbability,
    required this.mlNormalizedScore,
    required this.mlTierCode,
    required this.ruleBasedV1Score,
    required this.ruleBasedV1TierCode,
    required this.effectiveScore,
    required this.effectiveTierCode,
    required this.topReasonCodes,
    required this.labeledCompletedTripsCount,
    required this.minLabeledTripsRequired,
  });

  /// Bất biến pháp lý: KHÔNG sử dụng CIC / BHXH bên ngoài.
  static const bool usesExternalCreditData = false;
  static const bool usesBhxhData = false;

  final bool isActiveDecision;
  final String modeApiValue;
  final double riskProbability;
  final int mlNormalizedScore;
  final String mlTierCode;
  final int ruleBasedV1Score;
  final String ruleBasedV1TierCode;
  final int effectiveScore;
  final String effectiveTierCode;
  final List<TrustMlReasonCode> topReasonCodes;
  final int labeledCompletedTripsCount;
  final int minLabeledTripsRequired;

  double get tripsGateProgress {
    final target = minLabeledTripsRequired > 0
        ? minLabeledTripsRequired
        : 10000;
    return (labeledCompletedTripsCount / target).clamp(0.0, 1.0);
  }
}

/// Nghiệp vụ thuần Dart Trust Score ML v2:
/// - Chặn cứng `ACTIVE_DECISION` khi số chuyến hoàn tất có nhãn < 10.000 (`CHAMPION_CHALLENGER_SHADOW`).
/// - Xuất đúng Top 3 mã lý do giải thích minh bạch song ngữ `vi`/`en` từ tín hiệu nội sàn hợp pháp.
final class EvaluateTrustScoreMlV2UseCase {
  const EvaluateTrustScoreMlV2UseCase();

  TrustScoreMlV2Assessment evaluate({
    required int completedTrips,
    required int gplxTenureMonths,
    required double onTimeReturnRate,
    required int openDisputesOrViolations,
    required String ruleBasedV1TierCode,
    required bool mlFlagEnabled,
    required int labeledCompletedTripsCount,
    required int minLabeledTripsRequired,
  }) {
    final minTrips = minLabeledTripsRequired > 0
        ? minLabeledTripsRequired
        : 10000;
    final activeDecision =
        mlFlagEnabled && labeledCompletedTripsCount >= minTrips;

    // Tính xác suất rủi ro và điểm chuẩn hóa thuần từ tín hiệu hợp pháp trên sàn Drivo.
    final tripBoost = (completedTrips.clamp(0, 12) / 12.0) * 0.28;
    final tenureBoost = (gplxTenureMonths.clamp(0, 48) / 48.0) * 0.22;
    final onTimeBoost = onTimeReturnRate.clamp(0.0, 1.0) * 0.35;
    final penalty = openDisputesOrViolations > 0 ? 0.32 : 0.0;
    final riskProb = (0.85 - tripBoost - tenureBoost - onTimeBoost + penalty)
        .clamp(0.02, 0.95);
    final mlScore = ((1.0 - riskProb) * 100).round().clamp(1, 99);
    final mlTier = mlScore >= 88
        ? 'S'
        : mlScore >= 76
        ? 'A'
        : mlScore >= 60
        ? 'B'
        : 'C';
    final v1Score = switch (ruleBasedV1TierCode) {
      'S' => 92,
      'A' => 84,
      'B' => 70,
      _ => 54,
    };

    final reasons = <TrustMlReasonCode>[
      TrustMlReasonCode(
        code: 'ON_TIME_RETURN_RATE',
        impactDirection: onTimeReturnRate >= 0.90 ? 'POSITIVE' : 'NEGATIVE',
        weightContribution: onTimeBoost,
        labelVi:
            'Tỷ lệ trả xe đúng hẹn ${(onTimeReturnRate * 100).round()}% trên Drivo',
        labelEn:
            '${(onTimeReturnRate * 100).round()}% on-time return record on Drivo',
      ),
      TrustMlReasonCode(
        code: 'COMPLETED_TRIPS_HISTORY',
        impactDirection: completedTrips >= 3 ? 'POSITIVE' : 'NEGATIVE',
        weightContribution: tripBoost,
        labelVi: '$completedTrips chuyến hoàn tất không vi phạm hợp đồng',
        labelEn: '$completedTrips completed trips without contract breaches',
      ),
      TrustMlReasonCode(
        code: openDisputesOrViolations == 0
            ? 'GPLX_TENURE_VERIFIED'
            : 'OPEN_DISPUTE_RISK',
        impactDirection: openDisputesOrViolations == 0
            ? 'POSITIVE'
            : 'NEGATIVE',
        weightContribution: openDisputesOrViolations == 0
            ? tenureBoost
            : -penalty,
        labelVi: openDisputesOrViolations == 0
            ? 'Thâm niên GPLX $gplxTenureMonths tháng đã xác thực eKYC NFC'
            : 'Đang có $openDisputesOrViolations tranh chấp/vi phạm chờ đối soát',
        labelEn: openDisputesOrViolations == 0
            ? '$gplxTenureMonths-month verified driver license tenure with NFC eKYC'
            : '$openDisputesOrViolations open dispute/violation pending resolution',
      ),
    ];

    return TrustScoreMlV2Assessment(
      isActiveDecision: activeDecision,
      modeApiValue: activeDecision
          ? 'ACTIVE_DECISION'
          : 'CHAMPION_CHALLENGER_SHADOW',
      riskProbability: riskProb,
      mlNormalizedScore: mlScore,
      mlTierCode: mlTier,
      ruleBasedV1Score: v1Score,
      ruleBasedV1TierCode: ruleBasedV1TierCode,
      effectiveScore: activeDecision ? mlScore : v1Score,
      effectiveTierCode: activeDecision ? mlTier : ruleBasedV1TierCode,
      topReasonCodes: List<TrustMlReasonCode>.unmodifiable(reasons),
      labeledCompletedTripsCount: labeledCompletedTripsCount,
      minLabeledTripsRequired: minTrips,
    );
  }
}

/// Nghiệp vụ thuần Dart đánh giá hạng tín nhiệm, trần giá trị xe mở khóa và khiếu nại soát xét thủ công (Luật 91/2025).
final class EvaluateTrustProfileUseCase {
  const EvaluateTrustProfileUseCase();

  TrustProfileEntity evaluate({
    required int completedTrips,
    required int gplxTenureMonths,
    required double onTimeReturnRate,
    required int openDisputesOrViolations,
    required bool isLiveMode,
    required int operatingDaysCollected,
    required int minOperatingDaysRequired,
    required int tierSCapVnd,
    required int tierACapVnd,
    required int tierBCapVnd,
    required int tierCCapVnd,
    required double tierSFactor,
    required double tierAFactor,
    required double tierBFactor,
    required double tierCFactor,
    required bool vehicleHasActiveGps,
    required bool ownerZeroDepositOptIn,
  }) {
    final String tierCode;
    final String tierLabelVi;
    final int capVnd;
    final double factor;

    if (openDisputesOrViolations == 0 &&
        completedTrips >= 6 &&
        gplxTenureMonths >= 24 &&
        onTimeReturnRate >= 0.95) {
      tierCode = 'S';
      tierLabelVi = 'Hạng S · Khách thuê tin cậy cao';
      capVnd = tierSCapVnd;
      factor = tierSFactor;
    } else if (openDisputesOrViolations == 0 &&
        completedTrips >= 3 &&
        gplxTenureMonths >= 18 &&
        onTimeReturnRate >= 0.90) {
      tierCode = 'A';
      tierLabelVi = 'Hạng A · Hồ sơ ổn định';
      capVnd = tierACapVnd;
      factor = tierAFactor;
    } else if (openDisputesOrViolations == 0 && completedTrips >= 1) {
      tierCode = 'B';
      tierLabelVi = 'Hạng B · Tiêu chuẩn';
      capVnd = tierBCapVnd;
      factor = tierBFactor;
    } else {
      tierCode = 'C';
      tierLabelVi = 'Hạng C · Thành viên mới';
      capVnd = tierCCapVnd;
      factor = tierCFactor;
    }

    final criteria = <TrustCriterionProgress>[
      TrustCriterionProgress(
        code: 'COMPLETED_TRIPS',
        titleVi: 'Số chuyến hoàn tất hợp lệ trên Drivo',
        summaryVi: '$completedTrips chuyến hoàn tất không phát sinh vi phạm',
        progress: (completedTrips / 6).clamp(0.0, 1.0),
        met: completedTrips >= 3,
      ),
      TrustCriterionProgress(
        code: 'GPLX_TENURE',
        titleVi: 'Thâm niên GPLX & định danh eKYC NFC',
        summaryVi: '$gplxTenureMonths tháng kinh nghiệm lái xe hợp lệ',
        progress: (gplxTenureMonths / 24).clamp(0.0, 1.0),
        met: gplxTenureMonths >= 12,
      ),
      TrustCriterionProgress(
        code: 'ON_TIME_RETURN',
        titleVi: 'Tỷ lệ trả xe đúng giờ',
        summaryVi: '${(onTimeReturnRate * 100).round()}% chuyến trả đúng hạn',
        progress: onTimeReturnRate.clamp(0.0, 1.0),
        met: onTimeReturnRate >= 0.90,
      ),
      TrustCriterionProgress(
        code: 'CLEAN_RECORD',
        titleVi: 'Lịch sử không tranh chấp / không vi phạm',
        summaryVi: openDisputesOrViolations == 0
            ? 'Không có tranh chấp hay vi phạm mở'
            : 'Đang có $openDisputesOrViolations hồ sơ cần hoàn tất đối soát',
        progress: openDisputesOrViolations == 0 ? 1.0 : 0.25,
        met: openDisputesOrViolations == 0,
      ),
    ];

    final zeroDepositMet =
        isLiveMode &&
        tierCode == 'S' &&
        vehicleHasActiveGps &&
        ownerZeroDepositOptIn;

    final explanations = <String>[
      isLiveMode
          ? '1. Chế độ hệ thống: LIVE_MODE (đã vượt ngưỡng $minOperatingDaysRequired ngày vận hành).'
          : '1. Chế độ hệ thống: SHADOW_MODE ($operatingDaysCollected/$minOperatingDaysRequired ngày theo dõi trước khi áp dụng).',
      '2. Hạng Tín nhiệm yêu cầu: Hạng S (hiện tại: Hạng $tierCode).',
      vehicleHasActiveGps
          ? '3. Thiết bị định vị an ninh trên xe: Đang hoạt động.'
          : '3. Thiết bị định vị an ninh trên xe: Chưa kích hoạt.',
      ownerZeroDepositOptIn
          ? '4. Chủ xe bật tùy chọn miễn cọc Hạng S: Đã bật.'
          : '4. Chủ xe bật tùy chọn miễn cọc Hạng S: Chưa bật.',
    ];

    return TrustProfileEntity(
      tierCode: tierCode,
      tierLabelVi: tierLabelVi,
      isLiveMode: isLiveMode,
      operatingDaysCollected: operatingDaysCollected,
      minOperatingDaysRequired: minOperatingDaysRequired,
      unlockedVehicleValueCapVnd: capVnd,
      depositFactor: factor,
      criteria: List<TrustCriterionProgress>.unmodifiable(criteria),
      zeroDepositConditionsMet: zeroDepositMet,
      zeroDepositExplanationsVi: List<String>.unmodifiable(explanations),
    );
  }

  Result<String> validateAppealReason(String rawReason) {
    final trimmed = rawReason.trim();
    if (trimmed.length < 15) {
      return const FailureResult<String>(
        ValidationFailure(
          message: 'Vui lòng nêu rõ lý do đề nghị soát xét thủ công (tối thiểu 15 ký tự) theo Luật 91/2025.',
          code: 'APPEAL_REASON_TOO_SHORT',
        ),
      );
    }
    return Success<String>(trimmed);
  }
}

abstract interface class TrustRepository {
  Future<Result<TrustAppealReceipt>> submitHumanReviewAppeal({
    required String reason,
    required String currentTierCode,
  });

  Future<Result<TrustScoreMlV2Assessment>> fetchTrustScoreMlV2({
    required int completedTrips,
    required int gplxTenureMonths,
    required double onTimeReturnRate,
    required int openDisputesOrViolations,
    required String ruleBasedV1TierCode,
    required bool mlFlagEnabled,
    required int labeledCompletedTripsCount,
    required int minLabeledTripsRequired,
  });
}
