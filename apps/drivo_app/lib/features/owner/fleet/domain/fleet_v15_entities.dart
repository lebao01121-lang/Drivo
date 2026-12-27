import 'package:drivo_core/drivo_core.dart';

/// Gói dịch vụ Mini-SaaS của bãi xe (Freemium có điều kiện / Pro — BR-12).
enum FleetSaasPlanTier {
  conditionalFreemium(
    'CONDITIONAL_FREEMIUM',
    'Freemium có điều kiện (Miễn phí)',
    'Conditional Freemium (Free)',
  ),
  restrictedFreemium(
    'RESTRICTED_FREEMIUM',
    'Cần mở thêm lịch sàn / ký quỹ Lễ',
    'Action Needed · Open Calendar / Holiday',
  ),
  proFleet('PRO_FLEET', 'Mini-SaaS Pro', 'Mini-SaaS Pro');

  const FleetSaasPlanTier(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Tham số động V1.5 cho P&L xe, Mini-SaaS, DPA & Miễn cọc Zero-Deposit đọc từ `SystemConfig`.
final class FleetV15PolicyConfig {
  const FleetV15PolicyConfig({
    required this.ownerCommissionRate,
    required this.withholdingTaxRate,
    required this.freemiumMinOpenCalendarPercent,
    required this.proMonthlyFee,
    required this.privateOrderServiceFeeRate,
    required this.platformDepositFloor,
    required this.zeroDepositMinTrustScore,
    required this.currentDpaVersion,
    required this.miniSaasFullEnabled,
    required this.trustScoreLiveEnabled,
  });

  final double ownerCommissionRate;
  final double withholdingTaxRate;
  final double freemiumMinOpenCalendarPercent;
  final Money proMonthlyFee;
  final double privateOrderServiceFeeRate;
  final Money platformDepositFloor;
  final int zeroDepositMinTrustScore;
  final String currentDpaVersion;
  final bool miniSaasFullEnabled;
  final bool trustScoreLiveEnabled;
}

/// Dữ liệu đầu vào thô để tính Báo cáo Lãi/Lỗ (P&L) theo từng phương tiện.
final class VehiclePnlInput {
  const VehiclePnlInput({
    required this.vehicleId,
    required this.vehicleTitle,
    required this.licensePlate,
    required this.branchName,
    required this.periodLabel,
    required this.onPlatformRevenue,
    required this.offPlatformRevenue,
    required this.maintenanceCost,
    required this.inspectionCost,
    required this.insuranceCost,
    required this.bookedDays,
    required this.availableDays,
    required this.tripsCount,
  });

  final String vehicleId;
  final String vehicleTitle;
  final String licensePlate;
  final String branchName;
  final String periodLabel;
  final Money onPlatformRevenue;
  final Money offPlatformRevenue;
  final Money maintenanceCost;
  final Money inspectionCost;
  final Money insuranceCost;
  final int bookedDays;
  final int availableDays;
  final int tripsCount;
}

/// Báo cáo Lãi/Lỗ (P&L) hoàn chỉnh theo từng xe (tiền tệ VND số nguyên `Money`).
final class VehiclePnlReport {
  const VehiclePnlReport({
    required this.vehicleId,
    required this.vehicleTitle,
    required this.licensePlate,
    required this.branchName,
    required this.periodLabel,
    required this.onPlatformRevenue,
    required this.offPlatformRevenue,
    required this.totalGrossRevenue,
    required this.platformCommission,
    required this.withholdingTaxNd117,
    required this.maintenanceCost,
    required this.inspectionCost,
    required this.insuranceCost,
    required this.totalOperatingCosts,
    required this.netProfit,
    required this.bookedDays,
    required this.availableDays,
    required this.utilizationPercent,
    required this.tripsCount,
    required this.commissionRateApplied,
    required this.taxRateApplied,
  });

  final String vehicleId;
  final String vehicleTitle;
  final String licensePlate;
  final String branchName;
  final String periodLabel;
  final Money onPlatformRevenue;
  final Money offPlatformRevenue;
  final Money totalGrossRevenue;
  final Money platformCommission;
  final Money withholdingTaxNd117;
  final Money maintenanceCost;
  final Money inspectionCost;
  final Money insuranceCost;
  final Money totalOperatingCosts;
  final Money netProfit;
  final int bookedDays;
  final int availableDays;
  final double utilizationPercent;
  final int tripsCount;
  final double commissionRateApplied;
  final double taxRateApplied;

  bool get isProfitable => netProfit.amount >= 0;
}

/// Trạng thái gói Freemium có điều kiện / Mini-SaaS của đội xe (BR-12).
final class FleetSaasPlanStatus {
  const FleetSaasPlanStatus({
    required this.tier,
    required this.platformOpenDaysPercent,
    required this.requiredOpenDaysPercent,
    required this.holidayCommitmentMet,
    required this.holidayDepositHeld,
    required this.monthlyProFee,
    required this.freemiumEligible,
    required this.statusSummaryVi,
    required this.statusSummaryEn,
  });

  final FleetSaasPlanTier tier;
  final double platformOpenDaysPercent;
  final double requiredOpenDaysPercent;
  final bool holidayCommitmentMet;
  final Money holidayDepositHeld;
  final Money monthlyProFee;
  final bool freemiumEligible;
  final String statusSummaryVi;
  final String statusSummaryEn;
}

/// Thỏa thuận Xử lý Dữ liệu điện tử (DPA — Luật Bảo vệ Dữ liệu Cá nhân 91/2025).
///
/// Bắt buộc ký trước khi bãi xe nhập thông tin "Đơn khách riêng" ngoài sàn.
final class DpaConsentAgreement {
  const DpaConsentAgreement({
    required this.agreementId,
    required this.organizationId,
    required this.dpaVersion,
    required this.signed,
    required this.legalSummaryVi,
    this.signerFullName,
    this.signedAtUtc,
  });

  final String agreementId;
  final String organizationId;
  final String dpaVersion;
  final bool signed;
  final String legalSummaryVi;
  final String? signerFullName;
  final DateTime? signedAtUtc;

  DpaConsentAgreement copyWith({
    bool? signed,
    String? signerFullName,
    DateTime? signedAtUtc,
  }) {
    return DpaConsentAgreement(
      agreementId: agreementId,
      organizationId: organizationId,
      dpaVersion: dpaVersion,
      signed: signed ?? this.signed,
      legalSummaryVi: legalSummaryVi,
      signerFullName: signerFullName ?? this.signerFullName,
      signedAtUtc: signedAtUtc ?? this.signedAtUtc,
    );
  }
}

/// Đơn khách riêng ngoài sàn được ghi nhận qua Mini-SaaS (có kiểm soát DPA & đồng ý khách hàng).
final class PrivateCustomerOrder {
  const PrivateCustomerOrder({
    required this.id,
    required this.vehicleId,
    required this.licensePlate,
    required this.vehicleTitle,
    required this.customerName,
    required this.customerMaskedPhone,
    required this.customerDataConsentGranted,
    required this.dpaAgreementId,
    required this.startAtUtc,
    required this.endAtUtc,
    required this.totalRevenue,
    required this.saasServiceFee,
    required this.createdAtUtc,
    this.note = '',
  });

  final String id;
  final String vehicleId;
  final String licensePlate;
  final String vehicleTitle;
  final String customerName;
  final String customerMaskedPhone;
  final bool customerDataConsentGranted;
  final String dpaAgreementId;
  final DateTime startAtUtc;
  final DateTime endAtUtc;
  final Money totalRevenue;
  final Money saasServiceFee;
  final DateTime createdAtUtc;
  final String note;
}

/// Cấu hình Miễn thế chấp (Zero-Deposit Opt-In) & sàn cọc tối thiểu của từng xe (WS 1 BR-11).
///
/// Chỉ bật được khi xe đã lắp thiết bị GPS hoạt động; chủ xe chỉ được đặt mức cọc tối thiểu
/// chặt hơn hoặc bằng sàn nền tảng, không bao giờ được nới lỏng thấp hơn sàn.
final class VehicleZeroDepositPolicy {
  const VehicleZeroDepositPolicy({
    required this.vehicleId,
    required this.licensePlate,
    required this.vehicleTitle,
    required this.hasActiveGpsDevice,
    required this.allowZeroDepositOptIn,
    required this.platformFloorDeposit,
    required this.ownerMinDeposit,
    required this.minTrustScoreRequired,
    this.gpsDeviceId,
  });

  final String vehicleId;
  final String licensePlate;
  final String vehicleTitle;
  final bool hasActiveGpsDevice;
  final String? gpsDeviceId;
  final bool allowZeroDepositOptIn;
  final Money platformFloorDeposit;
  final Money ownerMinDeposit;
  final int minTrustScoreRequired;

  VehicleZeroDepositPolicy copyWith({
    bool? hasActiveGpsDevice,
    String? gpsDeviceId,
    bool? allowZeroDepositOptIn,
    Money? platformFloorDeposit,
    Money? ownerMinDeposit,
    int? minTrustScoreRequired,
  }) {
    return VehicleZeroDepositPolicy(
      vehicleId: vehicleId,
      licensePlate: licensePlate,
      vehicleTitle: vehicleTitle,
      hasActiveGpsDevice: hasActiveGpsDevice ?? this.hasActiveGpsDevice,
      gpsDeviceId: gpsDeviceId ?? this.gpsDeviceId,
      allowZeroDepositOptIn:
          allowZeroDepositOptIn ?? this.allowZeroDepositOptIn,
      platformFloorDeposit: platformFloorDeposit ?? this.platformFloorDeposit,
      ownerMinDeposit: ownerMinDeposit ?? this.ownerMinDeposit,
      minTrustScoreRequired:
          minTrustScoreRequired ?? this.minTrustScoreRequired,
    );
  }
}
