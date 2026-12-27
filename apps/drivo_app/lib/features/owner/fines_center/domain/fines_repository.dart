import 'package:drivo_core/drivo_core.dart';

import 'fines_entities.dart';

/// Hợp đồng truy vấn & xử lý hồ sơ phạt nguội của Chủ xe (`GET/POST /v1/owner/fines`).
abstract interface class OwnerFinesRepository {
  Future<Result<List<TrafficFineCase>>> listFines();

  Future<Result<List<OwnerBookingFineWindow>>> listBookingWindows();

  Future<Result<OcrFineSuggestion>> suggestFromNoticePhoto({
    required String noticePhotoName,
  });

  Future<Result<TrafficFineCase>> submitFineNotice({
    required String vehicleId,
    required String licensePlate,
    required TrafficFineSource source,
    required String authorityNoticeCode,
    required DateTime violationAtUtc,
    required Money fineAmount,
    required String noticeImageMediaId,
    required String idempotencyKey,
  });

  Future<Result<TrafficFineCase>> notifyRenterAndTrackOffset({
    required String fineId,
    required String idempotencyKey,
  });

  Future<Result<String>> prepareDossierPdfDownload({required String dossierId});

  Future<Result<FineSupportClaimResult>> submitFineSupportPilotClaim({
    required String fineId,
    required Money requestedSupportAmount,
    required String ocrPlateSuggestion,
    required DateTime ocrViolationAtUtc,
    required String idempotencyKey,
  });
}
