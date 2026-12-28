import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/domain/session_state.dart';
import '../../auth/data/auth_repository_impl.dart';
import '../data/profile_settings_repository_impl.dart';
import '../domain/profile_settings_entities.dart';

@immutable
final class ProfileSettingsState {
  const ProfileSettingsState({
    this.isDeleting = false,
    this.deletionResult,
    this.errorMessage,
  });

  final bool isDeleting;
  final AccountDeletionResult? deletionResult;
  final String? errorMessage;

  ProfileSettingsState copyWith({
    bool? isDeleting,
    AccountDeletionResult? deletionResult,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ProfileSettingsState(
      isDeleting: isDeleting ?? this.isDeleting,
      deletionResult: deletionResult ?? this.deletionResult,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final class ProfileSettingsNotifier extends Notifier<ProfileSettingsState> {
  @override
  ProfileSettingsState build() => const ProfileSettingsState();

  void withdrawOptionalMarketing(bool granted) {
    final current = ref.read(sessionProvider).consents;
    ref
        .read(sessionProvider.notifier)
        .updateConsents(
          current.copyWith(
            marketingPromotions: granted,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
  }

  void updateTelematicsNotice(bool granted) {
    final current = ref.read(sessionProvider).consents;
    ref
        .read(sessionProvider.notifier)
        .updateConsents(
          current.copyWith(
            vehicleTelematicsNotice: granted,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
  }

  void switchLocale(Locale locale) {
    ref.read(sessionProvider.notifier).setLocale(locale);
  }

  Future<void> signOut() async {
    final authRepository = ref.read(authRepositoryProvider);
    ref.read(sessionProvider.notifier).signOut();
    await authRepository.signOut();
  }

  Future<bool> deleteAccount(AccountDeletionContext context) async {
    state = state.copyWith(isDeleting: true, clearError: true);
    final authRepository = ref.read(authRepositoryProvider);
    final sessionNotifier = ref.read(sessionProvider.notifier);
    final useCase = RequestAccountDeletionUseCase(
      ref.read(profileSettingsRepositoryProvider),
    );
    final result = await useCase.execute(context);
    return result.when(
      success: (receipt) {
        if (ref.mounted) {
          state = state.copyWith(isDeleting: false, deletionResult: receipt);
        }
        sessionNotifier.signOut();
        unawaited(authRepository.signOut());
        return true;
      },
      failure: (failure) {
        if (ref.mounted) {
          state = state.copyWith(
            isDeleting: false,
            errorMessage: failure.message,
          );
        }
        return false;
      },
    );
  }
}

final profileSettingsNotifierProvider =
    NotifierProvider.autoDispose<ProfileSettingsNotifier, ProfileSettingsState>(
      ProfileSettingsNotifier.new,
    );
