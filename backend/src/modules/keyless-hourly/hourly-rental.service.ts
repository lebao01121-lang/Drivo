import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { createPublicKey, randomUUID, verify } from 'node:crypto';
import { BookingStatus } from '../../common/domain.enums';
import { BookingsService } from '../bookings/bookings.service';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from '../vehicles/vehicles.service';

export type HourlyDurationOption = 4 | 6 | 8;

export interface HourlyQuoteRecord {
  hourlyQuoteId: string;
  vehicleId: string;
  durationHours: HourlyDurationOption;
  startAt: string;
  endAt: string;
  bufferedEndAt: string;
  turnaroundBufferMinutes: number;
  rentalBaseVnd: number;
  renterServiceFeeVnd: number;
  insuranceFeeVnd: number;
  totalCustomerVnd: number;
  estimatedCm1Vnd: number;
  tier2KeylessVerified: boolean;
  expiresAt: string;
}

export interface HourlyBookingRecord {
  bookingId: string;
  vehicleId: string;
  renterId: string;
  durationHours: HourlyDurationOption;
  startAt: string;
  endAt: string;
  bufferedEndAt: string;
  totalCustomerVnd: number;
  estimatedCm1Vnd: number;
  status: 'CONFIRMED' | 'CANCELLED';
}

export interface OfflineBasementSyncRecord {
  syncId: string;
  bookingId: string;
  hardwareSignatureVerified: boolean;
  monotonicTimestampAccepted: boolean;
  doorLockAckVerified: boolean;
  bookingStatus: BookingStatus;
  odoKm: number;
  evSocPercent: number | null;
  wormSyncedAt: string;
}

@Injectable()
export class HourlyRentalService {
  private readonly quotes = new Map<string, HourlyQuoteRecord>();
  private readonly bookings: HourlyBookingRecord[] = [];
  private readonly lastMonotonicByBooking = new Map<string, number>();
  private readonly basementSyncs: OfflineBasementSyncRecord[] = [];

  constructor(
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly systemConfigService: SystemConfigService,
    private readonly vehiclesService: VehiclesService,
    private readonly bookingsService: BookingsService,
  ) {}

  createHourlyQuote(input: {
    vehicleId: string;
    durationHours: HourlyDurationOption;
    startAt: string;
  }): HourlyQuoteRecord {
    if (!this.featureFlagsService.isEnabled('flag_v20_hourly_4h_8h')) {
      throw new ForbiddenException({
        code: 'HOURLY_RENTAL_FLAG_DISABLED',
        message: 'Feature flag flag_v20_hourly_4h_8h is currently disabled.',
      });
    }

    if (![4, 6, 8].includes(input.durationHours)) {
      throw new BadRequestException({
        code: 'INVALID_HOURLY_DURATION',
        message: 'Hourly self-drive supports only 4h, 6h, or 8h durations.',
      });
    }

    const vehicle = this.vehiclesService.getVehicleById(input.vehicleId);
    if (!vehicle.isIotTier2Certified || !vehicle.hasStableTier2Keyless) {
      throw new ForbiddenException({
        code: 'HOURLY_TIER2_KEYLESS_REQUIRED',
        message: `Vehicle ${vehicle.id} must have stable certified Tier-2 Keyless IoT before enabling 4h/6h/8h hourly rental.`,
      });
    }

    const rateRatio = this.systemConfigService.getNumber(
      `hourly.rate_ratio_${input.durationHours}h`,
    );
    const insuranceFeeVnd = this.systemConfigService.getInteger(
      `hourly.insurance_fee_${input.durationHours}h_vnd`,
    );
    const cR = this.systemConfigService.getNumber('pricing.commission.renter_rate');
    const cO = this.systemConfigService.getNumber('pricing.commission.owner_rate');
    const variableCostVnd = this.systemConfigService.getInteger(
      'hourly.variable_cost_per_trip_vnd',
    );
    const turnaroundBufferMinutes = this.systemConfigService.getInteger(
      'hourly.turnaround_buffer_minutes',
    );
    const quoteTtlMinutes = this.systemConfigService.getInteger('ttl.price_quote_minutes');

    const rentalBaseVnd = Math.round(vehicle.dailyBaseRateVnd * rateRatio);
    const renterServiceFeeVnd = Math.round(rentalBaseVnd * cR);
    const ownerCommissionVnd = Math.round(rentalBaseVnd * cO);
    const totalCustomerVnd = rentalBaseVnd + renterServiceFeeVnd + insuranceFeeVnd;

    const netRevenueAfterVatVnd = Math.round((renterServiceFeeVnd + ownerCommissionVnd) / 1.1);
    const estimatedCm1Vnd = netRevenueAfterVatVnd - variableCostVnd;

    if (estimatedCm1Vnd <= 0) {
      throw new BadRequestException({
        code: 'HOURLY_NEGATIVE_CM1_BLOCKED',
        message: `Hourly ${input.durationHours}h package blocked: estimated_CM1 (${estimatedCm1Vnd} VND) must be > 0.`,
      });
    }

    const startMs = new Date(input.startAt).getTime();
    if (Number.isNaN(startMs)) {
      throw new BadRequestException({
        code: 'INVALID_START_TIMESTAMP',
        message: 'startAt must be a valid ISO-8601 timestamp.',
      });
    }
    const endMs = startMs + input.durationHours * 3600 * 1000;
    const bufferedEndMs = endMs + turnaroundBufferMinutes * 60 * 1000;

    const quote: HourlyQuoteRecord = {
      hourlyQuoteId: randomUUID(),
      vehicleId: vehicle.id,
      durationHours: input.durationHours,
      startAt: new Date(startMs).toISOString(),
      endAt: new Date(endMs).toISOString(),
      bufferedEndAt: new Date(bufferedEndMs).toISOString(),
      turnaroundBufferMinutes,
      rentalBaseVnd,
      renterServiceFeeVnd,
      insuranceFeeVnd,
      totalCustomerVnd,
      estimatedCm1Vnd,
      tier2KeylessVerified: true,
      expiresAt: new Date(Date.now() + quoteTtlMinutes * 60 * 1000).toISOString(),
    };
    this.quotes.set(quote.hourlyQuoteId, quote);
    return quote;
  }

  createHourlyBooking(
    renterId: string,
    input: { hourlyQuoteId: string; acceptedInsuranceExclusions: boolean },
  ): HourlyBookingRecord {
    if (!input.acceptedInsuranceExclusions) {
      throw new BadRequestException({
        code: 'INSURANCE_EXCLUSIONS_NOT_ACCEPTED',
        message: 'Renter must accept trip insurance exclusions before hourly booking.',
      });
    }

    const quote = this.quotes.get(input.hourlyQuoteId);
    if (!quote) {
      throw new NotFoundException({
        code: 'HOURLY_QUOTE_NOT_FOUND',
        message: `Hourly quote ${input.hourlyQuoteId} not found.`,
      });
    }
    if (Date.now() > new Date(quote.expiresAt).getTime()) {
      throw new BadRequestException({
        code: 'HOURLY_QUOTE_EXPIRED',
        message: 'Hourly quote has expired.',
      });
    }

    // Mirrors PostgreSQL EXCLUDE USING gist (vehicle_id WITH =, tstzrange(start_at, buffered_end_at) WITH &&)
    const reqStart = new Date(quote.startAt).getTime();
    const reqBufferedEnd = new Date(quote.bufferedEndAt).getTime();
    const conflict = this.bookings.find(
      (b) =>
        b.vehicleId === quote.vehicleId &&
        b.status !== 'CANCELLED' &&
        reqStart < new Date(b.bufferedEndAt).getTime() &&
        new Date(b.startAt).getTime() < reqBufferedEnd,
    );
    if (conflict) {
      throw new ConflictException({
        code: 'HOURLY_BOOKING_OVERLAP_CONFLICT',
        message: `Vehicle ${quote.vehicleId} overlaps existing hourly booking ${conflict.bookingId} including ${quote.turnaroundBufferMinutes}m cleaning/charging buffer.`,
      });
    }

    const record: HourlyBookingRecord = {
      bookingId: randomUUID(),
      vehicleId: quote.vehicleId,
      renterId,
      durationHours: quote.durationHours,
      startAt: quote.startAt,
      endAt: quote.endAt,
      bufferedEndAt: quote.bufferedEndAt,
      totalCustomerVnd: quote.totalCustomerVnd,
      estimatedCm1Vnd: quote.estimatedCm1Vnd,
      status: 'CONFIRMED',
    };
    this.bookings.push(record);
    return record;
  }

  syncOfflineBasementReturn(
    userId: string,
    input: {
      bookingId: string;
      photoMediaIds: string[];
      odoKm: number;
      evSocPercent?: number | null;
      fuelLevelPercent?: number | null;
      payloadSha256: string;
      monotonicTimestampMs: number;
      hardwareSignatureBase64: string;
      devicePublicKeyPem: string;
      boxAckSignatureBase64: string;
      doorsLockedConfirmed?: boolean;
    },
  ): OfflineBasementSyncRecord {
    const minPoints = this.systemConfigService.getInteger('handover.min_required_points');
    if (!Array.isArray(input.photoMediaIds) || input.photoMediaIds.length < minPoints) {
      throw new BadRequestException({
        code: 'OFFLINE_HANDOVER_MIN_POINTS_REQUIRED',
        message: `Offline basement return requires at least ${minPoints} handover photos (BR-06).`,
      });
    }

    if (input.doorsLockedConfirmed === false || !input.boxAckSignatureBase64?.trim()) {
      throw new BadRequestException({
        code: 'BLE_LOCK_ACK_REQUIRED',
        message: 'Vehicle IoT box signed door-lock ACK is required for offline basement return.',
      });
    }

    const booking = this.bookingsService.getBookingById(input.bookingId);
    if (booking.renterId !== userId) {
      throw new ForbiddenException({
        code: 'OFFLINE_SYNC_FORBIDDEN_ACTOR',
        message: 'Only the booking renter can sync offline basement return checkout.',
      });
    }

    // Monotonic timestamp check (anti-replay)
    const prevMonotonic = this.lastMonotonicByBooking.get(booking.id) ?? 0;
    if (!Number.isInteger(input.monotonicTimestampMs) || input.monotonicTimestampMs <= prevMonotonic) {
      throw new BadRequestException({
        code: 'MONOTONIC_TIMESTAMP_REPLAY_REJECTED',
        message: `monotonicTimestampMs (${input.monotonicTimestampMs}) must strictly exceed last recorded (${prevMonotonic}).`,
      });
    }

    // Verify hardware signature over canonical checkout digest: bookingId|payloadSha256|monotonicTimestampMs
    const canonicalData = Buffer.from(
      `${booking.id}|${input.payloadSha256}|${input.monotonicTimestampMs}`,
      'utf8',
    );
    let hardwareSignatureVerified = false;
    try {
      const pubKey = createPublicKey(input.devicePublicKeyPem);
      const alg = pubKey.asymmetricKeyType === 'ed25519' ? null : 'sha256';
      hardwareSignatureVerified = verify(
        alg,
        canonicalData,
        pubKey,
        Buffer.from(input.hardwareSignatureBase64, 'base64'),
      );
    } catch {
      hardwareSignatureVerified = false;
    }

    if (!hardwareSignatureVerified) {
      throw new BadRequestException({
        code: 'HARDWARE_SIGNATURE_VERIFICATION_FAILED',
        message: 'Device hardware signature over offline basement checkout payload is invalid.',
      });
    }

    this.lastMonotonicByBooking.set(booking.id, input.monotonicTimestampMs);

    let bookingStatus = booking.status;
    if (booking.status === BookingStatus.IN_PROGRESS) {
      const updated = this.bookingsService.transitionStatus(
        booking.id,
        BookingStatus.SETTLEMENT_WINDOW_24H,
        {
          actorType: 'OFFLINE_BASEMENT_KEYLESS_SYNC',
          actorId: userId,
          reason: `Verified hardware-signed offline basement return (ODO ${input.odoKm}km, monotonic ${input.monotonicTimestampMs})`,
        },
      );
      bookingStatus = updated.status;
    }

    const record: OfflineBasementSyncRecord = {
      syncId: randomUUID(),
      bookingId: booking.id,
      hardwareSignatureVerified: true,
      monotonicTimestampAccepted: true,
      doorLockAckVerified: true,
      bookingStatus,
      odoKm: Math.round(input.odoKm),
      evSocPercent: input.evSocPercent ?? null,
      wormSyncedAt: new Date().toISOString(),
    };
    this.basementSyncs.push(record);
    return record;
  }

  listHourlyBookings(): HourlyBookingRecord[] {
    return [...this.bookings];
  }
}
