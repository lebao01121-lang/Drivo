import 'package:drivo_core/drivo_core.dart';

import '../entities/dispute_entities.dart';

/// Kiểm tra điều kiện cửa sổ khiếu nại 24h (`BR-06`) và quyền kháng nghị 1 lần trong SLA (`BR-07`).
final class DisputeWindowValidator {
  const DisputeWindowValidator();

  Result<void> validateFiling({
    required String bookingStatusApi,
    required DateTime checkoutCompletedAtUtc,
    required DateTime nowUtc,
    required DisputePolicyConfig policy,
    required String description,
    required List<DisputeEvidenceItem> evidenceItems,
  }) {
    if (bookingStatusApi != 'SETTLEMENT_WINDOW_24H' &&
        bookingStatusApi != 'IN_PROGRESS' &&
        bookingStatusApi != 'DISPUTED') {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Chỉ có thể mở tranh chấp khi trả xe hoặc trong cửa sổ đối soát 24 giờ (SETTLEMENT_WINDOW_24H).',
          code: 'DISPUTE_INVALID_BOOKING_STATUS',
        ),
      );
    }

    final windowDeadline = checkoutCompletedAtUtc.add(
      Duration(hours: policy.hiddenDamageWindowHours),
    );
    if (bookingStatusApi == 'SETTLEMENT_WINDOW_24H' &&
        nowUtc.isAfter(windowDeadline)) {
      return FailureResult<void>(
        ValidationFailure(
          message:
              'Đã quá cửa sổ khiếu nại hư hỏng kín ${policy.hiddenDamageWindowHours} giờ sau Check-out.',
          code: 'DISPUTE_WINDOW_EXPIRED',
        ),
      );
    }

    if (description.trim().length < 15) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Vui lòng mô tả chi tiết hư hại hoặc bất đồng tối thiểu 15 ký tự.',
          code: 'DISPUTE_DESCRIPTION_TOO_SHORT',
        ),
      );
    }

    if (evidenceItems.isEmpty) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Cần đính kèm tối thiểu 1 bằng chứng ảnh hoặc video WORM có mã băm SHA-256.',
          code: 'DISPUTE_EVIDENCE_REQUIRED',
        ),
      );
    }

    return const Success<void>(null);
  }

  Result<void> validateOneTimeAppeal({
    required DisputeCaseEntity dispute,
    required DateTime nowUtc,
    required String appealReason,
  }) {
    if (dispute.status != DisputeCaseStatus.resolved ||
        dispute.resolution == null) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Chỉ được gửi kháng nghị sau khi Admin ban hành quyết định phân bổ.',
          code: 'APPEAL_NOT_READY',
        ),
      );
    }

    if (dispute.appealCount >= dispute.maxAppealCount) {
      return FailureResult<void>(
        ValidationFailure(
          message:
              'Mỗi hồ sơ tranh chấp chỉ được kháng nghị tối đa ${dispute.maxAppealCount} lần theo quy tắc BR-07.',
          code: 'APPEAL_LIMIT_REACHED',
        ),
      );
    }

    if (nowUtc.isAfter(dispute.resolution!.appealDeadlineUtc)) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Đã quá thời hạn SLA để gửi kháng nghị cho quyết định phân bổ này.',
          code: 'APPEAL_SLA_EXPIRED',
        ),
      );
    }

    if (appealReason.trim().length < 15) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Vui lòng nêu rõ lý do kháng nghị và chứng cứ đối chiếu (tối thiểu 15 ký tự).',
          code: 'APPEAL_REASON_TOO_SHORT',
        ),
      );
    }

    return const Success<void>(null);
  }
}

/// Bộ tính bồi thường ngày xe nằm xưởng (Loss of Use) có trần theo tham số `SystemConfig` (`BR-04`).
final class LossOfUseCalculator {
  const LossOfUseCalculator();

  Result<LossOfUseBreakdown> calculate({
    required int repairDays,
    required Money dailyBaseRate,
    required Money depositGuarantee,
    required DisputePolicyConfig policy,
  }) {
    if (repairDays < 0) {
      return const FailureResult<LossOfUseBreakdown>(
        ValidationFailure(
          message: 'Số ngày xe nằm xưởng không được âm.',
          code: 'LOU_INVALID_DAYS',
        ),
      );
    }
    if (dailyBaseRate.isNegative || depositGuarantee.isNegative) {
      return const FailureResult<LossOfUseBreakdown>(
        ValidationFailure(
          message: 'Giá thuê ngày và cọc bảo đảm không hợp lệ.',
          code: 'LOU_INVALID_MONEY',
        ),
      );
    }

    final cappedDays = repairDays > policy.lossOfUseMaxDaysCap
        ? policy.lossOfUseMaxDaysCap
        : repairDays;
    final rawAmount =
        (cappedDays * dailyBaseRate.amount * policy.lossOfUseDailyRatio)
            .round();
    final capAmount =
        (depositGuarantee.amount * policy.lossOfUseMaxDepositPercentCap)
            .round();
    final finalAmount = rawAmount > capAmount ? capAmount : rawAmount;

    return Success<LossOfUseBreakdown>(
      LossOfUseBreakdown(
        requestedRepairDays: repairDays,
        cappedRepairDays: cappedDays,
        dailyBaseRate: dailyBaseRate,
        dailyCompensationRate: policy.lossOfUseDailyRatio,
        rawLossOfUse: Money.vnd(rawAmount),
        capAmount: Money.vnd(capAmount),
        finalCappedLossOfUse: Money.vnd(finalAmount),
      ),
    );
  }
}

/// Bộ tính dòng thời gian đếm ngược SLA tự động cho Dispute Center (WS 4).
///
/// Các mốc: `Evidence -> Response -> Admin Decision -> 1-time Appeal -> Auto-execute deposit split / Pre-auth capture`.
final class DisputeSlaEvaluator {
  const DisputeSlaEvaluator();

  DisputeSlaTimeline evaluate({
    required DisputeCaseEntity dispute,
    required DisputePolicyConfig policy,
    required DateTime nowUtc,
  }) {
    final evidenceDeadline = dispute.checkoutCompletedAtUtc.add(
      Duration(hours: policy.evidenceSlaHours),
    );
    final peerResponseDeadline = dispute.createdAtUtc.add(
      Duration(hours: policy.peerResponseSlaHours),
    );
    final adminAnchor = dispute.peerRespondedAtUtc ?? peerResponseDeadline;
    final adminDecisionDeadline = adminAnchor.add(
      Duration(hours: policy.adminDecisionSlaHours),
    );
    final appealDeadline =
        dispute.resolution?.appealDeadlineUtc ??
        adminDecisionDeadline.add(Duration(hours: policy.appealSlaHours));
    final autoExecDeadline = appealDeadline;

    final autoMode = dispute.isPreAuthGuarantee
        ? DisputeAutoExecuteMode.preAuthCaptureAndRelease
        : DisputeAutoExecuteMode.depositSplitAtTgtt;

    final appealExpiredWithoutAppeal =
        dispute.status == DisputeCaseStatus.resolved &&
        dispute.appealCount == 0 &&
        nowUtc.isAfter(appealDeadline);
    final autoExecuted =
        dispute.autoExecutedAtUtc != null ||
        dispute.status == DisputeCaseStatus.appealResolved ||
        appealExpiredWithoutAppeal;

    final DisputeSlaStage currentStage;
    if (autoExecuted) {
      currentStage = DisputeSlaStage.autoExecuteSettlement;
    } else if (dispute.status == DisputeCaseStatus.resolved ||
        dispute.status == DisputeCaseStatus.appealed) {
      currentStage = DisputeSlaStage.oneTimeAppeal;
    } else if (dispute.status == DisputeCaseStatus.underAdminReview &&
        (dispute.peerRespondedAtUtc != null ||
            nowUtc.isAfter(peerResponseDeadline))) {
      currentStage = DisputeSlaStage.adminDecision;
    } else if (dispute.evidenceItems.isNotEmpty) {
      currentStage = DisputeSlaStage.peerResponse;
    } else {
      currentStage = DisputeSlaStage.evidenceSubmission;
    }

    Duration remainingOf(DateTime deadline) {
      final diff = deadline.difference(nowUtc);
      return diff.isNegative ? Duration.zero : diff;
    }

    DisputeSlaStageStatus statusFor(DisputeSlaStage stage) {
      if (autoExecuted && stage == DisputeSlaStage.autoExecuteSettlement) {
        return DisputeSlaStageStatus.expiredAutoExecuted;
      }
      if (stage.index < currentStage.index) {
        return DisputeSlaStageStatus.completed;
      }
      if (stage == currentStage) {
        return DisputeSlaStageStatus.active;
      }
      return DisputeSlaStageStatus.upcoming;
    }

    final stages = <DisputeSlaStageSnapshot>[
      DisputeSlaStageSnapshot(
        stage: DisputeSlaStage.evidenceSubmission,
        status: statusFor(DisputeSlaStage.evidenceSubmission),
        deadlineUtc: evidenceDeadline,
        remainingDuration: remainingOf(evidenceDeadline),
        noteVi:
            'Đã khóa ${dispute.evidenceItems.length} bằng chứng WORM SHA-256 trong cửa sổ ${policy.evidenceSlaHours}h.',
      ),
      DisputeSlaStageSnapshot(
        stage: DisputeSlaStage.peerResponse,
        status: statusFor(DisputeSlaStage.peerResponse),
        deadlineUtc: peerResponseDeadline,
        remainingDuration: remainingOf(peerResponseDeadline),
        noteVi: dispute.peerRespondedAtUtc != null
            ? 'Bên đối ứng đã gửi giải trình và ảnh đối chiếu.'
            : 'Hạn phản hồi của bên đối ứng trong ${policy.peerResponseSlaHours}h kể từ khi mở hồ sơ.',
      ),
      DisputeSlaStageSnapshot(
        stage: DisputeSlaStage.adminDecision,
        status: statusFor(DisputeSlaStage.adminDecision),
        deadlineUtc: adminDecisionDeadline,
        remainingDuration: remainingOf(adminDecisionDeadline),
        noteVi: dispute.resolution != null
            ? 'Admin đã thẩm định hồ sơ và công bố phân bổ.'
            : 'Admin thẩm định chứng cứ WORM trong SLA ${policy.adminDecisionSlaHours}h.',
      ),
      DisputeSlaStageSnapshot(
        stage: DisputeSlaStage.oneTimeAppeal,
        status: statusFor(DisputeSlaStage.oneTimeAppeal),
        deadlineUtc: appealDeadline,
        remainingDuration: remainingOf(appealDeadline),
        noteVi:
            'Quyền kháng nghị 1 lần duy nhất (${dispute.appealCount}/${dispute.maxAppealCount}) trong ${policy.appealSlaHours}h.',
      ),
      DisputeSlaStageSnapshot(
        stage: DisputeSlaStage.autoExecuteSettlement,
        status: statusFor(DisputeSlaStage.autoExecuteSettlement),
        deadlineUtc: autoExecDeadline,
        remainingDuration: remainingOf(autoExecDeadline),
        noteVi: autoExecuted
            ? _buildAutoExecuteSummary(dispute, autoMode)
            : 'Tự động kích hoạt khi hết hạn SLA kháng nghị: ${autoMode.labelVi}.',
      ),
    ];

    final activeSnapshot = stages.firstWhere(
      (s) => s.stage == currentStage,
      orElse: () => stages.last,
    );

    return DisputeSlaTimeline(
      currentStage: currentStage,
      stages: List<DisputeSlaStageSnapshot>.unmodifiable(stages),
      activeDeadlineUtc: activeSnapshot.deadlineUtc,
      activeRemaining: activeSnapshot.remainingDuration,
      autoExecuteTriggered: autoExecuted,
      autoExecuteMode: autoMode,
      autoExecuteSummaryVi: _buildAutoExecuteSummary(dispute, autoMode),
    );
  }

  String _buildAutoExecuteSummary(
    DisputeCaseEntity dispute,
    DisputeAutoExecuteMode mode,
  ) {
    final res = dispute.resolution;
    if (res == null) {
      return 'Khi hết hạn SLA, hệ thống tự động thực thi: ${mode.labelVi}.';
    }
    if (mode == DisputeAutoExecuteMode.preAuthCaptureAndRelease) {
      return 'Hết hạn SLA — Tự động thu (capture) ${res.ownerAward.format()} từ khoản phong tỏa Pre-auth và giải tỏa ${res.depositRefundToRenter.format()} cho khách thuê.';
    }
    return 'Hết hạn SLA — Tự động phân bổ cọc tại TGTT: chi trả chủ xe ${res.ownerAward.format()} và hoàn khách thuê ${res.depositRefundToRenter.format()}.';
  }
}
