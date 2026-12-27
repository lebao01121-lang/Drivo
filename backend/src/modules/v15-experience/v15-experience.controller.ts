import {
  Body,
  Controller,
  Headers,
  HttpCode,
  Param,
  Post,
  UseInterceptors,
} from '@nestjs/common';
import { RateLimitBucket } from '../../common/guards/tiered-rate-limit.guard';
import { IdempotencyInterceptor } from '../../common/idempotency.interceptor';
import { FineSupportPilotService } from './fine-support-pilot.service';
import { MicroClaimExclusions, MicroClaimService } from './micro-claim.service';
import { MultiRtbAndPackagesService } from './multi-rtb-and-packages.service';
import { OfferService } from './offer.service';

@Controller()
export class V15ExperienceController {
  constructor(
    private readonly offerService: OfferService,
    private readonly microClaimService: MicroClaimService,
    private readonly multiRtbService: MultiRtbAndPackagesService,
    private readonly fineSupportPilotService: FineSupportPilotService,
  ) {}

  @Post('offers')
  @UseInterceptors(IdempotencyInterceptor)
  createOffer(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      vehicleId: string;
      startAt: string;
      endAt: string;
      proposedDailyRateVnd: number;
      isHolidayPeriod?: boolean;
    },
  ) {
    return this.offerService.createOffer(userId ?? 'user-renter-001', body);
  }

  @Post('offers/:offerId/respond')
  @HttpCode(200)
  respondOffer(
    @Param('offerId') offerId: string,
    @Body()
    body: {
      action: 'ACCEPT' | 'COUNTER' | 'REJECT';
      counterDailyRateVnd?: number;
    },
  ) {
    return this.offerService.respondOffer(offerId, body);
  }

  @Post('micro-claims')
  @UseInterceptors(IdempotencyInterceptor)
  createMicroClaim(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      bookingId: string;
      damageZone: string;
      claimedAmountVnd: number;
      exclusions: MicroClaimExclusions;
      evidenceMediaIds?: string[];
    },
  ) {
    return this.microClaimService.createMicroClaim(userId ?? 'user-owner-001', body);
  }

  @Post('micro-claims/:claimId/respond')
  @HttpCode(200)
  respondMicroClaim(
    @Param('claimId') claimId: string,
    @Body()
    body: {
      stepChoice: 'STEP1_INSTANT_SETTLE' | 'STEP2_HOLD_72H_GARAGE';
      biometricReauthProof: string;
    },
  ) {
    return this.microClaimService.respondMicroClaim(claimId, body);
  }

  @Post('micro-claims/:claimId/garage-invoice')
  @HttpCode(200)
  settleGarageInvoice(
    @Param('claimId') claimId: string,
    @Body() body: { garageInvoiceAmountVnd: number; invoiceMediaId: string },
  ) {
    return this.microClaimService.settleGarageInvoice(claimId, body);
  }

  @Post('bookings/multi-rtb')
  @RateLimitBucket('booking_create')
  @UseInterceptors(IdempotencyInterceptor)
  createMultiRtb(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      vehicleIds: string[];
      startAt: string;
      endAt: string;
      acceptedInsuranceExclusions: boolean;
    },
  ) {
    return this.multiRtbService.createMultiCarRtb(userId ?? 'user-renter-001', body);
  }

  @Post('bookings/multi-rtb/:groupId/approve/:bookingId')
  @HttpCode(200)
  approveMultiRtb(
    @Param('groupId') groupId: string,
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') ownerId?: string,
  ) {
    return this.multiRtbService.approveMultiRtbBooking(
      groupId,
      bookingId,
      ownerId ?? 'user-owner-001',
    );
  }

  @Post('pricing/packages')
  @HttpCode(200)
  quotePackage(
    @Body() body: { vehicleId: string; packageType: 'PACKAGE_12H' | 'MONTHLY_SIMPLE'; months?: number },
  ) {
    return this.multiRtbService.quotePackage(body);
  }

  @Post('fines/support-pilot/claim')
  submitFineSupportClaim(
    @Body()
    body: {
      fineId: string;
      requestedSupportVnd: number;
      ocrPlateSuggestion?: string;
      ocrViolationAtSuggestion?: string;
    },
  ) {
    return this.fineSupportPilotService.submitSupportClaim(body);
  }
}
