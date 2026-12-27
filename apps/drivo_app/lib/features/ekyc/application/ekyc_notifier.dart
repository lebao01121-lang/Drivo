import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/security_guard.dart';
import '../../../shared/domain/session_state.dart';
import '../data/ekyc_repository_impl.dart';
import '../domain/ekyc_entities.dart';

@immutable
final class EkycFlowState {
  const EkycFlowState({
    required this.selectedBrand,
    this.hardwareHasNfc = true,
    this.progressPercent = 0,
    this.isRunningNfc = false,
    this.isSubmittingLicense = false,
    this.verification,
    this.licenseReceipt,
    this.secondaryDrivers = const <SecondaryDriverProfile>[],
    this.buffersWipedCount = 0,
    this.errorMessage,
  });

  final EkycAntennaProfile selectedBrand;
  final bool hardwareHasNfc;
  final int progressPercent;
  final bool isRunningNfc;
  final bool isSubmittingLicense;
  final EkycVerificationSummary? verification;
  final DriverLicenseSubmissionReceipt? licenseReceipt;
  final List<SecondaryDriverProfile> secondaryDrivers;
  final int buffersWipedCount;
  final String? errorMessage;

  EkycFlowState copyWith({
    EkycAntennaProfile? selectedBrand,
    bool? hardwareHasNfc,
    int? progressPercent,
    bool? isRunningNfc,
    bool? isSubmittingLicense,
    EkycVerificationSummary? verification,
    DriverLicenseSubmissionReceipt? licenseReceipt,
    List<SecondaryDriverProfile>? secondaryDrivers,
    int? buffersWipedCount,
    String? errorMessage,
    bool clearError = false,
  }) {
    return EkycFlowState(
      selectedBrand: selectedBrand ?? this.selectedBrand,
      hardwareHasNfc: hardwareHasNfc ?? this.hardwareHasNfc,
      progressPercent: progressPercent ?? this.progressPercent,
      isRunningNfc: isRunningNfc ?? this.isRunningNfc,
      isSubmittingLicense: isSubmittingLicense ?? this.isSubmittingLicense,
      verification: verification ?? this.verification,
      licenseReceipt: licenseReceipt ?? this.licenseReceipt,
      secondaryDrivers: secondaryDrivers ?? this.secondaryDrivers,
      buffersWipedCount: buffersWipedCount ?? this.buffersWipedCount,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final class EkycNotifier extends Notifier<EkycFlowState> {
  @override
  EkycFlowState build() =>
      EkycFlowState(selectedBrand: EkycAntennaProfile.presets.first);

  void selectBrand(EkycAntennaProfile brand) {
    state = state.copyWith(selectedBrand: brand);
  }

  void setHardwareHasNfc(bool value) {
    state = state.copyWith(hardwareHasNfc: value, clearError: true);
  }

  Future<void> detectNfcHardware() async {
    final available = await ref.read(ekycRepositoryProvider).hasNfcHardware();
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(hardwareHasNfc: available);
  }

  Future<bool> startNfcAndLiveness() async {
    final guardDecision = ref
        .read(securityGuardProvider)
        .evaluateSensitiveOperation(
          SensitiveOperationCategory.ekycIdentityVerification,
        );
    if (guardDecision.isHardBlocked) {
      state = state.copyWith(
        isRunningNfc: false,
        errorMessage: guardDecision.messageVi,
      );
      return false;
    }

    state = state.copyWith(
      isRunningNfc: true,
      progressPercent: 15,
      clearError: true,
    );
    final result = await ref
        .read(ekycRepositoryProvider)
        .runCccdNfcAndLiveness(
          deviceModelHint: state.selectedBrand.brandName,
          hardwareHasNfc: state.hardwareHasNfc,
        );

    return result.when(
      success: (summary) {
        final nextLevel = summary.kycLevelCode == 'NFC_VERIFIED'
            ? KycLevel.nfcVerified
            : (summary.kycLevelCode == 'OCR'
                  ? KycLevel.ocrOnly
                  : KycLevel.none);
        ref
            .read(sessionProvider.notifier)
            .updateKycStatus(
              kycLevel: nextLevel,
              nonNfcFallbackFlagged: summary.fallbackRequired,
            );
        state = state.copyWith(
          isRunningNfc: false,
          progressPercent: 100,
          verification: summary,
        );
        return true;
      },
      failure: (failure) {
        state = state.copyWith(
          isRunningNfc: false,
          errorMessage: failure.message,
        );
        return false;
      },
    );
  }

  Future<bool> submitDriverLicense({
    required DriverLicenseSubmission submission,
    Uint8List? frontBytes,
    Uint8List? backBytes,
  }) async {
    final guardDecision = ref
        .read(securityGuardProvider)
        .evaluateSensitiveOperation(
          SensitiveOperationCategory.ekycIdentityVerification,
        );
    if (guardDecision.isHardBlocked) {
      state = state.copyWith(
        isSubmittingLicense: false,
        errorMessage: guardDecision.messageVi,
      );
      return false;
    }

    state = state.copyWith(isSubmittingLicense: true, clearError: true);
    final frontBuf = frontBytes ?? Uint8List.fromList(<int>[1, 2, 3, 4]);
    final backBuf = backBytes ?? Uint8List.fromList(<int>[5, 6, 7, 8]);

    final result = await ref
        .read(ekycRepositoryProvider)
        .submitDriverLicenseOcr(
          submission: submission,
          frontImageBuffer: frontBuf,
          backImageBuffer: backBuf,
        );

    return result.when(
      success: (receipt) {
        ref
            .read(sessionProvider.notifier)
            .updateKycStatus(
              kycLevel: ref.read(sessionProvider).kycLevel,
              driverLicense: SessionDriverLicense(
                licenseClass: submission.licenseClass,
                isAutomaticOnly: submission.isAutomaticOnly,
                issuedAt:
                    DateTime.tryParse(submission.issuedAtIso) ??
                    DateTime.utc(2020, 1, 1),
                expiresAt:
                    DateTime.tryParse(submission.expiresAtIso) ??
                    DateTime.utc(2030, 1, 1),
                holderBirthDate:
                    DateTime.tryParse(submission.holderBirthDateIso) ??
                    DateTime.utc(1995, 1, 1),
              ),
            );
        state = state.copyWith(
          isSubmittingLicense: false,
          licenseReceipt: receipt,
          buffersWipedCount: state.buffersWipedCount + 2,
        );
        return true;
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmittingLicense: false,
          errorMessage: failure.message,
        );
        return false;
      },
    );
  }

  bool addSecondaryDriver(SecondaryDriverProfile candidate) {
    const validator = ValidateSecondaryDriversUseCase();
    final res = validator.addDriver(
      current: state.secondaryDrivers,
      candidate: candidate,
    );
    return res.when(
      success: (updated) {
        state = state.copyWith(secondaryDrivers: updated, clearError: true);
        return true;
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return false;
      },
    );
  }
}

final ekycNotifierProvider =
    NotifierProvider.autoDispose<EkycNotifier, EkycFlowState>(EkycNotifier.new);
