import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

/// Điều kiện chặn xóa tài khoản theo Luật 91/2025 & chính sách App Store (`lotrinh.md` §3.1).
@immutable
final class AccountDeletionContext {
  const AccountDeletionContext({
    required this.hasActiveTrip,
    required this.hasOpenDispute,
    required this.reconciliationBalanceVnd,
  });

  final bool hasActiveTrip;
  final bool hasOpenDispute;
  final int reconciliationBalanceVnd;

  bool get hasNegativeBalance => reconciliationBalanceVnd < 0;
}

@immutable
final class AccountDeletionResult {
  const AccountDeletionResult({
    required this.anonymized,
    required this.archivedStatutoryRecords,
    this.blockingReasonVi,
  });

  final bool anonymized;
  final bool archivedStatutoryRecords;
  final String? blockingReasonVi;
}

abstract interface class ProfileSettingsRepository {
  Future<Result<AccountDeletionResult>> requestAccountDeletion(
    AccountDeletionContext context,
  );
}

/// Nghiệp vụ đánh giá quyền xóa tài khoản trong app:
/// chặn khi còn chuyến đang chạy, tranh chấp mở hoặc số dư đối soát âm;
/// giữ lưu trữ khoá hồ sơ thuế/hợp đồng theo luật định.
final class RequestAccountDeletionUseCase {
  const RequestAccountDeletionUseCase(this._repository);

  final ProfileSettingsRepository _repository;

  Future<Result<AccountDeletionResult>> execute(
    AccountDeletionContext context,
  ) {
    if (context.hasActiveTrip) {
      return Future<Result<AccountDeletionResult>>.value(
        const FailureResult<AccountDeletionResult>(
          ValidationFailure(
            message: 'Không thể xóa tài khoản khi vẫn còn chuyến thuê xe đang diễn ra hoặc chờ bàn giao.',
            code: 'DELETE_BLOCKED_ACTIVE_TRIP',
          ),
        ),
      );
    }
    if (context.hasOpenDispute) {
      return Future<Result<AccountDeletionResult>>.value(
        const FailureResult<AccountDeletionResult>(
          ValidationFailure(
            message: 'Không thể xóa tài khoản khi vẫn còn tranh chấp hư hại hoặc khiếu nại chưa khép lại.',
            code: 'DELETE_BLOCKED_OPEN_DISPUTE',
          ),
        ),
      );
    }
    if (context.hasNegativeBalance) {
      return Future<Result<AccountDeletionResult>>.value(
        const FailureResult<AccountDeletionResult>(
          ValidationFailure(
            message: 'Không thể xóa tài khoản khi Số dư đối soát đang âm. Vui lòng hoàn tất đối soát nghĩa vụ.',
            code: 'DELETE_BLOCKED_NEGATIVE_BALANCE',
          ),
        ),
      );
    }
    return _repository.requestAccountDeletion(context);
  }
}
