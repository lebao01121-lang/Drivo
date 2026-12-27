import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { CityCodeV2, EmptyLegMatchingMode } from '../../common/domain.enums';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import {
  PassengerManifestEntry,
  YellowPlateTransportService,
} from './yellow-plate-transport.service';

export interface EmptyLegListingRecord {
  emptyLegId: string;
  transportVehicleId: string;
  driverId: string;
  originCityCode: CityCodeV2;
  destinationCityCode: CityCodeV2;
  departureAt: string;
  bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY';
  matchingMode: EmptyLegMatchingMode;
  standardOutboundFareVnd: number;
  charterPriceVnd: number;
  discountPercent: number;
  status: 'AVAILABLE' | 'PENDING_OPS_CONCIERGE' | 'BOOKED';
}

export interface EmptyLegBookingRecord {
  emptyLegBookingId: string;
  emptyLegId: string;
  customerUserId: string;
  bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY';
  matchingMode: EmptyLegMatchingMode;
  status: 'PENDING_OPS_CONCIERGE' | 'CONFIRMED';
  charterPriceVnd: number;
  passengerManifest: PassengerManifestEntry[];
  electronicTransportContractRef: string;
}

@Injectable()
export class EmptyLegService {
  private readonly listings = new Map<string, EmptyLegListingRecord>();
  private readonly bookings = new Map<string, EmptyLegBookingRecord>();

  constructor(
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly transportService: YellowPlateTransportService,
  ) {
    this.seedEmptyLegDeals();
  }

  private seedEmptyLegDeals(): void {
    const seeded: EmptyLegListingRecord[] = [
      {
        emptyLegId: 'el-sgn-cxr-001',
        transportVehicleId: 'ypv-sgn-001',
        driverId: 'drv-sgn-001',
        originCityCode: 'CXR',
        destinationCityCode: 'SGN',
        departureAt: '2027-07-15T14:00:00Z',
        bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
        matchingMode: 'MANUAL_CONCIERGE_PILOT',
        standardOutboundFareVnd: 4500000,
        charterPriceVnd: 2250000,
        discountPercent: 50,
        status: 'AVAILABLE',
      },
      {
        emptyLegId: 'el-han-dad-001',
        transportVehicleId: 'ypv-han-001',
        driverId: 'drv-han-001',
        originCityCode: 'DAD',
        destinationCityCode: 'HAN',
        departureAt: '2027-07-18T09:00:00Z',
        bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
        matchingMode: 'MANUAL_CONCIERGE_PILOT',
        standardOutboundFareVnd: 6800000,
        charterPriceVnd: 3740000,
        discountPercent: 45,
        status: 'AVAILABLE',
      },
    ];
    for (const item of seeded) {
      this.listings.set(item.emptyLegId, item);
    }
  }

  listEmptyLegs(filters?: { originCityCode?: string; destinationCityCode?: string }): EmptyLegListingRecord[] {
    const mode = this.featureFlagsService.getFeatureFlags().emptyLegMode;
    return Array.from(this.listings.values())
      .map((l) => ({ ...l, matchingMode: mode }))
      .filter((l) =>
        filters?.originCityCode ? l.originCityCode === filters.originCityCode : true,
      )
      .filter((l) =>
        filters?.destinationCityCode ? l.destinationCityCode === filters.destinationCityCode : true,
      );
  }

  createEmptyLegListing(input: {
    transportVehicleId: string;
    driverId: string;
    originCityCode: CityCodeV2;
    destinationCityCode: CityCodeV2;
    departureAt: string;
    standardOutboundFareVnd: number;
    charterPriceVnd: number;
  }): EmptyLegListingRecord {
    if (!this.featureFlagsService.isEnabled('flag_v20_empty_leg_charter')) {
      throw new ForbiddenException({
        code: 'EMPTY_LEG_FLAG_DISABLED',
        message: 'Feature flag flag_v20_empty_leg_charter is disabled.',
      });
    }

    // Enforce Yellow-Plate ND 158/2024 compliance
    this.transportService.assertVehicleCompliant(input.transportVehicleId);
    this.transportService.getDriverById(input.driverId);

    const std = Math.round(input.standardOutboundFareVnd);
    const charter = Math.round(input.charterPriceVnd);
    const discountPercent = std > 0 ? Math.max(0, Math.round(((std - charter) / std) * 100)) : 0;
    const mode = this.featureFlagsService.getFeatureFlags().emptyLegMode;

    const record: EmptyLegListingRecord = {
      emptyLegId: `el-${randomUUID().slice(0, 8)}`,
      transportVehicleId: input.transportVehicleId,
      driverId: input.driverId,
      originCityCode: input.originCityCode,
      destinationCityCode: input.destinationCityCode,
      departureAt: input.departureAt,
      bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
      matchingMode: mode,
      standardOutboundFareVnd: std,
      charterPriceVnd: charter,
      discountPercent,
      status: 'AVAILABLE',
    };
    this.listings.set(record.emptyLegId, record);
    return record;
  }

  bookEmptyLeg(
    customerUserId: string,
    emptyLegId: string,
    input: {
      bookingMode: string;
      pooledWithOtherRenters?: boolean;
      singleSeatCount?: number | null;
      selfDriveDropOffAtDestinationLot?: boolean;
      passengerManifest: PassengerManifestEntry[];
    },
  ): EmptyLegBookingRecord {
    if (!this.featureFlagsService.isEnabled('flag_v20_empty_leg_charter')) {
      throw new ForbiddenException({
        code: 'EMPTY_LEG_FLAG_DISABLED',
        message: 'Feature flag flag_v20_empty_leg_charter is disabled.',
      });
    }

    // ZERO-TOLERANCE INVARIANT (5): WHOLE_VEHICLE_CHARTER_ONLY — ZERO single-seat, ZERO pooling, ZERO self-drive drop-off!
    if (input.bookingMode !== 'WHOLE_VEHICLE_CHARTER_ONLY') {
      throw new BadRequestException({
        code: 'EMPTY_LEG_WHOLE_VEHICLE_ONLY',
        message:
          'Empty-Leg strictly requires booking_mode = WHOLE_VEHICLE_CHARTER_ONLY. Single-seat sales or shared rides are forbidden per ND 158/2024.',
      });
    }
    if (
      input.pooledWithOtherRenters === true ||
      (input.singleSeatCount !== undefined && input.singleSeatCount !== null)
    ) {
      throw new BadRequestException({
        code: 'EMPTY_LEG_SINGLE_SEAT_POOLING_FORBIDDEN',
        message: 'Single-seat booking or multi-renter pooling is strictly forbidden on Empty-Leg.',
      });
    }
    if (input.selfDriveDropOffAtDestinationLot === true) {
      throw new BadRequestException({
        code: 'EMPTY_LEG_SELF_DRIVE_DROPOFF_FORBIDDEN',
        message: 'Self-drive drop-off at destination lot is not allowed on Empty-Leg; Yellow-Plate chauffeur charter only.',
      });
    }
    if (!Array.isArray(input.passengerManifest) || input.passengerManifest.length === 0) {
      throw new BadRequestException({
        code: 'PASSENGER_MANIFEST_REQUIRED',
        message: 'Passenger Manifest is mandatory for Empty-Leg whole-vehicle charter.',
      });
    }

    const listing = this.listings.get(emptyLegId);
    if (!listing) {
      throw new NotFoundException({
        code: 'EMPTY_LEG_NOT_FOUND',
        message: `Empty-Leg listing ${emptyLegId} not found.`,
      });
    }
    if (listing.status !== 'AVAILABLE') {
      throw new BadRequestException({
        code: 'EMPTY_LEG_NOT_AVAILABLE',
        message: `Empty-Leg ${emptyLegId} is currently ${listing.status}.`,
      });
    }

    // Re-verify Yellow-Plate ND 158/2024 compliance before booking
    this.transportService.assertVehicleCompliant(listing.transportVehicleId);

    const matchingMode = this.featureFlagsService.getFeatureFlags().emptyLegMode;
    const isAutoMatch = matchingMode === 'AUTO_MATCH';
    listing.matchingMode = matchingMode;
    listing.status = isAutoMatch ? 'BOOKED' : 'PENDING_OPS_CONCIERGE';

    const bookingId = `elb-${randomUUID().slice(0, 8)}`;
    const record: EmptyLegBookingRecord = {
      emptyLegBookingId: bookingId,
      emptyLegId: listing.emptyLegId,
      customerUserId,
      bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
      matchingMode,
      status: isAutoMatch ? 'CONFIRMED' : 'PENDING_OPS_CONCIERGE',
      charterPriceVnd: listing.charterPriceVnd,
      passengerManifest: input.passengerManifest,
      electronicTransportContractRef: `DRIVO-EL-EC-${bookingId.toUpperCase()}`,
    };
    this.bookings.set(listing.emptyLegId, record);
    return record;
  }

  opsApproveEmptyLeg(emptyLegId: string): EmptyLegBookingRecord {
    const listing = this.listings.get(emptyLegId);
    const booking = this.bookings.get(emptyLegId);
    if (!listing || !booking) {
      throw new NotFoundException({
        code: 'EMPTY_LEG_BOOKING_NOT_FOUND',
        message: `Pending Empty-Leg concierge booking for ${emptyLegId} not found.`,
      });
    }
    listing.status = 'BOOKED';
    booking.status = 'CONFIRMED';
    return booking;
  }
}
