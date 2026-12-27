import {
  Body,
  Controller,
  Get,
  Headers,
  HttpCode,
  Param,
  Post,
  UseInterceptors,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { BookingStatus, SosIncidentType } from '../../common/domain.enums';
import { RateLimitBucket } from '../../common/guards/tiered-rate-limit.guard';
import { IdempotencyInterceptor } from '../../common/idempotency.interceptor';
import { SystemConfigService } from '../system-config/system-config.service';
import { BookingsService } from './bookings.service';
import { ContractInsuranceService } from './contract-insurance.service';

@Controller()
export class BookingsController {
  constructor(
    private readonly bookingsService: BookingsService,
    private readonly contractInsuranceService: ContractInsuranceService,
    private readonly systemConfigService: SystemConfigService,
  ) {}

  @Post('bookings')
  @RateLimitBucket('booking_create')
  @UseInterceptors(IdempotencyInterceptor)
  createBooking(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      vehicleId: string;
      priceQuoteId: string;
      startAt: string;
      endAt: string;
      instantBook?: boolean;
      acceptedInsuranceExclusions: boolean;
      secondaryDriverIds?: string[];
    },
  ) {
    return this.bookingsService.createBooking(userId ?? 'user-renter-001', body);
  }

  @Get('bookings/:bookingId')
  getBooking(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    return this.bookingsService.getBookingForActor(bookingId, userId, adminRole);
  }

  @Get('bookings/:bookingId/authorized-drivers')
  listAuthorizedDrivers(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    if (userId || adminRole) {
      this.bookingsService.getBookingForActor(bookingId, userId, adminRole);
    }
    return this.bookingsService.listAuthorizedDrivers(bookingId);
  }

  @Post('bookings/:bookingId/authorized-drivers')
  addSecondaryDriver(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Body() body: { driverUserId: string },
  ) {
    return this.bookingsService.addSecondaryDriver(
      bookingId,
      userId ?? 'user-renter-001',
      body.driverUserId,
    );
  }

  @Post('bookings/:bookingId/approve')
  @HttpCode(200)
  @UseInterceptors(IdempotencyInterceptor)
  approveBooking(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') ownerId?: string,
  ) {
    return this.bookingsService.approveBooking(bookingId, ownerId ?? 'user-owner-001');
  }

  @Post('bookings/:bookingId/reject')
  @HttpCode(200)
  @UseInterceptors(IdempotencyInterceptor)
  rejectBooking(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') ownerId: string | undefined,
    @Body() body: { reason?: string },
  ) {
    return this.bookingsService.rejectBooking(
      bookingId,
      ownerId ?? 'user-owner-001',
      body.reason ?? 'Owner declined request',
    );
  }

  @Post('bookings/:bookingId/cancel')
  @HttpCode(200)
  @UseInterceptors(IdempotencyInterceptor)
  cancelBooking(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Headers('x-admin-role') adminRole: string | undefined,
    @Body()
    body: {
      cancelledBy: 'RENTER' | 'OWNER' | 'SYSTEM';
      reason: string;
      isHolidayBooking?: boolean;
      isNoShow?: boolean;
    },
  ) {
    if (userId || adminRole) {
      this.bookingsService.getBookingForActor(bookingId, userId, adminRole);
    }
    return this.bookingsService.cancelBooking(bookingId, body);
  }

  @Get('bookings/:bookingId/contract')
  getContract(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    if (userId || adminRole) {
      this.bookingsService.getBookingForActor(bookingId, userId, adminRole);
    }
    return this.contractInsuranceService.getContract(bookingId);
  }

  @Post('bookings/:bookingId/contract/sign')
  @HttpCode(200)
  signContract(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Headers('x-admin-role') adminRole: string | undefined,
    @Body() body: { signerRole: 'RENTER' | 'OWNER'; otpCode: string },
  ) {
    if (userId || adminRole) {
      this.bookingsService.getBookingForActor(bookingId, userId, adminRole);
    }
    return this.contractInsuranceService.signContract(bookingId, body.signerRole, body.otpCode);
  }

  @Get('bookings/:bookingId/insurance')
  getInsurance(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    if (userId || adminRole) {
      this.bookingsService.getBookingForActor(bookingId, userId, adminRole);
    }
    return this.contractInsuranceService.getPolicy(bookingId);
  }

  @Post('bookings/:bookingId/extend')
  @HttpCode(200)
  @UseInterceptors(IdempotencyInterceptor)
  extendBooking(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Body() body: { newEndAt: string },
  ) {
    return this.bookingsService.extendBooking(bookingId, userId ?? 'user-renter-001', body);
  }

  @Post('bookings/:bookingId/early-return')
  @HttpCode(200)
  earlyReturnBooking(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Body() body: { actualReturnAt: string; notifiedAt?: string },
  ) {
    return this.bookingsService.earlyReturnBooking(bookingId, userId ?? 'user-renter-001', body);
  }

  @Post('bookings/:bookingId/call-session')
  createVirtualCallSession(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    if (userId || adminRole) {
      this.bookingsService.getBookingForActor(bookingId, userId, adminRole);
    } else {
      this.bookingsService.getBookingById(bookingId);
    }
    const expiresInSeconds = this.systemConfigService.getInteger(
      'ttl.virtual_call_session_seconds',
    );
    return {
      sessionId: randomUUID(),
      virtualNumber: '1900-8888-01',
      expiresInSeconds,
      realPhoneHidden: true as const,
    };
  }

  @Post('bookings/:bookingId/sos')
  triggerSos(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      incidentType: SosIncidentType;
      latitude: number;
      longitude: number;
      notes?: string;
      sceneMediaIds?: string[];
    },
  ) {
    return this.bookingsService.triggerSos(bookingId, userId ?? 'user-renter-001', body);
  }

  @Post('bookings/:bookingId/overdue-escalate')
  escalateOverdue(@Param('bookingId') bookingId: string) {
    return this.bookingsService.transitionStatus(bookingId, BookingStatus.OVERDUE, {
      actorType: 'OPS_24X7',
      reason:
        'Vehicle overdue > 2h without response; escalating SOP (no remote engine cutoff while moving)',
    });
  }

  @Post('bookings/:bookingId/disputes')
  openDispute(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Body() body: { reason: string; claimedAmountVnd: number },
  ) {
    return this.bookingsService.openDispute(
      bookingId,
      userId ?? 'user-owner-001',
      body.reason,
      body.claimedAmountVnd,
    );
  }

  @Post('disputes/:disputeId/appeal')
  @HttpCode(200)
  appealDispute(
    @Param('disputeId') disputeId: string,
    @Body() body: { appealReason: string },
  ) {
    return this.bookingsService.appealDispute(disputeId, body.appealReason);
  }

  @Post('bookings/:bookingId/complete')
  completeBooking(@Param('bookingId') bookingId: string) {
    return this.bookingsService.completeAndSettleBooking(bookingId);
  }
}
