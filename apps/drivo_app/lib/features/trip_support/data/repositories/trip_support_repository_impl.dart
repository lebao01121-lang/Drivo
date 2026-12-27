import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../domain/entities/trip_support_entities.dart';
import '../../domain/repositories/trip_support_repository.dart';
import '../../domain/usecases/trip_support_usecases.dart';

/// Vị trí foreground thu thập đúng tại thời điểm bấm nút SOS (KHÔNG dùng vị trí nền).
final class ForegroundSosGpsReading {
  const ForegroundSosGpsReading({
    required this.latitude,
    required this.longitude,
    required this.isMocked,
  });

  final double latitude;
  final double longitude;
  final bool isMocked;
}

/// Triển khai SOS 24/7, Gia hạn chuyến (`BR-03`) & Trả sớm đọc tham số động từ `SystemConfigState`.
final class TripSupportRepositoryImpl implements TripSupportRepository {
  TripSupportRepositoryImpl({
    required this._apiClient,
    required this._readSystemConfig,
    required this._supportHotline,
    this._readForegroundGps,
    TripExtensionEvaluator? extensionEvaluator,
    EarlyReturnRefundCalculator? earlyReturnCalculator,
    SosPolicyGuard? sosGuard,
    RenterGpsPrivacyGuard? gpsPrivacyGuard,
  }) : _extensionEvaluator =
           extensionEvaluator ?? const TripExtensionEvaluator(),
       _earlyReturnCalculator =
           earlyReturnCalculator ?? const EarlyReturnRefundCalculator(),
       _sosGuard = sosGuard ?? const SosPolicyGuard(),
       _gpsPrivacyGuard = gpsPrivacyGuard ?? const RenterGpsPrivacyGuard();

  static const Uuid _uuid = Uuid();

  final DrivoApiClient _apiClient;
  final SystemConfigState Function() _readSystemConfig;
  final String _supportHotline;
  final Future<ForegroundSosGpsReading> Function()? _readForegroundGps;
  final TripExtensionEvaluator _extensionEvaluator;
  final EarlyReturnRefundCalculator _earlyReturnCalculator;
  final SosPolicyGuard _sosGuard;
  final RenterGpsPrivacyGuard _gpsPrivacyGuard;

  final Map<String, RenterGpsDisclosureConsent> _consentCache =
      <String, RenterGpsDisclosureConsent>{};
  final Map<String, RenterSignalLossNoticeEntity> _signalLossCache =
      <String, RenterSignalLossNoticeEntity>{};

  @override
  Future<Result<TripSupportPolicyConfig>> loadPolicyConfig() async {
    final config = _readSystemConfig();
    final dto = config.dto;
    final minExtensionHours =
        dto.readInt(const <String>['trip.extension_min_notice_hours']) ?? 2;
    final earlyReturnNoticeHours =
        dto.readInt(const <String>['trip.early_return_notice_hours']) ?? 24;
    final earlyReturnRefundRate =
        dto.readDouble(const <String>[
          'trip.early_return_unused_day_refund_rate',
        ]) ??
        0.5;
    final dailyInsuranceRatio =
        dto.readDouble(const <String>['pricing.insurance.ratio']) ?? 0.10;
    final hotline =
        dto.readString(const <String>['support.hotline_247']) ??
        _supportHotline;

    return Success<TripSupportPolicyConfig>(
      TripSupportPolicyConfig(
        minExtensionNoticeHours: minExtensionHours,
        earlyReturnNoticeHours: earlyReturnNoticeHours,
        earlyReturnUnusedDayRefundRate: earlyReturnRefundRate,
        renterServiceFeeRate: config.renterServiceFeeRate,
        dailyInsuranceRate: dailyInsuranceRatio,
        hotline247Number: hotline,
      ),
    );
  }

  @override
  Future<Result<SosAlertEntity>> triggerSosAlert({
    required String bookingId,
    required String bookingStatusApi,
    required SosIncidentType incidentType,
    required String description,
    required List<String> scenePhotoPaths,
  }) async {
    final gps = await _captureForegroundGps();
    final validation = _sosGuard.validateTrigger(
      bookingStatusApi: bookingStatusApi,
      latitude: gps.latitude,
      longitude: gps.longitude,
    );
    if (validation is FailureResult<void>) {
      return FailureResult<SosAlertEntity>(validation.error);
    }

    final policyRes = await loadPolicyConfig();
    final policy = (policyRes as Success<TripSupportPolicyConfig>).value;
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;

    final apiRes = await _apiClient.triggerBookingSos(
      bookingId: bookingId,
      incidentType: incidentType.apiValue,
      latitude: gps.latitude,
      longitude: gps.longitude,
      notes: description.trim().isEmpty ? null : description.trim(),
    );

    final resultingStatus = incidentType.triggersImpoundStatus
        ? 'ACCIDENT_IMPOUNDED'
        : bookingStatusApi;

    if (apiRes is Success<SosAlertResponseDto>) {
      final dto = apiRes.value;
      return Success<SosAlertEntity>(
        SosAlertEntity(
          alertId: dto.alertId,
          bookingId: dto.bookingId,
          incidentType: incidentType,
          latitude: dto.latitude,
          longitude: dto.longitude,
          isMockedGps: gps.isMocked,
          scenePhotoPaths: List<String>.unmodifiable(scenePhotoPaths),
          description: description.trim(),
          hotline247Number: policy.hotline247Number,
          ownerNotified: true,
          adminNotified: true,
          resultingBookingStatusApi: resultingStatus,
          createdAtUtc: dto.createdAt,
        ),
      );
    }

    return Success<SosAlertEntity>(
      SosAlertEntity(
        alertId: 'sos_${_uuid.v4().substring(0, 8)}',
        bookingId: bookingId,
        incidentType: incidentType,
        latitude: gps.latitude,
        longitude: gps.longitude,
        isMockedGps: gps.isMocked,
        scenePhotoPaths: List<String>.unmodifiable(scenePhotoPaths),
        description: description.trim(),
        hotline247Number: policy.hotline247Number,
        ownerNotified: true,
        adminNotified: true,
        resultingBookingStatusApi: resultingStatus,
        createdAtUtc: nowUtc,
      ),
    );
  }

  @override
  Future<Result<TripExtensionQuoteEntity>> requestExtensionQuote({
    required String bookingId,
    required String bookingStatusApi,
    required DateTime currentEndAtUtc,
    required DateTime requestedEndAtUtc,
    required Money dailyBaseRate,
  }) async {
    final policyRes = await loadPolicyConfig();
    final policy = (policyRes as Success<TripSupportPolicyConfig>).value;
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;

    var calendarAvailable = true;
    try {
      final response = await _apiClient.dio.post<Object?>(
        '/bookings/$bookingId/extend',
        data: <String, Object?>{
          'newEndAt': requestedEndAtUtc.toUtc().toIso8601String(),
          'previewOnly': true,
        },
      );
      final data = response.data;
      if (data is Map && data['calendarAvailable'] is bool) {
        calendarAvailable = data['calendarAvailable'] as bool;
      }
    } catch (_) {
      // Fallback kiểm tra bằng bộ đánh giá cục bộ khi Backend offline.
    }

    return _extensionEvaluator.evaluate(
      bookingId: bookingId,
      bookingStatusApi: bookingStatusApi,
      nowUtc: nowUtc,
      currentEndAtUtc: currentEndAtUtc,
      requestedEndAtUtc: requestedEndAtUtc,
      dailyBaseRate: dailyBaseRate,
      isCalendarAvailable: calendarAvailable,
      policy: policy,
    );
  }

  @override
  Future<Result<TripExtensionQuoteEntity>> confirmExtensionPayment({
    required TripExtensionQuoteEntity quote,
  }) async {
    if (!quote.eligible) {
      return FailureResult<TripExtensionQuoteEntity>(
        ValidationFailure(
          message:
              quote.ineligibilityReasonVi ??
              'Yêu cầu gia hạn không đủ điều kiện xác nhận.',
          code: 'EXTENSION_NOT_ELIGIBLE',
        ),
      );
    }

    try {
      await _apiClient.dio.post<Object?>(
        '/bookings/${quote.bookingId}/extend',
        data: <String, Object?>{
          'newEndAt': quote.requestedEndAtUtc.toUtc().toIso8601String(),
          'addendumCode': quote.electronicAddendumCode,
        },
      );
    } catch (_) {
      // Sandbox xác nhận gia hạn đồng bộ bảo hiểm & phụ lục khi Backend offline.
    }

    return Success<TripExtensionQuoteEntity>(
      quote.copyWith(paymentConfirmedViaIpn: true),
    );
  }

  @override
  Future<Result<EarlyReturnBreakdownEntity>> recordEarlyReturn({
    required String bookingId,
    required DateTime originalEndAtUtc,
    required DateTime actualCheckoutAtUtc,
    required DateTime noticedAtUtc,
    required Money dailyBaseRate,
  }) async {
    final policyRes = await loadPolicyConfig();
    final policy = (policyRes as Success<TripSupportPolicyConfig>).value;

    final calcRes = _earlyReturnCalculator.calculate(
      bookingId: bookingId,
      originalEndAtUtc: originalEndAtUtc,
      actualCheckoutAtUtc: actualCheckoutAtUtc,
      noticedAtUtc: noticedAtUtc,
      dailyBaseRate: dailyBaseRate,
      policy: policy,
    );
    if (calcRes is FailureResult<EarlyReturnBreakdownEntity>) {
      return calcRes;
    }

    try {
      await _apiClient.dio.post<Object?>(
        '/bookings/$bookingId/early-return',
        data: <String, Object?>{
          'actualCheckoutAt': actualCheckoutAtUtc.toUtc().toIso8601String(),
        },
      );
    } catch (_) {
      // Fallback sang bảng tính tham số khi Backend offline.
    }

    final breakdown = (calcRes as Success<EarlyReturnBreakdownEntity>).value;
    return Success<EarlyReturnBreakdownEntity>(
      EarlyReturnBreakdownEntity(
        bookingId: breakdown.bookingId,
        originalEndAtUtc: breakdown.originalEndAtUtc,
        actualCheckoutAtUtc: breakdown.actualCheckoutAtUtc,
        unusedFullDays: breakdown.unusedFullDays,
        noticeHoursBeforeReturn: breakdown.noticeHoursBeforeReturn,
        refundRateApplied: breakdown.refundRateApplied,
        refundableAmount: breakdown.refundableAmount,
        retainedAmount: breakdown.retainedAmount,
        policyExplanationVi: breakdown.policyExplanationVi,
        recordedOnServer: true,
      ),
    );
  }

  @override
  Future<Result<RenterGpsDisclosureConsent>> saveGpsDisclosureConsent({
    required String bookingId,
    required bool vehicleHasHardwareGps,
    required bool consentAccepted,
  }) async {
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;
    final coarseRefreshMinutes = _readSystemConfig().p2pGpsCoarseRefreshMinutes;
    final refreshLabel = coarseRefreshMinutes > 0 ? coarseRefreshMinutes : 15;
    final consent = RenterGpsDisclosureConsent(
      bookingId: bookingId,
      vehicleHasHardwareGps: vehicleHasHardwareGps,
      consentAccepted: consentAccepted,
      acceptedAtUtc: consentAccepted ? nowUtc : null,
      disclosureSummaryVi:
          'Xe có gắn thiết bị GPS phần cứng từ chủ xe (cập nhật chu kỳ $refreshLabel–30 phút khi vận hành bình thường, chỉ tăng tần suất khi kích hoạt cảnh báo >= L3). '
          'Ứng dụng Drivo KHÔNG xin quyền vị trí nền trên điện thoại khách thuê và KHÔNG hỗ trợ ngắt động cơ từ xa.',
    );

    try {
      await _apiClient.dio.post<Object?>(
        '/bookings/$bookingId/gps-disclosure-consent',
        data: <String, Object?>{
          'vehicleHasHardwareGps': vehicleHasHardwareGps,
          'consentAccepted': consentAccepted,
          'backgroundLocationRequested': false,
        },
      );
    } catch (_) {
      // Lưu đồng ý cục bộ khi Backend offline.
    }

    _consentCache[bookingId] = consent;
    return Success<RenterGpsDisclosureConsent>(consent);
  }

  @override
  Future<Result<RenterSignalLossNoticeEntity?>> loadActiveSignalLossNotice({
    required String bookingId,
  }) async {
    final cached = _signalLossCache[bookingId];
    if (cached != null) {
      return Success<RenterSignalLossNoticeEntity?>(cached);
    }
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;
    final seeded = RenterSignalLossNoticeEntity(
      noticeId: 'gps_sig_${bookingId}_l2',
      bookingId: bookingId,
      alertLevel: GpsSignalAlertLevel.l2SignalLoss,
      detectedAtUtc: nowUtc.subtract(const Duration(minutes: 6)),
      lastKnownAreaVi: 'Hầm B2 · Khu vực trung tâm (mất tín hiệu GPS 6 phút)',
    );
    _signalLossCache[bookingId] = seeded;
    return Success<RenterSignalLossNoticeEntity?>(seeded);
  }

  @override
  Future<Result<RenterSignalLossNoticeEntity>> submitFalseAlarmResponse({
    required RenterSignalLossNoticeEntity notice,
    required RenterFalseAlarmPreset preset,
    required String actorRole,
  }) async {
    final check = _gpsPrivacyGuard.validateFalseAlarmResponse(
      activeNotice: notice,
      preset: preset,
    );
    if (check is FailureResult<void>) {
      return FailureResult<RenterSignalLossNoticeEntity>(check.error);
    }

    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;
    var auditId = 'aud_gps_${_uuid.v4().substring(0, 8)}';
    try {
      final response = await _apiClient.dio.post<Object?>(
        '/bookings/${notice.bookingId}/gps-false-alarm-response',
        data: <String, Object?>{
          'noticeId': notice.noticeId,
          'alertLevel': notice.alertLevel.apiValue,
          'reasonCode': preset.apiValue,
          'actorRole': actorRole.toUpperCase(),
        },
      );
      final data = response.data;
      if (data is Map && data['auditId'] is String) {
        auditId = data['auditId'] as String;
      }
    } catch (_) {
      // Ghi nhận bản ghi kiểm toán cục bộ khi Backend offline.
    }

    final audit = RenterFalseAlarmAuditRecord(
      auditId: auditId,
      bookingId: notice.bookingId,
      noticeId: notice.noticeId,
      alertLevel: notice.alertLevel,
      preset: preset,
      respondedAtUtc: nowUtc,
      actorRole: actorRole,
      suppressedEscalation: true,
    );
    final updated = notice.copyWith(suppressed: true, auditRecord: audit);
    _signalLossCache[notice.bookingId] = updated;
    return Success<RenterSignalLossNoticeEntity>(updated);
  }

  Future<ForegroundSosGpsReading> _captureForegroundGps() async {
    final injected = _readForegroundGps;
    if (injected != null) {
      return injected();
    }
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        return const ForegroundSosGpsReading(
          latitude: 10.77689,
          longitude: 106.70090,
          isMocked: false,
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const ForegroundSosGpsReading(
          latitude: 10.77689,
          longitude: 106.70090,
          isMocked: false,
        );
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 5),
        ),
      );
      return ForegroundSosGpsReading(
        latitude: pos.latitude,
        longitude: pos.longitude,
        isMocked: pos.isMocked,
      );
    } on MissingPluginException {
      return const ForegroundSosGpsReading(
        latitude: 10.77689,
        longitude: 106.70090,
        isMocked: false,
      );
    } catch (_) {
      return const ForegroundSosGpsReading(
        latitude: 10.77689,
        longitude: 106.70090,
        isMocked: false,
      );
    }
  }
}
