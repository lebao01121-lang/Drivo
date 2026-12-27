import 'package:drivo_core/drivo_core.dart';

import '../../fleet/domain/fleet_role.dart';
import 'earnings_entities.dart';

/// Bộ tính chuẩn cây phân bổ Thu nhập Chủ xe theo BRS §5.1 & NĐ 117/2025 (VND nguyên, không hard-code).
final class ComputeOwnerTripSettlementUseCase {
  const ComputeOwnerTripSettlementUseCase();

  TripEarningsStatement call({
    required String bookingId,
    required String vehicleTitle,
    required String tripPeriodLabel,
    required DateTime completedAtUtc,
    required Money rentalBase,
    required Money deliveryFee,
    required OwnerTrustTier trustTier,
    required OwnerEarningsPolicy policy,
    required Money existingNegativeBalance,
    required TripPayoutStatus payoutStatus,
  }) {
    final ownerGrossVnd = rentalBase.amount + deliveryFee.amount;
    final vatWithheldVnd = (ownerGrossVnd * policy.vatRate).round();
    final pitWithheldVnd = (ownerGrossVnd * policy.pitRate).round();
    final totalTaxVnd = vatWithheldVnd + pitWithheldVnd;

    final commissionVnd = (rentalBase.amount * policy.ownerCommissionRate)
        .round();

    final reserveRate = policy.reserveRateFor(trustTier);
    final rawReserveVnd = (ownerGrossVnd * reserveRate).round();
    final reserveHeldVnd = rawReserveVnd > policy.reserveCap.amount
        ? policy.reserveCap.amount
        : rawReserveVnd;

    final preOffsetNetVnd =
        ownerGrossVnd - totalTaxVnd - commissionVnd - reserveHeldVnd;
    final positiveNegativeBalance = existingNegativeBalance.amount > 0
        ? existingNegativeBalance.amount
        : 0;
    final offsetAppliedVnd = preOffsetNetVnd > 0
        ? (positiveNegativeBalance < preOffsetNetVnd
              ? positiveNegativeBalance
              : preOffsetNetVnd)
        : 0;

    final netPayoutVnd = preOffsetNetVnd - offsetAppliedVnd;
    final reserveReleaseAtUtc = completedAtUtc.toUtc().add(
      Duration(days: policy.reserveHoldDaysFor(trustTier)),
    );
    final payoutScheduledUtc = completedAtUtc.toUtc().add(
      Duration(hours: policy.settlementWindowHours + 24),
    );

    return TripEarningsStatement(
      bookingId: bookingId,
      vehicleTitle: vehicleTitle,
      tripPeriodLabel: tripPeriodLabel,
      completedAtUtc: completedAtUtc.toUtc(),
      rentalBase: rentalBase,
      deliveryFee: deliveryFee,
      ownerGross: Money.vnd(ownerGrossVnd),
      platformCommission: Money.vnd(commissionVnd),
      vatWithheld: Money.vnd(vatWithheldVnd),
      pitWithheld: Money.vnd(pitWithheldVnd),
      taxWithheldTotal: Money.vnd(totalTaxVnd),
      rollingReserveHeld: Money.vnd(reserveHeldVnd),
      rollingReserveReleaseAtUtc: reserveReleaseAtUtc,
      negativeBalanceOffset: Money.vnd(offsetAppliedVnd),
      netPayout: Money.vnd(netPayoutVnd),
      payoutStatus: payoutStatus,
      payoutScheduledDateUtc: payoutScheduledUtc,
    );
  }
}

/// Kiểm soát quyền truy cập màn hình Thu nhập & Chứng từ thuế (chặn hoàn toàn `FLEET_STAFF`).
final class CheckEarningsAccessUseCase {
  const CheckEarningsAccessUseCase({
    this.permissionPolicy = const FleetPermissionPolicy(),
  });

  final FleetPermissionPolicy permissionPolicy;

  Result<void> call(FleetMemberRole actorRole) {
    return permissionPolicy.assertAuthorized(
      actorRole,
      OwnerModuleCapability.viewEarningsAndTax,
      customMessage: 'Nhân viên giao nhận (FLEET_STAFF) không được xem Thu nhập chờ thanh toán, Số dư đối soát hoặc chứng từ thuế.',
    );
  }
}
