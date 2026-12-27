import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { createHash, generateKeyPairSync, randomInt, randomUUID, sign, verify } from 'node:crypto';
import { BookingStatus } from '../../common/domain.enums';
import { BookingsService } from '../bookings/bookings.service';
import { ContractInsuranceService } from '../bookings/contract-insurance.service';
import { SystemConfigService } from '../system-config/system-config.service';

export interface DevBleOfflineTokenRecord {
  tokenId: string;
  bookingId: string;
  deviceId: string;
  vehicleId: string;
  clientPublicKeyHex: string;
  validFrom: string;
  validUntil: string;
  tokenPayload: string;
  serverEd25519SignatureHex: string;
  serverPublicKeyPem: string;
}

@Injectable()
export class KeyAccessService {
  private readonly bleTokens = new Map<string, DevBleOfflineTokenRecord>();
  private readonly ed25519Keys = generateKeyPairSync('ed25519');

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly bookingsService: BookingsService,
    private readonly contractInsuranceService: ContractInsuranceService,
  ) {}

  issueTier1KeyboxPin(
    userId: string,
    input: { bookingId: string; biometricReauthProof: string },
  ) {
    if (!input.biometricReauthProof || input.biometricReauthProof.trim().length < 4) {
      throw new BadRequestException({
        code: 'BIOMETRIC_REAUTH_REQUIRED',
        message: 'Biometric local_auth verification is mandatory to reveal Tier-1 Key-box PIN.',
      });
    }

    const booking = this.bookingsService.getBookingById(input.bookingId);
    if (booking.renterId !== userId) {
      throw new ForbiddenException({
        code: 'KEYBOX_FORBIDDEN_ACTOR',
        message: 'Only the verified booking renter can retrieve the Tier-1 Key-box PIN.',
      });
    }

    // Strict preconditions: 100% payment + signed contract + 16+ pt Check-in completed (IN_PROGRESS)
    if (
      booking.paidRentalVnd < booking.totalCustomerVnd ||
      booking.status !== BookingStatus.IN_PROGRESS
    ) {
      throw new ForbiddenException({
        code: 'KEYBOX_PRECONDITIONS_NOT_MET',
        message:
          'Tier-1 Key-box PIN requires 100% online payment, signed contract, and completed 16+ point Check-in (IN_PROGRESS).',
      });
    }

    const contract = this.contractInsuranceService.getOptionalContract(booking.id);
    if (!contract || !contract.renterSigned) {
      throw new ForbiddenException({
        code: 'SIGNED_CONTRACT_REQUIRED_FOR_KEYBOX',
        message: 'Electronic rental contract must be signed before issuing Tier-1 Key-box PIN.',
      });
    }

    const ttlMinutes = this.systemConfigService.getInteger('key_access.tier1_pin_ttl_minutes');
    const pinCode = String(randomInt(100000, 999999));
    return {
      pinId: randomUUID(),
      bookingId: booking.id,
      tier: 'TIER_1_SMART_KEYBOX' as const,
      oneTimePin: pinCode,
      pinHashSha256: createHash('sha256').update(pinCode).digest('hex'),
      validFrom: new Date().toISOString(),
      expiresAt: new Date(Date.now() + ttlMinutes * 60 * 1000).toISOString(),
      requiresFlagSecure: true as const,
    };
  }

  issueDevBleOfflineToken(input: {
    bookingId: string;
    deviceId: string;
    vehicleId: string;
    clientPublicKeyHex: string;
  }): DevBleOfflineTokenRecord {
    if (process.env.NODE_ENV === 'production') {
      throw new ForbiddenException({
        code: 'DEV_BLE_SPIKE_DISABLED_IN_PROD',
        message: 'V2.0 BLE Offline Token Spike is strictly gated to dev/test environments.',
      });
    }

    const validFrom = new Date().toISOString();
    const validUntil = new Date(Date.now() + 24 * 3600 * 1000).toISOString();
    const tokenId = randomUUID();
    const tokenPayload = JSON.stringify({
      tokenId,
      bookingId: input.bookingId,
      deviceId: input.deviceId,
      vehicleId: input.vehicleId,
      clientPublicKeyHex: input.clientPublicKeyHex,
      validFrom,
      validUntil,
    });
    const sig = sign(null, Buffer.from(tokenPayload, 'utf8'), this.ed25519Keys.privateKey);
    const serverPublicKeyPem = this.ed25519Keys.publicKey
      .export({ type: 'spki', format: 'pem' })
      .toString();

    const record: DevBleOfflineTokenRecord = {
      tokenId,
      bookingId: input.bookingId,
      deviceId: input.deviceId,
      vehicleId: input.vehicleId,
      clientPublicKeyHex: input.clientPublicKeyHex,
      validFrom,
      validUntil,
      tokenPayload,
      serverEd25519SignatureHex: sig.toString('hex'),
      serverPublicKeyPem,
    };
    this.bleTokens.set(tokenId, record);
    return record;
  }

  verifyDevBleChallenge(input: {
    tokenId: string;
    challengeNonce: string;
    signatureHex: string;
  }) {
    if (process.env.NODE_ENV === 'production') {
      throw new ForbiddenException({
        code: 'DEV_BLE_SPIKE_DISABLED_IN_PROD',
        message: 'V2.0 BLE Offline Token Spike is strictly gated to dev/test environments.',
      });
    }
    const token = this.bleTokens.get(input.tokenId);
    if (!token) {
      throw new NotFoundException({ code: 'BLE_TOKEN_NOT_FOUND', message: 'BLE token not found.' });
    }
    const serverSigValid = verify(
      null,
      Buffer.from(token.tokenPayload, 'utf8'),
      this.ed25519Keys.publicKey,
      Buffer.from(token.serverEd25519SignatureHex, 'hex'),
    );
    const notExpired = Date.now() < new Date(token.validUntil).getTime();
    const expectedChallengeProof = createHash('sha256')
      .update(`${token.tokenId}|${input.challengeNonce}|${token.clientPublicKeyHex}`)
      .digest('hex');
    const challengeVerified =
      serverSigValid &&
      notExpired &&
      input.signatureHex.toLowerCase() === expectedChallengeProof.toLowerCase();

    return {
      tokenId: token.tokenId,
      serverTokenAuthentic: serverSigValid,
      withinTimeWindow: notExpired,
      challengeVerified,
      unlockCommandIssued: challengeVerified,
    };
  }
}
