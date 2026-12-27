import 'package:drivo_core/drivo_core.dart';

import '../../../ev/domain/entities/ev_settlement_entities.dart';
import '../../../ev/domain/usecases/ev_soc_settlement_calculator.dart';
import '../entities/handover_entities.dart';

/// Kiểm tra điều kiện hoàn tất Check-in / Check-out 16+ điểm và Video ngắn Sprint 8 (`BR-06`).
final class HandoverCompletenessValidator {
  const HandoverCompletenessValidator();

  Result<void> validateCheckInSubmission({
    required String bookingStatusApi,
    required FaceCheckVerification? faceCheck,
    required List<HandoverPhotoEvidence> photos,
    required List<HandoverDocumentItem> documents,
    required int? odoKm,
    required String otpCode,
  }) {
    if (bookingStatusApi != 'READY_FOR_HANDOVER') {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Chỉ được mở khóa Check-in khi máy chủ xác nhận trạng thái READY_FOR_HANDOVER (đã hoàn tất thanh toán qua TGTT).',
          code: 'CHECKIN_NOT_READY',
        ),
      );
    }

    if (faceCheck == null || !faceCheck.matched) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Cần quét QR chuyến và hoàn tất so khớp khuôn mặt trực tiếp (Face-check) khớp hồ sơ eKYC.',
          code: 'CHECKIN_FACE_CHECK_REQUIRED',
        ),
      );
    }

    final capturedCodes = photos.map((p) => p.checkpointCode).toSet();
    final missingCount = HandoverCheckpoint.required16Points
        .where((spec) => !capturedCodes.contains(spec.code))
        .length;
    if (missingCount > 0) {
      return FailureResult<void>(
        ValidationFailure(
          message:
              'Biên bản Check-in cần đủ 16+ điểm chụp trực tiếp qua camera (còn thiếu $missingCount điểm).',
          code: 'CHECKIN_INCOMPLETE_POINTS',
        ),
      );
    }

    final missingRequiredDoc = documents.any(
      (doc) => doc.requiredForHandover && !doc.checked,
    );
    if (missingRequiredDoc) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Vui lòng kiểm tra đủ các giấy tờ xe bắt buộc trước khi ký biên bản.',
          code: 'CHECKIN_MISSING_DOCUMENTS',
        ),
      );
    }

    if (odoKm == null || odoKm < 0) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Chỉ số ODO nhận xe không hợp lệ.',
          code: 'CHECKIN_INVALID_ODO',
        ),
      );
    }

    if (otpCode.trim().length != 6) {
      return const FailureResult<void>(
        ValidationFailure(
          message:
              'Vui lòng nhập mã OTP 6 chữ số để ký xác nhận biên bản bàn giao.',
          code: 'HANDOVER_INVALID_OTP',
        ),
      );
    }

    return const Success<void>(null);
  }

  Result<void> validateCheckOutSubmission({
    required String bookingStatusApi,
    required List<HandoverPhotoEvidence> checkOutPhotos,
    required int checkInOdoKm,
    required int checkOutOdoKm,
    required Money requestedCleaningFee,
    required Money etcTolls,
    required bool hasSurchargeEvidence,
    required bool hasDispute,
    required String? disputeReason,
    required String otpCode,
  }) {
    if (bookingStatusApi != 'IN_PROGRESS' && bookingStatusApi != 'OVERDUE') {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Chỉ được Check-out khi chuyến đi đang ở trạng thái IN_PROGRESS hoặc OVERDUE.',
          code: 'CHECKOUT_INVALID_STATUS',
        ),
      );
    }

    final capturedCodes = checkOutPhotos.map((p) => p.checkpointCode).toSet();
    final missingCount = HandoverCheckpoint.required16Points
        .where((spec) => !capturedCodes.contains(spec.code))
        .length;
    if (missingCount > 0) {
      return FailureResult<void>(
        ValidationFailure(
          message:
              'Biên bản Check-out cần đủ 16+ điểm chụp đối chiếu song song với Check-in (còn thiếu $missingCount điểm).',
          code: 'CHECKOUT_INCOMPLETE_POINTS',
        ),
      );
    }

    if (checkOutOdoKm < checkInOdoKm) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Chỉ số ODO trả xe không được nhỏ hơn ODO lúc nhận xe.',
          code: 'CHECKOUT_INVALID_ODO',
        ),
      );
    }

    if ((requestedCleaningFee.amount > 0 || etcTolls.amount > 0) &&
        !hasSurchargeEvidence) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Phụ phí vệ sinh hoặc cầu đường ETC bắt buộc phải có ảnh/biên lai chứng minh.',
          code: 'CHECKOUT_SURCHARGE_EVIDENCE_REQUIRED',
        ),
      );
    }

    if (hasDispute &&
        (disputeReason == null || disputeReason.trim().length < 10)) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Vui lòng mô tả lý do bất đồng tối thiểu 10 ký tự khi chuyển sang DISPUTED.',
          code: 'CHECKOUT_DISPUTE_REASON_REQUIRED',
        ),
      );
    }

    if (otpCode.trim().length != 6) {
      return const FailureResult<void>(
        ValidationFailure(
          message:
              'Vui lòng nhập mã OTP 6 chữ số để xác nhận bảng kê Check-out.',
          code: 'HANDOVER_INVALID_OTP',
        ),
      );
    }

    return const Success<void>(null);
  }

  /// Kiểm tra thời lượng Video ngắn bàn giao (Sprint 8: 30–60 giây).
  Result<void> validateShortVideoDuration({
    required int durationSeconds,
    required int minSeconds,
    required int maxSeconds,
  }) {
    if (durationSeconds < minSeconds || durationSeconds > maxSeconds) {
      return FailureResult<void>(
        ValidationFailure(
          message:
              'Video ngắn bàn giao cần có thời lượng từ $minSeconds đến $maxSeconds giây.',
          code: 'HANDOVER_VIDEO_DURATION_OUT_OF_RANGE',
        ),
      );
    }
    return const Success<void>(null);
  }
}

/// Bộ tính quyết toán phụ phí Check-out & hoàn cọc (`BR-03`, `BR-13`).
///
/// Công thức chuẩn:
/// - `Actual_Km = max(0, ODO_Checkout - ODO_Checkin)`
/// - `Over_Km_Fee = max(0, Actual_Km - (Km_Limit_Per_Day * Rental_Days)) * Over_Km_Rate`
/// - `Late_Fee = (Late_Minutes <= freeLateMinutes) ? 0 : (Late_Hours > fullDayThreshold) ? Daily_Rate : ceil(Late_Hours) * Hourly_Late_Rate`
/// - `EV_Battery_Fee`: ủy quyền `EvSocSettlementCalculator` (`BR-13`)
/// - `Deposit_Refund_Now = max(0, Deposit_Guarantee - Total_Surcharge - Fine_Hold_30d)`
final class CheckoutSettlementCalculator {
  const CheckoutSettlementCalculator({EvSocSettlementCalculator? evCalculator})
    : _evCalculator = evCalculator ?? const EvSocSettlementCalculator();

  final EvSocSettlementCalculator _evCalculator;

  Result<CheckoutSettlementResult> calculate(CheckoutSettlementInput input) {
    if (input.checkOutOdoKm < input.checkInOdoKm) {
      return const FailureResult<CheckoutSettlementResult>(
        ValidationFailure(
          message: 'Chỉ số ODO Check-out nhỏ hơn ODO Check-in.',
          code: 'SETTLEMENT_INVALID_ODO',
        ),
      );
    }
    if (input.rentalDays <= 0) {
      return const FailureResult<CheckoutSettlementResult>(
        ValidationFailure(
          message: 'Số ngày thuê phải lớn hơn 0.',
          code: 'SETTLEMENT_INVALID_DAYS',
        ),
      );
    }

    final cfg = input.config;

    // 1. Vượt km
    final actualKm = input.checkOutOdoKm - input.checkInOdoKm;
    final includedKm = cfg.kmLimitPerDay * input.rentalDays;
    final overKm = actualKm > includedKm ? actualKm - includedKm : 0;
    final overKmFee = Money.vnd(overKm * cfg.overKmRate.amount);

    // 2. Trả trễ
    final lateMinutesRaw = input.actualReturnAtUtc
        .difference(input.scheduledReturnAtUtc)
        .inMinutes;
    final lateMinutes = lateMinutesRaw > 0 ? lateMinutesRaw : 0;
    final Money lateFee;
    if (lateMinutes <= cfg.freeLateMinutes) {
      lateFee = Money.zero;
    } else {
      final lateHours = lateMinutes / 60.0;
      if (lateHours > cfg.fullDayLateThresholdHours) {
        lateFee = cfg.dailyBaseRate;
      } else {
        final billedHours = lateHours.ceil();
        final computed = billedHours * cfg.hourlyLateRate.amount;
        // Không vượt trần giá thuê 1 ngày
        lateFee = Money.vnd(
          computed > cfg.dailyBaseRate.amount
              ? cfg.dailyBaseRate.amount
              : computed,
        );
      }
    }

    // 3. Nhiên liệu hoặc Pin EV (BR-13)
    Money fuelOrEvFee = Money.zero;
    if (input.isElectricVehicle) {
      if (input.evBatteryCapacityKwh != null &&
          input.checkInEvSocPercent != null &&
          input.checkOutEvSocPercent != null) {
        final evRes = _evCalculator.calculate(
          EvBatterySettlementInput(
            bookingId: input.bookingId,
            vehicleName: 'EV',
            isVinFastWhitePlate: false,
            batteryCapacityKwh: input.evBatteryCapacityKwh!,
            socInPercent: input.checkInEvSocPercent!,
            socOutPercent: input.checkOutEvSocPercent!,
            policy: EvSettlementPolicyConfig(
              socTolerancePercent: cfg.evSocTolerancePercent,
              kwhUnitPriceVnd: cfg.evKwhUnitPrice,
            ),
          ),
        );
        if (evRes is FailureResult<EvBatterySettlementResult>) {
          return FailureResult<CheckoutSettlementResult>(evRes.error);
        }
        fuelOrEvFee =
            (evRes as Success<EvBatterySettlementResult>).value.evBatteryFee;
      }
    } else if (input.checkInFuelPercent != null &&
        input.checkOutFuelPercent != null) {
      final missingPercent =
          input.checkInFuelPercent! - input.checkOutFuelPercent!;
      if (missingPercent > 0) {
        final missingTenths = (missingPercent / 10.0).ceil();
        fuelOrEvFee = Money.vnd(
          missingTenths * cfg.fuelMissingUnitPricePerTenth.amount,
        );
      }
    }

    // 4. Vệ sinh có trần theo quy chế sàn
    final cleaningAmount = input.requestedCleaningFee.amount < 0
        ? 0
        : (input.requestedCleaningFee.amount > cfg.maxCleaningFee.amount
              ? cfg.maxCleaningFee.amount
              : input.requestedCleaningFee.amount);
    final cleaningCapped = Money.vnd(cleaningAmount);

    final etcAmount = input.etcTolls.amount < 0 ? 0 : input.etcTolls.amount;
    final etcTolls = Money.vnd(etcAmount);

    final damageAmount = input.approvedDamageFee.amount < 0
        ? 0
        : input.approvedDamageFee.amount;
    final approvedDamage = Money.vnd(damageAmount);

    final totalSurcharge =
        overKmFee +
        lateFee +
        fuelOrEvFee +
        cleaningCapped +
        etcTolls +
        approvedDamage;

    // 5. Hoàn cọc tức thì sau Check-out (giữ lại Fine_Hold_30d <= 30 ngày tại TGTT).
    // Nếu DISPUTED -> đóng băng cọc tại TGTT (Deposit_Refund_Now = 0 cho tới khi Admin phân xử).
    final int refundNowRaw;
    if (input.hasDispute) {
      refundNowRaw = 0;
    } else {
      final candidate =
          input.depositGuarantee.amount -
          totalSurcharge.amount -
          cfg.fineHold30d.amount;
      refundNowRaw = candidate > 0 ? candidate : 0;
    }

    return Success<CheckoutSettlementResult>(
      CheckoutSettlementResult(
        actualKm: actualKm,
        includedKmAllowance: includedKm,
        overKm: overKm,
        overKmFee: overKmFee,
        lateMinutes: lateMinutes,
        lateFee: lateFee,
        fuelOrEvFee: fuelOrEvFee,
        cleaningFeeCapped: cleaningCapped,
        etcTolls: etcTolls,
        approvedDamageFee: approvedDamage,
        totalSurcharge: totalSurcharge,
        depositGuarantee: input.depositGuarantee,
        fineHold30d: cfg.fineHold30d,
        depositRefundNow: Money.vnd(refundNowRaw),
        hasDispute: input.hasDispute,
        resultingBookingStatusApi: input.hasDispute
            ? 'DISPUTED'
            : 'SETTLEMENT_WINDOW_24H',
      ),
    );
  }
}

/// Kiểm định kết quả xác nhận 1 chạm từ gợi ý OCR táp-lô trên thiết bị (WS 6).
final class DashboardOcrConfirmationValidator {
  const DashboardOcrConfirmationValidator();

  Result<DashboardOcrSuggestion> confirmSuggestion({
    required DashboardOcrSuggestion suggestion,
    required int odoKm,
    required bool isElectricVehicle,
    double? evSocPercent,
    int? rangeKm,
    int? fuelPercent,
  }) {
    if (odoKm < 0) {
      return const FailureResult<DashboardOcrSuggestion>(
        ValidationFailure(
          message: 'Chỉ số ODO xác nhận từ OCR không được âm.',
          code: 'OCR_INVALID_ODO',
        ),
      );
    }
    if (isElectricVehicle) {
      if (evSocPercent == null || evSocPercent < 0 || evSocPercent > 100) {
        return const FailureResult<DashboardOcrSuggestion>(
          ValidationFailure(
            message: 'Chỉ số %SoC pin EV phải nằm trong khoảng 0 đến 100.',
            code: 'OCR_INVALID_SOC',
          ),
        );
      }
      if (rangeKm != null && rangeKm < 0) {
        return const FailureResult<DashboardOcrSuggestion>(
          ValidationFailure(
            message: 'Quãng đường dự kiến (Range km) không được âm.',
            code: 'OCR_INVALID_RANGE',
          ),
        );
      }
    } else if (fuelPercent != null && (fuelPercent < 0 || fuelPercent > 100)) {
      return const FailureResult<DashboardOcrSuggestion>(
        ValidationFailure(
          message: 'Mức nhiên liệu (%) phải nằm trong khoảng 0 đến 100.',
          code: 'OCR_INVALID_FUEL',
        ),
      );
    }

    return Success<DashboardOcrSuggestion>(
      suggestion.copyWith(
        userConfirmed: true,
        confirmedOdoKm: odoKm,
        confirmedEvSocPercent: isElectricVehicle ? evSocPercent : null,
        confirmedRangeKm: isElectricVehicle ? rangeKm : null,
        confirmedFuelPercent: isElectricVehicle ? null : fuelPercent,
      ),
    );
  }
}
