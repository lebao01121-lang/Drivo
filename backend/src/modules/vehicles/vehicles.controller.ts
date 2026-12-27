import { Body, Controller, Get, Headers, Param, Post, Put, Query } from '@nestjs/common';
import {
  CityCodeV2,
  FuelType,
  OrganizationRole,
  TransmissionType,
  VehicleOwnershipType,
  VehicleSegment,
} from '../../common/domain.enums';
import { AuthService } from '../auth/auth.service';
import { EkycService } from '../ekyc/ekyc.service';
import { LicenseEligibilityService } from '../ekyc/license-eligibility.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from './vehicles.service';

@Controller()
export class VehiclesController {
  constructor(
    private readonly vehiclesService: VehiclesService,
    private readonly authService: AuthService,
    private readonly ekycService: EkycService,
    private readonly eligibilityService: LicenseEligibilityService,
    private readonly systemConfigService: SystemConfigService,
  ) {}

  @Post('vehicles')
  createVehicle(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      title: string;
      licensePlate: string;
      transmission: TransmissionType;
      fuelType: FuelType;
      seats: number;
      segment: VehicleSegment;
      batteryCapacityKwh?: number | null;
      dailyBaseRateVnd: number;
      exactLatitude: number;
      exactLongitude: number;
      ownershipType: VehicleOwnershipType;
      registrationDocRef: string;
      bankMortgageReceiptRef?: string | null;
      bankMortgageExpiresAt?: string | null;
      notarizedAuthorizationRef?: string | null;
      corporateLicenseRef?: string | null;
      inspectionExpiresAt: string;
      tndsInsuranceExpiresAt: string;
    },
  ) {
    const vehicle = this.vehiclesService.createVehicle(userId ?? 'user-owner-001', body);
    return this.vehiclesService.toAdminQueueItem(vehicle);
  }

  @Get('vehicles/search')
  search(
    @Query('lat') lat?: string,
    @Query('lng') lng?: string,
    @Query('radiusMeters') radiusMeters?: string,
    @Query('zoom') zoom?: string,
    @Query('cityCode') cityCode?: CityCodeV2,
    @Query('transmission') transmission?: TransmissionType,
    @Query('fuelType') fuelType?: FuelType,
    @Query('seats') seats?: string,
    @Query('maxDailyPriceVnd') maxDailyPriceVnd?: string,
    @Query('instantBookOnly') instantBookOnly?: string,
    @Query('minRangeKm') minRangeKm?: string,
    @Query('chargingPort') chargingPort?: 'CCS2' | 'TYPE2' | 'CHADEMO',
    @Query('minBatteryKwh') minBatteryKwh?: string,
  ) {
    return this.vehiclesService.searchVehicles({
      lat: lat !== undefined ? Number(lat) : undefined,
      lng: lng !== undefined ? Number(lng) : undefined,
      radiusMeters: radiusMeters !== undefined ? Number(radiusMeters) : undefined,
      zoom: zoom !== undefined ? Number(zoom) : undefined,
      cityCode,
      transmission,
      fuelType,
      seats: seats !== undefined ? Number(seats) : undefined,
      maxDailyPriceVnd: maxDailyPriceVnd !== undefined ? Number(maxDailyPriceVnd) : undefined,
      instantBookOnly: instantBookOnly === 'true',
      minRangeKm: minRangeKm !== undefined ? Number(minRangeKm) : undefined,
      chargingPort,
      minBatteryKwh: minBatteryKwh !== undefined ? Number(minBatteryKwh) : undefined,
    });
  }

  @Put('vehicles/:vehicleId/deposit-policy')
  updateDepositPolicy(
    @Param('vehicleId') vehicleId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Body() body: { allowZeroDepositOptIn: boolean; customMinDepositVnd?: number | null },
  ) {
    return this.vehiclesService.updateDepositPolicy(vehicleId, userId ?? 'user-owner-001', body);
  }

  @Get('vehicles/:vehicleId')
  getVehicleDetail(@Param('vehicleId') vehicleId: string) {
    return this.vehiclesService.getVehicleDetail(vehicleId);
  }

  @Get('vehicles/:vehicleId/eligibility')
  checkEligibility(
    @Param('vehicleId') vehicleId: string,
    @Query('expectedReturnAt') expectedReturnAt: string,
    @Headers('x-user-id') userId?: string,
  ) {
    const resolvedUserId = userId ?? 'user-renter-001';
    const user = this.authService.getUserById(resolvedUserId);
    const vehicle = this.vehiclesService.getVehicleById(vehicleId);
    const license = this.ekycService.getLicenseByUserId(resolvedUserId);

    return this.eligibilityService.evaluate({
      kycLevel: user.kycLevel,
      licenseClass: license?.licenseClass ?? null,
      isAutomaticOnly: license?.isAutomaticOnly ?? false,
      licenseIssuedAt: license ? new Date(license.issuedAt) : null,
      licenseExpiresAt: license ? new Date(license.expiresAt) : null,
      holderBirthDate: license ? new Date(license.holderBirthDate) : null,
      vehicleTransmission: vehicle.transmission,
      vehicleSeats: vehicle.seats,
      vehicleSegment: vehicle.segment,
      expectedReturnDate: new Date(expectedReturnAt),
    });
  }

  @Get('vehicles/:vehicleId/calendar')
  getCalendar(@Param('vehicleId') vehicleId: string) {
    const vehicle = this.vehiclesService.getVehicleById(vehicleId);
    return {
      vehicleId: vehicle.id,
      calendarHealthScore: vehicle.calendarHealthScore,
      instantBookEligible: this.vehiclesService.isInstantBookEligible(vehicle),
      bufferMinutes: this.systemConfigService.getInteger('ttl.booking_buffer_minutes'),
      blocks: this.vehiclesService.listCalendarBlocks(vehicle.id),
      bookings: [],
    };
  }

  @Post('vehicles/:vehicleId/calendar-blocks')
  createCalendarBlock(
    @Param('vehicleId') vehicleId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      startAt: string;
      endAt: string;
      reason: 'OFF_PLATFORM_BOOKING' | 'MAINTENANCE' | 'OWNER_USE';
      note?: string;
    },
  ) {
    const actor = userId ?? 'user-owner-001';
    this.vehiclesService.assertFleetPermission(actor, vehicleId, 'CALENDAR');
    return this.vehiclesService.createCalendarBlock(vehicleId, actor, body);
  }

  @Put('vehicles/:vehicleId/pricing-presets')
  updatePricingPresets(
    @Param('vehicleId') vehicleId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      weekdayDailyRateVnd: number;
      weekendDailyRateVnd: number;
      holidayDailyRateVnd: number;
    },
  ) {
    return this.vehiclesService.updatePricingPresets(vehicleId, userId ?? 'user-owner-001', body);
  }

  @Get('vehicles/:vehicleId/damage-logs')
  listDamageLogs(@Param('vehicleId') vehicleId: string) {
    return this.vehiclesService.listDamageLogs(vehicleId);
  }

  @Get('owner/vehicles/:vehicleId/maintenance')
  getMaintenance(
    @Param('vehicleId') vehicleId: string,
    @Headers('x-user-id') userId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    if (userId || adminRole) {
      const vehicle = this.vehiclesService.getVehicleById(vehicleId);
      this.authService.assertResourceAccess(userId, [vehicle.ownerId], adminRole);
    }
    return this.vehiclesService.getMaintenanceStatus(vehicleId);
  }

  @Post('owner/vehicles/:vehicleId/maintenance')
  recordMaintenance(
    @Param('vehicleId') vehicleId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Headers('x-admin-role') adminRole: string | undefined,
    @Body() body: { currentOdoKm: number; servicedAt: string },
  ) {
    if (userId || adminRole) {
      const vehicle = this.vehiclesService.getVehicleById(vehicleId);
      this.authService.assertResourceAccess(userId, [vehicle.ownerId], adminRole);
    }
    return this.vehiclesService.recordMaintenance(vehicleId, body);
  }

  @Post('organizations')
  createOrganization(
    @Headers('x-user-id') userId: string | undefined,
    @Body() body: { name: string },
  ) {
    return this.vehiclesService.createOrganization(userId ?? 'user-owner-001', body.name);
  }

  @Post('organizations/:orgId/members')
  addOrganizationMember(
    @Param('orgId') orgId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Body() body: { userId: string; role: OrganizationRole },
  ) {
    return this.vehiclesService.addOrganizationMember(
      orgId,
      userId ?? 'user-owner-001',
      body.userId,
      body.role,
    );
  }
}
