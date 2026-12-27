import 'package:drivo_core/drivo_core.dart';

import '../../fleet/domain/fleet_role.dart';
import 'fines_entities.dart';

/// Tự động đối chiếu thông báo phạt nguội với khung giờ hợp đồng `[start_at, end_at]` (BR-08).
final class MatchFineToBookingUseCase {
  const MatchFineToBookingUseCase();

  /// Chuẩn hóa biển số bỏ dấu gạch, dấu chấm và khoảng trắng để khớp chính xác.
  String normalizeLicensePlate(String raw) {
    return raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  }

  /// Trả về khung hợp đồng khớp biển số và thỏa mãn `startAtUtc <= violationAtUtc <= endAtUtc`.
  OwnerBookingFineWindow? call({
    required String licensePlate,
    required DateTime violationAtUtc,
    required List<OwnerBookingFineWindow> candidateWindows,
  }) {
    final targetPlate = normalizeLicensePlate(licensePlate);
    if (targetPlate.isEmpty) {
      return null;
    }
    final violation = violationAtUtc.toUtc();
    for (final window in candidateWindows) {
      final windowPlate = normalizeLicensePlate(window.licensePlate);
      if (windowPlate != targetPlate) {
        continue;
      }
      final start = window.startAtUtc.toUtc();
      final end = window.endAtUtc.toUtc();
      final isWithinRange =
          !violation.isBefore(start) && !violation.isAfter(end);
      if (isWithinRange) {
        return window;
      }
    }
    return null;
  }
}

/// Tính toán bù trừ từ khoản giữ cọc phạt nguội `Fine_Hold_30d` tại TGTT (BR-08).
final class CalculateFineHoldOffsetUseCase {
  const CalculateFineHoldOffsetUseCase();

  FineHoldOffsetBreakdown call({
    required Money fineAmount,
    required OwnerBookingFineWindow bookingWindow,
    required DateTime serverNowUtc,
  }) {
    final holdActive = !serverNowUtc.toUtc().isAfter(
      bookingWindow.fineHoldExpiresAtUtc.toUtc(),
    );
    if (!holdActive || bookingWindow.fineHold30dRemaining.amount <= 0) {
      return FineHoldOffsetBreakdown(
        holdActive: false,
        offsetFromFineHold: Money.zero,
        remainingFineHoldAfterOffset: Money.zero,
        uncoveredBalanceToCollect: fineAmount,
      );
    }

    final holdAvailable = bookingWindow.fineHold30dRemaining.amount;
    final offsetVnd = fineAmount.amount < holdAvailable
        ? fineAmount.amount
        : holdAvailable;
    final remainingHoldVnd = holdAvailable - offsetVnd;
    final uncoveredVnd = fineAmount.amount - offsetVnd;

    return FineHoldOffsetBreakdown(
      holdActive: true,
      offsetFromFineHold: Money.vnd(offsetVnd),
      remainingFineHoldAfterOffset: Money.vnd(remainingHoldVnd),
      uncoveredBalanceToCollect: Money.vnd(uncoveredVnd),
    );
  }
}

/// Kiểm tra điều kiện nộp thông báo phạt nguội & tính hạn lưu chứng cứ tối thiểu ≥ 12 tháng.
final class ValidateTrafficFineSubmissionUseCase {
  const ValidateTrafficFineSubmissionUseCase({
    this.permissionPolicy = const FleetPermissionPolicy(),
  });

  final FleetPermissionPolicy permissionPolicy;

  Result<void> call({
    required FleetMemberRole actorRole,
    required String licensePlate,
    required String authorityNoticeCode,
    required Money fineAmount,
    required String noticeImageMediaId,
  }) {
    final auth = permissionPolicy.assertAuthorized(
      actorRole,
      OwnerModuleCapability.manageTrafficFines,
      customMessage: 'Chỉ Chủ xe / Chủ bãi (FLEET_OWNER) mới được lập hồ sơ phạt nguội và đối soát cọc.',
    );
    if (auth.isFailure) {
      return auth;
    }

    if (licensePlate.trim().length < 6) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'FINE_PLATE_INVALID',
          message: 'Biển số xe vi phạm không hợp lệ.',
        ),
      );
    }
    if (authorityNoticeCode.trim().length < 4) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'FINE_NOTICE_CODE_REQUIRED',
          message: 'Vui lòng nhập mã thông báo vi phạm VNeTraffic / CSGT.',
        ),
      );
    }
    if (fineAmount.amount <= 0) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'FINE_AMOUNT_INVALID',
          message: 'Số tiền phạt phải lớn hơn 0 đ.',
        ),
      );
    }
    if (noticeImageMediaId.trim().isEmpty) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'FINE_NOTICE_PHOTO_REQUIRED',
          message: 'Vui lòng tải ảnh chụp thông báo VNeTraffic / VNeID / CSGT làm chứng cứ.',
        ),
      );
    }

    return const Success<void>(null);
  }

  /// Tính mốc lưu trữ tối thiểu cho Hồ sơ giải trình CSGT (ít nhất 12 tháng theo NĐ 168/2024).
  DateTime computeRetentionUntilUtc({
    required DateTime generatedAtUtc,
    required FinesPolicyConfig policy,
  }) {
    final months = policy.evidenceRetentionMonths < 12
        ? 12
        : policy.evidenceRetentionMonths;
    final utc = generatedAtUtc.toUtc();
    return DateTime.utc(
      utc.year,
      utc.month + months,
      utc.day,
      utc.hour,
      utc.minute,
    );
  }
}

/// Đánh giá trạng thái Circuit Breaker cho Thí điểm Hỗ trợ Phạt nguội V1.5 (BR-08).
///
/// Tự động đóng cờ `flag_v15_fine_support_pilot` ngay khi `loss_ratio > ngưỡng cấu hình` (mặc định 80%).
final class EvaluateFineSupportCircuitBreakerUseCase {
  const EvaluateFineSupportCircuitBreakerUseCase();

  FineSupportPilotEvaluation call({required FineSupportPilotPolicy policy}) {
    if (!policy.featureFlagEnabled) {
      return FineSupportPilotEvaluation(
        breakerStatus: FineSupportBreakerStatus.disabled,
        isAcceptingNewClaims: false,
        effectiveCapPerCase: Money.zero,
        currentLossRatioPercent: policy.currentLossRatioPercent,
        circuitBreakerThresholdPercent: policy.circuitBreakerLossRatioPercent,
        statusMessageVi: 'Cờ thí điểm flag_v15_fine_support_pilot hiện đang TẮT theo cấu hình phát hành.',
      );
    }

    if (policy.currentLossRatioPercent >
        policy.circuitBreakerLossRatioPercent) {
      final reason =
          'Loss ratio đạt ${policy.currentLossRatioPercent.toStringAsFixed(1)}% '
          '(vượt ngưỡng ${policy.circuitBreakerLossRatioPercent.toStringAsFixed(0)}%) — '
          'Circuit Breaker đã tự động đóng flag_v15_fine_support_pilot.';
      return FineSupportPilotEvaluation(
        breakerStatus: FineSupportBreakerStatus.trippedClosed,
        isAcceptingNewClaims: false,
        effectiveCapPerCase: Money.zero,
        currentLossRatioPercent: policy.currentLossRatioPercent,
        circuitBreakerThresholdPercent: policy.circuitBreakerLossRatioPercent,
        statusMessageVi: reason,
        autoClosedReason: reason,
      );
    }

    if (policy.currentLossRatioPercent >= policy.warningLossRatioPercent) {
      return FineSupportPilotEvaluation(
        breakerStatus: FineSupportBreakerStatus.warning,
        isAcceptingNewClaims: true,
        effectiveCapPerCase: policy.supportCapPerCase,
        currentLossRatioPercent: policy.currentLossRatioPercent,
        circuitBreakerThresholdPercent: policy.circuitBreakerLossRatioPercent,
        statusMessageVi:
            'Thí điểm đang mở với trần ${policy.supportCapPerCase.format()}/vụ · '
            'Cảnh báo loss ratio ${policy.currentLossRatioPercent.toStringAsFixed(1)}% '
            '(tự ngắt khi > ${policy.circuitBreakerLossRatioPercent.toStringAsFixed(0)}%).',
      );
    }

    return FineSupportPilotEvaluation(
      breakerStatus: FineSupportBreakerStatus.active,
      isAcceptingNewClaims: true,
      effectiveCapPerCase: policy.supportCapPerCase,
      currentLossRatioPercent: policy.currentLossRatioPercent,
      circuitBreakerThresholdPercent: policy.circuitBreakerLossRatioPercent,
      statusMessageVi:
          'Thí điểm hỗ trợ phạt nguội có trần ${policy.supportCapPerCase.format()}/vụ đang hoạt động ổn định '
          '(loss ratio ${policy.currentLossRatioPercent.toStringAsFixed(1)}%).',
    );
  }
}

/// Tính mức hỗ trợ hợp lệ từ quỹ thí điểm sau khi đã bù trừ `Fine_Hold_30d` (BR-08).
final class CalculateFinePilotSupportAmountUseCase {
  const CalculateFinePilotSupportAmountUseCase();

  Result<Money> call({
    required TrafficFineCase fineCase,
    required FineSupportPilotEvaluation pilotEvaluation,
  }) {
    if (!pilotEvaluation.isAcceptingNewClaims) {
      return FailureResult<Money>(
        ValidationFailure(
          code: 'FINE_SUPPORT_PILOT_CLOSED',
          message:
              pilotEvaluation.autoClosedReason ??
              pilotEvaluation.statusMessageVi,
        ),
      );
    }

    if (fineCase.matchedBookingId == null) {
      return const FailureResult<Money>(
        ValidationFailure(
          code: 'FINE_SUPPORT_UNMATCHED_BOOKING',
          message: 'Chỉ áp dụng thí điểm hỗ trợ cho hồ sơ đã khớp khung giờ hợp đồng.',
        ),
      );
    }

    final uncoveredVnd =
        fineCase.fineAmount.amount - fineCase.fineHoldOffsetAmount.amount;
    if (uncoveredVnd <= 0) {
      return const Success<Money>(Money.zero);
    }

    final capVnd = pilotEvaluation.effectiveCapPerCase.amount;
    final eligibleVnd = uncoveredVnd < capVnd ? uncoveredVnd : capVnd;
    return Success<Money>(Money.vnd(eligibleVnd));
  }
}
