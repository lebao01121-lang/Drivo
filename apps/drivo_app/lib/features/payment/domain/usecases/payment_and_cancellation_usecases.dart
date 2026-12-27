import 'package:drivo_core/drivo_core.dart';

import '../entities/payment_entities.dart';

/// Đánh giá lịch thanh toán 2 nhịp TGTT & kiểm soát điều kiện mở khóa Check-in (`BR-05`).
final class PaymentScheduleEvaluator {
  const PaymentScheduleEvaluator();

  PaymentScheduleEntity evaluate({
    required String bookingId,
    required TripBookingPhase bookingPhase,
    required DateTime createdAtUtc,
    required DateTime pickupAtUtc,
    required Money totalRentalCustomer,
    required Money securityDeposit,
    required Money paidRental,
    required Money paidDeposit,
    required PaymentPolicyConfig policy,
  }) {
    final hoursUntilPickup = pickupAtUtc.difference(createdAtUtc).inHours;
    final isShortNotice =
        hoursUntilPickup < policy.shortNoticeFullPaymentThresholdHours;

    final step1Deposit = isShortNotice
        ? totalRentalCustomer
        : Money.vnd(
            (totalRentalCustomer.amount * policy.bookingDepositRatio).round(),
          );
    final step2RemainingRental = totalRentalCustomer - step1Deposit;
    final step2TotalDue = isShortNotice
        ? Money.zero
        : step2RemainingRental + securityDeposit;

    final step1DueAt = createdAtUtc.add(
      Duration(minutes: policy.bookingHoldTtlMinutes),
    );
    final step2ReminderAt = pickupAtUtc.subtract(
      Duration(hours: policy.finalPaymentReminderHoursBeforePickup),
    );
    final step2DueAt = pickupAtUtc.subtract(
      Duration(hours: policy.finalPaymentDueHoursBeforePickup),
    );
    final step2AutoCancelAt = pickupAtUtc.subtract(
      Duration(hours: policy.finalPaymentAutoCancelHoursBeforePickup),
    );

    // BẤT BIẾN: Chỉ mở khóa Check-in khi trạng thái từ server là READY_FOR_HANDOVER.
    final canUnlockCheckIn = bookingPhase == TripBookingPhase.readyForHandover;

    final PaymentStepType? nextStep;
    if (bookingPhase == TripBookingPhase.pendingPayment) {
      nextStep = isShortNotice
          ? PaymentStepType.shortNoticeFullUpfront
          : PaymentStepType.bookingDeposit30;
    } else if (bookingPhase == TripBookingPhase.awaitingFinalPayment ||
        (bookingPhase == TripBookingPhase.confirmed &&
            (paidRental.amount < totalRentalCustomer.amount ||
                paidDeposit.amount < securityDeposit.amount))) {
      nextStep = PaymentStepType.finalBalance70AndDeposit;
    } else {
      nextStep = null;
    }

    return PaymentScheduleEntity(
      bookingId: bookingId,
      bookingPhase: bookingPhase,
      pickupAtUtc: pickupAtUtc,
      totalRentalCustomer: totalRentalCustomer,
      securityDeposit: securityDeposit,
      step1BookingDeposit: step1Deposit,
      step2RemainingRental: step2RemainingRental,
      step2TotalDue: step2TotalDue,
      isShortNoticeFullUpfront: isShortNotice,
      step1DueAtUtc: step1DueAt,
      step2ReminderAtUtc: step2ReminderAt,
      step2DueAtUtc: step2DueAt,
      step2AutoCancelAtUtc: step2AutoCancelAt,
      paidRental: paidRental,
      paidDeposit: paidDeposit,
      canUnlockCheckIn: canUnlockCheckIn,
      nextRequiredStep: nextStep,
    );
  }

  /// Kiểm tra Deep Link quay về (`drivo://payment/return?orderId=...`).
  ///
  /// BẤT BIẾN PHÁP LÝ: Deep Link chỉ đưa UI sang `returnedViaDeepLinkWaitingIpn`,
  /// KHÔNG bao giờ chuyển trạng thái Booking sang `CONFIRMED` hay `READY_FOR_HANDOVER`.
  bool matchesPaymentReturnLink({
    required Uri uri,
    required String expectedBookingId,
  }) {
    final isDrivoScheme = uri.scheme.toLowerCase() == 'drivo';
    final isHttpsHost =
        uri.scheme.toLowerCase() == 'https' &&
        uri.host.toLowerCase().endsWith('drivo.vn') &&
        uri.path.contains('/payment/return');
    if (!isDrivoScheme && !isHttpsHost) {
      return false;
    }
    if (isDrivoScheme && uri.host.toLowerCase() != 'payment') {
      return false;
    }
    final orderId = uri.queryParameters['orderId'];
    if (orderId == null || orderId.isEmpty) {
      return true;
    }
    return orderId == expectedBookingId;
  }
}

/// Bộ tính phí hủy chuyến v1 & chế tài chủ xe hủy (`BR-02`).
final class CancellationFeeCalculator {
  const CancellationFeeCalculator();

  Result<CancellationPreviewEntity> calculatePreview({
    required String bookingId,
    required CancellationInitiator initiator,
    required bool isHolidayTrip,
    required DateTime bookedAtUtc,
    required DateTime pickupAtUtc,
    required DateTime cancelledAtUtc,
    required int renterGraceCancelsUsedThisMonth,
    required Money bookingDepositPaid,
    required Money remainingAndSecurityPaid,
    required PaymentPolicyConfig policy,
  }) {
    if (bookingDepositPaid.isNegative || remainingAndSecurityPaid.isNegative) {
      return const FailureResult<CancellationPreviewEntity>(
        ValidationFailure(
          message: 'Số tiền thanh toán không hợp lệ để tính phí hủy chuyến.',
          code: 'CANCEL_INVALID_AMOUNTS',
        ),
      );
    }

    if (initiator == CancellationInitiator.owner) {
      final fullRefund = bookingDepositPaid + remainingAndSecurityPaid;
      final rawPenalty =
          (bookingDepositPaid.amount * policy.ownerCancelPenaltyRate).round();
      final cappedPenalty =
          policy.ownerCancelPenaltyCapVnd.amount > 0 &&
              rawPenalty > policy.ownerCancelPenaltyCapVnd.amount
          ? policy.ownerCancelPenaltyCapVnd.amount
          : rawPenalty;
      return Success<CancellationPreviewEntity>(
        CancellationPreviewEntity(
          bookingId: bookingId,
          initiator: CancellationInitiator.owner,
          isHolidayTrip: isHolidayTrip,
          isGracePeriodEligible: false,
          graceUsedThisMonth: renterGraceCancelsUsedThisMonth,
          graceMonthlyCap: policy.graceMonthlyCap,
          appliedFeeRateOnBookingDeposit: 0,
          bookingDepositPaid: bookingDepositPaid,
          remainingAndSecurityPaid: remainingAndSecurityPaid,
          forfeitedAmount: Money.zero,
          refundAmountToRenter: fullRefund,
          ownerPenaltyAmount: Money.vnd(cappedPenalty),
          ownerCalendarBlocked: true,
          replacementCarEligible: true,
          tierLabelVi: 'Chủ xe hủy chuyến sau khi đã xác nhận',
          legalBasisNoteVi: 'Áp dụng đặt cọc theo Điều 328 BLDS 2015 hoặc bồi thường thiệt hại thực tế có căn cứ & trần; khóa lịch ngày hủy trên sàn, hạ điểm hiển thị và kích hoạt tìm xe thay thế hỗ trợ từ doanh thu sàn.',
        ),
      );
    }

    final minutesSinceBooking = cancelledAtUtc
        .difference(bookedAtUtc)
        .inMinutes;
    final hoursUntilPickup = pickupAtUtc.difference(cancelledAtUtc).inHours;
    final requiredMinHoursForGrace = isHolidayTrip
        ? policy.graceMinHoursBeforePickupHoliday
        : policy.graceMinHoursBeforePickupRegular;

    final graceEligible =
        minutesSinceBooking >= 0 &&
        minutesSinceBooking <= policy.gracePeriodMinutes &&
        hoursUntilPickup >= requiredMinHoursForGrace &&
        renterGraceCancelsUsedThisMonth < policy.graceMonthlyCap;

    if (graceEligible) {
      return Success<CancellationPreviewEntity>(
        CancellationPreviewEntity(
          bookingId: bookingId,
          initiator: CancellationInitiator.renter,
          isHolidayTrip: isHolidayTrip,
          isGracePeriodEligible: true,
          graceUsedThisMonth: renterGraceCancelsUsedThisMonth,
          graceMonthlyCap: policy.graceMonthlyCap,
          appliedFeeRateOnBookingDeposit: 0,
          bookingDepositPaid: bookingDepositPaid,
          remainingAndSecurityPaid: remainingAndSecurityPaid,
          forfeitedAmount: Money.zero,
          refundAmountToRenter: bookingDepositPaid + remainingAndSecurityPaid,
          ownerPenaltyAmount: Money.zero,
          ownerCalendarBlocked: false,
          replacementCarEligible: false,
          tierLabelVi:
              'Ân hạn ${policy.gracePeriodMinutes} phút đầu · Hoàn toàn bộ tiền đã đóng',
          legalBasisNoteVi:
              'Đủ điều kiện ân hạn hủy miễn phí (còn >= ${requiredMinHoursForGrace}h trước giờ nhận xe, lượt sử dụng tháng này: $renterGraceCancelsUsedThisMonth/${policy.graceMonthlyCap}).',
        ),
      );
    }

    final double feeRate;
    final String tierLabel;
    if (isHolidayTrip) {
      if (hoursUntilPickup > 14 * 24) {
        feeRate = policy.holidayCancelFeeOver14DaysRate;
        tierLabel = 'Dịp Lễ Tết · Hủy trước > 14 ngày';
      } else if (hoursUntilPickup >= 72) {
        feeRate = policy.holidayCancelFeeWithin14DaysRate;
        tierLabel = 'Dịp Lễ Tết · Hủy trong vòng 72 giờ – 14 ngày';
      } else {
        feeRate = policy.holidayCancelFeeUnder72HoursRate;
        tierLabel = 'Dịp Lễ Tết · Hủy sát giờ (< 72 giờ) hoặc No-show';
      }
    } else {
      if (hoursUntilPickup > 7 * 24) {
        feeRate = policy.regularCancelFeeOver7DaysRate;
        tierLabel = 'Ngày thường · Hủy trước > 7 ngày';
      } else if (hoursUntilPickup >= 24) {
        feeRate = policy.regularCancelFeeWithin7DaysRate;
        tierLabel = 'Ngày thường · Hủy trong vòng 24 giờ – 7 ngày';
      } else {
        feeRate = policy.regularCancelFeeUnder24HoursRate;
        tierLabel = 'Ngày thường · Hủy sát giờ (< 24 giờ) hoặc No-show';
      }
    }

    final clampedRate = feeRate.clamp(0.0, 1.0);
    final forfeited = Money.vnd(
      (bookingDepositPaid.amount * clampedRate).round(),
    );
    final refundedDepositPart = bookingDepositPaid - forfeited;
    final totalRefund = refundedDepositPart + remainingAndSecurityPaid;

    return Success<CancellationPreviewEntity>(
      CancellationPreviewEntity(
        bookingId: bookingId,
        initiator: CancellationInitiator.renter,
        isHolidayTrip: isHolidayTrip,
        isGracePeriodEligible: false,
        graceUsedThisMonth: renterGraceCancelsUsedThisMonth,
        graceMonthlyCap: policy.graceMonthlyCap,
        appliedFeeRateOnBookingDeposit: clampedRate,
        bookingDepositPaid: bookingDepositPaid,
        remainingAndSecurityPaid: remainingAndSecurityPaid,
        forfeitedAmount: forfeited,
        refundAmountToRenter: totalRefund,
        ownerPenaltyAmount: Money.zero,
        ownerCalendarBlocked: false,
        replacementCarEligible: false,
        tierLabelVi: tierLabel,
        legalBasisNoteVi: 'Phí hủy áp dụng trên tiền đặt cọc giữ chỗ theo tham số cấu hình hệ thống (BR-02). Phần 70% tiền thuê còn lại và cọc bảo đảm chuyến (nếu đã đóng) được hoàn đầy đủ qua đối tác TGTT.',
      ),
    );
  }
}
