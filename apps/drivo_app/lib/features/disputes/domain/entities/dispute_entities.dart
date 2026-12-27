import 'package:drivo_core/drivo_core.dart';

/// Trạng thái xử lý hồ sơ tranh chấp (`BR-06`, `BR-07`, Sprint 7).
enum DisputeCaseStatus {
  open('OPEN', 'Đã tiếp nhận (Đóng băng cọc tại TGTT)'),
  underAdminReview('UNDER_ADMIN_REVIEW', 'Admin đang thẩm định chứng cứ WORM'),
  resolved('RESOLVED', 'Admin đã ra quyết định phân bổ'),
  appealed('APPEALED', 'Đang xem xét kháng nghị (1 lần duy nhất)'),
  appealResolved('APPEAL_RESOLVED', 'Đã chốt kết quả kháng nghị');

  const DisputeCaseStatus(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Nhóm hư hỏng / bất đồng hợp lệ để mở khiếu nại trong cửa sổ 24 giờ.
enum DisputeCategory {
  hiddenUnderbodyDamage('HIDDEN_UNDERBODY_DAMAGE', 'Hư hỏng kín dưới gầm xe'),
  interiorDamage('INTERIOR_DAMAGE', 'Hư hại khoang nội thất / mùi nặng'),
  engineWarning('ENGINE_WARNING', 'Báo lỗi động cơ / hệ thống điện sau chuyến'),
  exteriorScratch(
    'EXTERIOR_SCRATCH',
    'Vết trầy móp mới so với biên bản nhận xe',
  ),
  surchargeDisagreement(
    'SURCHARGE_DISAGREEMENT',
    'Bất đồng phụ phí vượt km / trễ giờ / ETC',
  ),
  accidentImpound('ACCIDENT_IMPOUND', 'Tai nạn / Phương tiện bị tạm giữ');

  const DisputeCategory(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Loại phương tiện bằng chứng bất biến WORM đính kèm tranh chấp.
enum DisputeEvidenceMediaType {
  photo('PHOTO', 'Ảnh WORM'),
  video('VIDEO', 'Video WORM');

  const DisputeEvidenceMediaType(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Các giai đoạn SLA tự động trong Dispute Center (WS 4 — Automated Dispute Center).
enum DisputeSlaStage {
  evidenceSubmission(
    apiValue: 'EVIDENCE_SUBMISSION',
    labelVi: '1. Nộp bằng chứng WORM',
  ),
  peerResponse(
    apiValue: 'PEER_RESPONSE',
    labelVi: '2. Phản hồi từ bên đối ứng',
  ),
  adminDecision(
    apiValue: 'ADMIN_DECISION',
    labelVi: '3. Thẩm định & Quyết định Admin',
  ),
  oneTimeAppeal(
    apiValue: 'ONE_TIME_APPEAL',
    labelVi: '4. Cửa sổ kháng nghị (1 lần)',
  ),
  autoExecuteSettlement(
    apiValue: 'AUTO_EXECUTE_SETTLEMENT',
    labelVi: '5. Tự động phân bổ cọc / Thu Pre-auth',
  );

  const DisputeSlaStage({required this.apiValue, required this.labelVi});

  final String apiValue;
  final String labelVi;
}

/// Trạng thái từng mốc SLA trên thanh tiến trình trực tiếp.
enum DisputeSlaStageStatus {
  completed('Hoàn tất'),
  active('Đang đếm ngược SLA'),
  upcoming('Chờ tới lượt'),
  expiredAutoExecuted('Hết SLA · Đã tự động thực thi');

  const DisputeSlaStageStatus(this.labelVi);

  final String labelVi;
}

/// Hình thức tự động thực thi khi hết hạn SLA tranh chấp / kháng nghị.
enum DisputeAutoExecuteMode {
  depositSplitAtTgtt('Phân bổ cọc chuyển khoản tại đối tác TGTT'),
  preAuthCaptureAndRelease(
    'Thu phần bồi thường từ Pre-auth thẻ & Giải tỏa phần dư',
  );

  const DisputeAutoExecuteMode(this.labelVi);

  final String labelVi;
}

/// Ảnh chụp trạng thái từng giai đoạn SLA kèm hạn chót và thời lượng còn lại.
final class DisputeSlaStageSnapshot {
  const DisputeSlaStageSnapshot({
    required this.stage,
    required this.status,
    required this.deadlineUtc,
    required this.remainingDuration,
    required this.noteVi,
  });

  final DisputeSlaStage stage;
  final DisputeSlaStageStatus status;
  final DateTime deadlineUtc;
  final Duration remainingDuration;
  final String noteVi;

  bool get isExpired => remainingDuration <= Duration.zero;
}

/// Toàn bộ dòng thời gian SLA tự động cho một hồ sơ tranh chấp.
final class DisputeSlaTimeline {
  const DisputeSlaTimeline({
    required this.currentStage,
    required this.stages,
    required this.activeDeadlineUtc,
    required this.activeRemaining,
    required this.autoExecuteTriggered,
    required this.autoExecuteMode,
    required this.autoExecuteSummaryVi,
  });

  final DisputeSlaStage currentStage;
  final List<DisputeSlaStageSnapshot> stages;
  final DateTime activeDeadlineUtc;
  final Duration activeRemaining;
  final bool autoExecuteTriggered;
  final DisputeAutoExecuteMode autoExecuteMode;
  final String autoExecuteSummaryVi;
}

/// Cấu hình động cho Tranh chấp & Loss of Use (`BR-04`, `BR-06`, `BR-07`) đọc từ `SystemConfig`.
final class DisputePolicyConfig {
  const DisputePolicyConfig({
    required this.hiddenDamageWindowHours,
    required this.appealSlaHours,
    required this.maxAppealCount,
    required this.lossOfUseDailyRatio,
    required this.lossOfUseMaxDaysCap,
    required this.lossOfUseMaxDepositPercentCap,
    this.evidenceSlaHours = 24,
    this.peerResponseSlaHours = 24,
    this.adminDecisionSlaHours = 48,
  });

  /// Cửa sổ khiếu nại hư hỏng kín sau Check-out (mặc định cấu hình 24 giờ).
  final int hiddenDamageWindowHours;

  /// Thời hạn SLA để gửi 1 lần kháng nghị sau khi Admin ra quyết định.
  final int appealSlaHours;

  /// Số lần kháng nghị tối đa (mặc định 1 lần theo `BR-07`).
  final int maxAppealCount;

  /// Tỷ lệ bồi thường mỗi ngày xe nằm xưởng so với giá thuê ngày cơ bản (VD: 0.50).
  final double lossOfUseDailyRatio;

  /// Trần số ngày nằm xưởng tối đa được tính Loss of Use.
  final int lossOfUseMaxDaysCap;

  /// Trần tỷ lệ tối đa Loss of Use so với tổng cọc bảo đảm / khung trần quy chế.
  final double lossOfUseMaxDepositPercentCap;

  /// SLA nộp bổ sung chứng cứ WORM (đọc từ `SystemConfig`).
  final int evidenceSlaHours;

  /// SLA phản hồi của bên đối ứng (đọc từ `SystemConfig`).
  final int peerResponseSlaHours;

  /// SLA thẩm định & ban hành quyết định của Admin (đọc từ `SystemConfig`).
  final int adminDecisionSlaHours;
}

/// Bằng chứng ảnh/video bất biến WORM gắn vào hồ sơ tranh chấp.
final class DisputeEvidenceItem {
  const DisputeEvidenceItem({
    required this.mediaId,
    required this.mediaType,
    required this.sha256Hash,
    required this.serverTimestampUtc,
    required this.caption,
    this.wormLocked = true,
    this.checkpointCode,
  });

  final String mediaId;
  final DisputeEvidenceMediaType mediaType;
  final String sha256Hash;
  final DateTime serverTimestampUtc;
  final String caption;
  final bool wormLocked;
  final String? checkpointCode;
}

/// Bảng tính bồi thường ngày xe nằm xưởng (Loss of Use) có trần theo Quy chế (`BR-04`).
final class LossOfUseBreakdown {
  const LossOfUseBreakdown({
    required this.requestedRepairDays,
    required this.cappedRepairDays,
    required this.dailyBaseRate,
    required this.dailyCompensationRate,
    required this.rawLossOfUse,
    required this.capAmount,
    required this.finalCappedLossOfUse,
  });

  final int requestedRepairDays;
  final int cappedRepairDays;
  final Money dailyBaseRate;
  final double dailyCompensationRate;
  final Money rawLossOfUse;
  final Money capAmount;
  final Money finalCappedLossOfUse;
}

/// Quyết định phân bổ của Admin dựa trên chứng cứ WORM.
final class DisputeResolutionEntity {
  const DisputeResolutionEntity({
    required this.resolvedByAdminId,
    required this.resolvedAtUtc,
    required this.renterLiability,
    required this.ownerAward,
    required this.depositRefundToRenter,
    required this.rationaleVi,
    required this.appealDeadlineUtc,
    this.lossOfUse,
  });

  final String resolvedByAdminId;
  final DateTime resolvedAtUtc;
  final Money renterLiability;
  final Money ownerAward;
  final Money depositRefundToRenter;
  final String rationaleVi;
  final DateTime appealDeadlineUtc;
  final LossOfUseBreakdown? lossOfUse;
}

/// Hồ sơ tranh chấp cho một chuyến đi (`SETTLEMENT_WINDOW_24H -> DISPUTED`).
final class DisputeCaseEntity {
  const DisputeCaseEntity({
    required this.disputeId,
    required this.bookingId,
    required this.filedByRole,
    required this.category,
    required this.status,
    required this.description,
    required this.frozenDeposit,
    required this.filedWithinWindow,
    required this.createdAtUtc,
    required this.checkoutCompletedAtUtc,
    required this.evidenceItems,
    required this.appealCount,
    required this.maxAppealCount,
    this.resolution,
    this.appealReason,
    this.appealedAtUtc,
    this.peerRespondedAtUtc,
    this.autoExecutedAtUtc,
    this.autoExecutedSummaryVi,
    this.isPreAuthGuarantee = false,
  });

  final String disputeId;
  final String bookingId;
  final String filedByRole;
  final DisputeCategory category;
  final DisputeCaseStatus status;
  final String description;

  /// Khoản cọc bảo đảm đang tạm đóng băng tại đối tác TGTT.
  final Money frozenDeposit;
  final bool filedWithinWindow;
  final DateTime createdAtUtc;
  final DateTime checkoutCompletedAtUtc;
  final List<DisputeEvidenceItem> evidenceItems;
  final int appealCount;
  final int maxAppealCount;
  final DisputeResolutionEntity? resolution;
  final String? appealReason;
  final DateTime? appealedAtUtc;
  final DateTime? peerRespondedAtUtc;
  final DateTime? autoExecutedAtUtc;
  final String? autoExecutedSummaryVi;
  final bool isPreAuthGuarantee;

  bool get isDepositFrozen =>
      autoExecutedAtUtc == null &&
      (status == DisputeCaseStatus.open ||
          status == DisputeCaseStatus.underAdminReview ||
          status == DisputeCaseStatus.appealed);

  DisputeCaseEntity copyWith({
    DisputeCaseStatus? status,
    List<DisputeEvidenceItem>? evidenceItems,
    int? appealCount,
    DisputeResolutionEntity? resolution,
    String? appealReason,
    DateTime? appealedAtUtc,
    DateTime? peerRespondedAtUtc,
    DateTime? autoExecutedAtUtc,
    String? autoExecutedSummaryVi,
    bool? isPreAuthGuarantee,
  }) {
    return DisputeCaseEntity(
      disputeId: disputeId,
      bookingId: bookingId,
      filedByRole: filedByRole,
      category: category,
      status: status ?? this.status,
      description: description,
      frozenDeposit: frozenDeposit,
      filedWithinWindow: filedWithinWindow,
      createdAtUtc: createdAtUtc,
      checkoutCompletedAtUtc: checkoutCompletedAtUtc,
      evidenceItems: evidenceItems ?? this.evidenceItems,
      appealCount: appealCount ?? this.appealCount,
      maxAppealCount: maxAppealCount,
      resolution: resolution ?? this.resolution,
      appealReason: appealReason ?? this.appealReason,
      appealedAtUtc: appealedAtUtc ?? this.appealedAtUtc,
      peerRespondedAtUtc: peerRespondedAtUtc ?? this.peerRespondedAtUtc,
      autoExecutedAtUtc: autoExecutedAtUtc ?? this.autoExecutedAtUtc,
      autoExecutedSummaryVi:
          autoExecutedSummaryVi ?? this.autoExecutedSummaryVi,
      isPreAuthGuarantee: isPreAuthGuarantee ?? this.isPreAuthGuarantee,
    );
  }
}
