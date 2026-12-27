import { CallHandler, ExecutionContext, Injectable, NestInterceptor } from '@nestjs/common';
import { Request, Response } from 'express';
import { Observable, tap } from 'rxjs';
import { MetricsService } from './metrics.service';

@Injectable()
export class HttpMetricsInterceptor implements NestInterceptor {
  constructor(private readonly metricsService: MetricsService) {}

  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    if (context.getType() !== 'http') {
      return next.handle();
    }

    const startedNs = process.hrtime.bigint();
    const http = context.switchToHttp();
    const req = http.getRequest<Request & { route?: { path?: string } }>();
    const res = http.getResponse<Response>();
    const routePattern =
      typeof req.route?.path === 'string'
        ? `${req.baseUrl ?? ''}${req.route.path}`
        : (req.originalUrl ?? req.url ?? '/');

    return next.handle().pipe(
      tap({
        next: () => {
          const durationSec = Number(process.hrtime.bigint() - startedNs) / 1e9;
          this.metricsService.observeHttpRequest(
            req.method,
            routePattern,
            res.statusCode || 200,
            durationSec,
          );
        },
        error: (err: unknown) => {
          const durationSec = Number(process.hrtime.bigint() - startedNs) / 1e9;
          const status =
            typeof (err as { getStatus?: () => number })?.getStatus === 'function'
              ? (err as { getStatus: () => number }).getStatus()
              : 500;
          this.metricsService.observeHttpRequest(req.method, routePattern, status, durationSec);
        },
      }),
    );
  }
}
