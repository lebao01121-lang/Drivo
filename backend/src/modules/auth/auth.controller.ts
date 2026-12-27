import {
  Body,
  Controller,
  Delete,
  Get,
  Headers,
  HttpCode,
  Post,
  Put,
  UseInterceptors,
} from '@nestjs/common';
import { ConsentCategory } from '../../common/domain.enums';
import { RateLimitBucket } from '../../common/guards/tiered-rate-limit.guard';
import { IdempotencyInterceptor } from '../../common/idempotency.interceptor';
import { AuthService } from './auth.service';

@Controller()
export class AuthController {
  constructor(private readonly authService: AuthService) {}

  @Post('auth/otp/request')
  @RateLimitBucket('otp')
  requestOtp(@Body() body: { phoneNumber: string }) {
    return this.authService.requestOtp(body.phoneNumber);
  }

  @Post('auth/otp/verify')
  @HttpCode(200)
  @RateLimitBucket('otp')
  verifyOtp(@Body() body: { challengeId: string; otpCode: string }) {
    return this.authService.verifyOtp(body.challengeId, body.otpCode);
  }

  @Post('auth/oauth')
  @HttpCode(200)
  authenticateOauth(
    @Body()
    body: {
      provider: 'GOOGLE' | 'APPLE';
      idToken: string;
      email?: string | null;
      fullName?: string | null;
    },
  ) {
    return this.authService.authenticateOauth(body);
  }

  @Post('auth/refresh')
  @HttpCode(200)
  refresh(@Body() body: { refreshToken: string }) {
    return this.authService.refreshSession(body.refreshToken);
  }

  @Post('auth/logout')
  @HttpCode(200)
  logout(@Body() body: { refreshToken: string }) {
    return this.authService.logoutSession(body.refreshToken);
  }

  @Get('users/me/consents')
  getMyConsents(@Headers('x-user-id') userId?: string) {
    return this.authService.getConsents(userId ?? 'user-renter-001');
  }

  @Put('users/me/consents')
  updateMyConsents(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      consents: Array<{ category: ConsentCategory; granted: boolean; policyVersion: string }>;
    },
  ) {
    return this.authService.updateConsents(userId ?? 'user-renter-001', body.consents);
  }

  @Get('users/me/consents/audit')
  getMyConsentAudit(@Headers('x-user-id') userId?: string) {
    return this.authService.getConsentAuditLogs(userId ?? 'user-renter-001');
  }

  @Put('users/me/bank-account')
  @UseInterceptors(IdempotencyInterceptor)
  updateBankAccount(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      bankCode: string;
      accountNumber: string;
      accountHolderName: string;
      biometricReauthProof: string;
    },
  ) {
    return this.authService.updatePrimaryBankAccount(userId ?? 'user-owner-001', body);
  }

  @Delete('users/me')
  deleteMyAccount(@Headers('x-user-id') userId?: string) {
    return this.authService.deleteAccount(userId ?? 'user-renter-001');
  }
}
