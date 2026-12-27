import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { BookingsModule } from '../bookings/bookings.module';
import { EkycModule } from '../ekyc/ekyc.module';
import { GrowthModule } from '../growth/growth.module';
import { IotSecurityModule } from '../iot-security/iot-security.module';
import { LedgerModule } from '../ledger/ledger.module';
import { MediaModule } from '../media/media.module';
import { TrustScoreModule } from '../trust-score/trust-score.module';
import { V15ExperienceModule } from '../v15-experience/v15-experience.module';
import { V20GlobalModule } from '../v20-global/v20-global.module';
import { VehiclesModule } from '../vehicles/vehicles.module';
import { AdminV15Controller } from './admin-v15.controller';
import { AdminV15Service } from './admin-v15.service';
import { AdminController } from './admin.controller';
import { AdminService } from './admin.service';

@Module({
  imports: [
    AuthModule,
    EkycModule,
    VehiclesModule,
    LedgerModule,
    BookingsModule,
    MediaModule,
    GrowthModule,
    TrustScoreModule,
    IotSecurityModule,
    V15ExperienceModule,
    V20GlobalModule,
  ],
  controllers: [AdminController, AdminV15Controller],
  providers: [AdminService, AdminV15Service],
  exports: [AdminService, AdminV15Service],
})
export class AdminModule {}
