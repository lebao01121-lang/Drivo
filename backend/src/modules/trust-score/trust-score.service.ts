import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { KycLevel } from '../../common/domain.enums';
import { AuthService } from '../auth/auth.service';
import { FeatureFlagsService, TrustScoreOperatingMode } from '../feature-flags/feature-flags.service';
import { SystemConfigService } from '../system-config/system-config.service';

export type TrustTier = 'S' | 'A' | 'B' | 'C';

export interface TrustSignalsInput {
  completedTrips: number;
  accountAgeMonths: number;
  licenseTenureMonths: number;
  onTimeReturnRate: number; // 0..1
  disputeOrViolationCount: number;
  kycLevel: KycLevel;
}

export interface TrustScoreProfile {
  userId: string;
  score: number;
  tier: TrustTier;
  mode: TrustScoreOperatingMode;
  depositFactor: number;
  maxVehicleValueVnd: number;
  usesExternalCreditData: false;
  criteria: Array<{ code: string; labelVi: string; progressRatio: number }>;
}

export interface TrustScoreAppealRecord {
  appealId: string;
  userId: string;
  reason: string;
  status: 'PENDING_HUMAN_REVIEW' | 'APPROVED' | 'REJECTED';
  reviewerNote: string | null;
  createdAt: string;
}

@Injectable()
export class TrustScoreService {
  private readonly userSignals = new Map<string, TrustSignalsInput>();
  private readonly appeals = new Map<string, TrustScoreAppealRecord>();
  private operatingDaysCount = 45; // Default < 90d -> SHADOW_MODE until Gate T8

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly authService: AuthService,
  ) {
    this.seedDemoSignals();
  }

  private seedDemoSignals(): void {
    this.userSignals.set('user-renter-001', {
      completedTrips: 12,
      accountAgeMonths: 14,
      licenseTenureMonths: 48,
      onTimeReturnRate: 0.98,
      disputeOrViolationCount: 0,
      kycLevel: KycLevel.NFC_VERIFIED,
    });
    this.userSignals.set('user-driver-002', {
      completedTrips: 2,
      accountAgeMonths: 4,
      licenseTenureMonths: 36,
      onTimeReturnRate: 0.95,
      disputeOrViolationCount: 0,
      kycLevel: KycLevel.NFC_VERIFIED,
    });
  }

  setUserSignals(userId: string, signals: TrustSignalsInput): void {
    this.userSignals.set(userId, signals);
  }

  getOperatingDaysCount(): number {
    return this.operatingDaysCount;
  }

  setMode(mode: TrustScoreOperatingMode, operatingDaysVerified?: number) {
    if (operatingDaysVerified !== undefined) {
      this.operatingDaysCount = operatingDaysVerified;
    }
    const minDays = this.systemConfigService.getInteger('trust_score.min_operating_days_for_live');
    if (mode === 'LIVE_MODE' && this.operatingDaysCount < minDays) {
      throw new BadRequestException({
        code: 'TRUST_SCORE_MIN_DATA_DAYS_NOT_MET',
        message: `Trust Score LIVE_MODE requires at least ${minDays} operating days of platform data (currently ${this.operatingDaysCount} days).`,
      });
    }
    this.featureFlagsService.setTrustScoreMode(mode);
    return {
      mode: this.featureFlagsService.getFeatureFlags().trustScoreMode,
      operatingDaysCount: this.operatingDaysCount,
      minOperatingDaysRequired: minDays,
    };
  }

  evaluateUser(userId: string): TrustScoreProfile {
    const user = this.authService.getUserById(userId);
    const signals = this.userSignals.get(userId) ?? {
      completedTrips: 0,
      accountAgeMonths: 1,
      licenseTenureMonths: 12,
      onTimeReturnRate: 1.0,
      disputeOrViolationCount: 0,
      kycLevel: user.kycLevel,
    };

    // Lawful on-platform Drivo signals ONLY (ZERO BHXH/CIC, ZERO auto 5-star)
    const kycPts = signals.kycLevel === KycLevel.NFC_VERIFIED ? 200 : 50;
    const tripPts = Math.min(300, signals.completedTrips * 25);
    const tenurePts = Math.min(200, signals.accountAgeMonths * 10 + Math.floor(signals.licenseTenureMonths * 2));
    const onTimePts = Math.round(Math.max(0, Math.min(1, signals.onTimeReturnRate)) * 250);
    const penaltyPts = signals.disputeOrViolationCount * 150;
    const score = Math.max(0, Math.min(1000, kycPts + tripPts + tenurePts + onTimePts - penaltyPts));

    const tierSMin = this.systemConfigService.getInteger('trust_score.tier_s_min_score');
    const tierAMin = this.systemConfigService.getInteger('trust_score.tier_a_min_score');
    const tierBMin = this.systemConfigService.getInteger('trust_score.tier_b_min_score');

    let tier: TrustTier = 'C';
    if (score >= tierSMin) tier = 'S';
    else if (score >= tierAMin) tier = 'A';
    else if (score >= tierBMin) tier = 'B';

    const mode = this.featureFlagsService.getFeatureFlags().trustScoreMode;
    const tierKey = tier.toLowerCase();
    const rawDepositFactor = this.systemConfigService.getNumber(
      `trust_score.tier_${tierKey}_deposit_factor`,
    );
    const depositFactor = mode === 'LIVE_MODE' ? rawDepositFactor : 1.0;
    const maxVehicleValueVnd = this.systemConfigService.getInteger(
      `trust_score.tier_${tierKey}_max_vehicle_value_vnd`,
    );

    return {
      userId,
      score,
      tier,
      mode,
      depositFactor,
      maxVehicleValueVnd,
      usesExternalCreditData: false,
      criteria: [
        {
          code: 'KYC_NFC',
          labelVi: 'Định danh CCCD gắn chip NFC & Liveness',
          progressRatio: signals.kycLevel === KycLevel.NFC_VERIFIED ? 1 : 0.25,
        },
        {
          code: 'COMPLETED_TRIPS',
          labelVi: 'Số chuyến hoàn tất minh bạch trên Drivo',
          progressRatio: Math.min(1, signals.completedTrips / 12),
        },
        {
          code: 'ON_TIME_RATE',
          labelVi: 'Tỷ lệ trả xe đúng giờ',
          progressRatio: Math.max(0, Math.min(1, signals.onTimeReturnRate)),
        },
        {
          code: 'CLEAN_HISTORY',
          labelVi: 'Lịch sử không tranh chấp / vi phạm',
          progressRatio: signals.disputeOrViolationCount === 0 ? 1 : Math.max(0, 1 - signals.disputeOrViolationCount * 0.4),
        },
      ],
    };
  }

  evaluateZeroDepositEligibility(input: {
    userId: string;
    vehicleHasActiveGps: boolean;
    ownerAllowZeroDepositOptIn: boolean;
  }): { eligible: boolean; blockReasons: string[]; profile: TrustScoreProfile } {
    const profile = this.evaluateUser(input.userId);
    const blockReasons: string[] = [];

    if (profile.mode !== 'LIVE_MODE') {
      blockReasons.push('Trust Score đang ở chế độ SHADOW_MODE (chưa đạt >= 90 ngày dữ liệu).');
    }
    if (profile.tier !== 'S') {
      blockReasons.push(`Yêu cầu hạng Tín nhiệm Tier S (hiện tại: Tier ${profile.tier}).`);
    }
    if (!input.vehicleHasActiveGps) {
      blockReasons.push('Xe chưa gắn thiết bị GPS chống trộm hoạt động.');
    }
    if (!input.ownerAllowZeroDepositOptIn) {
      blockReasons.push('Chủ xe chưa bật tùy chọn miễn cọc (opt-in) cho xe này.');
    }

    return {
      eligible: blockReasons.length === 0,
      blockReasons,
      profile,
    };
  }

  submitAppeal(userId: string, reason: string): TrustScoreAppealRecord {
    this.authService.getUserById(userId);
    if (!reason || reason.trim().length < 10) {
      throw new BadRequestException({
        code: 'APPEAL_REASON_TOO_SHORT',
        message: 'Law 91/2025 human review appeal requires a reason of at least 10 characters.',
      });
    }
    const appeal: TrustScoreAppealRecord = {
      appealId: randomUUID(),
      userId,
      reason: reason.trim(),
      status: 'PENDING_HUMAN_REVIEW',
      reviewerNote: null,
      createdAt: new Date().toISOString(),
    };
    this.appeals.set(appeal.appealId, appeal);
    return appeal;
  }

  decideAppeal(
    appealId: string,
    decision: 'APPROVED' | 'REJECTED',
    note?: string,
  ): TrustScoreAppealRecord {
    const appeal = this.appeals.get(appealId);
    if (!appeal) {
      throw new NotFoundException({
        code: 'TRUST_APPEAL_NOT_FOUND',
        message: `Trust Score appeal ${appealId} not found.`,
      });
    }
    appeal.status = decision;
    appeal.reviewerNote = note ?? null;
    return appeal;
  }

  getGovernanceOverview() {
    const minDays = this.systemConfigService.getInteger('trust_score.min_operating_days_for_live');
    return {
      mode: this.featureFlagsService.getFeatureFlags().trustScoreMode,
      operatingDaysCount: this.operatingDaysCount,
      minOperatingDaysRequired: minDays,
      readyForLiveMode: this.operatingDaysCount >= minDays,
      appeals: Array.from(this.appeals.values()),
    };
  }
}
