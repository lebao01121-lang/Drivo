import 'dart:typed_data';

import 'package:drivo_core/drivo_core.dart';

import '../entities/handover_entities.dart';

/// Hợp đồng xử lý bàn giao 16+ điểm, watermark Isolate, video native Sprint 8 & hàng đợi offline `drift`.
abstract interface class HandoverRepository {
  Future<Result<CheckoutSurchargeConfig>> loadCheckoutSurchargeConfig({
    required Money dailyBaseRate,
  });

  Future<Result<List<CumulativeDamageEntry>>> loadCumulativeDamageLog({
    required String vehicleId,
  });

  Future<Result<List<HandoverPhotoEvidence>>> loadSavedDrafts({
    required String bookingId,
    required HandoverType handoverType,
  });

  /// Chụp ảnh trực tiếp camera -> resize <= 2048px + watermark trên Dart Isolate + SHA-256 -> lưu `drift` & hàng đợi WORM.
  Future<Result<HandoverPhotoEvidence>> captureAndQueuePhoto({
    required String bookingId,
    required HandoverType handoverType,
    required String checkpointCode,
    required Uint8List rawCameraBytes,
    required bool isBasementOfflineMode,
    bool forceSimulatedMockGps = false,
  });

  /// Tạo khung ảnh giả lập camera (dùng cho kiểm thử / emulator không có camera vật lý).
  Future<Uint8List> generateSyntheticCameraBytes({
    required String checkpointCode,
  });

  /// Tạm dừng hàng đợi upload khi mất sóng tầng hầm.
  Future<Result<void>> pauseUploadsForOffline({required String bookingId});

  /// Tự nối lại (auto-resume) upload multipart nền WORM qua `background_downloader`.
  Future<Result<int>> resumePendingUploads({
    required String bookingId,
    required bool isBasementOfflineMode,
  });

  /// Xác thực QR chuyến & so khớp khuôn mặt trực tiếp (Face-check) với hồ sơ eKYC.
  Future<Result<FaceCheckVerification>> verifyQrAndFaceCheck({
    required String bookingId,
    required String qrTripCode,
  });

  /// Sprint 8: Watermark video ngắn 30–60s qua plugin native `drivo_media_watermark` (Media3 / AVFoundation),
  /// tính SHA-256 và đưa vào hàng đợi WORM `drift` + `background_downloader`.
  Future<Result<HandoverVideoEvidence>> processAndQueueShortVideo({
    required String bookingId,
    required HandoverType handoverType,
    required String inputVideoPath,
    required int durationSeconds,
    required bool isBasementOfflineMode,
  });

  /// Nộp biên bản Check-in (`READY_FOR_HANDOVER -> IN_PROGRESS`).
  Future<Result<String>> submitCheckIn({
    required String bookingId,
    required List<HandoverPhotoEvidence> photos,
    required FaceCheckVerification faceCheck,
    required int odoKm,
    required int? fuelPercent,
    required double? evSocPercent,
    required String otpCode,
  });

  /// Nộp biên bản Check-out (`IN_PROGRESS -> SETTLEMENT_WINDOW_24H` hoặc `DISPUTED`).
  Future<Result<CheckoutSettlementResult>> submitCheckOut({
    required CheckoutSettlementInput input,
    required List<HandoverPhotoEvidence> photos,
    required String otpCode,
  });

  /// WS 6: Chạy OCR táp-lô trên thiết bị để gợi ý `%SoC`, `Range (km)` và `ODO (km)`.
  Future<Result<DashboardOcrSuggestion>> runDashboardOcr({
    Uint8List? imageBytes,
    String? recognizedTextHint,
    required bool isElectricVehicle,
  });
}
