import {
  CanActivate,
  ExecutionContext,
  Injectable,
  Optional,
  SetMetadata,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { createHmac, createVerify, timingSafeEqual } from 'node:crypto';
import { Request } from 'express';
import { SystemConfigService } from '../../modules/system-config/system-config.service';

export const SKIP_APP_CHECK_METADATA_KEY = 'drivo:skip_app_check';

export const SkipAppCheck = () => SetMetadata(SKIP_APP_CHECK_METADATA_KEY, true);

export type AppCheckAttestationProvider =
  | 'PLAY_INTEGRITY'
  | 'APP_ATTEST'
  | 'DEVICE_CHECK'
  | 'DEBUG_PROVIDER';

export interface AppCheckTokenPayload {
  iss: string;
  aud: string | string[];
  sub: string;
  iat: number;
  exp: number;
  attestation_provider: AppCheckAttestationProvider;
}

export interface VerifiedAppCheckContext {
  enforced: boolean;
  verified: boolean;
  appId: string | null;
  provider: AppCheckAttestationProvider | null;
}

const VALID_ATTESTATION_PROVIDERS: readonly AppCheckAttestationProvider[] = [
  'PLAY_INTEGRITY',
  'APP_ATTEST',
  'DEVICE_CHECK',
  'DEBUG_PROVIDER',
];

const DEFAULT_PROJECT_AUD = 'projects/drivo-vn-prod';
const DEFAULT_ISSUER_PREFIX = 'https://firebaseappcheck.googleapis.com/';
const DEFAULT_DEV_APP_CHECK_SECRET = 'local_dev_firebase_app_check_hmac_verifier_placeholder';

export function signAppCheckTestToken(
  overrides?: Partial<AppCheckTokenPayload>,
  secret?: string,
): string {
  const nowSec = Math.floor(Date.now() / 1000);
  const projectAud = process.env.FIREBASE_PROJECT_AUDIENCE ?? DEFAULT_PROJECT_AUD;
  const header = Buffer.from(JSON.stringify({ alg: 'HS256', typ: 'JWT' }), 'utf8').toString(
    'base64url',
  );
  const payload: AppCheckTokenPayload = {
    iss: `${DEFAULT_ISSUER_PREFIX}${projectAud.replace('projects/', '')}`,
    aud: [projectAud],
    sub: '1:889900112233:android:drivo_vn_app_id',
    iat: nowSec,
    exp: nowSec + 3600,
    attestation_provider: 'PLAY_INTEGRITY',
    ...overrides,
  };
  const payloadB64 = Buffer.from(JSON.stringify(payload), 'utf8').toString('base64url');
  const signingSecret = secret ?? process.env.FIREBASE_APP_CHECK_SECRET ?? DEFAULT_DEV_APP_CHECK_SECRET;
  const signature = createHmac('sha256', signingSecret)
    .update(`${header}.${payloadB64}`)
    .digest('base64url');
  return `${header}.${payloadB64}.${signature}`;
}

@Injectable()
export class AppCheckGuard implements CanActivate {
  private readonly rejectedByReason = new Map<string, number>();

  constructor(
    private readonly reflector: Reflector,
    @Optional() private readonly systemConfigService?: SystemConfigService,
  ) {}

  canActivate(context: ExecutionContext): boolean {
    const skip = this.reflector.getAllAndOverride<boolean>(SKIP_APP_CHECK_METADATA_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (skip) {
      return true;
    }

    const req = context.switchToHttp().getRequest<Request & { appCheck?: VerifiedAppCheckContext }>();
    const rawHeader = req.headers['x-firebase-appcheck'];
    const token = Array.isArray(rawHeader) ? rawHeader[0]?.trim() : rawHeader?.trim();
    const enforced = this.isEnforced();

    if (!token) {
      if (!enforced) {
        req.appCheck = {
          enforced: false,
          verified: false,
          appId: null,
          provider: null,
        };
        return true;
      }
      this.recordRejection('MISSING_TOKEN');
      throw new UnauthorizedException({
        code: 'APP_CHECK_TOKEN_REQUIRED',
        message: 'Missing X-Firebase-AppCheck attestation token (Play Integrity / App Attest).',
      });
    }

    const verified = this.verifyToken(token);
    req.appCheck = {
      enforced,
      verified: true,
      appId: verified.sub,
      provider: verified.attestation_provider,
    };
    return true;
  }

  isEnforced(): boolean {
    const envFlag = (process.env.APP_CHECK_ENFORCE ?? '').trim().toLowerCase();
    if (envFlag === 'true' || envFlag === '1') {
      return true;
    }
    if (envFlag === 'false' || envFlag === '0') {
      return false;
    }
    const nodeEnv = (process.env.NODE_ENV ?? 'development').trim().toLowerCase();
    if (nodeEnv === 'production' || nodeEnv === 'staging') {
      return true;
    }
    if (this.systemConfigService) {
      try {
        return this.systemConfigService.getBoolean('security.app_check_enforced');
      } catch {
        return false;
      }
    }
    return false;
  }

  verifyToken(token: string): AppCheckTokenPayload {
    const parts = token.split('.');
    if (parts.length !== 3) {
      this.recordRejection('MALFORMED_JWT');
      throw new UnauthorizedException({
        code: 'APP_CHECK_TOKEN_INVALID',
        message: 'X-Firebase-AppCheck token must be a compact signed JWT.',
      });
    }

    const [headerB64, payloadB64, sigB64] = parts;
    let header: { alg?: string; typ?: string };
    let payload: Partial<AppCheckTokenPayload>;
    try {
      header = JSON.parse(Buffer.from(headerB64, 'base64url').toString('utf8')) as {
        alg?: string;
        typ?: string;
      };
      payload = JSON.parse(
        Buffer.from(payloadB64, 'base64url').toString('utf8'),
      ) as Partial<AppCheckTokenPayload>;
    } catch {
      this.recordRejection('MALFORMED_JSON');
      throw new UnauthorizedException({
        code: 'APP_CHECK_TOKEN_INVALID',
        message: 'Unable to parse X-Firebase-AppCheck JWT header or payload.',
      });
    }

    const signingInput = `${headerB64}.${payloadB64}`;
    let signatureValid = false;

    if (header.alg === 'RS256') {
      const pubKeyPem = process.env.FIREBASE_APP_CHECK_PUBLIC_KEY_PEM;
      if (pubKeyPem) {
        try {
          const verifier = createVerify('RSA-SHA256');
          verifier.update(signingInput);
          verifier.end();
          signatureValid = verifier.verify(pubKeyPem, Buffer.from(sigB64, 'base64url'));
        } catch {
          signatureValid = false;
        }
      }
    } else if (header.alg === 'HS256') {
      const secret = process.env.FIREBASE_APP_CHECK_SECRET ?? DEFAULT_DEV_APP_CHECK_SECRET;
      const expected = createHmac('sha256', secret).update(signingInput).digest();
      const actual = Buffer.from(sigB64, 'base64url');
      signatureValid = expected.length === actual.length && timingSafeEqual(expected, actual);
    }

    if (!signatureValid) {
      this.recordRejection('INVALID_SIGNATURE');
      throw new UnauthorizedException({
        code: 'APP_CHECK_SIGNATURE_INVALID',
        message: 'X-Firebase-AppCheck cryptographic signature verification failed.',
      });
    }

    const nowSec = Math.floor(Date.now() / 1000);
    if (typeof payload.exp !== 'number' || payload.exp <= nowSec) {
      this.recordRejection('EXPIRED_TOKEN');
      throw new UnauthorizedException({
        code: 'APP_CHECK_TOKEN_EXPIRED',
        message: 'X-Firebase-AppCheck token has expired.',
      });
    }

    const expectedAud = process.env.FIREBASE_PROJECT_AUDIENCE ?? DEFAULT_PROJECT_AUD;
    const audiences = Array.isArray(payload.aud)
      ? payload.aud
      : typeof payload.aud === 'string'
        ? [payload.aud]
        : [];
    if (!audiences.includes(expectedAud)) {
      this.recordRejection('AUDIENCE_MISMATCH');
      throw new UnauthorizedException({
        code: 'APP_CHECK_AUDIENCE_INVALID',
        message: 'X-Firebase-AppCheck token audience does not match Drivo Firebase project.',
      });
    }

    if (typeof payload.iss !== 'string' || !payload.iss.startsWith(DEFAULT_ISSUER_PREFIX)) {
      this.recordRejection('ISSUER_INVALID');
      throw new UnauthorizedException({
        code: 'APP_CHECK_ISSUER_INVALID',
        message: 'X-Firebase-AppCheck token issuer is invalid.',
      });
    }

    if (typeof payload.sub !== 'string' || payload.sub.trim().length < 4) {
      this.recordRejection('SUBJECT_INVALID');
      throw new UnauthorizedException({
        code: 'APP_CHECK_APP_ID_INVALID',
        message: 'X-Firebase-AppCheck token subject (Firebase App ID) is missing.',
      });
    }

    if (
      !payload.attestation_provider ||
      !VALID_ATTESTATION_PROVIDERS.includes(payload.attestation_provider)
    ) {
      this.recordRejection('PROVIDER_INVALID');
      throw new UnauthorizedException({
        code: 'APP_CHECK_PROVIDER_INVALID',
        message: 'X-Firebase-AppCheck attestation provider must be Play Integrity or App Attest.',
      });
    }

    const nodeEnv = (process.env.NODE_ENV ?? 'development').trim().toLowerCase();
    if (nodeEnv === 'production' && payload.attestation_provider === 'DEBUG_PROVIDER') {
      this.recordRejection('DEBUG_PROVIDER_FORBIDDEN_IN_PROD');
      throw new UnauthorizedException({
        code: 'APP_CHECK_DEBUG_PROVIDER_FORBIDDEN',
        message: 'Firebase App Check DEBUG_PROVIDER is prohibited in production.',
      });
    }

    return payload as AppCheckTokenPayload;
  }

  getRejectionCounts(): Record<string, number> {
    const out: Record<string, number> = {};
    for (const [reason, count] of this.rejectedByReason.entries()) {
      out[reason] = count;
    }
    return out;
  }

  private recordRejection(reason: string): void {
    this.rejectedByReason.set(reason, (this.rejectedByReason.get(reason) ?? 0) + 1);
  }
}
