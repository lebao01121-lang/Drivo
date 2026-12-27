import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

/// Trạng thái máy chủ của đề xuất giá dài ngày có rào chắn (WS 4 — Make an Offer).
enum OfferStatus {
  offerSent('OFFER_SENT', 'Đã gửi đề xuất giá', 'Offer Sent'),
  countered('COUNTERED', 'Chủ xe đề xuất lại', 'Countered'),
  accepted(
    'ACCEPTED',
    'Đã chấp nhận · Đã cập nhật báo giá',
    'Accepted · Quote Updated',
  ),
  rejected('REJECTED', 'Đã từ chối đề xuất', 'Rejected'),
  expired('EXPIRED', 'Đề xuất đã hết hạn', 'Expired');

  const OfferStatus(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;

  bool get isTerminal =>
      this == OfferStatus.accepted ||
      this == OfferStatus.rejected ||
      this == OfferStatus.expired;

  static OfferStatus fromApi(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final value in OfferStatus.values) {
      if (value.apiValue == normalized) {
        return value;
      }
    }
    return OfferStatus.offerSent;
  }
}

/// Tham số rào chắn Make an Offer đọc động từ `SystemConfig` (KHÔNG hard-code).
@immutable
final class OfferPolicyConfig {
  const OfferPolicyConfig({
    required this.minRentalDays,
    required this.weekdaysOnly,
    required this.blockHolidaysAndPeakDates,
    required this.offerTtlMinutes,
    required this.maxCounterRounds,
    required this.renterServiceFeeRate,
    required this.dailyInsuranceRateVnd,
  });

  /// Số ngày thuê tối thiểu để bật tính năng đề xuất giá (mặc định cấu hình >= 4 ngày).
  final int minRentalDays;

  /// Chỉ cho phép đặt ngày thường (Thứ 2 – Thứ 6), chặn cuối tuần.
  final bool weekdaysOnly;

  /// Chặn toàn bộ dịp Lễ, Tết và ngày cao điểm.
  final bool blockHolidaysAndPeakDates;

  /// Thời hạn hiệu lực của mỗi đề xuất (phút).
  final int offerTtlMinutes;

  /// Số vòng thương lượng tối đa giữa hai bên.
  final int maxCounterRounds;

  /// Phí dịch vụ khách thuê đọc từ `SystemConfig` để tính lại giá All-in minh bạch.
  final double renterServiceFeeRate;

  /// Đơn giá bảo hiểm vật chất theo ngày đọc từ `SystemConfig`.
  final Money dailyInsuranceRateVnd;
}

/// Kết quả đánh giá rào chắn (guardrails) của đề xuất giá dài ngày.
@immutable
final class OfferGuardrailEvaluation {
  const OfferGuardrailEvaluation({
    required this.isAllowed,
    required this.rentalDays,
    required this.isWeekdayOnly,
    required this.isHolidayOrPeak,
    this.blockCode,
    this.reasonVi,
    this.reasonEn,
  });

  final bool isAllowed;
  final int rentalDays;
  final bool isWeekdayOnly;
  final bool isHolidayOrPeak;
  final String? blockCode;
  final String? reasonVi;
  final String? reasonEn;
}

/// Bảng tách giá All-in minh bạch sau khi máy chủ sinh lại `price_quote_id` mới.
@immutable
final class RegeneratedOfferQuoteBreakdown {
  const RegeneratedOfferQuoteBreakdown({
    required this.priceQuoteId,
    required this.rentalDays,
    required this.agreedDailyRate,
    required this.rentalSubtotal,
    required this.renterServiceFee,
    required this.tripInsuranceFee,
    required this.totalCustomerPayable,
  });

  final String priceQuoteId;
  final int rentalDays;
  final Money agreedDailyRate;
  final Money rentalSubtotal;
  final Money renterServiceFee;
  final Money tripInsuranceFee;
  final Money totalCustomerPayable;
}

/// Thực thể thẻ Make an Offer gắn với State Machine máy chủ (`OFFER_SENT -> ACCEPTED/COUNTERED/REJECTED/EXPIRED`).
@immutable
final class MakeOfferEntity {
  const MakeOfferEntity({
    required this.offerId,
    required this.bookingId,
    required this.vehicleId,
    required this.vehicleName,
    required this.startAtUtc,
    required this.endAtUtc,
    required this.rentalDays,
    required this.isWeekdayOnly,
    required this.isHolidayOrPeak,
    required this.listedDailyRate,
    required this.proposedDailyRate,
    required this.status,
    required this.counterRound,
    required this.createdAtUtc,
    required this.expiresAtUtc,
    this.counterDailyRate,
    this.regeneratedQuote,
    this.biometricProofToken,
    this.noteVi,
    this.autoAcceptedByHiddenFloor = false,
  });

  final String offerId;
  final String bookingId;
  final String vehicleId;
  final String vehicleName;
  final DateTime startAtUtc;
  final DateTime endAtUtc;
  final int rentalDays;
  final bool isWeekdayOnly;
  final bool isHolidayOrPeak;
  final Money listedDailyRate;
  final Money proposedDailyRate;
  final Money? counterDailyRate;
  final OfferStatus status;
  final int counterRound;
  final DateTime createdAtUtc;
  final DateTime expiresAtUtc;
  final RegeneratedOfferQuoteBreakdown? regeneratedQuote;
  final String? biometricProofToken;
  final String? noteVi;

  /// Máy chủ có thể tự động chấp nhận nếu giá đề xuất >= giá sàn ẩn của chủ xe.
  final bool autoAcceptedByHiddenFloor;

  Money get activeNegotiatedDailyRate => counterDailyRate ?? proposedDailyRate;

  bool isExpiredAt(DateTime nowUtc) =>
      status == OfferStatus.expired ||
      (!status.isTerminal && nowUtc.isAfter(expiresAtUtc));

  MakeOfferEntity copyWith({
    Money? counterDailyRate,
    OfferStatus? status,
    int? counterRound,
    RegeneratedOfferQuoteBreakdown? regeneratedQuote,
    String? biometricProofToken,
    String? noteVi,
    bool? autoAcceptedByHiddenFloor,
  }) {
    return MakeOfferEntity(
      offerId: offerId,
      bookingId: bookingId,
      vehicleId: vehicleId,
      vehicleName: vehicleName,
      startAtUtc: startAtUtc,
      endAtUtc: endAtUtc,
      rentalDays: rentalDays,
      isWeekdayOnly: isWeekdayOnly,
      isHolidayOrPeak: isHolidayOrPeak,
      listedDailyRate: listedDailyRate,
      proposedDailyRate: proposedDailyRate,
      counterDailyRate: counterDailyRate ?? this.counterDailyRate,
      status: status ?? this.status,
      counterRound: counterRound ?? this.counterRound,
      createdAtUtc: createdAtUtc,
      expiresAtUtc: expiresAtUtc,
      regeneratedQuote: regeneratedQuote ?? this.regeneratedQuote,
      biometricProofToken: biometricProofToken ?? this.biometricProofToken,
      noteVi: noteVi ?? this.noteVi,
      autoAcceptedByHiddenFloor:
          autoAcceptedByHiddenFloor ?? this.autoAcceptedByHiddenFloor,
    );
  }
}
