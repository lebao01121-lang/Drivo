import { ForbiddenException, Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import { SystemConfigService } from '../system-config/system-config.service';

export interface FineSupportClaimRecord {
  claimId: string;
  fineId: string;
  requestedSupportVnd: number;
  approvedSupportVnd: number;
  ocrPlateSuggestion: string | null;
  ocrViolationAtSuggestion: string | null;
  lossRatioAfterClaim: number;
  circuitBreakerTripped: boolean;
  createdAt: string;
}

@Injectable()
export class FineSupportPilotService {
  private readonly claims: FineSupportClaimRecord[] = [];
  private totalSupportPaidVnd = 0;

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly featureFlagsService: FeatureFlagsService,
  ) {}

  submitSupportClaim(input: {
    fineId: string;
    requestedSupportVnd: number;
    ocrPlateSuggestion?: string;
    ocrViolationAtSuggestion?: string;
  }): FineSupportClaimRecord {
    if (!this.featureFlagsService.isEnabled('flag_v15_fine_support_pilot')) {
      throw new ForbiddenException({
        code: 'FINE_SUPPORT_CIRCUIT_BREAKER_CLOSED',
        message:
          'Fine Support Pilot is currently closed (Circuit Breaker tripped or feature flag disabled per BR-08).',
      });
    }

    const capVnd = this.systemConfigService.getInteger('fine_support.max_cap_vnd');
    const fundingPoolVnd = this.systemConfigService.getInteger('fine_support.funding_pool_vnd');
    const warnThreshold = this.systemConfigService.getNumber(
      'fine_support.loss_ratio_warn_threshold',
    );
    const tripThreshold = this.systemConfigService.getNumber(
      'fine_support.loss_ratio_trip_threshold',
    );

    const approvedSupportVnd = Math.min(capVnd, Math.max(0, Math.round(input.requestedSupportVnd)));
    this.totalSupportPaidVnd += approvedSupportVnd;

    const lossRatio = fundingPoolVnd > 0 ? this.totalSupportPaidVnd / fundingPoolVnd : 1;
    const breaker = this.featureFlagsService.updateFineSupportCircuitBreaker(
      lossRatio,
      warnThreshold,
      tripThreshold,
    );

    const record: FineSupportClaimRecord = {
      claimId: randomUUID(),
      fineId: input.fineId,
      requestedSupportVnd: Math.round(input.requestedSupportVnd),
      approvedSupportVnd,
      ocrPlateSuggestion: input.ocrPlateSuggestion ?? null,
      ocrViolationAtSuggestion: input.ocrViolationAtSuggestion ?? null,
      lossRatioAfterClaim: breaker.lossRatio,
      circuitBreakerTripped: breaker.tripped,
      createdAt: new Date().toISOString(),
    };
    this.claims.push(record);
    return record;
  }

  getPilotMetrics() {
    const fundingPoolVnd = this.systemConfigService.getInteger('fine_support.funding_pool_vnd');
    return {
      totalSupportPaidVnd: this.totalSupportPaidVnd,
      fundingPoolVnd,
      lossRatio: fundingPoolVnd > 0 ? Number((this.totalSupportPaidVnd / fundingPoolVnd).toFixed(4)) : 0,
      circuitBreaker: this.featureFlagsService.getFeatureFlags().fineSupportCircuitBreaker,
      claimCount: this.claims.length,
    };
  }
}
