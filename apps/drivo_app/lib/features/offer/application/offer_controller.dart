import 'package:drivo_core/drivo_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/feature_flags_provider.dart';
import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import '../../../core/security/security_guard.dart';
import '../../../shared/domain/session_state.dart';
import '../data/repositories/offer_repository_impl.dart';
import '../domain/entities/offer_entities.dart';
import '../domain/repositories/offer_repository.dart';
import '../domain/usecases/offer_guardrails_evaluator.dart';

/// Khóa cô lập phiên Make an Offer theo `(bookingId, activeRole)`.
typedef OfferSessionKey = ({String bookingId, UserRole activeRole});

final offerRepositoryProvider = Provider<OfferRepository>((ref) {
  return OfferRepositoryImpl(
    apiClient: ref.watch(drivoApiClientProvider),
    readSystemConfig: () => ref.read(systemConfigProvider),
  );
});

@immutable
final class OfferUiState {
  const OfferUiState({
    required this.bookingId,
    required this.activeRole,
    required this.featureFlagEnabled,
    this.policy,
    this.eligibility,
    this.offer,
    this.isBusy = false,
    this.errorMessage,
    this.statusBanner,
  });

  final String bookingId;
  final UserRole activeRole;
  final bool featureFlagEnabled;
  final OfferPolicyConfig? policy;
  final OfferGuardrailEvaluation? eligibility;
  final MakeOfferEntity? offer;
  final bool isBusy;
  final String? errorMessage;
  final String? statusBanner;

  bool get canSubmitNewOffer =>
      featureFlagEnabled && (eligibility?.isAllowed ?? false) && offer == null;

  OfferUiState copyWith({
    bool? featureFlagEnabled,
    OfferPolicyConfig? policy,
    OfferGuardrailEvaluation? eligibility,
    MakeOfferEntity? offer,
    bool? isBusy,
    String? errorMessage,
    bool clearError = false,
    String? statusBanner,
  }) {
    return OfferUiState(
      bookingId: bookingId,
      activeRole: activeRole,
      featureFlagEnabled: featureFlagEnabled ?? this.featureFlagEnabled,
      policy: policy ?? this.policy,
      eligibility: eligibility ?? this.eligibility,
      offer: offer ?? this.offer,
      isBusy: isBusy ?? this.isBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      statusBanner: statusBanner ?? this.statusBanner,
    );
  }
}

/// Điều phối Make an Offer (WS 4) dùng `autoDispose` tách trạng thái theo `activeRole`,
/// ràng buộc rào chắn >=4 ngày & ngày thường và xác thực sinh trắc học (`local_auth`).
final class OfferController extends Notifier<OfferUiState> {
  OfferController(this.arg);

  final OfferSessionKey arg;
  final OfferGuardrailsEvaluator _evaluator = const OfferGuardrailsEvaluator();

  @override
  OfferUiState build() {
    final flags = ref.watch(featureFlagsProvider);
    return OfferUiState(
      bookingId: arg.bookingId,
      activeRole: arg.activeRole,
      featureFlagEnabled: flags.isEnabled(
        DrivoFeatureFlagKeys.v15MakeAnOffer,
        fallback: true,
      ),
    );
  }

  Future<void> initialize({
    required DateTime startAtUtc,
    required DateTime endAtUtc,
    required bool isHolidayOrPeak,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(offerRepositoryProvider);
    final policyRes = await repo.loadPolicyConfig();
    final existingRes = await repo.loadOfferForBooking(
      bookingId: state.bookingId,
    );
    if (!ref.mounted) {
      return;
    }

    final policy = policyRes.when(success: (p) => p, failure: (_) => null);
    final existing = existingRes.when(success: (v) => v, failure: (_) => null);
    final eligibility = policy == null
        ? null
        : _evaluator.evaluateEligibility(
            startAtUtc: startAtUtc,
            endAtUtc: endAtUtc,
            isHolidayOrPeak: isHolidayOrPeak,
            policy: policy,
          );

    state = state.copyWith(
      policy: policy,
      eligibility: eligibility,
      offer: existing,
      isBusy: false,
      clearError: true,
    );
  }

  Future<bool> submitOffer({
    required String vehicleId,
    required String vehicleName,
    required DateTime startAtUtc,
    required DateTime endAtUtc,
    required bool isHolidayOrPeak,
    required Money listedDailyRate,
    required Money proposedDailyRate,
    String? noteVi,
  }) async {
    if (!state.featureFlagEnabled) {
      state = state.copyWith(
        errorMessage: 'Tính năng Đề xuất giá dài ngày hiện đang tắt theo cấu hình Remote Config.',
      );
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(offerRepositoryProvider);
    final res = await repo.submitOffer(
      bookingId: state.bookingId,
      vehicleId: vehicleId,
      vehicleName: vehicleName,
      startAtUtc: startAtUtc,
      endAtUtc: endAtUtc,
      isHolidayOrPeak: isHolidayOrPeak,
      listedDailyRate: listedDailyRate,
      proposedDailyRate: proposedDailyRate,
      noteVi: noteVi,
    );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (created) {
        state = state.copyWith(
          offer: created,
          isBusy: false,
          clearError: true,
          statusBanner: created.status == OfferStatus.accepted
              ? 'Đề xuất được chấp nhận tự động · Đã sinh mã báo giá mới ${created.regeneratedQuote?.priceQuoteId ?? ''}.'
              : 'Đã gửi thẻ đề xuất ${created.proposedDailyRate.format()}/ngày (${created.rentalDays} ngày thường) tới chủ xe.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  /// Xác nhận 1 chạm chốt đề xuất giá kèm xác thực sinh trắc học (`local_auth`),
  /// sinh lại bảng giá All-in minh bạch kèm `price_quote_id` mới.
  Future<bool> acceptOfferWithBiometric() async {
    final current = state.offer;
    if (current == null) {
      state = state.copyWith(
        errorMessage: 'Chưa có thẻ đề xuất giá nào để xác nhận.',
      );
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final authRes = await ref
        .read(biometricReauthServiceProvider)
        .authenticateForSensitiveAction(
          localizedReason:
              'Xác thực sinh trắc học để chốt đề xuất giá ${current.activeNegotiatedDailyRate.format()}/ngày và tạo báo giá All-in mới.',
        );
    if (!ref.mounted) {
      return false;
    }

    final proofToken = authRes.when(
      success: (token) => token,
      failure: (_) => null,
    );
    if (proofToken == null) {
      final errMsg = authRes.when(
        success: (_) => '',
        failure: (err) => err.message,
      );
      state = state.copyWith(isBusy: false, errorMessage: errMsg);
      return false;
    }

    final repo = ref.read(offerRepositoryProvider);
    final res = await repo.acceptOffer(
      offer: current,
      actorRole: state.activeRole.name,
      biometricProofToken: proofToken,
    );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (accepted) {
        final quote = accepted.regeneratedQuote;
        state = state.copyWith(
          offer: accepted,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Đã chốt đề xuất qua sinh trắc học · Báo giá mới ${quote?.priceQuoteId ?? ''} (${quote?.totalCustomerPayable.format() ?? ''}).',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  Future<bool> counterOffer({
    required Money counterDailyRate,
    String? noteVi,
  }) async {
    final current = state.offer;
    if (current == null) {
      state = state.copyWith(
        errorMessage: 'Chưa có thẻ đề xuất giá để gửi đề xuất lại.',
      );
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(offerRepositoryProvider);
    final res = await repo.counterOffer(
      offer: current,
      counterDailyRate: counterDailyRate,
      actorRole: state.activeRole.name,
      noteVi: noteVi,
    );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (countered) {
        state = state.copyWith(
          offer: countered,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Đã gửi đề xuất lại ${counterDailyRate.format()}/ngày (vòng ${countered.counterRound}).',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  Future<bool> rejectOffer({String? reasonVi}) async {
    final current = state.offer;
    if (current == null) {
      state = state.copyWith(
        errorMessage: 'Chưa có thẻ đề xuất giá để từ chối.',
      );
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(offerRepositoryProvider);
    final res = await repo.rejectOffer(
      offer: current,
      actorRole: state.activeRole.name,
      reasonVi: reasonVi,
    );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (rejected) {
        state = state.copyWith(
          offer: rejected,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Đã từ chối đề xuất giá — giữ nguyên giá niêm yết ban đầu.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  void syncExpirationIfNeeded({DateTime? nowUtc}) {
    final current = state.offer;
    if (current == null || current.status.isTerminal) {
      return;
    }
    final checkNow =
        nowUtc ?? ref.read(systemConfigProvider).serverAdjustedNowUtc;
    if (checkNow.isAfter(current.expiresAtUtc)) {
      state = state.copyWith(
        offer: current.copyWith(status: OfferStatus.expired),
        statusBanner: 'Đề xuất giá đã hết thời hạn hiệu lực (EXPIRED).',
      );
    }
  }
}

final offerControllerProvider = NotifierProvider.autoDispose
    .family<OfferController, OfferUiState, OfferSessionKey>(
      OfferController.new,
    );
