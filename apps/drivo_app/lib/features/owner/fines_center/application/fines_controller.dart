import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/feature_flags_provider.dart';
import '../../../../core/config/system_config_provider.dart';
import '../../fleet/application/fleet_controller.dart';
import '../../fleet/domain/fleet_role.dart';
import '../data/fines_repository_impl.dart';
import '../domain/fines_entities.dart';
import '../domain/fines_usecases.dart';

/// Trạng thái Trung tâm Phạt nguội của Chủ xe (BR-08 / NĐ 168/2024).
final class OwnerFinesState {
  const OwnerFinesState({
    required this.policy,
    required this.pilotPolicy,
    required this.pilotEvaluation,
    required this.activeRole,
    required this.fines,
    required this.bookingWindows,
    this.latestOcrSuggestion,
    this.matchedPreviewWindow,
    this.latestSupportClaim,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final FinesPolicyConfig policy;
  final FineSupportPilotPolicy pilotPolicy;
  final FineSupportPilotEvaluation pilotEvaluation;
  final FleetMemberRole activeRole;
  final List<TrafficFineCase> fines;
  final List<OwnerBookingFineWindow> bookingWindows;
  final OcrFineSuggestion? latestOcrSuggestion;
  final OwnerBookingFineWindow? matchedPreviewWindow;
  final FineSupportClaimResult? latestSupportClaim;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? feedbackMessage;

  bool get canManageFines => const FleetPermissionPolicy().canPerform(
    activeRole,
    OwnerModuleCapability.manageTrafficFines,
  );

  OwnerFinesState copyWith({
    FinesPolicyConfig? policy,
    FineSupportPilotPolicy? pilotPolicy,
    FineSupportPilotEvaluation? pilotEvaluation,
    FleetMemberRole? activeRole,
    List<TrafficFineCase>? fines,
    List<OwnerBookingFineWindow>? bookingWindows,
    OcrFineSuggestion? latestOcrSuggestion,
    OwnerBookingFineWindow? matchedPreviewWindow,
    FineSupportClaimResult? latestSupportClaim,
    bool clearPreview = false,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return OwnerFinesState(
      policy: policy ?? this.policy,
      pilotPolicy: pilotPolicy ?? this.pilotPolicy,
      pilotEvaluation: pilotEvaluation ?? this.pilotEvaluation,
      activeRole: activeRole ?? this.activeRole,
      fines: fines ?? this.fines,
      bookingWindows: bookingWindows ?? this.bookingWindows,
      latestOcrSuggestion: clearPreview
          ? null
          : (latestOcrSuggestion ?? this.latestOcrSuggestion),
      matchedPreviewWindow: clearPreview
          ? null
          : (matchedPreviewWindow ?? this.matchedPreviewWindow),
      latestSupportClaim: latestSupportClaim ?? this.latestSupportClaim,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

final finesPolicyProvider = Provider.autoDispose<FinesPolicyConfig>((ref) {
  final sysConfig = ref.watch(systemConfigProvider);
  final mapper = ref.watch(finesPolicyMapperProvider);
  return mapper.fromSystemConfig(sysConfig);
});

final fineSupportPilotPolicyProvider =
    Provider.autoDispose<FineSupportPilotPolicy>((ref) {
      final sysConfig = ref.watch(systemConfigProvider);
      final flags = ref.watch(featureFlagsProvider);
      final mapper = ref.watch(finesPolicyMapperProvider);
      return mapper.pilotPolicyFromConfig(config: sysConfig, flags: flags);
    });

/// Controller Riverpod 3.x (`autoDispose`) cho Trung tâm Phạt nguội Chủ xe (NĐ 168/2024).
final class OwnerFinesController extends Notifier<OwnerFinesState> {
  static const Uuid _uuid = Uuid();
  static const MatchFineToBookingUseCase _matcher = MatchFineToBookingUseCase();
  static const ValidateTrafficFineSubmissionUseCase _validator =
      ValidateTrafficFineSubmissionUseCase();
  static const FleetPermissionPolicy _permissionPolicy =
      FleetPermissionPolicy();
  static const EvaluateFineSupportCircuitBreakerUseCase _breakerEvaluator =
      EvaluateFineSupportCircuitBreakerUseCase();
  static const CalculateFinePilotSupportAmountUseCase _supportCalculator =
      CalculateFinePilotSupportAmountUseCase();

  @override
  OwnerFinesState build() {
    final policy = ref.watch(finesPolicyProvider);
    final pilotPolicy = ref.read(fineSupportPilotPolicyProvider);
    final pilotEvaluation = _breakerEvaluator(policy: pilotPolicy);
    final activeRole = ref.watch(ownerActiveFleetRoleProvider);

    ref.listen<FineSupportPilotPolicy>(fineSupportPilotPolicyProvider, (
      _,
      nextPilotPolicy,
    ) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        pilotPolicy: nextPilotPolicy,
        pilotEvaluation: _breakerEvaluator(policy: nextPilotPolicy),
      );
    });

    Future<void>.microtask(loadFines);
    return OwnerFinesState(
      policy: policy,
      pilotPolicy: pilotPolicy,
      pilotEvaluation: pilotEvaluation,
      activeRole: activeRole,
      fines: const <TrafficFineCase>[],
      bookingWindows: const <OwnerBookingFineWindow>[],
      isLoading: true,
    );
  }

  Future<void> loadFines() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    final repo = ref.read(ownerFinesRepositoryProvider);
    final finesRes = await repo.listFines();
    final windowsRes = await repo.listBookingWindows();
    if (!ref.mounted) {
      return;
    }

    finesRes.when(
      success: (fines) {
        final windows = windowsRes.when(
          success: (list) => list,
          failure: (_) => const <OwnerBookingFineWindow>[],
        );
        state = state.copyWith(
          fines: fines,
          bookingWindows: windows,
          isLoading: false,
        );
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
      },
    );
  }

  /// Quét OCR gợi ý biển số & thời điểm vi phạm từ ảnh thông báo VNeTraffic/VNeID/CSGT.
  Future<Result<OcrFineSuggestion>> scanNoticePhotoForOcr(
    String noticePhotoName,
  ) async {
    final repo = ref.read(ownerFinesRepositoryProvider);
    final result = await repo.suggestFromNoticePhoto(
      noticePhotoName: noticePhotoName,
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (suggestion) {
        final matched = _matcher(
          licensePlate: suggestion.suggestedPlate,
          violationAtUtc: suggestion.suggestedViolationAtUtc,
          candidateWindows: state.bookingWindows,
        );
        state = state.copyWith(
          latestOcrSuggestion: suggestion,
          matchedPreviewWindow: matched,
          feedbackMessage: matched != null
              ? 'OCR gợi ý biển số ${suggestion.suggestedPlate} — tự khớp hợp đồng ${matched.bookingId}.'
              : 'OCR đã đọc thông tin vi phạm — vui lòng kiểm tra lại biển số và thời điểm.',
        );
        return Success<OcrFineSuggestion>(suggestion);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<OcrFineSuggestion>(failure);
      },
    );
  }

  OwnerBookingFineWindow? previewAutoMatch({
    required String licensePlate,
    required DateTime violationAtUtc,
  }) {
    final matched = _matcher(
      licensePlate: licensePlate,
      violationAtUtc: violationAtUtc,
      candidateWindows: state.bookingWindows,
    );
    state = state.copyWith(matchedPreviewWindow: matched);
    return matched;
  }

  Future<Result<TrafficFineCase>> submitFineNotice({
    required String vehicleId,
    required String licensePlate,
    required TrafficFineSource source,
    required String authorityNoticeCode,
    required DateTime violationAtUtc,
    required Money fineAmount,
    required String noticeImageMediaId,
  }) async {
    final validation = _validator(
      actorRole: state.activeRole,
      licensePlate: licensePlate,
      authorityNoticeCode: authorityNoticeCode,
      fineAmount: fineAmount,
      noticeImageMediaId: noticeImageMediaId,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<TrafficFineCase>(validation.error);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final repo = ref.read(ownerFinesRepositoryProvider);
    final result = await repo.submitFineNotice(
      vehicleId: vehicleId,
      licensePlate: licensePlate,
      source: source,
      authorityNoticeCode: authorityNoticeCode,
      violationAtUtc: violationAtUtc,
      fineAmount: fineAmount,
      noticeImageMediaId: noticeImageMediaId,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (fineCase) async {
        await loadFines();
        state = state.copyWith(
          isSubmitting: false,
          clearPreview: true,
          feedbackMessage: fineCase.matchedBookingId != null
              ? 'Đã khớp hợp đồng ${fineCase.matchedBookingId} và sinh "Hồ sơ giải trình CSGT" PDF có watermark.'
              : 'Đã ghi nhận thông báo vi phạm — chưa tìm thấy hợp đồng trùng khung giờ.',
        );
        return Success<TrafficFineCase>(fineCase);
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<TrafficFineCase>(failure);
      },
    );
  }

  Future<Result<TrafficFineCase>> notifyRenterAndTrackOffset(
    String fineId,
  ) async {
    final auth = _permissionPolicy.assertAuthorized(
      state.activeRole,
      OwnerModuleCapability.manageTrafficFines,
    );
    if (auth is FailureResult<void>) {
      state = state.copyWith(errorMessage: auth.error.message);
      return FailureResult<TrafficFineCase>(auth.error);
    }

    final repo = ref.read(ownerFinesRepositoryProvider);
    final result = await repo.notifyRenterAndTrackOffset(
      fineId: fineId,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (updated) async {
        await loadFines();
        state = state.copyWith(
          feedbackMessage:
              'Đã thông báo khách thuê & ghi nhận đối soát ${updated.fineHoldOffsetAmount.format()} từ khoản giữ cọc phạt nguội.',
        );
        return Success<TrafficFineCase>(updated);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<TrafficFineCase>(failure);
      },
    );
  }

  Future<Result<String>> downloadCsgtDossierPdf(String dossierId) async {
    final repo = ref.read(ownerFinesRepositoryProvider);
    final result = await repo.prepareDossierPdfDownload(dossierId: dossierId);
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (msg) {
        state = state.copyWith(feedbackMessage: msg);
        return Success<String>(msg);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<String>(failure);
      },
    );
  }

  /// Gửi yêu cầu hưởng Thí điểm Hỗ trợ Phạt nguội có trần V1.5 (kiểm tra Circuit Breaker).
  Future<Result<FineSupportClaimResult>> requestFineSupportPilotClaim(
    String fineId,
  ) async {
    final auth = _permissionPolicy.assertAuthorized(
      state.activeRole,
      OwnerModuleCapability.manageTrafficFines,
    );
    if (auth is FailureResult<void>) {
      state = state.copyWith(errorMessage: auth.error.message);
      return FailureResult<FineSupportClaimResult>(auth.error);
    }

    final fine = state.fines.where((f) => f.id == fineId).firstOrNull;
    if (fine == null) {
      const err = ValidationFailure(
        code: 'TRAFFIC_FINE_NOT_FOUND',
        message: 'Không tìm thấy hồ sơ phạt nguội cần gửi hỗ trợ.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<FineSupportClaimResult>(err);
    }

    final eligibleRes = _supportCalculator(
      fineCase: fine,
      pilotEvaluation: state.pilotEvaluation,
    );
    if (eligibleRes is FailureResult<Money>) {
      state = state.copyWith(errorMessage: eligibleRes.error.message);
      return FailureResult<FineSupportClaimResult>(eligibleRes.error);
    }

    final requestedSupport = (eligibleRes as Success<Money>).value;
    if (requestedSupport.amount <= 0) {
      const err = ValidationFailure(
        code: 'FINE_FULLY_COVERED_BY_HOLD',
        message: 'Khoản phạt đã được bù trừ đủ từ cọc Fine_Hold_30d, không cần yêu cầu hỗ trợ bổ sung.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<FineSupportClaimResult>(err);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final repo = ref.read(ownerFinesRepositoryProvider);
    final result = await repo.submitFineSupportPilotClaim(
      fineId: fine.id,
      requestedSupportAmount: requestedSupport,
      ocrPlateSuggestion: fine.licensePlate,
      ocrViolationAtUtc: fine.violationAtUtc,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (claim) {
        if (claim.circuitBreakerTripped) {
          ref
              .read(featureFlagsProvider.notifier)
              .updateFineSupportLossRatio(
                claim.updatedLossRatioPercent / 100.0,
              );
        }
        state = state.copyWith(
          isSubmitting: false,
          latestSupportClaim: claim,
          feedbackMessage: claim.statusMessageVi,
        );
        return Success<FineSupportClaimResult>(claim);
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<FineSupportClaimResult>(failure);
      },
    );
  }

  /// Cập nhật mô phỏng loss_ratio (dùng cho sandbox kiểm thử Circuit Breaker > 80% tự ngắt cờ).
  void updatePilotLossRatioPreview(double lossRatio) {
    ref
        .read(featureFlagsProvider.notifier)
        .updateFineSupportLossRatio(
          lossRatio,
          warningThreshold: state.pilotPolicy.warningLossRatioPercent / 100.0,
          autoCloseThreshold:
              state.pilotPolicy.circuitBreakerLossRatioPercent / 100.0,
        );
  }
}

final ownerFinesControllerProvider =
    NotifierProvider.autoDispose<OwnerFinesController, OwnerFinesState>(
      OwnerFinesController.new,
    );
