import { Module } from '@nestjs/common';
import { FeatureFlagsModule } from '../feature-flags/feature-flags.module';
import { NotificationsModule } from '../notifications/notifications.module';
import { SystemConfigModule } from '../system-config/system-config.module';
import { VehiclesModule } from '../vehicles/vehicles.module';
import { DualGpsCorrelationEngine } from './dual-gps-correlation.service';
import { SocSecurityController } from './soc-security.controller';

@Module({
  imports: [FeatureFlagsModule, SystemConfigModule, VehiclesModule, NotificationsModule],
  controllers: [SocSecurityController],
  providers: [DualGpsCorrelationEngine],
  exports: [DualGpsCorrelationEngine],
})
export class SecurityOperationsCenterModule {}
