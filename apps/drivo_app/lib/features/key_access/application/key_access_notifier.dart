import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/env/app_env.dart';
import '../../../core/config/feature_flags_provider.dart';
import '../../../core/config/system_config_provider.dart';
import '../data/key_access_repository_impl.dart';
import '../domain/key_access_entities.dart';

@immutable
final class Tier1KeyboxUiState {
  const Tier1KeyboxUiState({
    required this.bookingId,
    this.isFullPaymentConfirmed = true,
    this.isElectronicContractSigned = true,
    this.isCheckIn16PointsCompleted = true,
    this.isBiometricVerified = false,
    this.isBusy = false,
    this.pinRevealed = false,
    this.pinSession,
    this.errorMessage,
  });

  final String bookingId;
  final bool isFullPaymentConfirmed;
  final bool isElectronicContractSigned;
  final bool isCheckIn16PointsCompleted;
  final bool isBiometricVerified;
  final bool isBusy;
  final bool pinRevealed;
  final Tier1KeyboxPinSession? pinSession;
  final String? errorMessage;

  Tier1KeyboxGateInput get gateInput => Tier1KeyboxGateInput(
    bookingId: bookingId,
    isFullPaymentConfirmed: isFullPaymentConfirmed,
    isElectronicContractSigned: isElectronicContractSigned,
    isCheckIn16PointsCompleted: isCheckIn16PointsCompleted,
    isBiometricVerified: isBiometricVerified,
  );

  Tier1KeyboxUiState copyWith({
    bool? isFullPaymentConfirmed,
    bool? isElectronicContractSigned,
    bool? isCheckIn16PointsCompleted,
    bool? isBiometricVerified,
    bool? isBusy,
    bool? pinRevealed,
    Tier1KeyboxPinSession? pinSession,
    bool clearPinSession = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return Tier1KeyboxUiState(
      bookingId: bookingId,
      isFullPaymentConfirmed:
          isFullPaymentConfirmed ?? this.isFullPaymentConfirmed,
      isElectronicContractSigned:
          isElectronicContractSigned ?? this.isElectronicContractSigned,
      isCheckIn16PointsCompleted:
          isCheckIn16PointsCompleted ?? this.isCheckIn16PointsCompleted,
      isBiometricVerified: isBiometricVerified ?? this.isBiometricVerified,
      isBusy: isBusy ?? this.isBusy,
      pinRevealed: pinRevealed ?? this.pinRevealed,
      pinSession: clearPinSession ? null : (pinSession ?? this.pinSession),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final class Tier1KeyboxNotifier extends Notifier<Tier1KeyboxUiState> {
  Tier1KeyboxNotifier(this.bookingId);

  final String bookingId;

  @override
  Tier1KeyboxUiState build() {
    final repo = ref.read(keyAccessRepositoryProvider);
    ref.onDispose(() {
      unawaited(repo.clearActiveKeyboxPin());
    });
    return Tier1KeyboxUiState(bookingId: bookingId);
  }

  void updateGateFlags({
    bool? isFullPaymentConfirmed,
    bool? isElectronicContractSigned,
    bool? isCheckIn16PointsCompleted,
  }) {
    state = state.copyWith(
      isFullPaymentConfirmed: isFullPaymentConfirmed,
      isElectronicContractSigned: isElectronicContractSigned,
      isCheckIn16PointsCompleted: isCheckIn16PointsCompleted,
      clearError: true,
    );
  }

  Future<bool> authenticateAndRequestPin({
    String vehicleId = 'veh_hcmc_xpander_01',
  }) async {
    final flags = ref.read(featureFlagsProvider);
    if (!flags.isEnabled(DrivoFeatureFlagKeys.v15SmartKeybox, fallback: true)) {
      state = state.copyWith(
        errorMessage: 'Hộp khóa thông minh Tier-1 đang tạm tắt.',
      );
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(keyAccessRepositoryProvider);
    final bioOk = await repo.authenticateBiometricForPin();
    if (!ref.mounted) {
      return false;
    }

    final gateInput = state.copyWith(isBiometricVerified: bioOk).gateInput;
    final gateError = const ValidateKeyboxGateUseCase()
        .validate(gateInput)
        .when(success: (_) => null, failure: (f) => f.message);
    if (gateError != null) {
      state = state.copyWith(
        isBusy: false,
        isBiometricVerified: bioOk,
        errorMessage: gateError,
      );
      return false;
    }

    final ttlMinutes = ref.read(systemConfigProvider).smartKeyboxPinTtlMinutes;
    final res = await repo.issueTier1KeyboxPin(
      bookingId: bookingId,
      vehicleId: vehicleId,
      pinTtlMinutes: ttlMinutes,
      biometricVerified: bioOk,
      checkInCompleted: state.isCheckIn16PointsCompleted,
    );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (session) {
        state = state.copyWith(
          isBusy: false,
          isBiometricVerified: bioOk,
          pinSession: session,
          pinRevealed: true,
        );
        return true;
      },
      failure: (failure) {
        state = state.copyWith(
          isBusy: false,
          isBiometricVerified: bioOk,
          errorMessage: failure.message,
        );
        return false;
      },
    );
  }

  void togglePinReveal() {
    state = state.copyWith(pinRevealed: !state.pinRevealed);
  }

  Future<void> clearPinFromMemory() async {
    await ref.read(keyAccessRepositoryProvider).clearActiveKeyboxPin();
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(clearPinSession: true, pinRevealed: false);
  }
}

final tier1KeyboxNotifierProvider = NotifierProvider.autoDispose
    .family<Tier1KeyboxNotifier, Tier1KeyboxUiState, String>(
      Tier1KeyboxNotifier.new,
    );

@immutable
final class DevBleSpikeUiState {
  const DevBleSpikeUiState({
    this.isRunning = false,
    this.report,
    this.errorMessage,
  });

  final bool isRunning;
  final DevBleSpikeReport? report;
  final String? errorMessage;

  DevBleSpikeUiState copyWith({
    bool? isRunning,
    DevBleSpikeReport? report,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DevBleSpikeUiState(
      isRunning: isRunning ?? this.isRunning,
      report: report ?? this.report,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final class DevBleSpikeNotifier extends Notifier<DevBleSpikeUiState> {
  @override
  DevBleSpikeUiState build() => const DevBleSpikeUiState();

  Future<bool> executeSpike({
    String bookingId = 'bk_dev_ble_001',
    String vehicleId = 'veh_hcmc_vf8_02',
    String deviceId = 'ble_lock_dev_09',
  }) async {
    final env = ref.read(appEnvProvider);
    state = state.copyWith(isRunning: true, clearError: true);
    final res = await ref
        .read(keyAccessRepositoryProvider)
        .runDevBleHardwareSpike(
          bookingId: bookingId,
          vehicleId: vehicleId,
          deviceId: deviceId,
          isDevEnvironment: env.isDev,
        );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (report) {
        state = state.copyWith(isRunning: false, report: report);
        return true;
      },
      failure: (failure) {
        state = state.copyWith(isRunning: false, errorMessage: failure.message);
        return false;
      },
    );
  }
}

final devBleSpikeNotifierProvider =
    NotifierProvider.autoDispose<DevBleSpikeNotifier, DevBleSpikeUiState>(
      DevBleSpikeNotifier.new,
    );
