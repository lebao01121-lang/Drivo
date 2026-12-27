import 'package:drivo_core/drivo_core.dart';

import '../../fleet/domain/fleet_role.dart';
import 'onboarding_entities.dart';
import 'onboarding_repository.dart';

/// Chuẩn hóa & kiểm tra khớp chính xác tên chủ tài khoản ngân hàng với họ tên eKYC CCCD,
/// đồng thời kiểm tra định dạng Mã số thuế / Số định danh cá nhân (NĐ 117/2025).
final class ValidateOwnerOnboardingUseCase {
  const ValidateOwnerOnboardingUseCase();

  /// Chuẩn hóa chuỗi tiếng Việt không phân biệt hoa/thường, bỏ dấu & khoảng trắng thừa
  /// để so khớp chính xác tên in trên thẻ ngân hàng với họ tên eKYC NFC CCCD.
  String normalizeVietnameseName(String raw) {
    final lower = raw.trim().toLowerCase();
    final collapsed = lower.replaceAll(RegExp(r'\s+'), ' ');
    final buffer = StringBuffer();
    for (final rune in collapsed.runes) {
      final char = String.fromCharCode(rune);
      buffer.write(_diacriticMap[char] ?? char);
    }
    return buffer.toString().toUpperCase();
  }

  /// Trả về `true` khi tên chủ tài khoản ngân hàng trùng khớp hoàn toàn họ tên eKYC.
  bool doesBankHolderMatchEkyc({
    required String ekycFullName,
    required String bankAccountHolderName,
  }) {
    final left = normalizeVietnameseName(ekycFullName);
    final right = normalizeVietnameseName(bankAccountHolderName);
    return left.isNotEmpty && left == right;
  }

  /// Kiểm tra định dạng MST cá nhân/doanh nghiệp (10 số hoặc `10-3` số) hoặc CCCD 12 số.
  bool isValidTaxId(String raw) {
    final trimmed = raw.trim();
    return RegExp(r'^(\d{10}(-\d{3})?|\d{12})$').hasMatch(trimmed);
  }

  /// Kiểm tra toàn bộ điều kiện trước khi gửi hồ sơ "Trở thành Chủ xe" lên server.
  Result<void> validateSubmission({
    required OwnerOnboardingProfile currentProfile,
    required SubmitVneidOnboardingInput input,
  }) {
    if (!currentProfile.ekycNfcVerified) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'EKYC_NFC_REQUIRED',
          message: 'Bạn cần hoàn tất định danh eKYC đọc chip NFC CCCD trước khi đăng ký Chủ xe.',
        ),
      );
    }

    if (input.vneidSessionToken.trim().length < 8) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'VNEID_VERIFICATION_REQUIRED',
          message: 'Bắt buộc xác thực định danh người bán qua VNeID theo Luật TMĐT 122/2025.',
        ),
      );
    }

    if (!isValidTaxId(input.taxId)) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'TAX_ID_INVALID',
          message: 'Mã số thuế (10 chữ số) hoặc số định danh cá nhân CCCD (12 chữ số) không hợp lệ.',
        ),
      );
    }

    if (input.bankCode.trim().isEmpty ||
        input.bankAccountNumber.trim().length < 6) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'BANK_ACCOUNT_INVALID',
          message: 'Vui lòng chọn ngân hàng và nhập số tài khoản hợp lệ.',
        ),
      );
    }

    if (!doesBankHolderMatchEkyc(
      ekycFullName: currentProfile.ekycFullName,
      bankAccountHolderName: input.bankAccountHolderName,
    )) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'BANK_HOLDER_MISMATCH_EKYC',
          message: 'Tên chủ tài khoản ngân hàng phải trùng khớp hoàn toàn với họ tên định danh eKYC.',
        ),
      );
    }

    return const Success<void>(null);
  }

  static const Map<String, String> _diacriticMap = <String, String>{
    'à': 'a',
    'á': 'a',
    'ạ': 'a',
    'ả': 'a',
    'ã': 'a',
    'â': 'a',
    'ầ': 'a',
    'ấ': 'a',
    'ậ': 'a',
    'ẩ': 'a',
    'ẫ': 'a',
    'ă': 'a',
    'ằ': 'a',
    'ắ': 'a',
    'ặ': 'a',
    'ẳ': 'a',
    'ẵ': 'a',
    'è': 'e',
    'é': 'e',
    'ẹ': 'e',
    'ẻ': 'e',
    'ẽ': 'e',
    'ê': 'e',
    'ề': 'e',
    'ế': 'e',
    'ệ': 'e',
    'ể': 'e',
    'ễ': 'e',
    'ì': 'i',
    'í': 'i',
    'ị': 'i',
    'ỉ': 'i',
    'ĩ': 'i',
    'ò': 'o',
    'ó': 'o',
    'ọ': 'o',
    'ỏ': 'o',
    'õ': 'o',
    'ô': 'o',
    'ồ': 'o',
    'ố': 'o',
    'ộ': 'o',
    'ổ': 'o',
    'ỗ': 'o',
    'ơ': 'o',
    'ờ': 'o',
    'ớ': 'o',
    'ợ': 'o',
    'ở': 'o',
    'ỡ': 'o',
    'ù': 'u',
    'ú': 'u',
    'ụ': 'u',
    'ủ': 'u',
    'ũ': 'u',
    'ư': 'u',
    'ừ': 'u',
    'ứ': 'u',
    'ự': 'u',
    'ử': 'u',
    'ữ': 'u',
    'ỳ': 'y',
    'ý': 'y',
    'ỵ': 'y',
    'ỷ': 'y',
    'ỹ': 'y',
    'đ': 'd',
  };
}

/// Đánh giá trạng thái khóa chi trả 72 giờ (tham số động từ `SystemConfig`) khi đổi TK ngân hàng.
final class EvaluatePayoutLockUseCase {
  const EvaluatePayoutLockUseCase();

  PayoutLockStatus call({
    required DateTime? payoutLockedUntilUtc,
    required DateTime serverNowUtc,
  }) {
    if (payoutLockedUntilUtc == null) {
      return const PayoutLockStatus(isLocked: false, remaining: Duration.zero);
    }
    final remaining = payoutLockedUntilUtc.toUtc().difference(
      serverNowUtc.toUtc(),
    );
    if (remaining <= Duration.zero) {
      return PayoutLockStatus(
        isLocked: false,
        remaining: Duration.zero,
        unlocksAtUtc: payoutLockedUntilUtc.toUtc(),
      );
    }
    return PayoutLockStatus(
      isLocked: true,
      remaining: remaining,
      unlocksAtUtc: payoutLockedUntilUtc.toUtc(),
    );
  }

  /// Tính mốc mở khóa chi trả mới theo cấu hình `policy.bankChangePayoutLockHours`.
  DateTime computeNextUnlockUtc({
    required DateTime changedAtUtc,
    required OwnerOnboardingPolicy policy,
  }) {
    return changedAtUtc.toUtc().add(
      Duration(hours: policy.bankChangePayoutLockHours),
    );
  }
}

/// Luồng đổi tài khoản ngân hàng chính chủ: chặn `FLEET_STAFF`, bắt buộc sinh trắc `local_auth`,
/// đối chiếu khớp chính xác tên eKYC và kích hoạt khóa chi trả theo `SystemConfig` (72h).
final class ChangePrimaryBankAccountUseCase {
  const ChangePrimaryBankAccountUseCase({
    required this.repository,
    required this.biometricGateway,
    this.permissionPolicy = const FleetPermissionPolicy(),
    this.validator = const ValidateOwnerOnboardingUseCase(),
  });

  final OwnerOnboardingRepository repository;
  final BiometricReauthGateway biometricGateway;
  final FleetPermissionPolicy permissionPolicy;
  final ValidateOwnerOnboardingUseCase validator;

  Future<Result<OwnerBankAccount>> call({
    required FleetMemberRole actorRole,
    required OwnerOnboardingProfile profile,
    required String bankCode,
    required String bankName,
    required String accountNumber,
    required String accountHolderName,
    required String idempotencyKey,
  }) async {
    final permission = permissionPolicy.assertAuthorized(
      actorRole,
      OwnerModuleCapability.manageBankSettings,
      customMessage: 'Nhân viên giao nhận (FLEET_STAFF) không có quyền thay đổi tài khoản ngân hàng nhận thu nhập.',
    );
    if (permission.isFailure) {
      return permission.map((_) => throw StateError('Unreachable'));
    }

    if (bankCode.trim().isEmpty || accountNumber.trim().length < 6) {
      return const FailureResult<OwnerBankAccount>(
        ValidationFailure(
          code: 'BANK_ACCOUNT_INVALID',
          message: 'Vui lòng nhập đầy đủ mã ngân hàng và số tài khoản hợp lệ.',
        ),
      );
    }

    if (!validator.doesBankHolderMatchEkyc(
      ekycFullName: profile.ekycFullName,
      bankAccountHolderName: accountHolderName,
    )) {
      return const FailureResult<OwnerBankAccount>(
        ValidationFailure(
          code: 'BANK_HOLDER_MISMATCH_EKYC',
          message: 'Tên chủ tài khoản mới bắt buộc trùng khớp hoàn toàn với họ tên eKYC của Chủ xe.',
        ),
      );
    }

    final reauth = await biometricGateway.authenticateForBankChange(
      localizedReason: 'Xác thực sinh trắc học để thay đổi tài khoản ngân hàng nhận thu nhập đối soát.',
    );
    if (!reauth.authenticated ||
        reauth.proofToken == null ||
        reauth.proofToken!.isEmpty) {
      return FailureResult<OwnerBankAccount>(
        ValidationFailure(
          code: 'BIOMETRIC_REAUTH_REQUIRED',
          message: reauth.errorMessage ?? 'Xác thực sinh trắc học không thành công. Không thể đổi tài khoản ngân hàng.',
        ),
      );
    }

    return repository.updatePrimaryBankAccount(
      ChangeBankAccountInput(
        bankCode: bankCode.trim(),
        bankName: bankName.trim(),
        accountNumber: accountNumber.trim(),
        accountHolderName: accountHolderName.trim(),
        biometricReauthProof: reauth.proofToken!,
      ),
      idempotencyKey: idempotencyKey,
    );
  }
}
