import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client_provider.dart';

/// Chế độ vận hành Điểm Tín nhiệm Trust Score v1 (WS 1 — Wave 3):
/// mặc định `shadowMode` cho tới khi đủ dữ liệu thực tế (>= 90 ngày hoặc cổng Admin).
enum TrustScoreRolloutMode {
  shadowMode('SHADOW_MODE', 'Chế độ Theo dõi (Shadow Mode)'),
  liveMode('LIVE_MODE', 'Đang áp dụng thực tế (Live Mode)');

  const TrustScoreRolloutMode(this.apiValue, this.labelVi);
  final String apiValue;
  final String labelVi;
}

/// Chế độ triển khai mô hình Trust Score ML v2 (WS 5 — V2.0):
/// Bắt buộc giữ `championChallengerShadow` khi `labeledCompletedTrips < 10_000`.
enum TrustScoreMlDecisionMode {
  championChallengerShadow(
    'CHAMPION_CHALLENGER_SHADOW',
    'Champion–Challenger Shadow',
  ),
  activeDecision('ACTIVE_DECISION', 'Active Decision');

  const TrustScoreMlDecisionMode(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

/// Danh mục 5 thành phố trọng điểm Drivo V2.0 (`SGN`, `HAN`, `DAD`, `CXR`, `PQC`).
@immutable
final class DrivoScaleCity {
  const DrivoScaleCity({
    required this.code,
    required this.nameVi,
    required this.nameEn,
    required this.centerLat,
    required this.centerLng,
    required this.rescueHotline,
    this.dynamicPricingSuggestEnabled = true,
    this.emptyLegMode = 'MANUAL_CONCIERGE_PILOT',
  });

  final String code;
  final String nameVi;
  final String nameEn;
  final double centerLat;
  final double centerLng;
  final String rescueHotline;
  final bool dynamicPricingSuggestEnabled;
  final String emptyLegMode;

  String displayNameForLocale(String languageCode) =>
      languageCode.toLowerCase() == 'en' ? nameEn : nameVi;
}

/// Bộ danh mục 5 thành phố triển khai toàn quốc V2.0.
abstract final class DrivoCityCatalog {
  static const DrivoScaleCity sgn = DrivoScaleCity(
    code: 'SGN',
    nameVi: 'TP. Hồ Chí Minh',
    nameEn: 'Ho Chi Minh City',
    centerLat: 10.7769,
    centerLng: 106.7009,
    rescueHotline: '1900-636-801',
    emptyLegMode: 'AUTO_MATCH',
  );

  static const DrivoScaleCity han = DrivoScaleCity(
    code: 'HAN',
    nameVi: 'Hà Nội',
    nameEn: 'Hanoi',
    centerLat: 21.0285,
    centerLng: 105.8542,
    rescueHotline: '1900-636-802',
    emptyLegMode: 'AUTO_MATCH',
  );

  static const DrivoScaleCity dad = DrivoScaleCity(
    code: 'DAD',
    nameVi: 'Đà Nẵng',
    nameEn: 'Da Nang',
    centerLat: 16.0544,
    centerLng: 108.2022,
    rescueHotline: '1900-636-803',
  );

  static const DrivoScaleCity cxr = DrivoScaleCity(
    code: 'CXR',
    nameVi: 'Nha Trang',
    nameEn: 'Nha Trang',
    centerLat: 12.2388,
    centerLng: 109.1967,
    rescueHotline: '1900-636-804',
  );

  static const DrivoScaleCity pqc = DrivoScaleCity(
    code: 'PQC',
    nameVi: 'Phú Quốc',
    nameEn: 'Phu Quoc',
    centerLat: 10.2899,
    centerLng: 103.9840,
    rescueHotline: '1900-636-805',
  );

  static const List<DrivoScaleCity> allFiveCities = <DrivoScaleCity>[
    sgn,
    han,
    dad,
    cxr,
    pqc,
  ];

  static DrivoScaleCity byCode(String rawCode) {
    final normalized = rawCode.trim().toUpperCase();
    for (final city in allFiveCities) {
      if (city.code == normalized) {
        return city;
      }
    }
    return sgn;
  }
}

/// Trạng thái Circuit Breaker cho Pilot Hỗ trợ Phạt nguội (WS 4 — BR-08):
/// cảnh báo ở 70% và tự động ĐÓNG flag ngay khi `lossRatio > 80%`.
@immutable
final class FineSupportCircuitBreakerState {
  const FineSupportCircuitBreakerState({
    this.lossRatio = 0.42,
    this.warningThreshold = 0.70,
    this.autoCloseThreshold = 0.80,
    this.tripped = false,
  });

  final double lossRatio;
  final double warningThreshold;
  final double autoCloseThreshold;
  final bool tripped;

  bool get isWarning => !isClosed && lossRatio >= warningThreshold;
  bool get isClosed => tripped || lossRatio > autoCloseThreshold;

  FineSupportCircuitBreakerState copyWith({
    double? lossRatio,
    double? warningThreshold,
    double? autoCloseThreshold,
    bool? tripped,
  }) {
    final nextRatio = lossRatio ?? this.lossRatio;
    final nextClose = autoCloseThreshold ?? this.autoCloseThreshold;
    final nextTripped = (tripped ?? this.tripped) || nextRatio > nextClose;
    return FineSupportCircuitBreakerState(
      lossRatio: nextRatio,
      warningThreshold: warningThreshold ?? this.warningThreshold,
      autoCloseThreshold: nextClose,
      tripped: nextTripped,
    );
  }
}

/// Khóa Feature Flags chuẩn V1.5 + V2.0 (đồng bộ Backend `FeatureFlagsService` / `SystemConfigModule`).
abstract final class DrivoFeatureFlagKeys {
  // V1.5 Nhịp 1 (T6–T7)
  static const String v15PreauthCard = 'flag_v15_preauth_card';
  static const String v15MiniSaasFull = 'flag_v15_minisaas_full';
  static const String v15DisputeAuto = 'flag_v15_dispute_auto';
  static const String v15AntiFraudEngine = 'flag_v15_antifraud_engine';
  static const String v15MakeAnOffer = 'flag_v15_make_an_offer';
  static const String v15MicroClaim = 'flag_v15_micro_claim';
  static const String v15SmartKeybox = 'flag_v15_smart_keybox';

  // V1.5 Nhịp 2 (Gate 1)
  static const String gate1HanoiExpansion = 'flag_gate1_hanoi_expansion';
  static const String gate1VoucherReferralScale =
      'flag_gate1_voucher_referral_scale';
  static const String v15WebMarketplaceCheckout =
      'flag_v15_web_marketplace_checkout';
  static const String v15MultiCarRtb = 'flag_v15_multi_car_rtb';

  // V1.5 Nhịp 3 (~T8 >= 90 ngày dữ liệu)
  static const String v15TrustScoreLive = 'flag_v15_trust_score_live';

  // Circuit Breaker Pilot Hỗ trợ phạt nguội
  static const String v15FineSupportPilot = 'flag_v15_fine_support_pilot';

  // V2.0 Phase 3 (Workstreams 1–6)
  static const String v20Tier2IotKeyless = 'flag_v20_tier2_iot_keyless';
  static const String v20Hourly4h8h = 'flag_v20_hourly_4h_8h';
  static const String v20DualGpsSoc = 'flag_v20_dual_gps_soc';
  static const String v20ChauffeurYellowPlate =
      'flag_v20_chauffeur_yellow_plate';
  static const String v20EmptyLegCharter = 'flag_v20_empty_leg_charter';
  static const String v20RfqEvents = 'flag_v20_rfq_events';
  static const String v20B2bPortal = 'flag_v20_b2b_portal';
  static const String v20TrustScoreMl = 'flag_v20_trust_score_ml';
  static const String v20PassportIcao9303 = 'flag_v20_passport_icao9303';
  static const String v20DynamicPricingSuggest =
      'flag_v20_dynamic_pricing_suggest';
}

/// Trạng thái Feature Flags (MVP + V1.5 + V2.0), danh mục 5 thành phố & SPKI Pin Rotation.
@immutable
final class FeatureFlagsState {
  const FeatureFlagsState({
    required this.version,
    required this.flags,
    required this.lastSyncedAt,
    this.syncedFromRemote = false,
    this.trustScoreMode = TrustScoreRolloutMode.shadowMode,
    this.operatingDaysData = 92,
    this.fineSupportBreaker = const FineSupportCircuitBreakerState(),
    this.supportedCities = DrivoCityCatalog.allFiveCities,
    this.mlLabeledTripsCount = 6420,
    this.mlMinTripsForActiveDecision = 10000,
  });

  factory FeatureFlagsState.mvpDefaults() => FeatureFlagsState(
    version: 'v2.0-local-defaults',
    flags: const <String, bool>{
      // MVP lõi
      'mvp.instant_book': true,
      'mvp.request_to_book_single': true,
      'mvp.ekyc_nfc_liveness': true,
      'mvp.handover_16_points': true,
      'mvp.handover_video_watermark': true,
      'mvp.ev_delta_soc_settlement': true,
      'mvp.traffic_fines_center': true,
      'mvp.long_term_lead_form': true,
      // V1.5 Nhịp 1 (T6–T7)
      DrivoFeatureFlagKeys.v15PreauthCard: true,
      DrivoFeatureFlagKeys.v15MiniSaasFull: true,
      DrivoFeatureFlagKeys.v15DisputeAuto: true,
      DrivoFeatureFlagKeys.v15AntiFraudEngine: true,
      DrivoFeatureFlagKeys.v15MakeAnOffer: true,
      DrivoFeatureFlagKeys.v15MicroClaim: true,
      DrivoFeatureFlagKeys.v15SmartKeybox: true,
      // V1.5 Nhịp 2 (Gate 1)
      DrivoFeatureFlagKeys.gate1HanoiExpansion: true,
      DrivoFeatureFlagKeys.gate1VoucherReferralScale: true,
      DrivoFeatureFlagKeys.v15WebMarketplaceCheckout: true,
      DrivoFeatureFlagKeys.v15MultiCarRtb: true,
      // V1.5 Nhịp 3 (Trust Score mặc định SHADOW_MODE -> cờ live = false cho tới khi mở cổng)
      DrivoFeatureFlagKeys.v15TrustScoreLive: false,
      // Circuit Breaker Pilot Hỗ trợ phạt nguội
      DrivoFeatureFlagKeys.v15FineSupportPilot: true,
      // V2.0 Workstreams 1–6 (có tiền điều kiện riêng ở domain/backend)
      DrivoFeatureFlagKeys.v20Tier2IotKeyless: true,
      DrivoFeatureFlagKeys.v20Hourly4h8h: true,
      DrivoFeatureFlagKeys.v20DualGpsSoc: true,
      DrivoFeatureFlagKeys.v20ChauffeurYellowPlate: true,
      DrivoFeatureFlagKeys.v20EmptyLegCharter: true,
      DrivoFeatureFlagKeys.v20RfqEvents: true,
      DrivoFeatureFlagKeys.v20B2bPortal: true,
      DrivoFeatureFlagKeys.v20TrustScoreMl: true,
      DrivoFeatureFlagKeys.v20PassportIcao9303: true,
      DrivoFeatureFlagKeys.v20DynamicPricingSuggest: true,
      // Khóa tương thích ngược MVP/V1.5
      'v15.credit_preauth': false,
      'v15.trust_score_deposit_waiver': false,
      'v15.quick_micro_claim': false,
      'v15.make_an_offer': false,
      'v20.ble_iot_keyless': false,
    },
    lastSyncedAt: DateTime.utc(2026, 12, 13),
  );

  final String version;
  final Map<String, bool> flags;
  final DateTime lastSyncedAt;
  final bool syncedFromRemote;
  final TrustScoreRolloutMode trustScoreMode;
  final int operatingDaysData;
  final FineSupportCircuitBreakerState fineSupportBreaker;
  final List<DrivoScaleCity> supportedCities;
  final int mlLabeledTripsCount;
  final int mlMinTripsForActiveDecision;

  bool isEnabled(String key, {bool fallback = false}) {
    if (key == DrivoFeatureFlagKeys.v15FineSupportPilot &&
        fineSupportBreaker.isClosed) {
      return false;
    }
    return flags[key] ?? fallback;
  }

  // V1.5 getters
  bool get isPreauthCardEnabled =>
      isEnabled(DrivoFeatureFlagKeys.v15PreauthCard);
  bool get isMiniSaasFullEnabled =>
      isEnabled(DrivoFeatureFlagKeys.v15MiniSaasFull);
  bool get isDisputeAutoEnabled =>
      isEnabled(DrivoFeatureFlagKeys.v15DisputeAuto);
  bool get isAntiFraudEnabled =>
      isEnabled(DrivoFeatureFlagKeys.v15AntiFraudEngine);
  bool get isHanoiExpansionEnabled =>
      isEnabled(DrivoFeatureFlagKeys.gate1HanoiExpansion);
  bool get isVoucherReferralEnabled =>
      isEnabled(DrivoFeatureFlagKeys.gate1VoucherReferralScale);
  bool get isMultiCarRtbEnabled =>
      isEnabled(DrivoFeatureFlagKeys.v15MultiCarRtb);
  bool get isTrustScoreLive =>
      trustScoreMode == TrustScoreRolloutMode.liveMode &&
      isEnabled(DrivoFeatureFlagKeys.v15TrustScoreLive);
  bool get isFineSupportPilotActive =>
      isEnabled(DrivoFeatureFlagKeys.v15FineSupportPilot);

  // V2.0 getters
  bool get isTier2IotKeylessEnabled =>
      isEnabled(DrivoFeatureFlagKeys.v20Tier2IotKeyless);
  bool get isHourly4h8hEnabled => isEnabled(DrivoFeatureFlagKeys.v20Hourly4h8h);
  bool get isDualGpsSocEnabled => isEnabled(DrivoFeatureFlagKeys.v20DualGpsSoc);
  bool get isChauffeurYellowPlateEnabled =>
      isEnabled(DrivoFeatureFlagKeys.v20ChauffeurYellowPlate);
  bool get isEmptyLegCharterEnabled =>
      isEnabled(DrivoFeatureFlagKeys.v20EmptyLegCharter);
  bool get isRfqEventsEnabled => isEnabled(DrivoFeatureFlagKeys.v20RfqEvents);
  bool get isB2bPortalEnabled => isEnabled(DrivoFeatureFlagKeys.v20B2bPortal);
  bool get isTrustScoreMlEnabled =>
      isEnabled(DrivoFeatureFlagKeys.v20TrustScoreMl);
  bool get isPassportIcao9303Enabled =>
      isEnabled(DrivoFeatureFlagKeys.v20PassportIcao9303);
  bool get isDynamicPricingSuggestEnabled =>
      isEnabled(DrivoFeatureFlagKeys.v20DynamicPricingSuggest);

  /// Chặn cứng `ACTIVE_DECISION` khi số chuyến có nhãn < 10.000.
  TrustScoreMlDecisionMode get trustScoreMlMode =>
      isTrustScoreMlEnabled &&
          mlLabeledTripsCount >= mlMinTripsForActiveDecision
      ? TrustScoreMlDecisionMode.activeDecision
      : TrustScoreMlDecisionMode.championChallengerShadow;

  FeatureFlagsState copyWith({
    String? version,
    Map<String, bool>? flags,
    DateTime? lastSyncedAt,
    bool? syncedFromRemote,
    TrustScoreRolloutMode? trustScoreMode,
    int? operatingDaysData,
    FineSupportCircuitBreakerState? fineSupportBreaker,
    List<DrivoScaleCity>? supportedCities,
    int? mlLabeledTripsCount,
    int? mlMinTripsForActiveDecision,
  }) {
    return FeatureFlagsState(
      version: version ?? this.version,
      flags: flags ?? this.flags,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      syncedFromRemote: syncedFromRemote ?? this.syncedFromRemote,
      trustScoreMode: trustScoreMode ?? this.trustScoreMode,
      operatingDaysData: operatingDaysData ?? this.operatingDaysData,
      fineSupportBreaker: fineSupportBreaker ?? this.fineSupportBreaker,
      supportedCities: supportedCities ?? this.supportedCities,
      mlLabeledTripsCount: mlLabeledTripsCount ?? this.mlLabeledTripsCount,
      mlMinTripsForActiveDecision:
          mlMinTripsForActiveDecision ?? this.mlMinTripsForActiveDecision,
    );
  }
}

/// Giao diện Remote Config để gắn trực tiếp `firebase_remote_config` khi nạp `google-services.json`.
abstract interface class RemoteConfigAdapter {
  Future<FeatureFlagsResponseDto?> fetchFlagsAndPins();
}

final class BackendRemoteConfigAdapter implements RemoteConfigAdapter {
  const BackendRemoteConfigAdapter(this._apiClient);

  final DrivoApiClient _apiClient;

  @override
  Future<FeatureFlagsResponseDto?> fetchFlagsAndPins() async {
    final res = await _apiClient.getFeatureFlags();
    return res.when(success: (dto) => dto, failure: (_) => null);
  }
}

/// Bộ quản lý Feature Flags MVP + V1.5 + V2.0, Circuit Breaker phạt nguội & xoay vòng SPKI Pin động.
final class FeatureFlagsController extends Notifier<FeatureFlagsState> {
  @override
  FeatureFlagsState build() => FeatureFlagsState.mvpDefaults();

  Future<void> syncFromRemote() async {
    final adapter = BackendRemoteConfigAdapter(
      ref.read(drivoApiClientProvider),
    );
    final remote = await adapter.fetchFlagsAndPins();
    if (remote == null || !ref.mounted) {
      return;
    }
    applyRemoteResponse(remote);
  }

  /// Danh sách toàn bộ host REST & WebSocket áp dụng xoay vòng pin SPKI khẩn cấp.
  static const List<String> allPinnedDrivoHosts = <String>[
    'api.drivo.vn',
    'ws.drivo.vn',
    'api-stg.drivo.vn',
    'ws-stg.drivo.vn',
    'api-dev.drivo.vn',
    'ws-dev.drivo.vn',
  ];

  void applyRemoteResponse(FeatureFlagsResponseDto remote) {
    final merged = Map<String, bool>.from(state.flags)..addAll(remote.flags);
    if (remote.spkiPinsByHost.isNotEmpty) {
      final rotated = <String, SpkiPinSet>{};
      for (final entry in remote.spkiPinsByHost.entries) {
        if (entry.value.isNotEmpty) {
          final pinSet = SpkiPinSet(
            primaryPinSha256: entry.value.first,
            backupPinsSha256: entry.value.skip(1).toList(growable: false),
            version: remote.version,
            rotatedAt: remote.updatedAt,
          );
          rotated[entry.key] = pinSet;
          if (entry.key == '*') {
            for (final host in allPinnedDrivoHosts) {
              rotated[host] = pinSet;
            }
          }
        }
      }
      if (rotated.isNotEmpty) {
        ref
            .read(spkiPinningConfiguratorProvider)
            .applyRemoteConfigRotation(rotated);
      }
    }

    final liveEnabled = merged[DrivoFeatureFlagKeys.v15TrustScoreLive] ?? false;

    state = state.copyWith(
      version: remote.version,
      flags: Map<String, bool>.unmodifiable(merged),
      lastSyncedAt: remote.updatedAt,
      syncedFromRemote: true,
      trustScoreMode: liveEnabled
          ? TrustScoreRolloutMode.liveMode
          : TrustScoreRolloutMode.shadowMode,
    );
  }

  /// Xoay vòng khẩn cấp tập mã băm SPKI SHA-256 cho cả Dio REST & WebSocket
  /// từ Remote Config mà không cần người dùng cập nhật lại phiên bản ứng dụng.
  void applyEmergencySpkiPinRotation({
    required String primaryPinSha256,
    List<String> backupPinsSha256 = const <String>[],
    required String version,
    List<String>? targetHosts,
    DateTime? rotatedAt,
  }) {
    final effectiveRotatedAt = rotatedAt ?? DateTime.now().toUtc();
    final pinSet = SpkiPinSet(
      primaryPinSha256: primaryPinSha256,
      backupPinsSha256: backupPinsSha256,
      version: version,
      rotatedAt: effectiveRotatedAt,
    );
    final hosts = targetHosts ?? allPinnedDrivoHosts;
    final rotated = <String, SpkiPinSet>{
      '*': pinSet,
      for (final host in hosts) host: pinSet,
    };
    ref
        .read(spkiPinningConfiguratorProvider)
        .applyRemoteConfigRotation(rotated);
    state = state.copyWith(
      version: version,
      lastSyncedAt: effectiveRotatedAt,
      syncedFromRemote: true,
    );
  }

  /// Cập nhật tỷ lệ tổn thất (`loss_ratio`) cho Pilot Hỗ trợ Phạt nguội —
  /// tự động ĐÓNG cờ `flag_v15_fine_support_pilot` khi vượt ngưỡng `autoCloseThreshold` (80%).
  void updateFineSupportLossRatio(
    double lossRatio, {
    double warningThreshold = 0.70,
    double autoCloseThreshold = 0.80,
  }) {
    final nextBreaker = FineSupportCircuitBreakerState(
      lossRatio: lossRatio,
      warningThreshold: warningThreshold,
      autoCloseThreshold: autoCloseThreshold,
      tripped: lossRatio > autoCloseThreshold,
    );
    final updatedFlags = Map<String, bool>.from(state.flags);
    if (nextBreaker.isClosed) {
      updatedFlags[DrivoFeatureFlagKeys.v15FineSupportPilot] = false;
    }
    state = state.copyWith(
      flags: Map<String, bool>.unmodifiable(updatedFlags),
      fineSupportBreaker: nextBreaker,
    );
  }

  /// Chuyển chế độ Trust Score giữa `SHADOW_MODE` và `LIVE_MODE`.
  void setTrustScoreRolloutMode(TrustScoreRolloutMode mode) {
    final updatedFlags = Map<String, bool>.from(state.flags)
      ..[DrivoFeatureFlagKeys.v15TrustScoreLive] =
          mode == TrustScoreRolloutMode.liveMode;
    state = state.copyWith(
      flags: Map<String, bool>.unmodifiable(updatedFlags),
      trustScoreMode: mode,
    );
  }

  /// Cập nhật số chuyến có nhãn phục vụ cổng cứng `>= 10,000` của Trust Score ML v2.
  void updateMlLabeledTripsCount(int count, {int? minRequired}) {
    state = state.copyWith(
      mlLabeledTripsCount: count,
      mlMinTripsForActiveDecision:
          minRequired ?? state.mlMinTripsForActiveDecision,
    );
  }

  void setFlagOverride(String key, bool enabled) {
    final updatedFlags = Map<String, bool>.from(state.flags)..[key] = enabled;
    state = state.copyWith(
      flags: Map<String, bool>.unmodifiable(updatedFlags),
      trustScoreMode: key == DrivoFeatureFlagKeys.v15TrustScoreLive
          ? (enabled
                ? TrustScoreRolloutMode.liveMode
                : TrustScoreRolloutMode.shadowMode)
          : state.trustScoreMode,
    );
  }
}

final featureFlagsProvider =
    NotifierProvider<FeatureFlagsController, FeatureFlagsState>(
      FeatureFlagsController.new,
    );
