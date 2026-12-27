import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  createPublicKey,
  generateKeyPairSync,
  randomUUID,
  sign,
  verify,
} from 'node:crypto';
import { BookingStatus } from '../../common/domain.enums';
import { BookingsService } from '../bookings/bookings.service';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from '../vehicles/vehicles.service';

export type Tier2Permission = 'UNLOCK' | 'LOCK' | 'STATUS' | 'TRUNK';

export type Tier2RevocationReason =
  | 'CANCELLED'
  | 'DRIVER_CHANGE'
  | 'EARLY_RETURN'
  | 'OVERDUE'
  | 'DISPUTED'
  | 'SECURITY_REVOCATION';

export interface Tier2OfflineAccessTokenRecord {
  tokenSerial: string;
  bookingId: string;
  userId: string;
  devicePublicKeyFingerprint: string;
  vehicleId: string;
  iotBoxId: string;
  validFrom: string;
  validUntil: string;
  permissions: Tier2Permission[];
  payloadCanonical: string;
  ed25519SignatureHex: string;
  serverPublicKeyPem: string;
  revoked: boolean;
  remoteEngineCutoffAllowed: false;
}

export interface Tier2RevocationRecord {
  tokenSerial: string;
  bookingId: string;
  iotBoxId: string;
  reason: Tier2RevocationReason;
  mqttTopic: string;
  mqttPushStatus: 'PUBLISHED_4G_MQTT' | 'QUEUED_RETRY';
  revokedAt: string;
  remoteEngineCutoffAllowed: false;
}

@Injectable()
export class BleTokenIssuerService {
  private readonly ed25519Keys = generateKeyPairSync('ed25519');
  private readonly tokens = new Map<string, Tier2OfflineAccessTokenRecord>();
  private readonly revocations = new Map<string, Tier2RevocationRecord>();

  constructor(
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly systemConfigService: SystemConfigService,
    private readonly bookingsService: BookingsService,
    private readonly vehiclesService: VehiclesService,
  ) {}

  getServerPublicKeyPem(): string {
    return this.ed25519Keys.publicKey.export({ type: 'spki', format: 'pem' }).toString();
  }

  issueOfflineAccessToken(
    userId: string,
    input: {
      bookingId: string;
      devicePublicKeyFingerprint: string;
      iotBoxId: string;
      permissions?: Tier2Permission[];
    },
  ): Tier2OfflineAccessTokenRecord {
    if (!this.featureFlagsService.isEnabled('flag_v20_tier2_iot_keyless')) {
      throw new ForbiddenException({
        code: 'TIER2_IOT_KEYLESS_FLAG_DISABLED',
        message: 'Feature flag flag_v20_tier2_iot_keyless is currently disabled.',
      });
    }

    if (!input.devicePublicKeyFingerprint || input.devicePublicKeyFingerprint.trim().length < 8) {
      throw new BadRequestException({
        code: 'INVALID_DEVICE_KEY_FINGERPRINT',
        message: 'Valid devicePublicKeyFingerprint is required to bind OfflineAccessToken.',
      });
    }

    const booking = this.bookingsService.getBookingById(input.bookingId);
    if (booking.renterId !== userId) {
      throw new ForbiddenException({
        code: 'TIER2_TOKEN_FORBIDDEN_ACTOR',
        message: 'Only the verified booking renter can receive the Tier-2 OfflineAccessToken.',
      });
    }

    if (
      booking.status !== BookingStatus.READY_FOR_HANDOVER &&
      booking.status !== BookingStatus.IN_PROGRESS
    ) {
      throw new ForbiddenException({
        code: 'TIER2_TOKEN_INVALID_BOOKING_STATE',
        message: `OfflineAccessToken can only be issued on READY_FOR_HANDOVER or IN_PROGRESS (current: ${booking.status}).`,
      });
    }

    const vehicle = this.vehiclesService.getVehicleById(booking.vehicleId);
    if (!vehicle.isIotTier2Certified) {
      throw new ForbiddenException({
        code: 'VEHICLE_NOT_TIER2_IOT_CERTIFIED',
        message: `Vehicle ${vehicle.id} lacks regulatory & insurer certification (is_iot_tier2_certified == false).`,
      });
    }

    const earlyLeadMinutes = this.systemConfigService.getInteger(
      'iot.tier2_token_early_lead_minutes',
    );
    const bookingStartMs = new Date(booking.startAt).getTime();
    const validFromMs = Math.min(Date.now(), bookingStartMs - earlyLeadMinutes * 60 * 1000);
    const validFrom = new Date(validFromMs).toISOString();
    const validUntil = booking.endAt;
    const tokenSerial = `DRIVO-T2-${randomUUID().replace(/-/g, '').slice(0, 16).toUpperCase()}`;
    const permissions: Tier2Permission[] =
      input.permissions && input.permissions.length > 0
        ? input.permissions
        : ['UNLOCK', 'LOCK', 'STATUS'];
    const iotBoxId = input.iotBoxId || vehicle.iotBoxId || `iot-box-${vehicle.id}`;

    const canonicalObj = {
      token_serial: tokenSerial,
      booking_id: booking.id,
      user_id: userId,
      device_public_key_fingerprint: input.devicePublicKeyFingerprint.trim(),
      vehicle_id: vehicle.id,
      iot_box_id: iotBoxId,
      valid_from: validFrom,
      valid_until: validUntil,
      permissions,
    };
    const payloadCanonical = JSON.stringify(canonicalObj);
    const signature = sign(null, Buffer.from(payloadCanonical, 'utf8'), this.ed25519Keys.privateKey);
    const serverPublicKeyPem = this.getServerPublicKeyPem();

    const record: Tier2OfflineAccessTokenRecord = {
      tokenSerial,
      bookingId: booking.id,
      userId,
      devicePublicKeyFingerprint: input.devicePublicKeyFingerprint.trim(),
      vehicleId: vehicle.id,
      iotBoxId,
      validFrom,
      validUntil,
      permissions,
      payloadCanonical,
      ed25519SignatureHex: signature.toString('hex'),
      serverPublicKeyPem,
      revoked: false,
      remoteEngineCutoffAllowed: false,
    };
    this.tokens.set(tokenSerial, record);
    return record;
  }

  verifyOfflineAccessToken(input: {
    tokenSerial: string;
    payloadCanonical: string;
    ed25519SignatureHex: string;
    devicePublicKeyFingerprint: string;
    serverPublicKeyPem?: string;
    now?: Date;
  }) {
    const publicKey = input.serverPublicKeyPem
      ? createPublicKey(input.serverPublicKeyPem)
      : this.ed25519Keys.publicKey;

    let signatureValid = false;
    try {
      signatureValid = verify(
        null,
        Buffer.from(input.payloadCanonical, 'utf8'),
        publicKey,
        Buffer.from(input.ed25519SignatureHex, 'hex'),
      );
    } catch {
      signatureValid = false;
    }

    let parsed: {
      token_serial?: string;
      device_public_key_fingerprint?: string;
      valid_from?: string;
      valid_until?: string;
    } = {};
    try {
      parsed = JSON.parse(input.payloadCanonical) as typeof parsed;
    } catch {
      return {
        valid: false,
        signatureValid: false,
        withinWindow: false,
        revoked: false,
        deviceBound: false,
        reason: 'INVALID_CANONICAL_PAYLOAD',
      };
    }

    const nowMs = (input.now ?? new Date()).getTime();
    const validFromMs = parsed.valid_from ? new Date(parsed.valid_from).getTime() : 0;
    const validUntilMs = parsed.valid_until ? new Date(parsed.valid_until).getTime() : 0;
    const withinWindow = nowMs >= validFromMs && nowMs <= validUntilMs;
    const revoked =
      this.revocations.has(input.tokenSerial) ||
      Boolean(this.tokens.get(input.tokenSerial)?.revoked);
    const deviceBound =
      parsed.token_serial === input.tokenSerial &&
      parsed.device_public_key_fingerprint === input.devicePublicKeyFingerprint;

    let reason: string | null = null;
    if (!signatureValid) reason = 'ED25519_SIGNATURE_INVALID';
    else if (revoked) reason = 'TOKEN_REVOKED_ON_REVOCATION_LIST';
    else if (!deviceBound) reason = 'DEVICE_FINGERPRINT_MISMATCH';
    else if (!withinWindow) reason = 'TOKEN_OUTSIDE_VALID_TIME_WINDOW';

    return {
      valid: signatureValid && withinWindow && !revoked && deviceBound,
      signatureValid,
      withinWindow,
      revoked,
      deviceBound,
      reason,
    };
  }

  revokeToken(tokenSerial: string, reason: Tier2RevocationReason): Tier2RevocationRecord {
    const token = this.tokens.get(tokenSerial);
    if (!token) {
      throw new NotFoundException({
        code: 'TIER2_TOKEN_NOT_FOUND',
        message: `Tier-2 OfflineAccessToken ${tokenSerial} not found.`,
      });
    }

    token.revoked = true;
    // Push token_serial to 4G MQTT RevocationList — ONLY revokes door/key access, NEVER engine cut-off!
    const mqttTopic = `drivo/iot/tier2/${token.iotBoxId}/revocations`;
    const entry: Tier2RevocationRecord = {
      tokenSerial: token.tokenSerial,
      bookingId: token.bookingId,
      iotBoxId: token.iotBoxId,
      reason,
      mqttTopic,
      mqttPushStatus: 'PUBLISHED_4G_MQTT',
      revokedAt: new Date().toISOString(),
      remoteEngineCutoffAllowed: false,
    };
    this.revocations.set(tokenSerial, entry);
    return entry;
  }

  getTokenBySerial(tokenSerial: string): Tier2OfflineAccessTokenRecord | undefined {
    return this.tokens.get(tokenSerial);
  }

  listRevocations(): Tier2RevocationRecord[] {
    return Array.from(this.revocations.values());
  }
}
