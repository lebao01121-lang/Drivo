import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

/// Kênh gửi mã xác thực OTP theo `lotrinh.md` §2.2.
enum OtpChannel {
  sms('SMS'),
  zalo('ZALO');

  const OtpChannel(this.apiValue);
  final String apiValue;
}

/// Nhà cung cấp đăng nhập nhanh (trên iOS có Google/Zalo bắt buộc đi kèm Sign in with Apple).
enum SocialAuthProvider { apple, google, zalo }

/// Vai trò đăng ký tài khoản mới trong mô hình Single-App, Dual-Role (thuần Dart ở tầng domain).
enum AuthRegistrationRole { renter, owner }

@immutable
final class OtpChallenge {
  const OtpChallenge({
    required this.challengeId,
    required this.phoneNumber,
    required this.channel,
    required this.expiresInSeconds,
    this.isSandboxFallback = false,
  });

  final String challengeId;
  final String phoneNumber;
  final OtpChannel channel;
  final int expiresInSeconds;
  final bool isSandboxFallback;
}

@immutable
final class AuthenticatedAccount {
  const AuthenticatedAccount({
    required this.userId,
    required this.accessToken,
    required this.refreshToken,
    required this.roles,
    required this.kycLevelCode,
    required this.ownerStatusCode,
    required this.requiresConsentOnboarding,
    required this.displayName,
    required this.maskedPhone,
  });

  final String userId;
  final String accessToken;
  final String refreshToken;
  final List<String> roles;
  final String kycLevelCode;
  final String ownerStatusCode;
  final bool requiresConsentOnboarding;
  final String displayName;
  final String maskedPhone;
}

/// Dữ liệu đăng ký tài khoản mới + định danh eKYC (Dual-Role).
@immutable
final class RegisterAccountCommand {
  const RegisterAccountCommand({
    required this.fullName,
    required this.rawPhone,
    required this.challengeId,
    required this.otpCode,
    required this.password,
    required this.role,
    required this.termsAccepted,
  });

  final String fullName;
  final String rawPhone;
  final String challengeId;
  final String otpCode;
  final String password;
  final AuthRegistrationRole role;
  final bool termsAccepted;
}

/// Giao diện kho xác thực ở tầng Domain (thuần Dart).
abstract interface class AuthRepository {
  Future<Result<OtpChallenge>> requestOtp({
    required String phoneNumber,
    required OtpChannel channel,
  });

  Future<Result<AuthenticatedAccount>> verifyOtp({
    required String challengeId,
    required String otpCode,
    required String phoneNumber,
  });

  Future<Result<AuthenticatedAccount>> signInWithPassword({
    required String phoneNumber,
    required String password,
  });

  Future<Result<AuthenticatedAccount>> signInWithBiometric({
    required String biometricProofToken,
  });

  Future<Result<OtpChallenge>> requestPasswordReset({
    required String phoneNumber,
  });

  Future<Result<AuthenticatedAccount>> registerAccount({
    required String fullName,
    required String phoneNumber,
    required String challengeId,
    required String otpCode,
    required String password,
    required AuthRegistrationRole role,
  });

  Future<Result<AuthenticatedAccount>> signInWithSocial(
    SocialAuthProvider provider,
  );

  Future<void> signOut();
}

/// Nghiệp vụ kiểm tra hợp lệ SĐT Việt Nam, mật khẩu, mã OTP 6 chữ số & chuẩn hóa số điện thoại.
final class AuthUseCases {
  const AuthUseCases(this._repository);

  final AuthRepository _repository;

  static final RegExp _vnPhoneRegex = RegExp(r'^(?:\+84|84|0)[35789]\d{8}$');
  static final RegExp _vnPhoneShortRegex = RegExp(r'^[35789]\d{8}$');
  static final RegExp _otpRegex = RegExp(r'^\d{6}$');

  static String? normalizeVietnamPhone(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[\s\-\.\(\)]'), '').trim();
    if (_vnPhoneRegex.hasMatch(cleaned)) {
      if (cleaned.startsWith('+84')) {
        return cleaned;
      }
      if (cleaned.startsWith('84')) {
        return '+$cleaned';
      }
      return '+84${cleaned.substring(1)}';
    }
    if (_vnPhoneShortRegex.hasMatch(cleaned)) {
      return '+84$cleaned';
    }
    return null;
  }

  /// Định dạng nhóm SĐT Việt Nam theo mẫu `xxxx xxx xxx` (VD: `0909 123 456`).
  static String formatVietnamPhoneDisplay(String raw) {
    final digitsOnly = raw.replaceAll(RegExp(r'\D'), '');
    final clamped = digitsOnly.length > 10
        ? digitsOnly.substring(0, 10)
        : digitsOnly;
    if (clamped.length <= 4) {
      return clamped;
    }
    if (clamped.length <= 7) {
      return '${clamped.substring(0, 4)} ${clamped.substring(4)}';
    }
    return '${clamped.substring(0, 4)} '
        '${clamped.substring(4, 7)} '
        '${clamped.substring(7)}';
  }

  static String maskPhone(String normalizedPhone) {
    if (normalizedPhone.length < 7) {
      return '***';
    }
    final prefix = normalizedPhone.substring(0, 4);
    final suffix = normalizedPhone.substring(normalizedPhone.length - 3);
    return '$prefix***$suffix';
  }

  static String? validatePassword(String password) {
    if (password.trim().length < 6) {
      return 'Mật khẩu cần tối thiểu 6 ký tự.';
    }
    return null;
  }

  static String? validateFullName(String fullName) {
    if (fullName.trim().length < 2) {
      return 'Vui lòng nhập họ và tên đầy đủ theo CCCD / GPLX.';
    }
    return null;
  }

  Future<Result<OtpChallenge>> requestOtp({
    required String rawPhone,
    required OtpChannel channel,
  }) async {
    final normalized = normalizeVietnamPhone(rawPhone);
    if (normalized == null) {
      return const FailureResult<OtpChallenge>(
        ValidationFailure(
          message: 'Số điện thoại Việt Nam không hợp lệ (VD: 0909 123 456).',
          code: 'INVALID_VN_PHONE',
        ),
      );
    }
    return _repository.requestOtp(phoneNumber: normalized, channel: channel);
  }

  Future<Result<AuthenticatedAccount>> verifyOtp({
    required String challengeId,
    required String otpCode,
    required String normalizedPhone,
  }) async {
    final trimmedOtp = otpCode.trim();
    if (!_otpRegex.hasMatch(trimmedOtp)) {
      return const FailureResult<AuthenticatedAccount>(
        ValidationFailure(
          message: 'Mã OTP phải gồm đúng 6 chữ số.',
          code: 'INVALID_OTP_FORMAT',
        ),
      );
    }
    if (challengeId.trim().isEmpty) {
      return const FailureResult<AuthenticatedAccount>(
        ValidationFailure(
          message: 'Vui lòng gửi mã OTP trước khi xác thực.',
          code: 'MISSING_CHALLENGE',
        ),
      );
    }
    return _repository.verifyOtp(
      challengeId: challengeId,
      otpCode: trimmedOtp,
      phoneNumber: normalizedPhone,
    );
  }

  Future<Result<AuthenticatedAccount>> signInWithPassword({
    required String rawPhone,
    required String password,
  }) async {
    final normalized = normalizeVietnamPhone(rawPhone);
    if (normalized == null) {
      return const FailureResult<AuthenticatedAccount>(
        ValidationFailure(
          message: 'Số điện thoại Việt Nam không hợp lệ (VD: 0909 123 456).',
          code: 'INVALID_VN_PHONE',
        ),
      );
    }
    final passwordError = validatePassword(password);
    if (passwordError != null) {
      return FailureResult<AuthenticatedAccount>(
        ValidationFailure(message: passwordError, code: 'INVALID_PASSWORD'),
      );
    }
    return _repository.signInWithPassword(
      phoneNumber: normalized,
      password: password,
    );
  }

  Future<Result<AuthenticatedAccount>> signInWithBiometric({
    required String biometricProofToken,
  }) async {
    if (biometricProofToken.trim().isEmpty) {
      return const FailureResult<AuthenticatedAccount>(
        UnauthorizedFailure(
          message: 'Không nhận được xác nhận sinh trắc học từ thiết bị.',
          code: 'EMPTY_BIOMETRIC_PROOF',
        ),
      );
    }
    return _repository.signInWithBiometric(
      biometricProofToken: biometricProofToken,
    );
  }

  Future<Result<OtpChallenge>> requestPasswordReset({
    required String rawPhone,
  }) async {
    final normalized = normalizeVietnamPhone(rawPhone);
    if (normalized == null) {
      return const FailureResult<OtpChallenge>(
        ValidationFailure(
          message: 'Vui lòng nhập số điện thoại Việt Nam hợp lệ để khôi phục.',
          code: 'INVALID_VN_PHONE',
        ),
      );
    }
    return _repository.requestPasswordReset(phoneNumber: normalized);
  }

  Future<Result<AuthenticatedAccount>> registerAccount(
    RegisterAccountCommand command,
  ) async {
    final nameError = validateFullName(command.fullName);
    if (nameError != null) {
      return FailureResult<AuthenticatedAccount>(
        ValidationFailure(message: nameError, code: 'INVALID_FULL_NAME'),
      );
    }
    final normalized = normalizeVietnamPhone(command.rawPhone);
    if (normalized == null) {
      return const FailureResult<AuthenticatedAccount>(
        ValidationFailure(
          message: 'Số điện thoại Việt Nam không hợp lệ (VD: 0909 123 456).',
          code: 'INVALID_VN_PHONE',
        ),
      );
    }
    final trimmedOtp = command.otpCode.trim();
    if (!_otpRegex.hasMatch(trimmedOtp)) {
      return const FailureResult<AuthenticatedAccount>(
        ValidationFailure(
          message: 'Vui lòng nhập đủ mã xác thực OTP gồm 6 chữ số.',
          code: 'INVALID_OTP_FORMAT',
        ),
      );
    }
    final passwordError = validatePassword(command.password);
    if (passwordError != null) {
      return FailureResult<AuthenticatedAccount>(
        ValidationFailure(message: passwordError, code: 'INVALID_PASSWORD'),
      );
    }
    if (!command.termsAccepted) {
      return const FailureResult<AuthenticatedAccount>(
        ValidationFailure(
          message: 'Vui lòng đồng ý với Điều khoản & Chính sách bảo mật của DRIVO trước khi đăng ký.',
          code: 'TERMS_NOT_ACCEPTED',
        ),
      );
    }
    return _repository.registerAccount(
      fullName: command.fullName.trim(),
      phoneNumber: normalized,
      challengeId: command.challengeId.trim().isEmpty
          ? 'otp_register_direct'
          : command.challengeId.trim(),
      otpCode: trimmedOtp,
      password: command.password,
      role: command.role,
    );
  }

  Future<Result<AuthenticatedAccount>> signInWithSocial(
    SocialAuthProvider provider,
  ) {
    return _repository.signInWithSocial(provider);
  }

  Future<void> signOut() => _repository.signOut();
}
