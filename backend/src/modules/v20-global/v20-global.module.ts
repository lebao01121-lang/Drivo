import { Module } from '@nestjs/common';
import { BookingsModule } from '../bookings/bookings.module';
import { FeatureFlagsModule } from '../feature-flags/feature-flags.module';
import { KeylessHourlyModule } from '../keyless-hourly/keyless-hourly.module';
import { SecurityOperationsCenterModule } from '../soc-security/soc-security.module';
import { SystemConfigModule } from '../system-config/system-config.module';
import { V20IntelligenceModule } from '../v20-intelligence/v20-intelligence.module';
import { VehiclesModule } from '../vehicles/vehicles.module';
import { BilingualDocumentsService } from './bilingual-documents.service';
import { Gate3ScorecardService } from './gate3-scorecard.service';
import { MultiCityScaleService } from './multi-city-scale.service';
import { PassportIcaoService } from './passport-icao.service';
import { V20GlobalController } from './v20-global.controller';

@Module({
  imports: [
    FeatureFlagsModule,
    SystemConfigModule,
    BookingsModule,
    VehiclesModule,
    KeylessHourlyModule,
    SecurityOperationsCenterModule,
    V20IntelligenceModule,
  ],
  controllers: [V20GlobalController],
  providers: [
    PassportIcaoService,
    BilingualDocumentsService,
    MultiCityScaleService,
    Gate3ScorecardService,
  ],
  exports: [
    PassportIcaoService,
    BilingualDocumentsService,
    MultiCityScaleService,
    Gate3ScorecardService,
  ],
})
export class V20GlobalModule {}
