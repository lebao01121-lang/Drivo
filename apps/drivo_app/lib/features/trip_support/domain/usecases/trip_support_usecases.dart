import 'package:drivo_core/drivo_core.dart';

import '../entities/trip_support_entities.dart';

/// Kiểm tra điều kiện & tính báo giá Gia hạn chuyến (`BR-03`).
final class TripExtensionEvaluator {
  const TripExtensionEvaluator();

  Result<TripExtensionQuoteEntity> evaluate({
    required String bookingId,
    required String bookingStatusApi,
    required DateTime nowUtc,
    required DateTime currentEndAtUtc,
    required DateTime requestedEndAtUtc,
    required Money dailyBaseRate,
    required bool isCalendarAvailable,
    required TripSupportPolicyConfig policy,
  }) {
    if (bookingStatusApi != 'IN_PROGRESS') {
      return const FailureResult<TripExtensionQuoteEntity>(
        ValidationFailure(
          message: 'Chỉ được yêu cầu gia hạn khi chuyến đi đang ở trạng thái Đang thuê (IN_PROGRESS).',
          code: 'EXTENSION_INVALID_BOOKING_STATUS',
        ),
      );
    }
    if (!requestedEndAtUtc.isAfter(currentEndAtUtc)) {
      return const FailureResult<TripExtensionQuoteEntity>(
        ValidationFailure(
          message: 'Thời điểm trả xe mới phải sau thời điểm trả xe hiện tại.',
          code: 'EXTENSION_INVALID_END_TIME',
        ),
      );
    }

    final minutesBeforeReturn = currentEndAtUtc.difference(nowUtc).inMinutes;
    final minRequiredMinutes = policy.minExtensionNoticeHours * 60;
    final extraHours = requestedEndAtUtc.difference(currentEndAtUtc).inHours;
    final extraDays = ((extraHours + 23) ~/ 24).clamp(1, 30);

    final extraRentalAmount = dailyBaseRate.amount * extraDays;
    final extraServiceAmount = (extraRentalAmount * policy.renterServiceFeeRate)
        .round();
    final extraInsuranceAmount = (extraRentalAmount * policy.dailyInsuranceRate)
        .round();
    final totalExtra =
        extraRentalAmount + extraServiceAmount + extraInsuranceAmount;

    if (minutesBeforeReturn < minRequiredMinutes) {
      return Success<TripExtensionQuoteEntity>(
        TripExtensionQuoteEntity(
          bookingId: bookingId,
          currentEndAtUtc: currentEndAtUtc,
          requestedEndAtUtc: requestedEndAtUtc,
          extraDays: extraDays,
          isCalendarAvailable: isCalendarAvailable,
          eligible: false,
          extraRentalFee: Money.vnd(extraRentalAmount),
          extraServiceFee: Money.vnd(extraServiceAmount),
          extraInsuranceFee: Money.vnd(extraInsuranceAmount),
          totalExtraPayment: Money.vnd(totalExtra),
          syncedInsuranceEndAtUtc: requestedEndAtUtc,
          electronicAddendumCode: 'ADD-$bookingId-$extraDays',
          ineligibilityReasonVi:
              'Yêu cầu gia hạn cần gửi trước giờ trả xe ít nhất ${policy.minExtensionNoticeHours} giờ (quy tắc BR-03).',
        ),
      );
    }

    if (!isCalendarAvailable) {
      return Success<TripExtensionQuoteEntity>(
        TripExtensionQuoteEntity(
          bookingId: bookingId,
          currentEndAtUtc: currentEndAtUtc,
          requestedEndAtUtc: requestedEndAtUtc,
          extraDays: extraDays,
          isCalendarAvailable: false,
          eligible: false,
          extraRentalFee: Money.vnd(extraRentalAmount),
          extraServiceFee: Money.vnd(extraServiceAmount),
          extraInsuranceFee: Money.vnd(extraInsuranceAmount),
          totalExtraPayment: Money.vnd(totalExtra),
          syncedInsuranceEndAtUtc: requestedEndAtUtc,
          electronicAddendumCode: 'ADD-$bookingId-$extraDays',
          ineligibilityReasonVi: 'Xe đã có lịch đặt kế tiếp hoặc khoảng đệm bảo dưỡng, không thể gia hạn khung giờ này.',
        ),
      );
    }

    return Success<TripExtensionQuoteEntity>(
      TripExtensionQuoteEntity(
        bookingId: bookingId,
        currentEndAtUtc: currentEndAtUtc,
        requestedEndAtUtc: requestedEndAtUtc,
        extraDays: extraDays,
        isCalendarAvailable: true,
        eligible: true,
        extraRentalFee: Money.vnd(extraRentalAmount),
        extraServiceFee: Money.vnd(extraServiceAmount),
        extraInsuranceFee: Money.vnd(extraInsuranceAmount),
        totalExtraPayment: Money.vnd(totalExtra),
        syncedInsuranceEndAtUtc: requestedEndAtUtc,
        electronicAddendumCode: 'ADD-$bookingId-${extraDays}D',
      ),
    );
  }
}

/// Bộ tính hoàn tiền tham số cho luồng Trả xe sớm (Early Return).
final class EarlyReturnRefundCalculator {
  const EarlyReturnRefundCalculator();

  Result<EarlyReturnBreakdownEntity> calculate({
    required String bookingId,
    required DateTime originalEndAtUtc,
    required DateTime actualCheckoutAtUtc,
    required DateTime noticedAtUtc,
    required Money dailyBaseRate,
    required TripSupportPolicyConfig policy,
  }) {
    if (!actualCheckoutAtUtc.isBefore(originalEndAtUtc)) {
      return const FailureResult<EarlyReturnBreakdownEntity>(
        ValidationFailure(
          message: 'Giờ trả xe thực tế không sớm hơn giờ trả xe theo hợp đồng.',
          code: 'EARLY_RETURN_NOT_EARLY',
        ),
      );
    }

    final remainingDuration = originalEndAtUtc.difference(actualCheckoutAtUtc);
    // Ngày đã bắt đầu không được hoàn; chỉ tính các khối 24 giờ trọn vẹn chưa sử dụng.
    final unusedFullDays = remainingDuration.inHours ~/ 24;
    final noticeHours =
        actualCheckoutAtUtc.difference(noticedAtUtc).inMinutes / 60.0;
    final unusedValueAmount = unusedFullDays * dailyBaseRate.amount;

    final qualifiesForPartialRefund =
        unusedFullDays > 0 && noticeHours >= policy.earlyReturnNoticeHours;
    final appliedRate = qualifiesForPartialRefund
        ? policy.earlyReturnUnusedDayRefundRate
        : 0.0;
    final refundableVnd = (unusedValueAmount * appliedRate).round();
    final retainedVnd = unusedValueAmount - refundableVnd;

    final String explanation;
    if (unusedFullDays == 0) {
      explanation = 'Ngày thuê đã bắt đầu không áp dụng hoàn tiền; chỉ tính hoàn cho ngày trọn vẹn (24 giờ) chưa sử dụng.';
    } else if (!qualifiesForPartialRefund) {
      explanation =
          'Cần thông báo trả sớm trước ít nhất ${policy.earlyReturnNoticeHours} giờ để áp dụng hoàn một phần cho $unusedFullDays ngày trọn vẹn chưa sử dụng.';
    } else {
      final percentLabel = (appliedRate * 100).round();
      explanation =
          'Hoàn $percentLabel% giá thuê cơ bản cho $unusedFullDays ngày trọn vẹn chưa sử dụng (đã báo trước >= ${policy.earlyReturnNoticeHours} giờ theo tham số hệ thống).';
    }

    return Success<EarlyReturnBreakdownEntity>(
      EarlyReturnBreakdownEntity(
        bookingId: bookingId,
        originalEndAtUtc: originalEndAtUtc,
        actualCheckoutAtUtc: actualCheckoutAtUtc,
        unusedFullDays: unusedFullDays,
        noticeHoursBeforeReturn: noticeHours < 0 ? 0 : noticeHours,
        refundRateApplied: appliedRate,
        refundableAmount: Money.vnd(refundableVnd),
        retainedAmount: Money.vnd(retainedVnd),
        policyExplanationVi: explanation,
      ),
    );
  }
}

/// Kiểm tra quy tắc kích hoạt SOS 24/7 (chỉ bật trong chuyến, bắt buộc GPS foreground, không ngắt máy).
final class SosPolicyGuard {
  const SosPolicyGuard();

  Result<void> validateTrigger({
    required String bookingStatusApi,
    required double? latitude,
    required double? longitude,
  }) {
    if (bookingStatusApi != 'IN_PROGRESS' && bookingStatusApi != 'OVERDUE') {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Nút SOS khẩn cấp chỉ khả dụng khi chuyến đi đang diễn ra (IN_PROGRESS / OVERDUE).',
          code: 'SOS_INVALID_BOOKING_STATUS',
        ),
      );
    }
    if (latitude == null || longitude == null) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Không thể đọc tọa độ GPS foreground tại thời điểm bấm SOS.',
          code: 'SOS_GPS_MISSING',
        ),
      );
    }
    return const Success<void>(null);
  }
}

/// Kiểm tra điều kiện công bố GPS phần cứng & phản hồi báo động giả 1 chạm (WS 5 — BR-14).
final class RenterGpsPrivacyGuard {
  const RenterGpsPrivacyGuard();

  Result<void> validatePreTripDisclosure(RenterGpsDisclosureConsent consent) {
    if (!consent.vehicleHasHardwareGps) {
      return const Success<void>(null);
    }
    if (!consent.consentAccepted) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Vui lòng xác nhận đã đọc thông báo công bố thiết bị GPS gắn trên xe trước khi khởi hành (Luật 91/2025).',
          code: 'GPS_DISCLOSURE_CONSENT_REQUIRED',
        ),
      );
    }
    return const Success<void>(null);
  }

  Result<void> validateFalseAlarmResponse({
    required RenterSignalLossNoticeEntity? activeNotice,
    required RenterFalseAlarmPreset preset,
  }) {
    if (activeNotice == null) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Hiện không có cảnh báo mất tín hiệu L2/L3 cần xác nhận.',
          code: 'GPS_NO_ACTIVE_SIGNAL_NOTICE',
        ),
      );
    }
    if (activeNotice.suppressed) {
      return const FailureResult<void>(
        ValidationFailure(
          message:
              'Cảnh báo này đã được xác nhận và ghi nhật ký kiểm toán an ninh.',
          code: 'GPS_NOTICE_ALREADY_SUPPRESSED',
        ),
      );
    }
    if (preset.apiValue.isEmpty) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Lý do xác nhận không hợp lệ.',
          code: 'GPS_INVALID_PRESET',
        ),
      );
    }
    return const Success<void>(null);
  }
}
