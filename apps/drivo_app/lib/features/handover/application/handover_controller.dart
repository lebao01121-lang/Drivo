import 'package:drivo_core/drivo_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import '../../../core/ocr/dashboard_ocr_engine.dart';
import '../../../core/storage/handover_store_provider.dart';
import '../../../core/storage/temp_evidence_cache_cleaner.dart';
import '../../../shared/domain/session_state.dart';
import '../data/datasources/dashboard_ocr_service.dart';
import '../data/repositories/handover_repository_impl.dart';
import '../domain/entities/handover_entities.dart';
import '../domain/repositories/handover_repository.dart';
import '../domain/usecases/handover_usecases.dart';

/// Khóa cô lập phiên Bàn giao theo `(bookingId, handoverType, activeRole)`.
typedef HandoverSessionKey = ({
  String bookingId,
  HandoverType handoverType,
  UserRole activeRole,
});

final handoverRepositoryProvider = Provider<HandoverRepository>((ref) {
  return HandoverRepositoryImpl(
    localStore: ref.watch(handoverLocalStoreProvider),
    apiClient: ref.watch(drivoApiClientProvider),
    readSystemConfig: () => ref.read(systemConfigProvider),
    dashboardOcrService: DashboardOcrService(
      engine: ref.watch(dashboardOcrEngineProvider),
    ),
    tempCleaner: ref.watch(tempEvidenceCacheCleanerProvider),
  );
});

@immutable
final class HandoverUiState {
  const HandoverUiState({
    required this.bookingId,
    required this.handoverType,
    required this.activeRole,
    required this.bookingStatusApi,
    required this.isBasementOfflineMode,
    required this.photos,
    required this.checkInReferencePhotos,
    required this.damageLog,
    required this.documents,
    this.faceCheck,
    this.shortVideo,
    this.dashboardOcrSuggestion,
    this.surchargeConfig,
    this.settlementPreview,
    this.submittedBookingStatusApi,
    this.isBusy = false,
    this.isCapturing = false,
    this.isRunningOcr = false,
    this.isSyncingQueue = false,
    this.errorMessage,
    this.statusBanner,
  });

  final String bookingId;
  final HandoverType handoverType;
  final UserRole activeRole;
  final String bookingStatusApi;
  final bool isBasementOfflineMode;
  final List<HandoverPhotoEvidence> photos;
  final List<HandoverPhotoEvidence> checkInReferencePhotos;
  final List<CumulativeDamageEntry> damageLog;
  final List<HandoverDocumentItem> documents;
  final FaceCheckVerification? faceCheck;
  final HandoverVideoEvidence? shortVideo;
  final DashboardOcrSuggestion? dashboardOcrSuggestion;
  final CheckoutSurchargeConfig? surchargeConfig;
  final CheckoutSettlementResult? settlementPreview;
  final String? submittedBookingStatusApi;
  final bool isBusy;
  final bool isCapturing;
  final bool isRunningOcr;
  final bool isSyncingQueue;
  final String? errorMessage;
  final String? statusBanner;

  int get capturedUniquePointCount =>
      photos.map((p) => p.checkpointCode).toSet().length;

  int get uploadedWormCount => photos
      .where((p) => p.uploadState == HandoverUploadState.uploadedWorm)
      .length;

  bool get hasAnyMockedGps => photos.any((p) => p.isMockedGps);

  bool get allRequired16PointsCaptured =>
      capturedUniquePointCount >= HandoverCheckpoint.required16Points.length;

  HandoverPhotoEvidence? latestPhotoFor(String checkpointCode) {
    for (final item in photos.reversed) {
      if (item.checkpointCode == checkpointCode) {
        return item;
      }
    }
    return null;
  }

  HandoverPhotoEvidence? checkInReferenceFor(String checkpointCode) {
    for (final item in checkInReferencePhotos.reversed) {
      if (item.checkpointCode == checkpointCode) {
        return item;
      }
    }
    return null;
  }

  List<CumulativeDamageEntry> damagesFor(String checkpointCode) {
    return damageLog
        .where((d) => d.checkpointCode == checkpointCode)
        .toList(growable: false);
  }

  HandoverUiState copyWith({
    String? bookingStatusApi,
    bool? isBasementOfflineMode,
    List<HandoverPhotoEvidence>? photos,
    List<HandoverPhotoEvidence>? checkInReferencePhotos,
    List<CumulativeDamageEntry>? damageLog,
    List<HandoverDocumentItem>? documents,
    FaceCheckVerification? faceCheck,
    HandoverVideoEvidence? shortVideo,
    DashboardOcrSuggestion? dashboardOcrSuggestion,
    CheckoutSurchargeConfig? surchargeConfig,
    CheckoutSettlementResult? settlementPreview,
    String? submittedBookingStatusApi,
    bool? isBusy,
    bool? isCapturing,
    bool? isRunningOcr,
    bool? isSyncingQueue,
    String? errorMessage,
    bool clearError = false,
    String? statusBanner,
  }) {
    return HandoverUiState(
      bookingId: bookingId,
      handoverType: handoverType,
      activeRole: activeRole,
      bookingStatusApi: bookingStatusApi ?? this.bookingStatusApi,
      isBasementOfflineMode:
          isBasementOfflineMode ?? this.isBasementOfflineMode,
      photos: photos ?? this.photos,
      checkInReferencePhotos:
          checkInReferencePhotos ?? this.checkInReferencePhotos,
      damageLog: damageLog ?? this.damageLog,
      documents: documents ?? this.documents,
      faceCheck: faceCheck ?? this.faceCheck,
      shortVideo: shortVideo ?? this.shortVideo,
      dashboardOcrSuggestion:
          dashboardOcrSuggestion ?? this.dashboardOcrSuggestion,
      surchargeConfig: surchargeConfig ?? this.surchargeConfig,
      settlementPreview: settlementPreview ?? this.settlementPreview,
      submittedBookingStatusApi:
          submittedBookingStatusApi ?? this.submittedBookingStatusApi,
      isBusy: isBusy ?? this.isBusy,
      isCapturing: isCapturing ?? this.isCapturing,
      isRunningOcr: isRunningOcr ?? this.isRunningOcr,
      isSyncingQueue: isSyncingQueue ?? this.isSyncingQueue,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      statusBanner: statusBanner ?? this.statusBanner,
    );
  }
}

/// Điều phối Bàn giao Check-in / Check-out 16+ điểm (Sprint 5), Video Watermark (Sprint 8) & OCR Táp-lô (WS 6).
final class HandoverController extends Notifier<HandoverUiState> {
  HandoverController(this.arg);

  final HandoverSessionKey arg;
  final HandoverCompletenessValidator _validator =
      const HandoverCompletenessValidator();
  final CheckoutSettlementCalculator _settlementCalculator =
      const CheckoutSettlementCalculator();
  final DashboardOcrConfirmationValidator _ocrValidator =
      const DashboardOcrConfirmationValidator();

  @override
  HandoverUiState build() {
    return HandoverUiState(
      bookingId: arg.bookingId,
      handoverType: arg.handoverType,
      activeRole: arg.activeRole,
      bookingStatusApi: arg.handoverType == HandoverType.checkIn
          ? 'READY_FOR_HANDOVER'
          : 'IN_PROGRESS',
      isBasementOfflineMode: false,
      photos: const <HandoverPhotoEvidence>[],
      checkInReferencePhotos: const <HandoverPhotoEvidence>[],
      damageLog: const <CumulativeDamageEntry>[],
      documents: HandoverDocumentItem.defaultChecklist,
    );
  }

  Future<void> initialize({
    required String vehicleId,
    required Money dailyBaseRate,
    String? bookingStatusApi,
  }) async {
    state = state.copyWith(
      isBusy: true,
      bookingStatusApi: bookingStatusApi ?? state.bookingStatusApi,
      clearError: true,
    );
    final repo = ref.read(handoverRepositoryProvider);
    final cfgRes = await repo.loadCheckoutSurchargeConfig(
      dailyBaseRate: dailyBaseRate,
    );
    final dmgRes = await repo.loadCumulativeDamageLog(vehicleId: vehicleId);
    final draftsRes = await repo.loadSavedDrafts(
      bookingId: state.bookingId,
      handoverType: state.handoverType,
    );
    final checkInRefs = state.handoverType == HandoverType.checkOut
        ? (await repo.loadSavedDrafts(
            bookingId: state.bookingId,
            handoverType: HandoverType.checkIn,
          )).when(
            success: (items) => items,
            failure: (_) => const <HandoverPhotoEvidence>[],
          )
        : const <HandoverPhotoEvidence>[];

    state = state.copyWith(
      surchargeConfig: cfgRes.when(success: (v) => v, failure: (_) => null),
      damageLog: dmgRes.when(
        success: (v) => v,
        failure: (_) => const <CumulativeDamageEntry>[],
      ),
      photos: draftsRes.when(
        success: (v) => v,
        failure: (_) => const <HandoverPhotoEvidence>[],
      ),
      checkInReferencePhotos: checkInRefs,
      isBusy: false,
      clearError: true,
    );
  }

  Future<void> setBasementOfflineMode(bool offline) async {
    final repo = ref.read(handoverRepositoryProvider);
    if (offline) {
      await repo.pauseUploadsForOffline(bookingId: state.bookingId);
      final refreshed = await repo.loadSavedDrafts(
        bookingId: state.bookingId,
        handoverType: state.handoverType,
      );
      state = state.copyWith(
        isBasementOfflineMode: true,
        photos: refreshed.when(success: (v) => v, failure: (_) => state.photos),
        statusBanner: 'Chế độ mất sóng tầng hầm BẬT — Ảnh/video lưu bền vững trong Drift SQLite và tự nối lại khi có mạng.',
      );
    } else {
      state = state.copyWith(isBasementOfflineMode: false);
      await syncPendingUploads();
    }
  }

  /// Chụp trực tiếp từ camera (chặn thư viện) -> watermark Isolate + SHA-256 -> lưu Drift.
  /// Nếu điểm chụp là `DASHBOARD_ODO_FUEL_SOC`, tự động chạy OCR táp-lô trên thiết bị (WS 6).
  Future<bool> capturePoint({
    required String checkpointCode,
    Uint8List? rawCameraBytes,
    bool forceSimulatedMockGps = false,
    bool isElectricVehicle = false,
    String? dashboardOcrHint,
  }) async {
    if (state.isCapturing) {
      return false;
    }
    state = state.copyWith(isCapturing: true, clearError: true);
    final repo = ref.read(handoverRepositoryProvider);
    final bytes =
        rawCameraBytes ??
        await repo.generateSyntheticCameraBytes(checkpointCode: checkpointCode);
    final res = await repo.captureAndQueuePhoto(
      bookingId: state.bookingId,
      handoverType: state.handoverType,
      checkpointCode: checkpointCode,
      rawCameraBytes: bytes,
      isBasementOfflineMode: state.isBasementOfflineMode,
      forceSimulatedMockGps: forceSimulatedMockGps,
    );
    return res.when(
      success: (photo) async {
        final refreshed = await repo.loadSavedDrafts(
          bookingId: state.bookingId,
          handoverType: state.handoverType,
        );
        DashboardOcrSuggestion? ocrSuggestion = state.dashboardOcrSuggestion;
        if (checkpointCode == 'DASHBOARD_ODO_FUEL_SOC') {
          final ocrRes = await repo.runDashboardOcr(
            imageBytes: bytes,
            recognizedTextHint: dashboardOcrHint,
            isElectricVehicle: isElectricVehicle,
          );
          ocrSuggestion = ocrRes.when(
            success: (s) => s,
            failure: (_) => ocrSuggestion,
          );
        }
        if (!ref.mounted) {
          return true;
        }
        state = state.copyWith(
          photos: refreshed.when(
            success: (v) => v,
            failure: (_) => <HandoverPhotoEvidence>[...state.photos, photo],
          ),
          dashboardOcrSuggestion: ocrSuggestion,
          isCapturing: false,
          clearError: true,
          statusBanner:
              'Đã chụp $checkpointCode (${photo.width}x${photo.height}px · SHA-256: ${photo.sha256Hash.substring(0, 10)}...).',
        );
        if (!state.isBasementOfflineMode) {
          await syncPendingUploads();
        }
        return true;
      },
      failure: (err) async {
        state = state.copyWith(isCapturing: false, errorMessage: err.message);
        return false;
      },
    );
  }

  /// WS 6: Quét OCR táp-lô trực tiếp trên thiết bị để gợi ý `%SoC`, `Range (km)` và `ODO (km)`.
  Future<DashboardOcrSuggestion?> runDashboardOcr({
    Uint8List? imageBytes,
    String? recognizedTextHint,
    required bool isElectricVehicle,
  }) async {
    state = state.copyWith(isRunningOcr: true, clearError: true);
    final repo = ref.read(handoverRepositoryProvider);
    final res = await repo.runDashboardOcr(
      imageBytes: imageBytes,
      recognizedTextHint: recognizedTextHint,
      isElectricVehicle: isElectricVehicle,
    );
    if (!ref.mounted) {
      return null;
    }
    return res.when(
      success: (suggestion) {
        state = state.copyWith(
          dashboardOcrSuggestion: suggestion,
          isRunningOcr: false,
          clearError: true,
          statusBanner:
              'OCR táp-lô gợi ý: ODO ${suggestion.suggestedOdoKm ?? '-'} km'
              '${suggestion.suggestedEvSocPercent != null ? ' · Pin ${suggestion.suggestedEvSocPercent!.toStringAsFixed(0)}% SoC' : ''}'
              '${suggestion.suggestedRangeKm != null ? ' · Range ${suggestion.suggestedRangeKm} km' : ''}. Vui lòng kiểm tra & bấm xác nhận 1 chạm.',
        );
        return suggestion;
      },
      failure: (err) {
        state = state.copyWith(isRunningOcr: false, errorMessage: err.message);
        return null;
      },
    );
  }

  /// WS 6: Người dùng chỉnh sửa (nếu cần) & xác nhận 1 chạm chỉ số OCR trước khi khóa biên bản.
  bool confirmDashboardOcrValues({
    required int odoKm,
    required bool isElectricVehicle,
    double? evSocPercent,
    int? rangeKm,
    int? fuelPercent,
  }) {
    final base = state.dashboardOcrSuggestion ?? const DashboardOcrSuggestion();
    final res = _ocrValidator.confirmSuggestion(
      suggestion: base,
      odoKm: odoKm,
      isElectricVehicle: isElectricVehicle,
      evSocPercent: evSocPercent,
      rangeKm: rangeKm,
      fuelPercent: fuelPercent,
    );
    return res.when(
      success: (confirmed) {
        state = state.copyWith(
          dashboardOcrSuggestion: confirmed,
          clearError: true,
          statusBanner:
              'Đã xác nhận chỉ số OCR táp-lô: ODO $odoKm km'
              '${evSocPercent != null ? ' · ${evSocPercent.toStringAsFixed(0)}% SoC' : ''}'
              '${rangeKm != null ? ' · Range $rangeKm km' : ''}.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(errorMessage: err.message);
        return false;
      },
    );
  }

  Future<int> syncPendingUploads() async {
    state = state.copyWith(isSyncingQueue: true, clearError: true);
    final repo = ref.read(handoverRepositoryProvider);
    final res = await repo.resumePendingUploads(
      bookingId: state.bookingId,
      isBasementOfflineMode: state.isBasementOfflineMode,
    );
    final refreshed = await repo.loadSavedDrafts(
      bookingId: state.bookingId,
      handoverType: state.handoverType,
    );
    return res.when(
      success: (count) {
        state = state.copyWith(
          photos: refreshed.when(
            success: (v) => v,
            failure: (_) => state.photos,
          ),
          isSyncingQueue: false,
          clearError: true,
          statusBanner: count > 0
              ? 'Đã đồng bộ $count tệp chứng cứ lên kho bất biến WORM.'
              : state.statusBanner,
        );
        return count;
      },
      failure: (err) {
        state = state.copyWith(
          isSyncingQueue: false,
          errorMessage: err.message,
        );
        return 0;
      },
    );
  }

  Future<bool> verifyQrFaceCheck(String qrTripCode) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(handoverRepositoryProvider);
    final res = await repo.verifyQrAndFaceCheck(
      bookingId: state.bookingId,
      qrTripCode: qrTripCode,
    );
    return res.when(
      success: (result) {
        state = state.copyWith(
          faceCheck: result,
          isBusy: false,
          clearError: true,
          statusBanner: result.noteVi ?? 'Face-check khớp hồ sơ eKYC.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  void toggleDocumentChecked(String code) {
    final next = state.documents
        .map(
          (doc) => doc.code == code ? doc.copyWith(checked: !doc.checked) : doc,
        )
        .toList(growable: false);
    state = state.copyWith(documents: next, clearError: true);
  }

  /// Sprint 8: Đóng watermark video ngắn 30–60s bằng plugin native Media3 / AVFoundation.
  Future<bool> processShortVideo({
    required String inputVideoPath,
    required int durationSeconds,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(handoverRepositoryProvider);
    final res = await repo.processAndQueueShortVideo(
      bookingId: state.bookingId,
      handoverType: state.handoverType,
      inputVideoPath: inputVideoPath,
      durationSeconds: durationSeconds,
      isBasementOfflineMode: state.isBasementOfflineMode,
    );
    return res.when(
      success: (video) {
        state = state.copyWith(
          shortVideo: video,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Video ${video.durationSeconds}s đã watermark (${video.engineName}) · SHA-256: ${video.sha256Hash.substring(0, 10)}...',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  Future<bool> submitCheckIn({
    required int odoKm,
    required int? fuelPercent,
    required double? evSocPercent,
    required String otpCode,
  }) async {
    final check = _validator.validateCheckInSubmission(
      bookingStatusApi: state.bookingStatusApi,
      faceCheck: state.faceCheck,
      photos: state.photos,
      documents: state.documents,
      odoKm: odoKm,
      otpCode: otpCode,
    );
    if (check is FailureResult<void>) {
      state = state.copyWith(errorMessage: check.error.message);
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(handoverRepositoryProvider);
    final res = await repo.submitCheckIn(
      bookingId: state.bookingId,
      photos: state.photos,
      faceCheck: state.faceCheck!,
      odoKm: odoKm,
      fuelPercent: fuelPercent,
      evSocPercent: evSocPercent,
      otpCode: otpCode,
    );
    return res.when(
      success: (nextStatus) {
        state = state.copyWith(
          bookingStatusApi: nextStatus,
          submittedBookingStatusApi: nextStatus,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Hoàn tất Check-in 16+ điểm — Chuyến đi đã chuyển trạng thái $nextStatus.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  void previewCheckOutSettlement(CheckoutSettlementInput input) {
    final res = _settlementCalculator.calculate(input);
    res.when(
      success: (summary) {
        state = state.copyWith(settlementPreview: summary, clearError: true);
      },
      failure: (err) {
        state = state.copyWith(errorMessage: err.message);
      },
    );
  }

  Future<bool> submitCheckOut({
    required CheckoutSettlementInput input,
    required String otpCode,
  }) async {
    final check = _validator.validateCheckOutSubmission(
      bookingStatusApi: state.bookingStatusApi,
      checkOutPhotos: state.photos,
      checkInOdoKm: input.checkInOdoKm,
      checkOutOdoKm: input.checkOutOdoKm,
      requestedCleaningFee: input.requestedCleaningFee,
      etcTolls: input.etcTolls,
      hasSurchargeEvidence: input.hasSurchargeEvidence,
      hasDispute: input.hasDispute,
      disputeReason: input.disputeReason,
      otpCode: otpCode,
    );
    if (check is FailureResult<void>) {
      state = state.copyWith(errorMessage: check.error.message);
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(handoverRepositoryProvider);
    final res = await repo.submitCheckOut(
      input: input,
      photos: state.photos,
      otpCode: otpCode,
    );
    return res.when(
      success: (summary) {
        state = state.copyWith(
          settlementPreview: summary,
          bookingStatusApi: summary.resultingBookingStatusApi,
          submittedBookingStatusApi: summary.resultingBookingStatusApi,
          isBusy: false,
          clearError: true,
          statusBanner: summary.hasDispute
              ? 'Đã báo cáo tranh chấp lúc trả xe (${summary.resultingBookingStatusApi}). Cọc bảo đảm tạm đóng băng tại TGTT.'
              : 'Check-out thành công (${summary.resultingBookingStatusApi}). Hoàn cọc ngay: ${summary.depositRefundNow.format()}.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }
}

final handoverControllerProvider = NotifierProvider.autoDispose
    .family<HandoverController, HandoverUiState, HandoverSessionKey>(
      HandoverController.new,
    );
