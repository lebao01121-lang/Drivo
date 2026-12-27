import { Body, Controller, Get, Headers, HttpCode, Param, Post, Query } from '@nestjs/common';
import { CityCodeV2 } from '../../common/domain.enums';
import { EmptyLegService } from './empty-leg.service';
import { RfqBiddingService } from './rfq-bidding.service';
import {
  PassengerManifestEntry,
  YellowPlateTransportService,
} from './yellow-plate-transport.service';

@Controller('transport')
export class YellowPlateTransportController {
  constructor(
    private readonly transportService: YellowPlateTransportService,
    private readonly emptyLegService: EmptyLegService,
    private readonly rfqBiddingService: RfqBiddingService,
  ) {}

  @Get('enterprises')
  listEnterprises() {
    return this.transportService.listEnterprises();
  }

  @Post('enterprises')
  registerEnterprise(
    @Body()
    body: {
      legalName: string;
      taxCodeMst: string;
      transportBusinessLicenseNo: string;
      licenseExpiresAt: string;
      cityCode: CityCodeV2;
    },
  ) {
    return this.transportService.registerEnterprise(body);
  }

  @Get('vehicles')
  listVehicles(@Query('cityCode') cityCode?: CityCodeV2) {
    return this.transportService.listVehicles(cityCode);
  }

  @Post('vehicles')
  registerVehicle(
    @Body()
    body: {
      enterpriseId: string;
      title: string;
      licensePlate: string;
      plateColor: 'YELLOW' | 'WHITE';
      seats: number;
      cityCode: CityCodeV2;
      contractBadgeNumber: string;
      contractBadgeExpiresAt: string;
      commercialInspectionExpiresAt: string;
      passengerInsuranceExpiresAt: string;
      dailyChauffeurRateVnd: number;
    },
  ) {
    return this.transportService.registerYellowPlateVehicle(body);
  }

  @Get('drivers')
  listDrivers() {
    return this.transportService.listDrivers();
  }

  @Post('drivers')
  registerDriver(
    @Body()
    body: {
      enterpriseId: string;
      fullName: string;
      licenseClass: 'B' | 'B2' | 'C1' | 'C' | 'D1' | 'D2' | 'D';
      licenseNumber: string;
      continuousDrivingMinutesToday?: number;
      totalDrivingMinutesToday?: number;
    },
  ) {
    return this.transportService.registerDriver(body);
  }

  @Post('drivers/:driverId/driving-hours-check')
  @HttpCode(200)
  checkDrivingHours(
    @Param('driverId') driverId: string,
    @Body() body: { proposedTripDurationMinutes: number },
  ) {
    return this.transportService.checkDrivingHours(driverId, body.proposedTripDurationMinutes);
  }

  @Get('chauffeur/bookings')
  listChauffeurBookings() {
    return this.transportService.listChauffeurBookings();
  }

  @Post('chauffeur/bookings')
  createChauffeurBooking(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      transportVehicleId: string;
      driverId: string;
      pickupLocation: string;
      dropoffLocation: string;
      startAt: string;
      estimatedDurationMinutes: number;
      passengerManifest: PassengerManifestEntry[];
    },
  ) {
    return this.transportService.createChauffeurBooking(userId ?? 'user-renter-001', body);
  }

  @Post('chauffeur/bookings/:bookingId/dispatch-status')
  @HttpCode(200)
  updateDispatchStatus(
    @Param('bookingId') bookingId: string,
    @Body() body: { status: 'EN_ROUTE_PICKUP' | 'IN_TRIP' | 'COMPLETED' },
  ) {
    return this.transportService.updateDispatchStatus(bookingId, body.status);
  }

  @Post('jobs/compliance-expiry-scan')
  @HttpCode(200)
  runComplianceExpiryScan() {
    return this.transportService.runComplianceExpiryScan();
  }

  @Get('empty-legs')
  listEmptyLegs(
    @Query('originCityCode') originCityCode?: string,
    @Query('destinationCityCode') destinationCityCode?: string,
  ) {
    return this.emptyLegService.listEmptyLegs({ originCityCode, destinationCityCode });
  }

  @Post('empty-legs')
  createEmptyLeg(
    @Body()
    body: {
      transportVehicleId: string;
      driverId: string;
      originCityCode: CityCodeV2;
      destinationCityCode: CityCodeV2;
      departureAt: string;
      standardOutboundFareVnd: number;
      charterPriceVnd: number;
    },
  ) {
    return this.emptyLegService.createEmptyLegListing(body);
  }

  @Post('empty-legs/:emptyLegId/book')
  bookEmptyLeg(
    @Headers('x-user-id') userId: string | undefined,
    @Param('emptyLegId') emptyLegId: string,
    @Body()
    body: {
      bookingMode: string;
      pooledWithOtherRenters?: boolean;
      singleSeatCount?: number | null;
      selfDriveDropOffAtDestinationLot?: boolean;
      passengerManifest: PassengerManifestEntry[];
    },
  ) {
    return this.emptyLegService.bookEmptyLeg(userId ?? 'user-renter-001', emptyLegId, body);
  }

  @Post('empty-legs/:emptyLegId/ops-approve')
  @HttpCode(200)
  opsApproveEmptyLeg(@Param('emptyLegId') emptyLegId: string) {
    return this.emptyLegService.opsApproveEmptyLeg(emptyLegId);
  }

  @Get('rfqs')
  listRfqs() {
    return this.rfqBiddingService.listRfqs();
  }

  @Post('rfqs')
  createRfq(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      eventType: 'MULTI_STOP' | 'WEDDING' | 'CORPORATE_EVENT';
      cityCode: CityCodeV2;
      itineraryStops: string[];
      startAt: string;
      endAt: string;
      passengerCount: number;
      notes?: string;
    },
  ) {
    return this.rfqBiddingService.createRfq(userId ?? 'user-renter-001', body);
  }

  @Post('rfqs/:rfqId/bids')
  submitRfqBid(
    @Param('rfqId') rfqId: string,
    @Body()
    body: {
      enterpriseId: string;
      transportVehicleId: string;
      driverId: string;
      allInQuoteVnd: number;
      ttlMinutes?: number;
      inclusionsNote?: string;
    },
  ) {
    return this.rfqBiddingService.submitBid(rfqId, body);
  }

  @Post('rfqs/:rfqId/bids/:bidId/select')
  @HttpCode(200)
  selectRfqBid(
    @Headers('x-user-id') userId: string | undefined,
    @Param('rfqId') rfqId: string,
    @Param('bidId') bidId: string,
    @Body() body: { passengerManifest: PassengerManifestEntry[] },
  ) {
    return this.rfqBiddingService.selectBid(userId ?? 'user-renter-001', rfqId, bidId, body);
  }
}
