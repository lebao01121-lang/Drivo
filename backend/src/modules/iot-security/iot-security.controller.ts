import { Body, Controller, Get, Headers, HttpCode, Param, Post } from '@nestjs/common';
import { RateLimitBucket } from '../../common/guards/tiered-rate-limit.guard';
import { BookingsService } from '../bookings/bookings.service';
import { GpsTelemetryInput, IotGatewayService } from './iot-gateway.service';
import { KeyAccessService } from './key-access.service';

@Controller()
export class IotSecurityController {
  constructor(
    private readonly iotGatewayService: IotGatewayService,
    private readonly keyAccessService: KeyAccessService,
    private readonly bookingsService: BookingsService,
  ) {}

  @Post('iot/telemetry')
  @HttpCode(200)
  ingestTelemetry(@Body() body: GpsTelemetryInput) {
    return this.iotGatewayService.ingestTelemetry(body);
  }

  @Get('bookings/:bookingId/gps-tracking')
  getOwnerGpsTracking(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    if (userId || adminRole) {
      this.bookingsService.getBookingForActor(bookingId, userId, adminRole);
    }
    return this.iotGatewayService.getOwnerGpsTracking(bookingId);
  }

  @Post('bookings/:bookingId/gps-false-alarm-response')
  @HttpCode(200)
  submitFalseAlarmResponse(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Headers('x-admin-role') adminRole: string | undefined,
    @Body() body: { reasonCode: 'UNDERGROUND_BASEMENT' | 'CAR_WASH_MAINTENANCE' },
  ) {
    if (userId || adminRole) {
      this.bookingsService.getBookingForActor(bookingId, userId, adminRole);
    }
    return this.iotGatewayService.submitRenterFalseAlarmResponse(bookingId, body.reasonCode);
  }

  @Post('key-access/tier1/pin')
  @RateLimitBucket('ble_unlock')
  issueTier1Pin(
    @Headers('x-user-id') userId: string | undefined,
    @Body() body: { bookingId: string; biometricReauthProof: string },
  ) {
    return this.keyAccessService.issueTier1KeyboxPin(userId ?? 'user-renter-001', body);
  }

  @Post('dev/ble-spike/offline-token')
  issueDevBleOfflineToken(
    @Body()
    body: {
      bookingId: string;
      deviceId: string;
      vehicleId: string;
      clientPublicKeyHex: string;
    },
  ) {
    return this.keyAccessService.issueDevBleOfflineToken(body);
  }

  @Post('dev/ble-spike/challenge-verify')
  @HttpCode(200)
  verifyDevBleChallenge(
    @Body() body: { tokenId: string; challengeNonce: string; signatureHex: string },
  ) {
    return this.keyAccessService.verifyDevBleChallenge(body);
  }
}
