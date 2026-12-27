import { Body, Controller, Get, Headers, HttpCode, Optional, Param, Post, Query } from '@nestjs/common';
import { RateLimitBucket } from '../../common/guards/tiered-rate-limit.guard';
import { BookingsService } from '../bookings/bookings.service';
import { BilingualDocumentsService } from './bilingual-documents.service';
import { Gate3ScorecardService } from './gate3-scorecard.service';
import { MultiCityScaleService } from './multi-city-scale.service';
import { InternationalLicenseType, PassportIcaoService } from './passport-icao.service';

@Controller()
export class V20GlobalController {
  constructor(
    private readonly passportIcaoService: PassportIcaoService,
    private readonly bilingualDocumentsService: BilingualDocumentsService,
    private readonly multiCityScaleService: MultiCityScaleService,
    private readonly gate3ScorecardService: Gate3ScorecardService,
    @Optional() private readonly bookingsService?: BookingsService,
  ) {}

  @Post('ekyc/passport-icao/verify')
  @RateLimitBucket('ekyc')
  verifyPassportIcao(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      mrzDocumentNumber: string;
      nationalityIso3: string;
      fullName: string;
      dateOfBirth: string;
      expiryDate: string;
      bacPaceVerified: boolean;
      passiveAuthPassed: boolean;
      livenessScore: number;
      vendorSessionToken: string;
    },
  ) {
    return this.passportIcaoService.verifyPassportIcao9303(userId ?? 'user-renter-001', body);
  }

  @Post('ekyc/international-license/check')
  @HttpCode(200)
  checkInternationalLicense(
    @Body()
    body: {
      licenseType: InternationalLicenseType;
      homeLicenseValid: boolean;
      issuingCountryIso3?: string;
      licenseExpiresAt: string;
      expectedReturnAt: string;
    },
  ) {
    return this.passportIcaoService.checkInternationalLicense(body);
  }

  @Get('documents/bilingual/:bookingId')
  getBilingualDocuments(
    @Param('bookingId') bookingId: string,
    @Query('locale') locale?: 'vi' | 'en' | 'both',
    @Headers('x-user-id') userId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    if (this.bookingsService && (userId || adminRole)) {
      const exists = this.bookingsService.listBookings().some((b) => b.id === bookingId);
      if (exists) {
        this.bookingsService.getBookingForActor(bookingId, userId, adminRole);
      }
    }
    return this.bilingualDocumentsService.getBilingualDocuments(bookingId, locale ?? 'both');
  }

  @Get('cities/v2')
  listCitiesV2() {
    return this.multiCityScaleService.listFiveCities();
  }

  @Get('admin/gate3-scorecard')
  getGate3Scorecard() {
    return this.gate3ScorecardService.getGate3Scorecard();
  }
}
