import { Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { LedgerAccountCode } from '../../common/domain.enums';
import { maskIdentifier } from '../../common/pii-masker.util';
import { SystemConfigService } from '../system-config/system-config.service';
import { LedgerService } from './ledger.service';

export interface TaxRecordItem {
  id: string;
  bookingId: string;
  ownerId: string;
  periodYm: string;
  recordType: 'WITHHOLDING' | 'REFUND_ADJUSTMENT';
  ownerGrossVnd: number;
  vatRate: number;
  pitRate: number;
  vatAmountVnd: number;
  pitAmountVnd: number;
  totalTaxVnd: number;
  ledgerJournalId: string;
  createdAt: string;
}

@Injectable()
export class TaxEngineService {
  private readonly records: TaxRecordItem[] = [];

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly ledgerService: LedgerService,
  ) {}

  withholdOnOwnerGross(input: {
    bookingId: string;
    ownerId: string;
    rentalBaseVnd: number;
    deliveryFeeVnd: number;
    periodYm?: string;
  }): TaxRecordItem {
    const ownerGrossVnd = Math.round(input.rentalBaseVnd) + Math.round(input.deliveryFeeVnd);
    const vatRate = this.systemConfigService.getNumber('tax.self_drive.vat_rate');
    const pitRate = this.systemConfigService.getNumber('tax.self_drive.pit_rate');
    const totalRate = Number((vatRate + pitRate).toFixed(6));

    const totalTaxVnd = Math.round(ownerGrossVnd * totalRate);
    const vatAmountVnd = Math.round(ownerGrossVnd * vatRate);
    const pitAmountVnd = totalTaxVnd - vatAmountVnd;

    const journal = this.ledgerService.postJournal({
      referenceType: 'TAX_WITHHOLDING_ND117',
      referenceId: input.bookingId,
      idempotencyKey: `tax_withhold:${input.bookingId}`,
      description: `ND 117/2025 withholding tax (${Math.round(totalRate * 100)}%) on Owner_Gross=${ownerGrossVnd}`,
      entries: [
        {
          accountCode: LedgerAccountCode.OWNER_PENDING_EARNINGS,
          ownerId: input.ownerId,
          debitVnd: totalTaxVnd,
          creditVnd: 0,
          memo: 'Khấu trừ thuế GTGT + TNCN nộp thay theo NĐ 117/2025',
        },
        {
          accountCode: LedgerAccountCode.TAX_PAYABLE_VAT_GTGT,
          debitVnd: 0,
          creditVnd: vatAmountVnd,
          memo: `Thuế GTGT khấu trừ (${Math.round(vatRate * 100)}%)`,
        },
        {
          accountCode: LedgerAccountCode.TAX_PAYABLE_PIT_TNCN,
          debitVnd: 0,
          creditVnd: pitAmountVnd,
          memo: `Thuế TNCN khấu trừ (${Math.round(pitRate * 100)}%)`,
        },
      ],
    });

    const record: TaxRecordItem = {
      id: randomUUID(),
      bookingId: input.bookingId,
      ownerId: input.ownerId,
      periodYm: input.periodYm ?? new Date().toISOString().slice(0, 7),
      recordType: 'WITHHOLDING',
      ownerGrossVnd,
      vatRate,
      pitRate,
      vatAmountVnd,
      pitAmountVnd,
      totalTaxVnd,
      ledgerJournalId: journal.id,
      createdAt: new Date().toISOString(),
    };
    this.records.push(record);
    return record;
  }

  recordCancelOrRefundAdjustment(input: {
    bookingId: string;
    ownerId: string;
    refundedOwnerGrossVnd: number;
    periodYm?: string;
    adjustmentKey?: string;
  }): TaxRecordItem {
    const refundedGross = Math.round(input.refundedOwnerGrossVnd);
    const vatRate = this.systemConfigService.getNumber('tax.self_drive.vat_rate');
    const pitRate = this.systemConfigService.getNumber('tax.self_drive.pit_rate');
    const totalRate = Number((vatRate + pitRate).toFixed(6));

    const totalTaxReversalVnd = Math.round(refundedGross * totalRate);
    const vatReversalVnd = Math.round(refundedGross * vatRate);
    const pitReversalVnd = totalTaxReversalVnd - vatReversalVnd;

    const journal = this.ledgerService.postJournal({
      referenceType: 'TAX_REFUND_ADJUSTMENT_ND117',
      referenceId: input.bookingId,
      idempotencyKey: input.adjustmentKey ?? `tax_adjust:${input.bookingId}:${refundedGross}`,
      description: `ND 117/2025 cancel/refund tax adjustment on refunded Owner_Gross=${refundedGross}`,
      entries: [
        {
          accountCode: LedgerAccountCode.TAX_PAYABLE_VAT_GTGT,
          debitVnd: vatReversalVnd,
          creditVnd: 0,
          memo: 'Điều chỉnh giảm thuế GTGT do hủy/hoàn đơn',
        },
        {
          accountCode: LedgerAccountCode.TAX_PAYABLE_PIT_TNCN,
          debitVnd: pitReversalVnd,
          creditVnd: 0,
          memo: 'Điều chỉnh giảm thuế TNCN do hủy/hoàn đơn',
        },
        {
          accountCode: LedgerAccountCode.OWNER_PENDING_EARNINGS,
          ownerId: input.ownerId,
          debitVnd: 0,
          creditVnd: totalTaxReversalVnd,
          memo: 'Hoàn bút toán khấu trừ thuế do hủy/hoàn đơn',
        },
      ],
    });

    const record: TaxRecordItem = {
      id: randomUUID(),
      bookingId: input.bookingId,
      ownerId: input.ownerId,
      periodYm: input.periodYm ?? new Date().toISOString().slice(0, 7),
      recordType: 'REFUND_ADJUSTMENT',
      ownerGrossVnd: -refundedGross,
      vatRate,
      pitRate,
      vatAmountVnd: -vatReversalVnd,
      pitAmountVnd: -pitReversalVnd,
      totalTaxVnd: -totalTaxReversalVnd,
      ledgerJournalId: journal.id,
      createdAt: new Date().toISOString(),
    };
    this.records.push(record);
    return record;
  }

  listRecords(): readonly TaxRecordItem[] {
    return this.records;
  }

  getTaxReport(periodYm?: string) {
    const period = periodYm ?? new Date().toISOString().slice(0, 7);
    const matching = this.records.filter((r) => !periodYm || r.periodYm === periodYm);

    let totalOwnerGrossVnd = 0;
    let totalVatWithheldVnd = 0;
    let totalPitWithheldVnd = 0;
    let totalTaxWithheldVnd = 0;
    let adjustmentCount = 0;

    for (const item of matching) {
      totalOwnerGrossVnd += item.ownerGrossVnd;
      totalVatWithheldVnd += item.vatAmountVnd;
      totalPitWithheldVnd += item.pitAmountVnd;
      totalTaxWithheldVnd += item.totalTaxVnd;
      if (item.recordType === 'REFUND_ADJUSTMENT') {
        adjustmentCount += 1;
      }
    }

    return {
      period,
      totalOwnerGrossVnd,
      totalVatWithheldVnd,
      totalPitWithheldVnd,
      totalTaxWithheldVnd,
      adjustmentCount,
    };
  }

  generateTaxCertificate(ownerId: string, rawTaxId: string | null, periodYm?: string) {
    const period = periodYm ?? new Date().toISOString().slice(0, 7);
    const matching = this.records.filter(
      (r) => r.ownerId === ownerId && (!periodYm || r.periodYm === periodYm),
    );

    const ownerGrossVnd = matching.reduce((sum, item) => sum + item.ownerGrossVnd, 0);
    const vatWithheldVnd = matching.reduce((sum, item) => sum + item.vatAmountVnd, 0);
    const pitWithheldVnd = matching.reduce((sum, item) => sum + item.pitAmountVnd, 0);
    const totalTaxWithheldVnd = matching.reduce((sum, item) => sum + item.totalTaxVnd, 0);

    return {
      certificateNumber: `DRIVO-TAX-${period.replace('-', '')}-${ownerId.slice(-6).toUpperCase()}`,
      ownerId,
      maskedTaxId: rawTaxId ? maskIdentifier(rawTaxId, 3, 3) : 'UNREGISTERED',
      period,
      ownerGrossVnd,
      vatWithheldVnd,
      pitWithheldVnd,
      totalTaxWithheldVnd,
      legalBasis: 'Nghị định 117/2025/NĐ-CP',
      issuedAt: new Date().toISOString(),
    };
  }
}
