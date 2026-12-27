import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import {
  ACTIVE_HOLD_BOOKING_STATUSES,
  AdminRole,
  AuthorizedDriverRole,
  BookingStatus,
  EscalationLevel,
  KycLevel,
  LedgerAccountCode,
  SosIncidentType,
} from '../../common/domain.enums';
import { AuthService } from '../auth/auth.service';
import { EkycService } from '../ekyc/ekyc.service';
import { LicenseEligibilityService } from '../ekyc/license-eligibility.service';
import { LedgerService } from '../ledger/ledger.service';
import { TaxEngineService } from '../ledger/tax-engine.service';
import { NotificationsService } from '../notifications/notifications.service';
import { PricingService } from '../pricing/pricing.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from '../vehicles/vehicles.service';
import {
  assertValidBookingTransition,
  StateTransitionContext,
} from './booking-state-machine';
import { ContractInsuranceService } from './contract-insurance.service';
import { DistributedLockService } from './distributed-lock.service';

export interface BookingAuditEntry {
  id: string;
  fromStatus: BookingStatus | null;
  toStatus: BookingStatus;
  actorType: string;
  actorId: string | null;
  reason: string;
  createdAt: string;
}

export interface AuthorizedDriverRecord {
  id: string;
  bookingId: string;
  userId: string;
  driverRole: AuthorizedDriverRole;
  kycLevelSnapshot: KycLevel;
  licenseVerified: boolean;
}

export interface BookingRecord {
  id: string;
  vehicleId: string;
  renterId: string;
  ownerId: string;
  priceQuoteId: string;
  status: BookingStatus;
  instantBook: boolean;
  startAt: string;
  endAt: string;
  bufferedStartAt: string;
  bufferedEndAt: string;
  holdExpiresAt: string;
  approvalDeadlineAt: string | null;
  settlementWindowOpenedAt: string | null;
  rentalDays: number;
  dailyBaseRateVnd: number;
  rentalBaseVnd: number;
  deliveryFeeVnd: number;
  renterServiceFeeVnd: number;
  insuranceFeeVnd: number;
  totalCustomerVnd: number;
  securityDepositVnd: number;
  bookingDeposit30Vnd: number;
  ownerCommissionVnd: number;
  paidRentalVnd: number;
  paidDepositVnd: number;
  taxWithheldVnd: number;
  isShortNoticeFullPayment: boolean;
  createdAt: string;
  completedAt: string | null;
  auditLogs: BookingAuditEntry[];
}

export interface SosAlertRecord {
  alertId: string;
  bookingId: string;
  reportedByUserId: string;
  incidentType: SosIncidentType;
  escalationLevel: EscalationLevel;
  latitude: number;
  longitude: number;
  notes: string | null;
  sceneMediaIds: string[];
  status: 'OPEN' | 'DISPATCHED' | 'RESOLVED';
  remoteEngineCutoffAllowed: false;
  createdAt: string;
}

export interface DisputeRecord {
  disputeId: string;
  bookingId: string;
  raisedByUserId: string;
  reason: string;
  claimedAmountVnd: number;
  frozenDepositVnd: number;
  lossOfUseVnd: number;
  awardedOwnerVnd: number;
  status: 'OPEN' | 'UNDER_REVIEW' | 'APPEALED' | 'RESOLVED';
  resolutionNote: string | null;
  resolvedAt: string | null;
  appealCount: number;
  appealReason: string | null;
  createdAt: string;
}

@Injectable()
export class BookingsService {
  private readonly bookings = new Map<string, BookingRecord>();
  private readonly authorizedDrivers = new Map<string, AuthorizedDriverRecord[]>();
  private readonly renterMonthlyGraceCounts = new Map<string, number>();
  private readonly sosAlerts = new Map<string, SosAlertRecord>();
  private readonly disputes = new Map<string, DisputeRecord>();

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly vehiclesService: VehiclesService,
    private readonly pricingService: PricingService,
    private readonly authService: AuthService,
    private readonly ledgerService: LedgerService,
    private readonly taxEngineService: TaxEngineService,
    private readonly lockService: DistributedLockService,
    private readonly contractInsuranceService: ContractInsuranceService,
    private readonly ekycService: EkycService,
    private readonly eligibilityService: LicenseEligibilityService,
    private readonly notificationsService: NotificationsService,
  ) {}

  async createBooking(
    renterId: string,
    input: {
      vehicleId: string;
      priceQuoteId: string;
      startAt: string;
      endAt: string;
      instantBook?: boolean;
      acceptedInsuranceExclusions: boolean;
      secondaryDriverIds?: string[];
      now?: Date;
    },
  ): Promise<BookingRecord> {
    if (!input.acceptedInsuranceExclusions) {
      throw new BadRequestException({
        code: 'INSURANCE_EXCLUSIONS_NOT_ACCEPTED',
        message: 'Renter must accept trip insurance exclusion disclosure prior to booking (BR-04).',
      });
    }

    const now = input.now ?? new Date();
    const quote = this.pricingService.getValidQuote(input.priceQuoteId, now);
    if (quote.vehicleId !== input.vehicleId) {
      throw new BadRequestException({
        code: 'QUOTE_VEHICLE_MISMATCH',
        message: 'priceQuoteId does not match the requested vehicleId.',
      });
    }

    const vehicle = this.vehiclesService.getVehicleById(input.vehicleId);
    const startDate = new Date(input.startAt);
    const endDate = new Date(input.endAt);
    if (endDate.getTime() <= startDate.getTime()) {
      throw new BadRequestException({
        code: 'INVALID_BOOKING_DATES',
        message: 'endAt must be strictly after startAt.',
      });
    }

    const bufferMinutes = this.systemConfigService.getInteger('ttl.booking_buffer_minutes');
    const holdMinutes = this.systemConfigService.getInteger('ttl.booking_hold_minutes');
    const bufferedStart = new Date(startDate.getTime() - bufferMinutes * 60 * 1000);
    const bufferedEnd = new Date(endDate.getTime() + bufferMinutes * 60 * 1000);

    const requestedInstantBook =
      input.instantBook === undefined
        ? this.vehiclesService.isInstantBookEligible(vehicle)
        : input.instantBook && this.vehiclesService.isInstantBookEligible(vehicle);

    const booking = await this.lockService.withVehicleLock(vehicle.id, 5000, () => {
      this.assertNoOverlap(vehicle.id, bufferedStart, bufferedEnd, now);

      const bookingId = randomUUID();
      const createdAt = now.toISOString();
      const record: BookingRecord = {
        id: bookingId,
        vehicleId: vehicle.id,
        renterId,
        ownerId: vehicle.ownerId,
        priceQuoteId: quote.priceQuoteId,
        status: BookingStatus.PENDING_PAYMENT,
        instantBook: requestedInstantBook,
        startAt: startDate.toISOString(),
        endAt: endDate.toISOString(),
        bufferedStartAt: bufferedStart.toISOString(),
        bufferedEndAt: bufferedEnd.toISOString(),
        holdExpiresAt: new Date(now.getTime() + holdMinutes * 60 * 1000).toISOString(),
        approvalDeadlineAt: null,
        settlementWindowOpenedAt: null,
        rentalDays: quote.rentalDays,
        dailyBaseRateVnd: quote.dailyBaseRateVnd,
        rentalBaseVnd: quote.rentalBaseVnd,
        deliveryFeeVnd: quote.deliveryFeeVnd,
        renterServiceFeeVnd: quote.renterServiceFeeVnd,
        insuranceFeeVnd: quote.insuranceFeeVnd,
        totalCustomerVnd: quote.totalCustomerVnd,
        securityDepositVnd: quote.securityDepositVnd,
        bookingDeposit30Vnd: quote.bookingDeposit30Vnd,
        ownerCommissionVnd: quote.ownerCommissionVnd,
        paidRentalVnd: 0,
        paidDepositVnd: 0,
        taxWithheldVnd: 0,
        isShortNoticeFullPayment: quote.isShortNoticeFullPayment,
        createdAt,
        completedAt: null,
        auditLogs: [
          {
            id: randomUUID(),
            fromStatus: null,
            toStatus: BookingStatus.PENDING_PAYMENT,
            actorType: 'RENTER',
            actorId: renterId,
            reason: 'Booking created with 15-minute temporary hold',
            createdAt,
          },
        ],
      };

      this.bookings.set(bookingId, record);
      const renter = this.authService.getUserById(renterId);
      this.authorizedDrivers.set(bookingId, [
        {
          id: randomUUID(),
          bookingId,
          userId: renterId,
          driverRole: AuthorizedDriverRole.PRIMARY_DRIVER,
          kycLevelSnapshot: renter.kycLevel,
          licenseVerified: true,
        },
      ]);
      return record;
    });

    if (input.secondaryDriverIds && input.secondaryDriverIds.length > 0) {
      for (const driverId of input.secondaryDriverIds) {
        this.addSecondaryDriver(booking.id, renterId, driverId);
      }
    }

    return booking;
  }

  addSecondaryDriver(
    bookingId: string,
    actorUserId: string,
    driverUserId: string,
  ): AuthorizedDriverRecord {
    const booking = this.getBookingById(bookingId);
    this.authService.assertResourceAccess(actorUserId, [booking.renterId]);

    const current = this.authorizedDrivers.get(bookingId) ?? [];
    const secondaryCount = current.filter(
      (d) => d.driverRole === AuthorizedDriverRole.SECONDARY_DRIVER,
    ).length;
    if (secondaryCount >= 2) {
      throw new BadRequestException({
        code: 'MAX_SECONDARY_DRIVERS_EXCEEDED',
        message: 'A maximum of 2 secondary drivers can be added per booking.',
      });
    }

    const driver = this.authService.getUserById(driverUserId);
    const vehicle = this.vehiclesService.getVehicleById(booking.vehicleId);
    const license = this.ekycService.getLicenseByUserId(driverUserId);

    const eligibility = this.eligibilityService.evaluate({
      kycLevel: driver.kycLevel,
      licenseClass: license?.licenseClass ?? null,
      isAutomaticOnly: license?.isAutomaticOnly ?? false,
      licenseIssuedAt: license ? new Date(license.issuedAt) : null,
      licenseExpiresAt: license ? new Date(license.expiresAt) : null,
      holderBirthDate: license ? new Date(license.holderBirthDate) : null,
      vehicleTransmission: vehicle.transmission,
      vehicleSeats: vehicle.seats,
      vehicleSegment: vehicle.segment,
      expectedReturnDate: new Date(booking.endAt),
    });

    if (!eligibility.eligible) {
      throw new BadRequestException({
        code: 'SECONDARY_DRIVER_INELIGIBLE',
        message: eligibility.reasons.map((r) => r.message).join(' '),
      });
    }

    const record: AuthorizedDriverRecord = {
      id: randomUUID(),
      bookingId,
      userId: driverUserId,
      driverRole: AuthorizedDriverRole.SECONDARY_DRIVER,
      kycLevelSnapshot: driver.kycLevel,
      licenseVerified: license?.status === 'VERIFIED',
    };
    current.push(record);
    this.authorizedDrivers.set(bookingId, current);
    return record;
  }

  listAuthorizedDrivers(bookingId: string): AuthorizedDriverRecord[] {
    this.getBookingById(bookingId);
    return this.authorizedDrivers.get(bookingId) ?? [];
  }

  private assertNoOverlap(
    vehicleId: string,
    bufferedStart: Date,
    bufferedEnd: Date,
    now: Date,
    excludeBookingId?: string,
  ): void {
    const startMs = bufferedStart.getTime();
    const endMs = bufferedEnd.getTime();

    for (const existing of this.bookings.values()) {
      if (existing.vehicleId !== vehicleId || existing.id === excludeBookingId) {
        continue;
      }
      if (!ACTIVE_HOLD_BOOKING_STATUSES.includes(existing.status)) {
        continue;
      }
      if (
        existing.status === BookingStatus.PENDING_PAYMENT &&
        new Date(existing.holdExpiresAt).getTime() <= now.getTime()
      ) {
        continue;
      }
      const exStart = new Date(existing.bufferedStartAt).getTime();
      const exEnd = new Date(existing.bufferedEndAt).getTime();
      if (startMs < exEnd && exStart < endMs) {
        throw new ConflictException({
          code: 'BOOKING_TIME_OVERLAP',
          message: `Vehicle ${vehicleId} already has an active booking overlapping [${bufferedStart.toISOString()}, ${bufferedEnd.toISOString()}).`,
        });
      }
    }

    for (const block of this.vehiclesService.listCalendarBlocks(vehicleId)) {
      const bStart = new Date(block.startAt).getTime();
      const bEnd = new Date(block.endAt).getTime();
      if (startMs < bEnd && bStart < endMs) {
        throw new ConflictException({
          code: 'VEHICLE_CALENDAR_BLOCKED',
          message: `Vehicle ${vehicleId} is blocked on owner calendar (${block.reason}).`,
        });
      }
    }
  }

  getBookingById(bookingId: string): BookingRecord {
    const booking = this.bookings.get(bookingId);
    if (!booking) {
      throw new NotFoundException({
        code: 'BOOKING_NOT_FOUND',
        message: `Booking ${bookingId} not found.`,
      });
    }
    return booking;
  }

  getBookingForActor(
    bookingId: string,
    actorUserId?: string,
    adminRole?: AdminRole | string,
  ): BookingRecord {
    const booking = this.getBookingById(bookingId);
    if (actorUserId || adminRole) {
      this.authService.assertResourceAccess(
        actorUserId,
        [booking.renterId, booking.ownerId],
        adminRole,
      );
    }
    return booking;
  }

  listBookings(): BookingRecord[] {
    return Array.from(this.bookings.values());
  }

  computeApprovalDeadline(now: Date = new Date()): string {
    const slaMinutes = this.systemConfigService.getInteger('ttl.owner_approval_minutes');
    const nightStart = this.systemConfigService.getInteger('booking.approval_night_start_hour');
    const nightEnd = this.systemConfigService.getInteger('booking.approval_night_end_hour');

    // Convert UTC to ICT (UTC+7)
    const ictMs = now.getTime() + 7 * 3600 * 1000;
    const ictDate = new Date(ictMs);
    const ictHour = ictDate.getUTCHours();

    if (ictHour >= nightStart || ictHour < nightEnd) {
      const nextMorning = new Date(ictMs);
      if (ictHour >= nightStart) {
        nextMorning.setUTCDate(nextMorning.getUTCDate() + 1);
      }
      nextMorning.setUTCHours(nightEnd, slaMinutes, 0, 0);
      return new Date(nextMorning.getTime() - 7 * 3600 * 1000).toISOString();
    }

    return new Date(now.getTime() + slaMinutes * 60 * 1000).toISOString();
  }

  transitionStatus(
    bookingId: string,
    toStatus: BookingStatus,
    context: StateTransitionContext,
  ): BookingRecord {
    const booking = this.getBookingById(bookingId);
    const fromStatus = booking.status;

    assertValidBookingTransition(fromStatus, toStatus, context);

    booking.status = toStatus;
    const nowIso = new Date().toISOString();

    if (toStatus === BookingStatus.PENDING_APPROVAL) {
      booking.approvalDeadlineAt = this.computeApprovalDeadline();
      this.notificationsService.dispatch({
        userId: booking.ownerId,
        channel: 'booking',
        title: 'Yêu cầu đặt xe mới (SLA 15 phút)',
        body: `Đơn ${booking.id.slice(0, 8)} đã cọc 30% qua TGTT và đang chờ bạn duyệt.`,
        targetRole: 'OWNER',
      });
    } else if (toStatus === BookingStatus.CONFIRMED) {
      const driverIds = (this.authorizedDrivers.get(booking.id) ?? []).map((d) => d.userId);
      this.contractInsuranceService.ensureContractAndInsurance({
        bookingId: booking.id,
        startAt: booking.startAt,
        endAt: booking.endAt,
        authorizedDriverIds: driverIds.length > 0 ? driverIds : [booking.renterId],
      });
      this.notificationsService.dispatch({
        userId: booking.renterId,
        channel: 'booking',
        title: 'Đơn đặt xe đã xác nhận',
        body: 'Hợp đồng điện tử và chứng nhận bảo hiểm chuyến đã sẵn sàng.',
        targetRole: 'RENTER',
      });
    } else if (toStatus === BookingStatus.SETTLEMENT_WINDOW_24H) {
      booking.settlementWindowOpenedAt = nowIso;
    } else if (toStatus === BookingStatus.COMPLETED) {
      booking.completedAt = nowIso;
    }

    booking.auditLogs.push({
      id: randomUUID(),
      fromStatus,
      toStatus,
      actorType: context.actorType,
      actorId: context.actorId ?? null,
      reason: context.reason,
      createdAt: nowIso,
    });

    return booking;
  }

  approveBooking(bookingId: string, ownerId: string): BookingRecord {
    const booking = this.getBookingById(bookingId);
    this.authService.assertResourceAccess(ownerId, [booking.ownerId]);
    return this.transitionStatus(bookingId, BookingStatus.CONFIRMED, {
      actorType: 'OWNER',
      actorId: ownerId,
      reason: 'Owner approved Request-to-Book booking within SLA',
    });
  }

  rejectBooking(
    bookingId: string,
    ownerId: string,
    reason = 'Owner declined request',
  ): BookingRecord {
    const booking = this.getBookingById(bookingId);
    this.authService.assertResourceAccess(ownerId, [booking.ownerId]);
    return this.transitionStatus(bookingId, BookingStatus.CANCELLED, {
      actorType: 'OWNER',
      actorId: ownerId,
      reason,
    });
  }

  markAwaitingFinalPayment(bookingId: string): BookingRecord {
    const updated = this.transitionStatus(bookingId, BookingStatus.AWAITING_FINAL_PAYMENT, {
      actorType: 'SYSTEM_SCHEDULER',
      reason: 'T-26h reminder triggered for remaining 70% + guarantee deposit',
    });
    this.notificationsService.dispatch({
      userId: updated.renterId,
      channel: 'booking',
      title: 'Nhắc thanh toán 70% còn lại & cọc bảo đảm (T-24h)',
      body: 'Vui lòng hoàn tất thanh toán online qua TGTT để mở khóa bàn giao nhận xe.',
      targetRole: 'RENTER',
    });
    return updated;
  }

  extendBooking(
    bookingId: string,
    renterId: string,
    input: { newEndAt: string; now?: Date },
  ) {
    const booking = this.getBookingById(bookingId);
    this.authService.assertResourceAccess(renterId, [booking.renterId]);
    if (booking.status !== BookingStatus.IN_PROGRESS && booking.status !== BookingStatus.CONFIRMED) {
      throw new BadRequestException({
        code: 'EXTEND_INVALID_STATUS',
        message: 'Trip extension is only allowed on CONFIRMED or IN_PROGRESS bookings.',
      });
    }

    const now = input.now ?? new Date();
    const currentEnd = new Date(booking.endAt);
    const newEnd = new Date(input.newEndAt);
    if (newEnd.getTime() <= currentEnd.getTime()) {
      throw new BadRequestException({
        code: 'INVALID_EXTENSION_END_TIME',
        message: 'newEndAt must be strictly after current scheduled return time.',
      });
    }

    const minNoticeHours = this.systemConfigService.getInteger('booking.extend_min_notice_hours');
    const hoursBeforeReturn = (currentEnd.getTime() - now.getTime()) / 3_600_000;
    if (hoursBeforeReturn < minNoticeHours) {
      throw new BadRequestException({
        code: 'EXTEND_MIN_NOTICE_NOT_MET',
        message: `Trip extension must be requested at least ${minNoticeHours} hours before scheduled return.`,
      });
    }

    const bufferMinutes = this.systemConfigService.getInteger('ttl.booking_buffer_minutes');
    const newBufferedEnd = new Date(newEnd.getTime() + bufferMinutes * 60 * 1000);
    this.assertNoOverlap(
      booking.vehicleId,
      new Date(booking.bufferedStartAt),
      newBufferedEnd,
      now,
      booking.id,
    );

    const additionalDays = Math.max(
      1,
      Math.ceil((newEnd.getTime() - currentEnd.getTime()) / (24 * 3600 * 1000)),
    );
    const cR = this.systemConfigService.getNumber('pricing.commission.renter_rate');
    const cO = this.systemConfigService.getNumber('pricing.commission.owner_rate');
    const dailyInsurance = this.systemConfigService.getInteger('pricing.insurance.daily_rate_vnd');

    const extraRentalVnd = Math.round(booking.dailyBaseRateVnd * additionalDays);
    const extraRenterFeeVnd = Math.round(extraRentalVnd * cR);
    const extraOwnerCommVnd = Math.round(extraRentalVnd * cO);
    const extraInsuranceVnd = Math.round(dailyInsurance * additionalDays);
    const extraCustomerVnd = extraRentalVnd + extraRenterFeeVnd + extraInsuranceVnd;

    this.ledgerService.recordPspCustomerPayment({
      pspTransactionId: `ext_${booking.id.slice(0, 8)}_${Date.now()}`,
      bookingId: booking.id,
      ownerId: booking.ownerId,
      rentalPortionVnd: extraRentalVnd,
      renterFeePortionVnd: extraRenterFeeVnd,
      insurancePortionVnd: extraInsuranceVnd,
      securityDepositPortionVnd: 0,
    });

    const previousEndAt = booking.endAt;
    booking.endAt = newEnd.toISOString();
    booking.bufferedEndAt = newBufferedEnd.toISOString();
    booking.rentalDays += additionalDays;
    booking.rentalBaseVnd += extraRentalVnd;
    booking.renterServiceFeeVnd += extraRenterFeeVnd;
    booking.ownerCommissionVnd += extraOwnerCommVnd;
    booking.insuranceFeeVnd += extraInsuranceVnd;
    booking.totalCustomerVnd += extraCustomerVnd;
    booking.paidRentalVnd += extraCustomerVnd;

    const { addendumId, insuranceExtended } = this.contractInsuranceService.appendExtensionAddendum(
      booking.id,
      booking.endAt,
      extraCustomerVnd,
    );

    return {
      bookingId: booking.id,
      previousEndAt,
      newEndAt: booking.endAt,
      additionalDays,
      extraCustomerVnd,
      extraInsuranceVnd,
      addendumId,
      insuranceExtended,
    };
  }

  earlyReturnBooking(
    bookingId: string,
    renterId: string,
    input: { actualReturnAt: string; notifiedAt?: string },
  ) {
    const booking = this.getBookingById(bookingId);
    this.authService.assertResourceAccess(renterId, [booking.renterId]);

    const actualReturn = new Date(input.actualReturnAt);
    const scheduledEnd = new Date(booking.endAt);
    const notifiedAt = input.notifiedAt ? new Date(input.notifiedAt) : new Date();

    const unusedFullDays = Math.max(
      0,
      Math.floor((scheduledEnd.getTime() - actualReturn.getTime()) / (24 * 3600 * 1000)),
    );
    const minNoticeHours = this.systemConfigService.getInteger(
      'booking.early_return_min_notice_hours',
    );
    const refundRate = this.systemConfigService.getNumber(
      'booking.early_return_unused_day_refund_rate',
    );
    const noticeHours = (actualReturn.getTime() - notifiedAt.getTime()) / 3_600_000;
    const noticeQualified = noticeHours >= minNoticeHours;

    const refundRentalVnd =
      unusedFullDays > 0 && noticeQualified
        ? Math.round(unusedFullDays * booking.dailyBaseRateVnd * refundRate)
        : 0;

    let taxAdjustmentJournalId: string | null = null;
    if (refundRentalVnd > 0) {
      this.ledgerService.postJournal({
        referenceType: 'EARLY_RETURN_REFUND',
        referenceId: booking.id,
        idempotencyKey: `early_return:${booking.id}:${unusedFullDays}`,
        description: `Early return unused-day refund (${unusedFullDays}d @ ${Math.round(refundRate * 100)}%)`,
        entries: [
          {
            accountCode: LedgerAccountCode.OWNER_PENDING_EARNINGS,
            ownerId: booking.ownerId,
            debitVnd: refundRentalVnd,
            creditVnd: 0,
            memo: 'Giảm doanh thu chờ thanh toán do khách trả xe sớm',
          },
          {
            accountCode: LedgerAccountCode.PSP_CLEARING_ACCOUNT,
            debitVnd: 0,
            creditVnd: refundRentalVnd,
            memo: 'Hoàn tiền trả xe sớm qua TGTT',
          },
        ],
      });
      booking.rentalBaseVnd = Math.max(0, booking.rentalBaseVnd - refundRentalVnd);

      if (booking.taxWithheldVnd > 0) {
        const adj = this.taxEngineService.recordCancelOrRefundAdjustment({
          bookingId: booking.id,
          ownerId: booking.ownerId,
          refundedOwnerGrossVnd: refundRentalVnd,
        });
        taxAdjustmentJournalId = adj.ledgerJournalId;
      }
    }

    return {
      bookingId: booking.id,
      unusedFullDays,
      noticeQualified,
      refundRentalVnd,
      taxAdjustmentJournalId,
    };
  }

  cancelBooking(
    bookingId: string,
    input: {
      cancelledBy: 'RENTER' | 'OWNER' | 'SYSTEM';
      reason: string;
      isHolidayBooking?: boolean;
      isNoShow?: boolean;
      now?: Date;
    },
  ) {
    const booking = this.getBookingById(bookingId);
    const now = input.now ?? new Date();
    const isHoliday = Boolean(input.isHolidayBooking);
    const totalPaid = booking.paidRentalVnd + booking.paidDepositVnd;

    let gracePeriodApplied = false;
    let penaltyVnd = 0;
    let refundCustomerVnd = totalPaid;
    let ownerPenaltyVnd = 0;
    let ownerCalendarBlocked = false;
    let replacementSearchTriggered = false;
    let taxAdjustmentJournalId: string | null = null;

    if (input.cancelledBy === 'RENTER' && booking.status !== BookingStatus.PENDING_PAYMENT) {
      const minutesSinceCreated = (now.getTime() - new Date(booking.createdAt).getTime()) / 60_000;
      const hoursUntilPickup = (new Date(booking.startAt).getTime() - now.getTime()) / 3_600_000;

      const graceMinutes = this.systemConfigService.getInteger('cancellation.grace_period_minutes');
      const minLeadHours = isHoliday
        ? this.systemConfigService.getInteger('cancellation.grace_min_lead_hours_holiday')
        : this.systemConfigService.getInteger('cancellation.grace_min_lead_hours_regular');
      const maxGracePerMonth = this.systemConfigService.getInteger(
        'cancellation.grace_max_per_month',
      );

      const monthKey = `${booking.renterId}:${now.toISOString().slice(0, 7)}`;
      const usedGrace = this.renterMonthlyGraceCounts.get(monthKey) ?? 0;

      if (
        !input.isNoShow &&
        minutesSinceCreated <= graceMinutes &&
        hoursUntilPickup >= minLeadHours &&
        usedGrace < maxGracePerMonth
      ) {
        gracePeriodApplied = true;
        this.renterMonthlyGraceCounts.set(monthKey, usedGrace + 1);
        penaltyVnd = 0;
        refundCustomerVnd = totalPaid;
      } else {
        let forfeitRate: number;
        if (isHoliday) {
          if (input.isNoShow || hoursUntilPickup < 72) {
            forfeitRate = this.systemConfigService.getNumber(
              'cancellation.holiday.lt_72h_deposit_forfeit_rate',
            );
          } else if (hoursUntilPickup <= 14 * 24) {
            forfeitRate = this.systemConfigService.getNumber(
              'cancellation.holiday.lte_14d_deposit_forfeit_rate',
            );
          } else {
            forfeitRate = this.systemConfigService.getNumber(
              'cancellation.holiday.gt_14d_deposit_forfeit_rate',
            );
          }
        } else {
          if (input.isNoShow || hoursUntilPickup < 24) {
            forfeitRate = this.systemConfigService.getNumber(
              'cancellation.regular.lt_24h_deposit_forfeit_rate',
            );
          } else if (hoursUntilPickup <= 7 * 24) {
            forfeitRate = this.systemConfigService.getNumber(
              'cancellation.regular.lte_7d_deposit_forfeit_rate',
            );
          } else {
            forfeitRate = this.systemConfigService.getNumber(
              'cancellation.regular.gt_7d_deposit_forfeit_rate',
            );
          }
        }

        penaltyVnd = Math.min(
          booking.paidRentalVnd,
          Math.round(booking.bookingDeposit30Vnd * forfeitRate),
        );
        refundCustomerVnd = Math.max(0, totalPaid - penaltyVnd);
      }
    } else if (
      input.cancelledBy === 'OWNER' &&
      [
        BookingStatus.CONFIRMED,
        BookingStatus.AWAITING_FINAL_PAYMENT,
        BookingStatus.READY_FOR_HANDOVER,
      ].includes(booking.status)
    ) {
      refundCustomerVnd = totalPaid;
      const ownerPenaltyRate = this.systemConfigService.getNumber(
        'cancellation.owner_cancel_deposit_penalty_rate',
      );
      const ownerPenaltyCap = this.systemConfigService.getInteger(
        'cancellation.owner_cancel_penalty_cap_vnd',
      );
      ownerPenaltyVnd = Math.min(
        Math.round(booking.bookingDeposit30Vnd * ownerPenaltyRate),
        ownerPenaltyCap,
      );
      if (ownerPenaltyVnd > 0) {
        this.ledgerService.recordOwnerNegativeAdjustment({
          ownerId: booking.ownerId,
          bookingId: booking.id,
          penaltyVnd: ownerPenaltyVnd,
          reason: `Owner post-confirmation cancellation penalty (BLDS Art. 328): ${input.reason}`,
          idempotencyKey: `owner_cancel_penalty:${booking.id}`,
        });
      }
      // BR-02: lock owner calendar on cancelled slot, penalize calendar health, trigger best-effort replacement
      this.vehiclesService.createCalendarBlock(booking.vehicleId, booking.ownerId, {
        startAt: booking.startAt,
        endAt: booking.endAt,
        reason: 'OWNER_USE',
        note: `Locked due to post-confirmation owner cancellation (${booking.id})`,
      });
      const vehicle = this.vehiclesService.getVehicleById(booking.vehicleId);
      vehicle.calendarHealthScore = Math.max(0, vehicle.calendarHealthScore - 15);
      ownerCalendarBlocked = true;
      replacementSearchTriggered = true;
    }

    if (booking.taxWithheldVnd > 0 && refundCustomerVnd > 0) {
      const refundedGross = Math.min(
        booking.rentalBaseVnd + booking.deliveryFeeVnd,
        Math.max(0, booking.paidRentalVnd - penaltyVnd),
      );
      if (refundedGross > 0) {
        const adj = this.taxEngineService.recordCancelOrRefundAdjustment({
          bookingId: booking.id,
          ownerId: booking.ownerId,
          refundedOwnerGrossVnd: refundedGross,
        });
        taxAdjustmentJournalId = adj.ledgerJournalId;
      }
    }

    this.transitionStatus(booking.id, BookingStatus.CANCELLED, {
      actorType: input.cancelledBy,
      reason: input.reason,
    });

    return {
      bookingId: booking.id,
      status: booking.status,
      gracePeriodApplied,
      penaltyVnd,
      refundCustomerVnd,
      ownerPenaltyVnd,
      ownerCalendarBlocked,
      replacementSearchTriggered,
      taxAdjustmentJournalId,
    };
  }

  triggerSos(
    bookingId: string,
    userId: string,
    input: {
      incidentType: SosIncidentType;
      latitude: number;
      longitude: number;
      notes?: string;
      sceneMediaIds?: string[];
    },
  ): SosAlertRecord {
    const booking = this.getBookingById(bookingId);
    const escalationLevel =
      input.incidentType === SosIncidentType.POLICE_IMPOUND ||
      input.incidentType === SosIncidentType.MAJOR_ACCIDENT
        ? EscalationLevel.L4
        : input.incidentType === SosIncidentType.MINOR_COLLISION
          ? EscalationLevel.L2
          : EscalationLevel.L1;

    if (
      booking.status === BookingStatus.IN_PROGRESS &&
      (input.incidentType === SosIncidentType.POLICE_IMPOUND ||
        input.incidentType === SosIncidentType.MAJOR_ACCIDENT)
    ) {
      this.transitionStatus(booking.id, BookingStatus.ACCIDENT_IMPOUNDED, {
        actorType: 'RENTER',
        actorId: userId,
        reason: `SOS triggered: ${input.incidentType}`,
      });
    }

    const alert: SosAlertRecord = {
      alertId: randomUUID(),
      bookingId: booking.id,
      reportedByUserId: userId,
      incidentType: input.incidentType,
      escalationLevel,
      latitude: input.latitude,
      longitude: input.longitude,
      notes: input.notes ?? null,
      sceneMediaIds: input.sceneMediaIds ?? [],
      status: 'OPEN',
      remoteEngineCutoffAllowed: false,
      createdAt: new Date().toISOString(),
    };
    this.sosAlerts.set(alert.alertId, alert);

    this.notificationsService.dispatch({
      userId: booking.ownerId,
      channel: 'critical_security',
      title: `Cảnh báo SOS mức ${escalationLevel}`,
      body: `Sự cố ${input.incidentType} trên chuyến ${booking.id.slice(0, 8)} — Hotline 24/7 đã tiếp nhận.`,
      targetRole: 'OWNER',
    });

    return alert;
  }

  runOverdueSopScan(now: Date = new Date()) {
    const remindMins = this.systemConfigService.getInteger('booking.overdue_reminder_minutes');
    const escalateHours = this.systemConfigService.getInteger('booking.overdue_escalation_hours');
    const policeHours = this.systemConfigService.getInteger('booking.overdue_police_sop_hours');

    const remindedBookingIds: string[] = [];
    const escalatedToOverdueIds: string[] = [];
    const policeSopBookingIds: string[] = [];

    for (const booking of this.bookings.values()) {
      if (
        booking.status !== BookingStatus.IN_PROGRESS &&
        booking.status !== BookingStatus.OVERDUE
      ) {
        continue;
      }
      const overdueMinutes = (now.getTime() - new Date(booking.endAt).getTime()) / 60_000;
      if (overdueMinutes < remindMins) {
        continue;
      }

      if (overdueMinutes >= policeHours * 60) {
        if (booking.status === BookingStatus.IN_PROGRESS) {
          this.transitionStatus(booking.id, BookingStatus.OVERDUE, {
            actorType: 'SOP_OVERDUE_SCANNER',
            reason: `Overdue >= ${policeHours}h; locking account & preparing Police Legal Evidence Pack (no remote engine cutoff)`,
          });
        }
        const renter = this.authService.getUserById(booking.renterId);
        renter.isLockedForSop = true;
        policeSopBookingIds.push(booking.id);
      } else if (overdueMinutes >= escalateHours * 60) {
        if (booking.status === BookingStatus.IN_PROGRESS) {
          this.transitionStatus(booking.id, BookingStatus.OVERDUE, {
            actorType: 'SOP_OVERDUE_SCANNER',
            reason: `Overdue >= ${escalateHours}h without response; Ops 24/7 escalated`,
          });
        }
        escalatedToOverdueIds.push(booking.id);
      } else {
        remindedBookingIds.push(booking.id);
        this.notificationsService.dispatch({
          userId: booking.renterId,
          channel: 'booking',
          title: 'Nhắc trả xe quá hạn (T+30 phút)',
          body: 'Chuyến đi đã quá giờ trả dự kiến. Vui lòng gia hạn hoặc liên hệ chủ xe.',
          targetRole: 'RENTER',
        });
      }
    }

    return {
      remindedBookingIds,
      escalatedToOverdueIds,
      policeSopBookingIds,
      remoteEngineCutoffAllowed: false as const,
    };
  }

  runSettlement24hScan(now: Date = new Date()) {
    const windowHours = this.systemConfigService.getInteger('ttl.settlement_window_hours');
    const settledBookingIds: string[] = [];

    for (const booking of this.bookings.values()) {
      if (booking.status !== BookingStatus.SETTLEMENT_WINDOW_24H) {
        continue;
      }
      const openedAt = booking.settlementWindowOpenedAt
        ? new Date(booking.settlementWindowOpenedAt).getTime()
        : new Date(booking.endAt).getTime();
      if (now.getTime() - openedAt >= windowHours * 3600 * 1000) {
        this.completeAndSettleBooking(booking.id, 'SETTLEMENT_24H_CRON');
        settledBookingIds.push(booking.id);
      }
    }

    return { settledBookingIds };
  }

  openDispute(
    bookingId: string,
    raisedByUserId: string,
    reason: string,
    claimedAmountVnd: number,
  ): DisputeRecord {
    const booking = this.getBookingById(bookingId);
    if (booking.status !== BookingStatus.DISPUTED) {
      this.transitionStatus(booking.id, BookingStatus.DISPUTED, {
        actorType: 'OWNER_OR_OPS',
        actorId: raisedByUserId,
        reason,
      });
    }
    const dispute: DisputeRecord = {
      disputeId: randomUUID(),
      bookingId: booking.id,
      raisedByUserId,
      reason,
      claimedAmountVnd: Math.max(0, Math.round(claimedAmountVnd)),
      frozenDepositVnd: booking.paidDepositVnd || booking.securityDepositVnd,
      lossOfUseVnd: 0,
      awardedOwnerVnd: 0,
      status: 'OPEN',
      resolutionNote: null,
      resolvedAt: null,
      appealCount: 0,
      appealReason: null,
      createdAt: new Date().toISOString(),
    };
    this.disputes.set(dispute.disputeId, dispute);
    return dispute;
  }

  resolveDispute(
    disputeId: string,
    awardedOwnerVnd: number,
    resolutionNote: string,
    lossOfUseDays = 0,
  ) {
    const dispute = this.disputes.get(disputeId);
    if (!dispute) {
      throw new NotFoundException({
        code: 'DISPUTE_NOT_FOUND',
        message: `Dispute ${disputeId} not found.`,
      });
    }
    const booking = this.getBookingById(dispute.bookingId);
    const maxDays = this.systemConfigService.getInteger('dispute.loss_of_use_max_days');
    const dailyRatio = this.systemConfigService.getNumber('dispute.loss_of_use_daily_rate_ratio');
    const cappedDays = Math.min(Math.max(0, Math.round(lossOfUseDays)), maxDays);
    const lossOfUseVnd = cappedDays * Math.round(booking.dailyBaseRateVnd * dailyRatio);

    dispute.lossOfUseVnd = lossOfUseVnd;
    dispute.awardedOwnerVnd = Math.max(0, Math.round(awardedOwnerVnd)) + lossOfUseVnd;
    dispute.resolutionNote = resolutionNote;
    dispute.resolvedAt = new Date().toISOString();
    dispute.status = 'RESOLVED';

    const settled =
      booking.status === BookingStatus.COMPLETED
        ? null
        : this.completeAndSettleBooking(dispute.bookingId, 'ADMIN_DISPUTE_LEAD');
    return { dispute, settled };
  }

  appealDispute(disputeId: string, appealReason: string, now: Date = new Date()): DisputeRecord {
    const dispute = this.disputes.get(disputeId);
    if (!dispute) {
      throw new NotFoundException({
        code: 'DISPUTE_NOT_FOUND',
        message: `Dispute ${disputeId} not found.`,
      });
    }
    const maxAppeals = this.systemConfigService.getInteger('dispute.max_appeals');
    if (dispute.appealCount >= maxAppeals) {
      throw new BadRequestException({
        code: 'DISPUTE_APPEAL_LIMIT_REACHED',
        message: `Maximum ${maxAppeals} appeal allowed per dispute (BR-07).`,
      });
    }
    if (dispute.resolvedAt) {
      const slaHours = this.systemConfigService.getInteger('dispute.appeal_sla_hours');
      const hoursElapsed = (now.getTime() - new Date(dispute.resolvedAt).getTime()) / 3_600_000;
      if (hoursElapsed > slaHours) {
        throw new BadRequestException({
          code: 'DISPUTE_APPEAL_SLA_EXPIRED',
          message: `Dispute appeal window (${slaHours}h) has expired.`,
        });
      }
    }
    if (!appealReason || appealReason.trim().length < 10) {
      throw new BadRequestException({
        code: 'DISPUTE_APPEAL_REASON_REQUIRED',
        message: 'Appeal reason must be at least 10 characters.',
      });
    }

    dispute.appealCount += 1;
    dispute.appealReason = appealReason.trim();
    dispute.status = 'APPEALED';
    return dispute;
  }

  completeAndSettleBooking(bookingId: string, actorType = 'SYSTEM_SETTLEMENT') {
    const booking = this.getBookingById(bookingId);
    const owner = this.authService.getUserById(booking.ownerId);

    const taxRecord = this.taxEngineService.withholdOnOwnerGross({
      bookingId: booking.id,
      ownerId: booking.ownerId,
      rentalBaseVnd: booking.rentalBaseVnd,
      deliveryFeeVnd: booking.deliveryFeeVnd,
    });
    booking.taxWithheldVnd = taxRecord.totalTaxVnd;

    const settlement = this.ledgerService.settleCompletedBooking({
      bookingId: booking.id,
      ownerId: booking.ownerId,
      ownerIsTrusted: owner.isTrustedOwner,
      rentalBaseVnd: booking.rentalBaseVnd,
      deliveryFeeVnd: booking.deliveryFeeVnd,
      taxWithheldVnd: taxRecord.totalTaxVnd,
      ownerCommissionVnd: booking.ownerCommissionVnd,
    });

    this.transitionStatus(booking.id, BookingStatus.COMPLETED, {
      actorType,
      reason: '24h settlement window passed or dispute resolved; T+1 payout & ND 117 tax recorded',
    });

    return {
      booking,
      taxRecord,
      settlement,
    };
  }

  listSosAlerts(): SosAlertRecord[] {
    return Array.from(this.sosAlerts.values());
  }

  listDisputes(): DisputeRecord[] {
    return Array.from(this.disputes.values());
  }

  runDisputesSlaScan(now: Date = new Date()) {
    const slaHours = this.systemConfigService.getInteger('dispute.auto_stage_sla_hours');
    const escalatedToReviewIds: string[] = [];
    const autoExecutedIds: string[] = [];

    for (const dispute of this.disputes.values()) {
      const elapsedHours = (now.getTime() - new Date(dispute.createdAt).getTime()) / 3_600_000;
      if (dispute.status === 'OPEN' && elapsedHours >= slaHours) {
        dispute.status = 'UNDER_REVIEW';
        escalatedToReviewIds.push(dispute.disputeId);
      } else if (dispute.status === 'UNDER_REVIEW' && elapsedHours >= slaHours * 2) {
        this.resolveDispute(
          dispute.disputeId,
          Math.min(dispute.claimedAmountVnd, dispute.frozenDepositVnd),
          'Auto-executed on Automated Dispute Center SLA expiry (V1.5)',
          0,
        );
        autoExecutedIds.push(dispute.disputeId);
      }
    }

    return {
      slaHoursPerStage: slaHours,
      escalatedToReviewIds,
      autoExecutedIds,
    };
  }
}
