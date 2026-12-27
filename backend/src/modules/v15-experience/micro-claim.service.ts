import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { LedgerAccountCode } from '../../common/domain.enums';
import { BookingsService } from '../bookings/bookings.service';
import { LedgerService } from '../ledger/ledger.service';
import { SystemConfigService } from '../system-config/system-config.service';

export interface MicroClaimExclusions {
  pearl3LayerPaint: boolean;
  metalDentTear: boolean;
  adasSensorCameraRadarZone: boolean;
  windshield: boolean;
}

export type MicroClaimStatus =
  | 'PROPOSED_STEP1'
  | 'SETTLED_STEP1'
  | 'HELD_72H_STEP2'
  | 'SETTLED_GARAGE'
  | 'ESCALATED_INSURANCE_DISPUTE';

export interface MicroClaimRecord {
  claimId: string;
  bookingId: string;
  damageZone: string;
  claimedAmountVnd: number;
  heldAmountVnd: number;
  settledAmountVnd: number;
  status: MicroClaimStatus;
  escalatedToDispute: boolean;
  disputeId: string | null;
  holdExpiresAt: string | null;
  createdAt: string;
}

@Injectable()
export class MicroClaimService {
  private readonly claims = new Map<string, MicroClaimRecord>();

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly bookingsService: BookingsService,
    private readonly ledgerService: LedgerService,
  ) {}

  createMicroClaim(
    actorUserId: string,
    input: {
      bookingId: string;
      damageZone: string;
      claimedAmountVnd: number;
      exclusions: MicroClaimExclusions;
      evidenceMediaIds?: string[];
    },
  ): MicroClaimRecord {
    const booking = this.bookingsService.getBookingById(input.bookingId);
    const maxCapVnd = this.systemConfigService.getInteger('micro_claim.max_amount_vnd');
    const claimed = Math.max(0, Math.round(input.claimedAmountVnd));

    const excluded =
      input.exclusions.pearl3LayerPaint ||
      input.exclusions.metalDentTear ||
      input.exclusions.adasSensorCameraRadarZone ||
      input.exclusions.windshield ||
      claimed >= maxCapVnd;

    const claimId = randomUUID();
    if (excluded) {
      const dispute = this.bookingsService.openDispute(
        booking.id,
        actorUserId,
        `Micro-Claim excluded (matrix or >= ${maxCapVnd} VND): ${input.damageZone}`,
        claimed,
      );
      const rec: MicroClaimRecord = {
        claimId,
        bookingId: booking.id,
        damageZone: input.damageZone,
        claimedAmountVnd: claimed,
        heldAmountVnd: 0,
        settledAmountVnd: 0,
        status: 'ESCALATED_INSURANCE_DISPUTE',
        escalatedToDispute: true,
        disputeId: dispute.disputeId,
        holdExpiresAt: null,
        createdAt: new Date().toISOString(),
      };
      this.claims.set(claimId, rec);
      return rec;
    }

    const rec: MicroClaimRecord = {
      claimId,
      bookingId: booking.id,
      damageZone: input.damageZone,
      claimedAmountVnd: claimed,
      heldAmountVnd: 0,
      settledAmountVnd: 0,
      status: 'PROPOSED_STEP1',
      escalatedToDispute: false,
      disputeId: null,
      holdExpiresAt: null,
      createdAt: new Date().toISOString(),
    };
    this.claims.set(claimId, rec);
    return rec;
  }

  respondMicroClaim(
    claimId: string,
    input: {
      stepChoice: 'STEP1_INSTANT_SETTLE' | 'STEP2_HOLD_72H_GARAGE';
      biometricReauthProof: string;
      now?: Date;
    },
  ): MicroClaimRecord {
    const rec = this.claims.get(claimId);
    if (!rec) {
      throw new NotFoundException({ code: 'MICRO_CLAIM_NOT_FOUND', message: 'Micro-Claim not found.' });
    }
    if (rec.status !== 'PROPOSED_STEP1') {
      throw new BadRequestException({
        code: 'MICRO_CLAIM_INVALID_STATE',
        message: `Micro-Claim in status ${rec.status} cannot accept step choice.`,
      });
    }
    if (!input.biometricReauthProof || input.biometricReauthProof.trim().length < 4) {
      throw new BadRequestException({
        code: 'BIOMETRIC_REAUTH_REQUIRED',
        message: 'Biometric confirmation is required to approve Quick Micro-Claim settlement.',
      });
    }

    const booking = this.bookingsService.getBookingById(rec.bookingId);
    const maxCapVnd = this.systemConfigService.getInteger('micro_claim.max_amount_vnd');
    const holdHours = this.systemConfigService.getInteger('micro_claim.step2_hold_hours');
    const now = input.now ?? new Date();

    if (input.stepChoice === 'STEP1_INSTANT_SETTLE') {
      rec.settledAmountVnd = rec.claimedAmountVnd;
      rec.status = 'SETTLED_STEP1';
      this.ledgerService.postJournal({
        referenceType: 'MICRO_CLAIM_STEP1_SETTLE',
        referenceId: rec.bookingId,
        idempotencyKey: `micro_claim_s1:${rec.claimId}`,
        description: `Quick Micro-Claim Step 1 instant settlement (${rec.damageZone})`,
        entries: [
          {
            accountCode: LedgerAccountCode.RENTER_SECURITY_DEPOSIT_LIABILITY,
            debitVnd: rec.settledAmountVnd,
            creditVnd: 0,
            memo: 'Khấu trừ cọc theo thỏa thuận Micro-Claim Bước 1',
          },
          {
            accountCode: LedgerAccountCode.OWNER_RECONCILIATION_BALANCE,
            ownerId: booking.ownerId,
            debitVnd: 0,
            creditVnd: rec.settledAmountVnd,
            memo: 'Ghi có bồi thường xước nhẹ Micro-Claim Bước 1',
          },
        ],
      });
      return rec;
    }

    rec.heldAmountVnd = maxCapVnd;
    rec.holdExpiresAt = new Date(now.getTime() + holdHours * 3600 * 1000).toISOString();
    rec.status = 'HELD_72H_STEP2';
    return rec;
  }

  settleGarageInvoice(
    claimId: string,
    input: { garageInvoiceAmountVnd: number; invoiceMediaId: string; now?: Date },
  ): MicroClaimRecord {
    const rec = this.claims.get(claimId);
    if (!rec) {
      throw new NotFoundException({ code: 'MICRO_CLAIM_NOT_FOUND', message: 'Micro-Claim not found.' });
    }
    if (rec.status !== 'HELD_72H_STEP2') {
      throw new BadRequestException({
        code: 'MICRO_CLAIM_NOT_IN_STEP2',
        message: 'Garage invoice settlement only applies to HELD_72H_STEP2 claims.',
      });
    }

    const booking = this.bookingsService.getBookingById(rec.bookingId);
    const settled = Math.min(rec.heldAmountVnd, Math.max(1, Math.round(input.garageInvoiceAmountVnd)));
    rec.settledAmountVnd = settled;
    rec.status = 'SETTLED_GARAGE';

    this.ledgerService.postJournal({
      referenceType: 'MICRO_CLAIM_STEP2_GARAGE',
      referenceId: rec.bookingId,
      idempotencyKey: `micro_claim_s2:${rec.claimId}`,
      description: `Quick Micro-Claim Step 2 garage settlement (cap ${rec.heldAmountVnd} VND)`,
      entries: [
        {
          accountCode: LedgerAccountCode.RENTER_SECURITY_DEPOSIT_LIABILITY,
          debitVnd: settled,
          creditVnd: 0,
          memo: `Quyết toán hóa đơn garage (${input.invoiceMediaId})`,
        },
        {
          accountCode: LedgerAccountCode.OWNER_RECONCILIATION_BALANCE,
          ownerId: booking.ownerId,
          debitVnd: 0,
          creditVnd: settled,
          memo: 'Ghi có bồi thường theo hóa đơn garage Micro-Claim Bước 2',
        },
      ],
    });
    return rec;
  }
}
