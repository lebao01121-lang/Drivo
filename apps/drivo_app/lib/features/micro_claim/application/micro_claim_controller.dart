import 'package:drivo_core/drivo_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/feature_flags_provider.dart';
import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import '../../../core/security/security_guard.dart';
import '../../../shared/domain/session_state.dart';
import '../data/repositories/micro_claim_repository_impl.dart';
import '../domain/entities/micro_claim_entities.dart';
import '../domain/repositories/micro_claim_repository.dart';
import '../domain/usecases/micro_claim_evaluator.dart';

/// Khóa cô lập phiên Quick Micro-Claim 2 bước theo `(bookingId, activeRole)`.
typedef MicroClaimSessionKey = ({String bookingId, UserRole activeRole});

final microClaimRepositoryProvider = Provider<MicroClaimRepository>((ref) {
  return MicroClaimRepositoryImpl(
    apiClient: ref.watch(drivoApiClientProvider),
    readSystemConfig: () => ref.read(systemConfigProvider),
  );
});

@immutable
final class MicroClaimUiState {
  const MicroClaimUiState({
    required this.bookingId,
    required this.activeRole,
    required this.featureFlagEnabled,
    required this.referenceItems,
    required this.checkedExclusions,
    this.policy,
    this.selectedItem,
    this.evidencePhotoSha256,
    this.eligibilityPreview,
    this.claimCase,
    this.isBusy = false,
    this.errorMessage,
    this.statusBanner,
  });

  final String bookingId;
  final UserRole activeRole;
  final bool featureFlagEnabled;
  final List<MicroClaimReferenceItem> referenceItems;
  final Set<MicroClaimExclusionFactor> checkedExclusions;
  final MicroClaimPolicyConfig? policy;
  final MicroClaimReferenceItem? selectedItem;
  final String? evidencePhotoSha256;
  final MicroClaimEligibilityResult? eligibilityPreview;
  final MicroClaimCaseEntity? claimCase;
  final bool isBusy;
  final String? errorMessage;
  final String? statusBanner;

  bool get isBlockedByExclusionMatrix =>
      checkedExclusions.isNotEmpty ||
      (claimCase?.isEscalated ?? false) ||
      (eligibilityPreview?.routeToInsuranceOrDispute ?? false);

  MicroClaimUiState copyWith({
    bool? featureFlagEnabled,
    List<MicroClaimReferenceItem>? referenceItems,
    Set<MicroClaimExclusionFactor>? checkedExclusions,
    MicroClaimPolicyConfig? policy,
    MicroClaimReferenceItem? selectedItem,
    String? evidencePhotoSha256,
    MicroClaimEligibilityResult? eligibilityPreview,
    MicroClaimCaseEntity? claimCase,
    bool? isBusy,
    String? errorMessage,
    bool clearError = false,
    String? statusBanner,
  }) {
    return MicroClaimUiState(
      bookingId: bookingId,
      activeRole: activeRole,
      featureFlagEnabled: featureFlagEnabled ?? this.featureFlagEnabled,
      referenceItems: referenceItems ?? this.referenceItems,
      checkedExclusions: checkedExclusions ?? this.checkedExclusions,
      policy: policy ?? this.policy,
      selectedItem: selectedItem ?? this.selectedItem,
      evidencePhotoSha256: evidencePhotoSha256 ?? this.evidencePhotoSha256,
      eligibilityPreview: eligibilityPreview ?? this.eligibilityPreview,
      claimCase: claimCase ?? this.claimCase,
      isBusy: isBusy ?? this.isBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      statusBanner: statusBanner ?? this.statusBanner,
    );
  }
}

/// Điều phối Quick Micro-Claim 2 bước (`BR-07`, WS 4) dùng `autoDispose` tách theo `activeRole`:
/// - Bắt buộc kiểm Ma trận Loại trừ (nếu chọn bất kỳ yếu tố nào -> chặn & định tuyến Dispute Center).
/// - Bước 1: Chốt nhanh theo bảng giá tham chiếu + `local_auth` -> giải tỏa phần cọc còn lại.
/// - Bước 2: Từ chối bảng giá cố định + `local_auth` -> giữ tối đa trần cấu hình 72h chờ hóa đơn garage.
final class MicroClaimController extends Notifier<MicroClaimUiState> {
  MicroClaimController(this.arg);

  final MicroClaimSessionKey arg;
  final MicroClaimEvaluator _evaluator = const MicroClaimEvaluator();

  @override
  MicroClaimUiState build() {
    final flags = ref.watch(featureFlagsProvider);
    return MicroClaimUiState(
      bookingId: arg.bookingId,
      activeRole: arg.activeRole,
      featureFlagEnabled: flags.isEnabled(
        DrivoFeatureFlagKeys.v15MicroClaim,
        fallback: true,
      ),
      referenceItems: const <MicroClaimReferenceItem>[],
      checkedExclusions: const <MicroClaimExclusionFactor>{},
    );
  }

  Future<void> initialize({required String bookingStatusApi}) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(microClaimRepositoryProvider);
    final policyRes = await repo.loadPolicyConfig();
    final itemsRes = await repo.loadReferenceTable();
    final existingRes = await repo.loadCaseForBooking(
      bookingId: state.bookingId,
    );
    if (!ref.mounted) {
      return;
    }

    final policy = policyRes.when(success: (p) => p, failure: (_) => null);
    final items = itemsRes.when(
      success: (v) => v,
      failure: (_) => const <MicroClaimReferenceItem>[],
    );
    final existing = existingRes.when(success: (v) => v, failure: (_) => null);
    final initialSelected = items.isNotEmpty ? items.first : null;

    final preview = (policy != null && initialSelected != null)
        ? _evaluator.evaluateEligibility(
            bookingStatusApi: bookingStatusApi,
            proposedAmount: initialSelected.fixedPrice,
            checkedExclusions: state.checkedExclusions,
            policy: policy,
          )
        : null;

    state = state.copyWith(
      policy: policy,
      referenceItems: items,
      selectedItem: existing?.selectedItem ?? initialSelected,
      checkedExclusions:
          existing?.exclusionFactorsChecked ?? state.checkedExclusions,
      eligibilityPreview: preview,
      claimCase: existing,
      isBusy: false,
      clearError: true,
    );
  }

  void toggleExclusionFactor(
    MicroClaimExclusionFactor factor, {
    required String bookingStatusApi,
  }) {
    final next = Set<MicroClaimExclusionFactor>.from(state.checkedExclusions);
    if (next.contains(factor)) {
      next.remove(factor);
    } else {
      next.add(factor);
    }
    final policy = state.policy;
    final selected = state.selectedItem;
    final preview = (policy != null && selected != null)
        ? _evaluator.evaluateEligibility(
            bookingStatusApi: bookingStatusApi,
            proposedAmount: selected.fixedPrice,
            checkedExclusions: next,
            policy: policy,
          )
        : state.eligibilityPreview;

    state = state.copyWith(
      checkedExclusions: Set<MicroClaimExclusionFactor>.unmodifiable(next),
      eligibilityPreview: preview,
      clearError: true,
      statusBanner: next.isNotEmpty
          ? 'Đã phát hiện yếu tố thuộc Ma trận Loại trừ — tự động khóa Micro-Claim và đề xuất chuyển sang Bảo hiểm / Dispute Center.'
          : null,
    );
  }

  void selectReferenceItem(
    MicroClaimReferenceItem item, {
    required String bookingStatusApi,
  }) {
    final policy = state.policy;
    final preview = policy != null
        ? _evaluator.evaluateEligibility(
            bookingStatusApi: bookingStatusApi,
            proposedAmount: item.fixedPrice,
            checkedExclusions: state.checkedExclusions,
            policy: policy,
          )
        : state.eligibilityPreview;
    state = state.copyWith(
      selectedItem: item,
      eligibilityPreview: preview,
      clearError: true,
    );
  }

  void attachWormPhotoSha256(String sha256) {
    if (sha256.trim().isEmpty) {
      return;
    }
    state = state.copyWith(
      evidencePhotoSha256: sha256.trim(),
      clearError: true,
    );
  }

  Future<bool> submitProposal({
    required String bookingStatusApi,
    required Money depositOrPreAuthAvailable,
  }) async {
    if (!state.featureFlagEnabled) {
      state = state.copyWith(
        errorMessage:
            'Quick Micro-Claim hiện đang tắt theo cấu hình Remote Config.',
      );
      return false;
    }
    final selected = state.selectedItem;
    if (selected == null) {
      state = state.copyWith(
        errorMessage: 'Vui lòng chọn hạng mục trong bảng giá tham chiếu.',
      );
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(microClaimRepositoryProvider);
    final res = await repo.createProposal(
      bookingId: state.bookingId,
      bookingStatusApi: bookingStatusApi,
      selectedItem: selected,
      exclusionFactorsChecked: state.checkedExclusions,
      depositOrPreAuthAvailable: depositOrPreAuthAvailable,
      evidencePhotoSha256:
          state.evidencePhotoSha256 ??
          '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08',
    );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (created) {
        state = state.copyWith(
          claimCase: created,
          isBusy: false,
          clearError: true,
          statusBanner: created.isEscalated
              ? (created.escalationReasonVi ??
                    'Hồ sơ vượt phạm vi Micro-Claim — tự động chuyển sang Bảo hiểm / Trung tâm Tranh chấp.')
              : 'Đã tạo đề xuất Micro-Claim Bước 1 (${created.selectedItem.fixedPrice.format()}) — chờ khách thuê xác nhận sinh trắc học.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  /// Bước 1: Chốt nhanh bảng giá cố định kèm xác thực sinh trắc học (`local_auth`).
  Future<bool> confirmStep1WithBiometric() async {
    final current = state.claimCase;
    if (current == null) {
      state = state.copyWith(errorMessage: 'Chưa có hồ sơ Micro-Claim.');
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final authRes = await ref
        .read(biometricReauthServiceProvider)
        .authenticateForSensitiveAction(
          localizedReason:
              'Xác thực sinh trắc học để chốt Micro-Claim Bước 1 (${current.selectedItem.fixedPrice.format()}) và giải tỏa phần cọc còn lại.',
        );
    if (!ref.mounted) {
      return false;
    }

    final proofToken = authRes.when(success: (t) => t, failure: (_) => null);
    if (proofToken == null) {
      final errMsg = authRes.when(
        success: (_) => '',
        failure: (e) => e.message,
      );
      state = state.copyWith(isBusy: false, errorMessage: errMsg);
      return false;
    }

    final repo = ref.read(microClaimRepositoryProvider);
    final res = await repo.confirmStep1InstantSettlement(
      claimCase: current,
      biometricProofToken: proofToken,
    );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (settled) {
        state = state.copyWith(
          claimCase: settled,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Đã chốt nhanh Bước 1 (${settled.settledAmount.format()}) · Đã giải tỏa ngay ${settled.releasedDepositAmount.format()} cho khách thuê.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  /// Bước 2: Khách thuê từ chối bảng giá cố định -> xác nhận giữ tối đa trần cấu hình trong 72h.
  Future<bool> declineToStep2Hold72hWithBiometric() async {
    final current = state.claimCase;
    if (current == null) {
      state = state.copyWith(errorMessage: 'Chưa có hồ sơ Micro-Claim.');
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final authRes = await ref
        .read(biometricReauthServiceProvider)
        .authenticateForSensitiveAction(
          localizedReason:
              'Xác thực sinh trắc học để chuyển sang Bước 2: tạm giữ tối đa ${current.maxCapApplied.format()} trong ${current.garageHoldHours}h chờ hóa đơn garage.',
        );
    if (!ref.mounted) {
      return false;
    }

    final proofToken = authRes.when(success: (t) => t, failure: (_) => null);
    if (proofToken == null) {
      final errMsg = authRes.when(
        success: (_) => '',
        failure: (e) => e.message,
      );
      state = state.copyWith(isBusy: false, errorMessage: errMsg);
      return false;
    }

    final repo = ref.read(microClaimRepositoryProvider);
    final res = await repo.declineToStep2Hold72h(
      claimCase: current,
      biometricProofToken: proofToken,
    );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (holding) {
        state = state.copyWith(
          claimCase: holding,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Đã chuyển Bước 2: giữ tối đa ${holding.heldAmountForGarage.format()} trong ${holding.garageHoldHours}h chờ hóa đơn garage; giải tỏa ngay ${holding.releasedDepositAmount.format()}.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  /// Hoàn tất Bước 2 khi có hóa đơn garage chính thức -> tự động khấu trừ trong trần & hoàn phần dư.
  Future<bool> submitGarageInvoice({
    required String invoiceCode,
    required String garageName,
    required Money invoiceAmount,
    required String wormEvidenceSha256,
  }) async {
    final current = state.claimCase;
    if (current == null) {
      state = state.copyWith(errorMessage: 'Chưa có hồ sơ Micro-Claim.');
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final repo = ref.read(microClaimRepositoryProvider);
    final res = await repo.settleStep2WithGarageInvoice(
      claimCase: current,
      invoice: GarageInvoiceEvidence(
        invoiceCode: invoiceCode.trim(),
        garageName: garageName.trim(),
        invoiceAmount: invoiceAmount,
        submittedAtUtc: nowUtc,
        wormEvidenceSha256: wormEvidenceSha256.trim(),
      ),
    );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (settled) {
        state = state.copyWith(
          claimCase: settled,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Đã tự động đối soát hóa đơn garage: khấu trừ ${settled.settledAmount.format()} (trong trần ${settled.maxCapApplied.format()}), tổng giải tỏa ${settled.releasedDepositAmount.format()}.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }
}

final microClaimControllerProvider = NotifierProvider.autoDispose
    .family<MicroClaimController, MicroClaimUiState, MicroClaimSessionKey>(
      MicroClaimController.new,
    );
