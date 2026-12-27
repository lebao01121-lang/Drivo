import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { FeatureFlagsModule } from '../feature-flags/feature-flags.module';
import { SystemConfigModule } from '../system-config/system-config.module';
import { TrustScoreModule } from '../trust-score/trust-score.module';
import { VehiclesModule } from '../vehicles/vehicles.module';
import { DynamicPricingSuggestionService } from './dynamic-pricing-suggestion.service';
import { EvTelemetryAdapterService } from './ev-telemetry-adapter.service';
import { TrustScoreMlService } from './trust-score-ml.service';
import { V20IntelligenceController } from './v20-intelligence.controller';

@Module({
  imports: [
    AuthModule,
    FeatureFlagsModule,
    SystemConfigModule,
    TrustScoreModule,
    VehiclesModule,
  ],
  controllers: [V20IntelligenceController],
  providers: [
    TrustScoreMlService,
    DynamicPricingSuggestionService,
    EvTelemetryAdapterService,
  ],
  exports: [
    TrustScoreMlService,
    DynamicPricingSuggestionService,
    EvTelemetryAdapterService,
  ],
})
export class V20IntelligenceModule {}
