import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { EkycModule } from '../ekyc/ekyc.module';
import { FeatureFlagsModule } from '../feature-flags/feature-flags.module';
import { LedgerModule } from '../ledger/ledger.module';
import { SystemConfigModule } from '../system-config/system-config.module';
import { VehiclesModule } from '../vehicles/vehicles.module';
import { B2bCorporateController } from './b2b-corporate.controller';
import { B2bCorporateService } from './b2b-corporate.service';
import { VatInvoiceOrchestratorService } from './vat-invoice-orchestrator.service';

@Module({
  imports: [
    FeatureFlagsModule,
    SystemConfigModule,
    VehiclesModule,
    AuthModule,
    EkycModule,
    LedgerModule,
  ],
  controllers: [B2bCorporateController],
  providers: [B2bCorporateService, VatInvoiceOrchestratorService],
  exports: [B2bCorporateService, VatInvoiceOrchestratorService],
})
export class B2bCorporateModule {}
