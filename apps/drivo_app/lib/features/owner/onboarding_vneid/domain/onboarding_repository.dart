import 'package:drivo_core/drivo_core.dart';

import 'onboarding_entities.dart';

/// Cổng trừu tượng xác thực sinh trắc học (`local_auth` wrapper ở tầng `data/`).
abstract interface class BiometricReauthGateway {
  Future<BiometricReauthResult> authenticateForBankChange({
    required String localizedReason,
  });
}

/// Hợp đồng truy xuất & cập nhật hồ sơ định danh Chủ xe (VNeID + MST + TK chính chủ).
abstract interface class OwnerOnboardingRepository {
  Future<Result<OwnerOnboardingProfile>> fetchProfile();

  Future<Result<OwnerOnboardingProfile>> verifyVneidSeller(
    SubmitVneidOnboardingInput input, {
    required String idempotencyKey,
  });

  Future<Result<OwnerBankAccount>> updatePrimaryBankAccount(
    ChangeBankAccountInput input, {
    required String idempotencyKey,
  });
}
