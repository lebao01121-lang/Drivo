import 'package:drivo_core/drivo_core.dart';

/// Tham số trần giá preset & phụ phí BR-03 đọc động từ `SystemConfig`.
final class PricingPolicyConfig {
  const PricingPolicyConfig({
    required this.minDailyRate,
    required this.maxDailyRate,
    required this.weekendMaxMultiplier,
    required this.holidayMaxMultiplier,
    required this.kmLimitMinPerDay,
    required this.kmLimitMaxPerDay,
    required this.overKmRateCap,
    required this.lateHourlyRateCap,
    required this.cleaningFeeCap,
    required this.lateGraceMinutes,
    required this.lateFullDayThresholdHours,
    required this.maxDeliveryFeePerKm,
  });

  final Money minDailyRate;
  final Money maxDailyRate;

  /// Hệ số trần mức thuê Thứ 7 – Chủ nhật so với ngày thường (từ `SystemConfig`).
  final double weekendMaxMultiplier;

  /// Hệ số trần giá Lễ Tết so với giá ngày thường (từ `SystemConfig`, chống thổi giá).
  final double holidayMaxMultiplier;

  final int kmLimitMinPerDay;
  final int kmLimitMaxPerDay;
  final Money overKmRateCap;
  final Money lateHourlyRateCap;
  final Money cleaningFeeCap;
  final int lateGraceMinutes;
  final int lateFullDayThresholdHours;
  final Money maxDeliveryFeePerKm;

  Money maxWeekendRateFor(Money weekdayRate) =>
      Money.vnd((weekdayRate.amount * weekendMaxMultiplier).round());

  Money maxHolidayRateFor(Money weekdayRate) =>
      Money.vnd((weekdayRate.amount * holidayMaxMultiplier).round());
}

/// Bảng giá preset (ngày thường, cuối tuần, Lễ Tết) của một xe — khóa giá sau khi đơn đã đặt.
final class VehiclePresetPricing {
  const VehiclePresetPricing({
    required this.vehicleId,
    required this.vehicleTitle,
    required this.licensePlate,
    required this.weekdayRate,
    required this.weekendRate,
    required this.holidayRate,
    required this.lockedActiveBookingsCount,
    required this.updatedAtUtc,
    this.lockedBookingIds = const <String>[],
  });

  final String vehicleId;
  final String vehicleTitle;
  final String licensePlate;
  final Money weekdayRate;
  final Money weekendRate;
  final Money holidayRate;
  final int lockedActiveBookingsCount;
  final List<String> lockedBookingIds;
  final DateTime updatedAtUtc;

  bool get hasLockedBookings => lockedActiveBookingsCount > 0;

  VehiclePresetPricing copyWith({
    Money? weekdayRate,
    Money? weekendRate,
    Money? holidayRate,
    int? lockedActiveBookingsCount,
    List<String>? lockedBookingIds,
    DateTime? updatedAtUtc,
  }) {
    return VehiclePresetPricing(
      vehicleId: vehicleId,
      vehicleTitle: vehicleTitle,
      licensePlate: licensePlate,
      weekdayRate: weekdayRate ?? this.weekdayRate,
      weekendRate: weekendRate ?? this.weekendRate,
      holidayRate: holidayRate ?? this.holidayRate,
      lockedActiveBookingsCount:
          lockedActiveBookingsCount ?? this.lockedActiveBookingsCount,
      lockedBookingIds: lockedBookingIds ?? this.lockedBookingIds,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }
}

/// Cài đặt phụ phí của xe nằm trong khung trần công bố trước của sàn (BR-03).
final class VehicleSurchargeSettings {
  const VehicleSurchargeSettings({
    required this.vehicleId,
    required this.dailyKmLimit,
    required this.overKmRate,
    required this.lateHourlyRate,
    required this.cleaningFee,
    required this.deliveryFeePerKm,
  });

  final String vehicleId;
  final int dailyKmLimit;
  final Money overKmRate;
  final Money lateHourlyRate;
  final Money cleaningFee;
  final Money deliveryFeePerKm;

  VehicleSurchargeSettings copyWith({
    int? dailyKmLimit,
    Money? overKmRate,
    Money? lateHourlyRate,
    Money? cleaningFee,
    Money? deliveryFeePerKm,
  }) {
    return VehicleSurchargeSettings(
      vehicleId: vehicleId,
      dailyKmLimit: dailyKmLimit ?? this.dailyKmLimit,
      overKmRate: overKmRate ?? this.overKmRate,
      lateHourlyRate: lateHourlyRate ?? this.lateHourlyRate,
      cleaningFee: cleaningFee ?? this.cleaningFee,
      deliveryFeePerKm: deliveryFeePerKm ?? this.deliveryFeePerKm,
    );
  }
}

/// Gói cấu hình giá & phụ phí đầy đủ cho một phương tiện.
final class VehiclePricingProfile {
  const VehiclePricingProfile({required this.preset, required this.surcharges});

  final VehiclePresetPricing preset;
  final VehicleSurchargeSettings surcharges;

  VehiclePricingProfile copyWith({
    VehiclePresetPricing? preset,
    VehicleSurchargeSettings? surcharges,
  }) {
    return VehiclePricingProfile(
      preset: preset ?? this.preset,
      surcharges: surcharges ?? this.surcharges,
    );
  }
}

/// Khung giới hạn sàn–trần do Chủ xe tự khóa cho Gợi ý giá động V2.0 (WS 5).
final class DynamicPricingBounds {
  const DynamicPricingBounds({
    required this.minFloorRate,
    required this.maxCeilingRate,
    this.autoAdjustEnabled = false,
  });

  final Money minFloorRate;
  final Money maxCeilingRate;
  final bool autoAdjustEnabled;

  DynamicPricingBounds copyWith({
    Money? minFloorRate,
    Money? maxCeilingRate,
    bool? autoAdjustEnabled,
  }) {
    return DynamicPricingBounds(
      minFloorRate: minFloorRate ?? this.minFloorRate,
      maxCeilingRate: maxCeilingRate ?? this.maxCeilingRate,
      autoAdjustEnabled: autoAdjustEnabled ?? this.autoAdjustEnabled,
    );
  }
}

/// Gợi ý giá động tối ưu doanh thu V2.0 (WS 5 — theo thành phố/khu vực/lễ/tỷ lệ lấp đầy).
///
/// Giá gợi ý luôn được kẹp chặt trong khung `[minFloorRate, maxCeilingRate]` do chủ xe khóa
/// và bảo lưu bất biến giá đã chốt của các đơn đang tồn tại.
final class DynamicPricingSuggestion {
  const DynamicPricingSuggestion({
    required this.vehicleId,
    required this.cityCode,
    required this.zoneLabel,
    required this.holidayLabel,
    required this.marketOccupancyPercent,
    required this.demandMultiplier,
    required this.baseWeekdayRate,
    required this.rawSuggestedDailyRate,
    required this.clampedSuggestedDailyRate,
    required this.projectedBookingUpliftPercent,
    required this.bounds,
    required this.lockedActiveBookingsCount,
    required this.generatedAtUtc,
    this.applied = false,
  });

  final String vehicleId;
  final String cityCode;
  final String zoneLabel;
  final String holidayLabel;
  final double marketOccupancyPercent;
  final double demandMultiplier;
  final Money baseWeekdayRate;
  final Money rawSuggestedDailyRate;
  final Money clampedSuggestedDailyRate;
  final double projectedBookingUpliftPercent;
  final DynamicPricingBounds bounds;
  final int lockedActiveBookingsCount;
  final DateTime generatedAtUtc;
  final bool applied;

  bool get wasClampedToBounds =>
      rawSuggestedDailyRate.amount != clampedSuggestedDailyRate.amount;

  bool get hasLockedBookings => lockedActiveBookingsCount > 0;

  DynamicPricingSuggestion copyWith({
    Money? baseWeekdayRate,
    Money? rawSuggestedDailyRate,
    Money? clampedSuggestedDailyRate,
    DynamicPricingBounds? bounds,
    bool? applied,
    DateTime? generatedAtUtc,
  }) {
    return DynamicPricingSuggestion(
      vehicleId: vehicleId,
      cityCode: cityCode,
      zoneLabel: zoneLabel,
      holidayLabel: holidayLabel,
      marketOccupancyPercent: marketOccupancyPercent,
      demandMultiplier: demandMultiplier,
      baseWeekdayRate: baseWeekdayRate ?? this.baseWeekdayRate,
      rawSuggestedDailyRate:
          rawSuggestedDailyRate ?? this.rawSuggestedDailyRate,
      clampedSuggestedDailyRate:
          clampedSuggestedDailyRate ?? this.clampedSuggestedDailyRate,
      projectedBookingUpliftPercent: projectedBookingUpliftPercent,
      bounds: bounds ?? this.bounds,
      lockedActiveBookingsCount: lockedActiveBookingsCount,
      generatedAtUtc: generatedAtUtc ?? this.generatedAtUtc,
      applied: applied ?? this.applied,
    );
  }
}
