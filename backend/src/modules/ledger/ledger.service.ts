import { BadRequestException, Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { LedgerAccountCode } from '../../common/domain.enums';
import { SystemConfigService } from '../system-config/system-config.service';

export interface LedgerEntryInput {
  accountCode: LedgerAccountCode;
  ownerId?: string | null;
  debitVnd: number;
  creditVnd: number;
  memo?: string;
}

export interface LedgerJournalRecord {
  id: string;
  referenceType: string;
  referenceId: string;
  idempotencyKey: string;
  description: string;
  totalDebitVnd: number;
  totalCreditVnd: number;
  entries: Array<{
    id: string;
    accountCode: LedgerAccountCode;
    ownerId: string | null;
    debitVnd: number;
    creditVnd: number;
    memo: string | null;
  }>;
  createdAt: string;
}

export interface RollingReserveRecord {
  id: string;
  ownerId: string;
  bookingId: string;
  amountVnd: number;
  rateApplied: number;
  releaseAt: string;
  status: 'HELD' | 'RELEASED' | 'CONSUMED_OFFSET';
}

export interface HolidayDepositRecord {
  id: string;
  ownerId: string;
  holidayPeriodCode: string;
  depositedAtPspVnd: number;
  remainingVnd: number;
  status: 'ACTIVE' | 'PARTIALLY_DEDUCTED' | 'REFUNDED';
}

export interface CompletedBookingSettlementInput {
  bookingId: string;
  ownerId: string;
  ownerIsTrusted: boolean;
  rentalBaseVnd: number;
  deliveryFeeVnd: number;
  taxWithheldVnd: number;
  ownerCommissionVnd: number;
  now?: Date;
}

export interface CompletedBookingSettlementResult {
  journalId: string;
  ownerGrossVnd: number;
  taxWithheldVnd: number;
  ownerCommissionVnd: number;
  rollingReserveHoldVnd: number;
  negativeBalanceOffsetVnd: number;
  ownerNetPayoutVnd: number;
  rollingReserveRecord: RollingReserveRecord | null;
}

@Injectable()
export class LedgerService {
  private readonly journalsByIdempotencyKey = new Map<string, LedgerJournalRecord>();
  private readonly journals: LedgerJournalRecord[] = [];
  private readonly rollingReserves: RollingReserveRecord[] = [];
  private readonly holidayDeposits: HolidayDepositRecord[] = [];
  private externalPspStatementOverrideVnd: number | null = null;

  constructor(private readonly systemConfigService: SystemConfigService) {}

  listJournals(): readonly LedgerJournalRecord[] {
    return this.journals;
  }

  recordExternalPspStatementTotal(statementVnd: number | null): void {
    this.externalPspStatementOverrideVnd =
      statementVnd === null ? null : Math.round(statementVnd);
  }

  postJournal(input: {
    referenceType: string;
    referenceId: string;
    idempotencyKey: string;
    description: string;
    entries: LedgerEntryInput[];
  }): LedgerJournalRecord {
    const existing = this.journalsByIdempotencyKey.get(input.idempotencyKey);
    if (existing) {
      return existing;
    }

    if (input.entries.length < 2) {
      throw new BadRequestException({
        code: 'LEDGER_MIN_TWO_ENTRIES',
        message: 'A double-entry ledger journal requires at least 2 entries.',
      });
    }

    let totalDebitVnd = 0;
    let totalCreditVnd = 0;

    const normalizedEntries = input.entries.map((line) => {
      if (!Number.isInteger(line.debitVnd) || !Number.isInteger(line.creditVnd)) {
        throw new BadRequestException({
          code: 'LEDGER_NON_INTEGER_VND',
          message: 'All ledger entries must use exact integer VND amounts.',
        });
      }
      if (line.debitVnd < 0 || line.creditVnd < 0) {
        throw new BadRequestException({
          code: 'LEDGER_NEGATIVE_ENTRY',
          message: 'Ledger debit/credit amounts cannot be negative.',
        });
      }
      if (line.debitVnd > 0 && line.creditVnd > 0) {
        throw new BadRequestException({
          code: 'LEDGER_BOTH_SIDES_POPULATED',
          message: 'A single ledger entry cannot have both debitVnd and creditVnd > 0.',
        });
      }
      totalDebitVnd += line.debitVnd;
      totalCreditVnd += line.creditVnd;

      return {
        id: randomUUID(),
        accountCode: line.accountCode,
        ownerId: line.ownerId ?? null,
        debitVnd: line.debitVnd,
        creditVnd: line.creditVnd,
        memo: line.memo ?? null,
      };
    });

    if (totalDebitVnd <= 0 || totalDebitVnd !== totalCreditVnd) {
      throw new BadRequestException({
        code: 'LEDGER_UNBALANCED_JOURNAL',
        message: `Double-entry invariant violated: SUM(debit)=${totalDebitVnd} !== SUM(credit)=${totalCreditVnd}.`,
      });
    }

    const journal: LedgerJournalRecord = {
      id: randomUUID(),
      referenceType: input.referenceType,
      referenceId: input.referenceId,
      idempotencyKey: input.idempotencyKey,
      description: input.description,
      totalDebitVnd,
      totalCreditVnd,
      entries: normalizedEntries,
      createdAt: new Date().toISOString(),
    };

    this.journals.push(journal);
    this.journalsByIdempotencyKey.set(input.idempotencyKey, journal);
    return journal;
  }

  recordPspCustomerPayment(input: {
    pspTransactionId: string;
    bookingId: string;
    ownerId: string;
    rentalPortionVnd: number;
    renterFeePortionVnd: number;
    insurancePortionVnd: number;
    securityDepositPortionVnd: number;
  }): LedgerJournalRecord {
    const totalReceived =
      input.rentalPortionVnd +
      input.renterFeePortionVnd +
      input.insurancePortionVnd +
      input.securityDepositPortionVnd;

    const entries: LedgerEntryInput[] = [
      {
        accountCode: LedgerAccountCode.PSP_CLEARING_ACCOUNT,
        debitVnd: totalReceived,
        creditVnd: 0,
        memo: `PSP IPN collected (${input.pspTransactionId})`,
      },
    ];

    if (input.rentalPortionVnd > 0) {
      entries.push({
        accountCode: LedgerAccountCode.OWNER_PENDING_EARNINGS,
        ownerId: input.ownerId,
        debitVnd: 0,
        creditVnd: input.rentalPortionVnd,
        memo: 'Thu nhập chờ thanh toán (Owner pending earnings)',
      });
    }
    if (input.renterFeePortionVnd > 0) {
      entries.push({
        accountCode: LedgerAccountCode.PLATFORM_COMMISSION_REVENUE,
        debitVnd: 0,
        creditVnd: input.renterFeePortionVnd,
        memo: 'Phí dịch vụ sàn từ khách thuê',
      });
    }
    if (input.insurancePortionVnd > 0) {
      entries.push({
        accountCode: LedgerAccountCode.INSURANCE_PAYABLE_DNBH,
        debitVnd: 0,
        creditVnd: input.insurancePortionVnd,
        memo: 'Thu hộ bảo hiểm vật chất theo chuyến',
      });
    }
    if (input.securityDepositPortionVnd > 0) {
      entries.push({
        accountCode: LedgerAccountCode.RENTER_SECURITY_DEPOSIT_LIABILITY,
        debitVnd: 0,
        creditVnd: input.securityDepositPortionVnd,
        memo: 'Cọc bảo đảm chuyến tạm giữ tại TGTT',
      });
    }

    return this.postJournal({
      referenceType: 'PSP_IPN_COLLECTION',
      referenceId: input.bookingId,
      idempotencyKey: `psp_ipn:${input.pspTransactionId}`,
      description: `PSP IPN receipt for booking ${input.bookingId}`,
      entries,
    });
  }

  recordOwnerNegativeAdjustment(input: {
    ownerId: string;
    bookingId: string;
    penaltyVnd: number;
    reason: string;
    idempotencyKey: string;
  }): LedgerJournalRecord {
    return this.postJournal({
      referenceType: 'OWNER_NEGATIVE_ADJUSTMENT',
      referenceId: input.bookingId,
      idempotencyKey: input.idempotencyKey,
      description: input.reason,
      entries: [
        {
          accountCode: LedgerAccountCode.OWNER_RECONCILIATION_BALANCE,
          ownerId: input.ownerId,
          debitVnd: input.penaltyVnd,
          creditVnd: 0,
          memo: `Khấu trừ nghĩa vụ chủ xe (${input.reason})`,
        },
        {
          accountCode: LedgerAccountCode.PSP_CLEARING_ACCOUNT,
          debitVnd: 0,
          creditVnd: input.penaltyVnd,
          memo: 'Nghĩa vụ bồi hoàn/phạt cọc tại TGTT',
        },
      ],
    });
  }

  recordHolidayDeposit(input: {
    ownerId: string;
    holidayPeriodCode: string;
    amountVnd: number;
    idempotencyKey: string;
  }): HolidayDepositRecord {
    this.postJournal({
      referenceType: 'OWNER_HOLIDAY_DEPOSIT',
      referenceId: `${input.ownerId}:${input.holidayPeriodCode}`,
      idempotencyKey: input.idempotencyKey,
      description: `Ký quỹ cam kết Lễ Tết (${input.holidayPeriodCode}) tại TGTT`,
      entries: [
        {
          accountCode: LedgerAccountCode.PSP_CLEARING_ACCOUNT,
          debitVnd: input.amountVnd,
          creditVnd: 0,
          memo: 'Tiền ký quỹ cam kết Lễ Tết giữ tại TGTT',
        },
        {
          accountCode: LedgerAccountCode.OWNER_HOLIDAY_DEPOSIT,
          ownerId: input.ownerId,
          debitVnd: 0,
          creditVnd: input.amountVnd,
          memo: `Ký quỹ cam kết Lễ Tết ${input.holidayPeriodCode}`,
        },
      ],
    });

    const record: HolidayDepositRecord = {
      id: randomUUID(),
      ownerId: input.ownerId,
      holidayPeriodCode: input.holidayPeriodCode,
      depositedAtPspVnd: input.amountVnd,
      remainingVnd: input.amountVnd,
      status: 'ACTIVE',
    };
    this.holidayDeposits.push(record);
    return record;
  }

  settleCompletedBooking(
    input: CompletedBookingSettlementInput,
  ): CompletedBookingSettlementResult {
    const now = input.now ?? new Date();
    const ownerGrossVnd = input.rentalBaseVnd + input.deliveryFeeVnd;

    const reserveRate = input.ownerIsTrusted
      ? this.systemConfigService.getNumber('reserve.trusted_owner_rate')
      : this.systemConfigService.getNumber('reserve.new_owner_rate');
    const reserveDays = input.ownerIsTrusted
      ? this.systemConfigService.getInteger('reserve.trusted_owner_hold_days')
      : this.systemConfigService.getInteger('reserve.new_owner_hold_days');
    const reserveCapVnd = this.systemConfigService.getInteger('reserve.cap_vnd');

    const rollingReserveHoldVnd = Math.min(Math.round(ownerGrossVnd * reserveRate), reserveCapVnd);

    // Note: taxWithheldVnd is already debited from OWNER_PENDING_EARNINGS by TaxEngineService.
    // Remaining pending earnings available before commission & rolling reserve:
    const remainingAfterTax = Math.max(0, ownerGrossVnd - input.taxWithheldVnd);
    const distributableBeforeOffset = Math.max(
      0,
      remainingAfterTax - input.ownerCommissionVnd - rollingReserveHoldVnd,
    );

    const existingNegativeVnd = this.getOwnerNegativeBalanceVnd(input.ownerId);
    const negativeBalanceOffsetVnd = Math.min(existingNegativeVnd, distributableBeforeOffset);
    const ownerNetPayoutVnd = distributableBeforeOffset - negativeBalanceOffsetVnd;

    const entries: LedgerEntryInput[] = [];
    const totalDebitedFromPending =
      input.ownerCommissionVnd + rollingReserveHoldVnd + distributableBeforeOffset;

    if (totalDebitedFromPending > 0) {
      entries.push({
        accountCode: LedgerAccountCode.OWNER_PENDING_EARNINGS,
        ownerId: input.ownerId,
        debitVnd: totalDebitedFromPending,
        creditVnd: 0,
        memo: 'Kết chuyển thu nhập chờ thanh toán sau cửa sổ 24h',
      });
    }

    if (input.ownerCommissionVnd > 0) {
      entries.push({
        accountCode: LedgerAccountCode.PLATFORM_COMMISSION_REVENUE,
        debitVnd: 0,
        creditVnd: input.ownerCommissionVnd,
        memo: 'Hoa hồng sàn phần chủ xe (c_o × R)',
      });
    }

    if (rollingReserveHoldVnd > 0) {
      entries.push({
        accountCode: LedgerAccountCode.OWNER_ROLLING_RESERVE,
        ownerId: input.ownerId,
        debitVnd: 0,
        creditVnd: rollingReserveHoldVnd,
        memo: `Trích giữ Rolling Reserve (${Math.round(reserveRate * 100)}% / ${reserveDays} ngày)`,
      });
    }

    if (distributableBeforeOffset > 0) {
      entries.push({
        accountCode: LedgerAccountCode.OWNER_RECONCILIATION_BALANCE,
        ownerId: input.ownerId,
        debitVnd: 0,
        creditVnd: distributableBeforeOffset,
        memo:
          negativeBalanceOffsetVnd > 0
            ? `Ghi có Số dư đối soát (tự động bù trừ số dư âm ${negativeBalanceOffsetVnd}đ)`
            : 'Ghi có Số dư đối soát sẵn sàng chi hộ T+1',
      });
    }

    const journal = this.postJournal({
      referenceType: 'BOOKING_SETTLEMENT_T1',
      referenceId: input.bookingId,
      idempotencyKey: `settlement:${input.bookingId}`,
      description: `T+1 settlement for booking ${input.bookingId}`,
      entries,
    });

    let reserveRecord: RollingReserveRecord | null = null;
    if (rollingReserveHoldVnd > 0) {
      reserveRecord = {
        id: randomUUID(),
        ownerId: input.ownerId,
        bookingId: input.bookingId,
        amountVnd: rollingReserveHoldVnd,
        rateApplied: reserveRate,
        releaseAt: new Date(now.getTime() + reserveDays * 24 * 3600 * 1000).toISOString(),
        status: 'HELD',
      };
      this.rollingReserves.push(reserveRecord);
    }

    return {
      journalId: journal.id,
      ownerGrossVnd,
      taxWithheldVnd: input.taxWithheldVnd,
      ownerCommissionVnd: input.ownerCommissionVnd,
      rollingReserveHoldVnd,
      negativeBalanceOffsetVnd,
      ownerNetPayoutVnd,
      rollingReserveRecord: reserveRecord,
    };
  }

  getLiabilityBalanceVnd(accountCode: LedgerAccountCode, ownerId?: string): number {
    let balance = 0;
    for (const journal of this.journals) {
      for (const entry of journal.entries) {
        if (entry.accountCode !== accountCode) {
          continue;
        }
        if (ownerId !== undefined && entry.ownerId !== ownerId) {
          continue;
        }
        balance += entry.creditVnd - entry.debitVnd;
      }
    }
    return balance;
  }

  getAssetBalanceVnd(accountCode: LedgerAccountCode): number {
    let balance = 0;
    for (const journal of this.journals) {
      for (const entry of journal.entries) {
        if (entry.accountCode !== accountCode) {
          continue;
        }
        balance += entry.debitVnd - entry.creditVnd;
      }
    }
    return balance;
  }

  getOwnerNegativeBalanceVnd(ownerId: string): number {
    const reconBalance = this.getLiabilityBalanceVnd(
      LedgerAccountCode.OWNER_RECONCILIATION_BALANCE,
      ownerId,
    );
    return reconBalance < 0 ? Math.abs(reconBalance) : 0;
  }

  getOwnerEarningsSummary(ownerId: string, payoutLockedUntil: string | null = null) {
    const pendingEarningsVnd = Math.max(
      0,
      this.getLiabilityBalanceVnd(LedgerAccountCode.OWNER_PENDING_EARNINGS, ownerId),
    );
    const reconRaw = this.getLiabilityBalanceVnd(
      LedgerAccountCode.OWNER_RECONCILIATION_BALANCE,
      ownerId,
    );
    const reconciliationBalanceVnd = Math.max(0, reconRaw);
    const negativeBalanceVnd = reconRaw < 0 ? Math.abs(reconRaw) : 0;
    const rollingReserveHeldVnd = Math.max(
      0,
      this.getLiabilityBalanceVnd(LedgerAccountCode.OWNER_ROLLING_RESERVE, ownerId),
    );
    const holidayDepositHeldVnd = Math.max(
      0,
      this.getLiabilityBalanceVnd(LedgerAccountCode.OWNER_HOLIDAY_DEPOSIT, ownerId),
    );

    const totalTaxWithheldVnd =
      this.getLiabilityBalanceVnd(LedgerAccountCode.TAX_PAYABLE_VAT_GTGT) +
      this.getLiabilityBalanceVnd(LedgerAccountCode.TAX_PAYABLE_PIT_TNCN);

    return {
      ownerId,
      pendingEarningsVnd,
      reconciliationBalanceVnd,
      negativeBalanceVnd,
      rollingReserveHeldVnd,
      totalTaxWithheldVnd,
      holidayDepositHeldVnd,
      payoutCycle: 'T+1_AFTER_24H_WINDOW',
      payoutLockedUntil,
    };
  }

  listRollingReserves(ownerId?: string): RollingReserveRecord[] {
    return ownerId
      ? this.rollingReserves.filter((r) => r.ownerId === ownerId)
      : [...this.rollingReserves];
  }

  listHolidayDeposits(ownerId?: string): HolidayDepositRecord[] {
    return ownerId
      ? this.holidayDeposits.filter((d) => d.ownerId === ownerId)
      : [...this.holidayDeposits];
  }

  getReconciliationReport() {
    let totalDebitsVnd = 0;
    let totalCreditsVnd = 0;

    for (const journal of this.journals) {
      totalDebitsVnd += journal.totalDebitVnd;
      totalCreditsVnd += journal.totalCreditVnd;
    }

    const ledgerPspClearingVnd = this.getAssetBalanceVnd(LedgerAccountCode.PSP_CLEARING_ACCOUNT);
    const pspStatementTotalVnd =
      this.externalPspStatementOverrideVnd !== null
        ? this.externalPspStatementOverrideVnd
        : ledgerPspClearingVnd;
    const varianceVnd = ledgerPspClearingVnd - pspStatementTotalVnd;
    const pendingEarningsTotalVnd = Math.max(
      0,
      this.getLiabilityBalanceVnd(LedgerAccountCode.OWNER_PENDING_EARNINGS),
    );
    const rollingReserveTotalVnd = Math.max(
      0,
      this.getLiabilityBalanceVnd(LedgerAccountCode.OWNER_ROLLING_RESERVE),
    );

    return {
      asOfDate: new Date().toISOString().slice(0, 10),
      totalDebitsVnd,
      totalCreditsVnd,
      balanced: totalDebitsVnd === totalCreditsVnd,
      pspStatementTotalVnd,
      varianceVnd,
      pendingEarningsTotalVnd,
      rollingReserveTotalVnd,
      journals: this.journals.map((j) => ({
        journalId: j.id,
        referenceType: j.referenceType,
        referenceId: j.referenceId,
        debitTotalVnd: j.totalDebitVnd,
        creditTotalVnd: j.totalCreditVnd,
        createdAt: j.createdAt,
      })),
    };
  }
}
