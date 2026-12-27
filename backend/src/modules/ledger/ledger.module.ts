import { Module } from '@nestjs/common';
import { LedgerService } from './ledger.service';
import { TaxEngineService } from './tax-engine.service';

@Module({
  providers: [LedgerService, TaxEngineService],
  exports: [LedgerService, TaxEngineService],
})
export class LedgerModule {}
