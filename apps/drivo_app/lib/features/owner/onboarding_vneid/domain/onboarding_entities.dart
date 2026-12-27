/// Trạng thái xác thực định danh người bán qua VNeID (Luật TMĐT 122/2025/QH15).
enum VneidVerificationStatus {
  notStarted('NOT_STARTED', 'Chưa xác thực VNeID'),
  pendingCallback('PENDING_CALLBACK', 'Đang chờ xác nhận từ VNeID'),
  verified('VERIFIED', 'Đã định danh người bán VNeID'),
  failed('FAILED', 'Xác thực VNeID không thành công');

  const VneidVerificationStatus(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Trạng thái hồ sơ Chủ xe trên nền tảng.
enum OwnerOnboardingStatus {
  notRegistered('NOT_REGISTERED', 'Chưa đăng ký Chủ xe'),
  pendingVneid('PENDING_VNEID', 'Chờ xác thực VNeID'),
  pendingReview('PENDING_REVIEW', 'Chờ hậu kiểm hồ sơ'),
  approved('APPROVED', 'Chủ xe đã được duyệt'),
  suspended('SUSPENDED', 'Tạm khóa tài khoản Chủ xe');

  const OwnerOnboardingStatus(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;

  static OwnerOnboardingStatus fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final value in OwnerOnboardingStatus.values) {
      if (value.apiValue == normalized) {
        return value;
      }
    }
    return OwnerOnboardingStatus.notRegistered;
  }
}

/// Tham số động cho luồng Trở thành Chủ xe & khóa đổi tài khoản ngân hàng (từ `SystemConfig`).
final class OwnerOnboardingPolicy {
  const OwnerOnboardingPolicy({required this.bankChangePayoutLockHours});

  /// Thời gian khóa chi trả khi đổi tài khoản ngân hàng nhận thu nhập (mặc định cấu hình 72h).
  final int bankChangePayoutLockHours;
}

/// Thông tin tài khoản ngân hàng chính chủ nhận thu nhập đối soát (qua TGTT).
final class OwnerBankAccount {
  const OwnerBankAccount({
    required this.bankCode,
    required this.bankName,
    required this.maskedAccountNumber,
    required this.accountHolderName,
    required this.matchesEkycName,
    required this.updatedAtUtc,
    this.payoutLockedUntilUtc,
  });

  final String bankCode;
  final String bankName;
  final String maskedAccountNumber;
  final String accountHolderName;
  final bool matchesEkycName;
  final DateTime updatedAtUtc;
  final DateTime? payoutLockedUntilUtc;

  OwnerBankAccount copyWith({
    String? bankCode,
    String? bankName,
    String? maskedAccountNumber,
    String? accountHolderName,
    bool? matchesEkycName,
    DateTime? updatedAtUtc,
    DateTime? payoutLockedUntilUtc,
  }) {
    return OwnerBankAccount(
      bankCode: bankCode ?? this.bankCode,
      bankName: bankName ?? this.bankName,
      maskedAccountNumber: maskedAccountNumber ?? this.maskedAccountNumber,
      accountHolderName: accountHolderName ?? this.accountHolderName,
      matchesEkycName: matchesEkycName ?? this.matchesEkycName,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      payoutLockedUntilUtc: payoutLockedUntilUtc ?? this.payoutLockedUntilUtc,
    );
  }
}

/// Hồ sơ định danh Chủ xe ("Trở thành Chủ xe" — Sprint 2).
final class OwnerOnboardingProfile {
  const OwnerOnboardingProfile({
    required this.userId,
    required this.ekycFullName,
    required this.ekycNfcVerified,
    required this.vneidStatus,
    required this.onboardingStatus,
    this.vneidVerifiedAtUtc,
    this.taxIdMasked,
    this.bankAccount,
    this.duplicateBankFlagged = false,
  });

  final String userId;
  final String ekycFullName;
  final bool ekycNfcVerified;
  final VneidVerificationStatus vneidStatus;
  final DateTime? vneidVerifiedAtUtc;
  final String? taxIdMasked;
  final OwnerOnboardingStatus onboardingStatus;
  final OwnerBankAccount? bankAccount;
  final bool duplicateBankFlagged;

  OwnerOnboardingProfile copyWith({
    String? ekycFullName,
    bool? ekycNfcVerified,
    VneidVerificationStatus? vneidStatus,
    DateTime? vneidVerifiedAtUtc,
    String? taxIdMasked,
    OwnerOnboardingStatus? onboardingStatus,
    OwnerBankAccount? bankAccount,
    bool? duplicateBankFlagged,
  }) {
    return OwnerOnboardingProfile(
      userId: userId,
      ekycFullName: ekycFullName ?? this.ekycFullName,
      ekycNfcVerified: ekycNfcVerified ?? this.ekycNfcVerified,
      vneidStatus: vneidStatus ?? this.vneidStatus,
      vneidVerifiedAtUtc: vneidVerifiedAtUtc ?? this.vneidVerifiedAtUtc,
      taxIdMasked: taxIdMasked ?? this.taxIdMasked,
      onboardingStatus: onboardingStatus ?? this.onboardingStatus,
      bankAccount: bankAccount ?? this.bankAccount,
      duplicateBankFlagged: duplicateBankFlagged ?? this.duplicateBankFlagged,
    );
  }
}

/// Kết quả xác thực lại sinh trắc học (`local_auth`) trước khi đổi tài khoản ngân hàng.
final class BiometricReauthResult {
  const BiometricReauthResult({
    required this.authenticated,
    this.proofToken,
    this.errorMessage,
  });

  final bool authenticated;
  final String? proofToken;
  final String? errorMessage;
}

/// Trạng thái khóa chi trả (mặc định cấu hình 72 giờ) sau khi đổi tài khoản ngân hàng.
final class PayoutLockStatus {
  const PayoutLockStatus({
    required this.isLocked,
    required this.remaining,
    this.unlocksAtUtc,
  });

  final bool isLocked;
  final Duration remaining;
  final DateTime? unlocksAtUtc;
}

/// Dữ liệu gửi đăng ký "Trở thành Chủ xe" (`POST /v1/ekyc/vneid-seller`).
final class SubmitVneidOnboardingInput {
  const SubmitVneidOnboardingInput({
    required this.vneidSessionToken,
    required this.taxId,
    required this.bankCode,
    required this.bankName,
    required this.bankAccountNumber,
    required this.bankAccountHolderName,
  });

  final String vneidSessionToken;
  final String taxId;
  final String bankCode;
  final String bankName;
  final String bankAccountNumber;
  final String bankAccountHolderName;
}

/// Dữ liệu yêu cầu đổi tài khoản ngân hàng chính chủ (`PUT /v1/users/me/bank-account`).
final class ChangeBankAccountInput {
  const ChangeBankAccountInput({
    required this.bankCode,
    required this.bankName,
    required this.accountNumber,
    required this.accountHolderName,
    required this.biometricReauthProof,
  });

  final String bankCode;
  final String bankName;
  final String accountNumber;
  final String accountHolderName;
  final String biometricReauthProof;
}
