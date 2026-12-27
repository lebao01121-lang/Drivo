import 'package:drivo_core/drivo_core.dart';

/// Hạng mức uy tín đối soát quyết định tỷ lệ Rolling Reserve (10%/30d mới vs 3% uy tín).
enum OwnerTrustTier {
  newOwner('NEW_OWNER', 'Chủ xe mới'),
  trustedOwner('TRUSTED_OWNER', 'Chủ xe uy tín');

  const OwnerTrustTier(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Trạng thái chi trả đối soát T+1 tại tổ chức TGTT được NHNN cấp phép.
enum TripPayoutStatus {
  inSettlementWindow24h('Cửa sổ đối soát 24h'),
  scheduledTPlus1('Chờ chi trả T+1 qua TGTT'),
  lockedBankChange('Tạm khóa do đổi TK ngân hàng'),
  paidToBank('Đã chi hộ về TK chính chủ');

  const TripPayoutStatus(this.labelVi);

  final String labelVi;
}

/// Toàn bộ tham số tài chính & thuế NĐ 117/2025 đọc động từ `SystemConfig`.
final class OwnerEarningsPolicy {
  const OwnerEarningsPolicy({
    required this.vatRate,
    required this.pitRate,
    required this.ownerCommissionRate,
    required this.newOwnerReserveRate,
    required this.newOwnerReserveHoldDays,
    required this.trustedOwnerReserveRate,
    required this.trustedOwnerReserveHoldDays,
    required this.reserveCap,
    required this.settlementWindowHours,
    required this.bankChangePayoutLockHours,
  });

  final double vatRate;
  final double pitRate;
  final double ownerCommissionRate;
  final double newOwnerReserveRate;
  final int newOwnerReserveHoldDays;
  final double trustedOwnerReserveRate;
  final int trustedOwnerReserveHoldDays;
  final Money reserveCap;
  final int settlementWindowHours;
  final int bankChangePayoutLockHours;

  double get totalTaxRate => vatRate + pitRate;

  double reserveRateFor(OwnerTrustTier tier) => switch (tier) {
    OwnerTrustTier.newOwner => newOwnerReserveRate,
    OwnerTrustTier.trustedOwner => trustedOwnerReserveRate,
  };

  int reserveHoldDaysFor(OwnerTrustTier tier) => switch (tier) {
    OwnerTrustTier.newOwner => newOwnerReserveHoldDays,
    OwnerTrustTier.trustedOwner => trustedOwnerReserveHoldDays,
  };
}

/// Bảng kê chi tiết từng chuyến của Chủ xe (VND số nguyên — chuẩn BRS §5.1).
final class TripEarningsStatement {
  const TripEarningsStatement({
    required this.bookingId,
    required this.vehicleTitle,
    required this.tripPeriodLabel,
    required this.completedAtUtc,
    required this.rentalBase,
    required this.deliveryFee,
    required this.ownerGross,
    required this.platformCommission,
    required this.vatWithheld,
    required this.pitWithheld,
    required this.taxWithheldTotal,
    required this.rollingReserveHeld,
    required this.rollingReserveReleaseAtUtc,
    required this.negativeBalanceOffset,
    required this.netPayout,
    required this.payoutStatus,
    this.payoutScheduledDateUtc,
  });

  final String bookingId;
  final String vehicleTitle;
  final String tripPeriodLabel;
  final DateTime completedAtUtc;

  /// Tiền thuê xe cơ bản `R`.
  final Money rentalBase;

  /// Phí giao xe `D` (cũng thuộc cơ sở tính thuế NĐ 117/2025).
  final Money deliveryFee;

  /// Doanh thu gộp Chủ xe `Owner_Gross = R + D`.
  final Money ownerGross;

  /// Hoa hồng sàn phần chủ xe `c_o × R`.
  final Money platformCommission;

  /// Thuế GTGT khấu trừ nộp thay theo NĐ 117/2025.
  final Money vatWithheld;

  /// Thuế TNCN khấu trừ nộp thay theo NĐ 117/2025.
  final Money pitWithheld;

  /// Tổng thuế đã khấu trừ nộp thay (`vatWithheld + pitWithheld`).
  final Money taxWithheldTotal;

  /// Khoản dự phòng Rolling Reserve giữ có thời hạn tại TGTT.
  final Money rollingReserveHeld;
  final DateTime rollingReserveReleaseAtUtc;

  /// Khoản tự động bù trừ số dư âm kỳ trước (nếu có).
  final Money negativeBalanceOffset;

  /// Thực nhận chi trả T+1 về tài khoản ngân hàng chính chủ.
  final Money netPayout;
  final TripPayoutStatus payoutStatus;
  final DateTime? payoutScheduledDateUtc;
}

/// Tổng hợp "Thu nhập chờ thanh toán / Số dư đối soát" của Chủ xe (sổ đối soát tại đối tác TGTT).
final class OwnerEarningsSummary {
  const OwnerEarningsSummary({
    required this.ownerId,
    required this.trustTier,
    required this.pendingEarnings,
    required this.reconciliationBalance,
    required this.negativeBalance,
    required this.rollingReserveHeld,
    required this.totalTaxWithheld,
    required this.holidayDepositHeld,
    required this.payoutCycleCode,
    required this.primaryBankMasked,
    required this.statements,
    this.payoutLockedUntilUtc,
  });

  final String ownerId;
  final OwnerTrustTier trustTier;

  /// Thu nhập chờ thanh toán (`pending_earnings`).
  final Money pendingEarnings;

  /// Số dư đối soát tại TGTT (`reconciliation_balance`).
  final Money reconciliationBalance;

  /// Số dư âm cần bù trừ kỳ tiếp theo (nếu phát sinh phạt hủy / hoàn chênh lệch).
  final Money negativeBalance;

  /// Tổng khoản Rolling Reserve đang giữ có thời hạn tại TGTT.
  final Money rollingReserveHeld;

  /// Tổng thuế GTGT + TNCN đã khấu trừ nộp thay theo NĐ 117/2025.
  final Money totalTaxWithheld;

  /// Khoản Ký quỹ cam kết Lễ Tết đang giữ tại TGTT.
  final Money holidayDepositHeld;

  final String payoutCycleCode;
  final String primaryBankMasked;
  final DateTime? payoutLockedUntilUtc;
  final List<TripEarningsStatement> statements;
}

/// Chứng từ khấu trừ thuế GTGT/TNCN theo NĐ 117/2025/NĐ-CP (PDF).
final class TaxCertificateDocument {
  const TaxCertificateDocument({
    required this.certificateNumber,
    required this.period,
    required this.maskedTaxId,
    required this.ownerGross,
    required this.vatWithheld,
    required this.pitWithheld,
    required this.totalTaxWithheld,
    required this.issuedAtUtc,
    required this.pdfDownloadUrl,
  });

  final String certificateNumber;
  final String period;
  final String maskedTaxId;
  final Money ownerGross;
  final Money vatWithheld;
  final Money pitWithheld;
  final Money totalTaxWithheld;
  final DateTime issuedAtUtc;
  final String pdfDownloadUrl;
}

/// Hóa đơn điện tử phí dịch vụ sàn thu từ Chủ xe (PDF).
final class PlatformFeeInvoiceDocument {
  const PlatformFeeInvoiceDocument({
    required this.invoiceNumber,
    required this.period,
    required this.commissionSubtotal,
    required this.commissionVat,
    required this.totalInvoiceAmount,
    required this.issuedAtUtc,
    required this.pdfDownloadUrl,
  });

  final String invoiceNumber;
  final String period;
  final Money commissionSubtotal;
  final Money commissionVat;
  final Money totalInvoiceAmount;
  final DateTime issuedAtUtc;
  final String pdfDownloadUrl;
}
