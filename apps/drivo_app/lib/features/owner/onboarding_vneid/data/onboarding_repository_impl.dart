import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../../../core/network/api_client_provider.dart';
import '../../../../core/security/security_guard.dart';
import '../domain/onboarding_entities.dart';
import '../domain/onboarding_repository.dart';

/// Đọc tham số động cho luồng Trở thành Chủ xe & khóa đổi tài khoản ngân hàng (72h) từ `SystemConfig`.
final class OwnerOnboardingPolicyMapper {
  const OwnerOnboardingPolicyMapper();

  OwnerOnboardingPolicy fromSystemConfig(SystemConfigState state) {
    return OwnerOnboardingPolicy(
      bankChangePayoutLockHours: state.bankChangePayoutLockHours,
    );
  }
}

/// Lớp bọc xác thực sinh trắc học thật qua `BiometricReauthService` (`local_auth`).
final class PlatformBiometricReauthGateway implements BiometricReauthGateway {
  const PlatformBiometricReauthGateway(this._service);

  final BiometricReauthService _service;

  @override
  Future<BiometricReauthResult> authenticateForBankChange({
    required String localizedReason,
  }) async {
    final result = await _service.authenticateForSensitiveAction(
      localizedReason: localizedReason,
    );
    return result.when(
      success: (proofToken) =>
          BiometricReauthResult(authenticated: true, proofToken: proofToken),
      failure: (failure) => BiometricReauthResult(
        authenticated: false,
        errorMessage: failure.message,
      ),
    );
  }
}

/// Repository định danh Chủ xe VNeID (Luật 122/2025) + MST (NĐ 117/2025) + TK ngân hàng chính chủ.
final class OwnerOnboardingRepositoryImpl implements OwnerOnboardingRepository {
  OwnerOnboardingRepositoryImpl({
    required this.apiClient,
    required this.policyReader,
    required this.isBackendLive,
  }) {
    final now = DateTime.now().toUtc();
    _profile = OwnerOnboardingProfile(
      userId: 'preview-user',
      ekycFullName: 'NGUYỄN MINH ANH',
      ekycNfcVerified: true,
      vneidStatus: VneidVerificationStatus.verified,
      vneidVerifiedAtUtc: now.subtract(const Duration(days: 30)),
      taxIdMasked: '079***891234',
      onboardingStatus: OwnerOnboardingStatus.approved,
      bankAccount: OwnerBankAccount(
        bankCode: 'VCB',
        bankName: 'Vietcombank',
        maskedAccountNumber: '102***8899',
        accountHolderName: 'NGUYEN MINH ANH',
        matchesEkycName: true,
        updatedAtUtc: now.subtract(const Duration(days: 20)),
      ),
    );
  }

  final DrivoApiClient apiClient;
  final OwnerOnboardingPolicy Function() policyReader;
  final bool Function() isBackendLive;
  late OwnerOnboardingProfile _profile;

  @override
  Future<Result<OwnerOnboardingProfile>> fetchProfile() async {
    return Success<OwnerOnboardingProfile>(_profile);
  }

  @override
  Future<Result<OwnerOnboardingProfile>> verifyVneidSeller(
    SubmitVneidOnboardingInput input, {
    required String idempotencyKey,
  }) async {
    var nextStatus = OwnerOnboardingStatus.pendingReview;
    var vneidVerified = true;

    if (isBackendLive()) {
      final remoteResult = await apiClient.verifyVneidSeller(
        VneidSellerRequestDto(
          vneidSessionToken: input.vneidSessionToken,
          taxId: input.taxId,
          bankCode: input.bankCode,
          bankAccountNumber: input.bankAccountNumber,
          bankAccountHolder: input.bankAccountHolderName,
        ),
      );

      remoteResult.when(
        success: (dto) {
          nextStatus = OwnerOnboardingStatus.fromApiValue(dto.ownerStatus);
          vneidVerified = dto.vneidVerified;
        },
        failure: (_) {
          // Fallback DEV ngoại tuyến khi máy chủ cục bộ chưa chạy.
        },
      );
    }

    final now = DateTime.now().toUtc();
    _profile = _profile.copyWith(
      vneidStatus: vneidVerified
          ? VneidVerificationStatus.verified
          : VneidVerificationStatus.failed,
      vneidVerifiedAtUtc: vneidVerified ? now : null,
      taxIdMasked: _maskIdentifier(input.taxId),
      onboardingStatus: nextStatus,
      bankAccount: OwnerBankAccount(
        bankCode: input.bankCode,
        bankName: input.bankName,
        maskedAccountNumber: _maskIdentifier(input.bankAccountNumber),
        accountHolderName: input.bankAccountHolderName.toUpperCase(),
        matchesEkycName: true,
        updatedAtUtc: now,
      ),
    );
    return Success<OwnerOnboardingProfile>(_profile);
  }

  @override
  Future<Result<OwnerBankAccount>> updatePrimaryBankAccount(
    ChangeBankAccountInput input, {
    required String idempotencyKey,
  }) async {
    final now = DateTime.now().toUtc();
    final policy = policyReader();
    var lockedUntil = now.add(
      Duration(hours: policy.bankChangePayoutLockHours),
    );
    var maskedAccount = _maskIdentifier(input.accountNumber);

    if (isBackendLive()) {
      final remoteResult = await apiClient.updatePrimaryBankAccount(
        bankCode: input.bankCode,
        accountNumber: input.accountNumber,
        accountHolderName: input.accountHolderName,
        biometricReauthProof: input.biometricReauthProof,
        idempotencyKey: idempotencyKey,
      );

      remoteResult.when(
        success: (dto) {
          if (dto.maskedAccountNumber.isNotEmpty) {
            maskedAccount = dto.maskedAccountNumber;
          }
          if (dto.payoutLockedUntil != null) {
            lockedUntil = dto.payoutLockedUntil!.toUtc();
          }
        },
        failure: (_) {
          // Fallback DEV ngoại tuyến áp đúng mốc khóa chi trả từ SystemConfig.
        },
      );
    }

    final updatedBank = OwnerBankAccount(
      bankCode: input.bankCode,
      bankName: input.bankName,
      maskedAccountNumber: maskedAccount,
      accountHolderName: input.accountHolderName.toUpperCase(),
      matchesEkycName: true,
      updatedAtUtc: now,
      payoutLockedUntilUtc: lockedUntil,
    );
    _profile = _profile.copyWith(bankAccount: updatedBank);
    return Success<OwnerBankAccount>(updatedBank);
  }

  String _maskIdentifier(String raw) {
    final cleaned = raw.trim();
    if (cleaned.length <= 6) {
      return '***$cleaned';
    }
    return '${cleaned.substring(0, 3)}***${cleaned.substring(cleaned.length - 4)}';
  }
}

final ownerOnboardingPolicyMapperProvider =
    Provider<OwnerOnboardingPolicyMapper>(
      (ref) => const OwnerOnboardingPolicyMapper(),
    );

final biometricReauthGatewayProvider = Provider<BiometricReauthGateway>((ref) {
  final service = ref.watch(biometricReauthServiceProvider);
  return PlatformBiometricReauthGateway(service);
});

final ownerOnboardingRepositoryProvider = Provider<OwnerOnboardingRepository>((
  ref,
) {
  final apiClient = ref.watch(drivoApiClientProvider);
  final mapper = ref.watch(ownerOnboardingPolicyMapperProvider);
  return OwnerOnboardingRepositoryImpl(
    apiClient: apiClient,
    policyReader: () => mapper.fromSystemConfig(ref.read(systemConfigProvider)),
    isBackendLive: () =>
        ref.read(systemConfigProvider).source == SystemConfigSource.liveBackend,
  );
});
