import { Injectable, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { InvariantAlertCode, LedgerAccountCode } from '../common/domain.enums';
import { B2bCorporateService } from '../modules/b2b-corporate/b2b-corporate.service';
import { VatInvoiceOrchestratorService } from '../modules/b2b-corporate/vat-invoice-orchestrator.service';
import { FeatureFlagsService } from '../modules/feature-flags/feature-flags.service';
import { PaymentGuaranteeService } from '../modules/guarantee/payment-guarantee.service';
import { KeylessFallbackService } from '../modules/keyless-hourly/keyless-fallback.service';
import { LedgerService } from '../modules/ledger/ledger.service';
import { TaxEngineService } from '../modules/ledger/tax-engine.service';
import { NotificationsService } from '../modules/notifications/notifications.service';
import { DualGpsCorrelationEngine } from '../modules/soc-security/dual-gps-correlation.service';
import { SystemConfigService } from '../modules/system-config/system-config.service';
import { FineSupportPilotService } from '../modules/v15-experience/fine-support-pilot.service';
import { PiiRedactorUtil } from './pii-redactor.util';

export type InvariantSeverity = 'OK' | 'WARNING' | 'HIGH' | 'CRITICAL';

export interface InvariantCheckResult {
  code: InvariantAlertCode;
  healthy: boolean;
  severity: InvariantSeverity;
  summary: string;
  details: Record<string, unknown>;
  checkedAt: string;
}

export interface StructuredSreAlert {
  alertCode: InvariantAlertCode;
  severity: Exclude<InvariantSeverity, 'OK'>;
  message: string;
  details: Record<string, unknown>;
  emittedAt: string;
}

export interface InvariantVerificationReport {
  overallHealthy: boolean;
  checkedAt: string;
  breachCount: number;
  invariants: InvariantCheckResult[];
  alerts: StructuredSreAlert[];
}

@Injectable()
export class ContinuousInvariantVerifierService implements OnModuleInit, OnModuleDestroy {
  private sweepTimer: NodeJS.Timeout | null = null;
  private lastReport: InvariantVerificationReport | null = null;
  private readonly breachCounts = new Map<string, number>();
  private readonly structuredAlertLogs: string[] = [];

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly ledgerService: LedgerService,
    private readonly taxEngineService: TaxEngineService,
    private readonly paymentGuaranteeService: PaymentGuaranteeService,
    private readonly b2bCorporateService: B2bCorporateService,
    private readonly vatInvoiceOrchestratorService: VatInvoiceOrchestratorService,
    private readonly keylessFallbackService: KeylessFallbackService,
    private readonly dualGpsCorrelationEngine: DualGpsCorrelationEngine,
    private readonly fineSupportPilotService: FineSupportPilotService,
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly notificationsService: NotificationsService,
  ) {}

  onModuleInit(): void {
    const intervalSeconds = Math.max(
      5,
      this.systemConfigService.getInteger('observability.invariant_sweep_interval_seconds'),
    );
    // Run initial baseline check synchronously and schedule non-blocking unref'd background sweep
    this.verifyAllInvariants();
    if (process.env.NODE_ENV !== 'test') {
      this.sweepTimer = setInterval(() => {
        this.verifyAllInvariants();
      }, intervalSeconds * 1000);
      this.sweepTimer.unref();
    }
  }

  onModuleDestroy(): void {
    if (this.sweepTimer) {
      clearInterval(this.sweepTimer);
      this.sweepTimer = null;
    }
  }

  getLatestReport(): InvariantVerificationReport {
    return this.lastReport ?? this.verifyAllInvariants();
  }

  getBreachCounts(): Record<string, number> {
    const out: Record<string, number> = {};
    for (const [key, count] of this.breachCounts.entries()) {
      out[key] = count;
    }
    return out;
  }

  getRecentStructuredAlertLogs(): readonly string[] {
    return [...this.structuredAlertLogs];
  }

  verifyAllInvariants(asOf: Date = new Date()): InvariantVerificationReport {
    const checkedAt = asOf.toISOString();
    const checks: InvariantCheckResult[] = [
      this.checkLedgerImbalance(checkedAt),
      this.checkPspReconciliationDrift(asOf, checkedAt),
      this.checkTaxEngineDrift(checkedAt),
      this.checkIotKeylessSlaBreach(asOf, checkedAt),
      this.checkSocL4SlaBreach(asOf, checkedAt),
      this.checkFineSupportCircuitTrip(checkedAt),
    ];

    const alerts: StructuredSreAlert[] = [];
    for (const check of checks) {
      if (!check.healthy && check.severity !== 'OK') {
        const sanitizedDetails = PiiRedactorUtil.redactObject(check.details);
        const safeMessage = PiiRedactorUtil.redactString(check.summary);
        const alert: StructuredSreAlert = {
          alertCode: check.code,
          severity: check.severity,
          message: safeMessage,
          details: sanitizedDetails,
          emittedAt: checkedAt,
        };
        alerts.push(alert);

        const metricKey = `${check.code}|${check.severity}`;
        this.breachCounts.set(metricKey, (this.breachCounts.get(metricKey) ?? 0) + 1);

        const jsonLog = PiiRedactorUtil.formatSafeJsonLog('ALERT', `SRE_INVARIANT_${check.code}`, {
          alertCode: check.code,
          severity: check.severity,
          message: safeMessage,
          details: sanitizedDetails,
        });
        this.structuredAlertLogs.push(jsonLog);
        if (this.structuredAlertLogs.length > 200) {
          this.structuredAlertLogs.splice(0, this.structuredAlertLogs.length - 200);
        }

        this.notificationsService.dispatch({
          userId: 'sre-oncall-bot',
          channel: 'critical_security',
          title: `[SRE ${check.severity}] ${check.code}`,
          body: safeMessage,
          targetRole: 'ADMIN',
        });
      }
    }

    const report: InvariantVerificationReport = {
      overallHealthy: alerts.length === 0,
      checkedAt,
      breachCount: alerts.length,
      invariants: checks,
      alerts,
    };
    this.lastReport = report;
    return report;
  }

  private checkLedgerImbalance(checkedAt: string): InvariantCheckResult {
    const journals = this.ledgerService.listJournals();
    const recon = this.ledgerService.getReconciliationReport();
    const unbalancedJournalIds: string[] = [];

    for (const journal of journals) {
      let entryDebit = 0;
      let entryCredit = 0;
      for (const entry of journal.entries) {
        entryDebit += entry.debitVnd;
        entryCredit += entry.creditVnd;
      }
      if (
        journal.totalDebitVnd !== journal.totalCreditVnd ||
        entryDebit !== entryCredit ||
        entryDebit !== journal.totalDebitVnd
      ) {
        unbalancedJournalIds.push(journal.id);
      }
    }

    const aggregateMismatch = !recon.balanced || recon.totalDebitsVnd !== recon.totalCreditsVnd;
    const healthy = unbalancedJournalIds.length === 0 && !aggregateMismatch;

    return {
      code: 'LEDGER_IMBALANCE',
      healthy,
      severity: healthy ? 'OK' : 'CRITICAL',
      summary: healthy
        ? `Double-entry ledger balanced across ${journals.length} journals.`
        : `Ledger double-entry imbalance detected (${unbalancedJournalIds.length} unbalanced journals, debit=${recon.totalDebitsVnd}, credit=${recon.totalCreditsVnd}).`,
      details: {
        journalCount: journals.length,
        totalDebitsVnd: recon.totalDebitsVnd,
        totalCreditsVnd: recon.totalCreditsVnd,
        unbalancedJournalIds,
      },
      checkedAt,
    };
  }

  private checkPspReconciliationDrift(asOf: Date, checkedAt: string): InvariantCheckResult {
    const recon = this.ledgerService.getReconciliationReport();
    const maxHoldDays = this.systemConfigService.getInteger('preauth.max_hold_days');
    const maxHoldMs = maxHoldDays * 24 * 3600 * 1000;
    const nowMs = asOf.getTime();

    const activePreauthStatuses = new Set(['HOSTED_PENDING', 'AUTHORIZED_HOLD', 'EXPIRY_WARNING']);
    const expiredOrOverLimitPreauthIds: string[] = [];
    for (const session of this.paymentGuaranteeService.listPreauthSessions()) {
      if (!activePreauthStatuses.has(session.status)) {
        continue;
      }
      const createdMs = new Date(session.createdAt).getTime();
      const expiresMs = new Date(session.expiresAt).getTime();
      const configuredDurationMs = expiresMs - createdMs;
      if (configuredDurationMs > maxHoldMs || nowMs > expiresMs || session.maxHoldDays > maxHoldDays) {
        expiredOrOverLimitPreauthIds.push(session.preauthId);
      }
    }

    const hasPspVariance = recon.varianceVnd !== 0;
    const healthy = !hasPspVariance && expiredOrOverLimitPreauthIds.length === 0;

    return {
      code: 'PSP_RECONCILIATION_DRIFT',
      healthy,
      severity: healthy ? 'OK' : 'CRITICAL',
      summary: healthy
        ? 'T+1 PSP clearing ledger matches statement and all active pre-auth holds are within 7-day ceiling.'
        : `PSP reconciliation drift detected (varianceVnd=${recon.varianceVnd}, overLimitPreauths=${expiredOrOverLimitPreauthIds.length}).`,
      details: {
        varianceVnd: recon.varianceVnd,
        pspStatementTotalVnd: recon.pspStatementTotalVnd,
        maxPreauthHoldDays: maxHoldDays,
        expiredOrOverLimitPreauthIds,
      },
      checkedAt,
    };
  }

  private checkTaxEngineDrift(checkedAt: string): InvariantCheckResult {
    const taxRecords = this.taxEngineService.listRecords();
    const taxReport = this.taxEngineService.getTaxReport();
    const mismatchedTaxRecordIds: string[] = [];

    for (const rec of taxRecords) {
      const expectedTotal = Math.round(rec.ownerGrossVnd * (rec.vatRate + rec.pitRate));
      if (
        rec.vatAmountVnd + rec.pitAmountVnd !== rec.totalTaxVnd ||
        Math.abs(rec.totalTaxVnd - expectedTotal) > 1
      ) {
        mismatchedTaxRecordIds.push(rec.id);
      }
    }

    const ledgerPitVnd = this.ledgerService.getLiabilityBalanceVnd(
      LedgerAccountCode.TAX_PAYABLE_PIT_TNCN,
    );
    const ledgerVatVnd = this.ledgerService.getLiabilityBalanceVnd(
      LedgerAccountCode.TAX_PAYABLE_VAT_GTGT,
    );

    const b2bBookings = this.b2bCorporateService.listAllB2bBookings();
    const b2bBookingVatTotalVnd = b2bBookings.reduce((sum, b) => sum + b.vatAmountVnd, 0);
    const pitDriftVnd = ledgerPitVnd - taxReport.totalPitWithheldVnd;
    const vatDriftVnd = ledgerVatVnd - (taxReport.totalVatWithheldVnd + b2bBookingVatTotalVnd);

    const invoices = this.vatInvoiceOrchestratorService.listAllInvoices();
    const mismatchedVatInvoiceIds: string[] = [];
    for (const inv of invoices) {
      const expectedVat = Math.round(inv.subtotalVnd * inv.vatRate);
      let bookingMatches = true;
      try {
        const b2bBooking = this.b2bCorporateService.getB2bBookingById(inv.b2bBookingId);
        bookingMatches =
          b2bBooking.subtotalVnd === inv.subtotalVnd &&
          b2bBooking.vatAmountVnd === inv.vatAmountVnd &&
          b2bBooking.totalAmountVnd === inv.totalVnd;
      } catch {
        bookingMatches = false;
      }
      if (
        inv.subtotalVnd + inv.vatAmountVnd !== inv.totalVnd ||
        Math.abs(inv.vatAmountVnd - expectedVat) > 1 ||
        !bookingMatches
      ) {
        mismatchedVatInvoiceIds.push(inv.invoiceId);
      }
    }

    const healthy =
      mismatchedTaxRecordIds.length === 0 &&
      pitDriftVnd === 0 &&
      vatDriftVnd === 0 &&
      mismatchedVatInvoiceIds.length === 0;

    return {
      code: 'TAX_ENGINE_DRIFT',
      healthy,
      severity: healthy ? 'OK' : 'CRITICAL',
      summary: healthy
        ? 'ND 117/2025 withholding tax and B2B VAT e-Invoices reconciled with ledger.'
        : `Tax engine drift detected (pitDriftVnd=${pitDriftVnd}, vatDriftVnd=${vatDriftVnd}, badTaxRecords=${mismatchedTaxRecordIds.length}, badVatInvoices=${mismatchedVatInvoiceIds.length}).`,
      details: {
        pitDriftVnd,
        vatDriftVnd,
        mismatchedTaxRecordIds,
        mismatchedVatInvoiceIds,
        inspectedTaxRecords: taxRecords.length,
        inspectedVatInvoices: invoices.length,
      },
      checkedAt,
    };
  }

  private checkIotKeylessSlaBreach(asOf: Date, checkedAt: string): InvariantCheckResult {
    const telemetry = this.keylessFallbackService.getTelemetrySummary();
    const techSlaMinutes = this.systemConfigService.getInteger(
      'iot.tier2_fallback_l3_tech_sla_minutes',
    );
    const nowMs = asOf.getTime();
    const breachedTicketIds: string[] = [];

    for (const ticket of this.keylessFallbackService.listTechTickets()) {
      if (ticket.resolvedAt) {
        continue;
      }
      const createdMs = new Date(ticket.createdAt).getTime();
      const deadlineMs = new Date(ticket.slaDeadlineAt).getTime();
      if (nowMs - createdMs > techSlaMinutes * 60 * 1000 || nowMs > deadlineMs) {
        breachedTicketIds.push(ticket.ticketId);
      }
    }

    const unlockRateBreached = telemetry.slaBreached;
    const healthy = !unlockRateBreached && breachedTicketIds.length === 0;

    return {
      code: 'IOT_KEYLESS_SLA_BREACH',
      healthy,
      severity: healthy ? 'OK' : 'CRITICAL',
      summary: healthy
        ? `Tier-2 Keyless unlock SLA healthy (${(telemetry.unlockSuccessRate * 100).toFixed(2)}% >= ${(telemetry.slaTargetRate * 100).toFixed(1)}%) and remote tech SLA within ${techSlaMinutes}m.`
        : `Tier-2 Keyless SLA breached (unlockRate=${(telemetry.unlockSuccessRate * 100).toFixed(2)}%, target=${(telemetry.slaTargetRate * 100).toFixed(1)}%, overdueTechTickets=${breachedTicketIds.length}).`,
      details: {
        unlockSuccessRate: telemetry.unlockSuccessRate,
        slaTargetRate: telemetry.slaTargetRate,
        totalAttempts: telemetry.totalAttempts,
        techSlaMinutes,
        breachedTicketIds,
      },
      checkedAt,
    };
  }

  private checkSocL4SlaBreach(asOf: Date, checkedAt: string): InvariantCheckResult {
    const l4SlaMinutes = this.systemConfigService.getInteger('soc.l4_response_sla_minutes');
    const nowMs = asOf.getTime();
    const breachedIncidentIds: string[] = [];

    for (const incident of this.dualGpsCorrelationEngine.listIncidents()) {
      if (incident.level !== 'L4') {
        continue;
      }
      const createdMs = new Date(incident.createdAt).getTime();
      const deadlineMs = new Date(incident.slaDeadlineAt).getTime();
      const unackedTooLong =
        incident.status === 'OPEN' &&
        (nowMs - createdMs > l4SlaMinutes * 60 * 1000 || nowMs > deadlineMs);
      const ackedLate = incident.acknowledgedAt !== null && !incident.withinSla;

      if (unackedTooLong || ackedLate) {
        breachedIncidentIds.push(incident.ticketId);
      }
    }

    const healthy = breachedIncidentIds.length === 0;

    return {
      code: 'SOC_L4_SLA_BREACH',
      healthy,
      severity: healthy ? 'OK' : 'CRITICAL',
      summary: healthy
        ? `All Dual-GPS L4 SOC incidents acknowledged within ${l4SlaMinutes}-minute SLA.`
        : `Dual-GPS SOC L4 SLA breached for ${breachedIncidentIds.length} incident(s) exceeding ${l4SlaMinutes} min.`,
      details: {
        l4SlaMinutes,
        breachedIncidentIds,
        remoteEngineCutoffAllowed: false,
      },
      checkedAt,
    };
  }

  private checkFineSupportCircuitTrip(checkedAt: string): InvariantCheckResult {
    const metrics = this.fineSupportPilotService.getPilotMetrics();
    const warnThreshold = this.systemConfigService.getNumber(
      'fine_support.loss_ratio_warn_threshold',
    );
    const tripThreshold = this.systemConfigService.getNumber(
      'fine_support.loss_ratio_trip_threshold',
    );

    const exceededThreshold = metrics.lossRatio > tripThreshold;
    let flagEnabled = this.featureFlagsService.isEnabled('flag_v15_fine_support_pilot');
    let autoTrippedByVerifier = false;

    if (exceededThreshold && flagEnabled) {
      this.featureFlagsService.updateFineSupportCircuitBreaker(
        metrics.lossRatio,
        warnThreshold,
        tripThreshold,
      );
      flagEnabled = this.featureFlagsService.isEnabled('flag_v15_fine_support_pilot');
      autoTrippedByVerifier = true;
    }

    const healthy = !exceededThreshold;
    const circuitBreakerVerifiedOff = exceededThreshold ? !flagEnabled : true;
    const severity: InvariantSeverity = !exceededThreshold
      ? 'OK'
      : circuitBreakerVerifiedOff
        ? 'HIGH'
        : 'CRITICAL';

    return {
      code: 'FINE_SUPPORT_CIRCUIT_TRIP',
      healthy,
      severity,
      summary: healthy
        ? `Fine Support Pilot loss ratio healthy (${(metrics.lossRatio * 100).toFixed(1)}% <= ${(tripThreshold * 100).toFixed(0)}%).`
        : `Fine Support Pilot loss ratio (${(metrics.lossRatio * 100).toFixed(1)}%) exceeded ${(tripThreshold * 100).toFixed(0)}%; automatic circuit breaker verified OFF=${String(circuitBreakerVerifiedOff)}.`,
      details: {
        lossRatio: metrics.lossRatio,
        tripThreshold,
        flagEnabled,
        circuitBreakerTripped: !flagEnabled || metrics.circuitBreaker.tripped,
        circuitBreakerVerifiedOff,
        autoTrippedByVerifier,
        totalSupportPaidVnd: metrics.totalSupportPaidVnd,
        fundingPoolVnd: metrics.fundingPoolVnd,
      },
      checkedAt,
    };
  }
}
