import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { PricingService } from '../pricing/pricing.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from '../vehicles/vehicles.service';

export type OfferStatus = 'OFFER_SENT' | 'ACCEPTED' | 'COUNTERED' | 'REJECTED' | 'EXPIRED';

export interface OfferRecord {
  offerId: string;
  vehicleId: string;
  renterId: string;
  ownerId: string;
  startAt: string;
  endAt: string;
  rentalDays: number;
  proposedDailyRateVnd: number;
  counterDailyRateVnd: number | null;
  status: OfferStatus;
  priceQuoteId: string | null;
  expiresAt: string;
  createdAt: string;
}

@Injectable()
export class OfferService {
  private readonly offers = new Map<string, OfferRecord>();

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly vehiclesService: VehiclesService,
    private readonly pricingService: PricingService,
  ) {}

  createOffer(
    renterId: string,
    input: {
      vehicleId: string;
      startAt: string;
      endAt: string;
      proposedDailyRateVnd: number;
      isHolidayPeriod?: boolean;
      now?: Date;
    },
  ): OfferRecord {
    const now = input.now ?? new Date();
    const startDate = new Date(input.startAt);
    const endDate = new Date(input.endAt);
    if (endDate.getTime() <= startDate.getTime()) {
      throw new BadRequestException({ code: 'INVALID_OFFER_DATES', message: 'endAt must be after startAt.' });
    }

    const minDays = this.systemConfigService.getInteger('offer.min_rental_days');
    const rentalDays = Math.ceil((endDate.getTime() - startDate.getTime()) / (24 * 3600 * 1000));
    if (rentalDays < minDays) {
      throw new BadRequestException({
        code: 'OFFER_MIN_DAYS_NOT_MET',
        message: `Make an Offer is only allowed for rentals >= ${minDays} days.`,
      });
    }

    if (input.isHolidayPeriod) {
      throw new BadRequestException({
        code: 'OFFER_BLOCKED_ON_HOLIDAY',
        message: 'Make an Offer is disabled during holiday/peak periods.',
      });
    }

    // Weekday start check (Mon=1 .. Fri=5 in UTC+7)
    const ictDay = new Date(startDate.getTime() + 7 * 3600 * 1000).getUTCDay();
    if (ictDay === 0 || ictDay === 6) {
      throw new BadRequestException({
        code: 'OFFER_WEEKDAYS_ONLY',
        message: 'Make an Offer is only enabled for weekday starts (Mon–Fri).',
      });
    }

    const vehicle = this.vehiclesService.getVehicleById(input.vehicleId);
    const proposed = Math.round(input.proposedDailyRateVnd);
    const ttlHours = this.systemConfigService.getInteger('offer.ttl_hours');

    let status: OfferStatus = 'OFFER_SENT';
    let priceQuoteId: string | null = null;

    if (proposed < vehicle.hiddenMinOfferRateVnd) {
      status = 'REJECTED';
    } else if (proposed >= vehicle.hiddenAutoAcceptOfferRateVnd) {
      status = 'ACCEPTED';
      const quote = this.pricingService.createQuote({
        vehicleId: vehicle.id,
        startAt: startDate,
        endAt: endDate,
        overrideDailyBaseRateVnd: proposed,
        now,
      });
      priceQuoteId = quote.priceQuoteId;
    }

    const record: OfferRecord = {
      offerId: randomUUID(),
      vehicleId: vehicle.id,
      renterId,
      ownerId: vehicle.ownerId,
      startAt: startDate.toISOString(),
      endAt: endDate.toISOString(),
      rentalDays,
      proposedDailyRateVnd: proposed,
      counterDailyRateVnd: null,
      status,
      priceQuoteId,
      expiresAt: new Date(now.getTime() + ttlHours * 3600 * 1000).toISOString(),
      createdAt: now.toISOString(),
    };
    this.offers.set(record.offerId, record);
    return record;
  }

  respondOffer(
    offerId: string,
    input: {
      action: 'ACCEPT' | 'COUNTER' | 'REJECT';
      counterDailyRateVnd?: number;
      now?: Date;
    },
  ): OfferRecord {
    const rec = this.offers.get(offerId);
    if (!rec) {
      throw new NotFoundException({ code: 'OFFER_NOT_FOUND', message: `Offer ${offerId} not found.` });
    }
    const now = input.now ?? new Date();
    if (new Date(rec.expiresAt).getTime() <= now.getTime()) {
      rec.status = 'EXPIRED';
      throw new BadRequestException({ code: 'OFFER_EXPIRED', message: 'Offer has expired.' });
    }

    if (input.action === 'REJECT') {
      rec.status = 'REJECTED';
      return rec;
    }

    if (input.action === 'COUNTER') {
      if (!input.counterDailyRateVnd) {
        throw new BadRequestException({
          code: 'COUNTER_RATE_REQUIRED',
          message: 'counterDailyRateVnd is required when countering.',
        });
      }
      rec.counterDailyRateVnd = Math.round(input.counterDailyRateVnd);
      rec.status = 'COUNTERED';
      return rec;
    }

    const agreedRate = rec.counterDailyRateVnd ?? rec.proposedDailyRateVnd;
    const quote = this.pricingService.createQuote({
      vehicleId: rec.vehicleId,
      startAt: new Date(rec.startAt),
      endAt: new Date(rec.endAt),
      overrideDailyBaseRateVnd: agreedRate,
      now,
    });
    rec.status = 'ACCEPTED';
    rec.priceQuoteId = quote.priceQuoteId;
    return rec;
  }
}
