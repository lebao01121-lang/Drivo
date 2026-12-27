import { ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from '../vehicles/vehicles.service';
import { AntiFraudService } from './antifraud.service';
import { MultiCityService } from './multi-city.service';

export interface VoucherRecord {
  code: string;
  titleVi: string;
  cityCodes: Array<'SGN' | 'HAN'>;
  minRentalDays: number;
  discountVnd: number;
  maxDiscountVnd: number;
  usageCap: number;
  usedCount: number;
  active: boolean;
}

export interface ReferralRecord {
  referralId: string;
  referrerUserId: string;
  refereeUserId: string;
  status: 'PENDING_FIRST_TRIP' | 'UNLOCKED' | 'CLAWED_BACK';
  rewardVnd: number;
  unlockAt: string | null;
  createdAt: string;
}

@Injectable()
export class GrowthService {
  private readonly vouchers = new Map<string, VoucherRecord>();
  private readonly referrals = new Map<string, ReferralRecord>();
  private readonly completedTripsByUser = new Map<string, Map<string, number>>();

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly multiCityService: MultiCityService,
    private readonly antiFraudService: AntiFraudService,
    private readonly vehiclesService: VehiclesService,
  ) {
    this.seedVouchers();
  }

  private seedVouchers(): void {
    const seeds: VoucherRecord[] = [
      {
        code: 'DRIVO200K',
        titleVi: 'Ưu đãi chuyến tự lái từ 2 ngày (TP.HCM & Hà Nội)',
        cityCodes: ['SGN', 'HAN'],
        minRentalDays: 2,
        discountVnd: 150000,
        maxDiscountVnd: 200000,
        usageCap: 500,
        usedCount: 12,
        active: true,
      },
      {
        code: 'HANOI150K',
        titleVi: 'Chào Hà Nội — Giảm 150.000đ chuyến từ 2 ngày',
        cityCodes: ['HAN'],
        minRentalDays: 2,
        discountVnd: 150000,
        maxDiscountVnd: 150000,
        usageCap: 300,
        usedCount: 5,
        active: true,
      },
      {
        code: 'MEGA500K',
        titleVi: 'Mã giảm lớn kiểm chứng CM2 Guard',
        cityCodes: ['SGN', 'HAN'],
        minRentalDays: 1,
        discountVnd: 500000,
        maxDiscountVnd: 500000,
        usageCap: 50,
        usedCount: 0,
        active: true,
      },
    ];
    for (const v of seeds) {
      this.vouchers.set(v.code, v);
    }
  }

  listVouchers(cityCode?: 'SGN' | 'HAN'): VoucherRecord[] {
    if (!this.featureFlagsService.isEnabled('flag_gate1_voucher_referral_scale')) {
      return [];
    }
    return Array.from(this.vouchers.values()).filter(
      (v) => v.active && (!cityCode || v.cityCodes.includes(cityCode)),
    );
  }

  validateVoucher(
    userId: string,
    input: {
      code: string;
      vehicleId: string;
      ownerId?: string;
      cityCode: 'SGN' | 'HAN';
      rentalDays: number;
      rentalBaseVnd: number;
      deviceFingerprint?: string;
      clientIp?: string;
      bankHash?: string;
    },
  ) {
    if (!this.featureFlagsService.isEnabled('flag_gate1_voucher_referral_scale')) {
      return {
        valid: false,
        discountVnd: 0,
        cm2GuardPassed: true,
        fraudBlocked: false,
        reason: 'Voucher scale is gated until Gate 1 flag_gate1_voucher_referral_scale is enabled.',
      };
    }

    if (!this.multiCityService.isCityActive(input.cityCode)) {
      return {
        valid: false,
        discountVnd: 0,
        cm2GuardPassed: true,
        fraudBlocked: false,
        reason: `City ${input.cityCode} is not active yet.`,
      };
    }

    const voucher = this.vouchers.get(input.code.trim().toUpperCase());
    if (!voucher || !voucher.active || voucher.usedCount >= voucher.usageCap) {
      return {
        valid: false,
        discountVnd: 0,
        cm2GuardPassed: true,
        fraudBlocked: false,
        reason: 'Mã ưu đãi không tồn tại hoặc đã hết lượt sử dụng.',
      };
    }

    if (!voucher.cityCodes.includes(input.cityCode) || input.rentalDays < voucher.minRentalDays) {
      return {
        valid: false,
        discountVnd: 0,
        cm2GuardPassed: true,
        fraudBlocked: false,
        reason: `Mã ưu đãi yêu cầu khu vực ${voucher.cityCodes.join('/')} và tối thiểu ${voucher.minRentalDays} ngày thuê.`,
      };
    }

    const vehicle = this.vehiclesService.getVehicleById(input.vehicleId);
    const fraud = this.antiFraudService.evaluateSelfDealing({
      actorUserId: userId,
      counterpartyUserId: input.ownerId ?? vehicle.ownerId,
      deviceFingerprint: input.deviceFingerprint,
      clientIp: input.clientIp,
      bankHash: input.bankHash,
    });
    if (fraud.blocked) {
      return {
        valid: false,
        discountVnd: 0,
        cm2GuardPassed: true,
        fraudBlocked: true,
        reason: `Anti-Fraud blocked promo: ${fraud.reasons.join(' ')}`,
      };
    }

    // CM2 Guard: Net Platform Revenue - Variable Cost - Discount >= growth.voucher_min_cm2_vnd
    const cR = this.systemConfigService.getNumber('pricing.commission.renter_rate');
    const cO = this.systemConfigService.getNumber('pricing.commission.owner_rate');
    const variableCostVnd = this.systemConfigService.getInteger(
      'growth.estimated_variable_cost_per_trip_vnd',
    );
    const minCm2Vnd = this.systemConfigService.getInteger('growth.voucher_min_cm2_vnd');

    const grossTakeVnd = Math.round(input.rentalBaseVnd * (cR + cO));
    const netTakeAfterVatVnd = Math.round(grossTakeVnd / 1.1);
    const cm1Vnd = netTakeAfterVatVnd - variableCostVnd;
    const discountVnd = Math.min(voucher.discountVnd, voucher.maxDiscountVnd);
    const projectedCm2Vnd = cm1Vnd - discountVnd;

    if (projectedCm2Vnd < minCm2Vnd) {
      return {
        valid: false,
        discountVnd: 0,
        cm2GuardPassed: false,
        fraudBlocked: false,
        reason: `CM2 Guard blocked voucher: projected CM2 (${projectedCm2Vnd} VND) < floor (${minCm2Vnd} VND).`,
      };
    }

    return {
      valid: true,
      discountVnd,
      cm2GuardPassed: true,
      fraudBlocked: false,
      reason: null,
    };
  }

  getMyReferrals(userId: string) {
    const unlockRuleDays = this.systemConfigService.getInteger(
      'growth.referral_unlock_days_after_completed',
    );
    const code = `DRIVO-${userId.slice(-6).toUpperCase()}`;
    return {
      userId,
      referralCode: code,
      shareDeepLink: `https://drivo.vn/invite?ref=${code}`,
      unlockRuleDays,
      referrals: Array.from(this.referrals.values()).filter((r) => r.referrerUserId === userId),
    };
  }

  redeemReferral(
    refereeUserId: string,
    input: {
      referralCode: string;
      referrerUserId?: string;
      deviceFingerprint?: string;
      clientIp?: string;
      bankHash?: string;
    },
  ): ReferralRecord {
    const referrerUserId = input.referrerUserId ?? 'user-owner-001';
    const fraud = this.antiFraudService.evaluateSelfDealing({
      actorUserId: refereeUserId,
      counterpartyUserId: referrerUserId,
      deviceFingerprint: input.deviceFingerprint,
      clientIp: input.clientIp,
      bankHash: input.bankHash,
    });
    if (fraud.blocked) {
      throw new ForbiddenException({
        code: 'REFERRAL_SELF_DEALING_BLOCKED',
        message: `Referral blocked by Anti-Fraud Graph: ${fraud.reasons.join(' ')}`,
      });
    }

    const rewardVnd = this.systemConfigService.getInteger('growth.referral_reward_vnd');
    const record: ReferralRecord = {
      referralId: randomUUID(),
      referrerUserId,
      refereeUserId,
      status: 'PENDING_FIRST_TRIP',
      rewardVnd,
      unlockAt: null,
      createdAt: new Date().toISOString(),
    };
    this.referrals.set(record.referralId, record);
    return record;
  }

  evaluateReferralUnlock(
    referralId: string,
    input: { tripCompletedAt: Date; hasDisputeOrChargeback: boolean; now?: Date },
  ): ReferralRecord {
    const rec = this.referrals.get(referralId);
    if (!rec) {
      throw new NotFoundException({ code: 'REFERRAL_NOT_FOUND', message: 'Referral not found.' });
    }
    if (input.hasDisputeOrChargeback) {
      rec.status = 'CLAWED_BACK';
      return rec;
    }
    const unlockDays = this.systemConfigService.getInteger(
      'growth.referral_unlock_days_after_completed',
    );
    const unlockDate = new Date(input.tripCompletedAt.getTime() + unlockDays * 24 * 3600 * 1000);
    rec.unlockAt = unlockDate.toISOString();
    const now = input.now ?? new Date();
    if (now.getTime() >= unlockDate.getTime()) {
      rec.status = 'UNLOCKED';
    }
    return rec;
  }

  clawbackReferral(referralId: string): ReferralRecord {
    const rec = this.referrals.get(referralId);
    if (!rec) {
      throw new NotFoundException({ code: 'REFERRAL_NOT_FOUND', message: 'Referral not found.' });
    }
    rec.status = 'CLAWED_BACK';
    return rec;
  }

  recordCompletedTripForRepeatDiscount(renterId: string, ownerId: string): void {
    const byOwner = this.completedTripsByUser.get(renterId) ?? new Map<string, number>();
    byOwner.set(ownerId, (byOwner.get(ownerId) ?? 0) + 1);
    this.completedTripsByUser.set(renterId, byOwner);
  }

  getRepeatRenterDiscount(renterId: string, ownerId: string, rentalBaseVnd: number) {
    const byOwner = this.completedTripsByUser.get(renterId);
    const sameOwnerTrips = byOwner?.get(ownerId) ?? 0;
    const totalTrips = byOwner
      ? Array.from(byOwner.values()).reduce((sum, count) => sum + count, 0)
      : 0;

    const cR = this.systemConfigService.getNumber('pricing.commission.renter_rate');
    const baseRenterFeeVnd = Math.round(rentalBaseVnd * cR);
    let discountRate = 0;
    let tierLabel = 'FIRST_TIME';

    if (sameOwnerTrips > 0) {
      discountRate = this.systemConfigService.getNumber(
        'growth.repeat_same_owner_fee_discount_rate',
      );
      tierLabel = 'REPEAT_SAME_OWNER';
    } else if (totalTrips > 0) {
      discountRate = this.systemConfigService.getNumber('growth.repeat_renter_fee_discount_rate');
      tierLabel = 'REPEAT_PLATFORM';
    }

    const discountVnd = Math.round(baseRenterFeeVnd * discountRate);
    return {
      renterId,
      ownerId,
      tierLabel,
      discountRate,
      baseRenterFeeVnd,
      discountVnd,
      netRenterFeeVnd: baseRenterFeeVnd - discountVnd,
    };
  }
}
