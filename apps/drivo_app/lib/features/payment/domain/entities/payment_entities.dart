import 'package:drivo_core/drivo_core.dart';

/// 12 trạng thái vòng đời đơn đặt xe chuẩn hóa (`lotrinh.md` §6.1).
enum TripBookingPhase {
  pendingPayment('PENDING_PAYMENT', 'Chờ thanh toán giữ chỗ'),
  pendingApproval('PENDING_APPROVAL', 'Chờ chủ xe duyệt'),
  confirmed('CONFIRMED', 'Đã xác nhận'),
  awaitingFinalPayment('AWAITING_FINAL_PAYMENT', 'Chờ thanh toán phần còn lại'),
  readyForHandover('READY_FOR_HANDOVER', 'Sẵn sàng nhận xe'),
  inProgress('IN_PROGRESS', 'Đang thuê'),
  overdue('OVERDUE', 'Quá hạn trả xe'),
  accidentImpounded('ACCIDENT_IMPOUNDED', 'Sự cố / Tạm giữ xe'),
  settlementWindow24h('SETTLEMENT_WINDOW_24H', 'Cửa sổ nghiệm thu 24 giờ'),
  disputed('DISPUTED', 'Đang tranh chấp'),
  completed('COMPLETED', 'Hoàn thành'),
  cancelled('CANCELLED', 'Đã hủy');

  const TripBookingPhase(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;

  static TripBookingPhase fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final phase in TripBookingPhase.values) {
      if (phase.apiValue == normalized) {
        return phase;
      }
    }
    return TripBookingPhase.pendingPayment;
  }
}

/// Nhịp thanh toán trực tuyến qua đối tác TGTT được NHNN cấp phép (`BR-05`).
enum PaymentStepType {
  bookingDeposit30(
    'BOOKING_DEPOSIT_30',
    'Nhịp 1: Tiền giữ chỗ (Đặt cọc Điều 328 BLDS)',
  ),
  finalBalance70AndDeposit(
    'FINAL_BALANCE_70_AND_DEPOSIT',
    'Nhịp 2: Phần còn lại & Cọc bảo đảm chuyến (T-24h)',
  ),
  shortNoticeFullUpfront(
    'SHORT_NOTICE_FULL_UPFRONT',
    'Thanh toán đủ toàn chuyến & Cọc (Đặt sát giờ < 24h)',
  );

  const PaymentStepType(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Kênh thanh toán trực tuyến qua đối tác TGTT (KHÔNG dùng khái niệm nạp tài khoản nội bộ sàn).
enum PaymentChannelType {
  vietQr('VIETQR', 'Chuyển khoản nhanh VietQR'),
  pspApp('PSP_APP', 'Ứng dụng thanh toán đối tác (MoMo / ZaloPay / VNPAY)'),
  domesticCard(
    'DOMESTIC_CARD',
    'Thẻ ATM / Tài khoản ngân hàng nội địa (Napas)',
  );

  const PaymentChannelType(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Trạng thái luồng đối soát IPN sau khi tạo Payment Intent / quay lại từ Deep Link.
enum PaymentIpnStage {
  idle,
  awaitingPspTransfer,
  returnedViaDeepLinkWaitingIpn,
  verifiedByServerIpn,
  expiredOrFailed,
}

/// Cấu hình động cho Thanh toán TGTT & Hủy chuyến v1 (`BR-02`, `BR-05`) đọc từ `SystemConfig`.
final class PaymentPolicyConfig {
  const PaymentPolicyConfig({
    required this.bookingDepositRatio,
    required this.bookingHoldTtlMinutes,
    required this.finalPaymentReminderHoursBeforePickup,
    required this.finalPaymentDueHoursBeforePickup,
    required this.finalPaymentAutoCancelHoursBeforePickup,
    required this.shortNoticeFullPaymentThresholdHours,
    required this.gracePeriodMinutes,
    required this.graceMinHoursBeforePickupRegular,
    required this.graceMinHoursBeforePickupHoliday,
    required this.graceMonthlyCap,
    required this.regularCancelFeeOver7DaysRate,
    required this.regularCancelFeeWithin7DaysRate,
    required this.regularCancelFeeUnder24HoursRate,
    required this.holidayCancelFeeOver14DaysRate,
    required this.holidayCancelFeeWithin14DaysRate,
    required this.holidayCancelFeeUnder72HoursRate,
    required this.ownerCancelPenaltyRate,
    required this.ownerCancelPenaltyCapVnd,
    required this.insuranceMaxDeductibleVnd,
    required this.fineHold30dVnd,
    required this.fineHoldDays,
  });

  final double bookingDepositRatio;
  final int bookingHoldTtlMinutes;
  final int finalPaymentReminderHoursBeforePickup;
  final int finalPaymentDueHoursBeforePickup;
  final int finalPaymentAutoCancelHoursBeforePickup;
  final int shortNoticeFullPaymentThresholdHours;

  final int gracePeriodMinutes;
  final int graceMinHoursBeforePickupRegular;
  final int graceMinHoursBeforePickupHoliday;
  final int graceMonthlyCap;

  final double regularCancelFeeOver7DaysRate;
  final double regularCancelFeeWithin7DaysRate;
  final double regularCancelFeeUnder24HoursRate;

  final double holidayCancelFeeOver14DaysRate;
  final double holidayCancelFeeWithin14DaysRate;
  final double holidayCancelFeeUnder72HoursRate;
  final double ownerCancelPenaltyRate;
  final Money ownerCancelPenaltyCapVnd;

  final Money insuranceMaxDeductibleVnd;
  final Money fineHold30dVnd;
  final int fineHoldDays;
}

/// Lịch thanh toán 2 nhịp (hoặc thanh toán đủ sát giờ < 24h) cho một chuyến đi.
final class PaymentScheduleEntity {
  const PaymentScheduleEntity({
    required this.bookingId,
    required this.bookingPhase,
    required this.pickupAtUtc,
    required this.totalRentalCustomer,
    required this.securityDeposit,
    required this.step1BookingDeposit,
    required this.step2RemainingRental,
    required this.step2TotalDue,
    required this.isShortNoticeFullUpfront,
    required this.step1DueAtUtc,
    required this.step2ReminderAtUtc,
    required this.step2DueAtUtc,
    required this.step2AutoCancelAtUtc,
    required this.paidRental,
    required this.paidDeposit,
    required this.canUnlockCheckIn,
    required this.nextRequiredStep,
  });

  final String bookingId;
  final TripBookingPhase bookingPhase;
  final DateTime pickupAtUtc;
  final Money totalRentalCustomer;
  final Money securityDeposit;
  final Money step1BookingDeposit;
  final Money step2RemainingRental;
  final Money step2TotalDue;
  final bool isShortNoticeFullUpfront;
  final DateTime step1DueAtUtc;
  final DateTime step2ReminderAtUtc;
  final DateTime step2DueAtUtc;
  final DateTime step2AutoCancelAtUtc;
  final Money paidRental;
  final Money paidDeposit;

  /// Bất biến: Chỉ mở khóa Check-in khi máy chủ xác nhận trạng thái `READY_FOR_HANDOVER`.
  final bool canUnlockCheckIn;
  final PaymentStepType? nextRequiredStep;
}

/// Phiên thanh toán TGTT đang chờ đối soát IPN máy chủ.
final class PaymentIntentEntity {
  const PaymentIntentEntity({
    required this.intentId,
    required this.bookingId,
    required this.stepType,
    required this.channel,
    required this.amount,
    required this.vietQrPayload,
    required this.returnDeepLink,
    required this.expiresAtUtc,
    required this.serverStatus,
    this.pspReference,
    this.ledgerJournalId,
  });

  final String intentId;
  final String bookingId;
  final PaymentStepType stepType;
  final PaymentChannelType channel;
  final Money amount;
  final String vietQrPayload;
  final String returnDeepLink;
  final DateTime expiresAtUtc;
  final String serverStatus;
  final String? pspReference;
  final String? ledgerJournalId;
}

/// Vai trò bên khởi tạo hủy chuyến (`BR-02`).
enum CancellationInitiator {
  renter,
  owner;

  String get labelVi => switch (this) {
    CancellationInitiator.renter => 'Khách thuê hủy chuyến',
    CancellationInitiator.owner => 'Chủ xe hủy chuyến sau xác nhận',
  };
}

/// Kết quả xem trước chi phí hủy chuyến & hoàn tiền qua TGTT (`BR-02`).
final class CancellationPreviewEntity {
  const CancellationPreviewEntity({
    required this.bookingId,
    required this.initiator,
    required this.isHolidayTrip,
    required this.isGracePeriodEligible,
    required this.graceUsedThisMonth,
    required this.graceMonthlyCap,
    required this.appliedFeeRateOnBookingDeposit,
    required this.bookingDepositPaid,
    required this.remainingAndSecurityPaid,
    required this.forfeitedAmount,
    required this.refundAmountToRenter,
    required this.ownerPenaltyAmount,
    required this.ownerCalendarBlocked,
    required this.replacementCarEligible,
    required this.tierLabelVi,
    required this.legalBasisNoteVi,
  });

  final String bookingId;
  final CancellationInitiator initiator;
  final bool isHolidayTrip;
  final bool isGracePeriodEligible;
  final int graceUsedThisMonth;
  final int graceMonthlyCap;
  final double appliedFeeRateOnBookingDeposit;
  final Money bookingDepositPaid;
  final Money remainingAndSecurityPaid;
  final Money forfeitedAmount;
  final Money refundAmountToRenter;
  final Money ownerPenaltyAmount;
  final bool ownerCalendarBlocked;
  final bool replacementCarEligible;
  final String tierLabelVi;
  final String legalBasisNoteVi;
}

/// Hợp đồng thuê xe tự lái điện tử theo Luật Giao dịch điện tử 2023 (CA).
final class ElectronicContractEntity {
  const ElectronicContractEntity({
    required this.contractNumber,
    required this.bookingId,
    required this.caProviderName,
    required this.vehicleTitle,
    required this.licensePlateMasked,
    required this.renterName,
    required this.ownerName,
    required this.authorizedDrivers,
    required this.startAtUtc,
    required this.endAtUtc,
    required this.totalRental,
    required this.securityDeposit,
    required this.fineHold30d,
    required this.fineHoldDays,
    required this.clausesSummaryVi,
    required this.isSignedByRenter,
    required this.isSignedByOwner,
    this.signedAtUtc,
    this.caDocumentSha256,
  });

  final String contractNumber;
  final String bookingId;
  final String caProviderName;
  final String vehicleTitle;
  final String licensePlateMasked;
  final String renterName;
  final String ownerName;
  final List<String> authorizedDrivers;
  final DateTime startAtUtc;
  final DateTime endAtUtc;
  final Money totalRental;
  final Money securityDeposit;
  final Money fineHold30d;
  final int fineHoldDays;
  final List<String> clausesSummaryVi;
  final bool isSignedByRenter;
  final bool isSignedByOwner;
  final DateTime? signedAtUtc;
  final String? caDocumentSha256;

  bool get isFullySigned => isSignedByRenter && isSignedByOwner;

  ElectronicContractEntity copyWith({
    bool? isSignedByRenter,
    bool? isSignedByOwner,
    DateTime? signedAtUtc,
    String? caDocumentSha256,
  }) {
    return ElectronicContractEntity(
      contractNumber: contractNumber,
      bookingId: bookingId,
      caProviderName: caProviderName,
      vehicleTitle: vehicleTitle,
      licensePlateMasked: licensePlateMasked,
      renterName: renterName,
      ownerName: ownerName,
      authorizedDrivers: authorizedDrivers,
      startAtUtc: startAtUtc,
      endAtUtc: endAtUtc,
      totalRental: totalRental,
      securityDeposit: securityDeposit,
      fineHold30d: fineHold30d,
      fineHoldDays: fineHoldDays,
      clausesSummaryVi: clausesSummaryVi,
      isSignedByRenter: isSignedByRenter ?? this.isSignedByRenter,
      isSignedByOwner: isSignedByOwner ?? this.isSignedByOwner,
      signedAtUtc: signedAtUtc ?? this.signedAtUtc,
      caDocumentSha256: caDocumentSha256 ?? this.caDocumentSha256,
    );
  }
}

/// Chế độ cấp đơn bảo hiểm chuyến (hỗ trợ cả API thời gian thực & cấp lô thủ công Gate 0).
enum InsuranceIssuanceMode {
  realtimeApi('REALTIME_API', 'Cấp đơn tự động qua API DNBH'),
  adminBatchManual(
    'ADMIN_BATCH_MANUAL',
    'Cấp đơn xác nhận thủ công / theo lô qua cổng DNBH',
  );

  const InsuranceIssuanceMode(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Chứng nhận bảo hiểm vật chất theo chuyến (`BR-04`).
final class TripInsuranceCertificateEntity {
  const TripInsuranceCertificateEntity({
    required this.policyNumber,
    required this.bookingId,
    required this.insurerName,
    required this.coveragePurposeVi,
    required this.issuanceMode,
    required this.coverageStartAtUtc,
    required this.coverageEndAtUtc,
    required this.bookingStartAtUtc,
    required this.bookingEndAtUtc,
    required this.authorizedDriverNames,
    required this.maxDeductiblePerClaim,
    required this.deductibleLegalWordingVi,
    required this.exclusionsVi,
    required this.exclusionsAcknowledged,
  });

  final String policyNumber;
  final String bookingId;
  final String insurerName;
  final String coveragePurposeVi;
  final InsuranceIssuanceMode issuanceMode;
  final DateTime coverageStartAtUtc;
  final DateTime coverageEndAtUtc;
  final DateTime bookingStartAtUtc;
  final DateTime bookingEndAtUtc;
  final List<String> authorizedDriverNames;
  final Money maxDeductiblePerClaim;
  final String deductibleLegalWordingVi;
  final List<String> exclusionsVi;
  final bool exclusionsAcknowledged;

  /// Xác minh khung giờ bảo hiểm phủ khớp toàn bộ `[start_at, end_at]` của chuyến đi.
  bool get coversFullTripWindow =>
      !coverageStartAtUtc.isAfter(bookingStartAtUtc) &&
      !coverageEndAtUtc.isBefore(bookingEndAtUtc);

  bool get hasAuthorizedDrivers => authorizedDriverNames.isNotEmpty;
}
