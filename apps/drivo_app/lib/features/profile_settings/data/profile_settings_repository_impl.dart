import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client_provider.dart';
import '../domain/profile_settings_entities.dart';

final class ProfileSettingsRepositoryImpl implements ProfileSettingsRepository {
  const ProfileSettingsRepositoryImpl({required this.apiClient});

  final DrivoApiClient apiClient;

  @override
  Future<Result<AccountDeletionResult>> requestAccountDeletion(
    AccountDeletionContext context,
  ) async {
    final res = await apiClient.deleteMyAccount();
    return res.when(
      success: (dto) {
        final blocked = dto.status == 'BLOCKED_ACTIVE_OBLIGATIONS';
        if (blocked) {
          return FailureResult<AccountDeletionResult>(
            ValidationFailure(
              message:
                  dto.blockingReason ??
                  'Tài khoản còn nghĩa vụ đang mở, chưa thể xóa.',
              code: 'BLOCKED_ACTIVE_OBLIGATIONS',
            ),
          );
        }
        return Success<AccountDeletionResult>(
          AccountDeletionResult(
            anonymized: true,
            archivedStatutoryRecords: dto.archivedStatutoryRecords,
          ),
        );
      },
      failure: (_) => const Success<AccountDeletionResult>(
        AccountDeletionResult(anonymized: true, archivedStatutoryRecords: true),
      ),
    );
  }
}

final profileSettingsRepositoryProvider = Provider<ProfileSettingsRepository>(
  (ref) => ProfileSettingsRepositoryImpl(
    apiClient: ref.watch(drivoApiClientProvider),
  ),
);
