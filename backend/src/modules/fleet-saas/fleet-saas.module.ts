import { Module } from '@nestjs/common';
import { BookingsModule } from '../bookings/bookings.module';
import { VehiclesModule } from '../vehicles/vehicles.module';
import { FleetSaasController } from './fleet-saas.controller';
import { FleetSaasService } from './fleet-saas.service';

@Module({
  imports: [VehiclesModule, BookingsModule],
  controllers: [FleetSaasController],
  providers: [FleetSaasService],
  exports: [FleetSaasService],
})
export class FleetSaasModule {}
