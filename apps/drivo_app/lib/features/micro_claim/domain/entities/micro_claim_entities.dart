import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

/// Ma trận loại trừ bắt buộc của Quick Micro-Claim 2 bước (WS 4 — BR-07).
///
/// Bất biến: Chỉ cần BẤT KỲ yếu tố nào được chọn -> tự động CHẶN Micro-Claim
/// và chuyển thẳng sang Bảo hiểm chuẩn / Trung tâm Tranh chấp (Dispute Center).
enum MicroClaimExclusionFactor {
  pearlThreeLayerPaint(
    apiValue: 'PEARL_THREE_LAYER_PAINT',
    labelVi: 'Sơn ngọc trai 3 lớp / sơn đổi màu đặc biệt',
    labelEn: '3-layer pearl / special-effect paint',
  ),
  metalDentOrTear(
    apiValue: 'METAL_DENT_OR_TEAR',
    labelVi: 'Móp sâu hoặc rách thân vỏ kim loại',
    labelEn: 'Metal body panel dent or tear',
  ),
  adasSensorCameraRadarZone(
    apiValue: 'ADAS_SENSOR_CAMERA_RADAR_ZONE',
    labelVi: 'Vùng cảm biến, camera 360 hoặc radar ADAS',
    labelEn: 'ADAS sensor, camera, or radar zone',
  ),
  windshield(
    apiValue: 'WINDSHIELD',
    labelVi: 'Kính chắn gió (nứt, vỡ, rạn)',
    labelEn: 'Windshield crack or chip',
  );

  const MicroClaimExclusionFactor({
    required this.apiValue,
    required this.labelVi,
    required this.labelEn,
  });

  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Bước xử lý hiện tại của luồng Quick Micro-Claim 2 bước (`BR-07`).
enum MicroClaimStep {
  step1InstantReference(
    apiValue: 'STEP_1_INSTANT_FIXED_PRICE',
    labelVi: 'Bước 1 · Chốt nhanh theo bảng giá tham chiếu',
    labelEn: 'Step 1 · Instant Fixed-Price Reference',
  ),
  step2GarageHold72h(
    apiValue: 'STEP_2_HOLD_72H_GARAGE_INVOICE',
    labelVi: 'Bước 2 · Tạm giữ tối đa theo trần trong 72h chờ hóa đơn garage',
    labelEn: 'Step 2 · 72h Cap Hold Pending Garage Invoice',
  );

  const MicroClaimStep({
    required this.apiValue,
    required this.labelVi,
    required this.labelEn,
  });

  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Trạng thái hồ sơ Quick Micro-Claim gắn máy trạng thái phía máy chủ.
enum MicroClaimStatus {
  draft('DRAFT', 'Đang rà soát ma trận loại trừ', 'Drafting'),
  escalatedToInsuranceOrDispute(
    'ESCALATED_TO_INSURANCE_OR_DISPUTE',
    'Ngoài phạm vi Micro-Claim · Chuyển Bảo hiểm / Dispute Center',
    'Escalated to Insurance / Dispute Center',
  ),
  proposedStep1(
    'PROPOSED_STEP_1',
    'Chờ khách xác nhận chốt nhanh (Bước 1)',
    'Awaiting Renter Step-1 Confirmation',
  ),
  settledStep1Instant(
    'SETTLED_STEP_1_INSTANT',
    'Đã chốt nhanh Bước 1 & Giải tỏa cọc còn lại',
    'Settled Instantly (Step 1) · Deposit Released',
  ),
  holding72hForGarageQuote(
    'HOLDING_72H_GARAGE_QUOTE',
    'Đang giữ phần trần trong 72h chờ hóa đơn garage (Bước 2)',
    'Holding Cap for 72h Pending Garage Invoice',
  ),
  settledStep2GarageInvoice(
    'SETTLED_STEP_2_GARAGE_INVOICE',
    'Đã tự động đối soát theo hóa đơn garage (trong trần)',
    'Auto-Settled via Garage Invoice (Within Cap)',
  );

  const MicroClaimStatus(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Tham số động của Quick Micro-Claim đọc từ `SystemConfig` (KHÔNG hard-code).
@immutable
final class MicroClaimPolicyConfig {
  const MicroClaimPolicyConfig({
    required this.maxCapVnd,
    required this.garageHoldHours,
    required this.fineHold30d,
  });

  /// Trần tối đa cho vết trầy nhẹ Micro-Claim (mặc định cấu hình 2.000.000đ).
  final Money maxCapVnd;

  /// Thời hạn tạm giữ chờ hóa đơn garage chính thức ở Bước 2 (mặc định 72 giờ).
  final int garageHoldHours;

  /// Khoản giữ đối soát phạt nguội (nếu có) đọc từ `SystemConfig`.
  final Money fineHold30d;
}

/// Một hạng mục trong bảng giá tham chiếu vết trầy nhẹ của nền tảng.
@immutable
final class MicroClaimReferenceItem {
  const MicroClaimReferenceItem({
    required this.code,
    required this.labelVi,
    required this.labelEn,
    required this.fixedPrice,
    required this.descriptionVi,
  });

  final String code;
  final String labelVi;
  final String labelEn;
  final Money fixedPrice;
  final String descriptionVi;
}

/// Kết quả thẩm định Ma trận Loại trừ & Trần giá trị Micro-Claim.
@immutable
final class MicroClaimEligibilityResult {
  const MicroClaimEligibilityResult({
    required this.eligible,
    required this.routeToInsuranceOrDispute,
    required this.triggeredExclusions,
    this.blockCode,
    this.reasonVi,
    this.reasonEn,
  });

  final bool eligible;
  final bool routeToInsuranceOrDispute;
  final Set<MicroClaimExclusionFactor> triggeredExclusions;
  final String? blockCode;
  final String? reasonVi;
  final String? reasonEn;
}

/// Hóa đơn / báo giá garage chính thức cho Bước 2 (auto-settle up to cap).
@immutable
final class GarageInvoiceEvidence {
  const GarageInvoiceEvidence({
    required this.invoiceCode,
    required this.garageName,
    required this.invoiceAmount,
    required this.submittedAtUtc,
    required this.wormEvidenceSha256,
  });

  final String invoiceCode;
  final String garageName;
  final Money invoiceAmount;
  final DateTime submittedAtUtc;
  final String wormEvidenceSha256;
}

/// Hồ sơ Quick Micro-Claim 2 bước gắn trực tiếp với chuyến đi & thẻ chat có cấu trúc.
@immutable
final class MicroClaimCaseEntity {
  const MicroClaimCaseEntity({
    required this.claimId,
    required this.bookingId,
    required this.bookingStatusApi,
    required this.selectedItem,
    required this.exclusionFactorsChecked,
    required this.step,
    required this.status,
    required this.depositOrPreAuthAvailable,
    required this.maxCapApplied,
    required this.garageHoldHours,
    required this.evidencePhotoSha256,
    required this.createdAtUtc,
    this.settledAmount = Money.zero,
    this.heldAmountForGarage = Money.zero,
    this.releasedDepositAmount = Money.zero,
    this.holdExpiresAtUtc,
    this.garageInvoice,
    this.biometricProofToken,
    this.escalationReasonVi,
  });

  final String claimId;
  final String bookingId;
  final String bookingStatusApi;
  final MicroClaimReferenceItem selectedItem;
  final Set<MicroClaimExclusionFactor> exclusionFactorsChecked;
  final MicroClaimStep step;
  final MicroClaimStatus status;
  final Money depositOrPreAuthAvailable;
  final Money maxCapApplied;
  final int garageHoldHours;
  final String evidencePhotoSha256;
  final DateTime createdAtUtc;
  final Money settledAmount;
  final Money heldAmountForGarage;
  final Money releasedDepositAmount;
  final DateTime? holdExpiresAtUtc;
  final GarageInvoiceEvidence? garageInvoice;
  final String? biometricProofToken;
  final String? escalationReasonVi;

  bool get isEscalated =>
      status == MicroClaimStatus.escalatedToInsuranceOrDispute ||
      exclusionFactorsChecked.isNotEmpty;

  MicroClaimCaseEntity copyWith({
    MicroClaimStep? step,
    MicroClaimStatus? status,
    Money? settledAmount,
    Money? heldAmountForGarage,
    Money? releasedDepositAmount,
    DateTime? holdExpiresAtUtc,
    GarageInvoiceEvidence? garageInvoice,
    String? biometricProofToken,
    String? escalationReasonVi,
  }) {
    return MicroClaimCaseEntity(
      claimId: claimId,
      bookingId: bookingId,
      bookingStatusApi: bookingStatusApi,
      selectedItem: selectedItem,
      exclusionFactorsChecked: exclusionFactorsChecked,
      step: step ?? this.step,
      status: status ?? this.status,
      depositOrPreAuthAvailable: depositOrPreAuthAvailable,
      maxCapApplied: maxCapApplied,
      garageHoldHours: garageHoldHours,
      evidencePhotoSha256: evidencePhotoSha256,
      createdAtUtc: createdAtUtc,
      settledAmount: settledAmount ?? this.settledAmount,
      heldAmountForGarage: heldAmountForGarage ?? this.heldAmountForGarage,
      releasedDepositAmount:
          releasedDepositAmount ?? this.releasedDepositAmount,
      holdExpiresAtUtc: holdExpiresAtUtc ?? this.holdExpiresAtUtc,
      garageInvoice: garageInvoice ?? this.garageInvoice,
      biometricProofToken: biometricProofToken ?? this.biometricProofToken,
      escalationReasonVi: escalationReasonVi ?? this.escalationReasonVi,
    );
  }
}
