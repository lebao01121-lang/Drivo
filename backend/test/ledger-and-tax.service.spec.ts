import { LedgerAccountCode } from '../src/common/domain.enums';
import { LedgerService } from '../src/modules/ledger/ledger.service';
import { TaxEngineService } from '../src/modules/ledger/tax-engine.service';
import { SystemConfigService } from '../src/modules/system-config/system-config.service';

describe('LedgerService & TaxEngineService (Double-Entry, Rolling Reserve, Negative Offset, ND 117/2025)', () => {
  let systemConfig: SystemConfigService;
  let ledger: LedgerService;
  let taxEngine: TaxEngineService;

  beforeEach(() => {
    systemConfig = new SystemConfigService();
    ledger = new LedgerService(systemConfig);
    taxEngine = new TaxEngineService(systemConfig, ledger);
  });

  it('rejects unbalanced or non-integer double-entry ledger journals', () => {
    expect(() =>
      ledger.postJournal({
        referenceType: 'TEST',
        referenceId: 'ref-1',
        idempotencyKey: 'unbalanced-1',
        description: 'Unbalanced journal must fail',
        entries: [
          { accountCode: LedgerAccountCode.PSP_CLEARING_ACCOUNT, debitVnd: 100000, creditVnd: 0 },
          {
            accountCode: LedgerAccountCode.OWNER_PENDING_EARNINGS,
            ownerId: 'owner-1',
            debitVnd: 0,
            creditVnd: 99000,
          },
        ],
      }),
    ).toThrow(/Double-entry invariant violated/);

    expect(() =>
      ledger.postJournal({
        referenceType: 'TEST',
        referenceId: 'ref-2',
        idempotencyKey: 'non-int-1',
        description: 'Non-integer VND must fail',
        entries: [
          { accountCode: LedgerAccountCode.PSP_CLEARING_ACCOUNT, debitVnd: 100.5, creditVnd: 0 },
          {
            accountCode: LedgerAccountCode.OWNER_PENDING_EARNINGS,
            ownerId: 'owner-1',
            debitVnd: 0,
            creditVnd: 100.5,
          },
        ],
      }),
    ).toThrow(/integer VND/);
  });

  it('computes ND 117/2025 10% withholding (5% GTGT + 5% TNCN) on Owner_Gross = R + Delivery and reverses on cancel/refund', () => {
    const ownerId = 'owner-tax-1';
    // Initial PSP collection crediting OWNER_PENDING_EARNINGS with Owner_Gross = 2,800,000
    ledger.recordPspCustomerPayment({
      pspTransactionId: 'psp_tx_1',
      bookingId: 'bk-tax-1',
      ownerId,
      rentalPortionVnd: 2800000,
      renterFeePortionVnd: 162000,
      insurancePortionVnd: 270000,
      securityDepositPortionVnd: 15000000,
    });

    const withheld = taxEngine.withholdOnOwnerGross({
      bookingId: 'bk-tax-1',
      ownerId,
      rentalBaseVnd: 2700000,
      deliveryFeeVnd: 100000,
      periodYm: '2026-12',
    });

    expect(withheld.ownerGrossVnd).toBe(2800000);
    expect(withheld.vatAmountVnd).toBe(140000);
    expect(withheld.pitAmountVnd).toBe(140000);
    expect(withheld.totalTaxVnd).toBe(280000);

    // Partial refund adjustment for 1,000,000 refunded owner gross
    const adjustment = taxEngine.recordCancelOrRefundAdjustment({
      bookingId: 'bk-tax-1',
      ownerId,
      refundedOwnerGrossVnd: 1000000,
      periodYm: '2026-12',
    });

    expect(adjustment.totalTaxVnd).toBe(-100000);
    expect(adjustment.vatAmountVnd).toBe(-50000);
    expect(adjustment.pitAmountVnd).toBe(-50000);

    const cert = taxEngine.generateTaxCertificate(ownerId, '079088001234', '2026-12');
    expect(cert.ownerGrossVnd).toBe(1800000);
    expect(cert.vatWithheldVnd).toBe(90000);
    expect(cert.pitWithheldVnd).toBe(90000);
    expect(cert.totalTaxWithheldVnd).toBe(180000);
    expect(cert.maskedTaxId).toBe('079***234');

    const recon = ledger.getReconciliationReport();
    expect(recon.balanced).toBe(true);
    expect(recon.totalDebitsVnd).toBe(recon.totalCreditsVnd);
  });

  it('applies rolling reserve (10%/30d new vs 3% trusted + cap) and offsets negative reconciliation balance on next trip', () => {
    const ownerId = 'owner-offset-1';

    // Step 1: Owner previously cancelled a confirmed booking -> owes 500,000 VND negative balance
    ledger.recordOwnerNegativeAdjustment({
      ownerId,
      bookingId: 'bk-prev-cancel',
      penaltyVnd: 500000,
      reason: 'Owner cancel penalty BLDS Art. 328',
      idempotencyKey: 'neg-1',
    });
    expect(ledger.getOwnerNegativeBalanceVnd(ownerId)).toBe(500000);

    // Step 2: New booking completes with R = 2,700,000, D = 100,000 -> Owner_Gross = 2,800,000
    ledger.recordPspCustomerPayment({
      pspTransactionId: 'psp_tx_next',
      bookingId: 'bk-next-1',
      ownerId,
      rentalPortionVnd: 2800000,
      renterFeePortionVnd: 162000,
      insurancePortionVnd: 270000,
      securityDepositPortionVnd: 0,
    });

    const taxRec = taxEngine.withholdOnOwnerGross({
      bookingId: 'bk-next-1',
      ownerId,
      rentalBaseVnd: 2700000,
      deliveryFeeVnd: 100000,
    });

    const settlement = ledger.settleCompletedBooking({
      bookingId: 'bk-next-1',
      ownerId,
      ownerIsTrusted: false, // 10% rolling reserve for 30 days
      rentalBaseVnd: 2700000,
      deliveryFeeVnd: 100000,
      taxWithheldVnd: taxRec.totalTaxVnd, // 280,000
      ownerCommissionVnd: 162000, // 6% of 2,700,000
    });

    expect(settlement.rollingReserveHoldVnd).toBe(280000);
    expect(settlement.negativeBalanceOffsetVnd).toBe(500000);
    // Distributable before offset: 2,800,000 - 280,000 (tax) - 162,000 (c_o) - 280,000 (reserve) = 2,078,000
    // After 500,000 negative offset => 1,578,000
    expect(settlement.ownerNetPayoutVnd).toBe(1578000);
    expect(ledger.getOwnerNegativeBalanceVnd(ownerId)).toBe(0);

    const summary = ledger.getOwnerEarningsSummary(ownerId);
    expect(summary.reconciliationBalanceVnd).toBe(1578000);
    expect(summary.rollingReserveHeldVnd).toBe(280000);
    expect(summary.negativeBalanceVnd).toBe(0);

    // Verify trusted owner gets 3% reserve rate and respects cap
    systemConfig.updateConfig('reserve.cap_vnd', 200000);
    const trustedOwner = 'owner-trusted-1';
    ledger.recordPspCustomerPayment({
      pspTransactionId: 'psp_tx_trusted',
      bookingId: 'bk-trusted-1',
      ownerId: trustedOwner,
      rentalPortionVnd: 10000000,
      renterFeePortionVnd: 0,
      insurancePortionVnd: 0,
      securityDepositPortionVnd: 0,
    });
    const trustedSettlement = ledger.settleCompletedBooking({
      bookingId: 'bk-trusted-1',
      ownerId: trustedOwner,
      ownerIsTrusted: true, // 3% of 10M = 300k, capped at 200k
      rentalBaseVnd: 10000000,
      deliveryFeeVnd: 0,
      taxWithheldVnd: 1000000,
      ownerCommissionVnd: 600000,
    });
    expect(trustedSettlement.rollingReserveHoldVnd).toBe(200000);
    expect(ledger.getReconciliationReport().balanced).toBe(true);
  });
});
