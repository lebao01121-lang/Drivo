import { BadRequestException, Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { BookingStatus, FuelType, HandoverType } from '../../common/domain.enums';
import { BookingsService } from '../bookings/bookings.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from '../vehicles/vehicles.service';

export interface HandoverInput {
  bookingId: string;
  handoverType: HandoverType;
  photoMediaIds: string[];
  videoMediaId?: string | null;
  odoKm: number;
  fuelLevelPercent?: number | null;
  missingFuelLiters?: number;
  evSocPercent?: number | null;
  faceCheckPassed: boolean;
  actualReturnAt?: string | null;
  cleaningFeeVnd?: number;
  etcTollsVnd?: number;
  hasDispute?: boolean;
  disputeReason?: string | null;
}

export interface HandoverRecord {
  handoverId: string;
  bookingId: string;
  handoverType: HandoverType;
  photoMediaIds: string[];
  videoMediaId: string | null;
  odoKm: number;
  fuelLevelPercent: number | null;
  evSocPercent: number | null;
  faceCheckPassed: boolean;
  overKmFeeVnd: number;
  lateFeeVnd: number;
  fuelFeeVnd: number;
  evBatteryFeeVnd: number;
  totalSurchargeVnd: number;
  depositRefundNowVnd: number;
  fineHold30dVnd: number;
  serverTimestamp: string;
}

@Injectable()
export class HandoverService {
  private readonly reports = new Map<string, HandoverRecord[]>();

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly bookingsService: BookingsService,
    private readonly vehiclesService: VehiclesService,
  ) {}

  submitHandover(input: HandoverInput) {
    const minPoints = this.systemConfigService.getInteger('handover.min_required_points');
    if (!Array.isArray(input.photoMediaIds) || input.photoMediaIds.length < minPoints) {
      throw new BadRequestException({
        code: 'HANDOVER_MIN_POINTS_REQUIRED',
        message: `At least ${minPoints} guided handover photo checkpoints are required (BR-06).`,
      });
    }

    const booking = this.bookingsService.getBookingById(input.bookingId);
    const vehicle = this.vehiclesService.getVehicleById(booking.vehicleId);
    const serverTimestamp = new Date().toISOString();

    if (input.handoverType === HandoverType.CHECK_IN) {
      if (!input.faceCheckPassed) {
        throw new BadRequestException({
          code: 'FACE_CHECK_REQUIRED',
          message: 'Live renter face-check against eKYC profile is mandatory at Check-in.',
        });
      }

      const updated = this.bookingsService.transitionStatus(booking.id, BookingStatus.IN_PROGRESS, {
        actorType: 'OWNER_HANDOVER',
        reason: `Check-in completed with ${input.photoMediaIds.length} points & face-check verified`,
      });

      const record: HandoverRecord = {
        handoverId: randomUUID(),
        bookingId: booking.id,
        handoverType: HandoverType.CHECK_IN,
        photoMediaIds: input.photoMediaIds,
        videoMediaId: input.videoMediaId ?? null,
        odoKm: Math.round(input.odoKm),
        fuelLevelPercent: input.fuelLevelPercent ?? null,
        evSocPercent: input.evSocPercent ?? null,
        faceCheckPassed: true,
        overKmFeeVnd: 0,
        lateFeeVnd: 0,
        fuelFeeVnd: 0,
        evBatteryFeeVnd: 0,
        totalSurchargeVnd: 0,
        depositRefundNowVnd: 0,
        fineHold30dVnd: 0,
        serverTimestamp,
      };
      this.saveReport(record);

      return {
        handoverId: record.handoverId,
        bookingId: booking.id,
        handoverType: record.handoverType,
        bookingStatus: updated.status,
        pointCount: input.photoMediaIds.length,
        overKmFeeVnd: 0,
        lateFeeVnd: 0,
        fuelFeeVnd: 0,
        evBatteryFeeVnd: 0,
        totalSurchargeVnd: 0,
        depositRefundNowVnd: 0,
        fineHold30dVnd: 0,
        serverTimestamp,
      };
    }

    // CHECK_OUT calculation (BR-03, BR-06, BR-08, BR-13)
    const existingReports = this.reports.get(booking.id) ?? [];
    const checkIn = existingReports.find((r) => r.handoverType === HandoverType.CHECK_IN);
    if (!checkIn) {
      throw new BadRequestException({
        code: 'MISSING_CHECK_IN_REPORT',
        message: 'Check-in handover report must exist prior to Check-out.',
      });
    }

    const actualKm = Math.max(0, Math.round(input.odoKm) - checkIn.odoKm);
    const allowedKm = vehicle.kmLimitPerDay * booking.rentalDays;
    const overKm = Math.max(0, actualKm - allowedKm);
    const overKmCap = this.systemConfigService.getInteger('surcharge.over_km_rate_cap_vnd');
    const overKmFeeVnd = overKm * Math.min(vehicle.overKmRateVnd, overKmCap);

    const actualReturnDate = input.actualReturnAt ? new Date(input.actualReturnAt) : new Date();
    const expectedReturnDate = new Date(booking.endAt);
    const lateMinutes = Math.max(
      0,
      Math.round((actualReturnDate.getTime() - expectedReturnDate.getTime()) / 60_000),
    );
    const lateFeeVnd = this.calculateLateFeeVnd(
      lateMinutes,
      booking.dailyBaseRateVnd,
      vehicle.hourlyLateRateVnd,
    );

    const evBatteryFeeVnd =
      vehicle.fuelType === FuelType.EV &&
      vehicle.batteryCapacityKwh !== null &&
      checkIn.evSocPercent !== null &&
      input.evSocPercent !== null &&
      input.evSocPercent !== undefined
        ? this.calculateEvBatteryFeeVnd(
            checkIn.evSocPercent,
            input.evSocPercent,
            vehicle.batteryCapacityKwh,
          )
        : 0;

    const fuelUnitPrice = this.systemConfigService.getInteger('surcharge.fuel_unit_price_vnd');
    const fuelFeeVnd =
      vehicle.fuelType !== FuelType.EV && (input.missingFuelLiters ?? 0) > 0
        ? Math.round((input.missingFuelLiters ?? 0) * fuelUnitPrice)
        : 0;

    const cleaningCap = this.systemConfigService.getInteger('surcharge.cleaning_fee_cap_vnd');
    const cleaningFeeVnd = Math.min(
      Math.max(0, Math.round(input.cleaningFeeVnd ?? 0)),
      cleaningCap,
    );
    const etcTollsVnd = Math.max(0, Math.round(input.etcTollsVnd ?? 0));

    const totalSurchargeVnd =
      overKmFeeVnd + lateFeeVnd + fuelFeeVnd + evBatteryFeeVnd + cleaningFeeVnd + etcTollsVnd;
    const fineHold30dVnd = this.systemConfigService.getInteger('fines.deposit_hold_amount_vnd');
    const depositBase =
      booking.paidDepositVnd > 0 ? booking.paidDepositVnd : booking.securityDepositVnd;
    const depositRefundNowVnd = input.hasDispute
      ? 0
      : Math.max(0, depositBase - totalSurchargeVnd - fineHold30dVnd);

    let nextStatus: BookingStatus;
    if (input.hasDispute) {
      this.bookingsService.openDispute(
        booking.id,
        booking.ownerId,
        input.disputeReason ?? 'Check-out discrepancy reported by owner',
        totalSurchargeVnd,
      );
      nextStatus = BookingStatus.DISPUTED;
    } else {
      const updated = this.bookingsService.transitionStatus(
        booking.id,
        BookingStatus.SETTLEMENT_WINDOW_24H,
        {
          actorType: 'OWNER_HANDOVER',
          reason: `Check-out completed with ${input.photoMediaIds.length} points; 24h hidden-damage window opened`,
        },
      );
      nextStatus = updated.status;
    }

    const record: HandoverRecord = {
      handoverId: randomUUID(),
      bookingId: booking.id,
      handoverType: HandoverType.CHECK_OUT,
      photoMediaIds: input.photoMediaIds,
      videoMediaId: input.videoMediaId ?? null,
      odoKm: Math.round(input.odoKm),
      fuelLevelPercent: input.fuelLevelPercent ?? null,
      evSocPercent: input.evSocPercent ?? null,
      faceCheckPassed: input.faceCheckPassed,
      overKmFeeVnd,
      lateFeeVnd,
      fuelFeeVnd,
      evBatteryFeeVnd,
      totalSurchargeVnd,
      depositRefundNowVnd,
      fineHold30dVnd,
      serverTimestamp,
    };
    this.saveReport(record);

    return {
      handoverId: record.handoverId,
      bookingId: booking.id,
      handoverType: record.handoverType,
      bookingStatus: nextStatus,
      pointCount: input.photoMediaIds.length,
      overKmFeeVnd,
      lateFeeVnd,
      fuelFeeVnd,
      evBatteryFeeVnd,
      totalSurchargeVnd,
      depositRefundNowVnd,
      fineHold30dVnd,
      serverTimestamp,
    };
  }

  calculateLateFeeVnd(
    lateMinutes: number,
    dailyBaseRateVnd: number,
    vehicleHourlyLateRateVnd: number,
  ): number {
    const graceMinutes = this.systemConfigService.getInteger('surcharge.late_grace_minutes');
    if (lateMinutes <= graceMinutes) {
      return 0;
    }
    const fullDayThresholdHours = this.systemConfigService.getInteger(
      'surcharge.late_full_day_threshold_hours',
    );
    const lateHoursExact = lateMinutes / 60;
    if (lateHoursExact > fullDayThresholdHours) {
      return Math.round(dailyBaseRateVnd);
    }
    const hourlyCap = this.systemConfigService.getInteger('surcharge.late_hourly_cap_vnd');
    return Math.ceil(lateHoursExact) * Math.min(vehicleHourlyLateRateVnd, hourlyCap);
  }

  calculateEvBatteryFeeVnd(
    socInPercent: number,
    socOutPercent: number,
    batteryCapacityKwh: number,
  ): number {
    const tolerancePercent = this.systemConfigService.getNumber('ev.soc_tolerance_percent');
    const deltaPercent = socInPercent - socOutPercent;
    if (Math.abs(deltaPercent) <= tolerancePercent || deltaPercent <= 0) {
      return 0;
    }
    const kwhUnitPriceVnd = this.systemConfigService.getInteger('ev.kwh_unit_price_vnd');
    return Math.round((deltaPercent / 100) * batteryCapacityKwh * kwhUnitPriceVnd);
  }

  private saveReport(record: HandoverRecord): void {
    const list = this.reports.get(record.bookingId) ?? [];
    list.push(record);
    this.reports.set(record.bookingId, list);
  }
}
