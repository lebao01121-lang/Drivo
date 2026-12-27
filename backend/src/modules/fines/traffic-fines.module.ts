import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { BookingsModule } from '../bookings/bookings.module';
import { LedgerModule } from '../ledger/ledger.module';
import { MediaModule } from '../media/media.module';
import { TrafficFinesController } from './traffic-fines.controller';
import { TrafficFinesService } from './traffic-fines.service';

@Module({
  imports: [AuthModule, BookingsModule, LedgerModule, MediaModule],
  controllers: [TrafficFinesController],
  providers: [TrafficFinesService],
  exports: [TrafficFinesService],
})
export class TrafficFinesModule {}
