import 'dart:convert';

import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client_provider.dart';

/// Nguồn dữ liệu cấu hình động hiện tại.
enum SystemConfigSource { liveBackend, offlineSandboxPreview }

/// Trạng thái cấu hình hệ thống động nhận từ Backend (`GET /v1/system-configs`).
///
/// Toàn bộ tham số tiền tệ, thuế, phí sàn, tỷ lệ cọc, trần phụ phí, ngưỡng TTL,
/// bán kính làm mờ P2P và thông số EV đều được đọc động từ DTO máy chủ,
/// KHÔNG hard-code trong logic nghiệp vụ Flutter.
final class SystemConfigState {
  const SystemConfigState({
    required this.dto,
    required this.source,
    required this.serverTimeOffset,
    this.isRefreshing = false,
  });

  final PublicSystemConfigResponseDto dto;
  final SystemConfigSource source;
  final Duration serverTimeOffset;
  final bool isRefreshing;

  DateTime get serverAdjustedNowUtc =>
      DateTime.now().toUtc().add(serverTimeOffset);

  double get vatRate =>
      dto.readDouble(const <String>['tax.self_drive.vat_rate']) ?? 0;

  double get pitRate =>
      dto.readDouble(const <String>['tax.self_drive.pit_rate']) ?? 0;

  double get taxRateTotal {
    final explicitTotal = dto.readDouble(const <String>[
      'tax.self_drive.total_rate',
      'tax_rate_total',
      't_tax',
    ]);
    if (explicitTotal != null) {
      return explicitTotal;
    }
    return vatRate + pitRate;
  }

  double get renterServiceFeeRate => _requireDouble(const <String>[
    'pricing.commission.renter_rate',
    'pricing.renter_service_fee_rate',
    'renter_commission_rate',
    'c_r',
  ]);

  double get ownerCommissionRate => _requireDouble(const <String>[
    'pricing.commission.owner_rate',
    'pricing.owner_commission_rate',
    'owner_commission_rate',
    'c_o',
  ]);

  int get dailyInsuranceRateVnd => _requireInt(const <String>[
    'pricing.insurance.daily_rate_vnd',
    'insurance_daily_rate_vnd',
  ]);

  int get insuranceDeductibleVnd => _requireInt(const <String>[
    'pricing.insurance.deductible_vnd',
    'insurance_deductible_vnd',
  ]);

  double get bookingDepositRate => _requireDouble(const <String>[
    'pricing.booking_deposit_ratio',
    'payment.booking_deposit_rate',
    'booking_deposit_rate',
  ]);

  int get shortNoticeFullPaymentHours =>
      _requireInt(const <String>['pricing.short_notice_full_payment_hours']);

  int get finalPaymentReminderHours =>
      _requireInt(const <String>['pricing.final_payment_reminder_hours']);

  int get finalPaymentDeadlineHours =>
      _requireInt(const <String>['pricing.final_payment_deadline_hours']);

  double get rollingReserveNewOwnerRate => _requireDouble(const <String>[
    'reserve.new_owner_rate',
    'rolling_reserve_new_owner_rate',
  ]);

  int get rollingReserveNewOwnerDays => _requireInt(const <String>[
    'reserve.new_owner_hold_days',
    'reserve.new_owner_days',
    'rolling_reserve_new_owner_days',
  ]);

  double get rollingReserveTrustedOwnerRate =>
      _requireDouble(const <String>['reserve.trusted_owner_rate']);

  int get rollingReserveCapVnd =>
      _requireInt(const <String>['reserve.cap_vnd']);

  int get cancelGracePeriodMinutes =>
      _requireInt(const <String>['cancellation.grace_period_minutes']);

  int get cancelGraceMinLeadRegularHours =>
      _requireInt(const <String>['cancellation.grace_min_lead_hours_regular']);

  int get cancelGraceMinLeadHolidayHours =>
      _requireInt(const <String>['cancellation.grace_min_lead_hours_holiday']);

  int get cancelGraceMaxPerMonth =>
      _requireInt(const <String>['cancellation.grace_max_per_month']);

  double get cancelRegularGt7dRate => _requireDouble(const <String>[
    'cancellation.regular.gt_7d_deposit_forfeit_rate',
  ]);

  double get cancelRegularLte7dRate => _requireDouble(const <String>[
    'cancellation.regular.lte_7d_deposit_forfeit_rate',
  ]);

  double get cancelRegularLt24hRate => _requireDouble(const <String>[
    'cancellation.regular.lt_24h_deposit_forfeit_rate',
  ]);

  double get cancelHolidayGt14dRate => _requireDouble(const <String>[
    'cancellation.holiday.gt_14d_deposit_forfeit_rate',
  ]);

  double get cancelHolidayLte14dRate => _requireDouble(const <String>[
    'cancellation.holiday.lte_14d_deposit_forfeit_rate',
  ]);

  double get cancelHolidayLt72hRate => _requireDouble(const <String>[
    'cancellation.holiday.lt_72h_deposit_forfeit_rate',
  ]);

  double get ownerCancelPenaltyRate => _requireDouble(const <String>[
    'cancellation.owner_cancel_deposit_penalty_rate',
  ]);

  int get ownerCancelPenaltyCapVnd =>
      _requireInt(const <String>['cancellation.owner_cancel_penalty_cap_vnd']);

  int get lateGraceMinutes =>
      _requireInt(const <String>['surcharge.late_grace_minutes']);

  int get lateFullDayThresholdHours =>
      _requireInt(const <String>['surcharge.late_full_day_threshold_hours']);

  int get lateHourlyCapVnd =>
      _requireInt(const <String>['surcharge.late_hourly_cap_vnd']);

  int get kmLimitPerDayDefault =>
      _requireInt(const <String>['surcharge.km_limit_per_day_default']);

  int get overKmRateCapVnd =>
      _requireInt(const <String>['surcharge.over_km_rate_cap_vnd']);

  int get cleaningFeeCapVnd =>
      _requireInt(const <String>['surcharge.cleaning_fee_cap_vnd']);

  int get fuelUnitPriceVnd =>
      _requireInt(const <String>['surcharge.fuel_unit_price_vnd']);

  int get standardMinAgeYears =>
      _requireInt(const <String>['eligibility.standard.min_age_years']);

  int get standardMinTenureMonths =>
      _requireInt(const <String>['eligibility.standard.min_tenure_months']);

  int get luxuryMinAgeYears =>
      _requireInt(const <String>['eligibility.luxury.min_age_years']);

  int get luxuryMinTenureMonths =>
      _requireInt(const <String>['eligibility.luxury.min_tenure_months']);

  int get bookingHoldTtlMinutes => _requireInt(const <String>[
    'ttl.booking_hold_minutes',
    'booking_hold_ttl_minutes',
  ]);

  int get quoteTtlMinutes => _requireInt(const <String>[
    'ttl.price_quote_minutes',
    'quote_ttl_minutes',
  ]);

  int get ownerApprovalMinutes =>
      _requireInt(const <String>['ttl.owner_approval_minutes']);

  int get bookingBufferMinutes =>
      _requireInt(const <String>['ttl.booking_buffer_minutes']);

  int get settlementWindowHours =>
      _requireInt(const <String>['ttl.settlement_window_hours']);

  int get reviewWindowDays =>
      _requireInt(const <String>['ttl.review_window_days']);

  int get bankChangePayoutLockHours =>
      _requireInt(const <String>['ttl.bank_change_payout_lock_hours']);

  double get instantBookMinCalendarHealth =>
      _requireDouble(const <String>['calendar.instant_book_min_health_score']);

  int get minHandoverPoints =>
      _requireInt(const <String>['handover.min_required_points']);

  int get p2pPrivacyBlurRadiusMeters => _requireInt(const <String>[
    'location.p2p_blur_radius_meters',
    'map.p2p_privacy_blur_radius_meters',
    'p2p_blur_radius_meters',
  ]);

  int get standardTripDays => _requireInt(const <String>[
    'pricing.standard_trip_days',
    'standard_trip_days',
  ]);

  double get ekycFirstAttemptTargetRate => _requireDouble(const <String>[
    'ekyc.poc_first_attempt_target_rate',
    'ekyc.first_attempt_target_rate',
    'ekyc_target_rate',
  ]);

  int get evSocTolerancePercent => _requireInt(const <String>[
    'ev.soc_tolerance_percent',
    'ev_soc_tolerance_percent',
  ]);

  int get evKwhRateVnd => _requireInt(const <String>[
    'ev.kwh_unit_price_vnd',
    'ev.kwh_rate_vnd',
    'ev_kwh_rate_vnd',
  ]);

  int get trafficFineHoldDays => _requireInt(const <String>[
    'fines.deposit_hold_days',
    'fines.hold_days',
    'traffic_fine_hold_days',
  ]);

  Money get fineDepositHoldAmountVnd =>
      Money.vnd(_requireInt(const <String>['fines.deposit_hold_amount_vnd']));

  Money get securityDepositSampleVnd => Money.vnd(
    _requireInt(const <String>[
      'pricing.deposit.standard_vnd',
      'payment.default_security_deposit_vnd',
      'security_deposit_vnd',
    ]),
  );

  Money get luxurySecurityDepositVnd =>
      Money.vnd(_requireInt(const <String>['pricing.deposit.luxury_vnd']));

  // === V1.5 DYNAMIC CONFIGS (WS 1–6 — đọc động từ SystemConfig, KHÔNG hard-code) ===

  int get preauthMinVnd => _requireInt(const <String>['preauth.min_vnd']);

  int get preauthMaxVnd => _requireInt(const <String>['preauth.max_vnd']);

  int get preauthMaxHoldDays =>
      _requireInt(const <String>['preauth.max_hold_days']);

  int get preauthExpiryWarningHours =>
      _requireInt(const <String>['preauth.expiry_warning_hours']);

  int get trustMinOperatingDaysForLive =>
      _requireInt(const <String>['trust.min_operating_days_for_live']);

  int get trustTierSVehicleCapVnd =>
      _requireInt(const <String>['trust.tier_s_vehicle_cap_vnd']);

  int get trustTierAVehicleCapVnd =>
      _requireInt(const <String>['trust.tier_a_vehicle_cap_vnd']);

  int get trustTierBVehicleCapVnd =>
      _requireInt(const <String>['trust.tier_b_vehicle_cap_vnd']);

  int get trustTierCVehicleCapVnd =>
      _requireInt(const <String>['trust.tier_c_vehicle_cap_vnd']);

  double get trustTierSDepositFactor =>
      _requireDouble(const <String>['trust.tier_s_deposit_factor']);

  double get trustTierADepositFactor =>
      _requireDouble(const <String>['trust.tier_a_deposit_factor']);

  double get trustTierBDepositFactor =>
      _requireDouble(const <String>['trust.tier_b_deposit_factor']);

  double get trustTierCDepositFactor =>
      _requireDouble(const <String>['trust.tier_c_deposit_factor']);

  int get makeAnOfferMinDays =>
      _requireInt(const <String>['offer.min_rental_days']);

  int get microClaimMaxAmountVnd =>
      _requireInt(const <String>['micro_claim.max_amount_vnd']);

  int get microClaimGarageHoldHours =>
      _requireInt(const <String>['micro_claim.garage_invoice_hold_hours']);

  int get multiCarRtbMaxCount =>
      _requireInt(const <String>['rtb.max_multi_car_count']);

  double get fineSupportWarningLossRatio =>
      _requireDouble(const <String>['fine_support.warning_loss_ratio']);

  double get fineSupportCircuitBreakerLossRatio =>
      _requireDouble(const <String>['fine_support.circuit_breaker_loss_ratio']);

  int get fineSupportMaxServiceCapVnd =>
      _requireInt(const <String>['fine_support.max_service_cap_vnd']);

  int get referralUnlockDaysAfterComplete =>
      _requireInt(const <String>['growth.referral_unlock_days_after_complete']);

  double get repeatRenterFeeDiscountRate =>
      _requireDouble(const <String>['growth.repeat_renter_fee_discount_rate']);

  double get sameOwnerRepeatDiscountRate =>
      _requireDouble(const <String>['growth.same_owner_repeat_discount_rate']);

  double get monthlyRentalDiscountRate =>
      _requireDouble(const <String>['pricing.monthly_discount_rate']);

  double get package12hRateFactor =>
      _requireDouble(const <String>['pricing.package_12h_rate_factor']);

  int get p2pGpsCoarseRefreshMinutes =>
      _requireInt(const <String>['gps.p2p_coarse_refresh_minutes']);

  int get smartKeyboxPinTtlMinutes =>
      _requireInt(const <String>['keybox.pin_ttl_minutes']);

  // === V2.0 DYNAMIC CONFIGS (WS 1–6 — đọc động từ SystemConfig, KHÔNG hard-code) ===

  int get tier2KeylessGeofenceRadiusMeters =>
      _requireInt(const <String>['keyless.tier2.geofence_radius_meters']);

  int get tier2TechSupportSlaMinutes =>
      _requireInt(const <String>['keyless.tier2.tech_sla_minutes']);

  double get tier2UnlockSlaTargetRate =>
      _requireDouble(const <String>['keyless.tier2.unlock_sla_target_rate']);

  double get tier2LowBatteryAlertVolts =>
      _requireDouble(const <String>['keyless.tier2.low_battery_alert_volts']);

  int get hourlyTurnaroundBufferMinutes =>
      _requireInt(const <String>['hourly.turnaround_buffer_minutes']);

  double get hourly4hRateFactor =>
      _requireDouble(const <String>['hourly.rate_factor_4h']);

  double get hourly6hRateFactor =>
      _requireDouble(const <String>['hourly.rate_factor_6h']);

  double get hourly8hRateFactor =>
      _requireDouble(const <String>['hourly.rate_factor_8h']);

  int get socL4SlaTargetMinutes =>
      _requireInt(const <String>['soc.l4_sla_target_minutes']);

  int get chauffeurMaxContinuousDrivingMinutes =>
      _requireInt(const <String>['transport.driver_max_continuous_minutes']);

  int get chauffeurMaxDailyDrivingMinutes =>
      _requireInt(const <String>['transport.driver_max_daily_minutes']);

  int get trustMlMinLabeledTrips =>
      _requireInt(const <String>['trust.ml_min_labeled_trips']);

  double get b2bVatRate => _requireDouble(const <String>['b2b.vat_rate']);

  double _requireDouble(List<String> keys) => dto.readDouble(keys) ?? 0;

  int _requireInt(List<String> keys) => dto.readInt(keys) ?? 0;

  SystemConfigState copyWith({
    PublicSystemConfigResponseDto? dto,
    SystemConfigSource? source,
    Duration? serverTimeOffset,
    bool? isRefreshing,
  }) {
    return SystemConfigState(
      dto: dto ?? this.dto,
      source: source ?? this.source,
      serverTimeOffset: serverTimeOffset ?? this.serverTimeOffset,
      isRefreshing: isRefreshing ?? this.isRefreshing,
    );
  }
}

/// Bộ tải cấu hình hệ thống động từ Backend kèm fixture JSON định dạng hệt
/// response `GET /v1/system-configs` cho chế độ xem trước offline.
final class SystemConfigRepository {
  const SystemConfigRepository(this._apiClient);

  final DrivoApiClient _apiClient;

  /// Payload JSON định dạng đúng hợp đồng `PublicSystemConfigResponse` (OpenAPI v1.0)
  /// đồng bộ 100% khóa `DEFAULT_SYSTEM_CONFIGS` của Backend, chỉ dùng khi offline.
  static const String _offlineSandboxResponseJson = '''
{
  "version": "sandbox-preview-v1",
  "updatedAt": "2026-12-13T00:00:00.000Z",
  "configs": {
    "tax.self_drive.vat_rate": 0.05,
    "tax.self_drive.pit_rate": 0.05,
    "pricing.commission.renter_rate": 0.06,
    "pricing.commission.owner_rate": 0.06,
    "pricing.insurance.daily_rate_vnd": 90000,
    "pricing.insurance.deductible_vnd": 2000000,
    "pricing.standard_trip_days": 3,
    "pricing.booking_deposit_ratio": 0.30,
    "pricing.deposit.standard_vnd": 15000000,
    "pricing.deposit.luxury_vnd": 30000000,
    "pricing.short_notice_full_payment_hours": 24,
    "pricing.final_payment_reminder_hours": 26,
    "pricing.final_payment_deadline_hours": 12,
    "reserve.new_owner_rate": 0.10,
    "reserve.new_owner_hold_days": 30,
    "reserve.trusted_owner_rate": 0.03,
    "reserve.cap_vnd": 10000000,
    "cancellation.grace_period_minutes": 60,
    "cancellation.grace_min_lead_hours_regular": 24,
    "cancellation.grace_min_lead_hours_holiday": 72,
    "cancellation.grace_max_per_month": 2,
    "cancellation.regular.gt_7d_deposit_forfeit_rate": 0.10,
    "cancellation.regular.lte_7d_deposit_forfeit_rate": 0.40,
    "cancellation.regular.lt_24h_deposit_forfeit_rate": 1.0,
    "cancellation.holiday.gt_14d_deposit_forfeit_rate": 0.30,
    "cancellation.holiday.lte_14d_deposit_forfeit_rate": 0.70,
    "cancellation.holiday.lt_72h_deposit_forfeit_rate": 1.0,
    "cancellation.owner_cancel_deposit_penalty_rate": 1.0,
    "cancellation.owner_cancel_penalty_cap_vnd": 5000000,
    "surcharge.late_grace_minutes": 30,
    "surcharge.late_full_day_threshold_hours": 5,
    "surcharge.late_hourly_cap_vnd": 150000,
    "surcharge.km_limit_per_day_default": 350,
    "surcharge.over_km_rate_cap_vnd": 5000,
    "surcharge.cleaning_fee_cap_vnd": 500000,
    "surcharge.fuel_unit_price_vnd": 25000,
    "eligibility.standard.min_age_years": 21,
    "eligibility.standard.min_tenure_months": 12,
    "eligibility.luxury.min_age_years": 25,
    "eligibility.luxury.min_tenure_months": 24,
    "ttl.booking_hold_minutes": 15,
    "ttl.price_quote_minutes": 15,
    "ttl.owner_approval_minutes": 15,
    "ttl.booking_buffer_minutes": 120,
    "ttl.settlement_window_hours": 24,
    "ttl.review_window_days": 7,
    "ttl.bank_change_payout_lock_hours": 72,
    "calendar.instant_book_min_health_score": 85,
    "handover.min_required_points": 16,
    "location.p2p_blur_radius_meters": 500,
    "ekyc.poc_first_attempt_target_rate": 0.85,
    "ev.soc_tolerance_percent": 3,
    "ev.kwh_unit_price_vnd": 3858,
    "fines.deposit_hold_amount_vnd": 2000000,
    "fines.deposit_hold_days": 30,
    "preauth.min_vnd": 3000000,
    "preauth.max_vnd": 10000000,
    "preauth.max_hold_days": 7,
    "preauth.expiry_warning_hours": 24,
    "trust.min_operating_days_for_live": 90,
    "trust.tier_s_vehicle_cap_vnd": 3000000000,
    "trust.tier_a_vehicle_cap_vnd": 2000000000,
    "trust.tier_b_vehicle_cap_vnd": 1200000000,
    "trust.tier_c_vehicle_cap_vnd": 700000000,
    "trust.tier_s_deposit_factor": 0.30,
    "trust.tier_a_deposit_factor": 0.60,
    "trust.tier_b_deposit_factor": 0.85,
    "trust.tier_c_deposit_factor": 1.00,
    "offer.min_rental_days": 4,
    "micro_claim.max_amount_vnd": 2000000,
    "micro_claim.garage_invoice_hold_hours": 72,
    "rtb.max_multi_car_count": 3,
    "fine_support.warning_loss_ratio": 0.70,
    "fine_support.circuit_breaker_loss_ratio": 0.80,
    "fine_support.max_service_cap_vnd": 1500000,
    "growth.referral_unlock_days_after_complete": 7,
    "growth.repeat_renter_fee_discount_rate": 0.015,
    "growth.same_owner_repeat_discount_rate": 0.025,
    "pricing.monthly_discount_rate": 0.18,
    "pricing.package_12h_rate_factor": 0.68,
    "gps.p2p_coarse_refresh_minutes": 15,
    "keybox.pin_ttl_minutes": 15,
    "keyless.tier2.geofence_radius_meters": 500,
    "keyless.tier2.tech_sla_minutes": 5,
    "keyless.tier2.unlock_sla_target_rate": 0.995,
    "keyless.tier2.low_battery_alert_volts": 11.8,
    "hourly.turnaround_buffer_minutes": 60,
    "hourly.rate_factor_4h": 0.45,
    "hourly.rate_factor_6h": 0.58,
    "hourly.rate_factor_8h": 0.70,
    "soc.l4_sla_target_minutes": 10,
    "transport.driver_max_continuous_minutes": 240,
    "transport.driver_max_daily_minutes": 600,
    "trust.ml_min_labeled_trips": 10000,
    "b2b.vat_rate": 0.08
  }
}
''';

  static PublicSystemConfigResponseDto parseOfflineSandboxPreview() {
    final decoded = jsonDecode(_offlineSandboxResponseJson);
    if (decoded is Map<String, Object?>) {
      return PublicSystemConfigResponseDto.fromJson(decoded);
    }
    return PublicSystemConfigResponseDto(
      version: 'sandbox-empty',
      updatedAt: DateTime.now().toUtc(),
      configs: const <String, Object?>{},
    );
  }

  Future<SystemConfigState> fetchLatest() async {
    final localBefore = DateTime.now().toUtc();
    final configResult = await _apiClient.getSystemConfigs();
    final healthResult = await _apiClient.getHealth();
    final localAfter = DateTime.now().toUtc();

    final midpoint = localBefore.add(
      Duration(
        milliseconds: localAfter.difference(localBefore).inMilliseconds ~/ 2,
      ),
    );

    final offset = healthResult.when(
      success: (health) => health.serverTimestamp.difference(midpoint),
      failure: (_) => Duration.zero,
    );

    return configResult.when(
      success: (dto) => SystemConfigState(
        dto: dto,
        source: SystemConfigSource.liveBackend,
        serverTimeOffset: offset,
      ),
      failure: (_) => SystemConfigState(
        dto: parseOfflineSandboxPreview(),
        source: SystemConfigSource.offlineSandboxPreview,
        serverTimeOffset: offset,
      ),
    );
  }
}

final class SystemConfigController extends Notifier<SystemConfigState> {
  @override
  SystemConfigState build() {
    return SystemConfigState(
      dto: SystemConfigRepository.parseOfflineSandboxPreview(),
      source: SystemConfigSource.offlineSandboxPreview,
      serverTimeOffset: Duration.zero,
    );
  }

  Future<void> refreshFromBackend() async {
    state = state.copyWith(isRefreshing: true);
    final repo = SystemConfigRepository(ref.read(drivoApiClientProvider));
    final latest = await repo.fetchLatest();
    state = latest.copyWith(isRefreshing: false);
  }

  void applyRemoteDto(
    PublicSystemConfigResponseDto dto, {
    SystemConfigSource source = SystemConfigSource.liveBackend,
    Duration? serverTimeOffset,
  }) {
    state = state.copyWith(
      dto: dto,
      source: source,
      serverTimeOffset: serverTimeOffset,
      isRefreshing: false,
    );
  }
}

final systemConfigProvider =
    NotifierProvider<SystemConfigController, SystemConfigState>(
      SystemConfigController.new,
    );
