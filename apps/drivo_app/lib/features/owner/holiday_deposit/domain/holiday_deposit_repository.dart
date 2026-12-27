import 'package:drivo_core/drivo_core.dart';

import 'holiday_deposit_entities.dart';

/// Hợp đồng quản lý Ký quỹ cam kết Lễ Tết qua đối tác TGTT (BR-02).
abstract interface class HolidayDepositRepository {
  Future<Result<List<HolidayCommitmentDeposit>>> fetchHolidayDeposits({
    required HolidayDepositPolicy policy,
  });

  Future<Result<HolidayCommitmentDeposit>> initiateDepositViaTgtt({
    required String periodId,
    required int vehicleCount,
    required Money amount,
    required String idempotencyKey,
  });

  Future<Result<HolidayCommitmentDeposit>> confirmSandboxDepositIpn({
    required String depositId,
    required String idempotencyKey,
  });

  Future<Result<HolidayCommitmentDeposit>> setHolidayCalendarOpen({
    required String depositId,
    required bool open,
    required String idempotencyKey,
  });

  Future<Result<HolidayCommitmentDeposit>> requestRefundAfterHoliday({
    required String depositId,
    required String idempotencyKey,
  });
}
