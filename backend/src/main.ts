import 'reflect-metadata';
import { ServiceUnavailableException, ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { WsAdapter } from '@nestjs/platform-ws';
import type { Express, Request, Response } from 'express';
import { AppModule } from './app.module';
import { ObservabilityController } from './observability/observability.controller';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);

  const apiPrefix = process.env.API_PREFIX ?? 'v1';
  app.setGlobalPrefix(apiPrefix);
  app.useWebSocketAdapter(new WsAdapter(app));
  app.useGlobalPipes(
    new ValidationPipe({
      transform: true,
      whitelist: false,
    }),
  );

  // Expose root probe & Prometheus scrape aliases (/health/live, /health/ready, /metrics)
  // alongside versioned /v1/health/live, /v1/health/ready, /v1/metrics for Kubernetes & Prometheus.
  const expressApp = app.getHttpAdapter().getInstance() as Express;
  const observability = app.get(ObservabilityController);
  expressApp.get('/health/live', (_req: Request, res: Response) => {
    res.status(200).json(observability.getLiveness());
  });
  expressApp.get('/health/ready', (_req: Request, res: Response) => {
    try {
      res.status(200).json(observability.getReadiness());
    } catch (err: unknown) {
      if (err instanceof ServiceUnavailableException) {
        res.status(503).json(err.getResponse());
        return;
      }
      res.status(503).json({ status: 'degraded' });
    }
  });
  expressApp.get('/metrics', (_req: Request, res: Response) => {
    res.setHeader('Content-Type', 'text/plain; version=0.0.4; charset=utf-8');
    res.status(200).send(observability.getMetrics());
  });

  const corsOrigin = process.env.CORS_ORIGIN ?? 'http://localhost:3000';
  app.enableCors({
    origin: corsOrigin.split(',').map((item) => item.trim()),
    credentials: true,
  });

  const port = Number(process.env.PORT ?? 3001);
  await app.listen(port);
  console.log(`Drivo Backend listening on http://localhost:${port}/${apiPrefix} (WS: /ws)`);
}

void bootstrap();
