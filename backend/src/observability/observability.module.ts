import { Module } from '@nestjs/common';
import { APP_INTERCEPTOR } from '@nestjs/core';
import { AdminModule } from '../modules/admin/admin.module';
import { AuthModule } from '../modules/auth/auth.module';
import { B2bCorporateModule } from '../modules/b2b-corporate/b2b-corporate.module';
import { PaymentGuaranteeModule } from '../modules/guarantee/payment-guarantee.module';
import { KeylessHourlyModule } from '../modules/keyless-hourly/keyless-hourly.module';
import { LedgerModule } from '../modules/ledger/ledger.module';
import { SecurityOperationsCenterModule } from '../modules/soc-security/soc-security.module';
import { V15ExperienceModule } from '../modules/v15-experience/v15-experience.module';
import { ContinuousInvariantVerifierService } from './continuous-invariant-verifier.service';
import { HttpMetricsInterceptor } from './http-metrics.interceptor';
import { MetricsService } from './metrics.service';
import { ObservabilityController } from './observability.controller';

@Module({
  imports: [
    AuthModule,
    AdminModule,
    LedgerModule,
    PaymentGuaranteeModule,
    B2bCorporateModule,
    KeylessHourlyModule,
    SecurityOperationsCenterModule,
    V15ExperienceModule,
  ],
  controllers: [ObservabilityController],
  providers: [
    ContinuousInvariantVerifierService,
    MetricsService,
    {
      provide: APP_INTERCEPTOR,
      useClass: HttpMetricsInterceptor,
    },
  ],
  exports: [ContinuousInvariantVerifierService, MetricsService],
})
export class ObservabilityModule {}
