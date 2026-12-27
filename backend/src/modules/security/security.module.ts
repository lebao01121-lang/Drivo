import { Global, Module } from '@nestjs/common';
import { APP_GUARD } from '@nestjs/core';
import { AppCheckGuard } from '../../common/guards/app-check.guard';
import { TieredRateLimitGuard } from '../../common/guards/tiered-rate-limit.guard';
import { KmsFieldEncryptionService } from './kms-field-encryption.service';
import { PiiAccessAuditService } from './pii-access-audit.service';

@Global()
@Module({
  providers: [
    KmsFieldEncryptionService,
    PiiAccessAuditService,
    TieredRateLimitGuard,
    AppCheckGuard,
    {
      provide: APP_GUARD,
      useExisting: AppCheckGuard,
    },
    {
      provide: APP_GUARD,
      useExisting: TieredRateLimitGuard,
    },
  ],
  exports: [
    KmsFieldEncryptionService,
    PiiAccessAuditService,
    TieredRateLimitGuard,
    AppCheckGuard,
  ],
})
export class SecurityModule {}
