import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/domain/session_state.dart';
import '../data/role_switch_repository_impl.dart';
import '../domain/role_switch_policy.dart';

final class RoleSwitchNotifier extends Notifier<RoleSwitchDecision?> {
  @override
  RoleSwitchDecision? build() => null;

  Future<RoleSwitchDecision> requestSwitch(UserRole targetRole) async {
    final session = ref.read(sessionProvider);
    const evaluator = EvaluateRoleSwitchUseCase();

    final decision = evaluator.evaluate(
      isAuthenticated: session.isAuthenticated,
      hasRequiredConsents: session.hasRequiredConsents,
      target: targetRole == UserRole.owner
          ? RoleTarget.owner
          : RoleTarget.renter,
      ownerStatus: _mapOwnerStatus(session.ownerStatus),
    );

    if (decision.allowedImmediateSwitch) {
      ref.read(sessionProvider.notifier).switchRole(targetRole);
      await ref
          .read(rolePreferenceRepositoryProvider)
          .persistLastActiveRole(
            targetRole == UserRole.owner ? RoleTarget.owner : RoleTarget.renter,
          );
    }

    state = decision;
    return decision;
  }

  OwnerOnboardingState _mapOwnerStatus(OwnerStatus status) {
    return switch (status) {
      OwnerStatus.notRegistered => OwnerOnboardingState.notRegistered,
      OwnerStatus.pendingVneid => OwnerOnboardingState.pendingVneid,
      OwnerStatus.pendingReview => OwnerOnboardingState.pendingReview,
      OwnerStatus.approved => OwnerOnboardingState.approved,
      OwnerStatus.suspended => OwnerOnboardingState.suspended,
    };
  }
}

final roleSwitchNotifierProvider =
    NotifierProvider.autoDispose<RoleSwitchNotifier, RoleSwitchDecision?>(
      RoleSwitchNotifier.new,
    );
