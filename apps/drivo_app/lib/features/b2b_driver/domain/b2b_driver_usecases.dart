import 'package:drivo_core/drivo_core.dart';

import 'b2b_driver_entities.dart';

/// Kiểm tra điều kiện chấp nhận lời mời Tài xế Doanh nghiệp từ Admin công ty.
final class ValidateCorporateInvitationAcceptUseCase {
  const ValidateCorporateInvitationAcceptUseCase();

  Result<void> call({
    required CorporateDriverInvitation invitation,
    required DateTime nowUtc,
  }) {
    if (invitation.status != B2bInvitationStatus.pending) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'B2B_INVITATION_NOT_PENDING',
          message:
              'Lời mời công tác từ ${invitation.companyName} đã ở trạng thái ${invitation.status.apiValue}.',
        ),
      );
    }

    if (!invitation.expiresAtUtc.isAfter(nowUtc)) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'B2B_INVITATION_EXPIRED',
          message: 'Lời mời Tài xế Doanh nghiệp đã hết hạn. Vui lòng liên hệ Admin công ty gửi lại lời mời mới.',
        ),
      );
    }

    return const Success<void>(null);
  }
}

/// Kiểm tra tuân thủ `BR-01` cho Tài xế Doanh nghiệp:
/// Bắt buộc chính người lái hoàn tất NFC eKYC CCCD + Liveness + GPLX cá nhân còn hạn.
final class ValidateB2bDriverBr01KycUseCase {
  const ValidateB2bDriverBr01KycUseCase();

  Result<void> call({
    required PersonalDriverKycState kyc,
    required DateTime nowUtc,
  }) {
    if (!kyc.nfcCccdVerified) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'B2B_DRIVER_NFC_CCCD_REQUIRED',
          message: 'Theo BR-01, tài xế doanh nghiệp phải tự xác thực CCCD gắn chip NFC cá nhân trước khi nhận xe.',
        ),
      );
    }

    if (!kyc.livenessVerified) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'B2B_DRIVER_LIVENESS_REQUIRED',
          message: 'Vui lòng hoàn tất bước kiểm tra khuôn mặt thực (Liveness) cá nhân.',
        ),
      );
    }

    if (!kyc.gplxVerified ||
        kyc.gplxExpiryUtc == null ||
        !kyc.gplxExpiryUtc!.isAfter(nowUtc)) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'B2B_DRIVER_GPLX_INVALID',
          message: 'Giấy phép lái xe cá nhân chưa được xác thực hoặc đã hết hạn (bắt buộc theo BR-01).',
        ),
      );
    }

    return const Success<void>(null);
  }
}

/// Kiểm tra toàn diện điều kiện nhận xe 16+ điểm / mở Chìa khóa số Tier-2 cho chuyến công tác B2B.
final class ValidateB2bTripHandoverEligibilityUseCase {
  const ValidateB2bTripHandoverEligibilityUseCase({
    this.kycValidator = const ValidateB2bDriverBr01KycUseCase(),
  });

  final ValidateB2bDriverBr01KycUseCase kycValidator;

  Result<void> call({
    required bool hasAcceptedCorporateInvite,
    required PersonalDriverKycState personalKyc,
    required CorporateCreditSummary creditSummary,
    required B2bAssignedTrip trip,
    required B2bDriverPolicyConfig policy,
    required DateTime nowUtc,
    int? capturedPointsForSubmit,
  }) {
    if (!hasAcceptedCorporateInvite) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'B2B_INVITATION_ACCEPTANCE_REQUIRED',
          message: 'Vui lòng chấp nhận lời mời ủy quyền từ Admin doanh nghiệp trước khi thực hiện chuyến công tác.',
        ),
      );
    }

    final kycCheck = kycValidator(kyc: personalKyc, nowUtc: nowUtc);
    if (kycCheck.isFailure) {
      return kycCheck;
    }

    if (creditSummary.isOverLimit) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'B2B_CORPORATE_CREDIT_LIMIT_EXCEEDED',
          message:
              'Tài khoản công nợ trả sau của ${creditSummary.companyName} đã vượt hạn mức (${creditSummary.creditLimit.format()}). Vui lòng liên hệ kế toán doanh nghiệp thanh toán sao kê qua TGTT/Ngân hàng.',
        ),
      );
    }

    if (policy.vatReadyRequiredForCorporateBilling &&
        (!trip.isB2bVatReady || !trip.vatReadinessTier.isVatReady)) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'B2B_VEHICLE_NOT_VAT_READY',
          message:
              'Xe ${trip.licensePlate} chưa đạt chuẩn B2B-Ready VAT (cần Pháp nhân / Hộ KD VAT / Đại lý duyệt VAT).',
        ),
      );
    }

    if (capturedPointsForSubmit != null &&
        capturedPointsForSubmit < policy.minHandoverPoints) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'HANDOVER_MIN_POINTS_NOT_MET',
          message:
              'Biên bản bàn giao yêu cầu tối thiểu ${policy.minHandoverPoints} điểm ảnh (hiện có $capturedPointsForSubmit điểm).',
        ),
      );
    }

    return const Success<void>(null);
  }
}

/// Tách bạch chi phí công ty trả sau (ghi nhận công nợ + VAT theo MST & Cost Center)
/// và phần phụ trội cá nhân (thanh toán riêng qua TGTT, KHÔNG dùng ví).
final class CalculateB2bExpenseSplitUseCase {
  const CalculateB2bExpenseSplitUseCase();

  B2bTripExpenseSplit call({
    required B2bAssignedTrip trip,
    Money additionalPersonalExcess = Money.zero,
  }) {
    final safeAdditional = additionalPersonalExcess.isNegative
        ? Money.zero
        : additionalPersonalExcess;
    return B2bTripExpenseSplit(
      corporatePostpaidAmount: trip.corporateBilledAmount,
      personalExcessAmount: trip.personalExcessAmount + safeAdditional,
      vatInvoiceIssuedToCompany:
          trip.isB2bVatReady && trip.vatReadinessTier.isVatReady,
      companyTaxCode: trip.companyTaxCode,
      costCenterCode: trip.costCenterCode,
    );
  }
}
