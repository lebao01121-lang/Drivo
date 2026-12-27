import { Injectable } from '@nestjs/common';
import { createHash, randomUUID } from 'node:crypto';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';

export interface IdentitySignalSnapshot {
  userId: string;
  deviceFingerprint?: string;
  clientIp?: string;
  bankHash?: string;
  emergencyPhone?: string;
}

export interface AntiFraudClusterAlert {
  clusterId: string;
  signalType:
    | 'SHARED_DEVICE_FINGERPRINT'
    | 'SHARED_IP_SUBNET'
    | 'SHARED_BANK_CARD_HASH'
    | 'SHARED_EMERGENCY_CONTACT'
    | 'CIRCULAR_RENTER_OWNER_PAIR';
  signalHash: string;
  involvedUserIds: string[];
  severity: 'MEDIUM' | 'HIGH' | 'CRITICAL';
  createdAt: string;
}

@Injectable()
export class AntiFraudService {
  private readonly userSignals = new Map<string, IdentitySignalSnapshot>();
  private readonly clusters: AntiFraudClusterAlert[] = [];
  private readonly renterOwnerEdges = new Set<string>();
  private promoBlockedCount = 0;
  private promoEvaluatedCount = 0;

  constructor(private readonly featureFlagsService: FeatureFlagsService) {
    // Seed owner-001 known signals so self-dealing detection can match against them
    this.recordUserSignals({
      userId: 'user-owner-001',
      deviceFingerprint: 'dev-owner-001-fp',
      clientIp: '113.161.72.10',
      bankHash: this.hashSignal('0071001234567'),
      emergencyPhone: '+84908889999',
    });
  }

  hashSignal(raw: string): string {
    return createHash('sha256').update(raw.trim().toLowerCase()).digest('hex').slice(0, 24);
  }

  recordUserSignals(snapshot: IdentitySignalSnapshot): void {
    const existing = this.userSignals.get(snapshot.userId) ?? { userId: snapshot.userId };
    this.userSignals.set(snapshot.userId, {
      userId: snapshot.userId,
      deviceFingerprint: snapshot.deviceFingerprint ?? existing.deviceFingerprint,
      clientIp: snapshot.clientIp ?? existing.clientIp,
      bankHash: snapshot.bankHash ?? existing.bankHash,
      emergencyPhone: snapshot.emergencyPhone ?? existing.emergencyPhone,
    });
  }

  recordBookingPair(renterId: string, ownerId: string): void {
    this.renterOwnerEdges.add(`${renterId}->${ownerId}`);
  }

  evaluateSelfDealing(input: {
    actorUserId: string;
    counterpartyUserId?: string;
    deviceFingerprint?: string;
    clientIp?: string;
    bankHash?: string;
    emergencyPhone?: string;
  }): { blocked: boolean; reasons: string[]; alert: AntiFraudClusterAlert | null } {
    this.promoEvaluatedCount += 1;
    if (!this.featureFlagsService.isEnabled('flag_v15_antifraud_engine')) {
      return { blocked: false, reasons: [], alert: null };
    }

    const reasons: string[] = [];
    let detectedSignal: AntiFraudClusterAlert['signalType'] | null = null;
    let signalVal = '';
    const involved = new Set<string>([input.actorUserId]);
    if (input.counterpartyUserId) {
      involved.add(input.counterpartyUserId);
    }

    if (input.counterpartyUserId && input.actorUserId === input.counterpartyUserId) {
      reasons.push('Self-booking / self-referral on identical user account detected.');
      detectedSignal = 'CIRCULAR_RENTER_OWNER_PAIR';
      signalVal = input.actorUserId;
    }

    const counterpartySignals = input.counterpartyUserId
      ? this.userSignals.get(input.counterpartyUserId)
      : undefined;

    for (const other of this.userSignals.values()) {
      if (other.userId === input.actorUserId) continue;
      if (
        input.deviceFingerprint &&
        other.deviceFingerprint &&
        input.deviceFingerprint === other.deviceFingerprint
      ) {
        reasons.push('Shared device_fingerprint across renter/owner/referrer accounts.');
        detectedSignal = 'SHARED_DEVICE_FINGERPRINT';
        signalVal = input.deviceFingerprint;
        involved.add(other.userId);
      }
      if (input.bankHash && other.bankHash && input.bankHash === other.bankHash) {
        reasons.push('Shared bank/card hash across multiple accounts.');
        detectedSignal = 'SHARED_BANK_CARD_HASH';
        signalVal = input.bankHash;
        involved.add(other.userId);
      }
      if (
        input.emergencyPhone &&
        other.emergencyPhone &&
        input.emergencyPhone === other.emergencyPhone
      ) {
        reasons.push('Shared emergency contact across accounts.');
        detectedSignal = 'SHARED_EMERGENCY_CONTACT';
        signalVal = input.emergencyPhone;
        involved.add(other.userId);
      }
      if (
        input.clientIp &&
        counterpartySignals?.clientIp &&
        this.sameIpSubnet(input.clientIp, counterpartySignals.clientIp)
      ) {
        reasons.push('Same IP /24 subnet between renter and owner during promo redemption.');
        detectedSignal = 'SHARED_IP_SUBNET';
        signalVal = input.clientIp;
      }
    }

    if (
      input.counterpartyUserId &&
      this.renterOwnerEdges.has(`${input.counterpartyUserId}->${input.actorUserId}`)
    ) {
      reasons.push('Circular A->B and B->A booking pattern flagged as promo self-dealing.');
      detectedSignal = 'CIRCULAR_RENTER_OWNER_PAIR';
      signalVal = `${input.actorUserId}:${input.counterpartyUserId}`;
    }

    if (reasons.length > 0 && detectedSignal) {
      this.promoBlockedCount += 1;
      const alert: AntiFraudClusterAlert = {
        clusterId: randomUUID(),
        signalType: detectedSignal,
        signalHash: this.hashSignal(signalVal),
        involvedUserIds: Array.from(involved),
        severity:
          detectedSignal === 'SHARED_BANK_CARD_HASH' ||
          detectedSignal === 'CIRCULAR_RENTER_OWNER_PAIR'
            ? 'CRITICAL'
            : 'HIGH',
        createdAt: new Date().toISOString(),
      };
      this.clusters.push(alert);
      return { blocked: true, reasons, alert };
    }

    return { blocked: false, reasons: [], alert: null };
  }

  listClusters(): readonly AntiFraudClusterAlert[] {
    return [...this.clusters];
  }

  getPromoFraudRate(): number {
    if (this.promoEvaluatedCount === 0) return 0;
    return Number((this.promoBlockedCount / this.promoEvaluatedCount).toFixed(4));
  }

  private sameIpSubnet(ip1: string, ip2: string): boolean {
    const p1 = ip1.split('.');
    const p2 = ip2.split('.');
    return p1.length === 4 && p2.length === 4 && p1.slice(0, 3).join('.') === p2.slice(0, 3).join('.');
  }
}
