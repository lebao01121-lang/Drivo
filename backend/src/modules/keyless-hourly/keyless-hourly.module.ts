import { Module } from '@nestjs/common';
import { BookingsModule } from '../bookings/bookings.module';
import { FeatureFlagsModule } from '../feature-flags/feature-flags.module';
import { NotificationsModule } from '../notifications/notifications.module';
import { SystemConfigModule } from '../system-config/system-config.module';
import { VehiclesModule } from '../vehicles/vehicles.module';
import { BleTokenIssuerService } from './ble-token-issuer.service';
import { HourlyRentalService } from './hourly-rental.service';
import { KeylessFallbackService } from './keyless-fallback.service';
import { KeylessHourlyController } from './keyless-hourly.controller';

@Module({
  imports: [
    FeatureFlagsModule,
    SystemConfigModule,
    BookingsModule,
    VehiclesModule,
    NotificationsModule,
  ],
  controllers: [KeylessHourlyController],
  providers: [BleTokenIssuerService, KeylessFallbackService, HourlyRentalService],
  exports: [BleTokenIssuerService, KeylessFallbackService, HourlyRentalService],
})
export class KeylessHourlyModule {}
