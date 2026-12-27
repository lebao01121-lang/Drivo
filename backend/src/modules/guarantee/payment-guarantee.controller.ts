import {
  Body,
  Controller,
  Get,
  Headers,
  HttpCode,
  Param,
  Post,
  Query,
  UseInterceptors,
} from '@nestjs/common';
import { IdempotencyInterceptor } from '../../common/idempotency.interceptor';
import { SkipAppCheck } from '../../common/guards/app-check.guard';
import { RateLimitBucket } from '../../common/guards/tiered-rate-limit.guard';
import { AuthService } from '../auth/auth.service';
import { BookingsService } from '../bookings/bookings.service';
import { PaymentGuaranteeService, PreauthIpnPayload } from './payment-guarantee.service';

@Controller()
export class PaymentGuaranteeController {
  constructor(
    private readonly guaranteeService: PaymentGuaranteeService,
    private readonly authService: AuthService,
    private readonly bookingsService: BookingsService,
  ) {}

  @Get('guarantees/options')
  getOptions(
    @Headers('x-user-id') userId: string | undefined,
    @Query('vehicleId') vehicleId: string,
    @Query('rentalDays') rentalDays: string,
  ) {
    return this.guaranteeService.getGuaranteeOptions(
      userId ?? 'user-renter-001',
      vehicleId,
      Number(rentalDays || 2),
    );
  }

  @Post('guarantees/preauth/sessions')
  @UseInterceptors(IdempotencyInterceptor)
  createPreauthSession(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: Record<string, unknown> & {
      bookingId: string;
      holdAmountVnd: number;
      purpose: 'TRIP_SECURITY_HOLD' | 'TRAFFIC_FINE_30D';
    },
  ) {
    return this.guaranteeService.createPreauthSession(userId ?? 'user-renter-001', body);
  }

  @Get('guarantees/preauth/:preauthId')
  getPreauth(
    @Param('preauthId') preauthId: string,
    @Headers('x-user-id') userId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    const rec = this.guaranteeService.getPreauth(preauthId);
    this.assertPreauthAccess(rec.userId, rec.bookingId, userId, adminRole);
    return rec;
  }

  @Post('guarantees/preauth/:preauthId/capture')
  @HttpCode(200)
  @UseInterceptors(IdempotencyInterceptor)
  captureHold(
    @Param('preauthId') preauthId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Headers('x-admin-role') adminRole: string | undefined,
    @Body() body: { captureAmountVnd: number; reason: string; purpose?: string },
  ) {
    if (userId || adminRole) {
      const rec = this.guaranteeService.getPreauth(preauthId);
      this.assertPreauthAccess(rec.userId, rec.bookingId, userId, adminRole);
    }
    return this.guaranteeService.captureHold(preauthId, body);
  }

  @Post('guarantees/preauth/:preauthId/void')
  @HttpCode(200)
  voidHold(
    @Param('preauthId') preauthId: string,
    @Headers('x-user-id') userId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    if (userId || adminRole) {
      const rec = this.guaranteeService.getPreauth(preauthId);
      this.assertPreauthAccess(rec.userId, rec.bookingId, userId, adminRole);
    }
    return this.guaranteeService.voidHold(preauthId);
  }

  @Post('webhooks/psp/preauth-ipn')
  @HttpCode(200)
  @SkipAppCheck()
  @RateLimitBucket('webhook_ipn')
  handlePreauthIpn(
    @Headers('x-drivo-signature') signature: string | undefined,
    @Body() payload: PreauthIpnPayload,
  ) {
    return this.guaranteeService.handlePreauthIpn(payload, signature);
  }

  @Post('guarantees/mit-consents')
  createMitConsent(
    @Headers('x-user-id') userId: string | undefined,
    @Body() body: { cardTokenRef: string; scope: string; signatureProof: string },
  ) {
    return this.guaranteeService.createMitConsent(userId ?? 'user-renter-001', body);
  }

  @Post('guarantees/mit-charges')
  @UseInterceptors(IdempotencyInterceptor)
  executeMitCharge(
    @Headers('x-user-id') userId: string | undefined,
    @Body() body: { bookingId: string; mitConsentId?: string; amountVnd: number; reason: string },
  ) {
    return this.guaranteeService.executeMitCharge(userId ?? 'user-renter-001', body);
  }

  private assertPreauthAccess(
    preauthUserId: string,
    bookingId: string,
    actorUserId?: string,
    adminRole?: string,
  ): void {
    if (!actorUserId && !adminRole) {
      return;
    }
    const booking = this.bookingsService.getBookingById(bookingId);
    this.authService.assertResourceAccess(
      actorUserId,
      [preauthUserId, booking.renterId, booking.ownerId],
      adminRole,
    );
  }
}
