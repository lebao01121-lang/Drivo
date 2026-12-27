import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { BookingsModule } from '../bookings/bookings.module';
import { LedgerModule } from '../ledger/ledger.module';
import { TrustScoreModule } from '../trust-score/trust-score.module';
import { VehiclesModule } from '../vehicles/vehicles.module';
import { PaymentGuaranteeController } from './payment-guarantee.controller';
import { PaymentGuaranteeService } from './payment-guarantee.service';

@Module({
  imports: [AuthModule, VehiclesModule, BookingsModule, LedgerModule, TrustScoreModule],
  controllers: [PaymentGuaranteeController],
  providers: [PaymentGuaranteeService],
  exports: [PaymentGuaranteeService],
})
export class PaymentGuaranteeModule {}
