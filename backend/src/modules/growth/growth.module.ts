import { Module } from '@nestjs/common';
import { VehiclesModule } from '../vehicles/vehicles.module';
import { AntiFraudService } from './antifraud.service';
import { GrowthController } from './growth.controller';
import { GrowthService } from './growth.service';
import { MultiCityService } from './multi-city.service';

@Module({
  imports: [VehiclesModule],
  controllers: [GrowthController],
  providers: [AntiFraudService, MultiCityService, GrowthService],
  exports: [AntiFraudService, MultiCityService, GrowthService],
})
export class GrowthModule {}
