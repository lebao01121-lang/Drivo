import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/system_config_provider.dart';
import '../../../core/supabase/supabase_auth_service.dart';
import '../../../shared/domain/session_state.dart';
import '../../consent_privacy/domain/consent_entities.dart';
import '../data/auth_repository_impl.dart';
import '../domain/auth_entities.dart';

/// Trạng thái màn hình Đăng ký tài khoản DRIVO (`/auth/register`).
@immutable
final class RegisterFlowState {
  const RegisterFlowState({
    this.selectedRole = UserRole.renter,
    this.otpChallenge,
    this.otpCode = '',
    this.hasSentOtp = false,
    this.otpResendSeconds = 0,
    this.obscurePassword = true,
    this.termsAccepted = false,
    this.consents = const ConsentSelection(
      basicContract: false,
      biometricAndId: false,
      vehicleTelematics: false,
      // Luật 91/2025: Mục tiếp thị BẮT BUỘC mặc định TẮT.
      marketingPromotions: false,
    ),
    this.isLoading = false,
    this.errorMessage,
    this.infoMessage,
  });

  final UserRole selectedRole;
  final OtpChallenge? otpChallenge;
  final String otpCode;
  final bool hasSentOtp;
  final int otpResendSeconds;
  final bool obscurePassword;
  final bool termsAccepted;
  final ConsentSelection consents;
  final bool isLoading;
  final String? errorMessage;
  final String? infoMessage;

  bool get isCountdownActive => otpResendSeconds > 0;
  bool get canResendOtp => hasSentOtp && otpResendSeconds <= 0;

  RegisterFlowState copyWith({
    UserRole? selectedRole,
    OtpChallenge? otpChallenge,
    String? otpCode,
    bool? hasSentOtp,
    int? otpResendSeconds,
    bool? obscurePassword,
    bool? termsAccepted,
    ConsentSelection? consents,
    bool? isLoading,
    String? errorMessage,
    String? infoMessage,
    bool clearError = false,
    bool clearInfo = false,
  }) {
    return RegisterFlowState(
      selectedRole: selectedRole ?? this.selectedRole,
      otpChallenge: otpChallenge ?? this.otpChallenge,
      otpCode: otpCode ?? this.otpCode,
      hasSentOtp: hasSentOtp ?? this.hasSentOtp,
      otpResendSeconds: otpResendSeconds ?? this.otpResendSeconds,
      obscurePassword: obscurePassword ?? this.obscurePassword,
      termsAccepted: termsAccepted ?? this.termsAccepted,
      consents: consents ?? this.consents,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

/// Riverpod 3.x `autoDispose` Controller quản lý quy trình Đăng ký Dual-Role,
/// 6-box OTP + bộ đếm 60s và đồng ý tách lớp Luật 91/2025.
final class RegisterController extends Notifier<RegisterFlowState> {
  Timer? _resendTimer;

  @override
  RegisterFlowState build() {
    ref.onDispose(() {
      _resendTimer?.cancel();
      _resendTimer = null;
    });
    return const RegisterFlowState();
  }

  AuthUseCases get _useCases => AuthUseCases(ref.read(authRepositoryProvider));

  int _resolveOtpResendCooldown() {
    final cfg = ref.read(systemConfigProvider);
    final configured = cfg.dto.readInt(const <String>[
      'auth.otp_resend_cooldown_seconds',
      'ttl.otp_resend_seconds',
    ]);
    if (configured != null && configured > 0) {
      return configured;
    }
    return const Duration(minutes: 1).inSeconds;
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    final initialSeconds = _resolveOtpResendCooldown();
    state = state.copyWith(hasSentOtp: true, otpResendSeconds: initialSeconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining = state.otpResendSeconds - 1;
      if (remaining <= 0) {
        timer.cancel();
        state = state.copyWith(otpResendSeconds: 0);
      } else {
        state = state.copyWith(otpResendSeconds: remaining);
      }
    });
  }

  void selectRole(UserRole role) {
    state = state.copyWith(selectedRole: role, clearError: true);
  }

  void updateOtpCode(String code) {
    final digits = code.replaceAll(RegExp(r'\D'), '');
    final clamped = digits.length > 6 ? digits.substring(0, 6) : digits;
    state = state.copyWith(otpCode: clamped, clearError: true);
  }

  void togglePasswordVisibility() {
    state = state.copyWith(obscurePassword: !state.obscurePassword);
  }

  void setTermsAccepted(bool accepted) {
    state = state.copyWith(
      termsAccepted: accepted,
      consents: accepted && !state.consents.canProceedCoreRental
          ? state.consents.copyWith(basicContract: true, biometricAndId: true)
          : state.consents,
      clearError: true,
    );
  }

  /// Bật/tắt độc lập từng mục đích xử lý dữ liệu theo Luật BVDLCN 91/2025.
  void setConsentPurpose(ConsentPurpose purpose, bool granted) {
    final updated = state.consents.togglePurpose(purpose, granted);
    state = state.copyWith(
      consents: updated,
      termsAccepted: updated.canProceedCoreRental ? true : state.termsAccepted,
      clearError: true,
    );
  }

  void confirmGranularConsents() {
    if (!state.consents.canProceedCoreRental) {
      state = state.copyWith(
        errorMessage: 'Cần bật tối thiểu mục (1) Dữ liệu hợp đồng cơ bản và (2) Định danh / sinh trắc học.',
      );
      return;
    }
    state = state.copyWith(termsAccepted: true, clearError: true);
  }

  Future<bool> sendOtp(String rawPhone) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await _useCases.requestOtp(
      rawPhone: rawPhone,
      channel: OtpChannel.sms,
    );
    return result.when(
      success: (challenge) {
        state = state.copyWith(
          isLoading: false,
          otpChallenge: challenge,
          infoMessage: challenge.isSandboxFallback
              ? 'Đã gửi mã OTP sandbox tới ${AuthUseCases.maskPhone(challenge.phoneNumber)}.'
              : 'Đã gửi mã OTP tới ${AuthUseCases.maskPhone(challenge.phoneNumber)}.',
        );
        _startResendCountdown();
        return true;
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
        return false;
      },
    );
  }

  /// Đăng ký tài khoản mới trực tiếp trên Supabase Auth & lưu vai trò vào `public.profiles`.
  Future<String?> submitSupabaseRegistration({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required List<UserRole> selectedRoles,
  }) async {
    final cleanName = fullName.trim();
    final cleanEmail = email.trim().toLowerCase();
    if (cleanName.length < 2) {
      state = state.copyWith(
        errorMessage: 'Vui lòng nhập họ và tên đầy đủ.',
        clearInfo: true,
      );
      return null;
    }
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      state = state.copyWith(
        errorMessage: 'Vui lòng nhập địa chỉ email hợp lệ.',
        clearInfo: true,
      );
      return null;
    }
    if (password.length < 6) {
      state = state.copyWith(
        errorMessage: 'Mật khẩu cần tối thiểu 6 ký tự.',
        clearInfo: true,
      );
      return null;
    }
    if (!state.termsAccepted) {
      state = state.copyWith(
        errorMessage: 'Vui lòng đồng ý với Điều khoản & Chính sách bảo mật.',
        clearInfo: true,
      );
      return null;
    }

    final effectiveRoles = selectedRoles.isEmpty
        ? const <UserRole>[UserRole.renter]
        : selectedRoles;
    final roleStrings = effectiveRoles
        .map((r) => r == UserRole.owner ? 'owner' : 'renter')
        .toList(growable: false);
    final initialActive = effectiveRoles.contains(UserRole.renter)
        ? 'renter'
        : 'owner';

    state = state.copyWith(isLoading: true, clearError: true, clearInfo: true);
    final authService = ref.read(supabaseAuthServiceProvider);
    final result = await authService.registerWithEmail(
      fullName: cleanName,
      email: cleanEmail,
      phone: phone.trim(),
      password: password,
      roles: roleStrings,
      activeRole: initialActive,
    );

    return result.when(
      success: (profile) {
        final roles = <UserRole>{
          if (profile.roles.contains('renter')) UserRole.renter,
          if (profile.roles.contains('owner')) UserRole.owner,
        };
        if (roles.isEmpty) {
          roles.add(UserRole.renter);
        }
        final activeRole =
            profile.activeRole == 'owner' && roles.contains(UserRole.owner)
            ? UserRole.owner
            : roles.first;
        ref
            .read(sessionProvider.notifier)
            .completeSignIn(
              userId: profile.userId,
              roles: roles,
              activeRole: activeRole,
              kycLevel: KycLevel.nfcVerified,
              ownerStatus: profile.isOwnerApproved
                  ? OwnerStatus.approved
                  : OwnerStatus.notRegistered,
              requiresConsent: false,
              displayName: profile.displayLabel,
              maskedPhone: profile.maskedContact,
              email: profile.email,
            );
        state = state.copyWith(
          isLoading: false,
          infoMessage: 'Tạo tài khoản thành công!',
          clearError: true,
        );
        return activeRole.homePath;
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
        return null;
      },
    );
  }

  /// Hoàn tất đăng ký & trả về route tiếp theo (`/ekyc` hoặc `/o/onboarding-vneid`).
  Future<String?> submitRegistration({
    required String fullName,
    required String rawPhone,
    required String password,
    String? otpCodeOverride,
  }) async {
    final effectiveOtp = otpCodeOverride ?? state.otpCode;
    final registrationRole = state.selectedRole == UserRole.owner
        ? AuthRegistrationRole.owner
        : AuthRegistrationRole.renter;

    state = state.copyWith(isLoading: true, clearError: true);
    final result = await _useCases.registerAccount(
      RegisterAccountCommand(
        fullName: fullName,
        rawPhone: rawPhone,
        challengeId: state.otpChallenge?.challengeId ?? '',
        otpCode: effectiveOtp,
        password: password,
        role: registrationRole,
        termsAccepted: state.termsAccepted,
      ),
    );

    return result.when(
      success: (account) {
        _resendTimer?.cancel();
        final roles = <UserRole>{UserRole.renter};
        if (account.roles.any((r) => r.toUpperCase() == 'OWNER')) {
          roles.add(UserRole.owner);
        }
        final ownerStatus = account.ownerStatusCode == 'PENDING_VNEID'
            ? OwnerStatus.pendingVneid
            : OwnerStatus.notRegistered;
        final sessionNotifier = ref.read(sessionProvider.notifier);
        sessionNotifier.completeSignIn(
          userId: account.userId,
          roles: roles,
          kycLevel: KycLevel.none,
          ownerStatus: ownerStatus,
          requiresConsent: false,
          displayName: account.displayName,
          maskedPhone: account.maskedPhone,
        );
        sessionNotifier.updateConsents(
          GranularConsentState(
            basicContractData: true,
            biometricAndIdData: true,
            vehicleTelematicsNotice: state.consents.vehicleTelematics,
            marketingPromotions: state.consents.marketingPromotions,
            policyVersion: state.consents.policyVersion,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
        state = state.copyWith(
          isLoading: false,
          otpResendSeconds: 0,
          clearError: true,
        );
        return state.selectedRole == UserRole.owner
            ? '/o/onboarding-vneid'
            : '/ekyc';
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
        return null;
      },
    );
  }
}

final registerControllerProvider =
    NotifierProvider.autoDispose<RegisterController, RegisterFlowState>(
      RegisterController.new,
    );
