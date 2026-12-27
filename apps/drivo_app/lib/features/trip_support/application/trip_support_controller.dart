import 'package:drivo_core/drivo_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/env/app_env.dart';
import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import '../../../shared/domain/session_state.dart';
import '../data/repositories/trip_support_repository_impl.dart';
import '../domain/entities/trip_support_entities.dart';
import '../domain/repositories/trip_support_repository.dart';

/// Khóa cô lập Hỗ trợ chuyến (SOS 24/7, Gia hạn, Trả sớm) theo `(bookingId, activeRole)`.
typedef TripSupportSessionKey = ({String bookingId, UserRole activeRole});

final tripSupportRepositoryProvider = Provider<TripSupportRepository>((ref) {
  final env = ref.watch(appEnvProvider);
  return TripSupportRepositoryImpl(
    apiClient: ref.watch(drivoApiClientProvider),
    readSystemConfig: () => ref.read(systemConfigProvider),
    supportHotline: env.supportHotline,
  );
});

@immutable
final class TripSupportUiState {
  const TripSupportUiState({
    required this.bookingId,
    required this.activeRole,
    required this.selectedIncidentType,
    required this.scenePhotoPaths,
    this.policy,
    this.lastSosAlert,
    this.extensionQuote,
    this.earlyReturnBreakdown,
    this.gpsDisclosureConsent,
    this.activeSignalLossNotice,
    this.isBusy = false,
    this.errorMessage,
    this.statusBanner,
  });

  final String bookingId;
  final UserRole activeRole;
  final SosIncidentType selectedIncidentType;
  final List<String> scenePhotoPaths;
  final TripSupportPolicyConfig? policy;
  final SosAlertEntity? lastSosAlert;
  final TripExtensionQuoteEntity? extensionQuote;
  final EarlyReturnBreakdownEntity? earlyReturnBreakdown;
  final RenterGpsDisclosureConsent? gpsDisclosureConsent;
  final RenterSignalLossNoticeEntity? activeSignalLossNotice;
  final bool isBusy;
  final String? errorMessage;
  final String? statusBanner;

  TripSupportUiState copyWith({
    SosIncidentType? selectedIncidentType,
    List<String>? scenePhotoPaths,
    TripSupportPolicyConfig? policy,
    SosAlertEntity? lastSosAlert,
    TripExtensionQuoteEntity? extensionQuote,
    EarlyReturnBreakdownEntity? earlyReturnBreakdown,
    RenterGpsDisclosureConsent? gpsDisclosureConsent,
    RenterSignalLossNoticeEntity? activeSignalLossNotice,
    bool? isBusy,
    String? errorMessage,
    bool clearError = false,
    String? statusBanner,
  }) {
    return TripSupportUiState(
      bookingId: bookingId,
      activeRole: activeRole,
      selectedIncidentType: selectedIncidentType ?? this.selectedIncidentType,
      scenePhotoPaths: scenePhotoPaths ?? this.scenePhotoPaths,
      policy: policy ?? this.policy,
      lastSosAlert: lastSosAlert ?? this.lastSosAlert,
      extensionQuote: extensionQuote ?? this.extensionQuote,
      earlyReturnBreakdown: earlyReturnBreakdown ?? this.earlyReturnBreakdown,
      gpsDisclosureConsent: gpsDisclosureConsent ?? this.gpsDisclosureConsent,
      activeSignalLossNotice:
          activeSignalLossNotice ?? this.activeSignalLossNotice,
      isBusy: isBusy ?? this.isBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      statusBanner: statusBanner ?? this.statusBanner,
    );
  }
}

/// Điều phối SOS 24/7, Gia hạn chuyến (`BR-03`) & Trả sớm dùng `autoDispose`.
final class TripSupportController extends Notifier<TripSupportUiState> {
  TripSupportController(this.arg);

  final TripSupportSessionKey arg;

  @override
  TripSupportUiState build() {
    return TripSupportUiState(
      bookingId: arg.bookingId,
      activeRole: arg.activeRole,
      selectedIncidentType: SosIncidentType.breakdownFlatTire,
      scenePhotoPaths: const <String>[],
    );
  }

  Future<void> loadPolicy() async {
    final repo = ref.read(tripSupportRepositoryProvider);
    final res = await repo.loadPolicyConfig();
    res.when(
      success: (policy) => state = state.copyWith(policy: policy),
      failure: (err) => state = state.copyWith(errorMessage: err.message),
    );
  }

  void selectIncidentType(SosIncidentType type) {
    state = state.copyWith(selectedIncidentType: type, clearError: true);
  }

  void attachScenePhoto(String path) {
    if (path.trim().isEmpty) {
      return;
    }
    state = state.copyWith(
      scenePhotoPaths: List<String>.unmodifiable(<String>[
        ...state.scenePhotoPaths,
        path.trim(),
      ]),
      clearError: true,
    );
  }

  Future<bool> triggerSos({
    required String bookingStatusApi,
    required String description,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(tripSupportRepositoryProvider);
    final res = await repo.triggerSosAlert(
      bookingId: state.bookingId,
      bookingStatusApi: bookingStatusApi,
      incidentType: state.selectedIncidentType,
      description: description,
      scenePhotoPaths: state.scenePhotoPaths,
    );
    return res.when(
      success: (alert) {
        state = state.copyWith(
          lastSosAlert: alert,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Đã gửi cảnh báo SOS ${alert.alertId} tới Chủ xe & Trung tâm vận hành 24/7 (${alert.resultingBookingStatusApi}). Hotline: ${alert.hotline247Number}.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  Future<bool> previewExtension({
    required String bookingStatusApi,
    required DateTime currentEndAtUtc,
    required DateTime requestedEndAtUtc,
    required Money dailyBaseRate,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(tripSupportRepositoryProvider);
    final res = await repo.requestExtensionQuote(
      bookingId: state.bookingId,
      bookingStatusApi: bookingStatusApi,
      currentEndAtUtc: currentEndAtUtc,
      requestedEndAtUtc: requestedEndAtUtc,
      dailyBaseRate: dailyBaseRate,
    );
    return res.when(
      success: (quote) {
        state = state.copyWith(
          extensionQuote: quote,
          isBusy: false,
          clearError: true,
          statusBanner: quote.eligible
              ? 'Xe trống lịch — Phụ phí gia hạn ${quote.totalExtraPayment.format()} đã bao gồm gia hạn bảo hiểm chuyến & phụ lục ${quote.electronicAddendumCode}.'
              : quote.ineligibilityReasonVi,
        );
        return quote.eligible;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  Future<bool> confirmExtensionPayment() async {
    final quote = state.extensionQuote;
    if (quote == null) {
      state = state.copyWith(
        errorMessage:
            'Vui lòng tính báo giá gia hạn trước khi thanh toán bổ sung.',
      );
      return false;
    }
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(tripSupportRepositoryProvider);
    final res = await repo.confirmExtensionPayment(quote: quote);
    return res.when(
      success: (confirmed) {
        state = state.copyWith(
          extensionQuote: confirmed,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Gia hạn chuyến thành công — Bảo hiểm chuyến và phụ lục ${confirmed.electronicAddendumCode} đã đồng bộ.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  Future<bool> submitEarlyReturn({
    required DateTime originalEndAtUtc,
    required DateTime actualCheckoutAtUtc,
    required DateTime noticedAtUtc,
    required Money dailyBaseRate,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(tripSupportRepositoryProvider);
    final res = await repo.recordEarlyReturn(
      bookingId: state.bookingId,
      originalEndAtUtc: originalEndAtUtc,
      actualCheckoutAtUtc: actualCheckoutAtUtc,
      noticedAtUtc: noticedAtUtc,
      dailyBaseRate: dailyBaseRate,
    );
    return res.when(
      success: (breakdown) {
        state = state.copyWith(
          earlyReturnBreakdown: breakdown,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Đã ghi nhận trả sớm — Dự kiến hoàn ${breakdown.refundableAmount.format()} cho ${breakdown.unusedFullDays} ngày trọn vẹn chưa sử dụng.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  /// WS 5 (BR-14): Khởi tạo trạng thái công bố GPS phần cứng & thông báo mất sóng L2/L3 (nếu có).
  Future<void> loadGpsPrivacyState({bool vehicleHasHardwareGps = true}) async {
    final repo = ref.read(tripSupportRepositoryProvider);
    final consentRes = await repo.saveGpsDisclosureConsent(
      bookingId: state.bookingId,
      vehicleHasHardwareGps: vehicleHasHardwareGps,
      consentAccepted: state.gpsDisclosureConsent?.consentAccepted ?? false,
    );
    final noticeRes = await repo.loadActiveSignalLossNotice(
      bookingId: state.bookingId,
    );
    if (!ref.mounted) {
      return;
    }

    state = state.copyWith(
      gpsDisclosureConsent: consentRes.when(
        success: (v) => v,
        failure: (_) => state.gpsDisclosureConsent,
      ),
      activeSignalLossNotice: noticeRes.when(
        success: (v) => v,
        failure: (_) => state.activeSignalLossNotice,
      ),
    );
  }

  /// WS 5 (BR-14): Bật/tắt đồng ý công bố thiết bị GPS gắn trên xe trước chuyến đi.
  Future<bool> toggleGpsDisclosureConsent(
    bool accepted, {
    bool vehicleHasHardwareGps = true,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(tripSupportRepositoryProvider);
    final res = await repo.saveGpsDisclosureConsent(
      bookingId: state.bookingId,
      vehicleHasHardwareGps: vehicleHasHardwareGps,
      consentAccepted: accepted,
    );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (consent) {
        state = state.copyWith(
          gpsDisclosureConsent: consent,
          isBusy: false,
          clearError: true,
          statusBanner: accepted
              ? 'Đã ghi nhận đồng ý công bố GPS phần cứng trên xe (App không xin vị trí chạy nền).'
              : 'Đã thu hồi trạng thái đồng ý công bố GPS trước chuyến.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  /// WS 5 (BR-14): Phản hồi nhanh 1 chạm giúp giảm báo động giả L2/L3 kèm nhật ký kiểm toán an ninh.
  Future<bool> respondToFalseAlarm(RenterFalseAlarmPreset preset) async {
    final notice = state.activeSignalLossNotice;
    if (notice == null) {
      state = state.copyWith(
        errorMessage: 'Không có cảnh báo mất tín hiệu L2/L3 đang mở.',
      );
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(tripSupportRepositoryProvider);
    final res = await repo.submitFalseAlarmResponse(
      notice: notice,
      preset: preset,
      actorRole: state.activeRole.name,
    );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (updated) {
        state = state.copyWith(
          activeSignalLossNotice: updated,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Đã xác nhận "${preset.labelVi}" — Tạm dừng leo thang cảnh báo ${updated.alertLevel.apiValue} & lưu kiểm toán an ninh ${updated.auditRecord?.auditId ?? ''}.',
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

final tripSupportControllerProvider = NotifierProvider.autoDispose
    .family<TripSupportController, TripSupportUiState, TripSupportSessionKey>(
      TripSupportController.new,
    );
