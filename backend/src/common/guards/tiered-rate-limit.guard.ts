import {
  CanActivate,
  ExecutionContext,
  HttpException,
  HttpStatus,
  Injectable,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { Request, Response } from 'express';
import { RateLimitBucketName } from '../domain.enums';
import { SystemConfigService } from '../../modules/system-config/system-config.service';

export const RATE_LIMIT_BUCKET_METADATA_KEY = 'drivo:rate_limit_bucket';

export const RateLimitBucket = (bucket: RateLimitBucketName) =>
  SetMetadata(RATE_LIMIT_BUCKET_METADATA_KEY, bucket);

interface BucketWindowState {
  timestampsMs: number[];
}

@Injectable()
export class TieredRateLimitGuard implements CanActivate {
  private readonly store = new Map<string, BucketWindowState>();
  private readonly rejectedByBucket = new Map<RateLimitBucketName, number>();

  constructor(
    private readonly reflector: Reflector,
    private readonly systemConfigService: SystemConfigService,
  ) {}

  canActivate(context: ExecutionContext): boolean {
    const bucket = this.reflector.getAllAndOverride<RateLimitBucketName | undefined>(
      RATE_LIMIT_BUCKET_METADATA_KEY,
      [context.getHandler(), context.getClass()],
    );

    if (!bucket) {
      return true;
    }

    const http = context.switchToHttp();
    const req = http.getRequest<Request>();
    const res = http.getResponse<Response>();

    const maxRequests = Math.max(
      1,
      this.systemConfigService.getInteger(`rate_limit.${bucket}.max_requests`),
    );
    const windowSeconds = Math.max(
      1,
      this.systemConfigService.getInteger(`rate_limit.${bucket}.window_seconds`),
    );
    const windowMs = windowSeconds * 1000;
    const nowMs = Date.now();
    const subjectKey = this.extractSubjectKey(bucket, req);
    const compositeKey = `${bucket}:${subjectKey}`;

    const state = this.store.get(compositeKey) ?? { timestampsMs: [] };
    const cutoff = nowMs - windowMs;
    state.timestampsMs = state.timestampsMs.filter((ts) => ts > cutoff);

    if (state.timestampsMs.length >= maxRequests) {
      const oldestMs = state.timestampsMs[0] ?? nowMs;
      const retryAfterSeconds = Math.max(1, Math.ceil((oldestMs + windowMs - nowMs) / 1000));
      const resetEpochSeconds = Math.ceil((oldestMs + windowMs) / 1000);

      res.setHeader('Retry-After', String(retryAfterSeconds));
      res.setHeader('X-RateLimit-Limit', String(maxRequests));
      res.setHeader('X-RateLimit-Remaining', '0');
      res.setHeader('X-RateLimit-Reset', String(resetEpochSeconds));
      res.setHeader('X-RateLimit-Bucket', bucket);

      this.rejectedByBucket.set(bucket, (this.rejectedByBucket.get(bucket) ?? 0) + 1);

      throw new HttpException(
        {
          code: 'RATE_LIMIT_EXCEEDED',
          bucket,
          limit: maxRequests,
          windowSeconds,
          retryAfterSeconds,
          message: `Too many requests for bucket "${bucket}". Retry after ${retryAfterSeconds}s.`,
        },
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }

    state.timestampsMs.push(nowMs);
    this.store.set(compositeKey, state);

    const remaining = Math.max(0, maxRequests - state.timestampsMs.length);
    const resetEpochSeconds = Math.ceil((state.timestampsMs[0] + windowMs) / 1000);
    res.setHeader('X-RateLimit-Limit', String(maxRequests));
    res.setHeader('X-RateLimit-Remaining', String(remaining));
    res.setHeader('X-RateLimit-Reset', String(resetEpochSeconds));
    res.setHeader('X-RateLimit-Bucket', bucket);

    return true;
  }

  getRejectionCounts(): Record<string, number> {
    const out: Record<string, number> = {};
    for (const [bucket, count] of this.rejectedByBucket.entries()) {
      out[bucket] = count;
    }
    return out;
  }

  resetBuckets(): void {
    this.store.clear();
  }

  private extractSubjectKey(bucket: RateLimitBucketName, req: Request): string {
    const body = (req.body ?? {}) as Record<string, unknown>;
    const userIdHeader = this.readHeader(req, 'x-user-id');
    const forwardedFor = this.readHeader(req, 'x-forwarded-for')?.split(',')[0]?.trim();
    const clientIp = forwardedFor || req.ip || req.socket?.remoteAddress || 'unknown-ip';

    if (bucket === 'otp') {
      const phone = typeof body.phoneNumber === 'string' ? body.phoneNumber.trim() : '';
      const challengeId = typeof body.challengeId === 'string' ? body.challengeId.trim() : '';
      return phone || challengeId || userIdHeader || clientIp;
    }
    if (bucket === 'webhook_ipn') {
      const pspSource = this.readHeader(req, 'x-psp-source');
      return pspSource || clientIp;
    }
    return userIdHeader || clientIp;
  }

  private readHeader(req: Request, name: string): string | undefined {
    const raw = req.headers[name];
    if (Array.isArray(raw)) {
      return raw[0]?.trim();
    }
    return typeof raw === 'string' ? raw.trim() : undefined;
  }
}
