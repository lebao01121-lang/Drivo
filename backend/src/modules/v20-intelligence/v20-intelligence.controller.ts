import { Body, Controller, Get, Headers, HttpCode, Param, Post, Put, Query } from '@nestjs/common';
import { TrustScoreMlMode } from '../../common/domain.enums';
import { DynamicPricingSuggestionService } from './dynamic-pricing-suggestion.service';
import { EvOemProvider, EvTelemetryAdapterService } from './ev-telemetry-adapter.service';
import { TrustScoreMlService } from './trust-score-ml.service';

@Controller()
export class V20IntelligenceController {
  constructor(
    private readonly trustScoreMlService: TrustScoreMlService,
    private readonly dynamicPricingService: DynamicPricingSuggestionService,
    private readonly evTelemetryService: EvTelemetryAdapterService,
  ) {}

  @Get('trust-score/ml/me')
  getMyTrustScoreMl(@Headers('x-user-id') userId?: string) {
    return this.trustScoreMlService.evaluateUserMl(userId ?? 'user-renter-001');
  }

  @Get('admin/trust-score/ml/governance')
  getTrustScoreMlGovernance() {
    return this.trustScoreMlService.getGovernanceOverview();
  }

  @Put('admin/trust-score/ml/mode')
  setTrustScoreMlMode(
    @Body() body: { mode: TrustScoreMlMode; labeledCompletedTripsCount?: number },
  ) {
    return this.trustScoreMlService.setMode(body.mode, body.labeledCompletedTripsCount);
  }

  @Get('pricing/dynamic-suggestions/:vehicleId')
  getDynamicPricingSuggestion(
    @Param('vehicleId') vehicleId: string,
    @Query('targetDate') targetDate?: string,
    @Query('isHoliday') isHoliday?: string,
  ) {
    return this.dynamicPricingService.getSuggestion(vehicleId, {
      targetDate,
      isHoliday: isHoliday === 'true',
    });
  }

  @Post('pricing/dynamic-suggestions/:vehicleId/apply')
  @HttpCode(200)
  applyDynamicPricingSuggestion(
    @Param('vehicleId') vehicleId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      applySuggestedRateVnd: number;
      ownerMinFloorVnd?: number;
      ownerMaxCeilingVnd?: number;
      autoAdjustEnabled?: boolean;
    },
  ) {
    return this.dynamicPricingService.applySuggestion(
      vehicleId,
      userId ?? 'user-owner-001',
      body,
    );
  }

  @Post('ev/oem/connect')
  connectEvOem(
    @Body()
    body: {
      vehicleId: string;
      oemProvider: EvOemProvider;
      oauthConsentCode: string;
      ownerConsentGranted: boolean;
    },
  ) {
    return this.evTelemetryService.connectOemProvider(body);
  }

  @Get('ev/oem/:vehicleId/telemetry')
  getEvOemTelemetry(@Param('vehicleId') vehicleId: string) {
    return this.evTelemetryService.getTelemetry(vehicleId);
  }

  @Post('ev/oem/:vehicleId/charging-invoices/sync')
  syncEvChargingInvoice(
    @Param('vehicleId') vehicleId: string,
    @Body()
    body: {
      partnerStationNetwork: string;
      kwhDelivered: number;
      sessionId: string;
      bookingId?: string;
    },
  ) {
    return this.evTelemetryService.syncChargingInvoice(vehicleId, body);
  }
}
