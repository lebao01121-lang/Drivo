import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/config/feature_flags_provider.dart';
import '../../../core/config/system_config_provider.dart';
import '../data/b2b_driver_repository_impl.dart';
import '../domain/b2b_driver_entities.dart';
import '../domain/b2b_driver_usecases.dart';

final b2bDriverPolicyProvider = Provider.autoDispose<B2bDriverPolicyConfig>((
  ref,
) {
  final sysConfig = ref.watch(systemConfigProvider);
  final mapper = ref.watch(b2bDriverPolicyMapperProvider);
  return mapper.fromSystemConfig(sysConfig);
});

/// Trạng thái Hub Tài xế Doanh nghiệp được ủy quyền (`/b2b/driver` — WS 4).
final class B2bDriverHubState {
  const B2bDriverHubState({
    required this.policy,
    required this.featureEnabled,
    required this.invitations,
    this.personalKyc,
    this.creditSummary,
    this.assignedTrips = const <B2bAssignedTrip>[],
    this.isLoading = false,
    this.isBusy = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final B2bDriverPolicyConfig policy;
  final bool featureEnabled;
  final List<CorporateDriverInvitation> invitations;
  final PersonalDriverKycState? personalKyc;
  final CorporateCreditSummary? creditSummary;
  final List<B2bAssignedTrip> assignedTrips;
  final bool isLoading;
  final bool isBusy;
  final String? errorMessage;
  final String? feedbackMessage;

  bool get hasAcceptedCorporateInvite =>
      invitations.any((i) => i.status == B2bInvitationStatus.accepted);

  bool get isPersonalKycVerified =>
      personalKyc?.status == PersonalKycStatus.verified &&
      (personalKyc?.nfcCccdVerified ?? false) &&
      (personalKyc?.livenessVerified ?? false) &&
      (personalKyc?.gplxVerified ?? false);

  B2bDriverHubState copyWith({
    B2bDriverPolicyConfig? policy,
    bool? featureEnabled,
    List<CorporateDriverInvitation>? invitations,
    PersonalDriverKycState? personalKyc,
    CorporateCreditSummary? creditSummary,
    List<B2bAssignedTrip>? assignedTrips,
    bool? isLoading,
    bool? isBusy,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return B2bDriverHubState(
      policy: policy ?? this.policy,
      featureEnabled: featureEnabled ?? this.featureEnabled,
      invitations: invitations ?? this.invitations,
      personalKyc: personalKyc ?? this.personalKyc,
      creditSummary: creditSummary ?? this.creditSummary,
      assignedTrips: assignedTrips ?? this.assignedTrips,
      isLoading: isLoading ?? this.isLoading,
      isBusy: isBusy ?? this.isBusy,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

/// Controller Riverpod 3 (`autoDispose`) cho Tài xế Doanh nghiệp (`/b2b/driver`).
final class B2bDriverController extends Notifier<B2bDriverHubState> {
  static const Uuid _uuid = Uuid();
  static const ValidateCorporateInvitationAcceptUseCase _inviteValidator =
      ValidateCorporateInvitationAcceptUseCase();
  static const ValidateB2bTripHandoverEligibilityUseCase _handoverValidator =
      ValidateB2bTripHandoverEligibilityUseCase();
  static const CalculateB2bExpenseSplitUseCase _expenseSplitCalculator =
      CalculateB2bExpenseSplitUseCase();

  @override
  B2bDriverHubState build() {
    final policy = ref.watch(b2bDriverPolicyProvider);
    final flags = ref.watch(featureFlagsProvider);
    final enabled = flags.isB2bPortalEnabled;
    Future<void>.microtask(loadHub);
    return B2bDriverHubState(
      policy: policy,
      featureEnabled: enabled,
      invitations: const <CorporateDriverInvitation>[],
      isLoading: true,
    );
  }

  Future<void> loadHub() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    final repo = ref.read(b2bDriverRepositoryProvider);
    final res = await repo.fetchDriverHub();
    if (!ref.mounted) {
      return;
    }
    res.when(
      success: (snapshot) {
        state = state.copyWith(
          invitations: snapshot.invitations,
          personalKyc: snapshot.personalKyc,
          creditSummary: snapshot.creditSummary,
          assignedTrips: snapshot.assignedTrips,
          isLoading: false,
        );
      },
      failure: (f) {
        state = state.copyWith(isLoading: false, errorMessage: f.message);
      },
    );
  }

  Future<Result<CorporateDriverInvitation>> acceptInvitation(
    String invitationId,
  ) async {
    final invite = state.invitations
        .where((i) => i.invitationId == invitationId)
        .firstOrNull;
    if (invite == null) {
      const err = ValidationFailure(
        code: 'B2B_INVITATION_NOT_FOUND',
        message: 'Không tìm thấy lời mời Tài xế Doanh nghiệp.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<CorporateDriverInvitation>(err);
    }

    final now = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final validation = _inviteValidator(invitation: invite, nowUtc: now);
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<CorporateDriverInvitation>(validation.error);
    }

    state = state.copyWith(isBusy: true, clearMessages: true);
    final repo = ref.read(b2bDriverRepositoryProvider);
    final res = await repo.respondToInvitation(
      invitationId: invitationId,
      accept: true,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return res;
    }

    return res.when(
      success: (accepted) async {
        await loadHub();
        if (!ref.mounted) {
          return Success<CorporateDriverInvitation>(accepted);
        }
        state = state.copyWith(
          isBusy: false,
          feedbackMessage:
              'Đã chấp nhận ủy quyền lái xe cho ${accepted.companyName} (${accepted.costCenterCode}). '
              'Tiếp theo vui lòng hoàn tất xác thực cá nhân NFC CCCD + Liveness + GPLX (BR-01).',
        );
        return Success<CorporateDriverInvitation>(accepted);
      },
      failure: (f) {
        state = state.copyWith(isBusy: false, errorMessage: f.message);
        return FailureResult<CorporateDriverInvitation>(f);
      },
    );
  }

  Future<Result<PersonalDriverKycState>> completePersonalKyc({
    required String nfcSessionToken,
    required String gplxNumberMasked,
    required String gplxClass,
    required DateTime gplxExpiryUtc,
  }) async {
    final now = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    if (nfcSessionToken.trim().length < 6) {
      const err = ValidationFailure(
        code: 'B2B_DRIVER_NFC_TOKEN_INVALID',
        message: 'Phiên quét NFC CCCD + Liveness không hợp lệ.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<PersonalDriverKycState>(err);
    }
    if (!gplxExpiryUtc.isAfter(now)) {
      const err = ValidationFailure(
        code: 'B2B_DRIVER_GPLX_EXPIRED',
        message: 'GPLX cá nhân đã hết hạn, không đủ điều kiện BR-01.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<PersonalDriverKycState>(err);
    }

    state = state.copyWith(isBusy: true, clearMessages: true);
    final repo = ref.read(b2bDriverRepositoryProvider);
    final res = await repo.completePersonalBr01Kyc(
      nfcSessionToken: nfcSessionToken,
      gplxNumberMasked: gplxNumberMasked,
      gplxClass: gplxClass,
      gplxExpiryUtc: gplxExpiryUtc,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return res;
    }

    return res.when(
      success: (kyc) async {
        await loadHub();
        if (!ref.mounted) {
          return Success<PersonalDriverKycState>(kyc);
        }
        state = state.copyWith(
          isBusy: false,
          feedbackMessage:
              'Đã xác thực cá nhân NFC CCCD + Liveness + GPLX hạng ${kyc.gplxClass} (BR-01). Các chuyến công tác đã sẵn sàng bàn giao!',
        );
        return Success<PersonalDriverKycState>(kyc);
      },
      failure: (f) {
        state = state.copyWith(isBusy: false, errorMessage: f.message);
        return FailureResult<PersonalDriverKycState>(f);
      },
    );
  }

  Future<Result<B2bAssignedTrip>> completeHandover({
    required String bookingId,
    required bool isCheckOut,
    required int capturedPoints,
  }) async {
    final trip = state.assignedTrips
        .where((t) => t.bookingId == bookingId)
        .firstOrNull;
    final kyc = state.personalKyc;
    final credit = state.creditSummary;
    if (trip == null || kyc == null || credit == null) {
      const err = ValidationFailure(
        code: 'B2B_HUB_NOT_READY',
        message: 'Chưa tải đủ hồ sơ chuyến công tác B2B.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<B2bAssignedTrip>(err);
    }

    final now = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final check = _handoverValidator(
      hasAcceptedCorporateInvite: state.hasAcceptedCorporateInvite,
      personalKyc: kyc,
      creditSummary: credit,
      trip: trip,
      policy: state.policy,
      nowUtc: now,
      capturedPointsForSubmit: capturedPoints,
    );
    if (check is FailureResult<void>) {
      state = state.copyWith(errorMessage: check.error.message);
      return FailureResult<B2bAssignedTrip>(check.error);
    }

    state = state.copyWith(isBusy: true, clearMessages: true);
    final repo = ref.read(b2bDriverRepositoryProvider);
    final res = await repo.completeHandoverCheckpoint(
      bookingId: bookingId,
      isCheckOut: isCheckOut,
      capturedPoints: capturedPoints,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return res;
    }

    return res.when(
      success: (updated) async {
        await loadHub();
        if (!ref.mounted) {
          return Success<B2bAssignedTrip>(updated);
        }
        state = state.copyWith(
          isBusy: false,
          feedbackMessage: isCheckOut
              ? 'Đã hoàn tất Check-out $capturedPoints điểm cho ${updated.bookingCode} · Chốt công nợ B2B (${updated.costCenterCode}).'
              : 'Đã hoàn tất Check-in $capturedPoints điểm cho ${updated.bookingCode} · Bắt đầu chuyến công tác!',
        );
        return Success<B2bAssignedTrip>(updated);
      },
      failure: (f) {
        state = state.copyWith(isBusy: false, errorMessage: f.message);
        return FailureResult<B2bAssignedTrip>(f);
      },
    );
  }

  Future<Result<B2bAssignedTrip>> activateDigitalKeyHandoff(
    String bookingId,
  ) async {
    final trip = state.assignedTrips
        .where((t) => t.bookingId == bookingId)
        .firstOrNull;
    final kyc = state.personalKyc;
    final credit = state.creditSummary;
    if (trip == null || kyc == null || credit == null) {
      const err = ValidationFailure(
        code: 'B2B_TRIP_NOT_FOUND',
        message: 'Không tìm thấy chuyến công tác để cấp Chìa khóa số Tier-2.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<B2bAssignedTrip>(err);
    }

    final now = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final check = _handoverValidator(
      hasAcceptedCorporateInvite: state.hasAcceptedCorporateInvite,
      personalKyc: kyc,
      creditSummary: credit,
      trip: trip,
      policy: state.policy,
      nowUtc: now,
    );
    if (check is FailureResult<void>) {
      state = state.copyWith(errorMessage: check.error.message);
      return FailureResult<B2bAssignedTrip>(check.error);
    }

    state = state.copyWith(isBusy: true, clearMessages: true);
    final repo = ref.read(b2bDriverRepositoryProvider);
    final res = await repo.activateTier2DigitalKeyHandoff(
      bookingId: bookingId,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return res;
    }

    return res.when(
      success: (updated) async {
        await loadHub();
        if (!ref.mounted) {
          return Success<B2bAssignedTrip>(updated);
        }
        state = state.copyWith(
          isBusy: false,
          feedbackMessage:
              'Đã kích hoạt bàn giao Chìa khóa số Tier-2 cho chuyến ${updated.bookingCode} (${updated.licensePlate}).',
        );
        return Success<B2bAssignedTrip>(updated);
      },
      failure: (f) {
        state = state.copyWith(isBusy: false, errorMessage: f.message);
        return FailureResult<B2bAssignedTrip>(f);
      },
    );
  }

  B2bTripExpenseSplit computeExpenseSplit(
    B2bAssignedTrip trip, {
    Money additionalPersonalExcess = Money.zero,
  }) {
    return _expenseSplitCalculator(
      trip: trip,
      additionalPersonalExcess: additionalPersonalExcess,
    );
  }
}

final b2bDriverControllerProvider =
    NotifierProvider.autoDispose<B2bDriverController, B2bDriverHubState>(
      B2bDriverController.new,
    );
