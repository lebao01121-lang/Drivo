import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { EkycModule } from '../ekyc/ekyc.module';
import { VehiclesController } from './vehicles.controller';
import { VehiclesService } from './vehicles.service';

@Module({
  imports: [AuthModule, EkycModule],
  controllers: [VehiclesController],
  providers: [VehiclesService],
  exports: [VehiclesService],
})
export class VehiclesModule {}
