import { Body, Controller, Get, Headers, HttpCode, Post, Query } from '@nestjs/common';
import { GrowthService } from './growth.service';
import { MultiCityService } from './multi-city.service';

@Controller()
export class GrowthController {
  constructor(
    private readonly multiCityService: MultiCityService,
    private readonly growthService: GrowthService,
  ) {}

  @Get('cities')
  listCities() {
    return this.multiCityService.listCities();
  }

  @Get('growth/vouchers')
  listVouchers(@Query('cityCode') cityCode?: 'SGN' | 'HAN') {
    return this.growthService.listVouchers(cityCode);
  }

  @Post('growth/vouchers/validate')
  @HttpCode(200)
  validateVoucher(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      code: string;
      vehicleId: string;
      ownerId?: string;
      cityCode: 'SGN' | 'HAN';
      rentalDays: number;
      rentalBaseVnd: number;
      deviceFingerprint?: string;
      clientIp?: string;
      bankHash?: string;
    },
  ) {
    return this.growthService.validateVoucher(userId ?? 'user-renter-001', body);
  }

  @Get('growth/referrals/me')
  getMyReferrals(@Headers('x-user-id') userId?: string) {
    return this.growthService.getMyReferrals(userId ?? 'user-renter-001');
  }

  @Post('growth/referrals/redeem')
  redeemReferral(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      referralCode: string;
      referrerUserId?: string;
      deviceFingerprint?: string;
      clientIp?: string;
      bankHash?: string;
    },
  ) {
    return this.growthService.redeemReferral(userId ?? 'user-renter-001', body);
  }

  @Get('growth/repeat-discount')
  getRepeatDiscount(
    @Headers('x-user-id') userId: string | undefined,
    @Query('ownerId') ownerId: string,
    @Query('rentalBaseVnd') rentalBaseVnd: string,
  ) {
    return this.growthService.getRepeatRenterDiscount(
      userId ?? 'user-renter-001',
      ownerId,
      Number(rentalBaseVnd || 0),
    );
  }
}
