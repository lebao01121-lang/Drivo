import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/feature_flags_provider.dart';
import '../../../../core/config/system_config_provider.dart';
import '../../../../core/security/security_guard.dart';
import '../data/guarantee_repository_impl.dart';
import '../domain/guarantee_entities.dart';

@immutable
final class GuaranteeUiState {
  const GuaranteeUiState({
    required this.bookingId,
    required this.options,
    this.selectedMethod = GuaranteeMethod.tgttBankDeposit,
    this.acceptedSeparateMitConsent = false,
    this.tripDays = 3,
    this.isBusy = false,
    this.session,
    this.statusMessage,
    this.errorMessage,
  });

  final String bookingId;
  final GuaranteeOptionsSummary options;
  final GuaranteeMethod selectedMethod;
  final bool acceptedSeparateMitConsent;
  final int tripDays;
  final bool isBusy;
  final PreauthSessionEntity? session;
  final String? statusMessage;
  final String? errorMessage;

  GuaranteeUiState copyWith({
    GuaranteeOptionsSummary? options,
    GuaranteeMethod? selectedMethod,
    bool? acceptedSeparateMitConsent,
    int? tripDays,
    bool? isBusy,
    PreauthSessionEntity? session,
    String? statusMessage,
    String? errorMessage,
    bool clearError = false,
  }) {
    return GuaranteeUiState(
      bookingId: bookingId,
      options: options ?? this.options,
      selectedMethod: selectedMethod ?? this.selectedMethod,
      acceptedSeparateMitConsent:
          acceptedSeparateMitConsent ?? this.acceptedSeparateMitConsent,
      tripDays: tripDays ?? this.tripDays,
      isBusy: isBusy ?? this.isBusy,
      session: session ?? this.session,
      statusMessage: statusMessage ?? this.statusMessage,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final class GuaranteeNotifier extends Notifier<GuaranteeUiState> {
  GuaranteeNotifier(this.bookingId);

  static const Uuid _uuid = Uuid();
  final String bookingId;

  @override
  GuaranteeUiState build() {
    final config = ref.watch(systemConfigProvider);
    final flags = ref.watch(featureFlagsProvider);
    final summary = const GuaranteePolicyUseCase().evaluateOptions(
      GuaranteePolicyInput(
        baseDepositVnd: config.securityDepositSampleVnd.amount,
        preauthMinVnd: config.preauthMinVnd,
        preauthMaxVnd: config.preauthMaxVnd,
        maxPreauthHoldDays: config.preauthMaxHoldDays,
        tripDays: config.standardTripDays > 0 ? config.standardTripDays : 3,
        trustTier: TrustTierLevel.tierA,
        tierDepositFactor: config.trustTierADepositFactor,
        isTrustScoreLiveMode: flags.isTrustScoreLive,
        vehicleHasActiveGps: true,
        ownerZeroDepositOptIn: true,
      ),
    );

    return GuaranteeUiState(
      bookingId: bookingId,
      options: summary,
      tripDays: config.standardTripDays > 0 ? config.standardTripDays : 3,
    );
  }

  void recalculateForContext({
    required TrustTierLevel trustTier,
    required int tripDays,
    required bool vehicleHasActiveGps,
    required bool ownerZeroDepositOptIn,
    int ownerMinDepositFloorVnd = 0,
  }) {
    final config = ref.read(systemConfigProvider);
    final flags = ref.read(featureFlagsProvider);
    final factor = switch (trustTier) {
      TrustTierLevel.tierS => config.trustTierSDepositFactor,
      TrustTierLevel.tierA => config.trustTierADepositFactor,
      TrustTierLevel.tierB => config.trustTierBDepositFactor,
      TrustTierLevel.tierC => config.trustTierCDepositFactor,
    };
    final summary = const GuaranteePolicyUseCase().evaluateOptions(
      GuaranteePolicyInput(
        baseDepositVnd: config.securityDepositSampleVnd.amount,
        preauthMinVnd: config.preauthMinVnd,
        preauthMaxVnd: config.preauthMaxVnd,
        maxPreauthHoldDays: config.preauthMaxHoldDays,
        tripDays: tripDays,
        trustTier: trustTier,
        tierDepositFactor: factor,
        isTrustScoreLiveMode: flags.isTrustScoreLive,
        vehicleHasActiveGps: vehicleHasActiveGps,
        ownerZeroDepositOptIn: ownerZeroDepositOptIn,
        ownerMinDepositFloorVnd: ownerMinDepositFloorVnd,
      ),
    );
    state = state.copyWith(
      options: summary,
      tripDays: tripDays,
      clearError: true,
    );
  }

  void selectMethod(GuaranteeMethod method) {
    if (method == GuaranteeMethod.zeroDepositWaiver &&
        !state.options.zeroDepositEligible) {
      state = state.copyWith(
        errorMessage: state.options.zeroDepositMissingReasons.join(' '),
      );
      return;
    }
    state = state.copyWith(selectedMethod: method, clearError: true);
  }

  void setAcceptedSeparateMitConsent(bool value) {
    state = state.copyWith(acceptedSeparateMitConsent: value, clearError: true);
  }

  Future<bool> initiateHosted3ds2Preauth({
    bool launchExternalBrowser = true,
  }) async {
    final guardDecision = ref
        .read(securityGuardProvider)
        .evaluateSensitiveOperation(
          SensitiveOperationCategory.financialPaymentOrPreauth,
        );
    if (guardDecision.isHardBlocked) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: guardDecision.messageVi,
      );
      return false;
    }

    final flags = ref.read(featureFlagsProvider);
    if (!flags.isPreauthCardEnabled) {
      state = state.copyWith(
        errorMessage:
            'Tính năng Phong tỏa thẻ Pre-auth đang tạm tắt bởi Feature Flag.',
      );
      return false;
    }

    final validationError = const GuaranteePolicyUseCase()
        .validatePreauthInitiation(
          tripDays: state.tripDays,
          maxHoldDays: state.options.maxPreauthHoldDays,
          acceptedSeparateMitConsent: state.acceptedSeparateMitConsent,
          usedForTrafficFineHold: false,
        )
        .when(success: (_) => null, failure: (f) => f.message);
    if (validationError != null) {
      state = state.copyWith(errorMessage: validationError);
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final mitId = 'mit_${_uuid.v4().substring(0, 8)}';
    final repo = ref.read(guaranteeRepositoryProvider);
    final result = await repo.createHostedPreauthSession(
      bookingId: bookingId,
      holdAmountVnd: state.options.cardPreauthHoldVnd,
      maxHoldDays: state.options.maxPreauthHoldDays,
      mitConsentId: mitId,
    );
    if (!ref.mounted) {
      return false;
    }

    return result.when(
      success: (session) async {
        if (launchExternalBrowser) {
          await repo.launchHosted3ds2Url(session.hosted3ds2Url);
        }
        if (!ref.mounted) {
          return true;
        }
        state = state.copyWith(
          isBusy: false,
          selectedMethod: GuaranteeMethod.cardPreauth,
          session: session,
          statusMessage: 'Đã mở cổng Hosted 3DS2 (PCI SAQ-A). Đang chờ IPN/WebSocket xác nhận phong tỏa từ PSP.',
        );
        return true;
      },
      failure: (failure) {
        state = state.copyWith(isBusy: false, errorMessage: failure.message);
        return false;
      },
    );
  }

  Future<bool> applyPreauthLifecycleEvent(
    PreauthLifecycleStatus targetStatus, {
    int captureAmountVnd = 0,
  }) async {
    final current = state.session;
    if (current == null) {
      state = state.copyWith(
        errorMessage: 'Chưa có phiên Pre-auth nào được khởi tạo.',
      );
      return false;
    }
    if (targetStatus == PreauthLifecycleStatus.captured &&
        !current.hasExplicitMitConsent) {
      state = state.copyWith(
        errorMessage: 'Không thể khấu trừ MIT khi thiếu mã đồng ý MIT hợp lệ.',
      );
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final res = await ref
        .read(guaranteeRepositoryProvider)
        .refreshPreauthStatus(
          current: current,
          simulatedTargetStatus: targetStatus,
          captureAmountVnd: captureAmountVnd,
        );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (updated) {
        state = state.copyWith(
          isBusy: false,
          session: updated,
          statusMessage: updated.status.labelVi,
        );
        return true;
      },
      failure: (failure) {
        state = state.copyWith(isBusy: false, errorMessage: failure.message);
        return false;
      },
    );
  }
}

final guaranteeNotifierProvider = NotifierProvider.autoDispose
    .family<GuaranteeNotifier, GuaranteeUiState, String>(GuaranteeNotifier.new);
