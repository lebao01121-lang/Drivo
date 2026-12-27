import 'package:drivo_core/drivo_core.dart';

import '../entities/trip_support_entities.dart';

/// Hợp đồng thực thi SOS 24/7, Gia hạn chuyến (`BR-03`) và Trả xe sớm.
abstract interface class TripSupportRepository {
  Future<Result<TripSupportPolicyConfig>> loadPolicyConfig();

  Future<Result<SosAlertEntity>> triggerSosAlert({
    required String bookingId,
    required String bookingStatusApi,
    required SosIncidentType incidentType,
    required String description,
    required List<String> scenePhotoPaths,
  });

  Future<Result<TripExtensionQuoteEntity>> requestExtensionQuote({
    required String bookingId,
    required String bookingStatusApi,
    required DateTime currentEndAtUtc,
    required DateTime requestedEndAtUtc,
    required Money dailyBaseRate,
  });

  Future<Result<TripExtensionQuoteEntity>> confirmExtensionPayment({
    required TripExtensionQuoteEntity quote,
  });

  Future<Result<EarlyReturnBreakdownEntity>> recordEarlyReturn({
    required String bookingId,
    required DateTime originalEndAtUtc,
    required DateTime actualCheckoutAtUtc,
    required DateTime noticedAtUtc,
    required Money dailyBaseRate,
  });

  /// WS 5 (BR-14): Lưu đồng ý công bố thiết bị GPS phần cứng trước chuyến đi.
  Future<Result<RenterGpsDisclosureConsent>> saveGpsDisclosureConsent({
    required String bookingId,
    required bool vehicleHasHardwareGps,
    required bool consentAccepted,
  });

  /// WS 5 (BR-14): Tải thông báo mất tín hiệu GPS L2/L3 đang mở (nếu có).
  Future<Result<RenterSignalLossNoticeEntity?>> loadActiveSignalLossNotice({
    required String bookingId,
  });

  /// WS 5 (BR-14): Phản hồi 1 chạm chống báo động giả kèm nhật ký kiểm toán an ninh.
  Future<Result<RenterSignalLossNoticeEntity>> submitFalseAlarmResponse({
    required RenterSignalLossNoticeEntity notice,
    required RenterFalseAlarmPreset preset,
    required String actorRole,
  });
}
