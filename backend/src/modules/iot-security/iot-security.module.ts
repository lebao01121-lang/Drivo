import { Module } from '@nestjs/common';
import { BookingsModule } from '../bookings/bookings.module';
import { IotGatewayService } from './iot-gateway.service';
import { IotSecurityController } from './iot-security.controller';
import { KeyAccessService } from './key-access.service';

@Module({
  imports: [BookingsModule],
  controllers: [IotSecurityController],
  providers: [IotGatewayService, KeyAccessService],
  exports: [IotGatewayService, KeyAccessService],
})
export class IotSecurityModule {}
