import {
  BadRequestException,
  Body,
  Controller,
  Get,
  Headers,
  Param,
  Post,
  UseInterceptors,
} from '@nestjs/common';
import { IdempotencyInterceptor } from '../../common/idempotency.interceptor';
import { AuthService } from '../auth/auth.service';
import { LedgerService } from '../ledger/ledger.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { TrafficFinesService } from './traffic-fines.service';

@Controller('owner')
export class TrafficFinesController {
  constructor(
    private readonly trafficFinesService: TrafficFinesService,
    private readonly ledgerService: LedgerService,
    private readonly authService: AuthService,
    private readonly systemConfigService: SystemConfigService,
  ) {}

  @Get('earnings')
  getOwnerEarnings(@Headers('x-user-id') ownerId?: string) {
    const resolvedOwnerId = ownerId ?? 'user-owner-001';
    const owner = this.authService.getUserById(resolvedOwnerId);
    return this.ledgerService.getOwnerEarningsSummary(resolvedOwnerId, owner.payoutLockedUntil);
  }

  @Get('holiday-deposits')
  listHolidayDeposits(@Headers('x-user-id') ownerId?: string) {
    return this.ledgerService.listHolidayDeposits(ownerId ?? 'user-owner-001');
  }

  @Post('holiday-deposits')
  @UseInterceptors(IdempotencyInterceptor)
  createHolidayDeposit(
    @Headers('x-user-id') ownerId: string | undefined,
    @Headers('idempotency-key') idempotencyKey: string,
    @Body() body: { holidayPeriodCode: string; amountVnd: number },
  ) {
    const minDeposit = this.systemConfigService.getInteger('holiday.min_commitment_deposit_vnd');
    if (Math.round(body.amountVnd) < minDeposit) {
      throw new BadRequestException({
        code: 'HOLIDAY_DEPOSIT_BELOW_MINIMUM',
        message: `Holiday Commitment Deposit at TGTT must be at least ${minDeposit} VND.`,
      });
    }
    return this.ledgerService.recordHolidayDeposit({
      ownerId: ownerId ?? 'user-owner-001',
      holidayPeriodCode: body.holidayPeriodCode,
      amountVnd: Math.round(body.amountVnd),
      idempotencyKey: `holiday_dep:${idempotencyKey}`,
    });
  }

  @Get('fines')
  listFines(@Headers('x-user-id') ownerId?: string) {
    return this.trafficFinesService.listByOwner(ownerId ?? 'user-owner-001');
  }

  @Post('fines')
  createFine(
    @Headers('x-user-id') ownerId: string | undefined,
    @Body()
    body: {
      vehicleId: string;
      licensePlate: string;
      violationAt: string;
      authorityNoticeCode: string;
      fineAmountVnd: number;
      noticeImageMediaId: string;
    },
  ) {
    return this.trafficFinesService.submitFineNotice(ownerId ?? 'user-owner-001', body);
  }

  @Get('fines/:fineId/explanation-pack')
  getExplanationPack(
    @Param('fineId') fineId: string,
    @Headers('x-user-id') userId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    if (userId || adminRole) {
      const fine = this.trafficFinesService.getFineById(fineId);
      this.authService.assertResourceAccess(userId, [fine.ownerId], adminRole);
    }
    return this.trafficFinesService.getExplanationPack(fineId);
  }
}
