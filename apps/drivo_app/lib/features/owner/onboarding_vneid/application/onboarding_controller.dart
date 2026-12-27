import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../../../shared/domain/session_state.dart' as app_session;
import '../../fleet/application/fleet_controller.dart';
import '../../fleet/domain/fleet_role.dart';
import '../data/onboarding_repository_impl.dart';
import '../domain/onboarding_entities.dart';
import '../domain/onboarding_usecases.dart';

/// Trạng thái luồng "Trở thành Chủ xe" (VNeID + MST + TK chính chủ + Khóa 72h).
final class OwnerOnboardingState {
  const OwnerOnboardingState({
    required this.policy,
    required this.activeRole,
    required this.payoutLockStatus,
    this.profile,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final OwnerOnboardingPolicy policy;
  final FleetMemberRole activeRole;
  final PayoutLockStatus payoutLockStatus;
  final OwnerOnboardingProfile? profile;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? feedbackMessage;

  bool get canManageBankSettings => const FleetPermissionPolicy().canPerform(
    activeRole,
    OwnerModuleCapability.manageBankSettings,
  );

  OwnerOnboardingState copyWith({
    OwnerOnboardingPolicy? policy,
    FleetMemberRole? activeRole,
    PayoutLockStatus? payoutLockStatus,
    OwnerOnboardingProfile? profile,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return OwnerOnboardingState(
      policy: policy ?? this.policy,
      activeRole: activeRole ?? this.activeRole,
      payoutLockStatus: payoutLockStatus ?? this.payoutLockStatus,
      profile: profile ?? this.profile,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

final ownerOnboardingPolicyProvider =
    Provider.autoDispose<OwnerOnboardingPolicy>((ref) {
      final sysConfig = ref.watch(systemConfigProvider);
      final mapper = ref.watch(ownerOnboardingPolicyMapperProvider);
      return mapper.fromSystemConfig(sysConfig);
    });

/// Controller Riverpod 3.x (`autoDispose`) cho luồng VNeID & đổi tài khoản ngân hàng 72h.
final class OwnerOnboardingController extends Notifier<OwnerOnboardingState> {
  static const Uuid _uuid = Uuid();
  static const ValidateOwnerOnboardingUseCase _validator =
      ValidateOwnerOnboardingUseCase();
  static const EvaluatePayoutLockUseCase _lockEvaluator =
      EvaluatePayoutLockUseCase();

  @override
  OwnerOnboardingState build() {
    final policy = ref.watch(ownerOnboardingPolicyProvider);
    final activeRole = ref.watch(ownerActiveFleetRoleProvider);
    Future<void>.microtask(loadProfile);
    return OwnerOnboardingState(
      policy: policy,
      activeRole: activeRole,
      payoutLockStatus: const PayoutLockStatus(
        isLocked: false,
        remaining: Duration.zero,
      ),
      isLoading: true,
    );
  }

  Future<void> loadProfile() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    final repo = ref.read(ownerOnboardingRepositoryProvider);
    final result = await repo.fetchProfile();
    if (!ref.mounted) {
      return;
    }
    result.when(
      success: (profile) {
        final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
        final lockStatus = _lockEvaluator(
          payoutLockedUntilUtc: profile.bankAccount?.payoutLockedUntilUtc,
          serverNowUtc: nowUtc,
        );
        state = state.copyWith(
          profile: profile,
          payoutLockStatus: lockStatus,
          isLoading: false,
        );
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
      },
    );
  }

  Future<Result<OwnerOnboardingProfile>> submitVneidSellerOnboarding(
    SubmitVneidOnboardingInput input,
  ) async {
    final currentProfile = state.profile;
    if (currentProfile == null) {
      const err = ValidationFailure(
        code: 'PROFILE_UNAVAILABLE',
        message: 'Chưa tải được hồ sơ định danh hiện tại.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<OwnerOnboardingProfile>(err);
    }

    final validation = _validator.validateSubmission(
      currentProfile: currentProfile,
      input: input,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<OwnerOnboardingProfile>(validation.error);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final repo = ref.read(ownerOnboardingRepositoryProvider);
    final result = await repo.verifyVneidSeller(
      input,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (updated) {
        final mappedSessionStatus = switch (updated.onboardingStatus) {
          OwnerOnboardingStatus.approved => app_session.OwnerStatus.approved,
          OwnerOnboardingStatus.pendingReview =>
            app_session.OwnerStatus.pendingReview,
          OwnerOnboardingStatus.pendingVneid =>
            app_session.OwnerStatus.pendingVneid,
          OwnerOnboardingStatus.suspended => app_session.OwnerStatus.suspended,
          OwnerOnboardingStatus.notRegistered =>
            app_session.OwnerStatus.notRegistered,
        };
        ref
            .read(app_session.sessionProvider.notifier)
            .updateOwnerStatus(mappedSessionStatus);

        state = state.copyWith(
          profile: updated,
          isSubmitting: false,
          feedbackMessage: 'Đã gửi hồ sơ định danh người bán VNeID, MST và tài khoản ngân hàng chính chủ.',
        );
        return Success<OwnerOnboardingProfile>(updated);
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<OwnerOnboardingProfile>(failure);
      },
    );
  }

  Future<Result<OwnerBankAccount>> changePrimaryBankAccount({
    required String bankCode,
    required String bankName,
    required String accountNumber,
    required String accountHolderName,
  }) async {
    final currentProfile = state.profile;
    if (currentProfile == null) {
      const err = ValidationFailure(
        code: 'PROFILE_UNAVAILABLE',
        message: 'Chưa tải được hồ sơ Chủ xe.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<OwnerBankAccount>(err);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final useCase = ChangePrimaryBankAccountUseCase(
      repository: ref.read(ownerOnboardingRepositoryProvider),
      biometricGateway: ref.read(biometricReauthGatewayProvider),
    );

    final result = await useCase(
      actorRole: state.activeRole,
      profile: currentProfile,
      bankCode: bankCode,
      bankName: bankName,
      accountNumber: accountNumber,
      accountHolderName: accountHolderName,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (bankAccount) {
        final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
        final lockStatus = _lockEvaluator(
          payoutLockedUntilUtc: bankAccount.payoutLockedUntilUtc,
          serverNowUtc: nowUtc,
        );
        state = state.copyWith(
          profile: currentProfile.copyWith(bankAccount: bankAccount),
          payoutLockStatus: lockStatus,
          isSubmitting: false,
          feedbackMessage:
              'Đã đổi tài khoản ngân hàng chính chủ. Cơ chế bảo vệ tự động khóa chi trả '
              '${state.policy.bankChangePayoutLockHours} giờ đã được kích hoạt.',
        );
        return Success<OwnerBankAccount>(bankAccount);
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<OwnerBankAccount>(failure);
      },
    );
  }
}

final ownerOnboardingControllerProvider =
    NotifierProvider.autoDispose<
      OwnerOnboardingController,
      OwnerOnboardingState
    >(OwnerOnboardingController.new);
