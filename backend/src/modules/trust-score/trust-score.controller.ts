import { Body, Controller, Get, Headers, Post } from '@nestjs/common';
import { TrustScoreService } from './trust-score.service';

@Controller('trust-score')
export class TrustScoreController {
  constructor(private readonly trustScoreService: TrustScoreService) {}

  @Get('me')
  getMyTrustScore(@Headers('x-user-id') userId?: string) {
    return this.trustScoreService.evaluateUser(userId ?? 'user-renter-001');
  }

  @Post('appeals')
  submitAppeal(
    @Headers('x-user-id') userId: string | undefined,
    @Body() body: { reason: string },
  ) {
    return this.trustScoreService.submitAppeal(userId ?? 'user-renter-001', body.reason);
  }
}
