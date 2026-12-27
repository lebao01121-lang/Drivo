import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import {
  AdminRole,
  CityCodeV2,
  KycLevel,
  LedgerAccountCode,
  VatEligibilityModel,
} from '../../common/domain.enums';
import { AuthService } from '../auth/auth.service';
import { EkycService } from '../ekyc/ekyc.service';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import { LedgerService } from '../ledger/ledger.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from '../vehicles/vehicles.service';

export type B2bMemberRole = 'COMPANY_ADMIN' | 'DEPT_APPROVER' | 'AUTHORIZED_EMPLOYEE';

export interface CostCenterRecord {
  costCenterId: string;
  code: string;
  name: string;
  monthlyBudgetVnd: number;
  spentVnd: number;
  approverUserId: string | null;
}

export interface CorporateAccountRecord {
  corporateId: string;
  companyName: string;
  taxCodeMst: string;
  gpkdNumber: string;
  legalRepresentative: string;
  frameworkContractRef: string;
  creditLimitVnd: number;
  guaranteeDepositVnd: number;
  currentPostpaidBalanceVnd: number;
  availableCreditVnd: number;
  billingCycle: 'MONTHLY' | 'QUARTERLY';
  costCenters: CostCenterRecord[];
}

export interface B2bEmployeeRecord {
  invitationId: string;
  corporateId: string;
  userId: string | null;
  email: string;
  fullName: string;
  role: B2bMemberRole;
  costCenterId: string;
  status: 'INVITED' | 'ACTIVE';
  personalEkycVerified: boolean;
  personalGplxVerified: boolean;
}

export interface B2bBookingRecord {
  b2bBookingId: string;
  corporateId: string;
  costCenterId: string;
  vehicleId: string;
  authorizedDriverUserId: string;
  serviceType: 'SELF_DRIVE' | 'YELLOW_PLATE_CHAUFFEUR';
  startAt: string;
  endAt: string;
  requireVatInvoice: boolean;
  vatEligibilityModel: VatEligibilityModel;
  subtotalVnd: number;
  vatAmountVnd: number;
  totalAmountVnd: number;
  approvalStatus: 'PENDING_DEPT_APPROVAL' | 'APPROVED' | 'REJECTED';
  ledgerJournalId: string | null;
  createdAt: string;
}

export interface B2bBillingStatementRecord {
  statementId: string;
  corporateId: string;
  periodLabel: string;
  totalDueVnd: number;
  paidVnd: number;
  status: 'ISSUED' | 'PAID_RECONCILED';
  settlementChannel: 'TGTT_BANK_TRANSFER';
  bookingIds: string[];
  ledgerJournalId: string | null;
  issuedAt: string;
}

@Injectable()
export class B2bCorporateService {
  private readonly accounts = new Map<string, CorporateAccountRecord>();
  private readonly employees = new Map<string, B2bEmployeeRecord>();
  private readonly bookings = new Map<string, B2bBookingRecord>();
  private readonly statements = new Map<string, B2bBillingStatementRecord>();

  constructor(
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly systemConfigService: SystemConfigService,
    private readonly vehiclesService: VehiclesService,
    private readonly authService: AuthService,
    private readonly ekycService: EkycService,
    private readonly ledgerService: LedgerService,
  ) {
    this.seedDemoCorporateAccount();
  }

  private seedDemoCorporateAccount(): void {
    const corp: CorporateAccountRecord = {
      corporateId: 'corp-demo-001',
      companyName: 'Công ty Cổ phần Công nghệ Drivo Enterprise Demo',
      taxCodeMst: '0316998877',
      gpkdNumber: 'GPKD-HCM-0316998877',
      legalRepresentative: 'Lê Minh Tuấn',
      frameworkContractRef: 'DRIVO-B2B-MSA-2026-001',
      creditLimitVnd: 100000000,
      guaranteeDepositVnd: 25000000,
      currentPostpaidBalanceVnd: 0,
      availableCreditVnd: 100000000,
      billingCycle: 'MONTHLY',
      costCenters: [
        {
          costCenterId: 'cc-eng-001',
          code: 'CC-ENG',
          name: 'Khối Kỹ thuật & Dự án',
          monthlyBudgetVnd: 60000000,
          spentVnd: 0,
          approverUserId: 'user-owner-001',
        },
        {
          costCenterId: 'cc-sales-001',
          code: 'CC-SALES',
          name: 'Khối Kinh doanh Doanh nghiệp',
          monthlyBudgetVnd: 40000000,
          spentVnd: 0,
          approverUserId: 'user-owner-001',
        },
      ],
    };
    this.accounts.set(corp.corporateId, corp);

    const emp: B2bEmployeeRecord = {
      invitationId: 'inv-b2b-seed-001',
      corporateId: corp.corporateId,
      userId: 'user-renter-001',
      email: 'driver.corp@enterprise.vn',
      fullName: 'Nguyen Minh Anh',
      role: 'AUTHORIZED_EMPLOYEE',
      costCenterId: 'cc-eng-001',
      status: 'ACTIVE',
      personalEkycVerified: true,
      personalGplxVerified: true,
    };
    this.employees.set(emp.invitationId, emp);
  }

  listAccounts(): CorporateAccountRecord[] {
    return Array.from(this.accounts.values());
  }

  getAccountById(corporateId: string): CorporateAccountRecord {
    const account = this.accounts.get(corporateId);
    if (!account) {
      throw new NotFoundException({
        code: 'CORPORATE_ACCOUNT_NOT_FOUND',
        message: `CorporateAccount ${corporateId} not found.`,
      });
    }
    account.availableCreditVnd = Math.max(0, account.creditLimitVnd - account.currentPostpaidBalanceVnd);
    return account;
  }

  createAccount(input: {
    companyName: string;
    taxCodeMst: string;
    gpkdNumber: string;
    legalRepresentative: string;
    frameworkContractRef: string;
    creditLimitVnd: number;
    guaranteeDepositVnd: number;
    billingCycle: 'MONTHLY' | 'QUARTERLY';
  }): CorporateAccountRecord {
    const minRatio = this.systemConfigService.getNumber('b2b.min_guarantee_coverage_ratio');
    const creditLimitVnd = Math.round(input.creditLimitVnd);
    const guaranteeDepositVnd = Math.round(input.guaranteeDepositVnd);
    if (creditLimitVnd > 0 && guaranteeDepositVnd < Math.round(creditLimitVnd * minRatio)) {
      throw new BadRequestException({
        code: 'B2B_GUARANTEE_COVERAGE_INSUFFICIENT',
        message: `Corporate guarantee deposit (${guaranteeDepositVnd} VND) must cover at least ${(minRatio * 100).toFixed(0)}% of creditLimitVnd (${creditLimitVnd} VND).`,
      });
    }

    const record: CorporateAccountRecord = {
      corporateId: `corp-${randomUUID().slice(0, 8)}`,
      companyName: input.companyName.trim(),
      taxCodeMst: input.taxCodeMst.trim(),
      gpkdNumber: input.gpkdNumber.trim(),
      legalRepresentative: input.legalRepresentative.trim(),
      frameworkContractRef: input.frameworkContractRef.trim(),
      creditLimitVnd,
      guaranteeDepositVnd,
      currentPostpaidBalanceVnd: 0,
      availableCreditVnd: creditLimitVnd,
      billingCycle: input.billingCycle,
      costCenters: [],
    };
    this.accounts.set(record.corporateId, record);
    return record;
  }

  createCostCenter(
    corporateId: string,
    input: { code: string; name: string; monthlyBudgetVnd: number; approverUserId?: string },
  ): CostCenterRecord {
    const account = this.getAccountById(corporateId);
    const cc: CostCenterRecord = {
      costCenterId: `cc-${randomUUID().slice(0, 8)}`,
      code: input.code.trim().toUpperCase(),
      name: input.name.trim(),
      monthlyBudgetVnd: Math.round(input.monthlyBudgetVnd),
      spentVnd: 0,
      approverUserId: input.approverUserId ?? null,
    };
    account.costCenters.push(cc);
    return cc;
  }

  listEmployees(corporateId: string): B2bEmployeeRecord[] {
    this.getAccountById(corporateId);
    return Array.from(this.employees.values()).filter((e) => e.corporateId === corporateId);
  }

  inviteEmployee(
    corporateId: string,
    input: { email: string; fullName: string; role: B2bMemberRole; costCenterId: string },
  ): B2bEmployeeRecord {
    const account = this.getAccountById(corporateId);
    const cc = account.costCenters.find((c) => c.costCenterId === input.costCenterId);
    if (!cc) {
      throw new BadRequestException({
        code: 'COST_CENTER_NOT_FOUND',
        message: `CostCenter ${input.costCenterId} does not belong to ${corporateId}.`,
      });
    }
    const rec: B2bEmployeeRecord = {
      invitationId: `inv-${randomUUID().slice(0, 8)}`,
      corporateId,
      userId: null,
      email: input.email.trim().toLowerCase(),
      fullName: input.fullName.trim(),
      role: input.role,
      costCenterId: cc.costCenterId,
      status: 'INVITED',
      personalEkycVerified: false,
      personalGplxVerified: false,
    };
    this.employees.set(rec.invitationId, rec);
    return rec;
  }

  acceptInvitation(invitationId: string, userId: string): B2bEmployeeRecord {
    const emp = this.employees.get(invitationId);
    if (!emp) {
      throw new NotFoundException({
        code: 'B2B_INVITATION_NOT_FOUND',
        message: `B2B invitation ${invitationId} not found.`,
      });
    }
    const user = this.authService.getUserById(userId);
    const license = this.ekycService.getLicenseByUserId(userId);
    emp.userId = user.id;
    emp.status = 'ACTIVE';
    emp.personalEkycVerified = user.kycLevel === KycLevel.NFC_VERIFIED;
    emp.personalGplxVerified = Boolean(license && license.status === 'VERIFIED');
    return emp;
  }

  listVatReadyVehicles(requireVatInvoice: boolean, cityCode?: CityCodeV2) {
    const allowedVatModels = new Set<VatEligibilityModel>([
      VatEligibilityModel.LEGAL_ENTITY_FLEET,
      VatEligibilityModel.HOUSEHOLD_BUSINESS_VAT,
      VatEligibilityModel.APPROVED_RESELLER_MODEL,
    ]);

    return this.vehiclesService
      .listAllVehicles()
      .filter((v) => (cityCode ? v.cityCode === cityCode : true))
      .filter((v) =>
        requireVatInvoice ? v.isB2bVatReady && allowedVatModels.has(v.vatEligibilityModel) : true,
      )
      .map((v) => ({
        vehicleId: v.id,
        title: v.title,
        cityCode: v.cityCode,
        dailyBaseRateVnd: v.dailyBaseRateVnd,
        isB2bVatReady: v.isB2bVatReady,
        vatEligibilityModel: v.vatEligibilityModel,
      }));
  }

  createB2bBooking(
    corporateId: string,
    input: {
      vehicleId: string;
      costCenterId: string;
      authorizedDriverUserId: string;
      serviceType: 'SELF_DRIVE' | 'YELLOW_PLATE_CHAUFFEUR';
      startAt: string;
      endAt: string;
      requireVatInvoice: boolean;
      vehicleQuantity?: number;
    },
  ): B2bBookingRecord {
    if (!this.featureFlagsService.isEnabled('flag_v20_b2b_portal')) {
      throw new ForbiddenException({
        code: 'B2B_PORTAL_FLAG_DISABLED',
        message: 'Feature flag flag_v20_b2b_portal is disabled.',
      });
    }

    const account = this.getAccountById(corporateId);
    const costCenter = account.costCenters.find((c) => c.costCenterId === input.costCenterId);
    if (!costCenter) {
      throw new BadRequestException({
        code: 'COST_CENTER_NOT_FOUND',
        message: `CostCenter ${input.costCenterId} not found in corporate account ${corporateId}.`,
      });
    }

    const vehicle = this.vehiclesService.getVehicleById(input.vehicleId);
    const allowedVatModels = new Set<VatEligibilityModel>([
      VatEligibilityModel.LEGAL_ENTITY_FLEET,
      VatEligibilityModel.HOUSEHOLD_BUSINESS_VAT,
      VatEligibilityModel.APPROVED_RESELLER_MODEL,
    ]);

    if (
      input.requireVatInvoice &&
      (!vehicle.isB2bVatReady || !allowedVatModels.has(vehicle.vatEligibilityModel))
    ) {
      throw new ForbiddenException({
        code: 'VEHICLE_NOT_B2B_VAT_READY',
        message: `Vehicle ${vehicle.id} (${vehicle.vatEligibilityModel}) is not eligible for VAT e-Invoice. Select a B2B-Ready vehicle (LEGAL_ENTITY_FLEET, HOUSEHOLD_BUSINESS_VAT, or APPROVED_RESELLER_MODEL).`,
      });
    }

    const days = Math.max(
      1,
      Math.ceil(
        (new Date(input.endAt).getTime() - new Date(input.startAt).getTime()) / (24 * 3600 * 1000),
      ),
    );
    const qty = Math.max(1, Math.round(input.vehicleQuantity ?? 1));
    const vatRate = this.systemConfigService.getNumber('b2b.vat_standard_rate');
    const subtotalVnd = Math.round(vehicle.dailyBaseRateVnd * days * qty);
    const vatAmountVnd = input.requireVatInvoice ? Math.round(subtotalVnd * vatRate) : 0;
    const totalAmountVnd = subtotalVnd + vatAmountVnd;

    // Postpaid Credit Limit Guard!
    if (account.currentPostpaidBalanceVnd + totalAmountVnd > account.creditLimitVnd) {
      throw new BadRequestException({
        code: 'B2B_CREDIT_LIMIT_EXCEEDED',
        message: `Order total (${totalAmountVnd} VND) exceeds remaining corporate credit headroom (${account.creditLimitVnd - account.currentPostpaidBalanceVnd} VND).`,
      });
    }

    const b2bBookingId = `b2b-${randomUUID().slice(0, 8)}`;

    // Post balanced Double-Entry Ledger entries for postpaid B2B receivable (licensed TGTT/Bank only)
    const ledgerEntries = [
      {
        accountCode: LedgerAccountCode.B2B_ACCOUNTS_RECEIVABLE,
        ownerId: corporateId,
        debitVnd: totalAmountVnd,
        creditVnd: 0,
        memo: `B2B postpaid receivable ${b2bBookingId} (${costCenter.code})`,
      },
      {
        accountCode: LedgerAccountCode.B2B_CORPORATE_REVENUE,
        ownerId: vehicle.ownerId,
        debitVnd: 0,
        creditVnd: subtotalVnd,
        memo: `B2B rental revenue ${b2bBookingId}`,
      },
    ];
    if (vatAmountVnd > 0) {
      ledgerEntries.push({
        accountCode: LedgerAccountCode.TAX_PAYABLE_VAT_GTGT,
        ownerId: corporateId,
        debitVnd: 0,
        creditVnd: vatAmountVnd,
        memo: `B2B VAT output liability ${b2bBookingId}`,
      });
    }

    const journal = this.ledgerService.postJournal({
      referenceType: 'B2B_POSTPAID_BOOKING',
      referenceId: b2bBookingId,
      idempotencyKey: `b2b_booking_${b2bBookingId}`,
      description: `B2B corporate booking ${b2bBookingId} for ${account.companyName}`,
      entries: ledgerEntries,
    });

    account.currentPostpaidBalanceVnd += totalAmountVnd;
    account.availableCreditVnd = Math.max(0, account.creditLimitVnd - account.currentPostpaidBalanceVnd);
    costCenter.spentVnd += totalAmountVnd;

    const record: B2bBookingRecord = {
      b2bBookingId,
      corporateId,
      costCenterId: costCenter.costCenterId,
      vehicleId: vehicle.id,
      authorizedDriverUserId: input.authorizedDriverUserId,
      serviceType: input.serviceType,
      startAt: input.startAt,
      endAt: input.endAt,
      requireVatInvoice: input.requireVatInvoice,
      vatEligibilityModel: vehicle.vatEligibilityModel,
      subtotalVnd,
      vatAmountVnd,
      totalAmountVnd,
      approvalStatus: 'PENDING_DEPT_APPROVAL',
      ledgerJournalId: journal.id,
      createdAt: new Date().toISOString(),
    };
    this.bookings.set(record.b2bBookingId, record);
    return record;
  }

  approveB2bBooking(b2bBookingId: string, decision: 'APPROVED' | 'REJECTED'): B2bBookingRecord {
    const booking = this.bookings.get(b2bBookingId);
    if (!booking) {
      throw new NotFoundException({
        code: 'B2B_BOOKING_NOT_FOUND',
        message: `B2B booking ${b2bBookingId} not found.`,
      });
    }
    if (booking.approvalStatus !== 'PENDING_DEPT_APPROVAL') {
      throw new BadRequestException({
        code: 'B2B_BOOKING_ALREADY_DECIDED',
        message: `B2B booking ${b2bBookingId} is already ${booking.approvalStatus}.`,
      });
    }

    booking.approvalStatus = decision;
    if (decision === 'REJECTED') {
      const account = this.getAccountById(booking.corporateId);
      account.currentPostpaidBalanceVnd = Math.max(
        0,
        account.currentPostpaidBalanceVnd - booking.totalAmountVnd,
      );
      account.availableCreditVnd = Math.max(
        0,
        account.creditLimitVnd - account.currentPostpaidBalanceVnd,
      );
      const cc = account.costCenters.find((c) => c.costCenterId === booking.costCenterId);
      if (cc) cc.spentVnd = Math.max(0, cc.spentVnd - booking.totalAmountVnd);
    }
    return booking;
  }

  getB2bBookingById(b2bBookingId: string): B2bBookingRecord {
    const booking = this.bookings.get(b2bBookingId);
    if (!booking) {
      throw new NotFoundException({
        code: 'B2B_BOOKING_NOT_FOUND',
        message: `B2B booking ${b2bBookingId} not found.`,
      });
    }
    return booking;
  }

  assertCorporateMemberAccess(
    corporateId: string,
    actorUserId?: string,
    adminRole?: string,
  ): void {
    if (!actorUserId && !adminRole) {
      return;
    }
    if (adminRole && Object.values(AdminRole).includes(adminRole as AdminRole)) {
      return;
    }
    const account = this.getAccountById(corporateId);
    const allowedUsers = new Set<string>();
    for (const cc of account.costCenters) {
      if (cc.approverUserId) {
        allowedUsers.add(cc.approverUserId);
      }
    }
    for (const emp of this.employees.values()) {
      if (emp.corporateId === corporateId && emp.userId && emp.status === 'ACTIVE') {
        allowedUsers.add(emp.userId);
      }
    }
    this.authService.assertResourceAccess(actorUserId, Array.from(allowedUsers), adminRole);
  }

  listAllB2bBookings(): B2bBookingRecord[] {
    return Array.from(this.bookings.values());
  }

  listB2bBookings(corporateId: string): B2bBookingRecord[] {
    this.getAccountById(corporateId);
    return Array.from(this.bookings.values()).filter((b) => b.corporateId === corporateId);
  }

  generateStatement(corporateId: string, periodLabel: string): B2bBillingStatementRecord {
    this.getAccountById(corporateId);
    const approvedBookings = this.listB2bBookings(corporateId).filter(
      (b) => b.approvalStatus === 'APPROVED',
    );
    const totalDueVnd = approvedBookings.reduce((sum, b) => sum + b.totalAmountVnd, 0);
    const stmt: B2bBillingStatementRecord = {
      statementId: `stmt-${randomUUID().slice(0, 8)}`,
      corporateId,
      periodLabel,
      totalDueVnd,
      paidVnd: 0,
      status: 'ISSUED',
      settlementChannel: 'TGTT_BANK_TRANSFER',
      bookingIds: approvedBookings.map((b) => b.b2bBookingId),
      ledgerJournalId: null,
      issuedAt: new Date().toISOString(),
    };
    this.statements.set(stmt.statementId, stmt);
    return stmt;
  }

  listStatements(corporateId: string): B2bBillingStatementRecord[] {
    this.getAccountById(corporateId);
    return Array.from(this.statements.values()).filter((s) => s.corporateId === corporateId);
  }

  reconcileStatementPayment(
    statementId: string,
    input: { bankTransferRef: string; paidAmountVnd: number },
  ): B2bBillingStatementRecord {
    const stmt = this.statements.get(statementId);
    if (!stmt) {
      throw new NotFoundException({
        code: 'B2B_STATEMENT_NOT_FOUND',
        message: `B2B statement ${statementId} not found.`,
      });
    }
    const paidAmountVnd = Math.round(input.paidAmountVnd);
    if (paidAmountVnd <= 0) {
      throw new BadRequestException({
        code: 'INVALID_RECONCILE_AMOUNT',
        message: 'paidAmountVnd must be positive integer VND.',
      });
    }

    const journal = this.ledgerService.postJournal({
      referenceType: 'B2B_STATEMENT_BANK_RECONCILIATION',
      referenceId: stmt.statementId,
      idempotencyKey: `b2b_stmt_pay_${stmt.statementId}_${input.bankTransferRef}`,
      description: `Corporate TGTT/Bank transfer ${input.bankTransferRef} for statement ${stmt.periodLabel}`,
      entries: [
        {
          accountCode: LedgerAccountCode.PSP_CLEARING_ACCOUNT,
          debitVnd: paidAmountVnd,
          creditVnd: 0,
          memo: `Bank/TGTT settlement ${input.bankTransferRef}`,
        },
        {
          accountCode: LedgerAccountCode.B2B_ACCOUNTS_RECEIVABLE,
          ownerId: stmt.corporateId,
          debitVnd: 0,
          creditVnd: paidAmountVnd,
          memo: `Clear B2B receivable for statement ${stmt.statementId}`,
        },
      ],
    });

    stmt.paidVnd += paidAmountVnd;
    stmt.ledgerJournalId = journal.id;
    if (stmt.paidVnd >= stmt.totalDueVnd) {
      stmt.status = 'PAID_RECONCILED';
    }

    const account = this.getAccountById(stmt.corporateId);
    account.currentPostpaidBalanceVnd = Math.max(0, account.currentPostpaidBalanceVnd - paidAmountVnd);
    account.availableCreditVnd = Math.max(0, account.creditLimitVnd - account.currentPostpaidBalanceVnd);

    return stmt;
  }
}
