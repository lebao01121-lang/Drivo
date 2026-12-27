import { Module } from '@nestjs/common';
import { FeatureFlagsModule } from '../feature-flags/feature-flags.module';
import { LedgerModule } from '../ledger/ledger.module';
import { SystemConfigModule } from '../system-config/system-config.module';
import { EmptyLegService } from './empty-leg.service';
import { RfqBiddingService } from './rfq-bidding.service';
import { YellowPlateTransportController } from './yellow-plate-transport.controller';
import { YellowPlateTransportService } from './yellow-plate-transport.service';

@Module({
  imports: [FeatureFlagsModule, SystemConfigModule, LedgerModule],
  controllers: [YellowPlateTransportController],
  providers: [YellowPlateTransportService, EmptyLegService, RfqBiddingService],
  exports: [YellowPlateTransportService, EmptyLegService, RfqBiddingService],
})
export class YellowPlateTransportModule {}
