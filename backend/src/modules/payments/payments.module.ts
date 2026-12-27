import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { BookingsModule } from '../bookings/bookings.module';
import { LedgerModule } from '../ledger/ledger.module';
import { BookingEventsGateway } from './booking-events.gateway';
import { HmacVerifierService } from './hmac-verifier.service';
import { PaymentsController } from './payments.controller';
import { PaymentsService } from './payments.service';

@Module({
  imports: [AuthModule, BookingsModule, LedgerModule],
  controllers: [PaymentsController],
  providers: [HmacVerifierService, BookingEventsGateway, PaymentsService],
  exports: [HmacVerifierService, BookingEventsGateway, PaymentsService],
})
export class PaymentsModule {}
