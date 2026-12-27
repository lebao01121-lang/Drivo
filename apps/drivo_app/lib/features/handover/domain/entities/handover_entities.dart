import 'package:drivo_core/drivo_core.dart';

/// Loại biên bản bàn giao điện tử (`BR-06`).
enum HandoverType {
  checkIn('CHECK_IN', 'Bàn giao nhận xe (Check-in)'),
  checkOut('CHECK_OUT', 'Bàn giao trả xe (Check-out)');

  const HandoverType(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Trạng thái hàng đợi tải bằng chứng bất biến WORM (hỗ trợ mất sóng tầng hầm).
enum HandoverUploadState {
  queuedOffline('QUEUED_OFFLINE', 'Đã lưu nháp offline'),
  uploading('UPLOADING', 'Đang tải WORM'),
  pausedOffline('PAUSED_OFFLINE', 'Tạm dừng (mất sóng tầng hầm)'),
  uploadedWorm('UPLOADED_WORM', 'Đã khóa WORM'),
  failed('FAILED', 'Tải lên lỗi');

  const HandoverUploadState(this.dbValue, this.labelVi);

  final String dbValue;
  final String labelVi;
}

/// Thông số chuẩn của từng điểm trong 16+ điểm chụp dẫn hướng bàn giao (`BR-06`).
///
/// Bất biến: `gallerySelectionAllowed == false` — chỉ chụp trực tiếp qua camera.
final class HandoverCheckpoint {
  const HandoverCheckpoint({
    required this.index,
    required this.code,
    required this.titleVi,
    required this.titleEn,
    required this.guidanceVi,
    required this.categoryVi,
  });

  /// Bất biến `BR-06`: Chặn chọn ảnh từ thư viện máy.
  static const bool gallerySelectionAllowed = false;

  final int index;
  final String code;
  final String titleVi;
  final String titleEn;
  final String guidanceVi;
  final String categoryVi;

  static const List<HandoverCheckpoint> required16Points = <HandoverCheckpoint>[
    HandoverCheckpoint(
      index: 1,
      code: 'FRONT_LEFT_CORNER',
      titleVi: 'Góc trước trái 45°',
      titleEn: 'Front-left 45° corner',
      guidanceVi: 'Chụp chéo 45° cản trước trái, đèn pha và vè bánh trước.',
      categoryVi: '4 góc 45°',
    ),
    HandoverCheckpoint(
      index: 2,
      code: 'FRONT_RIGHT_CORNER',
      titleVi: 'Góc trước phải 45°',
      titleEn: 'Front-right 45° corner',
      guidanceVi: 'Chụp chéo 45° cản trước phải, đèn pha và vè bánh trước.',
      categoryVi: '4 góc 45°',
    ),
    HandoverCheckpoint(
      index: 3,
      code: 'REAR_LEFT_CORNER',
      titleVi: 'Góc sau trái 45°',
      titleEn: 'Rear-left 45° corner',
      guidanceVi: 'Chụp chéo 45° cản sau trái và nắp bình nhiên liệu/cổng sạc.',
      categoryVi: '4 góc 45°',
    ),
    HandoverCheckpoint(
      index: 4,
      code: 'REAR_RIGHT_CORNER',
      titleVi: 'Góc sau phải 45°',
      titleEn: 'Rear-right 45° corner',
      guidanceVi: 'Chụp chéo 45° cản sau phải, đèn hậu và vè bánh sau.',
      categoryVi: '4 góc 45°',
    ),
    HandoverCheckpoint(
      index: 5,
      code: 'FRONT',
      titleVi: 'Mặt trước xe',
      titleEn: 'Front face',
      guidanceVi:
          'Chụp chính diện đầu xe, rõ biển số, lưới tản nhiệt và cản trước.',
      categoryVi: '4 mặt chính',
    ),
    HandoverCheckpoint(
      index: 6,
      code: 'REAR',
      titleVi: 'Mặt sau xe',
      titleEn: 'Rear face',
      guidanceVi: 'Chụp chính diện đuôi xe, rõ biển số, cốp sau và đèn hậu.',
      categoryVi: '4 mặt chính',
    ),
    HandoverCheckpoint(
      index: 7,
      code: 'LEFT_SIDE',
      titleVi: 'Thân xe bên trái',
      titleEn: 'Left side body',
      guidanceVi:
          'Chụp ngang toàn bộ hông trái, tay nắm cửa và gương chiếu hậu.',
      categoryVi: '4 mặt chính',
    ),
    HandoverCheckpoint(
      index: 8,
      code: 'RIGHT_SIDE',
      titleVi: 'Thân xe bên phải',
      titleEn: 'Right side body',
      guidanceVi:
          'Chụp ngang toàn bộ hông phải, tay nắm cửa và gương chiếu hậu.',
      categoryVi: '4 mặt chính',
    ),
    HandoverCheckpoint(
      index: 9,
      code: 'WHEEL_FRONT_LEFT',
      titleVi: 'Lốp & la-zăng trước trái',
      titleEn: 'Front-left tire & rim',
      guidanceVi: 'Chụp cận mâm xe, bề mặt gai lốp và hốc bánh trước trái.',
      categoryVi: '4 lốp & la-zăng',
    ),
    HandoverCheckpoint(
      index: 10,
      code: 'WHEEL_FRONT_RIGHT',
      titleVi: 'Lốp & la-zăng trước phải',
      titleEn: 'Front-right tire & rim',
      guidanceVi: 'Chụp cận mâm xe, bề mặt gai lốp và hốc bánh trước phải.',
      categoryVi: '4 lốp & la-zăng',
    ),
    HandoverCheckpoint(
      index: 11,
      code: 'WHEEL_REAR_LEFT',
      titleVi: 'Lốp & la-zăng sau trái',
      titleEn: 'Rear-left tire & rim',
      guidanceVi: 'Chụp cận mâm xe, bề mặt gai lốp và hốc bánh sau trái.',
      categoryVi: '4 lốp & la-zăng',
    ),
    HandoverCheckpoint(
      index: 12,
      code: 'WHEEL_REAR_RIGHT',
      titleVi: 'Lốp & la-zăng sau phải',
      titleEn: 'Rear-right tire & rim',
      guidanceVi: 'Chụp cận mâm xe, bề mặt gai lốp và hốc bánh sau phải.',
      categoryVi: '4 lốp & la-zăng',
    ),
    HandoverCheckpoint(
      index: 13,
      code: 'WINDSHIELD_MIRRORS',
      titleVi: 'Kính chắn gió & gương chiếu hậu',
      titleEn: 'Windshield & mirrors',
      guidanceVi: 'Chụp rõ kính lái, tem đăng kiểm, cần gạt mưa và cặp gương.',
      categoryVi: 'Kính & Nội thất',
    ),
    HandoverCheckpoint(
      index: 14,
      code: 'INTERIOR_FRONT',
      titleVi: 'Khoang nội thất trước',
      titleEn: 'Front interior',
      guidanceVi: 'Chụp vô lăng, màn hình trung tâm, 2 ghế trước và thảm sàn.',
      categoryVi: 'Kính & Nội thất',
    ),
    HandoverCheckpoint(
      index: 15,
      code: 'INTERIOR_REAR_TRUNK',
      titleVi: 'Hàng ghế sau & cốp xe',
      titleEn: 'Rear seats & trunk',
      guidanceVi: 'Chụp toàn bộ hàng ghế sau, trần xe và khoang hành lý (lốp dự phòng).',
      categoryVi: 'Kính & Nội thất',
    ),
    HandoverCheckpoint(
      index: 16,
      code: 'DASHBOARD_ODO_FUEL_SOC',
      titleVi: 'Táp-lô ODO · Nhiên liệu / %SoC',
      titleEn: 'Dashboard ODO / Fuel / %SoC',
      guidanceVi:
          'Chụp cận cụm đồng hồ ODO, mức nhiên liệu hoặc % pin EV (SoC).',
      categoryVi: 'Đồng hồ & Chỉ số',
    ),
  ];
}

/// Một mục trong Sổ hư hại lũy kế của xe (Cumulative Damage Log) hiển thị làm lớp phủ đối chiếu.
final class CumulativeDamageEntry {
  const CumulativeDamageEntry({
    required this.entryId,
    required this.vehicleId,
    required this.checkpointCode,
    required this.severity,
    required this.descriptionVi,
    required this.recordedAtUtc,
    this.referencePhotoId,
  });

  final String entryId;
  final String vehicleId;
  final String checkpointCode;

  /// Mức độ: `MINOR_SCRATCH`, `DENT`, `RIM_SCUFF`.
  final String severity;
  final String descriptionVi;
  final DateTime recordedAtUtc;
  final String? referencePhotoId;
}

/// Bản ghi bằng chứng ảnh bàn giao đã đóng watermark Isolate & băm SHA-256.
final class HandoverPhotoEvidence {
  const HandoverPhotoEvidence({
    required this.draftId,
    required this.bookingId,
    required this.handoverType,
    required this.checkpointCode,
    required this.localFilePath,
    required this.sha256Hash,
    required this.capturedAtUtc,
    required this.serverAdjustedUtc,
    required this.isMockedGps,
    required this.watermarkDurationMs,
    required this.width,
    required this.height,
    required this.fileSizeBytes,
    required this.uploadState,
    this.latitude,
    this.longitude,
    this.remoteMediaId,
    this.retryCount = 0,
  });

  final String draftId;
  final String bookingId;
  final HandoverType handoverType;
  final String checkpointCode;
  final String localFilePath;
  final String sha256Hash;
  final DateTime capturedAtUtc;
  final DateTime serverAdjustedUtc;
  final double? latitude;
  final double? longitude;
  final bool isMockedGps;
  final int watermarkDurationMs;
  final int width;
  final int height;
  final int fileSizeBytes;
  final HandoverUploadState uploadState;
  final String? remoteMediaId;
  final int retryCount;

  HandoverPhotoEvidence copyWith({
    HandoverUploadState? uploadState,
    String? remoteMediaId,
    int? retryCount,
  }) {
    return HandoverPhotoEvidence(
      draftId: draftId,
      bookingId: bookingId,
      handoverType: handoverType,
      checkpointCode: checkpointCode,
      localFilePath: localFilePath,
      sha256Hash: sha256Hash,
      capturedAtUtc: capturedAtUtc,
      serverAdjustedUtc: serverAdjustedUtc,
      latitude: latitude,
      longitude: longitude,
      isMockedGps: isMockedGps,
      watermarkDurationMs: watermarkDurationMs,
      width: width,
      height: height,
      fileSizeBytes: fileSizeBytes,
      uploadState: uploadState ?? this.uploadState,
      remoteMediaId: remoteMediaId ?? this.remoteMediaId,
      retryCount: retryCount ?? this.retryCount,
    );
  }
}

/// Bản ghi bằng chứng video ngắn 30–60 giây watermark native (Sprint 8: Media3 / AVFoundation).
final class HandoverVideoEvidence {
  const HandoverVideoEvidence({
    required this.videoId,
    required this.bookingId,
    required this.handoverType,
    required this.outputPath,
    required this.sha256Hash,
    required this.durationSeconds,
    required this.fileSizeBytes,
    required this.processingDurationMs,
    required this.engineName,
    required this.appliedOverlayText,
    required this.isMockedGps,
    required this.uploadState,
    this.remoteMediaId,
  });

  final String videoId;
  final String bookingId;
  final HandoverType handoverType;
  final String outputPath;
  final String sha256Hash;
  final int durationSeconds;
  final int fileSizeBytes;
  final int processingDurationMs;
  final String engineName;
  final String appliedOverlayText;
  final bool isMockedGps;
  final HandoverUploadState uploadState;
  final String? remoteMediaId;
}

/// Kết quả quét QR chuyến & so khớp khuôn mặt trực tiếp (Face-check) với hồ sơ eKYC.
final class FaceCheckVerification {
  const FaceCheckVerification({
    required this.qrTripCode,
    required this.matched,
    required this.livenessScore,
    required this.verifiedAtUtc,
    this.noteVi,
  });

  final String qrTripCode;
  final bool matched;
  final double livenessScore;
  final DateTime verifiedAtUtc;
  final String? noteVi;
}

/// Một đầu mục giấy tờ & phụ kiện xác nhận khi bàn giao.
final class HandoverDocumentItem {
  const HandoverDocumentItem({
    required this.code,
    required this.labelVi,
    required this.requiredForHandover,
    this.checked = false,
  });

  final String code;
  final String labelVi;
  final bool requiredForHandover;
  final bool checked;

  HandoverDocumentItem copyWith({bool? checked}) {
    return HandoverDocumentItem(
      code: code,
      labelVi: labelVi,
      requiredForHandover: requiredForHandover,
      checked: checked ?? this.checked,
    );
  }

  static const List<HandoverDocumentItem> defaultChecklist =
      <HandoverDocumentItem>[
        HandoverDocumentItem(
          code: 'REGISTRATION_NOTARIZED_COPY',
          labelVi: 'Bản sao công chứng Giấy đăng ký xe (Cà vẹt) còn hiệu lực',
          requiredForHandover: true,
        ),
        HandoverDocumentItem(
          code: 'INSPECTION_CERTIFICATE',
          labelVi: 'Giấy chứng nhận kiểm định (Đăng kiểm) còn hạn',
          requiredForHandover: true,
        ),
        HandoverDocumentItem(
          code: 'COMPULSORY_TNDS_INSURANCE',
          labelVi: 'Giấy chứng nhận Bảo hiểm TNDS bắt buộc còn hạn',
          requiredForHandover: true,
        ),
        HandoverDocumentItem(
          code: 'SPARE_TIRE_TOOLKIT',
          labelVi: 'Bộ dụng cụ vá lốp / lốp dự phòng & thẻ ETC trên kính',
          requiredForHandover: false,
        ),
      ];
}

/// Tham số cấu hình phụ phí Check-out (`BR-03`, `BR-13`) đọc động từ `SystemConfig`.
final class CheckoutSurchargeConfig {
  const CheckoutSurchargeConfig({
    required this.freeLateMinutes,
    required this.fullDayLateThresholdHours,
    required this.hourlyLateRate,
    required this.dailyBaseRate,
    required this.kmLimitPerDay,
    required this.overKmRate,
    required this.maxCleaningFee,
    required this.fuelMissingUnitPricePerTenth,
    required this.evSocTolerancePercent,
    required this.evKwhUnitPrice,
    required this.fineHold30d,
    required this.minShortVideoSeconds,
    required this.maxShortVideoSeconds,
  });

  final int freeLateMinutes;
  final int fullDayLateThresholdHours;
  final Money hourlyLateRate;
  final Money dailyBaseRate;
  final int kmLimitPerDay;
  final Money overKmRate;
  final Money maxCleaningFee;
  final Money fuelMissingUnitPricePerTenth;
  final double evSocTolerancePercent;
  final Money evKwhUnitPrice;
  final Money fineHold30d;
  final int minShortVideoSeconds;
  final int maxShortVideoSeconds;
}

/// Đầu vào quyết toán Check-out gửi về server & xem trước công thức (`BR-03`, `BR-13`).
final class CheckoutSettlementInput {
  const CheckoutSettlementInput({
    required this.bookingId,
    required this.rentalDays,
    required this.scheduledReturnAtUtc,
    required this.actualReturnAtUtc,
    required this.checkInOdoKm,
    required this.checkOutOdoKm,
    required this.isElectricVehicle,
    required this.depositGuarantee,
    required this.config,
    this.checkInFuelPercent,
    this.checkOutFuelPercent,
    this.evBatteryCapacityKwh,
    this.checkInEvSocPercent,
    this.checkOutEvSocPercent,
    this.requestedCleaningFee = Money.zero,
    this.etcTolls = Money.zero,
    this.approvedDamageFee = Money.zero,
    this.hasSurchargeEvidence = false,
    this.hasDispute = false,
    this.disputeReason,
  });

  final String bookingId;
  final int rentalDays;
  final DateTime scheduledReturnAtUtc;
  final DateTime actualReturnAtUtc;
  final int checkInOdoKm;
  final int checkOutOdoKm;
  final bool isElectricVehicle;
  final Money depositGuarantee;
  final CheckoutSurchargeConfig config;

  final int? checkInFuelPercent;
  final int? checkOutFuelPercent;
  final double? evBatteryCapacityKwh;
  final double? checkInEvSocPercent;
  final double? checkOutEvSocPercent;

  final Money requestedCleaningFee;
  final Money etcTolls;
  final Money approvedDamageFee;
  final bool hasSurchargeEvidence;
  final bool hasDispute;
  final String? disputeReason;
}

/// Kết quả quyết toán Check-out chuẩn `BR-03` & `BR-13`.
final class CheckoutSettlementResult {
  const CheckoutSettlementResult({
    required this.actualKm,
    required this.includedKmAllowance,
    required this.overKm,
    required this.overKmFee,
    required this.lateMinutes,
    required this.lateFee,
    required this.fuelOrEvFee,
    required this.cleaningFeeCapped,
    required this.etcTolls,
    required this.approvedDamageFee,
    required this.totalSurcharge,
    required this.depositGuarantee,
    required this.fineHold30d,
    required this.depositRefundNow,
    required this.hasDispute,
    required this.resultingBookingStatusApi,
  });

  final int actualKm;
  final int includedKmAllowance;
  final int overKm;
  final Money overKmFee;
  final int lateMinutes;
  final Money lateFee;
  final Money fuelOrEvFee;
  final Money cleaningFeeCapped;
  final Money etcTolls;
  final Money approvedDamageFee;
  final Money totalSurcharge;
  final Money depositGuarantee;
  final Money fineHold30d;

  /// `max(0, Deposit_Guarantee - Total_Surcharge - Fine_Hold_30d)`.
  final Money depositRefundNow;
  final bool hasDispute;

  /// `SETTLEMENT_WINDOW_24H` nếu đồng thuận, `DISPUTED` nếu có bất đồng.
  final String resultingBookingStatusApi;
}

/// Gợi ý chỉ số táp-lô bóc tách bằng OCR trên thiết bị (WS 6 — On-device Dashboard OCR).
///
/// Bất biến: Luôn cho phép người dùng chỉnh sửa & bấm xác nhận 1 chạm trước khi khóa biên bản.
final class DashboardOcrSuggestion {
  const DashboardOcrSuggestion({
    this.suggestedOdoKm,
    this.suggestedEvSocPercent,
    this.suggestedRangeKm,
    this.suggestedFuelPercent,
    this.rawRecognizedText = '',
    this.confidence = 0.0,
    this.engineName = 'on_device_dashboard_ocr_v1',
    this.userConfirmed = false,
    this.confirmedOdoKm,
    this.confirmedEvSocPercent,
    this.confirmedRangeKm,
    this.confirmedFuelPercent,
  });

  final int? suggestedOdoKm;
  final double? suggestedEvSocPercent;
  final int? suggestedRangeKm;
  final int? suggestedFuelPercent;
  final String rawRecognizedText;
  final double confidence;
  final String engineName;
  final bool userConfirmed;
  final int? confirmedOdoKm;
  final double? confirmedEvSocPercent;
  final int? confirmedRangeKm;
  final int? confirmedFuelPercent;

  bool get hasAnySuggestion =>
      suggestedOdoKm != null ||
      suggestedEvSocPercent != null ||
      suggestedRangeKm != null ||
      suggestedFuelPercent != null;

  DashboardOcrSuggestion copyWith({
    bool? userConfirmed,
    int? confirmedOdoKm,
    double? confirmedEvSocPercent,
    int? confirmedRangeKm,
    int? confirmedFuelPercent,
  }) {
    return DashboardOcrSuggestion(
      suggestedOdoKm: suggestedOdoKm,
      suggestedEvSocPercent: suggestedEvSocPercent,
      suggestedRangeKm: suggestedRangeKm,
      suggestedFuelPercent: suggestedFuelPercent,
      rawRecognizedText: rawRecognizedText,
      confidence: confidence,
      engineName: engineName,
      userConfirmed: userConfirmed ?? this.userConfirmed,
      confirmedOdoKm: confirmedOdoKm ?? this.confirmedOdoKm,
      confirmedEvSocPercent:
          confirmedEvSocPercent ?? this.confirmedEvSocPercent,
      confirmedRangeKm: confirmedRangeKm ?? this.confirmedRangeKm,
      confirmedFuelPercent: confirmedFuelPercent ?? this.confirmedFuelPercent,
    );
  }
}
