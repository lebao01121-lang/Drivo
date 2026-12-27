import 'package:drivo_core/drivo_core.dart';

/// Trạng thái lời mời Tài xế Doanh nghiệp được ủy quyền từ Admin công ty (WS 4).
enum B2bInvitationStatus {
  pending('PENDING', 'Chờ xác nhận', 'Pending Acceptance'),
  accepted('ACCEPTED', 'Đã chấp nhận', 'Accepted'),
  declined('DECLINED', 'Đã từ chối', 'Declined'),
  expired('EXPIRED', 'Hết hạn', 'Expired');

  const B2bInvitationStatus(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Phân loại xe đủ điều kiện xuất hóa đơn VAT doanh nghiệp (`is_b2b_vat_ready`).
enum B2bVatReadinessTier {
  legalEntityFleet(
    'LEGAL_ENTITY_FLEET',
    'B2B-Ready · Đội xe Pháp nhân (VAT)',
    'B2B-Ready · Legal Entity Fleet (VAT)',
    true,
  ),
  householdBusinessVat(
    'HOUSEHOLD_BUSINESS_VAT',
    'B2B-Ready · Hộ KD xuất VAT',
    'B2B-Ready · VAT Business Household',
    true,
  ),
  approvedResellerModel(
    'APPROVED_RESELLER_MODEL',
    'B2B-Ready · Đại lý được duyệt VAT',
    'B2B-Ready · Approved VAT Reseller',
    true,
  ),
  notVatReady(
    'NOT_VAT_READY',
    'Không hỗ trợ hóa đơn VAT B2B',
    'Not VAT-Invoice Ready',
    false,
  );

  const B2bVatReadinessTier(
    this.apiValue,
    this.labelVi,
    this.labelEn,
    this.isVatReady,
  );

  final String apiValue;
  final String labelVi;
  final String labelEn;
  final bool isVatReady;

  static B2bVatReadinessTier fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final tier in B2bVatReadinessTier.values) {
      if (tier.apiValue == normalized) {
        return tier;
      }
    }
    return B2bVatReadinessTier.notVatReady;
  }
}

/// Trạng thái xác thực cá nhân eKYC NFC CCCD + Liveness + GPLX của Tài xế B2B (`BR-01`).
enum PersonalKycStatus {
  notStarted('NOT_STARTED', 'Chưa xác thực cá nhân', 'Not Started'),
  inProgress('IN_PROGRESS', 'Đang xác thực', 'In Progress'),
  verified('VERIFIED', 'Đã xác thực NFC + GPLX (BR-01)', 'Verified (BR-01)'),
  rejected('REJECTED', 'Cần xác thực lại', 'Needs Retry');

  const PersonalKycStatus(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Trạng thái chuyến đi công tác của Tài xế Doanh nghiệp được ủy quyền.
enum B2bTripStatus {
  awaitingDriverKyc(
    'AWAITING_DRIVER_KYC',
    'Chờ tài xế xác thực cá nhân BR-01',
    'Awaiting Personal KYC (BR-01)',
  ),
  readyForHandover(
    'READY_FOR_HANDOVER',
    'Sẵn sàng nhận xe (16+ điểm / Keyless)',
    'Ready for Handover (16+ pt / Keyless)',
  ),
  inTrip('IN_TRIP', 'Đang công tác', 'In Business Trip'),
  completed(
    'COMPLETED',
    'Đã trả xe · Chốt công nợ B2B',
    'Completed · B2B Settled',
  );

  const B2bTripStatus(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Cấu hình động cho luồng Tài xế Doanh nghiệp đọc từ `SystemConfig`.
final class B2bDriverPolicyConfig {
  const B2bDriverPolicyConfig({
    required this.minHandoverPoints,
    required this.creditWarningUtilizationRatio,
    required this.vatReadyRequiredForCorporateBilling,
    required this.invitationValidityHours,
  });

  final int minHandoverPoints;
  final double creditWarningUtilizationRatio;
  final bool vatReadyRequiredForCorporateBilling;
  final int invitationValidityHours;
}

/// Lời mời từ Quản trị viên Doanh nghiệp (`COMPANY_ADMIN`) gán nhân viên lái xe công tác.
final class CorporateDriverInvitation {
  const CorporateDriverInvitation({
    required this.invitationId,
    required this.corporateAccountId,
    required this.companyName,
    required this.companyTaxCode,
    required this.invitedByAdminName,
    required this.costCenterCode,
    required this.costCenterName,
    required this.employeeRole,
    required this.invitedAtUtc,
    required this.expiresAtUtc,
    required this.status,
  });

  final String invitationId;
  final String corporateAccountId;
  final String companyName;
  final String companyTaxCode;
  final String invitedByAdminName;
  final String costCenterCode;
  final String costCenterName;
  final String employeeRole;
  final DateTime invitedAtUtc;
  final DateTime expiresAtUtc;
  final B2bInvitationStatus status;

  CorporateDriverInvitation copyWith({B2bInvitationStatus? status}) {
    return CorporateDriverInvitation(
      invitationId: invitationId,
      corporateAccountId: corporateAccountId,
      companyName: companyName,
      companyTaxCode: companyTaxCode,
      invitedByAdminName: invitedByAdminName,
      costCenterCode: costCenterCode,
      costCenterName: costCenterName,
      employeeRole: employeeRole,
      invitedAtUtc: invitedAtUtc,
      expiresAtUtc: expiresAtUtc,
      status: status ?? this.status,
    );
  }
}

/// Hồ sơ xác thực cá nhân (`BR-01`) của chính tài xế công ty — KHÔNG dùng chung hồ sơ Admin.
final class PersonalDriverKycState {
  const PersonalDriverKycState({
    required this.driverFullName,
    required this.maskedCccd,
    required this.nfcCccdVerified,
    required this.livenessVerified,
    required this.gplxVerified,
    required this.gplxClass,
    required this.status,
    this.gplxExpiryUtc,
    this.verifiedAtUtc,
  });

  final String driverFullName;
  final String maskedCccd;
  final bool nfcCccdVerified;
  final bool livenessVerified;
  final bool gplxVerified;
  final String gplxClass;
  final PersonalKycStatus status;
  final DateTime? gplxExpiryUtc;
  final DateTime? verifiedAtUtc;

  bool isBr01CompliantAt(DateTime nowUtc) {
    return status == PersonalKycStatus.verified &&
        nfcCccdVerified &&
        livenessVerified &&
        gplxVerified &&
        gplxExpiryUtc != null &&
        gplxExpiryUtc!.isAfter(nowUtc);
  }

  PersonalDriverKycState copyWith({
    String? driverFullName,
    String? maskedCccd,
    bool? nfcCccdVerified,
    bool? livenessVerified,
    bool? gplxVerified,
    String? gplxClass,
    PersonalKycStatus? status,
    DateTime? gplxExpiryUtc,
    DateTime? verifiedAtUtc,
  }) {
    return PersonalDriverKycState(
      driverFullName: driverFullName ?? this.driverFullName,
      maskedCccd: maskedCccd ?? this.maskedCccd,
      nfcCccdVerified: nfcCccdVerified ?? this.nfcCccdVerified,
      livenessVerified: livenessVerified ?? this.livenessVerified,
      gplxVerified: gplxVerified ?? this.gplxVerified,
      gplxClass: gplxClass ?? this.gplxClass,
      status: status ?? this.status,
      gplxExpiryUtc: gplxExpiryUtc ?? this.gplxExpiryUtc,
      verifiedAtUtc: verifiedAtUtc ?? this.verifiedAtUtc,
    );
  }
}

/// Tóm tắt Hạn mức Công nợ trả sau B2B (đối soát qua TGTT / Chuyển khoản ngân hàng — KHÔNG có Ví).
final class CorporateCreditSummary {
  const CorporateCreditSummary({
    required this.corporateAccountId,
    required this.companyName,
    required this.companyTaxCode,
    required this.creditLimit,
    required this.usedPostpaidBalance,
    required this.statementCycleLabelVi,
    required this.statementCycleLabelEn,
    this.settlementChannel = 'POSTPAID_TGTT_BANK_STATEMENT',
  });

  final String corporateAccountId;
  final String companyName;
  final String companyTaxCode;
  final Money creditLimit;
  final Money usedPostpaidBalance;
  final String statementCycleLabelVi;
  final String statementCycleLabelEn;
  final String settlementChannel;

  Money get availableCredit => creditLimit.amount > usedPostpaidBalance.amount
      ? Money.vnd(creditLimit.amount - usedPostpaidBalance.amount)
      : Money.zero;

  double get utilizationRatio {
    if (creditLimit.amount <= 0) {
      return 1.0;
    }
    return (usedPostpaidBalance.amount / creditLimit.amount).clamp(0.0, 2.0);
  }

  bool get isOverLimit => usedPostpaidBalance.amount > creditLimit.amount;
}

/// Tách bạch chi phí công ty trả sau (xuất VAT) vs phần phụ trội cá nhân.
final class B2bTripExpenseSplit {
  const B2bTripExpenseSplit({
    required this.corporatePostpaidAmount,
    required this.personalExcessAmount,
    required this.vatInvoiceIssuedToCompany,
    required this.companyTaxCode,
    required this.costCenterCode,
  });

  final Money corporatePostpaidAmount;
  final Money personalExcessAmount;
  final bool vatInvoiceIssuedToCompany;
  final String companyTaxCode;
  final String costCenterCode;

  Money get combinedTotal => corporatePostpaidAmount + personalExcessAmount;
}

/// Chuyến công tác được gán cho Tài xế Doanh nghiệp được ủy quyền.
final class B2bAssignedTrip {
  const B2bAssignedTrip({
    required this.bookingId,
    required this.bookingCode,
    required this.corporateAccountId,
    required this.companyName,
    required this.companyTaxCode,
    required this.costCenterCode,
    required this.costCenterName,
    required this.vehicleId,
    required this.vehicleTitle,
    required this.licensePlate,
    required this.isB2bVatReady,
    required this.vatReadinessTier,
    required this.startAtUtc,
    required this.endAtUtc,
    required this.pickupLocation,
    required this.corporateBilledAmount,
    required this.personalExcessAmount,
    required this.hasTier2DigitalKey,
    required this.handoverPointsCaptured,
    required this.handoverCheckInCompleted,
    required this.handoverCheckOutCompleted,
    required this.status,
    this.digitalKeyHandoffActive = false,
  });

  final String bookingId;
  final String bookingCode;
  final String corporateAccountId;
  final String companyName;
  final String companyTaxCode;
  final String costCenterCode;
  final String costCenterName;
  final String vehicleId;
  final String vehicleTitle;
  final String licensePlate;
  final bool isB2bVatReady;
  final B2bVatReadinessTier vatReadinessTier;
  final DateTime startAtUtc;
  final DateTime endAtUtc;
  final String pickupLocation;
  final Money corporateBilledAmount;
  final Money personalExcessAmount;
  final bool hasTier2DigitalKey;
  final int handoverPointsCaptured;
  final bool handoverCheckInCompleted;
  final bool handoverCheckOutCompleted;
  final B2bTripStatus status;
  final bool digitalKeyHandoffActive;

  B2bAssignedTrip copyWith({
    int? handoverPointsCaptured,
    bool? handoverCheckInCompleted,
    bool? handoverCheckOutCompleted,
    B2bTripStatus? status,
    bool? digitalKeyHandoffActive,
    Money? personalExcessAmount,
  }) {
    return B2bAssignedTrip(
      bookingId: bookingId,
      bookingCode: bookingCode,
      corporateAccountId: corporateAccountId,
      companyName: companyName,
      companyTaxCode: companyTaxCode,
      costCenterCode: costCenterCode,
      costCenterName: costCenterName,
      vehicleId: vehicleId,
      vehicleTitle: vehicleTitle,
      licensePlate: licensePlate,
      isB2bVatReady: isB2bVatReady,
      vatReadinessTier: vatReadinessTier,
      startAtUtc: startAtUtc,
      endAtUtc: endAtUtc,
      pickupLocation: pickupLocation,
      corporateBilledAmount: corporateBilledAmount,
      personalExcessAmount: personalExcessAmount ?? this.personalExcessAmount,
      hasTier2DigitalKey: hasTier2DigitalKey,
      handoverPointsCaptured:
          handoverPointsCaptured ?? this.handoverPointsCaptured,
      handoverCheckInCompleted:
          handoverCheckInCompleted ?? this.handoverCheckInCompleted,
      handoverCheckOutCompleted:
          handoverCheckOutCompleted ?? this.handoverCheckOutCompleted,
      status: status ?? this.status,
      digitalKeyHandoffActive:
          digitalKeyHandoffActive ?? this.digitalKeyHandoffActive,
    );
  }
}

/// Toàn bộ dữ liệu Hub của Tài xế Doanh nghiệp được ủy quyền (`/b2b/driver`).
final class B2bDriverHubSnapshot {
  const B2bDriverHubSnapshot({
    required this.invitations,
    required this.personalKyc,
    required this.creditSummary,
    required this.assignedTrips,
  });

  final List<CorporateDriverInvitation> invitations;
  final PersonalDriverKycState personalKyc;
  final CorporateCreditSummary creditSummary;
  final List<B2bAssignedTrip> assignedTrips;
}
