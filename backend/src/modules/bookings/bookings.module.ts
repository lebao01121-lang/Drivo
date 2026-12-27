import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { EkycModule } from '../ekyc/ekyc.module';
import { LedgerModule } from '../ledger/ledger.module';
import { PricingModule } from '../pricing/pricing.module';
import { VehiclesModule } from '../vehicles/vehicles.module';
import { BookingsController } from './bookings.controller';
import { BookingsService } from './bookings.service';
import { ContractInsuranceService } from './contract-insurance.service';
import { DistributedLockService } from './distributed-lock.service';

@Module({
  imports: [AuthModule, EkycModule, VehiclesModule, PricingModule, LedgerModule],
  controllers: [BookingsController],
  providers: [DistributedLockService, ContractInsuranceService, BookingsService],
  exports: [DistributedLockService, ContractInsuranceService, BookingsService],
})
export class BookingsModule {}
