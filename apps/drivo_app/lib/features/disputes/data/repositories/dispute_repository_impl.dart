import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../domain/entities/dispute_entities.dart';
import '../../domain/repositories/dispute_repository.dart';
import '../../domain/usecases/dispute_usecases.dart';

/// Triển khai kho Tranh chấp cửa sổ 24h (`BR-06`, `BR-07`), tính Loss of Use có trần
/// và gửi kháng nghị 1 lần trong SLA đọc tham số động từ `SystemConfigState`.
final class DisputeRepositoryImpl implements DisputeRepository {
  DisputeRepositoryImpl({
    required this._apiClient,
    required this._readSystemConfig,
    DisputeWindowValidator? validator,
    LossOfUseCalculator? lossOfUseCalculator,
  }) : _validator = validator ?? const DisputeWindowValidator(),
       _lossOfUseCalculator =
           lossOfUseCalculator ?? const LossOfUseCalculator();

  static const Uuid _uuid = Uuid();

  final DrivoApiClient _apiClient;
  final SystemConfigState Function() _readSystemConfig;
  final DisputeWindowValidator _validator;
  final LossOfUseCalculator _lossOfUseCalculator;

  final Map<String, DisputeCaseEntity> _localCache =
      <String, DisputeCaseEntity>{};

  @override
  Future<Result<DisputePolicyConfig>> loadPolicyConfig() async {
    final config = _readSystemConfig();
    final dto = config.dto;
    final windowHours = config.settlementWindowHours > 0
        ? config.settlementWindowHours
        : (dto.readInt(const <String>['ttl.settlement_window_hours']) ?? 24);
    final appealSlaHours =
        dto.readInt(const <String>[
          'dispute.appeal_sla_hours',
          'ttl.dispute_appeal_sla_hours',
        ]) ??
        48;
    final maxAppeals =
        dto.readInt(const <String>['dispute.max_appeal_count']) ?? 1;
    final louDailyRatio =
        dto.readDouble(const <String>['dispute.loss_of_use.daily_ratio']) ??
        0.5;
    final louMaxDays =
        dto.readInt(const <String>['dispute.loss_of_use.max_days_cap']) ?? 5;
    final louMaxDepositPct =
        dto.readDouble(const <String>[
          'dispute.loss_of_use.max_deposit_percent_cap',
        ]) ??
        0.5;
    final evidenceSlaHours =
        dto.readInt(const <String>['dispute.evidence_sla_hours']) ??
        windowHours;
    final peerResponseSlaHours =
        dto.readInt(const <String>['dispute.peer_response_sla_hours']) ?? 24;
    final adminDecisionSlaHours =
        dto.readInt(const <String>['dispute.admin_decision_sla_hours']) ?? 48;

    return Success<DisputePolicyConfig>(
      DisputePolicyConfig(
        hiddenDamageWindowHours: windowHours,
        appealSlaHours: appealSlaHours,
        maxAppealCount: maxAppeals,
        lossOfUseDailyRatio: louDailyRatio,
        lossOfUseMaxDaysCap: louMaxDays,
        lossOfUseMaxDepositPercentCap: louMaxDepositPct,
        evidenceSlaHours: evidenceSlaHours,
        peerResponseSlaHours: peerResponseSlaHours,
        adminDecisionSlaHours: adminDecisionSlaHours,
      ),
    );
  }

  @override
  Future<Result<DisputeCaseEntity?>> loadDisputeForBooking({
    required String bookingId,
  }) async {
    return Success<DisputeCaseEntity?>(_localCache[bookingId]);
  }

  @override
  Future<Result<DisputeCaseEntity>> fileDispute({
    required String bookingId,
    required String bookingStatusApi,
    required String filedByRole,
    required DisputeCategory category,
    required String description,
    required Money frozenDeposit,
    required DateTime checkoutCompletedAtUtc,
    required List<DisputeEvidenceItem> evidenceItems,
    int estimatedRepairDays = 0,
    Money dailyBaseRate = Money.zero,
  }) async {
    final policyRes = await loadPolicyConfig();
    final policy = (policyRes as Success<DisputePolicyConfig>).value;
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;

    final validation = _validator.validateFiling(
      bookingStatusApi: bookingStatusApi,
      checkoutCompletedAtUtc: checkoutCompletedAtUtc,
      nowUtc: nowUtc,
      policy: policy,
      description: description,
      evidenceItems: evidenceItems,
    );
    if (validation is FailureResult<void>) {
      return FailureResult<DisputeCaseEntity>(validation.error);
    }

    LossOfUseBreakdown? louBreakdown;
    if (estimatedRepairDays > 0 && dailyBaseRate.amount > 0) {
      final louRes = _lossOfUseCalculator.calculate(
        repairDays: estimatedRepairDays,
        dailyBaseRate: dailyBaseRate,
        depositGuarantee: frozenDeposit,
        policy: policy,
      );
      if (louRes is Success<LossOfUseBreakdown>) {
        louBreakdown = louRes.value;
      }
    }

    String disputeId = 'dsp_${_uuid.v4().substring(0, 8)}';
    try {
      final response = await _apiClient.dio.post<Object?>(
        '/disputes',
        data: <String, Object?>{
          'bookingId': bookingId,
          'category': category.apiValue,
          'description': description.trim(),
          'evidenceMediaIds': evidenceItems
              .map((item) => item.mediaId)
              .toList(growable: false),
          'estimatedRepairDays': estimatedRepairDays,
        },
      );
      final data = response.data;
      if (data is Map && data['id'] is String) {
        disputeId = data['id'] as String;
      }
    } catch (_) {
      // Fallback sang hồ sơ tranh chấp cục bộ khi Backend offline.
    }

    final created = DisputeCaseEntity(
      disputeId: disputeId,
      bookingId: bookingId,
      filedByRole: filedByRole,
      category: category,
      status: DisputeCaseStatus.underAdminReview,
      description: description.trim(),
      frozenDeposit: frozenDeposit,
      filedWithinWindow: true,
      createdAtUtc: nowUtc,
      checkoutCompletedAtUtc: checkoutCompletedAtUtc,
      evidenceItems: List<DisputeEvidenceItem>.unmodifiable(evidenceItems),
      appealCount: 0,
      maxAppealCount: policy.maxAppealCount,
      resolution: louBreakdown == null
          ? null
          : DisputeResolutionEntity(
              resolvedByAdminId: 'pending_admin_review',
              resolvedAtUtc: nowUtc,
              renterLiability: louBreakdown.finalCappedLossOfUse,
              ownerAward: louBreakdown.finalCappedLossOfUse,
              depositRefundToRenter: Money.vnd(
                (frozenDeposit.amount -
                        louBreakdown.finalCappedLossOfUse.amount)
                    .clamp(0, frozenDeposit.amount),
              ),
              rationaleVi: 'Ước tính Loss of Use có trần đang chờ Admin đối chiếu ảnh/video WORM trước khi ban hành quyết định chính thức.',
              appealDeadlineUtc: nowUtc.add(
                Duration(hours: policy.appealSlaHours),
              ),
              lossOfUse: louBreakdown,
            ),
    );
    _localCache[bookingId] = created;
    return Success<DisputeCaseEntity>(created);
  }

  @override
  Future<Result<DisputeCaseEntity>> submitOneTimeAppeal({
    required DisputeCaseEntity dispute,
    required String appealReason,
    required List<DisputeEvidenceItem> additionalEvidence,
  }) async {
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;
    final validation = _validator.validateOneTimeAppeal(
      dispute: dispute,
      nowUtc: nowUtc,
      appealReason: appealReason,
    );
    if (validation is FailureResult<void>) {
      return FailureResult<DisputeCaseEntity>(validation.error);
    }

    try {
      await _apiClient.dio.post<Object?>(
        '/disputes/${dispute.disputeId}/appeal',
        data: <String, Object?>{
          'reason': appealReason.trim(),
          'evidenceMediaIds': additionalEvidence
              .map((e) => e.mediaId)
              .toList(growable: false),
        },
      );
    } catch (_) {
      // Fallback sang trạng thái kháng nghị cục bộ khi Backend offline.
    }

    final updated = dispute.copyWith(
      status: DisputeCaseStatus.appealed,
      appealCount: dispute.appealCount + 1,
      appealReason: appealReason.trim(),
      appealedAtUtc: nowUtc,
      evidenceItems: List<DisputeEvidenceItem>.unmodifiable(
        <DisputeEvidenceItem>[...dispute.evidenceItems, ...additionalEvidence],
      ),
    );
    _localCache[dispute.bookingId] = updated;
    return Success<DisputeCaseEntity>(updated);
  }

  /// Tiện ích mô phỏng quyết định Admin (hỗ trợ kiểm thử luồng kháng nghị 1 lần).
  void cacheAdminResolutionForPreview({
    required String bookingId,
    required DisputeCaseEntity resolvedCase,
  }) {
    _localCache[bookingId] = resolvedCase;
  }
}
