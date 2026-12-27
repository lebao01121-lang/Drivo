import { Body, Controller, Get, Headers, Param, Post, UseInterceptors } from '@nestjs/common';
import { LicenseClass } from '../../common/domain.enums';
import { RateLimitBucket } from '../../common/guards/tiered-rate-limit.guard';
import { IdempotencyInterceptor } from '../../common/idempotency.interceptor';
import { EkycService } from './ekyc.service';

@Controller('ekyc')
export class EkycController {
  constructor(private readonly ekycService: EkycService) {}

  @Post('verify-session')
  @RateLimitBucket('ekyc')
  @UseInterceptors(IdempotencyInterceptor)
  verifySession(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      vendorSessionToken: string;
      attemptNumber: number;
      hardwareHasNfc: boolean;
      deviceModel?: string;
      livenessScore?: number;
      chipMaskedId?: string;
      cccdNumber?: string;
    },
  ) {
    return this.ekycService.verifySession(userId ?? 'user-renter-001', body);
  }

  @Get('metrics')
  getMetrics() {
    return this.ekycService.getMetrics();
  }

  @Post('driver-licenses')
  @RateLimitBucket('ekyc')
  submitDriverLicense(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      licenseNumber: string;
      licenseClass: LicenseClass;
      isAutomaticOnly: boolean;
      issuedAt: string;
      expiresAt: string;
      holderBirthDate: string;
    },
  ) {
    return this.ekycService.submitDriverLicense(userId ?? 'user-renter-001', body);
  }

  @Post('vneid-seller')
  @RateLimitBucket('ekyc')
  verifyVneidSeller(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      vneidSessionToken: string;
      taxId: string;
      bankCode: string;
      bankAccountNumber: string;
      bankAccountHolder: string;
    },
  ) {
    return this.ekycService.verifyVneidSeller(userId ?? 'user-owner-001', body);
  }

  @Post('web-handoff')
  createWebHandoff(@Body() body: { userId: string }) {
    return this.ekycService.createWebHandoffSession(body.userId);
  }

  @Get('web-handoff/:sessionId')
  getWebHandoff(@Param('sessionId') sessionId: string) {
    return this.ekycService.getWebHandoffSession(sessionId);
  }
}
