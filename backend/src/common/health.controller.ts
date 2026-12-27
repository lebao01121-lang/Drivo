import { Controller, Get } from '@nestjs/common';
import { SkipAppCheck } from './guards/app-check.guard';

@Controller('health')
export class HealthController {
  @Get()
  @SkipAppCheck()
  getHealth() {
    return {
      status: 'ok',
      service: 'drivo-backend',
      serverTimestamp: new Date().toISOString(),
      environment: process.env.NODE_ENV ?? 'development',
      apiVersion: '2.0.0',
    };
  }
}
