import 'package:drivo_core/drivo_core.dart';

/// Phân loại sự cố khẩn cấp khi bấm nút SOS 24/7 trong lúc `IN_PROGRESS`.
enum SosIncidentType {
  breakdownFlatTire(
    apiValue: 'BREAKDOWN_FLAT_TIRE',
    labelVi: 'Hỏng xe / Thủng lốp / Cứu hộ',
    triggersImpoundStatus: false,
  ),
  minorScrape(
    apiValue: 'MINOR_SCRAPE',
    labelVi: 'Va quệt nhẹ cần hướng dẫn hiện trường',
    triggersImpoundStatus: false,
  ),
  majorAccident(
    apiValue: 'MAJOR_ACCIDENT',
    labelVi: 'Tai nạn nghiêm trọng (kích hoạt DNBH & cứu hộ)',
    triggersImpoundStatus: true,
  ),
  policeImpound(
    apiValue: 'POLICE_IMPOUND',
    labelVi: 'Cơ quan chức năng làm việc / Tạm giữ xe',
    triggersImpoundStatus: true,
  );

  const SosIncidentType({
    required this.apiValue,
    required this.labelVi,
    required this.triggersImpoundStatus,
  });

  final String apiValue;
  final String labelVi;
  final bool triggersImpoundStatus;
}

/// Cấu hình động cho Gia hạn chuyến, Trả sớm và SOS (`BR-03`) đọc từ `SystemConfig`.
final class TripSupportPolicyConfig {
  const TripSupportPolicyConfig({
    required this.minExtensionNoticeHours,
    required this.earlyReturnNoticeHours,
    required this.earlyReturnUnusedDayRefundRate,
    required this.renterServiceFeeRate,
    required this.dailyInsuranceRate,
    required this.hotline247Number,
  });

  /// Thời gian báo trước tối thiểu để gia hạn chuyến (mặc định cấu hình 2 giờ).
  final int minExtensionNoticeHours;

  /// Số giờ báo trước để được hoàn phần ngày trọn vẹn chưa sử dụng khi trả sớm.
  final int earlyReturnNoticeHours;

  /// Tỷ lệ hoàn tiền cho ngày trọn vẹn chưa dùng khi trả sớm (từ 0.0 đến 1.0).
  final double earlyReturnUnusedDayRefundRate;

  /// Phí dịch vụ khách thuê đọc từ `SystemConfig`.
  final double renterServiceFeeRate;

  /// Tỷ lệ phí bảo hiểm chuyến đọc từ `SystemConfig`.
  final double dailyInsuranceRate;

  /// Đường dây nóng khẩn cấp 24/7.
  final String hotline247Number;
}

/// Dữ liệu cảnh báo SOS 24/7 gửi tức thời cho Chủ xe & Admin.
///
/// Bất biến an toàn: KHÔNG có tính năng ngắt máy xe từ xa (`remoteEngineCutoffSupported == false`).
final class SosAlertEntity {
  const SosAlertEntity({
    required this.alertId,
    required this.bookingId,
    required this.incidentType,
    required this.latitude,
    required this.longitude,
    required this.isMockedGps,
    required this.scenePhotoPaths,
    required this.description,
    required this.hotline247Number,
    required this.ownerNotified,
    required this.adminNotified,
    required this.resultingBookingStatusApi,
    required this.createdAtUtc,
  });

  /// Bất biến an toàn: Nghiêm cấm tính năng ngắt máy xe từ xa trong ứng dụng.
  static const bool remoteEngineCutoffSupported = false;

  final String alertId;
  final String bookingId;
  final SosIncidentType incidentType;
  final double latitude;
  final double longitude;
  final bool isMockedGps;
  final List<String> scenePhotoPaths;
  final String description;
  final String hotline247Number;
  final bool ownerNotified;
  final bool adminNotified;
  final String resultingBookingStatusApi;
  final DateTime createdAtUtc;
}

/// Báo giá và kiểm tra điều kiện Gia hạn chuyến (`BR-03`).
final class TripExtensionQuoteEntity {
  const TripExtensionQuoteEntity({
    required this.bookingId,
    required this.currentEndAtUtc,
    required this.requestedEndAtUtc,
    required this.extraDays,
    required this.isCalendarAvailable,
    required this.eligible,
    required this.extraRentalFee,
    required this.extraServiceFee,
    required this.extraInsuranceFee,
    required this.totalExtraPayment,
    required this.syncedInsuranceEndAtUtc,
    required this.electronicAddendumCode,
    this.ineligibilityReasonVi,
    this.paymentConfirmedViaIpn = false,
  });

  final String bookingId;
  final DateTime currentEndAtUtc;
  final DateTime requestedEndAtUtc;
  final int extraDays;
  final bool isCalendarAvailable;
  final bool eligible;
  final Money extraRentalFee;
  final Money extraServiceFee;
  final Money extraInsuranceFee;
  final Money totalExtraPayment;
  final DateTime syncedInsuranceEndAtUtc;
  final String electronicAddendumCode;
  final String? ineligibilityReasonVi;
  final bool paymentConfirmedViaIpn;

  TripExtensionQuoteEntity copyWith({bool? paymentConfirmedViaIpn}) {
    return TripExtensionQuoteEntity(
      bookingId: bookingId,
      currentEndAtUtc: currentEndAtUtc,
      requestedEndAtUtc: requestedEndAtUtc,
      extraDays: extraDays,
      isCalendarAvailable: isCalendarAvailable,
      eligible: eligible,
      extraRentalFee: extraRentalFee,
      extraServiceFee: extraServiceFee,
      extraInsuranceFee: extraInsuranceFee,
      totalExtraPayment: totalExtraPayment,
      syncedInsuranceEndAtUtc: syncedInsuranceEndAtUtc,
      electronicAddendumCode: electronicAddendumCode,
      ineligibilityReasonVi: ineligibilityReasonVi,
      paymentConfirmedViaIpn:
          paymentConfirmedViaIpn ?? this.paymentConfirmedViaIpn,
    );
  }
}

/// Bảng tính hoàn tiền tham số khi Trả xe sớm (Early Return).
final class EarlyReturnBreakdownEntity {
  const EarlyReturnBreakdownEntity({
    required this.bookingId,
    required this.originalEndAtUtc,
    required this.actualCheckoutAtUtc,
    required this.unusedFullDays,
    required this.noticeHoursBeforeReturn,
    required this.refundRateApplied,
    required this.refundableAmount,
    required this.retainedAmount,
    required this.policyExplanationVi,
    this.recordedOnServer = false,
  });

  final String bookingId;
  final DateTime originalEndAtUtc;
  final DateTime actualCheckoutAtUtc;
  final int unusedFullDays;
  final double noticeHoursBeforeReturn;
  final double refundRateApplied;
  final Money refundableAmount;
  final Money retainedAmount;
  final String policyExplanationVi;
  final bool recordedOnServer;
}

/// Mức cảnh báo tín hiệu GPS phần cứng gắn trên xe (WS 5 — BR-14).
///
/// Bất biến: App khách thuê KHÔNG xin quyền vị trí nền (`backgroundLocationPermissionAllowed == false`)
/// và KHÔNG bao giờ hỗ trợ ngắt máy xe từ xa (`remoteEngineCutoffSupported == false`).
enum GpsSignalAlertLevel {
  l2SignalLoss(
    apiValue: 'L2',
    labelVi: 'Mức L2 · Tạm mất tín hiệu thiết bị GPS xe',
  ),
  l3ProlongedSignalLoss(
    apiValue: 'L3',
    labelVi: 'Mức L3 · Mất tín hiệu kéo dài (Cần xác minh nhanh)',
  );

  const GpsSignalAlertLevel({required this.apiValue, required this.labelVi});

  final String apiValue;
  final String labelVi;
}

/// Nút phản hồi nhanh 1 chạm của Khách thuê giúp triệt tiêu báo động giả L2/L3 (WS 5).
enum RenterFalseAlarmPreset {
  parkedInBasement(
    apiValue: 'PARKED_IN_BASEMENT',
    labelVi: 'Xe đang đỗ tầng hầm',
    descriptionVi: 'Xe đang đỗ trong tầng hầm chung cư / trung tâm thương mại bị che sóng GPS.',
  ),
  carWashOrMaintenance(
    apiValue: 'CAR_WASH_OR_MAINTENANCE',
    labelVi: 'Đang rửa xe/bảo dưỡng',
    descriptionVi: 'Xe đang rửa xe hoặc kiểm tra lốp/bảo dưỡng nhanh, hoàn toàn trong tầm kiểm soát.',
  );

  const RenterFalseAlarmPreset({
    required this.apiValue,
    required this.labelVi,
    required this.descriptionVi,
  });

  final String apiValue;
  final String labelVi;
  final String descriptionVi;
}

/// Đồng ý công bố minh bạch thiết bị GPS phần cứng trên xe trước chuyến đi (Luật 91/2025 & BR-14).
final class RenterGpsDisclosureConsent {
  const RenterGpsDisclosureConsent({
    required this.bookingId,
    required this.vehicleHasHardwareGps,
    required this.consentAccepted,
    required this.disclosureSummaryVi,
    this.acceptedAtUtc,
  });

  /// Bất biến `BR-14`: Ứng dụng khách thuê không xin quyền vị trí chạy nền.
  static const bool backgroundLocationPermissionAllowed = false;

  /// Bất biến an toàn: Nghiêm cấm tính năng ngắt động cơ xe từ xa.
  static const bool remoteEngineCutoffSupported = false;

  final String bookingId;
  final bool vehicleHasHardwareGps;
  final bool consentAccepted;
  final String disclosureSummaryVi;
  final DateTime? acceptedAtUtc;

  RenterGpsDisclosureConsent copyWith({
    bool? consentAccepted,
    DateTime? acceptedAtUtc,
  }) {
    return RenterGpsDisclosureConsent(
      bookingId: bookingId,
      vehicleHasHardwareGps: vehicleHasHardwareGps,
      consentAccepted: consentAccepted ?? this.consentAccepted,
      disclosureSummaryVi: disclosureSummaryVi,
      acceptedAtUtc: acceptedAtUtc ?? this.acceptedAtUtc,
    );
  }
}

/// Bản ghi kiểm toán an ninh khi khách thuê phản hồi báo động giả 1 chạm.
final class RenterFalseAlarmAuditRecord {
  const RenterFalseAlarmAuditRecord({
    required this.auditId,
    required this.bookingId,
    required this.noticeId,
    required this.alertLevel,
    required this.preset,
    required this.respondedAtUtc,
    required this.actorRole,
    required this.suppressedEscalation,
  });

  final String auditId;
  final String bookingId;
  final String noticeId;
  final GpsSignalAlertLevel alertLevel;
  final RenterFalseAlarmPreset preset;
  final DateTime respondedAtUtc;
  final String actorRole;
  final bool suppressedEscalation;
}

/// Thông báo mất tín hiệu GPS sớm (L2/L3) gửi cho khách thuê để xác nhận 1 chạm tránh báo động giả.
final class RenterSignalLossNoticeEntity {
  const RenterSignalLossNoticeEntity({
    required this.noticeId,
    required this.bookingId,
    required this.alertLevel,
    required this.detectedAtUtc,
    required this.lastKnownAreaVi,
    this.suppressed = false,
    this.auditRecord,
  });

  final String noticeId;
  final String bookingId;
  final GpsSignalAlertLevel alertLevel;
  final DateTime detectedAtUtc;
  final String lastKnownAreaVi;
  final bool suppressed;
  final RenterFalseAlarmAuditRecord? auditRecord;

  RenterSignalLossNoticeEntity copyWith({
    bool? suppressed,
    RenterFalseAlarmAuditRecord? auditRecord,
  }) {
    return RenterSignalLossNoticeEntity(
      noticeId: noticeId,
      bookingId: bookingId,
      alertLevel: alertLevel,
      detectedAtUtc: detectedAtUtc,
      lastKnownAreaVi: lastKnownAreaVi,
      suppressed: suppressed ?? this.suppressed,
      auditRecord: auditRecord ?? this.auditRecord,
    );
  }
}
