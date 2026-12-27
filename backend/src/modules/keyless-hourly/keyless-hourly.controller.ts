import { Body, Controller, Get, Headers, HttpCode, Optional, Param, Post } from '@nestjs/common';
import { RateLimitBucket } from '../../common/guards/tiered-rate-limit.guard';
import { BookingsService } from '../bookings/bookings.service';
import {
  BleTokenIssuerService,
  Tier2Permission,
  Tier2RevocationReason,
} from './ble-token-issuer.service';
import { HourlyDurationOption, HourlyRentalService } from './hourly-rental.service';
import { KeylessFallbackService } from './keyless-fallback.service';

@Controller()
export class KeylessHourlyController {
  constructor(
    private readonly bleTokenIssuerService: BleTokenIssuerService,
    private readonly keylessFallbackService: KeylessFallbackService,
    private readonly hourlyRentalService: HourlyRentalService,
    @Optional() private readonly bookingsService?: BookingsService,
  ) {}

  @Post('key-access/tier2/tokens/issue')
  @RateLimitBucket('ble_unlock')
  issueTier2Token(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      bookingId: string;
      devicePublicKeyFingerprint: string;
      iotBoxId: string;
      permissions?: Tier2Permission[];
    },
  ) {
    return this.bleTokenIssuerService.issueOfflineAccessToken(userId ?? 'user-renter-001', body);
  }

  @Post('key-access/tier2/tokens/verify')
  @HttpCode(200)
  @RateLimitBucket('ble_unlock')
  verifyTier2Token(
    @Body()
    body: {
      tokenSerial: string;
      payloadCanonical: string;
      ed25519SignatureHex: string;
      devicePublicKeyFingerprint: string;
      serverPublicKeyPem?: string;
    },
  ) {
    return this.bleTokenIssuerService.verifyOfflineAccessToken(body);
  }

  @Post('key-access/tier2/tokens/:tokenSerial/revoke')
  @HttpCode(200)
  revokeTier2Token(
    @Param('tokenSerial') tokenSerial: string,
    @Headers('x-user-id') userId: string | undefined,
    @Headers('x-admin-role') adminRole: string | undefined,
    @Body() body: { reason: Tier2RevocationReason },
  ) {
    if (this.bookingsService && (userId || adminRole)) {
      const token = this.bleTokenIssuerService.getTokenBySerial(tokenSerial);
      if (token) {
        this.bookingsService.getBookingForActor(token.bookingId, userId, adminRole);
      }
    }
    return this.bleTokenIssuerService.revokeToken(tokenSerial, body.reason);
  }

  @Get('key-access/tier2/revocations')
  listTier2Revocations() {
    return this.bleTokenIssuerService.listRevocations();
  }

  @Post('key-access/tier2/fallback')
  @RateLimitBucket('ble_unlock')
  triggerFallback(
    @Headers('x-user-id') userId: string | undefined,
    @Headers('x-admin-role') adminRole: string | undefined,
    @Body()
    body: {
      bookingId: string;
      failedTier: 'L1_BLE_4G' | 'L2_KEYPAD_OTP';
      failureReason: string;
      biometricReauthProof?: string;
    },
  ) {
    if (this.bookingsService && (userId || adminRole)) {
      this.bookingsService.getBookingForActor(body.bookingId, userId, adminRole);
    }
    return this.keylessFallbackService.triggerFallback(userId ?? 'user-renter-001', body);
  }

  @Post('key-access/tier2/telemetry')
  @HttpCode(200)
  ingestTelemetry(
    @Body()
    body: {
      bookingId: string;
      vehicleId: string;
      iotBoxId: string;
      channel: 'BLE' | 'CELLULAR_4G' | 'KEYPAD_OTP' | 'SMART_KEYBOX';
      success: boolean;
      latencyMs: number;
      batteryVolts: number;
      errorCode?: string | null;
    },
  ) {
    return this.keylessFallbackService.ingestTelemetry(body);
  }

  @Get('key-access/tier2/telemetry/summary')
  getTelemetrySummary() {
    return this.keylessFallbackService.getTelemetrySummary();
  }

  @Post('hourly/quotes')
  createHourlyQuote(
    @Body()
    body: {
      vehicleId: string;
      durationHours: HourlyDurationOption;
      startAt: string;
    },
  ) {
    return this.hourlyRentalService.createHourlyQuote(body);
  }

  @Post('hourly/bookings')
  @RateLimitBucket('booking_create')
  createHourlyBooking(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
      hourlyQuoteId: string;
      acceptedInsuranceExclusions: boolean;
    },
  ) {
    return this.hourlyRentalService.createHourlyBooking(userId ?? 'user-renter-001', body);
  }

  @Post('handovers/offline-basement-sync')
  @HttpCode(200)
  syncOfflineBasementReturn(
    @Headers('x-user-id') userId: string | undefined,
    @Body()
    body: {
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
  ) {
    return this.hourlyRentalService.syncOfflineBasementReturn(userId ?? 'user-renter-001', body);
  }
}
