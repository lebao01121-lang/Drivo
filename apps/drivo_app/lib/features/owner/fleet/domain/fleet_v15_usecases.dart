import 'package:drivo_core/drivo_core.dart';

import '../../team/domain/fleet_team_role.dart';
import 'fleet_v15_entities.dart';

/// Tính toán Báo cáo Lãi/Lỗ (P&L) theo từng xe bằng số nguyên VND (`Money`).
final class CalculateVehiclePnlUseCase {
  const CalculateVehiclePnlUseCase();

  VehiclePnlReport call({
    required VehiclePnlInput input,
    required FleetV15PolicyConfig policy,
  }) {
    final grossVnd =
        input.onPlatformRevenue.amount + input.offPlatformRevenue.amount;
    final commissionVnd =
        (input.onPlatformRevenue.amount * policy.ownerCommissionRate).round();
    final taxVnd = (input.onPlatformRevenue.amount * policy.withholdingTaxRate)
        .round();
    final operatingCostVnd =
        input.maintenanceCost.amount +
        input.inspectionCost.amount +
        input.insuranceCost.amount;
    final netProfitVnd = grossVnd - commissionVnd - taxVnd - operatingCostVnd;

    final utilizationPercent = input.availableDays <= 0
        ? 0.0
        : ((input.bookedDays / input.availableDays) * 100.0).clamp(0.0, 100.0);

    return VehiclePnlReport(
      vehicleId: input.vehicleId,
      vehicleTitle: input.vehicleTitle,
      licensePlate: input.licensePlate,
      branchName: input.branchName,
      periodLabel: input.periodLabel,
      onPlatformRevenue: input.onPlatformRevenue,
      offPlatformRevenue: input.offPlatformRevenue,
      totalGrossRevenue: Money.vnd(grossVnd),
      platformCommission: Money.vnd(commissionVnd),
      withholdingTaxNd117: Money.vnd(taxVnd),
      maintenanceCost: input.maintenanceCost,
      inspectionCost: input.inspectionCost,
      insuranceCost: input.insuranceCost,
      totalOperatingCosts: Money.vnd(operatingCostVnd),
      netProfit: Money.vnd(netProfitVnd),
      bookedDays: input.bookedDays,
      availableDays: input.availableDays,
      utilizationPercent: utilizationPercent,
      tripsCount: input.tripsCount,
      commissionRateApplied: policy.ownerCommissionRate,
      taxRateApplied: policy.withholdingTaxRate,
    );
  }
}

/// Đánh giá trạng thái gói Freemium có điều kiện (BR-12):
/// yêu cầu tỷ lệ mở lịch trên sàn đạt ngưỡng cấu hình và cam kết lịch Lễ Tết.
final class EvaluateConditionalFreemiumUseCase {
  const EvaluateConditionalFreemiumUseCase();

  FleetSaasPlanStatus call({
    required double platformOpenDaysPercent,
    required bool holidayCommitmentMet,
    required Money holidayDepositHeld,
    required bool subscribedToPro,
    required FleetV15PolicyConfig policy,
  }) {
    final openMet =
        platformOpenDaysPercent >= policy.freemiumMinOpenCalendarPercent;
    final freemiumEligible = openMet && holidayCommitmentMet;

    if (subscribedToPro) {
      return FleetSaasPlanStatus(
        tier: FleetSaasPlanTier.proFleet,
        platformOpenDaysPercent: platformOpenDaysPercent,
        requiredOpenDaysPercent: policy.freemiumMinOpenCalendarPercent,
        holidayCommitmentMet: holidayCommitmentMet,
        holidayDepositHeld: holidayDepositHeld,
        monthlyProFee: policy.proMonthlyFee,
        freemiumEligible: freemiumEligible,
        statusSummaryVi:
            'Đang sử dụng gói Mini-SaaS Pro (${policy.proMonthlyFee.format()}/tháng) đầy đủ báo cáo P&L & đa chi nhánh.',
        statusSummaryEn:
            'Active Mini-SaaS Pro (${policy.proMonthlyFee.format()}/month) with full P&L & multi-branch suite.',
      );
    }

    if (freemiumEligible) {
      return FleetSaasPlanStatus(
        tier: FleetSaasPlanTier.conditionalFreemium,
        platformOpenDaysPercent: platformOpenDaysPercent,
        requiredOpenDaysPercent: policy.freemiumMinOpenCalendarPercent,
        holidayCommitmentMet: true,
        holidayDepositHeld: holidayDepositHeld,
        monthlyProFee: policy.proMonthlyFee,
        freemiumEligible: true,
        statusSummaryVi:
            'Đạt chuẩn Freemium có điều kiện (mở lịch ${platformOpenDaysPercent.toStringAsFixed(0)}% ≥ ${policy.freemiumMinOpenCalendarPercent.toStringAsFixed(0)}% & đã cam kết Lễ Tết).',
        statusSummaryEn:
            'Eligible for Conditional Freemium (${platformOpenDaysPercent.toStringAsFixed(0)}% open calendar & holiday commitment active).',
      );
    }

    final reasonsVi = <String>[];
    final reasonsEn = <String>[];
    if (!openMet) {
      reasonsVi.add(
        'tỷ lệ mở lịch sàn ${platformOpenDaysPercent.toStringAsFixed(0)}% < ${policy.freemiumMinOpenCalendarPercent.toStringAsFixed(0)}%',
      );
      reasonsEn.add(
        'open calendar ${platformOpenDaysPercent.toStringAsFixed(0)}% < ${policy.freemiumMinOpenCalendarPercent.toStringAsFixed(0)}%',
      );
    }
    if (!holidayCommitmentMet) {
      reasonsVi.add('chưa hoàn tất ký quỹ cam kết Lễ Tết tại TGTT');
      reasonsEn.add('holiday commitment deposit not yet active');
    }

    return FleetSaasPlanStatus(
      tier: FleetSaasPlanTier.restrictedFreemium,
      platformOpenDaysPercent: platformOpenDaysPercent,
      requiredOpenDaysPercent: policy.freemiumMinOpenCalendarPercent,
      holidayCommitmentMet: holidayCommitmentMet,
      holidayDepositHeld: holidayDepositHeld,
      monthlyProFee: policy.proMonthlyFee,
      freemiumEligible: false,
      statusSummaryVi:
          'Chưa đạt điều kiện miễn phí Mini-SaaS: ${reasonsVi.join('; ')}.',
      statusSummaryEn:
          'Conditional Freemium requirements pending: ${reasonsEn.join('; ')}.',
    );
  }
}

/// Kiểm tra điều kiện ký Thỏa thuận Xử lý Dữ liệu điện tử (DPA — Luật 91/2025).
final class ValidateDpaSigningUseCase {
  const ValidateDpaSigningUseCase({
    this.rbacPolicy = const FleetTeamRbacPolicy(),
  });

  final FleetTeamRbacPolicy rbacPolicy;

  Result<void> call({
    required FleetTeamRole actorRole,
    required String signerFullName,
    required String otpCode,
  }) {
    final auth = rbacPolicy.assertAuthorized(
      actorRole: actorRole,
      capability: TeamCapability.manageDpaAndPrivateOrders,
      customMessage: 'Chỉ Chủ bãi xe (OWNER) mới được ký Thỏa thuận Xử lý Dữ liệu (DPA Luật 91/2025).',
    );
    if (auth.isFailure) {
      return auth;
    }

    if (signerFullName.trim().length < 3) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'DPA_SIGNER_NAME_INVALID',
          message: 'Vui lòng nhập họ tên đầy đủ người đại diện ký DPA.',
        ),
      );
    }

    if (otpCode.trim().length < 6) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'DPA_OTP_INVALID',
          message:
              'Vui lòng nhập mã xác thực OTP gồm 6 chữ số để ký DPA điện tử.',
        ),
      );
    }

    return const Success<void>(null);
  }
}

/// Kiểm tra điều kiện tạo "Đơn khách riêng" ngoài sàn (bắt buộc DPA + đồng ý của khách theo Luật 91/2025).
final class ValidatePrivateCustomerOrderUseCase {
  const ValidatePrivateCustomerOrderUseCase({
    this.rbacPolicy = const FleetTeamRbacPolicy(),
  });

  final FleetTeamRbacPolicy rbacPolicy;

  Result<Money> call({
    required FleetTeamRole actorRole,
    required DpaConsentAgreement dpaAgreement,
    required bool customerDataConsentGranted,
    required String customerName,
    required String customerPhone,
    required DateTime startAtUtc,
    required DateTime endAtUtc,
    required Money totalRevenue,
    required FleetV15PolicyConfig policy,
  }) {
    final auth = rbacPolicy.assertAuthorized(
      actorRole: actorRole,
      capability: TeamCapability.manageDpaAndPrivateOrders,
    );
    if (auth is FailureResult<void>) {
      return FailureResult<Money>(auth.error);
    }

    if (!dpaAgreement.signed) {
      return const FailureResult<Money>(
        ValidationFailure(
          code: 'DPA_NOT_SIGNED',
          message: 'Bắt buộc ký Thỏa thuận Xử lý Dữ liệu điện tử (DPA — Luật 91/2025) trước khi lưu dữ liệu Đơn khách riêng.',
        ),
      );
    }

    if (!customerDataConsentGranted) {
      return const FailureResult<Money>(
        ValidationFailure(
          code: 'CUSTOMER_DATA_CONSENT_REQUIRED',
          message: 'Cần tích xác nhận đã có sự đồng ý xử lý dữ liệu cá nhân của khách hàng theo Luật 91/2025.',
        ),
      );
    }

    if (customerName.trim().length < 2 || customerPhone.trim().length < 9) {
      return const FailureResult<Money>(
        ValidationFailure(
          code: 'PRIVATE_ORDER_CUSTOMER_INVALID',
          message:
              'Vui lòng nhập họ tên và số điện thoại hợp lệ của khách riêng.',
        ),
      );
    }

    if (!endAtUtc.isAfter(startAtUtc)) {
      return const FailureResult<Money>(
        ValidationFailure(
          code: 'PRIVATE_ORDER_DATES_INVALID',
          message: 'Thời điểm trả xe phải sau thời điểm nhận xe.',
        ),
      );
    }

    if (totalRevenue.amount <= 0) {
      return const FailureResult<Money>(
        ValidationFailure(
          code: 'PRIVATE_ORDER_REVENUE_INVALID',
          message: 'Giá trị Đơn khách riêng phải lớn hơn 0 đ.',
        ),
      );
    }

    final saasFeeVnd = (totalRevenue.amount * policy.privateOrderServiceFeeRate)
        .round();
    return Success<Money>(Money.vnd(saasFeeVnd));
  }
}

/// Kiểm tra điều kiện bật Miễn thế chấp (Zero-Deposit Opt-In) & sàn cọc riêng của chủ xe (BR-11).
///
/// 1. Chỉ cho phép bật Zero-Deposit Opt-In khi xe đã có thiết bị GPS hoạt động.
/// 2. Chủ xe chỉ được đặt mức cọc tối thiểu chặt hơn hoặc bằng sàn nền tảng, không được nới lỏng thấp hơn.
final class ValidateZeroDepositOptInUseCase {
  const ValidateZeroDepositOptInUseCase({
    this.rbacPolicy = const FleetTeamRbacPolicy(),
  });

  final FleetTeamRbacPolicy rbacPolicy;

  Result<void> call({
    required FleetTeamRole actorRole,
    required VehicleZeroDepositPolicy currentPolicy,
    required bool requestedAllowZeroDepositOptIn,
    required Money requestedOwnerMinDeposit,
  }) {
    final auth = rbacPolicy.assertAuthorized(
      actorRole: actorRole,
      capability: TeamCapability.manageZeroDepositPolicy,
    );
    if (auth.isFailure) {
      return auth;
    }

    if (requestedAllowZeroDepositOptIn && !currentPolicy.hasActiveGpsDevice) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'GPS_REQUIRED_FOR_ZERO_DEPOSIT',
          message: 'Chỉ xe đã lắp thiết bị GPS hoạt động mới được bật tham gia Miễn thế chấp (Zero-Deposit Opt-In — BR-11).',
        ),
      );
    }

    if (requestedOwnerMinDeposit.amount <
        currentPolicy.platformFloorDeposit.amount) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'OWNER_DEPOSIT_BELOW_PLATFORM_FLOOR',
          message:
              'Chủ xe chỉ được siết chặt mức cọc tối thiểu cao hơn hoặc bằng sàn nền tảng (${currentPolicy.platformFloorDeposit.format()}), không được nới lỏng thấp hơn.',
        ),
      );
    }

    return const Success<void>(null);
  }
}
