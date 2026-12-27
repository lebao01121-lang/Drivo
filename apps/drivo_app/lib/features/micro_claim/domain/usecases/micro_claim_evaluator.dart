import 'package:drivo_core/drivo_core.dart';

import '../entities/micro_claim_entities.dart';

/// Bộ đánh giá quy tắc Quick Micro-Claim 2 bước & Ma trận Loại trừ (`BR-07`, WS 4).
final class MicroClaimEvaluator {
  const MicroClaimEvaluator();

  MicroClaimEligibilityResult evaluateEligibility({
    required String bookingStatusApi,
    required Money proposedAmount,
    required Set<MicroClaimExclusionFactor> checkedExclusions,
    required MicroClaimPolicyConfig policy,
  }) {
    if (bookingStatusApi != 'IN_PROGRESS' &&
        bookingStatusApi != 'SETTLEMENT_WINDOW_24H') {
      return MicroClaimEligibilityResult(
        eligible: false,
        routeToInsuranceOrDispute: false,
        triggeredExclusions: checkedExclusions,
        blockCode: 'MICRO_CLAIM_INVALID_BOOKING_STATUS',
        reasonVi: 'Quick Micro-Claim chỉ khả dụng khi trả xe (Check-out) hoặc trong cửa sổ đối soát 24 giờ (SETTLEMENT_WINDOW_24H).',
        reasonEn: 'Quick Micro-Claim is only available at Check-out or during SETTLEMENT_WINDOW_24H.',
      );
    }

    if (checkedExclusions.isNotEmpty) {
      final labelsVi = checkedExclusions.map((e) => e.labelVi).join(', ');
      return MicroClaimEligibilityResult(
        eligible: false,
        routeToInsuranceOrDispute: true,
        triggeredExclusions: checkedExclusions,
        blockCode: 'MICRO_CLAIM_EXCLUSION_TRIGGERED',
        reasonVi:
            'Phát hiện yếu tố loại trừ ($labelsVi). Tự động chặn Micro-Claim và chuyển thẳng sang Bảo hiểm chuẩn / Trung tâm Tranh chấp.',
        reasonEn: 'Exclusion matrix triggered. Micro-Claim blocked — routing directly to Insurance / Dispute Center.',
      );
    }

    if (proposedAmount.amount <= 0) {
      return const MicroClaimEligibilityResult(
        eligible: false,
        routeToInsuranceOrDispute: false,
        triggeredExclusions: <MicroClaimExclusionFactor>{},
        blockCode: 'MICRO_CLAIM_INVALID_AMOUNT',
        reasonVi: 'Mức khấu trừ Micro-Claim phải lớn hơn 0 đ.',
        reasonEn: 'Micro-Claim amount must be greater than zero.',
      );
    }

    if (proposedAmount.amount >= policy.maxCapVnd.amount) {
      return MicroClaimEligibilityResult(
        eligible: false,
        routeToInsuranceOrDispute: true,
        triggeredExclusions: const <MicroClaimExclusionFactor>{},
        blockCode: 'MICRO_CLAIM_EXCEEDS_CAP',
        reasonVi:
            'Thiệt hại chạm hoặc vượt trần Micro-Claim (${policy.maxCapVnd.format()}). Tự động chuyển sang Bảo hiểm chuẩn / Trung tâm Tranh chấp.',
        reasonEn:
            'Damage reaches or exceeds the Micro-Claim cap (${policy.maxCapVnd.format()}). Routing to Insurance / Dispute Center.',
      );
    }

    return const MicroClaimEligibilityResult(
      eligible: true,
      routeToInsuranceOrDispute: false,
      triggeredExclusions: <MicroClaimExclusionFactor>{},
    );
  }

  /// Bước 1: Khấu trừ tức thì theo bảng giá tham chiếu & giải tỏa phần cọc/pre-auth còn lại.
  Result<MicroClaimCaseEntity> applyStep1InstantSettlement({
    required MicroClaimCaseEntity claimCase,
    required MicroClaimPolicyConfig policy,
    required String biometricProofToken,
  }) {
    if (claimCase.isEscalated) {
      return const FailureResult<MicroClaimCaseEntity>(
        ValidationFailure(
          message: 'Hồ sơ thuộc diện loại trừ — không thể chốt Micro-Claim, vui lòng chuyển sang Dispute Center.',
          code: 'MICRO_CLAIM_ESCALATED_BLOCKED',
        ),
      );
    }
    if (claimCase.status != MicroClaimStatus.proposedStep1) {
      return FailureResult<MicroClaimCaseEntity>(
        ValidationFailure(
          message:
              'Chỉ có thể xác nhận Bước 1 khi hồ sơ ở trạng thái PROPOSED_STEP_1 (hiện tại: ${claimCase.status.apiValue}).',
          code: 'MICRO_CLAIM_INVALID_STEP1_STATE',
        ),
      );
    }
    if (biometricProofToken.trim().isEmpty) {
      return const FailureResult<MicroClaimCaseEntity>(
        UnauthorizedFailure(
          message: 'Bắt buộc xác thực sinh trắc học (local_auth) trước khi chốt khấu trừ Micro-Claim.',
          code: 'MICRO_CLAIM_BIOMETRIC_REQUIRED',
        ),
      );
    }

    final deductAmount = claimCase.selectedItem.fixedPrice.amount;
    final cappedDeduct = deductAmount < policy.maxCapVnd.amount
        ? deductAmount
        : policy.maxCapVnd.amount - 1;
    final effectiveDeduct =
        cappedDeduct > claimCase.depositOrPreAuthAvailable.amount
        ? claimCase.depositOrPreAuthAvailable.amount
        : cappedDeduct;
    final releasedRaw =
        claimCase.depositOrPreAuthAvailable.amount - effectiveDeduct;

    return Success<MicroClaimCaseEntity>(
      claimCase.copyWith(
        step: MicroClaimStep.step1InstantReference,
        status: MicroClaimStatus.settledStep1Instant,
        settledAmount: Money.vnd(effectiveDeduct),
        heldAmountForGarage: Money.zero,
        releasedDepositAmount: Money.vnd(releasedRaw > 0 ? releasedRaw : 0),
        biometricProofToken: biometricProofToken,
      ),
    );
  }

  /// Bước 2: Khách thuê từ chối bảng giá cố định -> giữ tối đa trần cấu hình trong `garageHoldHours` (72h)
  /// và giải tỏa ngay toàn bộ phần cọc/pre-auth dư còn lại.
  Result<MicroClaimCaseEntity> applyStep2Hold72h({
    required MicroClaimCaseEntity claimCase,
    required MicroClaimPolicyConfig policy,
    required DateTime nowUtc,
    required String biometricProofToken,
  }) {
    if (claimCase.isEscalated) {
      return const FailureResult<MicroClaimCaseEntity>(
        ValidationFailure(
          message: 'Hồ sơ thuộc diện loại trừ — chuyển thẳng sang Bảo hiểm / Dispute Center.',
          code: 'MICRO_CLAIM_ESCALATED_BLOCKED',
        ),
      );
    }
    if (claimCase.status != MicroClaimStatus.proposedStep1) {
      return const FailureResult<MicroClaimCaseEntity>(
        ValidationFailure(
          message: 'Chỉ chuyển sang Bước 2 (giữ 72h chờ hóa đơn garage) từ trạng thái đề xuất Bước 1.',
          code: 'MICRO_CLAIM_INVALID_STEP2_TRANSITION',
        ),
      );
    }
    if (biometricProofToken.trim().isEmpty) {
      return const FailureResult<MicroClaimCaseEntity>(
        UnauthorizedFailure(
          message: 'Bắt buộc xác thực sinh trắc học (local_auth) để chuyển sang giữ cọc 72h chờ báo giá garage.',
          code: 'MICRO_CLAIM_BIOMETRIC_REQUIRED',
        ),
      );
    }

    final holdAmountVnd =
        claimCase.depositOrPreAuthAvailable.amount < policy.maxCapVnd.amount
        ? claimCase.depositOrPreAuthAvailable.amount
        : policy.maxCapVnd.amount;
    final releaseNowVnd =
        claimCase.depositOrPreAuthAvailable.amount - holdAmountVnd;

    return Success<MicroClaimCaseEntity>(
      claimCase.copyWith(
        step: MicroClaimStep.step2GarageHold72h,
        status: MicroClaimStatus.holding72hForGarageQuote,
        settledAmount: Money.zero,
        heldAmountForGarage: Money.vnd(holdAmountVnd),
        releasedDepositAmount: Money.vnd(releaseNowVnd > 0 ? releaseNowVnd : 0),
        holdExpiresAtUtc: nowUtc.add(Duration(hours: policy.garageHoldHours)),
        biometricProofToken: biometricProofToken,
      ),
    );
  }

  /// Tự động quyết toán Bước 2 dựa trên hóa đơn garage chính thức, có trần tối đa bằng khoản đang giữ.
  Result<MicroClaimCaseEntity> applyStep2GarageInvoiceSettlement({
    required MicroClaimCaseEntity claimCase,
    required GarageInvoiceEvidence invoice,
    required DateTime nowUtc,
  }) {
    if (claimCase.status != MicroClaimStatus.holding72hForGarageQuote) {
      return const FailureResult<MicroClaimCaseEntity>(
        ValidationFailure(
          message: 'Hồ sơ không ở trạng thái tạm giữ 72h chờ hóa đơn garage.',
          code: 'MICRO_CLAIM_NOT_HOLDING_72H',
        ),
      );
    }
    if (invoice.invoiceAmount.amount < 0) {
      return const FailureResult<MicroClaimCaseEntity>(
        ValidationFailure(
          message: 'Giá trị hóa đơn garage không hợp lệ.',
          code: 'MICRO_CLAIM_INVALID_INVOICE',
        ),
      );
    }

    final isExpired =
        claimCase.holdExpiresAtUtc != null &&
        nowUtc.isAfter(claimCase.holdExpiresAtUtc!);
    if (isExpired) {
      // Quá 72h không có hóa đơn -> tự động giải tỏa toàn bộ khoản tạm giữ cho khách thuê.
      final totalReleased =
          claimCase.releasedDepositAmount.amount +
          claimCase.heldAmountForGarage.amount;
      return Success<MicroClaimCaseEntity>(
        claimCase.copyWith(
          status: MicroClaimStatus.settledStep2GarageInvoice,
          settledAmount: Money.zero,
          heldAmountForGarage: Money.zero,
          releasedDepositAmount: Money.vnd(totalReleased),
        ),
      );
    }

    final capVnd = claimCase.heldAmountForGarage.amount;
    final settledVnd = invoice.invoiceAmount.amount > capVnd
        ? capVnd
        : invoice.invoiceAmount.amount;
    final refundFromHoldVnd = capVnd - settledVnd;
    final totalReleased =
        claimCase.releasedDepositAmount.amount + refundFromHoldVnd;

    return Success<MicroClaimCaseEntity>(
      claimCase.copyWith(
        status: MicroClaimStatus.settledStep2GarageInvoice,
        settledAmount: Money.vnd(settledVnd),
        heldAmountForGarage: Money.zero,
        releasedDepositAmount: Money.vnd(totalReleased),
        garageInvoice: invoice,
      ),
    );
  }
}
