import 'package:drivo_core/drivo_core.dart';

import '../entities/offer_entities.dart';

/// Bộ kiểm định rào chắn & máy trạng thái cho Make an Offer (WS 4).
///
/// Quy tắc bắt buộc:
/// - Chỉ bật khi thời lượng thuê `>= minRentalDays` (mặc định cấu hình 4 ngày).
/// - Chỉ áp dụng ngày thường (Thứ 2 – Thứ 6 theo giờ Việt Nam UTC+7), ẩn/chặn cuối tuần & Lễ Tết.
/// - Sinh lại bảng giá All-in minh bạch kèm `price_quote_id` mới khi chốt đề xuất.
final class OfferGuardrailsEvaluator {
  const OfferGuardrailsEvaluator();

  static const Duration _vnOffset = Duration(hours: 7);

  OfferGuardrailEvaluation evaluateEligibility({
    required DateTime startAtUtc,
    required DateTime endAtUtc,
    required bool isHolidayOrPeak,
    required OfferPolicyConfig policy,
  }) {
    if (!endAtUtc.isAfter(startAtUtc)) {
      return const OfferGuardrailEvaluation(
        isAllowed: false,
        rentalDays: 0,
        isWeekdayOnly: false,
        isHolidayOrPeak: false,
        blockCode: 'OFFER_INVALID_DATE_RANGE',
        reasonVi: 'Thời điểm trả xe phải sau thời điểm nhận xe.',
        reasonEn: 'Return date must be after pickup date.',
      );
    }

    final totalHours = endAtUtc.difference(startAtUtc).inHours;
    final rentalDays = (totalHours + 23) ~/ 24;
    final weekdayOnly = _coversWeekdaysOnly(startAtUtc, endAtUtc, rentalDays);

    if (policy.blockHolidaysAndPeakDates && isHolidayOrPeak) {
      return OfferGuardrailEvaluation(
        isAllowed: false,
        rentalDays: rentalDays,
        isWeekdayOnly: weekdayOnly,
        isHolidayOrPeak: true,
        blockCode: 'OFFER_HOLIDAY_PEAK_BLOCKED',
        reasonVi: 'Đề xuất giá (Make an Offer) tạm khóa vào dịp Lễ, Tết hoặc ngày cao điểm.',
        reasonEn: 'Make an Offer is unavailable during holidays or peak dates.',
      );
    }

    if (policy.weekdaysOnly && !weekdayOnly) {
      return OfferGuardrailEvaluation(
        isAllowed: false,
        rentalDays: rentalDays,
        isWeekdayOnly: false,
        isHolidayOrPeak: isHolidayOrPeak,
        blockCode: 'OFFER_WEEKDAYS_ONLY',
        reasonVi: 'Đề xuất giá chỉ áp dụng cho lịch thuê ngày thường (Thứ 2 – Thứ 6), không áp dụng Thứ 7/Chủ nhật.',
        reasonEn:
            'Make an Offer is enabled for weekday rentals (Mon–Fri) only.',
      );
    }

    if (rentalDays < policy.minRentalDays) {
      return OfferGuardrailEvaluation(
        isAllowed: false,
        rentalDays: rentalDays,
        isWeekdayOnly: weekdayOnly,
        isHolidayOrPeak: isHolidayOrPeak,
        blockCode: 'OFFER_MIN_DAYS_NOT_MET',
        reasonVi:
            'Chỉ bật Đề xuất giá cho chuyến dài ngày từ ${policy.minRentalDays} ngày trở lên (hiện chọn $rentalDays ngày).',
        reasonEn:
            'Make an Offer requires at least ${policy.minRentalDays} rental days (selected $rentalDays).',
      );
    }

    return OfferGuardrailEvaluation(
      isAllowed: true,
      rentalDays: rentalDays,
      isWeekdayOnly: weekdayOnly,
      isHolidayOrPeak: isHolidayOrPeak,
    );
  }

  Result<void> validateProposal({
    required OfferGuardrailEvaluation eligibility,
    required Money listedDailyRate,
    required Money proposedDailyRate,
  }) {
    if (!eligibility.isAllowed) {
      return FailureResult<void>(
        ValidationFailure(
          message:
              eligibility.reasonVi ??
              'Chuyến đi chưa đủ điều kiện áp dụng đề xuất giá dài ngày.',
          code: eligibility.blockCode ?? 'OFFER_NOT_ELIGIBLE',
        ),
      );
    }
    if (listedDailyRate.amount <= 0) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Giá niêm yết theo ngày không hợp lệ.',
          code: 'OFFER_INVALID_LISTED_RATE',
        ),
      );
    }
    if (proposedDailyRate.amount <= 0) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Mức giá đề xuất phải lớn hơn 0 đ/ngày.',
          code: 'OFFER_INVALID_PROPOSED_RATE',
        ),
      );
    }
    if (proposedDailyRate.amount >= listedDailyRate.amount) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Giá đề xuất cần thấp hơn giá niêm yết theo ngày hiện tại để thương lượng.',
          code: 'OFFER_MUST_BE_BELOW_LISTED',
        ),
      );
    }
    return const Success<void>(null);
  }

  Result<void> validateTransition({
    required MakeOfferEntity offer,
    required OfferStatus nextStatus,
    required DateTime nowUtc,
    required OfferPolicyConfig policy,
  }) {
    if (offer.status.isTerminal) {
      return FailureResult<void>(
        ValidationFailure(
          message:
              'Đề xuất ${offer.offerId} đã ở trạng thái kết thúc (${offer.status.apiValue}).',
          code: 'OFFER_ALREADY_TERMINAL',
        ),
      );
    }
    if (nextStatus != OfferStatus.expired &&
        nowUtc.isAfter(offer.expiresAtUtc)) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Đề xuất giá đã hết thời hạn hiệu lực (EXPIRED).',
          code: 'OFFER_EXPIRED',
        ),
      );
    }
    if (nextStatus == OfferStatus.countered &&
        offer.counterRound >= policy.maxCounterRounds) {
      return FailureResult<void>(
        ValidationFailure(
          message:
              'Đã đạt giới hạn tối đa ${policy.maxCounterRounds} lượt đề xuất lại.',
          code: 'OFFER_COUNTER_LIMIT_REACHED',
        ),
      );
    }
    final allowedTargets = switch (offer.status) {
      OfferStatus.offerSent => const <OfferStatus>{
        OfferStatus.accepted,
        OfferStatus.countered,
        OfferStatus.rejected,
        OfferStatus.expired,
      },
      OfferStatus.countered => const <OfferStatus>{
        OfferStatus.accepted,
        OfferStatus.rejected,
        OfferStatus.expired,
      },
      _ => const <OfferStatus>{},
    };
    if (!allowedTargets.contains(nextStatus)) {
      return FailureResult<void>(
        ValidationFailure(
          message:
              'Chuyển trạng thái không hợp lệ: ${offer.status.apiValue} -> ${nextStatus.apiValue}.',
          code: 'OFFER_INVALID_TRANSITION',
        ),
      );
    }
    return const Success<void>(null);
  }

  /// Tính bảng tách giá All-in minh bạch tương ứng với `price_quote_id` sinh lại từ máy chủ.
  RegeneratedOfferQuoteBreakdown buildRegeneratedAllInQuote({
    required String priceQuoteId,
    required int rentalDays,
    required Money agreedDailyRate,
    required OfferPolicyConfig policy,
  }) {
    final rentalSubtotalVnd = agreedDailyRate.amount * rentalDays;
    final serviceFeeVnd = (rentalSubtotalVnd * policy.renterServiceFeeRate)
        .round();
    final insuranceFeeVnd = policy.dailyInsuranceRateVnd.amount * rentalDays;
    final totalVnd = rentalSubtotalVnd + serviceFeeVnd + insuranceFeeVnd;

    return RegeneratedOfferQuoteBreakdown(
      priceQuoteId: priceQuoteId,
      rentalDays: rentalDays,
      agreedDailyRate: agreedDailyRate,
      rentalSubtotal: Money.vnd(rentalSubtotalVnd),
      renterServiceFee: Money.vnd(serviceFeeVnd),
      tripInsuranceFee: Money.vnd(insuranceFeeVnd),
      totalCustomerPayable: Money.vnd(totalVnd),
    );
  }

  bool _coversWeekdaysOnly(
    DateTime startAtUtc,
    DateTime endAtUtc,
    int rentalDays,
  ) {
    final startVn = startAtUtc.toUtc().add(_vnOffset);
    final endVn = endAtUtc.toUtc().add(_vnOffset);
    final checkCount = rentalDays < 1 ? 1 : rentalDays;
    for (var i = 0; i < checkCount; i++) {
      final day = startVn.add(Duration(days: i));
      if (day.weekday == DateTime.saturday || day.weekday == DateTime.sunday) {
        return false;
      }
    }
    // Kiểm tra thêm ngày trả xe thực tế nếu nằm sang Thứ 7/Chủ nhật.
    final lastMomentVn = endVn.subtract(const Duration(minutes: 1));
    if (lastMomentVn.weekday == DateTime.saturday ||
        lastMomentVn.weekday == DateTime.sunday) {
      return false;
    }
    return true;
  }
}
