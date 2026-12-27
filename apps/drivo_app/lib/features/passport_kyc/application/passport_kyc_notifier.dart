import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/feature_flags_provider.dart';
import '../../../core/security/security_guard.dart';
import '../../../shared/domain/session_state.dart';
import '../data/passport_kyc_repository_impl.dart';
import '../domain/passport_kyc_entities.dart';

@immutable
final class PassportKycUiState {
  const PassportKycUiState({
    this.selectedLicenseType = InternationalLicenseType.vienna1968Idp,
    this.homeLicenseValid = true,
    this.progressPercent = 0,
    this.isScanningPassport = false,
    this.isCheckingLicense = false,
    this.verification,
    this.eligibility,
    this.errorMessage,
  });

  final InternationalLicenseType selectedLicenseType;
  final bool homeLicenseValid;
  final int progressPercent;
  final bool isScanningPassport;
  final bool isCheckingLicense;
  final PassportNfcVerificationResult? verification;
  final InternationalLicenseEligibilityResult? eligibility;
  final String? errorMessage;

  bool get selfDriveLocked =>
      eligibility != null && eligibility!.selfDriveLocked;

  bool get selfDriveUnlocked =>
      verification != null &&
      verification!.icao9303Verified &&
      eligibility != null &&
      eligibility!.selfDriveEligible;

  PassportKycUiState copyWith({
    InternationalLicenseType? selectedLicenseType,
    bool? homeLicenseValid,
    int? progressPercent,
    bool? isScanningPassport,
    bool? isCheckingLicense,
    PassportNfcVerificationResult? verification,
    InternationalLicenseEligibilityResult? eligibility,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PassportKycUiState(
      selectedLicenseType: selectedLicenseType ?? this.selectedLicenseType,
      homeLicenseValid: homeLicenseValid ?? this.homeLicenseValid,
      progressPercent: progressPercent ?? this.progressPercent,
      isScanningPassport: isScanningPassport ?? this.isScanningPassport,
      isCheckingLicense: isCheckingLicense ?? this.isCheckingLicense,
      verification: verification ?? this.verification,
      eligibility: eligibility ?? this.eligibility,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Điều phối luồng định danh Hộ chiếu quốc tế ICAO 9303 NFC & kiểm tra bằng lái IDP BR-01 (WS 6).
final class PassportKycNotifier extends Notifier<PassportKycUiState> {
  @override
  PassportKycUiState build() => const PassportKycUiState();

  void selectLicenseType(InternationalLicenseType type) {
    state = state.copyWith(selectedLicenseType: type, clearError: true);
  }

  void setHomeLicenseValid(bool valid) {
    state = state.copyWith(homeLicenseValid: valid, clearError: true);
  }

  Future<bool> startPassportIcaoNfcScan({
    required PassportMrzInput mrzInput,
    bool useSandboxSimulator = true,
  }) async {
    final guardDecision = ref
        .read(securityGuardProvider)
        .evaluateSensitiveOperation(
          SensitiveOperationCategory.ekycIdentityVerification,
        );
    if (guardDecision.isHardBlocked) {
      state = state.copyWith(
        isScanningPassport: false,
        errorMessage: guardDecision.messageVi,
      );
      return false;
    }

    final flags = ref.read(featureFlagsProvider);
    if (!flags.isPassportIcao9303Enabled) {
      state = state.copyWith(
        errorMessage: 'Tính năng định danh Hộ chiếu ICAO 9303 NFC đang tắt.',
      );
      return false;
    }

    state = state.copyWith(
      isScanningPassport: true,
      progressPercent: 20,
      clearError: true,
    );

    final res = await ref
        .read(passportKycRepositoryProvider)
        .readPassportIcaoNfcAndVerify(
          mrzInput: mrzInput,
          useSandboxSimulator: useSandboxSimulator,
        );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (verification) {
        if (verification.icao9303Verified) {
          ref
              .read(sessionProvider.notifier)
              .updateKycStatus(kycLevel: KycLevel.nfcVerified);
        }
        state = state.copyWith(
          isScanningPassport: false,
          progressPercent: 100,
          verification: verification,
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(
          isScanningPassport: false,
          progressPercent: 0,
          errorMessage: err.message,
        );
        return false;
      },
    );
  }

  Future<InternationalLicenseEligibilityResult?> evaluateInternationalLicense({
    DateTime? licenseExpiresAtUtc,
    DateTime? expectedReturnAtUtc,
    String? issuingCountryIso3,
  }) async {
    state = state.copyWith(isCheckingLicense: true, clearError: true);
    final now = DateTime.now().toUtc();
    final res = await ref
        .read(passportKycRepositoryProvider)
        .checkInternationalLicense(
          licenseType: state.selectedLicenseType,
          homeLicenseValid: state.homeLicenseValid,
          licenseExpiresAtUtc:
              licenseExpiresAtUtc ?? now.add(const Duration(days: 365)),
          expectedReturnAtUtc:
              expectedReturnAtUtc ?? now.add(const Duration(days: 5)),
          issuingCountryIso3:
              issuingCountryIso3 ??
              state.verification?.nationalityIso3 ??
              'USA',
        );
    if (!ref.mounted) {
      return null;
    }

    return res.when(
      success: (eligibility) {
        state = state.copyWith(
          isCheckingLicense: false,
          eligibility: eligibility,
        );
        return eligibility;
      },
      failure: (err) {
        state = state.copyWith(
          isCheckingLicense: false,
          errorMessage: err.message,
        );
        return null;
      },
    );
  }
}

final passportKycNotifierProvider =
    NotifierProvider.autoDispose<PassportKycNotifier, PassportKycUiState>(
      PassportKycNotifier.new,
    );
