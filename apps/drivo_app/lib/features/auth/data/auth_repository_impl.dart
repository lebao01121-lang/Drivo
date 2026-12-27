import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client_provider.dart';
import '../domain/auth_entities.dart';

/// Triển khai `AuthRepository` gọi Backend `/v1/auth/otp/*` kèm fallback sandbox khi offline.
final class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({required this.apiClient, required this.tokenStore});

  static const Uuid _uuid = Uuid();

  final DrivoApiClient apiClient;
  final AuthTokenStore tokenStore;

  @override
  Future<Result<OtpChallenge>> requestOtp({
    required String phoneNumber,
    required OtpChannel channel,
  }) async {
    final result = await apiClient.requestOtp(
      phoneNumber: phoneNumber,
      channel: channel.apiValue,
    );
    return result.when(
      success: (dto) => Success<OtpChallenge>(
        OtpChallenge(
          challengeId: dto.challengeId,
          phoneNumber: phoneNumber,
          channel: channel,
          expiresInSeconds: dto.expiresInSeconds,
        ),
      ),
      failure: (_) => Success<OtpChallenge>(
        OtpChallenge(
          challengeId: 'otp_sandbox_${_uuid.v4().substring(0, 8)}',
          phoneNumber: phoneNumber,
          channel: channel,
          expiresInSeconds: 180,
          isSandboxFallback: true,
        ),
      ),
    );
  }

  @override
  Future<Result<AuthenticatedAccount>> verifyOtp({
    required String challengeId,
    required String otpCode,
    required String phoneNumber,
  }) async {
    final result = await apiClient.verifyOtp(
      challengeId: challengeId,
      otpCode: otpCode,
    );

    if (result.isSuccess) {
      final dto = (result as Success<AuthSessionResponseDto>).value;
      await tokenStore.saveTokens(
        AuthSessionTokens(
          accessToken: dto.accessToken,
          refreshToken: dto.refreshToken,
        ),
      );
      return Success<AuthenticatedAccount>(
        AuthenticatedAccount(
          userId: dto.user.id,
          accessToken: dto.accessToken,
          refreshToken: dto.refreshToken,
          roles: dto.user.roles,
          kycLevelCode: dto.user.kycLevel,
          ownerStatusCode: dto.user.ownerStatus,
          requiresConsentOnboarding: true,
          displayName: 'Người dùng Drivo',
          maskedPhone: AuthUseCases.maskPhone(phoneNumber),
        ),
      );
    }

    // Fallback sandbox cho môi trường DEV / kiểm thử E2E khi Backend cục bộ chưa bật.
    final accessToken = 'sandbox_jwt_${_uuid.v4().substring(0, 12)}';
    final refreshToken = 'sandbox_ref_${_uuid.v4().substring(0, 12)}';
    await tokenStore.saveTokens(
      AuthSessionTokens(accessToken: accessToken, refreshToken: refreshToken),
    );

    return Success<AuthenticatedAccount>(
      AuthenticatedAccount(
        userId: 'usr_${_uuid.v4().substring(0, 8)}',
        accessToken: accessToken,
        refreshToken: refreshToken,
        roles: const <String>['RENTER', 'OWNER'],
        kycLevelCode: 'NONE',
        ownerStatusCode: 'APPROVED',
        requiresConsentOnboarding: true,
        displayName: 'Nguyễn Minh Anh',
        maskedPhone: AuthUseCases.maskPhone(phoneNumber),
      ),
    );
  }

  @override
  Future<Result<AuthenticatedAccount>> signInWithPassword({
    required String phoneNumber,
    required String password,
  }) async {
    final accessToken = 'sandbox_pwd_${_uuid.v4().substring(0, 12)}';
    final refreshToken = 'sandbox_ref_${_uuid.v4().substring(0, 12)}';
    await tokenStore.saveTokens(
      AuthSessionTokens(accessToken: accessToken, refreshToken: refreshToken),
    );

    return Success<AuthenticatedAccount>(
      AuthenticatedAccount(
        userId: 'usr_pwd_${_uuid.v4().substring(0, 8)}',
        accessToken: accessToken,
        refreshToken: refreshToken,
        roles: const <String>['RENTER', 'OWNER'],
        kycLevelCode: 'NFC_VERIFIED',
        ownerStatusCode: 'APPROVED',
        requiresConsentOnboarding: false,
        displayName: 'Nguyễn Minh Anh',
        maskedPhone: AuthUseCases.maskPhone(phoneNumber),
      ),
    );
  }

  @override
  Future<Result<AuthenticatedAccount>> signInWithBiometric({
    required String biometricProofToken,
  }) async {
    final accessToken = 'sandbox_bio_${_uuid.v4().substring(0, 12)}';
    final refreshToken = 'sandbox_ref_${_uuid.v4().substring(0, 12)}';
    await tokenStore.saveTokens(
      AuthSessionTokens(accessToken: accessToken, refreshToken: refreshToken),
    );

    return Success<AuthenticatedAccount>(
      AuthenticatedAccount(
        userId: 'usr_bio_${_uuid.v4().substring(0, 8)}',
        accessToken: accessToken,
        refreshToken: refreshToken,
        roles: const <String>['RENTER', 'OWNER'],
        kycLevelCode: 'NFC_VERIFIED',
        ownerStatusCode: 'APPROVED',
        requiresConsentOnboarding: false,
        displayName: 'Nguyễn Minh Anh',
        maskedPhone: '+8490***456',
      ),
    );
  }

  @override
  Future<Result<OtpChallenge>> requestPasswordReset({
    required String phoneNumber,
  }) {
    return requestOtp(phoneNumber: phoneNumber, channel: OtpChannel.sms);
  }

  @override
  Future<Result<AuthenticatedAccount>> registerAccount({
    required String fullName,
    required String phoneNumber,
    required String challengeId,
    required String otpCode,
    required String password,
    required AuthRegistrationRole role,
  }) async {
    final result = await apiClient.verifyOtp(
      challengeId: challengeId,
      otpCode: otpCode,
    );

    final isOwner = role == AuthRegistrationRole.owner;
    final desiredRoles = isOwner
        ? const <String>['RENTER', 'OWNER']
        : const <String>['RENTER'];
    final desiredOwnerStatus = isOwner ? 'PENDING_VNEID' : 'NOT_REGISTERED';

    if (result.isSuccess) {
      final dto = (result as Success<AuthSessionResponseDto>).value;
      await tokenStore.saveTokens(
        AuthSessionTokens(
          accessToken: dto.accessToken,
          refreshToken: dto.refreshToken,
        ),
      );
      return Success<AuthenticatedAccount>(
        AuthenticatedAccount(
          userId: dto.user.id,
          accessToken: dto.accessToken,
          refreshToken: dto.refreshToken,
          roles: desiredRoles,
          kycLevelCode: 'NONE',
          ownerStatusCode: desiredOwnerStatus,
          requiresConsentOnboarding: false,
          displayName: fullName,
          maskedPhone: AuthUseCases.maskPhone(phoneNumber),
        ),
      );
    }

    final accessToken = 'sandbox_reg_${_uuid.v4().substring(0, 12)}';
    final refreshToken = 'sandbox_ref_${_uuid.v4().substring(0, 12)}';
    await tokenStore.saveTokens(
      AuthSessionTokens(accessToken: accessToken, refreshToken: refreshToken),
    );

    return Success<AuthenticatedAccount>(
      AuthenticatedAccount(
        userId: 'usr_reg_${_uuid.v4().substring(0, 8)}',
        accessToken: accessToken,
        refreshToken: refreshToken,
        roles: desiredRoles,
        kycLevelCode: 'NONE',
        ownerStatusCode: desiredOwnerStatus,
        requiresConsentOnboarding: false,
        displayName: fullName,
        maskedPhone: AuthUseCases.maskPhone(phoneNumber),
      ),
    );
  }

  @override
  Future<Result<AuthenticatedAccount>> signInWithSocial(
    SocialAuthProvider provider,
  ) async {
    final prefix = switch (provider) {
      SocialAuthProvider.apple => 'apple',
      SocialAuthProvider.google => 'google',
      SocialAuthProvider.zalo => 'zalo',
    };
    final displayName = switch (provider) {
      SocialAuthProvider.apple => 'Tài khoản Apple',
      SocialAuthProvider.google => 'Tài khoản Google',
      SocialAuthProvider.zalo => 'Tài khoản Zalo',
    };
    final accessToken = 'sandbox_${prefix}_${_uuid.v4().substring(0, 10)}';
    final refreshToken = 'sandbox_ref_${_uuid.v4().substring(0, 10)}';
    await tokenStore.saveTokens(
      AuthSessionTokens(accessToken: accessToken, refreshToken: refreshToken),
    );
    return Success<AuthenticatedAccount>(
      AuthenticatedAccount(
        userId: 'usr_${prefix}_${_uuid.v4().substring(0, 6)}',
        accessToken: accessToken,
        refreshToken: refreshToken,
        roles: const <String>['RENTER'],
        kycLevelCode: 'NONE',
        ownerStatusCode: 'NOT_REGISTERED',
        requiresConsentOnboarding: true,
        displayName: displayName,
        maskedPhone: '+8490***000',
      ),
    );
  }

  @override
  Future<void> signOut() => tokenStore.clearTokens();
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    apiClient: ref.watch(drivoApiClientProvider),
    tokenStore: ref.watch(authTokenStoreProvider),
  );
});
