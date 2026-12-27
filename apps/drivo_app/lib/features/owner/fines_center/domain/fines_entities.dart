import 'package:drivo_core/drivo_core.dart';

/// Nguồn thông báo vi phạm phạt nguội do Chủ xe tải lên (không dùng bot vượt CAPTCHA — BR-08).
enum TrafficFineSource {
  vneTraffic('VNETRAFFIC', 'Thông báo VNeTraffic'),
  vneId('VNEID', 'Thông báo VNeID'),
  csgtPaperNotice('CSGT_NOTICE', 'Giấy báo phạt nguội CSGT'),
  inspectionWarning('INSPECTION_WARNING', 'Cảnh báo đăng kiểm');

  const TrafficFineSource(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Trạng thái xử lý hồ sơ phạt nguội trong Trung tâm phạt nguội Chủ xe (NĐ 168/2024).
enum TrafficFineStatus {
  unmatched('UNMATCHED', 'Chưa khớp hợp đồng'),
  matched('MATCHED', 'Đã khớp khung giờ hợp đồng'),
  explanationGenerated(
    'EXPLANATION_GENERATED',
    'Đã sinh Hồ sơ giải trình CSGT (PDF)',
  ),
  renterNotified('RENTER_NOTIFIED', 'Đã thông báo khách · Đang đối soát cọc'),
  settled('SETTLED', 'Đã đối soát xong');

  const TrafficFineStatus(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;

  static TrafficFineStatus fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final value in TrafficFineStatus.values) {
      if (value.apiValue == normalized) {
        return value;
      }
    }
    return TrafficFineStatus.unmatched;
  }
}

/// Tham số động phạt nguội & lưu chứng cứ đọc từ `SystemConfig` (BR-08).
final class FinesPolicyConfig {
  const FinesPolicyConfig({
    required this.depositHoldAmount,
    required this.depositHoldDays,
    required this.evidenceRetentionMonths,
  });

  /// Mức cọc bảo đảm phạt nguội giữ tại TGTT (VD 2.000.000đ từ `fines.deposit_hold_amount_vnd`).
  final Money depositHoldAmount;

  /// Số ngày giữ cọc tối đa cho phạt nguội (VD 30 ngày từ `fines.deposit_hold_days`).
  final int depositHoldDays;

  /// Thời gian lưu trữ chứng cứ tối thiểu theo NĐ 168/2024 (tối thiểu ≥ 12 tháng).
  final int evidenceRetentionMonths;
}

/// Trạng thái Circuit Breaker cho chương trình Thí điểm Hỗ trợ Phạt nguội V1.5 (BR-08).
///
/// Chương trình là cam kết dịch vụ có trần tài trợ từ phí sàn (không phải hợp đồng bảo hiểm),
/// tự động đóng cờ `flag_v15_fine_support_pilot` khi `loss_ratio > 80%`.
enum FineSupportBreakerStatus {
  disabled('DISABLED', 'Chưa bật thí điểm'),
  active('ACTIVE', 'Đang mở thí điểm'),
  warning('WARNING', 'Cảnh báo Loss Ratio cao'),
  trippedClosed('TRIPPED_CLOSED', 'Đã tự ngắt Circuit Breaker');

  const FineSupportBreakerStatus(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Tham số động chương trình Thí điểm Hỗ trợ Phạt nguội V1.5 đọc từ `SystemConfig` & `FeatureFlags`.
final class FineSupportPilotPolicy {
  const FineSupportPilotPolicy({
    required this.featureFlagEnabled,
    required this.supportCapPerCase,
    required this.warningLossRatioPercent,
    required this.circuitBreakerLossRatioPercent,
    required this.currentLossRatioPercent,
    required this.fundedPoolAmount,
    required this.paidOutAmount,
  });

  final bool featureFlagEnabled;
  final Money supportCapPerCase;
  final double warningLossRatioPercent;
  final double circuitBreakerLossRatioPercent;
  final double currentLossRatioPercent;
  final Money fundedPoolAmount;
  final Money paidOutAmount;
}

/// Kết quả đánh giá trạng thái Circuit Breaker & hạn mức hỗ trợ phạt nguội V1.5.
final class FineSupportPilotEvaluation {
  const FineSupportPilotEvaluation({
    required this.breakerStatus,
    required this.isAcceptingNewClaims,
    required this.effectiveCapPerCase,
    required this.currentLossRatioPercent,
    required this.circuitBreakerThresholdPercent,
    required this.statusMessageVi,
    this.autoClosedReason,
  });

  final FineSupportBreakerStatus breakerStatus;
  final bool isAcceptingNewClaims;
  final Money effectiveCapPerCase;
  final double currentLossRatioPercent;
  final double circuitBreakerThresholdPercent;
  final String statusMessageVi;
  final String? autoClosedReason;
}

/// Kết quả gửi yêu cầu hỗ trợ thí điểm phạt nguội có trần (`POST /v1/fines/support-pilot/claim`).
final class FineSupportClaimResult {
  const FineSupportClaimResult({
    required this.claimId,
    required this.fineId,
    required this.approvedSupportAmount,
    required this.updatedLossRatioPercent,
    required this.circuitBreakerTripped,
    required this.statusMessageVi,
  });

  final String claimId;
  final String fineId;
  final Money approvedSupportAmount;
  final double updatedLossRatioPercent;
  final bool circuitBreakerTripped;
  final String statusMessageVi;
}

/// Gợi ý bóc tách OCR biển số & thời điểm vi phạm từ ảnh thông báo VNeTraffic/VNeID/CSGT.
final class OcrFineSuggestion {
  const OcrFineSuggestion({
    required this.suggestedPlate,
    required this.suggestedViolationAtUtc,
    required this.suggestedNoticeCode,
    required this.suggestedFineAmount,
    required this.confidence,
    this.suggestedSource = TrafficFineSource.vneTraffic,
    this.detectedViolationLocation,
    this.ocrEngineNote,
  });

  final String suggestedPlate;
  final DateTime suggestedViolationAtUtc;
  final String suggestedNoticeCode;
  final Money suggestedFineAmount;
  final double confidence;
  final TrafficFineSource suggestedSource;
  final String? detectedViolationLocation;
  final String? ocrEngineNote;
}

/// Khung thời gian chuyến đi `[start_at, end_at]` dùng để tự khớp vi phạm phạt nguội.
final class OwnerBookingFineWindow {
  const OwnerBookingFineWindow({
    required this.bookingId,
    required this.vehicleId,
    required this.licensePlate,
    required this.vehicleTitle,
    required this.renterDisplayName,
    required this.startAtUtc,
    required this.endAtUtc,
    required this.fineHold30dRemaining,
    required this.fineHoldExpiresAtUtc,
  });

  final String bookingId;
  final String vehicleId;
  final String licensePlate;
  final String vehicleTitle;
  final String renterDisplayName;
  final DateTime startAtUtc;
  final DateTime endAtUtc;
  final Money fineHold30dRemaining;
  final DateTime fineHoldExpiresAtUtc;
}

/// "Hồ sơ giải trình CSGT" PDF có watermark — lưu tối thiểu ≥ 12 tháng,
/// nghiêm cấm đính kèm ảnh gốc CCCD/GPLX của người thuê (Luật 91/2025).
final class CsgtExplanationDossier {
  const CsgtExplanationDossier({
    required this.dossierId,
    required this.fineId,
    required this.bookingId,
    required this.watermarkText,
    required this.generatedAtUtc,
    required this.retentionUntilUtc,
    required this.includesElectronicContract,
    required this.includesWormHandoverProof,
    required this.includesMaskedDriverSummary,
    required this.rawRenterIdImagesExcluded,
    required this.pdfDownloadUrl,
  });

  final String dossierId;
  final String fineId;
  final String bookingId;
  final String watermarkText;
  final DateTime generatedAtUtc;
  final DateTime retentionUntilUtc;
  final bool includesElectronicContract;
  final bool includesWormHandoverProof;
  final bool includesMaskedDriverSummary;

  /// Chủ xe không bao giờ được tải ảnh gốc CCCD/GPLX của khách thuê.
  final bool rawRenterIdImagesExcluded;
  final String pdfDownloadUrl;
}

/// Kết quả tính toán bù trừ từ khoản giữ cọc 30 ngày (`Fine_Hold_30d`).
final class FineHoldOffsetBreakdown {
  const FineHoldOffsetBreakdown({
    required this.holdActive,
    required this.offsetFromFineHold,
    required this.remainingFineHoldAfterOffset,
    required this.uncoveredBalanceToCollect,
  });

  final bool holdActive;
  final Money offsetFromFineHold;
  final Money remainingFineHoldAfterOffset;
  final Money uncoveredBalanceToCollect;
}

/// Hồ sơ một vụ phạt nguội trong Trung tâm phạt nguội Chủ xe.
final class TrafficFineCase {
  const TrafficFineCase({
    required this.id,
    required this.vehicleId,
    required this.licensePlate,
    required this.source,
    required this.authorityNoticeCode,
    required this.violationAtUtc,
    required this.fineAmount,
    required this.noticeImageMediaId,
    required this.status,
    required this.fineHoldOffsetAmount,
    required this.remainingFineHoldAmount,
    required this.createdAtUtc,
    this.matchedBookingId,
    this.renterDisplayName,
    this.dossier,
    this.renterNotifiedAtUtc,
  });

  final String id;
  final String vehicleId;
  final String licensePlate;
  final TrafficFineSource source;
  final String authorityNoticeCode;
  final DateTime violationAtUtc;
  final Money fineAmount;
  final String noticeImageMediaId;
  final TrafficFineStatus status;
  final Money fineHoldOffsetAmount;
  final Money remainingFineHoldAmount;
  final DateTime createdAtUtc;
  final String? matchedBookingId;
  final String? renterDisplayName;
  final CsgtExplanationDossier? dossier;
  final DateTime? renterNotifiedAtUtc;

  TrafficFineCase copyWith({
    TrafficFineStatus? status,
    Money? fineHoldOffsetAmount,
    Money? remainingFineHoldAmount,
    String? matchedBookingId,
    String? renterDisplayName,
    CsgtExplanationDossier? dossier,
    DateTime? renterNotifiedAtUtc,
  }) {
    return TrafficFineCase(
      id: id,
      vehicleId: vehicleId,
      licensePlate: licensePlate,
      source: source,
      authorityNoticeCode: authorityNoticeCode,
      violationAtUtc: violationAtUtc,
      fineAmount: fineAmount,
      noticeImageMediaId: noticeImageMediaId,
      status: status ?? this.status,
      fineHoldOffsetAmount: fineHoldOffsetAmount ?? this.fineHoldOffsetAmount,
      remainingFineHoldAmount:
          remainingFineHoldAmount ?? this.remainingFineHoldAmount,
      createdAtUtc: createdAtUtc,
      matchedBookingId: matchedBookingId ?? this.matchedBookingId,
      renterDisplayName: renterDisplayName ?? this.renterDisplayName,
      dossier: dossier ?? this.dossier,
      renterNotifiedAtUtc: renterNotifiedAtUtc ?? this.renterNotifiedAtUtc,
    );
  }
}
