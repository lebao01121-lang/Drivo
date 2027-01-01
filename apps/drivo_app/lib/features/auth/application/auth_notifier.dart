import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/system_config_provider.dart';
import '../../../core/security/security_guard.dart';
import '../../../core/supabase/supabase_auth_service.dart';
import '../../../shared/domain/session_state.dart';
import '../data/auth_repository_impl.dart';
import '../domain/auth_entities.dart';

@immutable
final class AuthFlowState {
  const AuthFlowState({
    this.channel = OtpChannel.sms,
    this.challenge,
    this.isLoading = false,
    this.obscurePassword = true,
    this.isOtpLoginMode = false,
    this.otpResendSeconds = 0,
    this.countryDialCode = '+84',
    this.errorMessage,
    this.infoMessage,
  });

  final OtpChannel channel;
  final OtpChallenge? challenge;
  final bool isLoading;
  final bool obscurePassword;
  final bool isOtpLoginMode;
  final int otpResendSeconds;
  final String countryDialCode;
  final String? errorMessage;
  final String? infoMessage;

  bool get hasActiveChallenge => challenge != null;
  bool get canResendOtp => otpResendSeconds <= 0;

  AuthFlowState copyWith({
    OtpChannel? channel,
    OtpChallenge? challenge,
    bool? isLoading,
    bool? obscurePassword,
    bool? isOtpLoginMode,
    int? otpResendSeconds,
    String? countryDialCode,
    String? errorMessage,
    String? infoMessage,
    bool clearError = false,
    bool clearInfo = false,
  }) {
    return AuthFlowState(
      channel: channel ?? this.channel,
      challenge: challenge ?? this.challenge,
      isLoading: isLoading ?? this.isLoading,
      obscurePassword: obscurePassword ?? this.obscurePassword,
      isOtpLoginMode: isOtpLoginMode ?? this.isOtpLoginMode,
      otpResendSeconds: otpResendSeconds ?? this.otpResendSeconds,
      countryDialCode: countryDialCode ?? this.countryDialCode,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

final class AuthNotifier extends Notifier<AuthFlowState> {
  Timer? _resendTimer;

  @override
  AuthFlowState build() {
    ref.onDispose(() {
      _resendTimer?.cancel();
      _resendTimer = null;
    });
    return const AuthFlowState();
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
    final startSeconds = _resolveOtpResendCooldown();
    state = state.copyWith(otpResendSeconds: startSeconds);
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

  void selectChannel(OtpChannel channel) {
    state = state.copyWith(channel: channel, clearError: true);
  }

  void togglePasswordVisibility() {
    state = state.copyWith(obscurePassword: !state.obscurePassword);
  }

  void setOtpLoginMode(bool enabled) {
    state = state.copyWith(
      isOtpLoginMode: enabled,
      clearError: true,
      clearInfo: true,
    );
  }

  void selectCountryDialCode(String dialCode) {
    state = state.copyWith(countryDialCode: dialCode, clearError: true);
  }

  Future<bool> sendOtp(String rawPhone) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await _useCases.requestOtp(
      rawPhone: rawPhone,
      channel: state.channel,
    );
    return result.when(
      success: (challenge) {
        state = state.copyWith(
          isLoading: false,
          challenge: challenge,
          infoMessage: challenge.isSandboxFallback
              ? 'Sandbox OTP sẵn sàng (${challenge.channel.apiValue}) — nhập 6 chữ số bất kỳ (VD: 123456).'
              : 'Đã gửi mã OTP qua ${challenge.channel.apiValue} (hiệu lực ${challenge.expiresInSeconds}s).',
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

  Future<bool> verifyOtp(String otpCode) async {
    final challenge = state.challenge;
    if (challenge == null) {
      state = state.copyWith(
        errorMessage: 'Vui lòng gửi mã OTP trước khi xác thực.',
      );
      return false;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    final result = await _useCases.verifyOtp(
      challengeId: challenge.challengeId,
      otpCode: otpCode,
      normalizedPhone: challenge.phoneNumber,
    );
    return _applySignInResult(result);
  }

  Future<bool> signInWithPassword({
    required String rawPhone,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await _useCases.signInWithPassword(
      rawPhone: rawPhone,
      password: password,
    );
    return _applySignInResult(result);
  }

  /// Đăng nhập trực tiếp qua Supabase Auth (Email + Mật khẩu) và nạp vai trò từ `public.profiles`.
  Future<bool> signInWithSupabaseEmail({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      state = state.copyWith(
        errorMessage: 'Vui lòng nhập địa chỉ email hợp lệ.',
        clearInfo: true,
      );
      return false;
    }
    if (password.length < 6) {
      state = state.copyWith(
        errorMessage: 'Mật khẩu cần tối thiểu 6 ký tự.',
        clearInfo: true,
      );
      return false;
    }

    state = state.copyWith(isLoading: true, clearError: true, clearInfo: true);
    final authService = ref.read(supabaseAuthServiceProvider);
    final result = await authService.signInWithEmail(
      email: cleanEmail,
      password: password,
    );
    return result.when(
      success: (profile) {
        _resendTimer?.cancel();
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
              kycLevel: _parseKycLevel(profile.kycLevel),
              ownerStatus: _parseOwnerStatus(profile.ownerStatus),
              requiresConsent: false,
              displayName: profile.displayLabel,
              maskedPhone: profile.maskedContact,
              email: profile.email,
            );
        state = state.copyWith(
          isLoading: false,
          otpResendSeconds: 0,
          clearError: true,
        );
        return true;
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
        return false;
      },
    );
  }

  /// Vào nhanh bằng tài khoản demo Dual-Role để test giao diện ngay.
  void enterDemoAccount() {
    ref
        .read(sessionProvider.notifier)
        .completeSignIn(
          userId: 'preview-user',
          roles: const <UserRole>{UserRole.renter, UserRole.owner},
          activeRole: UserRole.renter,
          kycLevel: KycLevel.nfcVerified,
          ownerStatus: OwnerStatus.approved,
          requiresConsent: false,
          displayName: 'Nguyễn Minh Anh',
          maskedPhone: '090***4567',
          email: 'demo@drivo.vn',
        );
  }

  Future<bool> signInWithBiometric() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final bioService = ref.read(biometricReauthServiceProvider);
    final authResult = await bioService.authenticateForSensitiveAction(
      localizedReason: 'Xác thực vân tay / Face ID để đăng nhập DRIVO',
    );
    return authResult.when(
      success: (proofToken) async {
        final result = await _useCases.signInWithBiometric(
          biometricProofToken: proofToken,
        );
        return _applySignInResult(result);
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
        return false;
      },
    );
  }

  Future<bool> requestPasswordReset(String rawPhone) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await _useCases.requestPasswordReset(rawPhone: rawPhone);
    return result.when(
      success: (challenge) {
        state = state.copyWith(
          isLoading: false,
          challenge: challenge,
          infoMessage:
              'Đã gửi mã OTP đặt lại mật khẩu tới ${AuthUseCases.maskPhone(challenge.phoneNumber)}.',
        );
        return true;
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
        return false;
      },
    );
  }

  Future<bool> signInWithSocial(SocialAuthProvider provider) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await _useCases.signInWithSocial(provider);
    return _applySignInResult(result);
  }

  bool _applySignInResult(Result<AuthenticatedAccount> result) {
    return result.when(
      success: (account) {
        _resendTimer?.cancel();
        final roles = <UserRole>{UserRole.renter};
        if (account.roles.any((r) => r.toUpperCase() == 'OWNER')) {
          roles.add(UserRole.owner);
        }
        ref
            .read(sessionProvider.notifier)
            .completeSignIn(
              userId: account.userId,
              roles: roles,
              kycLevel: _parseKycLevel(account.kycLevelCode),
              ownerStatus: _parseOwnerStatus(account.ownerStatusCode),
              requiresConsent: account.requiresConsentOnboarding,
              displayName: account.displayName,
              maskedPhone: account.maskedPhone,
            );
        state = state.copyWith(
          isLoading: false,
          otpResendSeconds: 0,
          clearError: true,
        );
        return true;
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
        return false;
      },
    );
  }

  KycLevel _parseKycLevel(String code) {
    return switch (code.toUpperCase()) {
      'NFC_VERIFIED' => KycLevel.nfcVerified,
      'OCR' => KycLevel.ocrOnly,
      _ => KycLevel.none,
    };
  }

  OwnerStatus _parseOwnerStatus(String code) {
    return switch (code.toUpperCase()) {
      'APPROVED' => OwnerStatus.approved,
      'PENDING_VNEID' => OwnerStatus.pendingVneid,
      'PENDING_REVIEW' => OwnerStatus.pendingReview,
      'SUSPENDED' => OwnerStatus.suspended,
      _ => OwnerStatus.notRegistered,
    };
  }
}

final authNotifierProvider =
    NotifierProvider.autoDispose<AuthNotifier, AuthFlowState>(AuthNotifier.new);
