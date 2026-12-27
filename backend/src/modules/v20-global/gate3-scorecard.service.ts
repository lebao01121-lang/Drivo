import { Injectable } from '@nestjs/common';
import { CityCodeV2 } from '../../common/domain.enums';
import { BookingsService } from '../bookings/bookings.service';
import { KeylessFallbackService } from '../keyless-hourly/keyless-fallback.service';
import { DualGpsCorrelationEngine } from '../soc-security/dual-gps-correlation.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { TrustScoreMlService } from '../v20-intelligence/trust-score-ml.service';
import { VehiclesService } from '../vehicles/vehicles.service';
import { MultiCityScaleService } from './multi-city-scale.service';

const CITY_BASELINE_STATS: Record<CityCodeV2, { monthlyTrips: number; cm1Vnd: number }> = {
  SGN: { monthlyTrips: 2650, cm1Vnd: 185000000 },
  HAN: { monthlyTrips: 1420, cm1Vnd: 88000000 },
  DAD: { monthlyTrips: 580, cm1Vnd: 32000000 },
  CXR: { monthlyTrips: 310, cm1Vnd: -12000000 },
  PQC: { monthlyTrips: 280, cm1Vnd: -8000000 },
};

@Injectable()
export class Gate3ScorecardService {
  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly bookingsService: BookingsService,
    private readonly vehiclesService: VehiclesService,
    private readonly keylessFallbackService: KeylessFallbackService,
    private readonly dualGpsEngine: DualGpsCorrelationEngine,
    private readonly trustScoreMlService: TrustScoreMlService,
    private readonly multiCityScaleService: MultiCityScaleService,
  ) {}

  getGate3Scorecard() {
    const targetMonthlyCompletedTrips = this.systemConfigService.getInteger(
      'gate3.target_monthly_trips',
    );
    const targetMaxBurnMultiple = this.systemConfigService.getNumber(
      'gate3.target_max_burn_multiple',
    );
    const targetProfitableCitiesCount = this.systemConfigService.getInteger(
      'gate3.target_profitable_cities',
    );
    const targetTier2IotUnlockRate = this.systemConfigService.getNumber(
      'iot.tier2_unlock_sla_min_rate',
    );
    const targetMaxSocL4Minutes = this.systemConfigService.getInteger('soc.l4_response_sla_minutes');
    const targetFleetGpsCoverageRatio = this.systemConfigService.getNumber(
      'soc.fleet_gps_target_coverage_ratio',
    );
    const targetMlLabeledTrips = this.systemConfigService.getInteger(
      'trust_score_ml.min_labeled_trips_for_active',
    );
    const baselineMonthlyTrips = this.systemConfigService.getInteger(
      'gate3.baseline_monthly_trips',
    );
    const burnMultiple = this.systemConfigService.getNumber('gate3.baseline_burn_multiple');

    const liveBookingsCount = this.bookingsService.listBookings().length;
    const monthlyCompletedTrips = baselineMonthlyTrips + liveBookingsCount;

    const vehicles = this.vehiclesService.listAllVehicles();
    const cities = this.multiCityScaleService.listFiveCities();
    const cityBreakdown = cities.map((city) => {
      const base = CITY_BASELINE_STATS[city.cityCode];
      const fleetVehiclesCount = vehicles.filter((v) => v.cityCode === city.cityCode).length;
      return {
        cityCode: city.cityCode,
        nameVi: city.nameVi,
        nameEn: city.nameEn,
        active: city.active,
        fleetVehiclesCount,
        monthlyTrips: base.monthlyTrips,
        cm1Vnd: base.cm1Vnd,
        cm1Positive: base.cm1Vnd > 0,
        rescuePartnersCount: city.rescuePartners24x7.length,
      };
    });

    const profitableCitiesCm1PositiveCount = cityBreakdown.filter((c) => c.cm1Positive).length;
    const keylessSummary = this.keylessFallbackService.getTelemetrySummary();
    const tier2IotUnlockSuccessRate = keylessSummary.unlockSuccessRate;
    const socL4AverageResponseMinutes = this.dualGpsEngine.getAverageL4ResponseMinutes();
    const fleetGpsCoverageRatio = this.dualGpsEngine.getFleetGpsCoverageRatio();
    const trustScoreMlLabeledTrips = this.trustScoreMlService.getLabeledCompletedTripsCount();

    const gate3Ready =
      monthlyCompletedTrips >= targetMonthlyCompletedTrips &&
      burnMultiple <= targetMaxBurnMultiple &&
      profitableCitiesCm1PositiveCount >= targetProfitableCitiesCount &&
      tier2IotUnlockSuccessRate >= targetTier2IotUnlockRate &&
      socL4AverageResponseMinutes < targetMaxSocL4Minutes;

    return {
      generatedAt: new Date().toISOString(),
      monthlyCompletedTrips,
      targetMonthlyCompletedTrips,
      burnMultiple,
      targetMaxBurnMultiple,
      profitableCitiesCm1PositiveCount,
      targetProfitableCitiesCount,
      tier2IotUnlockSuccessRate,
      targetTier2IotUnlockRate,
      socL4AverageResponseMinutes,
      targetMaxSocL4Minutes,
      fleetGpsCoverageRatio,
      targetFleetGpsCoverageRatio,
      trustScoreMlLabeledTrips,
      targetMlLabeledTrips,
      gate3Ready,
      cityBreakdown,
    };
  }
}
