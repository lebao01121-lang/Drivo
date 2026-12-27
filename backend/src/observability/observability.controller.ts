import {
  Body,
  Controller,
  Get,
  Header,
  HttpCode,
  Post,
  ServiceUnavailableException,
} from '@nestjs/common';
import { SkipAppCheck } from '../common/guards/app-check.guard';
import { KmsFieldEncryptionService } from '../modules/security/kms-field-encryption.service';
import { SystemConfigService } from '../modules/system-config/system-config.service';
import { ContinuousInvariantVerifierService } from './continuous-invariant-verifier.service';
import { MetricsService } from './metrics.service';

@Controller()
export class ObservabilityController {
  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly kmsEncryption: KmsFieldEncryptionService,
    private readonly invariantVerifier: ContinuousInvariantVerifierService,
    private readonly metricsService: MetricsService,
  ) {}

  @Get('health/live')
  @SkipAppCheck()
  getLiveness() {
    return {
      status: 'alive' as const,
      service: 'drivo-backend',
      uptimeSeconds: Number(process.uptime().toFixed(2)),
      serverTimestamp: new Date().toISOString(),
    };
  }

  @Get('health/ready')
  @SkipAppCheck()
  getReadiness() {
    const configs = this.systemConfigService.listAll();
    const configHealthy = configs.length > 0;
    const kmsHealth = this.kmsEncryption.healthCheck();
    const invariantReport = this.invariantVerifier.verifyAllInvariants();

    const ready = configHealthy && kmsHealth.healthy && invariantReport.overallHealthy;
    const payload = {
      status: ready ? ('ready' as const) : ('degraded' as const),
      service: 'drivo-backend',
      checks: {
        systemConfigs: {
          healthy: configHealthy,
          loadedCount: configs.length,
        },
        kmsEncryption: kmsHealth,
        invariants: {
          healthy: invariantReport.overallHealthy,
          breachCount: invariantReport.breachCount,
          checkedAt: invariantReport.checkedAt,
        },
      },
      serverTimestamp: new Date().toISOString(),
    };

    if (!ready) {
      throw new ServiceUnavailableException(payload);
    }

    return payload;
  }

  @Get('metrics')
  @SkipAppCheck()
  @Header('Content-Type', 'text/plain; version=0.0.4; charset=utf-8')
  getMetrics(): string {
    return this.metricsService.renderPrometheusMetrics();
  }

  @Get('admin/observability/invariants')
  getInvariantsStatus() {
    return this.invariantVerifier.getLatestReport();
  }

  @Post('admin/observability/verify-invariants')
  @HttpCode(200)
  verifyInvariantsNow(@Body() body?: { asOfIso?: string }) {
    const asOf = body?.asOfIso ? new Date(body.asOfIso) : new Date();
    return this.invariantVerifier.verifyAllInvariants(asOf);
  }
}
