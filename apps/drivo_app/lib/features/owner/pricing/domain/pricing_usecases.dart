import 'package:drivo_core/drivo_core.dart';

import '../../fleet/domain/fleet_role.dart';
import 'pricing_entities.dart';

/// Kiểm tra hợp lệ bảng giá preset (ngày thường, cuối tuần, Lễ Tết trong trần `SystemConfig`).
final class ValidatePresetPricingUseCase {
  const ValidatePresetPricingUseCase({
    this.permissionPolicy = const FleetPermissionPolicy(),
  });

  final FleetPermissionPolicy permissionPolicy;

  Result<void> call({
    required VehiclePresetPricing pricing,
    required PricingPolicyConfig policy,
    required FleetMemberRole actorRole,
  }) {
    final auth = permissionPolicy.assertAuthorized(
      actorRole,
      OwnerModuleCapability.managePricing,
      customMessage: 'Nhân viên giao nhận (FLEET_STAFF) không có quyền xem hoặc chỉnh sửa bảng giá thuê xe.',
    );
    if (auth.isFailure) {
      return auth;
    }

    if (pricing.weekdayRate.amount < policy.minDailyRate.amount ||
        pricing.weekdayRate.amount > policy.maxDailyRate.amount) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'WEEKDAY_RATE_OUT_OF_RANGE',
          message:
              'Giá ngày thường phải nằm trong khoảng ${policy.minDailyRate.format()} – ${policy.maxDailyRate.format()}/ngày.',
        ),
      );
    }

    if (pricing.weekendRate.amount < pricing.weekdayRate.amount) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'WEEKEND_RATE_BELOW_WEEKDAY',
          message: 'Mức thuê Thứ 7 – Chủ nhật không được thấp hơn ngày thường.',
        ),
      );
    }

    final weekendCeiling = policy.maxWeekendRateFor(pricing.weekdayRate);
    if (pricing.weekendRate.amount > weekendCeiling.amount) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'WEEKEND_CEILING_EXCEEDED',
          message:
              'Mức thuê Thứ 7 – Chủ nhật vượt trần sàn cho phép (${weekendCeiling.format()}/ngày).',
        ),
      );
    }

    if (pricing.holidayRate.amount < pricing.weekdayRate.amount) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'HOLIDAY_RATE_BELOW_WEEKDAY',
          message: 'Giá Lễ Tết không được thấp hơn giá ngày thường.',
        ),
      );
    }

    final holidayCeiling = policy.maxHolidayRateFor(pricing.weekdayRate);
    if (pricing.holidayRate.amount > holidayCeiling.amount) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'HOLIDAY_CEILING_EXCEEDED',
          message:
              'Giá Lễ Tết vượt trần sàn quy định (${holidayCeiling.format()}/ngày theo SystemConfig).',
        ),
      );
    }

    return const Success<void>(null);
  }
}

/// Kiểm tra cài đặt phụ phí xe nằm đúng trong khung trần công bố trước của BR-03.
final class ValidateSurchargeSettingsUseCase {
  const ValidateSurchargeSettingsUseCase({
    this.permissionPolicy = const FleetPermissionPolicy(),
  });

  final FleetPermissionPolicy permissionPolicy;

  Result<void> call({
    required VehicleSurchargeSettings settings,
    required PricingPolicyConfig policy,
    required FleetMemberRole actorRole,
  }) {
    final auth = permissionPolicy.assertAuthorized(
      actorRole,
      OwnerModuleCapability.managePricing,
      customMessage: 'Nhân viên giao nhận (FLEET_STAFF) không có quyền chỉnh sửa bảng phụ phí.',
    );
    if (auth.isFailure) {
      return auth;
    }

    if (settings.dailyKmLimit < policy.kmLimitMinPerDay ||
        settings.dailyKmLimit > policy.kmLimitMaxPerDay) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'KM_LIMIT_OUT_OF_RANGE',
          message:
              'Định mức km/ngày phải từ ${policy.kmLimitMinPerDay} đến ${policy.kmLimitMaxPerDay} km/ngày.',
        ),
      );
    }

    if (settings.overKmRate.isNegative ||
        settings.overKmRate.amount > policy.overKmRateCap.amount) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'OVER_KM_CAP_EXCEEDED',
          message:
              'Phí vượt km tối đa ${policy.overKmRateCap.format()}/km theo trần BR-03.',
        ),
      );
    }

    if (settings.lateHourlyRate.isNegative ||
        settings.lateHourlyRate.amount > policy.lateHourlyRateCap.amount) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'LATE_HOURLY_CAP_EXCEEDED',
          message:
              'Phí trả trễ theo giờ tối đa ${policy.lateHourlyRateCap.format()}/giờ (trễ > ${policy.lateFullDayThresholdHours}h tính 1 ngày).',
        ),
      );
    }

    if (settings.cleaningFee.isNegative ||
        settings.cleaningFee.amount > policy.cleaningFeeCap.amount) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'CLEANING_CAP_EXCEEDED',
          message:
              'Phụ phí vệ sinh/mùi tối đa ${policy.cleaningFeeCap.format()} (bắt buộc kèm ảnh chứng minh).',
        ),
      );
    }

    if (settings.deliveryFeePerKm.isNegative ||
        settings.deliveryFeePerKm.amount > policy.maxDeliveryFeePerKm.amount) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'DELIVERY_FEE_CAP_EXCEEDED',
          message:
              'Phí giao xe mỗi km không được vượt ${policy.maxDeliveryFeePerKm.format()}/km.',
        ),
      );
    }

    return const Success<void>(null);
  }
}

/// Đánh giá & kẹp chặt Gợi ý giá động V2.0 (WS 5) trong khung `[min_floor, max_ceiling]` do chủ xe khóa
/// và nằm trong trần `SystemConfig`. Khóa nghiêm ngặt quyền `FLEET_STAFF`.
final class EvaluateDynamicPricingSuggestionUseCase {
  const EvaluateDynamicPricingSuggestionUseCase({
    this.permissionPolicy = const FleetPermissionPolicy(),
  });

  final FleetPermissionPolicy permissionPolicy;

  Result<DynamicPricingSuggestion> call({
    required DynamicPricingSuggestion suggestion,
    required PricingPolicyConfig policy,
    required FleetMemberRole actorRole,
  }) {
    final auth = permissionPolicy.assertAuthorized(
      actorRole,
      OwnerModuleCapability.managePricing,
      customMessage: 'Nhân viên giao nhận (FLEET_STAFF) không có quyền áp dụng hoặc cấu hình Gợi ý giá động.',
    );
    if (auth.isFailure) {
      return FailureResult<DynamicPricingSuggestion>(
        (auth as FailureResult<void>).error,
      );
    }

    final bounds = suggestion.bounds;
    if (bounds.minFloorRate.amount < policy.minDailyRate.amount) {
      return FailureResult<DynamicPricingSuggestion>(
        ValidationFailure(
          code: 'DYNAMIC_FLOOR_BELOW_PLATFORM_MIN',
          message:
              'Giá sàn tự động (${bounds.minFloorRate.format()}) không được thấp hơn sàn hệ thống (${policy.minDailyRate.format()}).',
        ),
      );
    }

    if (bounds.maxCeilingRate.amount > policy.maxDailyRate.amount) {
      return FailureResult<DynamicPricingSuggestion>(
        ValidationFailure(
          code: 'DYNAMIC_CEILING_ABOVE_PLATFORM_MAX',
          message:
              'Giá trần tự động (${bounds.maxCeilingRate.format()}) không được vượt trần hệ thống (${policy.maxDailyRate.format()}).',
        ),
      );
    }

    if (bounds.minFloorRate.amount > bounds.maxCeilingRate.amount) {
      return const FailureResult<DynamicPricingSuggestion>(
        ValidationFailure(
          code: 'DYNAMIC_BOUNDS_INVERTED',
          message:
              'Giá sàn (min_floor) không được lớn hơn giá trần (max_ceiling).',
        ),
      );
    }

    if (suggestion.demandMultiplier <= 0) {
      return const FailureResult<DynamicPricingSuggestion>(
        ValidationFailure(
          code: 'DYNAMIC_MULTIPLIER_INVALID',
          message: 'Hệ số nhu cầu thị trường phải lớn hơn 0.',
        ),
      );
    }

    final rawAmount =
        (suggestion.baseWeekdayRate.amount * suggestion.demandMultiplier)
            .round();
    final clampedAmount = rawAmount.clamp(
      bounds.minFloorRate.amount,
      bounds.maxCeilingRate.amount,
    );

    return Success<DynamicPricingSuggestion>(
      suggestion.copyWith(
        rawSuggestedDailyRate: Money.vnd(rawAmount),
        clampedSuggestedDailyRate: Money.vnd(clampedAmount),
      ),
    );
  }
}
