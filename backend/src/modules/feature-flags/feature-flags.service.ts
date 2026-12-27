import { Injectable } from '@nestjs/common';
import {
  CityCodeV2,
  EmptyLegMatchingMode,
  TrustScoreMlMode,
} from '../../common/domain.enums';

export type TrustScoreOperatingMode = 'SHADOW_MODE' | 'LIVE_MODE';

export interface FineSupportCircuitBreakerState {
  lossRatio: number;
  warningThreshold: number;
  tripThreshold: number;
  warningActive: boolean;
  tripped: boolean;
  trippedReason: string | null;
  evaluatedAt: string;
}

export interface FeatureFlagsConfig {
  flags: Record<string, boolean>;
  trustScoreMode: TrustScoreOperatingMode;
  trustScoreMlMode: TrustScoreMlMode;
  emptyLegMode: EmptyLegMatchingMode;
  dynamicPricingCities: CityCodeV2[];
  passportIcaoCities: CityCodeV2[];
  fineSupportCircuitBreaker: FineSupportCircuitBreakerState;
  spkiPins: {
    primarySha256: string;
    backupSha256: string;
    rotatedAt: string;
  };
  updatedAt: string;
}

@Injectable()
export class FeatureFlagsService {
  private state: FeatureFlagsConfig = {
    flags: {
      // MVP Active
      mvp_daily_self_drive: true,
      mvp_instant_book: true,
      mvp_ev_soc_settlement: true,
      mvp_handover_video_watermark: true,
      mvp_traffic_fines_center: true,

      // V1.5 Wave 1 (T6-T7 parallel pre-Gate 1)
      flag_v15_preauth_card: true,
      flag_v15_minisaas_full: true,
      flag_v15_dispute_auto: true,
      flag_v15_antifraud_engine: true,

      // V1.5 Wave 2 (Post-Gate 1 T7+)
      flag_gate1_hanoi_expansion: true,
      flag_gate1_voucher_referral_scale: true,
      flag_v15_web_marketplace_checkout: true,
      flag_v15_multi_car_rtb: true,

      // V1.5 Wave 3 (~T8 >= 90 days operating data; default SHADOW_MODE -> live false until activated)
      flag_v15_trust_score_live: false,

      // V1.5 Circuit-Breaker Piloted Feature
      flag_v15_fine_support_pilot: true,

      // V2.0 Workstreams 1-6 Precondition-Guarded Feature Flags
      flag_v20_tier2_iot_keyless: true,
      flag_v20_hourly_4h_8h: true,
      flag_v20_dual_gps_soc: true,
      flag_v20_chauffeur_yellow_plate: true,
      flag_v20_empty_leg_charter: true,
      flag_v20_rfq_events: true,
      flag_v20_b2b_portal: true,
      flag_v20_trust_score_ml: true,
      flag_v20_passport_icao9303: true,
      flag_v20_dynamic_pricing_suggest: true,

      // Backward-compatible MVP legacy flag aliases (preserved false for MVP regression suite)
      v15_credit_preauth: false,
      v15_trust_score_dynamic_deposit: false,
      v15_quick_micro_claim: false,
      v15_make_an_offer: false,
      v20_ble_keyless_iot: false,
      v20_chauffeur_yellow_plate: false,
      v20_b2b_portal: false,
    },
    trustScoreMode: 'SHADOW_MODE',
    trustScoreMlMode: 'CHAMPION_CHALLENGER_SHADOW',
    emptyLegMode: 'MANUAL_CONCIERGE_PILOT',
    dynamicPricingCities: ['SGN', 'HAN', 'DAD', 'CXR', 'PQC'],
    passportIcaoCities: ['SGN', 'HAN', 'DAD', 'CXR', 'PQC'],
    fineSupportCircuitBreaker: {
      lossRatio: 0,
      warningThreshold: 0.7,
      tripThreshold: 0.8,
      warningActive: false,
      tripped: false,
      trippedReason: null,
      evaluatedAt: new Date().toISOString(),
    },
    spkiPins: {
      primarySha256: 'sha256/DRIVO_PRIMARY_INTERMEDIATE_CA_PIN_2026_V1=',
      backupSha256: 'sha256/DRIVO_BACKUP_INTERMEDIATE_CA_PIN_2026_V2=',
      rotatedAt: new Date().toISOString(),
    },
    updatedAt: new Date().toISOString(),
  };

  getFeatureFlags(): FeatureFlagsConfig {
    return this.state;
  }

  isEnabled(flagKey: string): boolean {
    return Boolean(this.state.flags[flagKey]);
  }

  setFlag(flagKey: string, enabled: boolean): void {
    this.state.flags[flagKey] = enabled;
    this.state.updatedAt = new Date().toISOString();
  }

  setTrustScoreMode(mode: TrustScoreOperatingMode): void {
    this.state.trustScoreMode = mode;
    this.state.flags.flag_v15_trust_score_live = mode === 'LIVE_MODE';
    this.state.updatedAt = new Date().toISOString();
  }

  setTrustScoreMlMode(mode: TrustScoreMlMode): void {
    this.state.trustScoreMlMode = mode;
    this.state.updatedAt = new Date().toISOString();
  }

  setEmptyLegMode(mode: EmptyLegMatchingMode): void {
    this.state.emptyLegMode = mode;
    this.state.updatedAt = new Date().toISOString();
  }

  isDynamicPricingEnabledForCity(cityCode: CityCodeV2): boolean {
    return (
      this.isEnabled('flag_v20_dynamic_pricing_suggest') &&
      this.state.dynamicPricingCities.includes(cityCode)
    );
  }

  isPassportIcaoEnabledForCity(cityCode: CityCodeV2): boolean {
    return (
      this.isEnabled('flag_v20_passport_icao9303') &&
      this.state.passportIcaoCities.includes(cityCode)
    );
  }

  updateFineSupportCircuitBreaker(
    lossRatio: number,
    warningThreshold: number,
    tripThreshold: number,
  ): FineSupportCircuitBreakerState {
    const now = new Date().toISOString();
    const warningActive = lossRatio >= warningThreshold;
    const tripped = lossRatio > tripThreshold;
    if (tripped) {
      this.state.flags.flag_v15_fine_support_pilot = false;
    }
    this.state.fineSupportCircuitBreaker = {
      lossRatio: Number(lossRatio.toFixed(4)),
      warningThreshold,
      tripThreshold,
      warningActive,
      tripped,
      trippedReason: tripped
        ? `Auto-tripped OFF: fine_support_loss_ratio ${(lossRatio * 100).toFixed(1)}% exceeded ${(tripThreshold * 100).toFixed(0)}% cap (BR-08)`
        : null,
      evaluatedAt: now,
    };
    this.state.updatedAt = now;
    return this.state.fineSupportCircuitBreaker;
  }

  updateFeatureFlags(input: Partial<FeatureFlagsConfig>): FeatureFlagsConfig {
    const now = new Date().toISOString();
    this.state = {
      ...this.state,
      flags: {
        ...this.state.flags,
        ...(input.flags ?? {}),
      },
      trustScoreMode: input.trustScoreMode ?? this.state.trustScoreMode,
      trustScoreMlMode: input.trustScoreMlMode ?? this.state.trustScoreMlMode,
      emptyLegMode: input.emptyLegMode ?? this.state.emptyLegMode,
      dynamicPricingCities: input.dynamicPricingCities ?? this.state.dynamicPricingCities,
      passportIcaoCities: input.passportIcaoCities ?? this.state.passportIcaoCities,
      spkiPins: input.spkiPins
        ? {
            primarySha256: input.spkiPins.primarySha256,
            backupSha256: input.spkiPins.backupSha256,
            rotatedAt: now,
          }
        : this.state.spkiPins,
      updatedAt: now,
    };
    if (input.trustScoreMode) {
      this.state.flags.flag_v15_trust_score_live = input.trustScoreMode === 'LIVE_MODE';
    }
    return this.state;
  }
}
