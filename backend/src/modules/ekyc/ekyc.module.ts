import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { EkycController } from './ekyc.controller';
import { EkycService } from './ekyc.service';
import { LicenseEligibilityService } from './license-eligibility.service';

@Module({
  imports: [AuthModule],
  controllers: [EkycController],
  providers: [LicenseEligibilityService, EkycService],
  exports: [LicenseEligibilityService, EkycService],
})
export class EkycModule {}
