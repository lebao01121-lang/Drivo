import 'package:drivo_core/drivo_core.dart';

import '../../fleet/domain/fleet_role.dart';
import 'holiday_deposit_entities.dart';

/// Kiểm tra điều kiện mở lịch Lễ Tết dựa trên Ký quỹ cam kết đang giữ tại TGTT (BR-02).
final class EvaluateHolidayAvailabilityUseCase {
  const EvaluateHolidayAvailabilityUseCase({
    this.permissionPolicy = const FleetPermissionPolicy(),
  });

  final FleetPermissionPolicy permissionPolicy;

  HolidayCalendarEligibility evaluate({
    required HolidayCommitmentDeposit deposit,
    required HolidayDepositPolicy policy,
  }) {
    final requiredAmount = policy.requiredTotalForVehicles(
      deposit.vehicleCount,
    );
    final remainingShortfallVnd =
        requiredAmount.amount - deposit.heldAmount.amount;

    if (deposit.status == HolidayDepositStatus.activeHeldAtTgtt &&
        remainingShortfallVnd <= 0) {
      return const HolidayCalendarEligibility(
        canOpenHolidayCalendar: true,
        shortfallAmount: Money.zero,
        reasonMessage: 'Ký quỹ cam kết Lễ Tết đã được TGTT xác nhận — đủ điều kiện mở lịch Lễ Tết.',
      );
    }

    if (deposit.status == HolidayDepositStatus.pendingIpn) {
      return HolidayCalendarEligibility(
        canOpenHolidayCalendar: false,
        shortfallAmount: Money.vnd(
          remainingShortfallVnd > 0 ? remainingShortfallVnd : 0,
        ),
        reasonMessage: 'Đang chờ xác nhận IPN từ tổ chức TGTT. Lịch Lễ Tết sẽ mở ngay khi tiền ký quỹ được ghi nhận.',
      );
    }

    final shortfall = Money.vnd(
      remainingShortfallVnd > 0 ? remainingShortfallVnd : requiredAmount.amount,
    );
    return HolidayCalendarEligibility(
      canOpenHolidayCalendar: false,
      shortfallAmount: shortfall,
      reasonMessage:
          'Cần ký quỹ tối thiểu ${requiredAmount.format()} tại đối tác TGTT (còn thiếu ${shortfall.format()}) để mở lịch Lễ Tết theo BR-02.',
    );
  }

  /// Kiểm tra toàn bộ điều kiện trước khi cho phép bật/tắt mở lịch Lễ Tết.
  Result<void> assertCanToggleHolidayCalendar({
    required HolidayCommitmentDeposit deposit,
    required HolidayDepositPolicy policy,
    required FleetMemberRole actorRole,
    required bool open,
  }) {
    final auth = permissionPolicy.assertAuthorized(
      actorRole,
      OwnerModuleCapability.manageHolidayDeposit,
      customMessage: 'Nhân viên giao nhận (FLEET_STAFF) không có quyền quản lý Ký quỹ cam kết Lễ Tết.',
    );
    if (auth.isFailure) {
      return auth;
    }

    if (!open) {
      return const Success<void>(null);
    }

    final eligibility = evaluate(deposit: deposit, policy: policy);
    if (!eligibility.canOpenHolidayCalendar) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'HOLIDAY_DEPOSIT_REQUIRED',
          message: eligibility.reasonMessage,
        ),
      );
    }

    return const Success<void>(null);
  }

  /// Kiểm tra điều kiện hoàn trả ký quỹ sau khi kết thúc đợt Lễ Tết.
  Result<void> assertCanRequestRefund({
    required HolidayCommitmentDeposit deposit,
    required FleetMemberRole actorRole,
    required DateTime serverNowUtc,
  }) {
    final auth = permissionPolicy.assertAuthorized(
      actorRole,
      OwnerModuleCapability.manageHolidayDeposit,
      customMessage: 'Nhân viên giao nhận (FLEET_STAFF) không có quyền yêu cầu hoàn Ký quỹ Lễ Tết.',
    );
    if (auth.isFailure) {
      return auth;
    }

    if (deposit.status != HolidayDepositStatus.activeHeldAtTgtt &&
        deposit.status != HolidayDepositStatus.partiallyDeducted) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'HOLIDAY_DEPOSIT_NOT_REFUNDABLE',
          message: 'Khoản ký quỹ hiện không ở trạng thái có thể hoàn trả.',
        ),
      );
    }

    final eligibleAt = deposit.releaseEligibleAtUtc;
    if (eligibleAt != null &&
        serverNowUtc.toUtc().isBefore(eligibleAt.toUtc())) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'HOLIDAY_RELEASE_WINDOW_PENDING',
          message: 'Chưa đến ngày hoàn ký quỹ sau kỳ Lễ Tết để đảm bảo đối soát chuyến.',
        ),
      );
    }

    return const Success<void>(null);
  }
}
