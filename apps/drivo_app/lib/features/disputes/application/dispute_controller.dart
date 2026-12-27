import 'package:drivo_core/drivo_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import '../../../shared/domain/session_state.dart';
import '../data/repositories/dispute_repository_impl.dart';
import '../domain/entities/dispute_entities.dart';
import '../domain/repositories/dispute_repository.dart';
import '../domain/usecases/dispute_usecases.dart';

/// Khóa cô lập trạng thái Tranh chấp theo `(bookingId, activeRole)`.
typedef DisputeSessionKey = ({String bookingId, UserRole activeRole});

final disputeRepositoryProvider = Provider<DisputeRepository>((ref) {
  return DisputeRepositoryImpl(
    apiClient: ref.watch(drivoApiClientProvider),
    readSystemConfig: () => ref.read(systemConfigProvider),
  );
});

@immutable
final class DisputeUiState {
  const DisputeUiState({
    required this.bookingId,
    required this.activeRole,
    required this.selectedCategory,
    required this.attachedEvidence,
    required this.estimatedRepairDays,
    this.policy,
    this.disputeCase,
    this.slaTimeline,
    this.lossOfUsePreview,
    this.isPreAuthGuarantee = false,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.statusBanner,
  });

  final String bookingId;
  final UserRole activeRole;
  final DisputeCategory selectedCategory;
  final List<DisputeEvidenceItem> attachedEvidence;
  final int estimatedRepairDays;
  final DisputePolicyConfig? policy;
  final DisputeCaseEntity? disputeCase;
  final DisputeSlaTimeline? slaTimeline;
  final LossOfUseBreakdown? lossOfUsePreview;
  final bool isPreAuthGuarantee;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? statusBanner;

  DisputeUiState copyWith({
    DisputeCategory? selectedCategory,
    List<DisputeEvidenceItem>? attachedEvidence,
    int? estimatedRepairDays,
    DisputePolicyConfig? policy,
    DisputeCaseEntity? disputeCase,
    DisputeSlaTimeline? slaTimeline,
    LossOfUseBreakdown? lossOfUsePreview,
    bool? isPreAuthGuarantee,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? statusBanner,
  }) {
    return DisputeUiState(
      bookingId: bookingId,
      activeRole: activeRole,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      attachedEvidence: attachedEvidence ?? this.attachedEvidence,
      estimatedRepairDays: estimatedRepairDays ?? this.estimatedRepairDays,
      policy: policy ?? this.policy,
      disputeCase: disputeCase ?? this.disputeCase,
      slaTimeline: slaTimeline ?? this.slaTimeline,
      lossOfUsePreview: lossOfUsePreview ?? this.lossOfUsePreview,
      isPreAuthGuarantee: isPreAuthGuarantee ?? this.isPreAuthGuarantee,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      statusBanner: statusBanner ?? this.statusBanner,
    );
  }
}

/// Điều phối Trung tâm Tranh chấp cửa sổ 24h (`BR-06`, `BR-07`, Sprint 7 & WS 4 Automated SLA) dùng `autoDispose`.
final class DisputeController extends Notifier<DisputeUiState> {
  DisputeController(this.arg);

  final DisputeSessionKey arg;
  final LossOfUseCalculator _lossOfUseCalculator = const LossOfUseCalculator();
  final DisputeSlaEvaluator _slaEvaluator = const DisputeSlaEvaluator();

  @override
  DisputeUiState build() {
    return DisputeUiState(
      bookingId: arg.bookingId,
      activeRole: arg.activeRole,
      selectedCategory: DisputeCategory.hiddenUnderbodyDamage,
      attachedEvidence: const <DisputeEvidenceItem>[],
      estimatedRepairDays: 2,
    );
  }

  Future<void> initialize({
    required Money dailyBaseRate,
    required Money depositGuarantee,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final repo = ref.read(disputeRepositoryProvider);
    final policyRes = await repo.loadPolicyConfig();
    final existingRes = await repo.loadDisputeForBooking(
      bookingId: state.bookingId,
    );

    final policy = policyRes.when(success: (p) => p, failure: (_) => null);
    final existing = existingRes.when(success: (d) => d, failure: (_) => null);
    if (!ref.mounted) {
      return;
    }
    LossOfUseBreakdown? preview;
    if (policy != null) {
      final calc = _lossOfUseCalculator.calculate(
        repairDays: state.estimatedRepairDays,
        dailyBaseRate: dailyBaseRate,
        depositGuarantee: depositGuarantee,
        policy: policy,
      );
      preview = calc.when(success: (v) => v, failure: (_) => null);
    }

    final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final timeline = (existing != null && policy != null)
        ? _slaEvaluator.evaluate(
            dispute: existing,
            policy: policy,
            nowUtc: nowUtc,
          )
        : null;

    state = state.copyWith(
      policy: policy,
      disputeCase: existing,
      slaTimeline: timeline,
      lossOfUsePreview: preview,
      isPreAuthGuarantee:
          existing?.isPreAuthGuarantee ?? state.isPreAuthGuarantee,
      isLoading: false,
      clearError: true,
    );
  }

  /// Cập nhật bộ đếm ngược SLA tự động theo thời điểm máy chủ hiện tại (WS 4).
  void refreshSlaTimeline({DateTime? nowUtc}) {
    final current = state.disputeCase;
    final policy = state.policy;
    if (current == null || policy == null) {
      return;
    }
    final clock = nowUtc ?? ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final effectiveCase = current.isPreAuthGuarantee == state.isPreAuthGuarantee
        ? current
        : current.copyWith(isPreAuthGuarantee: state.isPreAuthGuarantee);
    final timeline = _slaEvaluator.evaluate(
      dispute: effectiveCase,
      policy: policy,
      nowUtc: clock,
    );
    final updatedCase =
        timeline.autoExecuteTriggered && effectiveCase.autoExecutedAtUtc == null
        ? effectiveCase.copyWith(
            autoExecutedAtUtc: clock,
            autoExecutedSummaryVi: timeline.autoExecuteSummaryVi,
          )
        : effectiveCase;

    state = state.copyWith(
      disputeCase: updatedCase,
      slaTimeline: timeline,
      statusBanner: timeline.autoExecuteTriggered
          ? timeline.autoExecuteSummaryVi
          : state.statusBanner,
    );
  }

  void setPreAuthGuaranteeMode(bool isPreAuth) {
    state = state.copyWith(isPreAuthGuarantee: isPreAuth);
    refreshSlaTimeline();
  }

  void selectCategory(DisputeCategory category) {
    state = state.copyWith(selectedCategory: category, clearError: true);
  }

  void updateRepairDays({
    required int days,
    required Money dailyBaseRate,
    required Money depositGuarantee,
  }) {
    final policy = state.policy;
    LossOfUseBreakdown? preview = state.lossOfUsePreview;
    if (policy != null) {
      final calc = _lossOfUseCalculator.calculate(
        repairDays: days,
        dailyBaseRate: dailyBaseRate,
        depositGuarantee: depositGuarantee,
        policy: policy,
      );
      preview = calc.when(success: (v) => v, failure: (_) => preview);
    }
    state = state.copyWith(
      estimatedRepairDays: days,
      lossOfUsePreview: preview,
      clearError: true,
    );
  }

  void attachWormEvidence(DisputeEvidenceItem evidence) {
    state = state.copyWith(
      attachedEvidence: List<DisputeEvidenceItem>.unmodifiable(
        <DisputeEvidenceItem>[...state.attachedEvidence, evidence],
      ),
      clearError: true,
    );
  }

  Future<bool> fileHiddenDamageDispute({
    required String bookingStatusApi,
    required String description,
    required Money frozenDeposit,
    required DateTime checkoutCompletedAtUtc,
    required Money dailyBaseRate,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    final repo = ref.read(disputeRepositoryProvider);
    final res = await repo.fileDispute(
      bookingId: state.bookingId,
      bookingStatusApi: bookingStatusApi,
      filedByRole: state.activeRole.name,
      category: state.selectedCategory,
      description: description,
      frozenDeposit: frozenDeposit,
      checkoutCompletedAtUtc: checkoutCompletedAtUtc,
      evidenceItems: state.attachedEvidence,
      estimatedRepairDays: state.estimatedRepairDays,
      dailyBaseRate: dailyBaseRate,
    );

    return res.when(
      success: (created) {
        final effectiveCreated = state.isPreAuthGuarantee
            ? created.copyWith(isPreAuthGuarantee: true)
            : created;
        final policy = state.policy;
        final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
        final timeline = policy == null
            ? null
            : _slaEvaluator.evaluate(
                dispute: effectiveCreated,
                policy: policy,
                nowUtc: nowUtc,
              );
        state = state.copyWith(
          disputeCase: effectiveCreated,
          slaTimeline: timeline,
          isSubmitting: false,
          clearError: true,
          statusBanner:
              'Đã mở hồ sơ tranh chấp ${effectiveCreated.disputeId} (SETTLEMENT_WINDOW_24H -> DISPUTED). Khoản cọc ${effectiveCreated.frozenDeposit.format()} đã được tạm đóng băng tại TGTT.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isSubmitting: false, errorMessage: err.message);
        return false;
      },
    );
  }

  Future<bool> submitAppeal({
    required String appealReason,
    List<DisputeEvidenceItem> additionalEvidence =
        const <DisputeEvidenceItem>[],
  }) async {
    final currentCase = state.disputeCase;
    if (currentCase == null) {
      state = state.copyWith(
        errorMessage: 'Chưa có hồ sơ tranh chấp để gửi kháng nghị.',
      );
      return false;
    }

    state = state.copyWith(isSubmitting: true, clearError: true);
    final repo = ref.read(disputeRepositoryProvider);
    final res = await repo.submitOneTimeAppeal(
      dispute: currentCase,
      appealReason: appealReason,
      additionalEvidence: additionalEvidence,
    );
    return res.when(
      success: (updated) {
        final policy = state.policy;
        final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
        final timeline = policy == null
            ? null
            : _slaEvaluator.evaluate(
                dispute: updated,
                policy: policy,
                nowUtc: nowUtc,
              );
        state = state.copyWith(
          disputeCase: updated,
          slaTimeline: timeline,
          isSubmitting: false,
          clearError: true,
          statusBanner:
              'Đã ghi nhận kháng nghị (lần ${updated.appealCount}/${updated.maxAppealCount}). Admin sẽ thẩm định lại toàn bộ chứng cứ WORM.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isSubmitting: false, errorMessage: err.message);
        return false;
      },
    );
  }
}

final disputeControllerProvider = NotifierProvider.autoDispose
    .family<DisputeController, DisputeUiState, DisputeSessionKey>(
      DisputeController.new,
    );
