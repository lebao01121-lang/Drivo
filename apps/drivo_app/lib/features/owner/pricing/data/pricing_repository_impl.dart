import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../../../core/network/api_client_provider.dart';
import '../domain/pricing_entities.dart';
import '../domain/pricing_repository.dart';

/// Đọc trần giá preset & phụ phí BR-03 động từ `SystemConfig`.
final class PricingPolicyMapper {
  const PricingPolicyMapper();

  static const String _sandboxFallbackJson = '''
{
  "version": "owner-pricing-fallback-v1",
  "updatedAt": "2026-12-13T00:00:00.000Z",
  "configs": {
    "pricing.min_daily_rate_vnd": 400000,
    "pricing.max_daily_rate_vnd": 10000000,
    "pricing.weekend_surge_max_multiplier": 1.30,
    "pricing.holiday_surge_max_multiplier": 1.80,
    "surcharge.km_limit_min_per_day": 300,
    "surcharge.km_limit_max_per_day": 500,
    "delivery.fee_per_km_cap_vnd": 20000
  }
}
''';

  static final PublicSystemConfigResponseDto _fallbackDto =
      PublicSystemConfigResponseDto.fromJson(
        jsonDecode(_sandboxFallbackJson) as Map<String, Object?>,
      );

  PricingPolicyConfig fromSystemConfig(SystemConfigState state) {
    final dto = state.dto;
    int readInt(List<String> keys) =>
        dto.readInt(keys) ?? _fallbackDto.readInt(keys) ?? 0;
    double readDouble(List<String> keys) =>
        dto.readDouble(keys) ?? _fallbackDto.readDouble(keys) ?? 0;

    return PricingPolicyConfig(
      minDailyRate: Money.vnd(
        readInt(const <String>['pricing.min_daily_rate_vnd']),
      ),
      maxDailyRate: Money.vnd(
        readInt(const <String>['pricing.max_daily_rate_vnd']),
      ),
      weekendMaxMultiplier: readDouble(const <String>[
        'pricing.weekend_surge_max_multiplier',
      ]),
      holidayMaxMultiplier: readDouble(const <String>[
        'pricing.holiday_surge_cap_multiplier',
        'pricing.holiday_surge_max_multiplier',
      ]),
      kmLimitMinPerDay: readInt(const <String>[
        'surcharge.km_limit_min_per_day',
      ]),
      kmLimitMaxPerDay: readInt(const <String>[
        'surcharge.km_limit_max_per_day',
      ]),
      overKmRateCap: Money.vnd(state.overKmRateCapVnd),
      lateHourlyRateCap: Money.vnd(state.lateHourlyCapVnd),
      cleaningFeeCap: Money.vnd(state.cleaningFeeCapVnd),
      lateGraceMinutes: state.lateGraceMinutes,
      lateFullDayThresholdHours: state.lateFullDayThresholdHours,
      maxDeliveryFeePerKm: Money.vnd(
        readInt(const <String>['delivery.fee_per_km_cap_vnd']),
      ),
    );
  }
}

/// Repository lưu bảng giá preset & cài đặt phụ phí BR-03 (`PUT /v1/vehicles/{id}/pricing-presets`).
final class OwnerPricingRepositoryImpl implements OwnerPricingRepository {
  OwnerPricingRepositoryImpl({
    required this.apiClient,
    required this.policyReader,
    required this.isBackendLive,
  }) {
    _seedInitialProfiles();
  }

  final DrivoApiClient apiClient;
  final PricingPolicyConfig Function() policyReader;
  final bool Function() isBackendLive;
  final List<VehiclePricingProfile> _profiles = <VehiclePricingProfile>[];
  final List<DynamicPricingSuggestion> _dynamicSuggestions =
      <DynamicPricingSuggestion>[];

  void _seedInitialProfiles() {
    final now = DateTime.now().toUtc();
    final policy = policyReader();
    _profiles.addAll(<VehiclePricingProfile>[
      VehiclePricingProfile(
        preset: VehiclePresetPricing(
          vehicleId: 'veh-hcm-001',
          vehicleTitle: 'VinFast VF 8 Plus 2025',
          licensePlate: '51K-882.19',
          weekdayRate: const Money.vnd(1350000),
          weekendRate: const Money.vnd(1550000),
          holidayRate: const Money.vnd(2100000),
          lockedActiveBookingsCount: 2,
          lockedBookingIds: const <String>['BK-8821', 'BK-8840'],
          updatedAtUtc: now.subtract(const Duration(days: 3)),
        ),
        surcharges: VehicleSurchargeSettings(
          vehicleId: 'veh-hcm-001',
          dailyKmLimit: policy.kmLimitMinPerDay + 50,
          overKmRate: policy.overKmRateCap,
          lateHourlyRate: Money.vnd(
            (policy.lateHourlyRateCap.amount * 0.8).round(),
          ),
          cleaningFee: Money.vnd((policy.cleaningFeeCap.amount * 0.6).round()),
          deliveryFeePerKm: Money.vnd(
            (policy.maxDeliveryFeePerKm.amount * 0.75).round(),
          ),
        ),
      ),
      VehiclePricingProfile(
        preset: VehiclePresetPricing(
          vehicleId: 'veh-hcm-002',
          vehicleTitle: 'Mitsubishi Xpander Cross 2024',
          licensePlate: '51H-456.78',
          weekdayRate: const Money.vnd(950000),
          weekendRate: const Money.vnd(1100000),
          holidayRate: const Money.vnd(1500000),
          lockedActiveBookingsCount: 1,
          lockedBookingIds: const <String>['BK-8855'],
          updatedAtUtc: now.subtract(const Duration(days: 5)),
        ),
        surcharges: VehicleSurchargeSettings(
          vehicleId: 'veh-hcm-002',
          dailyKmLimit: policy.kmLimitMinPerDay + 100,
          overKmRate: Money.vnd((policy.overKmRateCap.amount * 0.8).round()),
          lateHourlyRate: Money.vnd(
            (policy.lateHourlyRateCap.amount * 0.7).round(),
          ),
          cleaningFee: Money.vnd((policy.cleaningFeeCap.amount * 0.5).round()),
          deliveryFeePerKm: Money.vnd(
            (policy.maxDeliveryFeePerKm.amount * 0.6).round(),
          ),
        ),
      ),
    ]);

    _dynamicSuggestions.addAll(<DynamicPricingSuggestion>[
      DynamicPricingSuggestion(
        vehicleId: 'veh-hcm-001',
        cityCode: 'SGN',
        zoneLabel: 'TP.HCM · Quận 1 & Sân bay TSN',
        holidayLabel: 'Cuối tuần cao điểm mùa lễ hội',
        marketOccupancyPercent: 84.0,
        demandMultiplier: 1.18,
        baseWeekdayRate: const Money.vnd(1350000),
        rawSuggestedDailyRate: const Money.vnd(1593000),
        clampedSuggestedDailyRate: const Money.vnd(1550000),
        projectedBookingUpliftPercent: 21.5,
        bounds: const DynamicPricingBounds(
          minFloorRate: Money.vnd(1150000),
          maxCeilingRate: Money.vnd(1550000),
        ),
        lockedActiveBookingsCount: 2,
        generatedAtUtc: now,
      ),
      DynamicPricingSuggestion(
        vehicleId: 'veh-hcm-002',
        cityCode: 'SGN',
        zoneLabel: 'TP.HCM · TP. Thủ Đức',
        holidayLabel: 'Ngày thường cầu ổn định',
        marketOccupancyPercent: 72.0,
        demandMultiplier: 1.10,
        baseWeekdayRate: const Money.vnd(950000),
        rawSuggestedDailyRate: const Money.vnd(1045000),
        clampedSuggestedDailyRate: const Money.vnd(1045000),
        projectedBookingUpliftPercent: 16.0,
        bounds: const DynamicPricingBounds(
          minFloorRate: Money.vnd(850000),
          maxCeilingRate: Money.vnd(1250000),
        ),
        lockedActiveBookingsCount: 1,
        generatedAtUtc: now,
      ),
    ]);
  }

  @override
  Future<Result<List<VehiclePricingProfile>>> fetchAllVehiclePricing() async {
    return Success<List<VehiclePricingProfile>>(
      List<VehiclePricingProfile>.unmodifiable(_profiles),
    );
  }

  @override
  Future<Result<VehiclePresetPricing>> savePresetPricing(
    VehiclePresetPricing pricing, {
    required String idempotencyKey,
  }) async {
    if (isBackendLive()) {
      try {
        await apiClient.dio.put<Object?>(
          '/vehicles/${pricing.vehicleId}/pricing-presets',
          data: <String, Object?>{
            'weekdayRateVnd': pricing.weekdayRate.amount,
            'weekendRateVnd': pricing.weekendRate.amount,
            'holidayRateVnd': pricing.holidayRate.amount,
          },
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
      } on DioException {
        // Fallback DEV ngoại tuyến.
      }
    }

    final saved = pricing.copyWith(updatedAtUtc: DateTime.now().toUtc());
    final idx = _profiles.indexWhere(
      (profile) => profile.preset.vehicleId == pricing.vehicleId,
    );
    if (idx >= 0) {
      _profiles[idx] = _profiles[idx].copyWith(preset: saved);
    }
    return Success<VehiclePresetPricing>(saved);
  }

  @override
  Future<Result<VehicleSurchargeSettings>> saveSurchargeSettings(
    VehicleSurchargeSettings settings, {
    required String idempotencyKey,
  }) async {
    if (isBackendLive()) {
      try {
        await apiClient.dio.put<Object?>(
          '/vehicles/${settings.vehicleId}/pricing-presets',
          data: <String, Object?>{
            'dailyKmLimit': settings.dailyKmLimit,
            'overKmRateVnd': settings.overKmRate.amount,
            'lateHourlyRateVnd': settings.lateHourlyRate.amount,
            'cleaningFeeVnd': settings.cleaningFee.amount,
            'deliveryFeePerKmVnd': settings.deliveryFeePerKm.amount,
          },
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
      } on DioException {
        // Fallback DEV ngoại tuyến.
      }
    }

    final idx = _profiles.indexWhere(
      (profile) => profile.preset.vehicleId == settings.vehicleId,
    );
    if (idx >= 0) {
      _profiles[idx] = _profiles[idx].copyWith(surcharges: settings);
    }
    return Success<VehicleSurchargeSettings>(settings);
  }

  @override
  Future<Result<List<DynamicPricingSuggestion>>>
  fetchDynamicPricingSuggestions() async {
    if (isBackendLive() && _profiles.isNotEmpty) {
      try {
        await apiClient.dio.get<Object?>(
          '/pricing/dynamic-suggestions/${_profiles.first.preset.vehicleId}',
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }
    return Success<List<DynamicPricingSuggestion>>(
      List<DynamicPricingSuggestion>.unmodifiable(_dynamicSuggestions),
    );
  }

  @override
  Future<Result<DynamicPricingSuggestion>> applyDynamicPricingSuggestion({
    required DynamicPricingSuggestion suggestion,
    required String idempotencyKey,
  }) async {
    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/pricing/dynamic-suggestions/${suggestion.vehicleId}/apply',
          data: <String, Object?>{
            'clampedSuggestedDailyRateVnd':
                suggestion.clampedSuggestedDailyRate.amount,
            'minFloorRateVnd': suggestion.bounds.minFloorRate.amount,
            'maxCeilingRateVnd': suggestion.bounds.maxCeilingRate.amount,
            'autoAdjustEnabled': suggestion.bounds.autoAdjustEnabled,
          },
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final now = DateTime.now().toUtc();
    final updatedSuggestion = suggestion.copyWith(
      applied: true,
      generatedAtUtc: now,
    );
    final sIdx = _dynamicSuggestions.indexWhere(
      (s) => s.vehicleId == suggestion.vehicleId,
    );
    if (sIdx >= 0) {
      _dynamicSuggestions[sIdx] = updatedSuggestion;
    }

    final pIdx = _profiles.indexWhere(
      (p) => p.preset.vehicleId == suggestion.vehicleId,
    );
    if (pIdx >= 0) {
      final currentPreset = _profiles[pIdx].preset;
      final newWeekday = updatedSuggestion.clampedSuggestedDailyRate;
      final adjustedWeekend =
          currentPreset.weekendRate.amount < newWeekday.amount
          ? newWeekday
          : currentPreset.weekendRate;
      final adjustedHoliday =
          currentPreset.holidayRate.amount < newWeekday.amount
          ? newWeekday
          : currentPreset.holidayRate;
      _profiles[pIdx] = _profiles[pIdx].copyWith(
        preset: currentPreset.copyWith(
          weekdayRate: newWeekday,
          weekendRate: adjustedWeekend,
          holidayRate: adjustedHoliday,
          updatedAtUtc: now,
        ),
      );
    }

    return Success<DynamicPricingSuggestion>(updatedSuggestion);
  }

  @override
  Future<Result<DynamicPricingSuggestion>> updateDynamicPricingBounds({
    required String vehicleId,
    required DynamicPricingBounds bounds,
    required String idempotencyKey,
  }) async {
    final sIdx = _dynamicSuggestions.indexWhere(
      (s) => s.vehicleId == vehicleId,
    );
    if (sIdx < 0) {
      return const FailureResult<DynamicPricingSuggestion>(
        ValidationFailure(
          code: 'DYNAMIC_SUGGESTION_NOT_FOUND',
          message: 'Không tìm thấy cấu hình Gợi ý giá động cho xe này.',
        ),
      );
    }

    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/pricing/dynamic-suggestions/$vehicleId/apply',
          data: <String, Object?>{
            'minFloorRateVnd': bounds.minFloorRate.amount,
            'maxCeilingRateVnd': bounds.maxCeilingRate.amount,
            'autoAdjustEnabled': bounds.autoAdjustEnabled,
          },
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final current = _dynamicSuggestions[sIdx];
    final clampedAmount = current.rawSuggestedDailyRate.amount.clamp(
      bounds.minFloorRate.amount,
      bounds.maxCeilingRate.amount,
    );
    final updated = current.copyWith(
      bounds: bounds,
      clampedSuggestedDailyRate: Money.vnd(clampedAmount),
      generatedAtUtc: DateTime.now().toUtc(),
    );
    _dynamicSuggestions[sIdx] = updated;
    return Success<DynamicPricingSuggestion>(updated);
  }
}

final pricingPolicyMapperProvider = Provider<PricingPolicyMapper>(
  (ref) => const PricingPolicyMapper(),
);

final ownerPricingRepositoryProvider = Provider<OwnerPricingRepository>((ref) {
  final apiClient = ref.watch(drivoApiClientProvider);
  final mapper = ref.watch(pricingPolicyMapperProvider);
  return OwnerPricingRepositoryImpl(
    apiClient: apiClient,
    policyReader: () => mapper.fromSystemConfig(ref.read(systemConfigProvider)),
    isBackendLive: () =>
        ref.read(systemConfigProvider).source == SystemConfigSource.liveBackend,
  );
});
