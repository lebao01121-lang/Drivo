import { Injectable } from '@nestjs/common';
import { BookingsService } from '../bookings/bookings.service';
import { FeatureFlagsService, TrustScoreOperatingMode } from '../feature-flags/feature-flags.service';
import { AntiFraudService } from '../growth/antifraud.service';
import { GrowthService } from '../growth/growth.service';
import { IotGatewayService } from '../iot-security/iot-gateway.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { TrustScoreService } from '../trust-score/trust-score.service';
import { FineSupportPilotService } from '../v15-experience/fine-support-pilot.service';
import { VehiclesService } from '../vehicles/vehicles.service';

@Injectable()
export class AdminV15Service {
  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly bookingsService: BookingsService,
    private readonly vehiclesService: VehiclesService,
    private readonly antiFraudService: AntiFraudService,
    private readonly growthService: GrowthService,
    private readonly trustScoreService: TrustScoreService,
    private readonly iotGatewayService: IotGatewayService,
    private readonly fineSupportPilotService: FineSupportPilotService,
  ) {}

  getUnitEconomics() {
    const bookings = this.bookingsService.listBookings();
    const vehicles = this.vehiclesService.listAllVehicles();
    const vehicleCityMap = new Map(vehicles.map((v) => [v.id, v.cityCode]));
    const variableCostVnd = this.systemConfigService.getInteger(
      'growth.estimated_variable_cost_per_trip_vnd',
    );

    const buildCityStats = (cityCode: 'SGN' | 'HAN') => {
      const cityBookings = bookings.filter((b) => vehicleCityMap.get(b.vehicleId) === cityCode);
      const gmvVnd = cityBookings.reduce((sum, b) => sum + b.totalCustomerVnd, 0);
      const grossPlatformRevenueVnd = cityBookings.reduce(
        (sum, b) => sum + b.renterServiceFeeVnd + b.ownerCommissionVnd,
        0,
      );
      const netRevenueAfterVatVnd = Math.round(grossPlatformRevenueVnd / 1.1);
      const totalVariableCostVnd = cityBookings.length * variableCostVnd;
      const cm1Vnd = netRevenueAfterVatVnd - totalVariableCostVnd;
      const cm1PercentGmv = gmvVnd > 0 ? Number(((cm1Vnd / gmvVnd) * 100).toFixed(2)) : 0;
      const promoSpendVnd = 0;
      const cm2Vnd = cm1Vnd - promoSpendVnd;

      return {
        cityCode,
        bookingCount: cityBookings.length,
        gmvVnd,
        netRevenueAfterVatVnd,
        cm1Vnd,
        cm1PercentGmv,
        cm2Vnd,
      };
    };

    const sgn = buildCityStats('SGN');
    const han = buildCityStats('HAN');
    const finePilot = this.fineSupportPilotService.getPilotMetrics();
    const security = this.iotGatewayService.getSecurityAlertsOverview();
    const promoFraudRate = this.antiFraudService.getPromoFraudRate();

    return {
      generatedAt: new Date().toISOString(),
      byCity: { SGN: sgn, HAN: han },
      totals: {
        gmvVnd: sgn.gmvVnd + han.gmvVnd,
        cm1Vnd: sgn.cm1Vnd + han.cm1Vnd,
        cm2Vnd: sgn.cm2Vnd + han.cm2Vnd,
      },
      fineSupportLossRatio: finePilot.lossRatio,
      fineSupportCircuitBreaker: finePilot.circuitBreaker,
      promoFraudRate,
      gpsL3FalseAlarmRate: security.gpsL3FalseAlarmRate,
      gate2Targets: {
        minCm1PercentGmv: 4.0,
        minCm2Vnd: 0,
        maxFineSupportLossRatio: 0.7,
        maxPromoFraudRate: 0.02,
        maxGpsL3FalseAlarmRate: 0.1,
      },
      activeFlags: this.featureFlagsService.getFeatureFlags().flags,
    };
  }

  listAntiFraudClusters() {
    return {
      promoFraudRate: this.antiFraudService.getPromoFraudRate(),
      clusters: this.antiFraudService.listClusters(),
    };
  }

  clawbackReferral(referralId: string) {
    return this.growthService.clawbackReferral(referralId);
  }

  getTrustScoreGovernance() {
    return this.trustScoreService.getGovernanceOverview();
  }

  setTrustScoreMode(mode: TrustScoreOperatingMode, operatingDaysVerified?: number) {
    return this.trustScoreService.setMode(mode, operatingDaysVerified);
  }

  decideTrustAppeal(appealId: string, decision: 'APPROVED' | 'REJECTED', note?: string) {
    return this.trustScoreService.decideAppeal(appealId, decision, note);
  }

  getSecurityGpsAlerts() {
    return this.iotGatewayService.getSecurityAlertsOverview();
  }

  runDisputesSlaScan(now?: Date) {
    return this.bookingsService.runDisputesSlaScan(now);
  }
}
