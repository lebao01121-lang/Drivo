import { BadRequestException, ForbiddenException, Injectable } from '@nestjs/common';
import { CityCodeV2 } from '../../common/domain.enums';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from '../vehicles/vehicles.service';

const CITY_BASE_OCCUPANCY: Record<CityCodeV2, number> = {
  SGN: 0.82,
  HAN: 0.78,
  DAD: 0.86,
  CXR: 0.74,
  PQC: 0.89,
};

@Injectable()
export class DynamicPricingSuggestionService {
  constructor(
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly systemConfigService: SystemConfigService,
    private readonly vehiclesService: VehiclesService,
  ) {}

  getSuggestion(vehicleId: string, options?: { targetDate?: string; isHoliday?: boolean }) {
    const vehicle = this.vehiclesService.getVehicleById(vehicleId);
    if (!this.featureFlagsService.isDynamicPricingEnabledForCity(vehicle.cityCode)) {
      throw new ForbiddenException({
        code: 'DYNAMIC_PRICING_DISABLED_FOR_CITY',
        message: `Dynamic Pricing suggestion is disabled for city ${vehicle.cityCode}.`,
      });
    }

    const occupancyRate = CITY_BASE_OCCUPANCY[vehicle.cityCode] ?? 0.75;
    const holidayMult = this.systemConfigService.getNumber('dynamic_pricing.holiday_multiplier');
    const highOccMult = this.systemConfigService.getNumber(
      'dynamic_pricing.high_occupancy_multiplier',
    );
    const lowOccMult = this.systemConfigService.getNumber(
      'dynamic_pricing.low_occupancy_multiplier',
    );

    const target = options?.targetDate ? new Date(options.targetDate) : new Date();
    const dayOfWeek = target.getUTCDay();
    const isWeekend = dayOfWeek === 0 || dayOfWeek === 6;

    let demandMultiplier = 1.0;
    if (options?.isHoliday) {
      demandMultiplier = holidayMult;
    } else if (isWeekend || occupancyRate >= 0.8) {
      demandMultiplier = highOccMult;
    } else if (occupancyRate < 0.6) {
      demandMultiplier = lowOccMult;
    }

    const rawSuggested = Math.round(vehicle.dailyBaseRateVnd * demandMultiplier);
    const clampedSuggested = Math.min(
      vehicle.ownerMaxCeilingVnd,
      Math.max(vehicle.ownerMinFloorVnd, rawSuggested),
    );
    const clampedToOwnerBounds = clampedSuggested !== rawSuggested;

    return {
      vehicleId: vehicle.id,
      cityCode: vehicle.cityCode,
      currentDailyRateVnd: vehicle.dailyBaseRateVnd,
      suggestedDailyRateVnd: clampedSuggested,
      ownerMinFloorVnd: vehicle.ownerMinFloorVnd,
      ownerMaxCeilingVnd: vehicle.ownerMaxCeilingVnd,
      demandMultiplier,
      occupancyRate,
      clampedToOwnerBounds,
      frozenOnBooking: true as const,
      rationaleVi: `Nhu cầu khu vực ${vehicle.cityCode} (lấp đầy ${Math.round(occupancyRate * 100)}%, hệ số ${demandMultiplier}x). Giá gợi ý luôn khóa trong biên [${vehicle.ownerMinFloorVnd.toLocaleString('vi-VN')} - ${vehicle.ownerMaxCeilingVnd.toLocaleString('vi-VN')} VND] và đóng băng ngay khi đặt xe.`,
      rationaleEn: `${vehicle.cityCode} demand signal (${Math.round(occupancyRate * 100)}% occupancy, ${demandMultiplier}x multiplier). Clamped strictly within owner bounds [${vehicle.ownerMinFloorVnd} - ${vehicle.ownerMaxCeilingVnd} VND] and frozen upon booking.`,
    };
  }

  applySuggestion(
    vehicleId: string,
    actorUserId: string,
    input: {
      applySuggestedRateVnd: number;
      ownerMinFloorVnd?: number;
      ownerMaxCeilingVnd?: number;
      autoAdjustEnabled?: boolean;
    },
  ) {
    this.vehiclesService.assertFleetPermission(actorUserId, vehicleId, 'PRICING');
    const vehicle = this.vehiclesService.getVehicleById(vehicleId);

    const floorVnd =
      input.ownerMinFloorVnd !== undefined
        ? Math.round(input.ownerMinFloorVnd)
        : vehicle.ownerMinFloorVnd;
    const ceilingVnd =
      input.ownerMaxCeilingVnd !== undefined
        ? Math.round(input.ownerMaxCeilingVnd)
        : vehicle.ownerMaxCeilingVnd;
    if (floorVnd <= 0 || ceilingVnd < floorVnd) {
      throw new BadRequestException({
        code: 'INVALID_OWNER_PRICE_BOUNDS',
        message: 'ownerMaxCeilingVnd must be >= ownerMinFloorVnd > 0.',
      });
    }

    const rateVnd = Math.round(input.applySuggestedRateVnd);
    const clampedRate = Math.min(ceilingVnd, Math.max(floorVnd, rateVnd));

    vehicle.ownerMinFloorVnd = floorVnd;
    vehicle.ownerMaxCeilingVnd = ceilingVnd;
    vehicle.dailyBaseRateVnd = clampedRate;
    if (input.autoAdjustEnabled !== undefined) {
      vehicle.dynamicPricingAutoAdjust = input.autoAdjustEnabled;
    }

    return {
      vehicleId: vehicle.id,
      appliedDailyRateVnd: vehicle.dailyBaseRateVnd,
      ownerMinFloorVnd: vehicle.ownerMinFloorVnd,
      ownerMaxCeilingVnd: vehicle.ownerMaxCeilingVnd,
      frozenOnExistingBookings: true as const,
    };
  }
}
