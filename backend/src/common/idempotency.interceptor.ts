import {
  BadRequestException,
  CallHandler,
  ConflictException,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from '@nestjs/common';
import { createHash } from 'node:crypto';
import type { Request } from 'express';
import { Observable, of, tap } from 'rxjs';
import { IdempotencyStore } from './idempotency.store';

@Injectable()
export class IdempotencyInterceptor implements NestInterceptor {
  constructor(private readonly store: IdempotencyStore) {}

  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    const req = context.switchToHttp().getRequest<Request>();
    const rawKey = req.header('idempotency-key');
    if (!rawKey || rawKey.trim().length < 8) {
      throw new BadRequestException({
        code: 'MISSING_IDEMPOTENCY_KEY',
        message: 'Header Idempotency-Key (UUID v4) is required for this mutating operation.',
      });
    }

    const compositeKey = `${req.method}:${req.path}:${rawKey.trim()}`;
    const requestHash = createHash('sha256')
      .update(JSON.stringify(req.body ?? {}))
      .digest('hex');

    const existing = this.store.get(compositeKey);
    if (existing) {
      if (existing.requestHash !== requestHash) {
        throw new ConflictException({
          code: 'IDEMPOTENCY_KEY_REUSED_WITH_DIFFERENT_PAYLOAD',
          message: 'Idempotency-Key was already used with a different request payload.',
        });
      }
      return of(existing.responseBody);
    }

    return next.handle().pipe(
      tap((responseBody) => {
        this.store.set({
          key: compositeKey,
          requestHash,
          responseBody,
          createdAt: Date.now(),
        });
      }),
    );
  }
}
