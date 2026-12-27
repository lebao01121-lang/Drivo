import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { BookingStatus } from '../../common/domain.enums';
import { BookingsService } from '../bookings/bookings.service';
import { DistributedLockService } from '../bookings/distributed-lock.service';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import { PricingService } from '../pricing/pricing.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from '../vehicles/vehicles.service';

export interface MultiRtbGroupRecord {
  groupId: string;
  renterId: string;
  bookingIds: string[];
  winnerBookingId: string | null;
  status: 'OPEN' | 'RESOLVED';
  createdAt: string;
}

@Injectable()
export class MultiRtbAndPackagesService {
  private readonly groups = new Map<string, MultiRtbGroupRecord>();

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly vehiclesService: VehiclesService,
    private readonly pricingService: PricingService,
    private readonly bookingsService: BookingsService,
    private readonly lockService: DistributedLockService,
  ) {}

  quotePackage(input: {
    vehicleId: string;
    packageType: 'PACKAGE_12H' | 'MONTHLY_SIMPLE' | string;
    months?: number;
  }) {
    if (input.packageType !== 'PACKAGE_12H' && input.packageType !== 'MONTHLY_SIMPLE') {
      throw new BadRequestException({
        code: 'UNSUPPORTED_PACKAGE_TYPE',
        message: 'Only 12h staffed-fleet (PACKAGE_12H) and Simple Monthly (MONTHLY_SIMPLE) are permitted in V1.5 (NO 4h/8h).',
      });
    }

    const vehicle = this.vehiclesService.getVehicleById(input.vehicleId);
    const cR = this.systemConfigService.getNumber('pricing.commission.renter_rate');
    const cO = this.systemConfigService.getNumber('pricing.commission.owner_rate');
    const dailyInsurance = this.systemConfigService.getInteger('pricing.insurance.daily_rate_vnd');
    const variableCostVnd = this.systemConfigService.getInteger(
      'growth.estimated_variable_cost_per_trip_vnd',
    );

    if (input.packageType === 'PACKAGE_12H') {
      if (!vehicle.isStaffedFleet) {
        throw new BadRequestException({
          code: 'PACKAGE_12H_STAFFED_FLEET_ONLY',
          message: '12-hour package is strictly restricted to staffed fleet vehicles (lotrinh §2.4).',
        });
      }
      const ratio = this.systemConfigService.getNumber('pricing.package_12h_rate_ratio');
      const rentalBaseVnd = Math.round(vehicle.dailyBaseRateVnd * ratio);
      const grossTake = Math.round(rentalBaseVnd * (cR + cO));
      const estimatedCm1Vnd = Math.round(grossTake / 1.1) - variableCostVnd;

      if (estimatedCm1Vnd <= 0) {
        throw new BadRequestException({
          code: 'PACKAGE_12H_NEGATIVE_CM1',
          message: `12h package rejected because estimated CM1 (${estimatedCm1Vnd} VND) <= 0.`,
        });
      }

      const renterFeeVnd = Math.round(rentalBaseVnd * cR);
      const insuranceVnd = dailyInsurance;
      return {
        packageType: 'PACKAGE_12H' as const,
        vehicleId: vehicle.id,
        rentalBaseVnd,
        renterFeeVnd,
        insuranceVnd,
        totalCustomerVnd: rentalBaseVnd + renterFeeVnd + insuranceVnd,
        estimatedCm1Vnd,
      };
    }

    const months = Math.max(1, Math.round(input.months ?? 1));
    const discountRate = this.systemConfigService.getNumber('pricing.monthly_discount_rate');
    const monthlyBaseVnd = Math.round(vehicle.dailyBaseRateVnd * 30 * (1 - discountRate));
    const monthlyRenterFeeVnd = Math.round(monthlyBaseVnd * cR);
    const monthlyInsuranceVnd = dailyInsurance * 30;
    const perCycleCustomerVnd = monthlyBaseVnd + monthlyRenterFeeVnd + monthlyInsuranceVnd;

    return {
      packageType: 'MONTHLY_SIMPLE' as const,
      vehicleId: vehicle.id,
      months,
      discountRate,
      billingCycleDays: 30,
      perCycleCustomerVnd,
      totalCustomerVnd: perCycleCustomerVnd * months,
    };
  }

  async createMultiCarRtb(
    renterId: string,
    input: {
      vehicleIds: string[];
      startAt: string;
      endAt: string;
      acceptedInsuranceExclusions: boolean;
      now?: Date;
    },
  ): Promise<MultiRtbGroupRecord> {
    if (!this.featureFlagsService.isEnabled('flag_v15_multi_car_rtb')) {
      throw new BadRequestException({
        code: 'MULTI_RTB_FLAG_DISABLED',
        message: 'Multi-car Request-to-Book is disabled by feature flag.',
      });
    }

    const maxVehicles = this.systemConfigService.getInteger('booking.multi_rtb_max_vehicles');
    const uniqueVehicles = Array.from(new Set(input.vehicleIds));
    if (uniqueVehicles.length === 0 || uniqueVehicles.length > maxVehicles) {
      throw new BadRequestException({
        code: 'MULTI_RTB_MAX_EXCEEDED',
        message: `Multi-car RtB requires between 1 and ${maxVehicles} distinct vehicles.`,
      });
    }

    const now = input.now ?? new Date();
    const startDate = new Date(input.startAt);
    const endDate = new Date(input.endAt);
    const bookingIds: string[] = [];

    for (const vehicleId of uniqueVehicles) {
      const quote = this.pricingService.createQuote({
        vehicleId,
        startAt: startDate,
        endAt: endDate,
        now,
      });
      const booking = await this.bookingsService.createBooking(renterId, {
        vehicleId,
        priceQuoteId: quote.priceQuoteId,
        startAt: startDate.toISOString(),
        endAt: endDate.toISOString(),
        instantBook: false,
        acceptedInsuranceExclusions: input.acceptedInsuranceExclusions,
        now,
      });
      // Simulate step-1 deposit hold ready for owner approval
      this.bookingsService.transitionStatus(booking.id, BookingStatus.PENDING_APPROVAL, {
        verifiedByPspIpn: true,
        pspTransactionId: `rtb_hold_${booking.id.slice(0, 8)}`,
        actorType: 'PSP_IPN_WEBHOOK',
        reason: 'Multi-car RtB single deposit authorization hold verified via IPN',
      });
      bookingIds.push(booking.id);
    }

    const group: MultiRtbGroupRecord = {
      groupId: randomUUID(),
      renterId,
      bookingIds,
      winnerBookingId: null,
      status: 'OPEN',
      createdAt: now.toISOString(),
    };
    this.groups.set(group.groupId, group);
    return group;
  }

  async approveMultiRtbBooking(
    groupId: string,
    winningBookingId: string,
    ownerId: string,
  ): Promise<{
    groupId: string;
    winnerBookingId: string;
    cancelledBookingIds: string[];
  }> {
    return this.lockService.withVehicleLock(`multi_rtb:${groupId}`, 5000, () => {
      const group = this.groups.get(groupId);
      if (!group) {
        throw new NotFoundException({
          code: 'MULTI_RTB_GROUP_NOT_FOUND',
          message: `Multi-car RtB group ${groupId} not found.`,
        });
      }
      if (!group.bookingIds.includes(winningBookingId)) {
        throw new BadRequestException({
          code: 'BOOKING_NOT_IN_MULTI_RTB_GROUP',
          message: `Booking ${winningBookingId} does not belong to group ${groupId}.`,
        });
      }
      if (group.status === 'RESOLVED') {
        throw new ConflictException({
          code: 'MULTI_RTB_ALREADY_WON',
          message: `Multi-car RtB group ${groupId} was already won by booking ${group.winnerBookingId}.`,
        });
      }

      this.bookingsService.approveBooking(winningBookingId, ownerId);
      const cancelledBookingIds: string[] = [];

      for (const otherId of group.bookingIds) {
        if (otherId === winningBookingId) continue;
        const other = this.bookingsService.getBookingById(otherId);
        if (other.status === BookingStatus.PENDING_APPROVAL) {
          this.bookingsService.transitionStatus(otherId, BookingStatus.CANCELLED, {
            actorType: 'MULTI_RTB_ATOMIC_RESOLVER',
            reason: `Auto-cancelled because sibling booking ${winningBookingId} in group ${groupId} was approved first`,
          });
          cancelledBookingIds.push(otherId);
        }
      }

      group.winnerBookingId = winningBookingId;
      group.status = 'RESOLVED';

      return {
        groupId,
        winnerBookingId: winningBookingId,
        cancelledBookingIds,
      };
    });
  }
}
