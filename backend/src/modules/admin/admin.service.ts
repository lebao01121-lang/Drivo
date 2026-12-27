import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  Optional,
  UnauthorizedException,
} from '@nestjs/common';
import { createHmac, randomInt, randomUUID } from 'node:crypto';
import {
  AdminRole,
  CityCodeV2,
  KycLevel,
  LicenseClass,
  OwnerStatus,
  PiiAccessReasonCode,
  SensitivePiiFieldType,
  UserRole,
} from '../../common/domain.enums';
import {
  maskBankAccount,
  maskCccd,
  maskFullName,
  maskIdentifier,
  maskPhoneNumber,
} from '../../common/pii-masker.util';
import { AuthService } from '../auth/auth.service';
import { BookingsService } from '../bookings/bookings.service';
import { ContractInsuranceService } from '../bookings/contract-insurance.service';
import { EkycService } from '../ekyc/ekyc.service';
import { LedgerService } from '../ledger/ledger.service';
import { TaxEngineService } from '../ledger/tax-engine.service';
import { MediaService } from '../media/media.service';
import { KmsFieldEncryptionService } from '../security/kms-field-encryption.service';
import {
  PiiAccessAuditRecord,
  PiiAccessAuditService,
  PiiAccessEntityType,
  PiiAccessFieldName,
} from '../security/pii-access-audit.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { PassportIcaoService } from '../v20-global/passport-icao.service';
import { VehiclesService } from '../vehicles/vehicles.service';

export type PiiRevealAuditRecord = PiiAccessAuditRecord;

export interface BlacklistEntryRecord {
  id: string;
  entityType: 'USER' | 'BANK_ACCOUNT' | 'DEVICE_FINGERPRINT' | 'PHONE';
  maskedValue: string;
  rawValueHash: string;
  reason: string;
  createdAt: string;
}

export interface AdminAuthChallengeResponse {
  challengeId: string;
  email: string;
  operatorId: string;
  operatorName: string;
  role: AdminRole;
  maskedDelivery: string;
  expiresInSeconds: number;
  devOtpPreview?: string;
}

export interface AdminAuthSessionResponse {
  sessionToken: string;
  expiresAt: string;
  operatorId: string;
  operatorName: string;
  email: string;
  role: AdminRole;
  auditId: string;
}

export interface AdminLogoutResponse {
  loggedOut: boolean;
  auditId: string;
  loggedAt: string;
}

export type AdminUserRoleType = 'RENTER' | 'OWNER' | 'DUAL_ROLE';
export type AdminUserAccountStatus = 'ACTIVE' | 'LOCKED' | 'UNDER_REVIEW';
export type AdminUserStatusAction = 'LOCK' | 'UNLOCK' | 'FLAG_REVIEW';

export interface AdminUserRecord {
  userId: string;
  maskedFullName: string;
  maskedPhone: string;
  maskedIdNumber: string;
  maskedBankAccount: string | null;
  maskedTaxCode: string | null;
  role: AdminUserRoleType;
  cityCode: CityCodeV2;
  status: AdminUserAccountStatus;
  ekycStatus: 'VERIFIED_NFC' | 'PENDING_REVIEW' | 'FALLBACK_IN_PERSON' | 'UNVERIFIED';
  vneidVerified: boolean;
  trustTier: 'S' | 'A' | 'B' | 'C';
  trustScore: number;
  completedTrips: number;
  activeVehiclesCount: number;
  disputeCount: number;
  riskFlags: string[];
  lastStatusReason: string | null;
  createdAt: string;
  lastActiveAt: string;
}

export interface AdminFleetOrgRecord {
  orgId: string;
  orgName: string;
  maskedTaxCode: string;
  cityCode: CityCodeV2;
  legalRepresentativeMasked: string;
  maskedContactPhone: string;
  vneidEntityVerified: boolean;
  branchCount: number;
  vehicleCount: number;
  staffCount: number;
  vatReady: boolean;
  calendarHealthAvg: number;
  status: 'ACTIVE' | 'UNDER_REVIEW' | 'SUSPENDED';
  createdAt: string;
}

export interface AdminStaffRecord {
  operatorId: string;
  operatorName: string;
  email: string;
  role: AdminRole;
  department: string;
  twoFactorEnabled: boolean;
  status: 'ACTIVE' | 'LOCKED';
  lastLoginAt: string;
  piiReveals30d: number;
}

export interface AdminUsersDirectoryPayload {
  summary: {
    totalUsers: number;
    activeRenters: number;
    verifiedOwners: number;
    lockedAccounts: number;
    fleetOrganizations: number;
    adminOperators: number;
  };
  users: AdminUserRecord[];
  fleetOrgs: AdminFleetOrgRecord[];
  staffMembers: AdminStaffRecord[];
}

export type AdminPromotionDiscountType = 'FIXED_VND' | 'PERCENT';
export type AdminPromotionStatus = 'ACTIVE' | 'PAUSED' | 'EXHAUSTED' | 'EXPIRED';
export type AdminPromotionChannel =
  | 'VOUCHER'
  | 'REFERRAL_TWO_WAY'
  | 'FIRST_TRIP'
  | 'CITY_EXPANSION';

export interface AdminPromotionCampaign {
  code: string;
  title: string;
  channel: AdminPromotionChannel;
  discountType: AdminPromotionDiscountType;
  discountValue: number;
  maxDiscountVnd: number;
  minRentalDays: number;
  minOrderValueVnd: number;
  applicableCities: CityCodeV2[];
  budgetCapVnd: number;
  redeemedVnd: number;
  redemptionCount: number;
  maxRedemptions: number;
  cm2GuardEnforced: boolean;
  antiFraudGraphEnabled: boolean;
  blockedFraudAttempts: number;
  status: AdminPromotionStatus;
  validFrom: string;
  validUntil: string;
  updatedAt: string;
  lastToggleReason: string | null;
}

export interface AdminPromotionsPayload {
  cm2Guardrail: {
    currentPromoSpendRatioPct: number;
    maxPromoSpendRatioPct: number;
    activeCampaigns: number;
    totalRedeemedVnd: number;
    totalBudgetCapVnd: number;
    referralClawbackCount: number;
    status: 'HEALTHY' | 'WARNING' | 'BREACHED';
  };
  campaigns: AdminPromotionCampaign[];
}

export interface CreateAdminPromotionInput {
  code: string;
  title: string;
  channel?: AdminPromotionChannel;
  discountType?: AdminPromotionDiscountType;
  discountValue: number;
  maxDiscountVnd: number;
  minRentalDays: number;
  minOrderValueVnd?: number;
  applicableCities?: CityCodeV2[];
  budgetCapVnd: number;
  maxRedemptions: number;
  validFrom?: string;
  validUntil?: string;
}

export type TransportPartnerDecision = 'APPROVED' | 'REJECTED' | 'SUSPENDED';
export type TransportPartnerStatus = 'PENDING_REVIEW' | 'APPROVED' | 'REJECTED' | 'SUSPENDED';

export interface AdminB2bAccountRecord {
  accountId: string;
  companyName: string;
  maskedTaxCode: string;
  cityCode: CityCodeV2;
  legalRepresentativeMasked: string;
  frameworkContractCode: string;
  billingCycle: 'MONTHLY' | 'QUARTERLY';
  creditLimitVnd: number;
  postpaidUsedVnd: number;
  guaranteeDepositVnd: number;
  activeDriversCount: number;
  vatInvoicesIssuedMtd: number;
  reconciliationStatus: 'CURRENT' | 'DUE_SOON' | 'OVERDUE';
  status: 'ACTIVE' | 'SUSPENDED';
  updatedAt: string;
}

export interface AdminTransportPartnerRecord {
  partnerId: string;
  enterpriseName: string;
  maskedTaxCode: string;
  cityCode: CityCodeV2;
  transportLicenseNo: string;
  transportLicenseExpiresAt: string;
  yellowPlateCount: number;
  contractBadgeValidCount: number;
  qualifiedDriversCount: number;
  vatSupplierType: 'LEGAL_ENTITY_FLEET' | 'HOUSEHOLD_BUSINESS_VAT' | 'APPROVED_RESELLER_MODEL';
  passengerInsuranceValid: boolean;
  driverHoursRuleCompliant: boolean;
  nd158Compliant: boolean;
  status: TransportPartnerStatus;
  reviewNote: string | null;
  updatedAt: string;
}

export interface AdminRfqRequestRecord {
  rfqId: string;
  title: string;
  eventType:
    | 'WEDDING_CONVOY'
    | 'CORPORATE_SUMMIT'
    | 'MULTI_STOP_ROADSHOW'
    | 'AIRPORT_VIP_DELEGATION';
  cityCode: CityCodeV2;
  requesterCompany: string;
  eventDate: string;
  vehicleCount: number;
  passengerCount: number;
  bidsCount: number;
  lowestBidVnd: number | null;
  requireVatInvoice: boolean;
  charterMode: 'WHOLE_VEHICLE_CHARTER_ONLY';
  status: 'BIDDING_OPEN' | 'AWARDED_TGTT' | 'EXPIRED';
  createdAt: string;
}

export interface AdminB2bTransportPayload {
  summary: {
    activeCorporateAccounts: number;
    vatReadyVehicles: number;
    approvedYellowPlatePartners: number;
    pendingTransportReviews: number;
    openRfqCount: number;
    emptyLegMode: 'WHOLE_VEHICLE_CHARTER_ONLY';
  };
  corporateAccounts: AdminB2bAccountRecord[];
  transportPartners: AdminTransportPartnerRecord[];
  rfqRequests: AdminRfqRequestRecord[];
}

interface AdminOperatorProfile {
  operatorId: string;
  operatorName: string;
  email: string;
  role: AdminRole;
  department: string;
  maskedDelivery: string;
  status: 'ACTIVE' | 'LOCKED';
  lastLoginAt: string;
  basePiiReveals30d: number;
}

interface AdminAuthChallengeRecord {
  challengeId: string;
  email: string;
  operatorId: string;
  operatorName: string;
  role: AdminRole;
  otpCode: string;
  expiresAtMs: number;
}

interface AdminSessionRecord {
  sessionToken: string;
  operatorId: string;
  operatorName: string;
  email: string;
  role: AdminRole;
  expiresAtMs: number;
  revoked: boolean;
}

interface AdminPortalAuditEntry {
  auditId: string;
  action: string;
  operatorId: string;
  operatorRole: AdminRole;
  targetId: string;
  reason: string;
  loggedAt: string;
}

interface DirectoryUserOverlay {
  userId: string;
  rawFullName: string;
  rawPhone: string;
  rawIdNumber: string;
  rawBankAccount: string | null;
  rawTaxCode: string | null;
  role: AdminUserRoleType;
  cityCode: CityCodeV2;
  status: AdminUserAccountStatus;
  ekycStatus: 'VERIFIED_NFC' | 'PENDING_REVIEW' | 'FALLBACK_IN_PERSON' | 'UNVERIFIED';
  vneidVerified: boolean;
  trustTier: 'S' | 'A' | 'B' | 'C';
  trustScore: number;
  completedTrips: number;
  activeVehiclesCount: number;
  disputeCount: number;
  riskFlags: string[];
  lastStatusReason: string | null;
  createdAt: string;
  lastActiveAt: string;
}

interface B2bAccountRawSecrets {
  taxCode: string;
  legalRepresentative: string;
  contactPhone: string;
}

@Injectable()
export class AdminService {
  private readonly blacklist: BlacklistEntryRecord[] = [];
  private readonly piiAccessAuditService: PiiAccessAuditService;
  private readonly kmsEncryption: KmsFieldEncryptionService;
  private readonly piiRevealCountByReason = new Map<PiiAccessReasonCode, number>();

  private readonly operatorProfiles = new Map<string, AdminOperatorProfile>();
  private readonly adminAuthChallenges = new Map<string, AdminAuthChallengeRecord>();
  private readonly adminSessions = new Map<string, AdminSessionRecord>();
  private readonly adminPortalAuditLogs: Readonly<AdminPortalAuditEntry>[] = [];

  private readonly directoryUserOverlays = new Map<string, DirectoryUserOverlay>();
  private readonly fleetOrgs: AdminFleetOrgRecord[] = [];
  private readonly promotions = new Map<string, AdminPromotionCampaign>();
  private readonly b2bAccounts = new Map<string, AdminB2bAccountRecord>();
  private readonly b2bAccountSecrets = new Map<string, B2bAccountRawSecrets>();
  private readonly transportPartners = new Map<string, AdminTransportPartnerRecord>();
  private readonly rfqRequests: AdminRfqRequestRecord[] = [];
  private referralClawbackBaselineCount = 3;

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly authService: AuthService,
    private readonly ekycService: EkycService,
    private readonly vehiclesService: VehiclesService,
    private readonly ledgerService: LedgerService,
    private readonly taxEngineService: TaxEngineService,
    private readonly bookingsService: BookingsService,
    private readonly contractInsuranceService: ContractInsuranceService,
    private readonly mediaService: MediaService,
    @Optional() piiAccessAuditService?: PiiAccessAuditService,
    @Optional() kmsEncryption?: KmsFieldEncryptionService,
    @Optional() private readonly passportIcaoService?: PassportIcaoService,
  ) {
    this.piiAccessAuditService = piiAccessAuditService ?? new PiiAccessAuditService();
    this.kmsEncryption = kmsEncryption ?? new KmsFieldEncryptionService();
    this.seedAdminPortalData();
  }

  private seedAdminPortalData(): void {
    const now = new Date().toISOString();

    const operators: AdminOperatorProfile[] = [
      {
        operatorId: 'super-admin-001',
        operatorName: 'Nguyễn Hoàng Nam',
        email: 'superadmin@drivo.vn',
        role: AdminRole.SUPER_ADMIN,
        department: 'Điều hành Nền tảng & An ninh',
        maskedDelivery: '090***001 · Authenticator 2FA',
        status: 'ACTIVE',
        lastLoginAt: '2026-12-13T08:30:00.000Z',
        basePiiReveals30d: 4,
      },
      {
        operatorId: 'ops-review-014',
        operatorName: 'Trần Minh Quân',
        email: 'ops@drivo.vn',
        role: AdminRole.OPS_REVIEWER,
        department: 'Hậu kiểm eKYC, Xe & Trust',
        maskedDelivery: '090***014 · Authenticator 2FA',
        status: 'ACTIVE',
        lastLoginAt: '2026-12-13T09:10:00.000Z',
        basePiiReveals30d: 11,
      },
      {
        operatorId: 'fin-ops-007',
        operatorName: 'Lê Thị Hồng Nhung',
        email: 'finance@drivo.vn',
        role: AdminRole.FINANCE_OPS,
        department: 'Kế toán, Thuế NĐ 117 & Unit Econ',
        maskedDelivery: '090***007 · Authenticator 2FA',
        status: 'ACTIVE',
        lastLoginAt: '2026-12-13T08:45:00.000Z',
        basePiiReveals30d: 6,
      },
      {
        operatorId: 'disp-lead-003',
        operatorName: 'Phạm Quốc Bảo',
        email: 'dispute@drivo.vn',
        role: AdminRole.DISPUTE_LEAD,
        department: 'Tranh chấp, GPS & SOC 24/7',
        maskedDelivery: '090***003 · Authenticator 2FA',
        status: 'ACTIVE',
        lastLoginAt: '2026-12-13T09:20:00.000Z',
        basePiiReveals30d: 9,
      },
    ];
    for (const op of operators) {
      this.operatorProfiles.set(op.email, op);
    }

    const seededUsers: DirectoryUserOverlay[] = [
      {
        userId: 'user-renter-001',
        rawFullName: 'Nguyen Van Minh',
        rawPhone: '+84901234567',
        rawIdNumber: '079094008912',
        rawBankAccount: null,
        rawTaxCode: null,
        role: 'RENTER',
        cityCode: 'SGN',
        status: 'ACTIVE',
        ekycStatus: 'VERIFIED_NFC',
        vneidVerified: false,
        trustTier: 'A',
        trustScore: 780,
        completedTrips: 9,
        activeVehiclesCount: 0,
        disputeCount: 0,
        riskFlags: [],
        lastStatusReason: null,
        createdAt: '2026-02-14T08:00:00.000Z',
        lastActiveAt: now,
      },
      {
        userId: 'user-driver-002',
        rawFullName: 'Le Thi Hoa',
        rawPhone: '+84902223344',
        rawIdNumber: '079092004455',
        rawBankAccount: null,
        rawTaxCode: null,
        role: 'RENTER',
        cityCode: 'SGN',
        status: 'ACTIVE',
        ekycStatus: 'VERIFIED_NFC',
        vneidVerified: false,
        trustTier: 'B',
        trustScore: 645,
        completedTrips: 4,
        activeVehiclesCount: 0,
        disputeCount: 0,
        riskFlags: [],
        lastStatusReason: null,
        createdAt: '2026-03-10T09:30:00.000Z',
        lastActiveAt: now,
      },
      {
        userId: 'user-owner-001',
        rawFullName: 'Tran Quoc Bao',
        rawPhone: '+84908889999',
        rawIdNumber: '079088001234',
        rawBankAccount: '0071001234567',
        rawTaxCode: '079088001234',
        role: 'DUAL_ROLE',
        cityCode: 'SGN',
        status: 'ACTIVE',
        ekycStatus: 'VERIFIED_NFC',
        vneidVerified: true,
        trustTier: 'S',
        trustScore: 910,
        completedTrips: 26,
        activeVehiclesCount: 4,
        disputeCount: 0,
        riskFlags: [],
        lastStatusReason: null,
        createdAt: '2025-11-20T07:15:00.000Z',
        lastActiveAt: now,
      },
      {
        userId: 'user-staff-001',
        rawFullName: 'Pham Gia Huy',
        rawPhone: '+84907776655',
        rawIdNumber: '079096003318',
        rawBankAccount: null,
        rawTaxCode: null,
        role: 'RENTER',
        cityCode: 'HAN',
        status: 'ACTIVE',
        ekycStatus: 'VERIFIED_NFC',
        vneidVerified: false,
        trustTier: 'A',
        trustScore: 740,
        completedTrips: 6,
        activeVehiclesCount: 0,
        disputeCount: 0,
        riskFlags: [],
        lastStatusReason: null,
        createdAt: '2026-04-02T11:00:00.000Z',
        lastActiveAt: now,
      },
      {
        userId: 'user-owner-han-002',
        rawFullName: 'Đỗ Hoàng Khánh',
        rawPhone: '+84913445566',
        rawIdNumber: '001087006621',
        rawBankAccount: '1903667788990',
        rawTaxCode: '0108700662',
        role: 'OWNER',
        cityCode: 'HAN',
        status: 'ACTIVE',
        ekycStatus: 'VERIFIED_NFC',
        vneidVerified: true,
        trustTier: 'S',
        trustScore: 885,
        completedTrips: 18,
        activeVehiclesCount: 3,
        disputeCount: 0,
        riskFlags: [],
        lastStatusReason: null,
        createdAt: '2026-01-12T06:45:00.000Z',
        lastActiveAt: now,
      },
      {
        userId: 'user-renter-dad-003',
        rawFullName: 'Võ Thanh Tùng',
        rawPhone: '+84935887711',
        rawIdNumber: '048091007732',
        rawBankAccount: null,
        rawTaxCode: null,
        role: 'RENTER',
        cityCode: 'DAD',
        status: 'UNDER_REVIEW',
        ekycStatus: 'FALLBACK_IN_PERSON',
        vneidVerified: false,
        trustTier: 'C',
        trustScore: 510,
        completedTrips: 1,
        activeVehiclesCount: 0,
        disputeCount: 1,
        riskFlags: ['NON_NFC_VALUE_CAP_APPLIED', 'LATE_RETURN_WARNING'],
        lastStatusReason: 'Hậu kiểm định danh trực tiếp cho hồ sơ chưa đọc chip NFC',
        createdAt: '2026-08-19T14:20:00.000Z',
        lastActiveAt: now,
      },
      {
        userId: 'user-renter-lock-004',
        rawFullName: 'Ngô Đức Thịnh',
        rawPhone: '+84988112299',
        rawIdNumber: '079093009911',
        rawBankAccount: null,
        rawTaxCode: null,
        role: 'RENTER',
        cityCode: 'SGN',
        status: 'LOCKED',
        ekycStatus: 'VERIFIED_NFC',
        vneidVerified: false,
        trustTier: 'C',
        trustScore: 320,
        completedTrips: 2,
        activeVehiclesCount: 0,
        disputeCount: 2,
        riskFlags: ['SOP_OVERDUE_LOCK', 'REPEATED_OFF_PLATFORM_ATTEMPT'],
        lastStatusReason: 'Tạm khóa tài khoản theo quy trình SOP quá hạn trả xe > 6 giờ',
        createdAt: '2026-05-05T10:00:00.000Z',
        lastActiveAt: '2026-12-01T18:00:00.000Z',
      },
    ];
    for (const overlay of seededUsers) {
      this.directoryUserOverlays.set(overlay.userId, overlay);
    }

    const seededFleetOrgs: Array<{
      record: AdminFleetOrgRecord;
      secrets: B2bAccountRawSecrets;
    }> = [
      {
        record: {
          orgId: 'org-fleet-001',
          orgName: 'Bãi xe Minh Anh TP.HCM',
          maskedTaxCode: maskIdentifier('0316554433', 3, 3),
          cityCode: 'SGN',
          legalRepresentativeMasked: maskFullName('Trần Quốc Bảo'),
          maskedContactPhone: maskPhoneNumber('+84908889999'),
          vneidEntityVerified: true,
          branchCount: 2,
          vehicleCount: 14,
          staffCount: 6,
          vatReady: true,
          calendarHealthAvg: 94,
          status: 'ACTIVE',
          createdAt: '2025-12-01T08:00:00.000Z',
        },
        secrets: {
          taxCode: '0316554433',
          legalRepresentative: 'Trần Quốc Bảo',
          contactPhone: '+84908889999',
        },
      },
      {
        record: {
          orgId: 'org-fleet-002',
          orgName: 'Công ty TNHH Đội xe Hồng Hà Auto',
          maskedTaxCode: maskIdentifier('0109223344', 3, 3),
          cityCode: 'HAN',
          legalRepresentativeMasked: maskFullName('Đỗ Hoàng Khánh'),
          maskedContactPhone: maskPhoneNumber('+84913445566'),
          vneidEntityVerified: true,
          branchCount: 2,
          vehicleCount: 11,
          staffCount: 5,
          vatReady: true,
          calendarHealthAvg: 91,
          status: 'ACTIVE',
          createdAt: '2026-01-20T09:00:00.000Z',
        },
        secrets: {
          taxCode: '0109223344',
          legalRepresentative: 'Đỗ Hoàng Khánh',
          contactPhone: '+84913445566',
        },
      },
      {
        record: {
          orgId: 'org-fleet-003',
          orgName: 'HTX Dịch vụ Ô tô Tự lái Sông Hàn',
          maskedTaxCode: maskIdentifier('0402118899', 3, 3),
          cityCode: 'DAD',
          legalRepresentativeMasked: maskFullName('Huỳnh Tấn Phát'),
          maskedContactPhone: maskPhoneNumber('+84905778899'),
          vneidEntityVerified: false,
          branchCount: 1,
          vehicleCount: 6,
          staffCount: 3,
          vatReady: false,
          calendarHealthAvg: 86,
          status: 'UNDER_REVIEW',
          createdAt: '2026-09-11T10:30:00.000Z',
        },
        secrets: {
          taxCode: '0402118899',
          legalRepresentative: 'Huỳnh Tấn Phát',
          contactPhone: '+84905778899',
        },
      },
    ];
    for (const orgItem of seededFleetOrgs) {
      this.fleetOrgs.push(orgItem.record);
      this.b2bAccountSecrets.set(orgItem.record.orgId, orgItem.secrets);
    }

    const seededPromos: AdminPromotionCampaign[] = [
      {
        code: 'DRIVO200K',
        title: 'Ưu đãi chuyến tự lái từ 2 ngày (TP.HCM & Hà Nội)',
        channel: 'VOUCHER',
        discountType: 'FIXED_VND',
        discountValue: 150000,
        maxDiscountVnd: 200000,
        minRentalDays: 2,
        minOrderValueVnd: 1600000,
        applicableCities: ['SGN', 'HAN'],
        budgetCapVnd: 150000000,
        redeemedVnd: 64500000,
        redemptionCount: 430,
        maxRedemptions: 1000,
        cm2GuardEnforced: true,
        antiFraudGraphEnabled: true,
        blockedFraudAttempts: 18,
        status: 'ACTIVE',
        validFrom: '2026-11-01T00:00:00.000Z',
        validUntil: '2027-03-31T23:59:59.000Z',
        updatedAt: now,
        lastToggleReason: null,
      },
      {
        code: 'HANOI150K',
        title: 'Chào Hà Nội — Giảm 150.000đ chuyến từ 2 ngày',
        channel: 'CITY_EXPANSION',
        discountType: 'FIXED_VND',
        discountValue: 150000,
        maxDiscountVnd: 150000,
        minRentalDays: 2,
        minOrderValueVnd: 1500000,
        applicableCities: ['HAN'],
        budgetCapVnd: 90000000,
        redeemedVnd: 34500000,
        redemptionCount: 230,
        maxRedemptions: 600,
        cm2GuardEnforced: true,
        antiFraudGraphEnabled: true,
        blockedFraudAttempts: 9,
        status: 'ACTIVE',
        validFrom: '2026-11-15T00:00:00.000Z',
        validUntil: '2027-02-28T23:59:59.000Z',
        updatedAt: now,
        lastToggleReason: null,
      },
      {
        code: 'REFERRAL150K',
        title: 'Giới thiệu bạn bè 2 chiều — Mở khóa sau 7 ngày hoàn tất chuyến',
        channel: 'REFERRAL_TWO_WAY',
        discountType: 'FIXED_VND',
        discountValue: 150000,
        maxDiscountVnd: 150000,
        minRentalDays: 2,
        minOrderValueVnd: 1400000,
        applicableCities: ['SGN', 'HAN', 'DAD'],
        budgetCapVnd: 120000000,
        redeemedVnd: 49500000,
        redemptionCount: 330,
        maxRedemptions: 800,
        cm2GuardEnforced: true,
        antiFraudGraphEnabled: true,
        blockedFraudAttempts: 24,
        status: 'ACTIVE',
        validFrom: '2026-10-01T00:00:00.000Z',
        validUntil: '2027-06-30T23:59:59.000Z',
        updatedAt: now,
        lastToggleReason: null,
      },
      {
        code: 'FIRSTTRIP10',
        title: 'Ưu đãi khách thuê chuyến đầu (Tối đa 180.000đ)',
        channel: 'FIRST_TRIP',
        discountType: 'PERCENT',
        discountValue: 10,
        maxDiscountVnd: 180000,
        minRentalDays: 2,
        minOrderValueVnd: 1500000,
        applicableCities: ['SGN', 'HAN', 'DAD', 'CXR', 'PQC'],
        budgetCapVnd: 80000000,
        redeemedVnd: 21600000,
        redemptionCount: 120,
        maxRedemptions: 450,
        cm2GuardEnforced: true,
        antiFraudGraphEnabled: true,
        blockedFraudAttempts: 6,
        status: 'PAUSED',
        validFrom: '2026-09-01T00:00:00.000Z',
        validUntil: '2027-01-31T23:59:59.000Z',
        updatedAt: now,
        lastToggleReason: 'Tạm dừng rà soát tỷ trọng chi phí khuyến mãi theo ngưỡng CM2',
      },
    ];
    for (const campaign of seededPromos) {
      this.promotions.set(campaign.code, campaign);
    }

    const seededCorporateAccounts: Array<{
      record: AdminB2bAccountRecord;
      secrets: B2bAccountRawSecrets;
    }> = [
      {
        record: {
          accountId: 'corp-demo-001',
          companyName: 'Công ty Cổ phần Công nghệ Drivo Enterprise Demo',
          maskedTaxCode: maskIdentifier('0316998877', 3, 3),
          cityCode: 'SGN',
          legalRepresentativeMasked: maskFullName('Lê Minh Tuấn'),
          frameworkContractCode: 'DRIVO-B2B-MSA-2026-001',
          billingCycle: 'MONTHLY',
          creditLimitVnd: 100000000,
          postpaidUsedVnd: 32500000,
          guaranteeDepositVnd: 25000000,
          activeDriversCount: 18,
          vatInvoicesIssuedMtd: 9,
          reconciliationStatus: 'CURRENT',
          status: 'ACTIVE',
          updatedAt: now,
        },
        secrets: {
          taxCode: '0316998877',
          legalRepresentative: 'Lê Minh Tuấn',
          contactPhone: '+84903111222',
        },
      },
      {
        record: {
          accountId: 'corp-fintech-002',
          companyName: 'Công ty TNHH Giải pháp Phần mềm Sài Gòn Tech',
          maskedTaxCode: maskIdentifier('0317445566', 3, 3),
          cityCode: 'SGN',
          legalRepresentativeMasked: maskFullName('Nguyễn Thảo Vy'),
          frameworkContractCode: 'DRIVO-B2B-MSA-2026-014',
          billingCycle: 'MONTHLY',
          creditLimitVnd: 150000000,
          postpaidUsedVnd: 78000000,
          guaranteeDepositVnd: 35000000,
          activeDriversCount: 27,
          vatInvoicesIssuedMtd: 14,
          reconciliationStatus: 'DUE_SOON',
          status: 'ACTIVE',
          updatedAt: now,
        },
        secrets: {
          taxCode: '0317445566',
          legalRepresentative: 'Nguyễn Thảo Vy',
          contactPhone: '+84908222333',
        },
      },
      {
        record: {
          accountId: 'corp-manuf-003',
          companyName: 'Công ty CP Thiết bị Công nghiệp Bắc Việt',
          maskedTaxCode: maskIdentifier('0108334455', 3, 3),
          cityCode: 'HAN',
          legalRepresentativeMasked: maskFullName('Trịnh Quang Hải'),
          frameworkContractCode: 'DRIVO-B2B-MSA-2026-021',
          billingCycle: 'QUARTERLY',
          creditLimitVnd: 200000000,
          postpaidUsedVnd: 54000000,
          guaranteeDepositVnd: 45000000,
          activeDriversCount: 15,
          vatInvoicesIssuedMtd: 6,
          reconciliationStatus: 'CURRENT',
          status: 'ACTIVE',
          updatedAt: now,
        },
        secrets: {
          taxCode: '0108334455',
          legalRepresentative: 'Trịnh Quang Hải',
          contactPhone: '+84912333444',
        },
      },
    ];
    for (const item of seededCorporateAccounts) {
      this.b2bAccounts.set(item.record.accountId, item.record);
      this.b2bAccountSecrets.set(item.record.accountId, item.secrets);
    }

    const seededPartners: Array<{
      record: AdminTransportPartnerRecord;
      secrets: B2bAccountRawSecrets;
    }> = [
      {
        record: {
          partnerId: 'ent-sgn-001',
          enterpriseName: 'Công ty TNHH Vận tải Hợp đồng Sài Gòn Premium',
          maskedTaxCode: maskIdentifier('0316889901', 3, 3),
          cityCode: 'SGN',
          transportLicenseNo: 'GPKDVT-HCM-2025-0881',
          transportLicenseExpiresAt: '2028-12-31',
          yellowPlateCount: 14,
          contractBadgeValidCount: 14,
          qualifiedDriversCount: 18,
          vatSupplierType: 'LEGAL_ENTITY_FLEET',
          passengerInsuranceValid: true,
          driverHoursRuleCompliant: true,
          nd158Compliant: true,
          status: 'APPROVED',
          reviewNote: 'Đủ điều kiện pháp lý NĐ 158/2024 và xuất hóa đơn GTGT điện tử',
          updatedAt: now,
        },
        secrets: {
          taxCode: '0316889901',
          legalRepresentative: 'Công ty TNHH Vận tải Hợp đồng Sài Gòn Premium',
          contactPhone: '+84902889901',
        },
      },
      {
        record: {
          partnerId: 'ent-han-001',
          enterpriseName: 'HTX Vận tải Du lịch Thăng Long Hà Nội',
          maskedTaxCode: maskIdentifier('0109556677', 3, 3),
          cityCode: 'HAN',
          transportLicenseNo: 'GPKDVT-HAN-2025-0412',
          transportLicenseExpiresAt: '2028-12-31',
          yellowPlateCount: 9,
          contractBadgeValidCount: 9,
          qualifiedDriversCount: 12,
          vatSupplierType: 'LEGAL_ENTITY_FLEET',
          passengerInsuranceValid: true,
          driverHoursRuleCompliant: true,
          nd158Compliant: true,
          status: 'APPROVED',
          reviewNote: 'Đã xác minh GPKD Vận tải, biển vàng và phù hiệu hợp đồng',
          updatedAt: now,
        },
        secrets: {
          taxCode: '0109556677',
          legalRepresentative: 'HTX Vận tải Du lịch Thăng Long Hà Nội',
          contactPhone: '+84912556677',
        },
      },
      {
        record: {
          partnerId: 'ent-dad-002',
          enterpriseName: 'Công ty CP Vận tải Du lịch Biển Vàng Đà Nẵng',
          maskedTaxCode: maskIdentifier('0401998811', 3, 3),
          cityCode: 'DAD',
          transportLicenseNo: 'GPKDVT-DAD-2025-0219',
          transportLicenseExpiresAt: '2028-06-30',
          yellowPlateCount: 6,
          contractBadgeValidCount: 6,
          qualifiedDriversCount: 8,
          vatSupplierType: 'LEGAL_ENTITY_FLEET',
          passengerInsuranceValid: true,
          driverHoursRuleCompliant: true,
          nd158Compliant: true,
          status: 'PENDING_REVIEW',
          reviewNote: null,
          updatedAt: now,
        },
        secrets: {
          taxCode: '0401998811',
          legalRepresentative: 'Công ty CP Vận tải Du lịch Biển Vàng Đà Nẵng',
          contactPhone: '+84905998811',
        },
      },
      {
        record: {
          partnerId: 'ent-sgn-003',
          enterpriseName: 'HTX Vận tải Hợp đồng Minh Phát',
          maskedTaxCode: maskIdentifier('0315221199', 3, 3),
          cityCode: 'SGN',
          transportLicenseNo: 'GPKDVT-HCM-2023-0102',
          transportLicenseExpiresAt: '2028-09-30',
          yellowPlateCount: 0,
          contractBadgeValidCount: 0,
          qualifiedDriversCount: 3,
          vatSupplierType: 'HOUSEHOLD_BUSINESS_VAT',
          passengerInsuranceValid: true,
          driverHoursRuleCompliant: true,
          nd158Compliant: false,
          status: 'PENDING_REVIEW',
          reviewNote: 'Chưa bổ sung danh sách xe biển số vàng và phù hiệu hợp đồng',
          updatedAt: now,
        },
        secrets: {
          taxCode: '0315221199',
          legalRepresentative: 'HTX Vận tải Hợp đồng Minh Phát',
          contactPhone: '+84903221199',
        },
      },
      {
        record: {
          partnerId: 'ent-cxr-004',
          enterpriseName: 'Công ty TNHH Vận tải Biển Đông Khánh Hòa',
          maskedTaxCode: maskIdentifier('4201667788', 3, 3),
          cityCode: 'CXR',
          transportLicenseNo: 'GPKDVT-KH-2022-0077',
          transportLicenseExpiresAt: '2024-06-30',
          yellowPlateCount: 5,
          contractBadgeValidCount: 5,
          qualifiedDriversCount: 6,
          vatSupplierType: 'LEGAL_ENTITY_FLEET',
          passengerInsuranceValid: true,
          driverHoursRuleCompliant: true,
          nd158Compliant: false,
          status: 'PENDING_REVIEW',
          reviewNote: 'GPKD Vận tải đã hết hạn, chờ gia hạn Sở GTVT',
          updatedAt: now,
        },
        secrets: {
          taxCode: '4201667788',
          legalRepresentative: 'Công ty TNHH Vận tải Biển Đông Khánh Hòa',
          contactPhone: '+84905667788',
        },
      },
      {
        record: {
          partnerId: 'ent-han-005',
          enterpriseName: 'HTX Vận tải Hợp đồng Sông Hồng',
          maskedTaxCode: maskIdentifier('0107998822', 3, 3),
          cityCode: 'HAN',
          transportLicenseNo: 'GPKDVT-HAN-2025-0910',
          transportLicenseExpiresAt: '2028-11-30',
          yellowPlateCount: 4,
          contractBadgeValidCount: 0,
          qualifiedDriversCount: 4,
          vatSupplierType: 'HOUSEHOLD_BUSINESS_VAT',
          passengerInsuranceValid: true,
          driverHoursRuleCompliant: true,
          nd158Compliant: false,
          status: 'PENDING_REVIEW',
          reviewNote: 'Đã có xe biển vàng nhưng chưa cập nhật phù hiệu xe hợp đồng còn hiệu lực',
          updatedAt: now,
        },
        secrets: {
          taxCode: '0107998822',
          legalRepresentative: 'HTX Vận tải Hợp đồng Sông Hồng',
          contactPhone: '+84913998822',
        },
      },
    ];
    for (const item of seededPartners) {
      this.transportPartners.set(item.record.partnerId, item.record);
      this.b2bAccountSecrets.set(item.record.partnerId, item.secrets);
    }

    this.rfqRequests.push(
      {
        rfqId: 'rfq-corp-2026-01',
        title: 'Đoàn xe đưa đón Hội nghị Công nghệ TP.HCM (4 xe 7 chỗ biển vàng)',
        eventType: 'CORPORATE_SUMMIT',
        cityCode: 'SGN',
        requesterCompany: 'Công ty TNHH Giải pháp Phần mềm Sài Gòn Tech',
        eventDate: '2027-01-18',
        vehicleCount: 4,
        passengerCount: 22,
        bidsCount: 3,
        lowestBidVnd: 16800000,
        requireVatInvoice: true,
        charterMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
        status: 'BIDDING_OPEN',
        createdAt: now,
      },
      {
        rfqId: 'rfq-roadshow-2026-02',
        title: 'Lộ trình đa điểm Hà Nội – Hải Phòng – Hạ Long 2 ngày (Nguyên chuyến)',
        eventType: 'MULTI_STOP_ROADSHOW',
        cityCode: 'HAN',
        requesterCompany: 'Công ty CP Thiết bị Công nghiệp Bắc Việt',
        eventDate: '2027-01-25',
        vehicleCount: 2,
        passengerCount: 12,
        bidsCount: 2,
        lowestBidVnd: 11400000,
        requireVatInvoice: true,
        charterMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
        status: 'BIDDING_OPEN',
        createdAt: now,
      },
      {
        rfqId: 'rfq-vip-2026-03',
        title: 'Đón đoàn chuyên gia Sân bay Tân Sơn Nhất (Hợp đồng nguyên xe)',
        eventType: 'AIRPORT_VIP_DELEGATION',
        cityCode: 'SGN',
        requesterCompany: 'Công ty Cổ phần Công nghệ Drivo Enterprise Demo',
        eventDate: '2027-01-10',
        vehicleCount: 2,
        passengerCount: 8,
        bidsCount: 4,
        lowestBidVnd: 4600000,
        requireVatInvoice: true,
        charterMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
        status: 'AWARDED_TGTT',
        createdAt: now,
      },
    );
  }

  private appendAdminPortalAudit(input: {
    action: string;
    operatorId: string;
    operatorRole: AdminRole;
    targetId: string;
    reason: string;
  }): Readonly<AdminPortalAuditEntry> {
    const entry: Readonly<AdminPortalAuditEntry> = Object.freeze({
      auditId: randomUUID(),
      action: input.action,
      operatorId: input.operatorId,
      operatorRole: input.operatorRole,
      targetId: input.targetId,
      reason: input.reason,
      loggedAt: new Date().toISOString(),
    });
    this.adminPortalAuditLogs.push(entry);
    return entry;
  }

  listAdminPortalAuditLogs(): readonly Readonly<AdminPortalAuditEntry>[] {
    return Object.freeze([...this.adminPortalAuditLogs]);
  }

  // ============================================================================
  // 1. Admin Auth 2FA (Login -> 6-digit OTP Verify -> Logout)
  // ============================================================================

  adminLogin(input: { email: string; password: string }): AdminAuthChallengeResponse {
    const cleanEmail = (input?.email ?? '').trim().toLowerCase();
    const cleanPassword = (input?.password ?? '').trim();

    const profile = this.operatorProfiles.get(cleanEmail);
    if (!profile || profile.status !== 'ACTIVE') {
      throw new UnauthorizedException({
        code: 'ADMIN_INVALID_CREDENTIALS',
        message: 'Email quản trị nội bộ không tồn tại hoặc tài khoản đang bị khóa.',
      });
    }

    if (cleanPassword.length < 8) {
      throw new UnauthorizedException({
        code: 'ADMIN_INVALID_PASSWORD',
        message: 'Mật khẩu quản trị phải có tối thiểu 8 ký tự.',
      });
    }

    const isProduction = process.env.NODE_ENV === 'production';
    const expectedSecret = process.env.ADMIN_OPERATOR_SECRET ?? 'DrivoAdmin#2026';
    if (isProduction && cleanPassword !== expectedSecret) {
      throw new UnauthorizedException({
        code: 'ADMIN_INVALID_CREDENTIALS',
        message: 'Thông tin đăng nhập quản trị không hợp lệ.',
      });
    }

    const expiresInSeconds = this.systemConfigService.getInteger('ttl.otp_challenge_seconds');
    const challengeId = `adm-chl-${randomUUID().slice(0, 12)}`;
    const otpCode = isProduction ? String(randomInt(100000, 999999)) : '123456';

    this.adminAuthChallenges.set(challengeId, {
      challengeId,
      email: profile.email,
      operatorId: profile.operatorId,
      operatorName: profile.operatorName,
      role: profile.role,
      otpCode,
      expiresAtMs: Date.now() + expiresInSeconds * 1000,
    });

    const response: AdminAuthChallengeResponse = {
      challengeId,
      email: profile.email,
      operatorId: profile.operatorId,
      operatorName: profile.operatorName,
      role: profile.role,
      maskedDelivery: profile.maskedDelivery,
      expiresInSeconds,
    };

    if (!isProduction) {
      response.devOtpPreview = otpCode;
    }

    return response;
  }

  adminVerifyTwoFactor(input: {
    challengeId: string;
    otpCode: string;
  }): AdminAuthSessionResponse {
    const challengeId = (input?.challengeId ?? '').trim();
    const otpCode = (input?.otpCode ?? '').trim();

    const challenge = this.adminAuthChallenges.get(challengeId);
    if (!challenge || challenge.expiresAtMs < Date.now()) {
      this.adminAuthChallenges.delete(challengeId);
      throw new UnauthorizedException({
        code: 'ADMIN_2FA_CHALLENGE_EXPIRED',
        message: 'Phiên xác thực 2FA không hợp lệ hoặc đã hết hạn.',
      });
    }

    const isProduction = process.env.NODE_ENV === 'production';
    const isValidSixDigits = /^\d{6}$/.test(otpCode);
    const matchesOtp =
      isValidSixDigits &&
      (otpCode === challenge.otpCode || (!isProduction && otpCode === '123456'));

    if (!matchesOtp) {
      throw new UnauthorizedException({
        code: 'ADMIN_2FA_OTP_INVALID',
        message: 'Mã xác thực 2FA 6 chữ số không chính xác.',
      });
    }

    this.adminAuthChallenges.delete(challengeId);

    const sessionTtlSeconds = this.systemConfigService.getInteger('ttl.access_token_seconds');
    const expiresAtMs = Date.now() + sessionTtlSeconds * 1000;
    const expiresAt = new Date(expiresAtMs).toISOString();

    const signingKey =
      process.env.ADMIN_JWT_SIGNING_KEY ??
      process.env.JWT_SIGNING_KEY ??
      'local_dev_admin_session_signing_placeholder';
    const payload = Buffer.from(
      JSON.stringify({
        sub: challenge.operatorId,
        email: challenge.email,
        role: challenge.role,
        jti: randomUUID(),
        exp: Math.floor(expiresAtMs / 1000),
      }),
    ).toString('base64url');
    const sig = createHmac('sha256', signingKey).update(payload).digest('base64url');
    const sessionToken = `drivo_adm.${payload}.${sig}`;

    this.adminSessions.set(sessionToken, {
      sessionToken,
      operatorId: challenge.operatorId,
      operatorName: challenge.operatorName,
      email: challenge.email,
      role: challenge.role,
      expiresAtMs,
      revoked: false,
    });

    const profile = this.operatorProfiles.get(challenge.email);
    if (profile) {
      profile.lastLoginAt = new Date().toISOString();
    }

    const audit = this.appendAdminPortalAudit({
      action: 'ADMIN_LOGIN_2FA_VERIFIED',
      operatorId: challenge.operatorId,
      operatorRole: challenge.role,
      targetId: challenge.operatorId,
      reason: `Đăng nhập Web Admin Portal xác thực 2FA thành công (${challenge.email})`,
    });

    return {
      sessionToken,
      expiresAt,
      operatorId: challenge.operatorId,
      operatorName: challenge.operatorName,
      email: challenge.email,
      role: challenge.role,
      auditId: audit.auditId,
    };
  }

  adminLogout(
    operatorId: string | undefined,
    adminRole: AdminRole | string | undefined,
    body?: { sessionToken?: string },
  ): AdminLogoutResponse {
    const token = body?.sessionToken?.trim();
    let resolvedOperatorId = operatorId?.trim() || 'ops-admin-001';
    let resolvedRole = this.resolveAdminRoleFallback(adminRole);

    if (token) {
      const session = this.adminSessions.get(token);
      if (session) {
        session.revoked = true;
        resolvedOperatorId = session.operatorId;
        resolvedRole = session.role;
        this.adminSessions.delete(token);
      }
    }

    const audit = this.appendAdminPortalAudit({
      action: 'ADMIN_LOGOUT',
      operatorId: resolvedOperatorId,
      operatorRole: resolvedRole,
      targetId: resolvedOperatorId,
      reason: token
        ? 'Đăng xuất phiên Admin Portal và thu hồi session token'
        : 'Đăng xuất phiên Admin Portal',
    });

    return {
      loggedOut: true,
      auditId: audit.auditId,
      loggedAt: audit.loggedAt,
    };
  }

  isAdminSessionActive(sessionToken: string): boolean {
    const session = this.adminSessions.get(sessionToken);
    return Boolean(session && !session.revoked && session.expiresAtMs > Date.now());
  }

  // ============================================================================
  // 2. Users, Fleet Organizations & Admin Staff Directory (Law 91/2025 Masked)
  // ============================================================================

  private buildAllDirectoryUsers(): AdminUserRecord[] {
    const authUsers = this.authService.listUsers();
    const vehicles = this.vehiclesService.listAllVehicles();
    const ekycList = this.ekycService.listVerifications();
    const seenIds = new Set<string>();
    const results: AdminUserRecord[] = [];

    for (const user of authUsers) {
      seenIds.add(user.id);
      const overlay = this.directoryUserOverlays.get(user.id);
      const ekycRec = ekycList.find((item) => item.userId === user.id);
      const ownedVehiclesCount = vehicles.filter((v) => v.ownerId === user.id).length;

      const hasOwner =
        user.roles.includes(UserRole.OWNER) || user.ownerStatus === OwnerStatus.APPROVED;
      const hasRenter = user.roles.includes(UserRole.RENTER);
      const derivedRole: AdminUserRoleType =
        overlay?.role ?? (hasOwner && hasRenter ? 'DUAL_ROLE' : hasOwner ? 'OWNER' : 'RENTER');

      const derivedStatus: AdminUserAccountStatus = user.isLockedForSop
        ? 'LOCKED'
        : (overlay?.status ?? 'ACTIVE');

      const derivedEkycStatus: AdminUserRecord['ekycStatus'] =
        overlay?.ekycStatus ??
        (user.kycLevel === KycLevel.NFC_VERIFIED
          ? 'VERIFIED_NFC'
          : user.kycLevel === KycLevel.OCR
            ? 'FALLBACK_IN_PERSON'
            : 'UNVERIFIED');

      const maskedIdNumber =
        ekycRec?.maskedCccd ??
        (overlay?.rawIdNumber ? maskCccd(overlay.rawIdNumber) : maskCccd('079090000000'));

      results.push({
        userId: user.id,
        maskedFullName: maskFullName(user.fullName),
        maskedPhone: maskPhoneNumber(user.phoneNumber),
        maskedIdNumber,
        maskedBankAccount:
          user.maskedBankAccount ??
          (overlay?.rawBankAccount ? maskBankAccount(overlay.rawBankAccount) : null),
        maskedTaxCode:
          user.maskedTaxId ??
          (overlay?.rawTaxCode ? maskIdentifier(overlay.rawTaxCode, 3, 3) : null),
        role: derivedRole,
        cityCode: overlay?.cityCode ?? 'SGN',
        status: derivedStatus,
        ekycStatus: derivedEkycStatus,
        vneidVerified: overlay?.vneidVerified ?? user.ownerStatus === OwnerStatus.APPROVED,
        trustTier: overlay?.trustTier ?? 'B',
        trustScore: overlay?.trustScore ?? 650,
        completedTrips: overlay?.completedTrips ?? 0,
        activeVehiclesCount: Math.max(ownedVehiclesCount, overlay?.activeVehiclesCount ?? 0),
        disputeCount: overlay?.disputeCount ?? 0,
        riskFlags: [...(overlay?.riskFlags ?? [])],
        lastStatusReason: overlay?.lastStatusReason ?? null,
        createdAt: overlay?.createdAt ?? new Date().toISOString(),
        lastActiveAt: overlay?.lastActiveAt ?? new Date().toISOString(),
      });
    }

    for (const overlay of this.directoryUserOverlays.values()) {
      if (seenIds.has(overlay.userId)) continue;
      results.push({
        userId: overlay.userId,
        maskedFullName: maskFullName(overlay.rawFullName),
        maskedPhone: maskPhoneNumber(overlay.rawPhone),
        maskedIdNumber: maskCccd(overlay.rawIdNumber),
        maskedBankAccount: overlay.rawBankAccount ? maskBankAccount(overlay.rawBankAccount) : null,
        maskedTaxCode: overlay.rawTaxCode ? maskIdentifier(overlay.rawTaxCode, 3, 3) : null,
        role: overlay.role,
        cityCode: overlay.cityCode,
        status: overlay.status,
        ekycStatus: overlay.ekycStatus,
        vneidVerified: overlay.vneidVerified,
        trustTier: overlay.trustTier,
        trustScore: overlay.trustScore,
        completedTrips: overlay.completedTrips,
        activeVehiclesCount: overlay.activeVehiclesCount,
        disputeCount: overlay.disputeCount,
        riskFlags: [...overlay.riskFlags],
        lastStatusReason: overlay.lastStatusReason,
        createdAt: overlay.createdAt,
        lastActiveAt: overlay.lastActiveAt,
      });
    }

    return results;
  }

  listUsersDirectory(filters?: {
    role?: string;
    status?: string;
    city?: string;
    q?: string;
  }): AdminUsersDirectoryPayload {
    const allUsers = this.buildAllDirectoryUsers();
    const piiLogs = this.piiAccessAuditService.listAll();

    const staffMembers: AdminStaffRecord[] = Array.from(this.operatorProfiles.values()).map(
      (op) => ({
        operatorId: op.operatorId,
        operatorName: op.operatorName,
        email: op.email,
        role: op.role,
        department: op.department,
        twoFactorEnabled: true,
        status: op.status,
        lastLoginAt: op.lastLoginAt,
        piiReveals30d:
          op.basePiiReveals30d + piiLogs.filter((log) => log.operatorId === op.operatorId).length,
      }),
    );

    const summary = {
      totalUsers: allUsers.length,
      activeRenters: allUsers.filter(
        (u) => (u.role === 'RENTER' || u.role === 'DUAL_ROLE') && u.status === 'ACTIVE',
      ).length,
      verifiedOwners: allUsers.filter(
        (u) => (u.role === 'OWNER' || u.role === 'DUAL_ROLE') && u.vneidVerified,
      ).length,
      lockedAccounts: allUsers.filter((u) => u.status === 'LOCKED').length,
      fleetOrganizations: this.fleetOrgs.length,
      adminOperators: staffMembers.length,
    };

    const roleFilter = filters?.role?.trim().toUpperCase() || '';
    const statusFilter = filters?.status?.trim().toUpperCase() || '';
    const cityFilter = filters?.city?.trim().toUpperCase() || '';
    const queryFilter = filters?.q?.trim().toLowerCase() || '';

    const filteredUsers = allUsers.filter((u) => {
      if (roleFilter && roleFilter !== 'ALL' && u.role !== roleFilter) {
        return false;
      }
      if (statusFilter && statusFilter !== 'ALL' && u.status !== statusFilter) {
        return false;
      }
      if (cityFilter && cityFilter !== 'ALL' && u.cityCode !== cityFilter) {
        return false;
      }
      if (queryFilter) {
        const haystack = [
          u.userId,
          u.maskedFullName,
          u.maskedPhone,
          u.maskedIdNumber,
          u.cityCode,
          u.role,
          u.status,
        ]
          .join(' ')
          .toLowerCase();
        if (!haystack.includes(queryFilter)) {
          return false;
        }
      }
      return true;
    });

    return {
      summary,
      users: filteredUsers,
      fleetOrgs: [...this.fleetOrgs],
      staffMembers,
    };
  }

  updateUserStatus(
    userId: string,
    operatorId: string | undefined,
    adminRole: AdminRole | string | undefined,
    input: { action: AdminUserStatusAction; reason: string },
  ) {
    const cleanReason = (input?.reason ?? '').trim();
    if (cleanReason.length < 3) {
      throw new BadRequestException({
        code: 'USER_STATUS_REASON_REQUIRED',
        message: 'Lý do thay đổi trạng thái tài khoản là bắt buộc (tối thiểu 3 ký tự).',
      });
    }

    const action = input?.action;
    if (action !== 'LOCK' && action !== 'UNLOCK' && action !== 'FLAG_REVIEW') {
      throw new BadRequestException({
        code: 'INVALID_USER_STATUS_ACTION',
        message: 'action phải thuộc LOCK | UNLOCK | FLAG_REVIEW.',
      });
    }

    let authUser: ReturnType<AuthService['getUserById']> | null = null;
    try {
      authUser = this.authService.getUserById(userId);
    } catch {
      authUser = null;
    }

    let overlay = this.directoryUserOverlays.get(userId);
    if (!authUser && !overlay) {
      throw new NotFoundException({
        code: 'USER_NOT_FOUND',
        message: `Không tìm thấy người dùng ${userId}.`,
      });
    }

    const nextStatus: AdminUserAccountStatus =
      action === 'LOCK' ? 'LOCKED' : action === 'UNLOCK' ? 'ACTIVE' : 'UNDER_REVIEW';
    const updatedAt = new Date().toISOString();

    if (authUser) {
      authUser.isLockedForSop = nextStatus === 'LOCKED';
    }

    if (!overlay && authUser) {
      overlay = {
        userId: authUser.id,
        rawFullName: authUser.fullName,
        rawPhone: authUser.phoneNumber,
        rawIdNumber: '079090000000',
        rawBankAccount: null,
        rawTaxCode: null,
        role: authUser.roles.includes(UserRole.OWNER) ? 'DUAL_ROLE' : 'RENTER',
        cityCode: 'SGN',
        status: nextStatus,
        ekycStatus: authUser.kycLevel === KycLevel.NFC_VERIFIED ? 'VERIFIED_NFC' : 'UNVERIFIED',
        vneidVerified: authUser.ownerStatus === OwnerStatus.APPROVED,
        trustTier: 'B',
        trustScore: 650,
        completedTrips: 0,
        activeVehiclesCount: 0,
        disputeCount: 0,
        riskFlags: [],
        lastStatusReason: cleanReason,
        createdAt: updatedAt,
        lastActiveAt: updatedAt,
      };
      this.directoryUserOverlays.set(userId, overlay);
    } else if (overlay) {
      overlay.status = nextStatus;
      overlay.lastStatusReason = cleanReason;
      overlay.lastActiveAt = updatedAt;
      if (action === 'FLAG_REVIEW' && !overlay.riskFlags.includes('MANUAL_ADMIN_REVIEW')) {
        overlay.riskFlags.push('MANUAL_ADMIN_REVIEW');
      }
      if (action === 'UNLOCK') {
        overlay.riskFlags = overlay.riskFlags.filter((f) => f !== 'SOP_OVERDUE_LOCK');
      }
    }

    const audit = this.appendAdminPortalAudit({
      action: `ADMIN_USER_${action}`,
      operatorId: operatorId?.trim() || 'ops-admin-001',
      operatorRole: this.resolveAdminRoleFallback(adminRole),
      targetId: userId,
      reason: cleanReason,
    });

    return {
      userId,
      status: nextStatus,
      updatedAt,
      auditId: audit.auditId,
      reason: cleanReason,
    };
  }

  // ============================================================================
  // 3. Promotions & Referral CM2 Guardrails
  // ============================================================================

  private getMaxPromoSpendRatioPctFromConfig(): number {
    const explicit = this.systemConfigService
      .listAll()
      .find((cfg) => cfg.key === 'growth.max_promo_spend_ratio_pct');
    if (explicit && typeof explicit.value === 'number' && Number.isFinite(explicit.value)) {
      return Number(explicit.value.toFixed(2));
    }
    const renterRate = this.systemConfigService.getNumber('pricing.commission.renter_rate');
    const ownerRate = this.systemConfigService.getNumber('pricing.commission.owner_rate');
    const repeatSameOwnerDiscount = this.systemConfigService.getNumber(
      'growth.repeat_same_owner_fee_discount_rate',
    );
    return Number(((renterRate + ownerRate) * repeatSameOwnerDiscount * 100).toFixed(2));
  }

  listPromotions(): AdminPromotionsPayload {
    const campaigns = Array.from(this.promotions.values());
    const activeCampaigns = campaigns.filter((c) => c.status === 'ACTIVE').length;
    const totalRedeemedVnd = campaigns.reduce((sum, c) => sum + c.redeemedVnd, 0);
    const totalBudgetCapVnd = campaigns.reduce((sum, c) => sum + c.budgetCapVnd, 0);

    const maxPromoSpendRatioPct = this.getMaxPromoSpendRatioPctFromConfig();
    const warnThresholdRatio = this.systemConfigService.getNumber(
      'fine_support.loss_ratio_warn_threshold',
    );

    const baselineTrips = this.systemConfigService.getInteger('gate3.baseline_monthly_trips');
    const standardTripDays = this.systemConfigService.getInteger('pricing.standard_trip_days');
    const vehicles = this.vehiclesService.listAllVehicles();
    const avgDailyRateVnd =
      vehicles.length > 0
        ? Math.round(
            vehicles.reduce((sum, v) => sum + v.dailyBaseRateVnd, 0) / vehicles.length,
          )
        : this.systemConfigService.getInteger('pricing.deposit.standard_vnd');
    const liveBookingsGmvVnd = this.bookingsService
      .listBookings()
      .reduce((sum, b) => sum + b.totalCustomerVnd, 0);
    const referenceMonthlyGmvVnd = Math.max(
      1,
      baselineTrips * standardTripDays * avgDailyRateVnd + liveBookingsGmvVnd,
    );

    const currentPromoSpendRatioPct = Number(
      ((totalRedeemedVnd / referenceMonthlyGmvVnd) * 100).toFixed(2),
    );

    let guardrailStatus: 'HEALTHY' | 'WARNING' | 'BREACHED' = 'HEALTHY';
    if (currentPromoSpendRatioPct > maxPromoSpendRatioPct) {
      guardrailStatus = 'BREACHED';
    } else if (currentPromoSpendRatioPct >= maxPromoSpendRatioPct * warnThresholdRatio) {
      guardrailStatus = 'WARNING';
    }

    return {
      cm2Guardrail: {
        currentPromoSpendRatioPct,
        maxPromoSpendRatioPct,
        activeCampaigns,
        totalRedeemedVnd,
        totalBudgetCapVnd,
        referralClawbackCount: this.referralClawbackBaselineCount,
        status: guardrailStatus,
      },
      campaigns,
    };
  }

  createPromotion(input: CreateAdminPromotionInput): AdminPromotionCampaign {
    const cleanCode = (input?.code ?? '').trim().toUpperCase();
    if (!/^[A-Z0-9_-]{3,32}$/.test(cleanCode)) {
      throw new BadRequestException({
        code: 'INVALID_PROMOTION_CODE',
        message: 'Mã khuyến mãi phải gồm 3-32 ký tự chữ/số (A-Z, 0-9, _, -).',
      });
    }
    if (this.promotions.has(cleanCode)) {
      throw new ConflictException({
        code: 'PROMOTION_CODE_ALREADY_EXISTS',
        message: `Mã khuyến mãi ${cleanCode} đã tồn tại.`,
      });
    }

    const cleanTitle = (input?.title ?? '').trim();
    if (cleanTitle.length < 3) {
      throw new BadRequestException({
        code: 'INVALID_PROMOTION_TITLE',
        message: 'Tiêu đề chiến dịch khuyến mãi phải có tối thiểu 3 ký tự.',
      });
    }

    const discountValue = this.assertPositiveInteger(input?.discountValue, 'discountValue');
    const maxDiscountVnd = this.assertPositiveInteger(input?.maxDiscountVnd, 'maxDiscountVnd');
    const budgetCapVnd = this.assertPositiveInteger(input?.budgetCapVnd, 'budgetCapVnd');
    const minRentalDays = this.assertPositiveInteger(input?.minRentalDays, 'minRentalDays');
    const maxRedemptions = this.assertPositiveInteger(input?.maxRedemptions, 'maxRedemptions');
    const minOrderValueVnd =
      input?.minOrderValueVnd !== undefined
        ? this.assertNonNegativeInteger(input.minOrderValueVnd, 'minOrderValueVnd')
        : 0;

    const discountType: AdminPromotionDiscountType = input?.discountType ?? 'FIXED_VND';
    if (discountType !== 'FIXED_VND' && discountType !== 'PERCENT') {
      throw new BadRequestException({
        code: 'INVALID_PROMOTION_DISCOUNT_TYPE',
        message: 'discountType phải là FIXED_VND hoặc PERCENT.',
      });
    }
    if (discountType === 'PERCENT' && discountValue > 50) {
      throw new BadRequestException({
        code: 'PROMOTION_PERCENT_EXCEEDS_CM2_CAP',
        message: 'Tỷ lệ giảm phần trăm không được vượt quá 50% để bảo vệ biên lợi nhuận CM2.',
      });
    }
    if (maxDiscountVnd > budgetCapVnd) {
      throw new BadRequestException({
        code: 'PROMOTION_BUDGET_CAP_TOO_LOW',
        message: 'budgetCapVnd phải lớn hơn hoặc bằng maxDiscountVnd.',
      });
    }

    const channel: AdminPromotionChannel = input?.channel ?? 'VOUCHER';
    const applicableCities: CityCodeV2[] =
      Array.isArray(input?.applicableCities) && input.applicableCities.length > 0
        ? input.applicableCities
        : ['SGN', 'HAN'];

    const now = new Date().toISOString();
    const defaultWindowDays = this.systemConfigService.getInteger('ttl.refresh_token_days');
    const validFrom = input?.validFrom?.trim() || now;
    const validUntil =
      input?.validUntil?.trim() ||
      new Date(Date.now() + defaultWindowDays * 24 * 3600 * 1000).toISOString();

    const campaign: AdminPromotionCampaign = {
      code: cleanCode,
      title: cleanTitle,
      channel,
      discountType,
      discountValue,
      maxDiscountVnd,
      minRentalDays,
      minOrderValueVnd,
      applicableCities,
      budgetCapVnd,
      redeemedVnd: 0,
      redemptionCount: 0,
      maxRedemptions,
      cm2GuardEnforced: true,
      antiFraudGraphEnabled: true,
      blockedFraudAttempts: 0,
      status: 'ACTIVE',
      validFrom,
      validUntil,
      updatedAt: now,
      lastToggleReason: null,
    };

    this.promotions.set(campaign.code, campaign);
    return campaign;
  }

  togglePromotionStatus(
    code: string,
    input: { status: 'ACTIVE' | 'PAUSED'; reason: string },
    operatorId?: string,
    adminRole?: AdminRole | string,
  ) {
    const cleanCode = (code ?? '').trim().toUpperCase();
    const campaign = this.promotions.get(cleanCode);
    if (!campaign) {
      throw new NotFoundException({
        code: 'PROMOTION_NOT_FOUND',
        message: `Không tìm thấy chiến dịch khuyến mãi ${cleanCode}.`,
      });
    }

    const nextStatus = input?.status;
    if (nextStatus !== 'ACTIVE' && nextStatus !== 'PAUSED') {
      throw new BadRequestException({
        code: 'INVALID_PROMOTION_TOGGLE_STATUS',
        message: 'status phải là ACTIVE hoặc PAUSED.',
      });
    }

    const cleanReason = (input?.reason ?? '').trim();
    if (cleanReason.length < 3) {
      throw new BadRequestException({
        code: 'PROMOTION_TOGGLE_REASON_REQUIRED',
        message: 'Lý do bật/tạm dừng chiến dịch khuyến mãi là bắt buộc (tối thiểu 3 ký tự).',
      });
    }

    const updatedAt = new Date().toISOString();
    campaign.status = nextStatus;
    campaign.updatedAt = updatedAt;
    campaign.lastToggleReason = cleanReason;

    this.appendAdminPortalAudit({
      action: `ADMIN_PROMOTION_${nextStatus}`,
      operatorId: operatorId?.trim() || 'fin-ops-007',
      operatorRole: this.resolveAdminRoleFallback(adminRole),
      targetId: campaign.code,
      reason: cleanReason,
    });

    return {
      code: campaign.code,
      status: nextStatus,
      updatedAt,
      reason: cleanReason,
    };
  }

  // ============================================================================
  // 4. B2B VAT & ND 158/2024 Yellow-Plate Transport Partners
  // ============================================================================

  getB2bTransportSummary(): AdminB2bTransportPayload {
    const corporateAccounts = Array.from(this.b2bAccounts.values());
    const transportPartners = Array.from(this.transportPartners.values());
    const rfqRequests = [...this.rfqRequests];

    const vatReadyVehicles = this.vehiclesService
      .listAllVehicles()
      .filter((v) => v.isB2bVatReady).length;

    return {
      summary: {
        activeCorporateAccounts: corporateAccounts.filter((a) => a.status === 'ACTIVE').length,
        vatReadyVehicles,
        approvedYellowPlatePartners: transportPartners.filter((p) => p.status === 'APPROVED')
          .length,
        pendingTransportReviews: transportPartners.filter((p) => p.status === 'PENDING_REVIEW')
          .length,
        openRfqCount: rfqRequests.filter((r) => r.status === 'BIDDING_OPEN').length,
        emptyLegMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
      },
      corporateAccounts,
      transportPartners,
      rfqRequests,
    };
  }

  decideTransportPartner(
    partnerId: string,
    input: { decision: TransportPartnerDecision; note: string },
    operatorId?: string,
    adminRole?: AdminRole | string,
  ) {
    const partner = this.transportPartners.get(partnerId);
    if (!partner) {
      throw new NotFoundException({
        code: 'TRANSPORT_PARTNER_NOT_FOUND',
        message: `Không tìm thấy đối tác vận tải ${partnerId}.`,
      });
    }

    const decision = input?.decision;
    if (decision !== 'APPROVED' && decision !== 'REJECTED' && decision !== 'SUSPENDED') {
      throw new BadRequestException({
        code: 'INVALID_PARTNER_DECISION',
        message: 'decision phải thuộc APPROVED | REJECTED | SUSPENDED.',
      });
    }

    const cleanNote = (input?.note ?? '').trim();
    if (cleanNote.length < 3) {
      throw new BadRequestException({
        code: 'PARTNER_DECISION_NOTE_REQUIRED',
        message: 'Ghi chú thẩm định pháp lý NĐ 158/2024 là bắt buộc (tối thiểu 3 ký tự).',
      });
    }

    if (decision === 'APPROVED') {
      if (partner.yellowPlateCount <= 0) {
        throw new BadRequestException({
          code: 'ND158_YELLOW_PLATE_REQUIRED',
          message:
            'Không thể phê duyệt đối tác vận tải chưa có xe biển số vàng hợp lệ (NĐ 158/2024).',
        });
      }
      if (partner.contractBadgeValidCount <= 0) {
        throw new BadRequestException({
          code: 'ND158_CONTRACT_BADGE_REQUIRED',
          message:
            'Không thể phê duyệt đối tác vận tải chưa có phù hiệu xe hợp đồng còn hiệu lực (NĐ 158/2024).',
        });
      }
      const licenseExpiryMs = new Date(partner.transportLicenseExpiresAt).getTime();
      if (!Number.isFinite(licenseExpiryMs) || licenseExpiryMs <= Date.now()) {
        throw new BadRequestException({
          code: 'ND158_TRANSPORT_LICENSE_EXPIRED',
          message:
            'Không thể phê duyệt đối tác vận tải có Giấy phép kinh doanh vận tải đã hết hạn (NĐ 158/2024).',
        });
      }
    }

    const updatedAt = new Date().toISOString();
    partner.status = decision;
    partner.reviewNote = cleanNote;
    partner.updatedAt = updatedAt;

    this.appendAdminPortalAudit({
      action: `ADMIN_TRANSPORT_PARTNER_${decision}`,
      operatorId: operatorId?.trim() || 'ops-review-014',
      operatorRole: this.resolveAdminRoleFallback(adminRole),
      targetId: partner.partnerId,
      reason: cleanNote,
    });

    return {
      partnerId: partner.partnerId,
      status: decision,
      updatedAt,
      note: cleanNote,
    };
  }

  private assertPositiveInteger(value: unknown, fieldName: string): number {
    if (typeof value !== 'number' || !Number.isInteger(value) || value <= 0) {
      throw new BadRequestException({
        code: 'INVALID_PROMOTION_INTEGER_FIELD',
        message: `${fieldName} phải là số nguyên dương (integer VND / count).`,
      });
    }
    return value;
  }

  private assertNonNegativeInteger(value: unknown, fieldName: string): number {
    if (typeof value !== 'number' || !Number.isInteger(value) || value < 0) {
      throw new BadRequestException({
        code: 'INVALID_PROMOTION_INTEGER_FIELD',
        message: `${fieldName} phải là số nguyên không âm (integer VND).`,
      });
    }
    return value;
  }

  private resolveAdminRoleFallback(role: AdminRole | string | undefined): AdminRole {
    if (role && Object.values(AdminRole).includes(role as AdminRole)) {
      return role as AdminRole;
    }
    return AdminRole.OPS_REVIEWER;
  }

  getPiiRevealCountsByReason(): Record<string, number> {
    const out: Record<string, number> = {};
    for (const [k, v] of this.piiRevealCountByReason.entries()) {
      out[k] = v;
    }
    return out;
  }

  listSystemConfigs() {
    return this.systemConfigService.listAll();
  }

  updateSystemConfig(key: string, value: unknown, description?: string) {
    return this.systemConfigService.updateConfig(key, value, description);
  }

  listEkycQueue() {
    return this.ekycService.listVerifications().map((item) => {
      const user = this.authService.getUserById(item.userId);
      const license = this.ekycService.getLicenseByUserId(item.userId);
      return {
        verificationId: item.id,
        userId: item.userId,
        maskedFullName: maskFullName(user.fullName),
        maskedCccd: item.maskedCccd,
        maskedPhone: maskPhoneNumber(user.phoneNumber),
        nfcChipVerified: item.nfcChipVerified,
        enhancedReviewRequired: item.enhancedReviewRequired,
        vehicleValueCapVnd: item.vehicleValueCapVnd,
        duplicateBankFlagged: item.duplicateBankFlagged,
        slaDeadlineAt: item.slaDeadlineAt,
        livenessScore: item.livenessScore,
        licenseClass: license?.licenseClass ?? LicenseClass.B,
        isAutomaticOnly: license?.isAutomaticOnly ?? false,
        vneidSellerVerified: item.vneidSellerVerified,
        status: item.reviewStatus,
        submittedAt: item.createdAt,
      };
    });
  }

  decideEkyc(verificationId: string, decision: 'APPROVED' | 'REJECTED', note?: string) {
    const rec = this.ekycService.decideVerification(verificationId, decision, note);
    const user = this.authService.getUserById(rec.userId);
    const license = this.ekycService.getLicenseByUserId(rec.userId);
    return {
      verificationId: rec.id,
      userId: rec.userId,
      maskedFullName: maskFullName(user.fullName),
      maskedCccd: rec.maskedCccd,
      maskedPhone: maskPhoneNumber(user.phoneNumber),
      nfcChipVerified: rec.nfcChipVerified,
      enhancedReviewRequired: rec.enhancedReviewRequired,
      vehicleValueCapVnd: rec.vehicleValueCapVnd,
      duplicateBankFlagged: rec.duplicateBankFlagged,
      slaDeadlineAt: rec.slaDeadlineAt,
      livenessScore: rec.livenessScore,
      licenseClass: license?.licenseClass ?? LicenseClass.B,
      isAutomaticOnly: license?.isAutomaticOnly ?? false,
      vneidSellerVerified: rec.vneidSellerVerified,
      status: rec.reviewStatus,
      submittedAt: rec.createdAt,
    };
  }

  listVehicleQueue() {
    return this.vehiclesService
      .listAllVehicles()
      .map((vehicle) => this.vehiclesService.toAdminQueueItem(vehicle));
  }

  decideVehicle(vehicleId: string, decision: 'APPROVED' | 'REJECTED') {
    const vehicle = this.vehiclesService.decideVehicleApproval(vehicleId, decision);
    return this.vehiclesService.toAdminQueueItem(vehicle);
  }

  listBookingsInspector() {
    return this.bookingsService.listBookings().map((booking) => {
      const contract = this.contractInsuranceService.getOptionalContract(booking.id);
      const policy = this.contractInsuranceService.getOptionalPolicy(booking.id);
      return {
        bookingId: booking.id,
        vehicleId: booking.vehicleId,
        status: booking.status,
        startAt: booking.startAt,
        endAt: booking.endAt,
        totalCustomerVnd: booking.totalCustomerVnd,
        contractStatus: contract
          ? contract.renterSigned && contract.ownerSigned
            ? 'SIGNED_BOTH'
            : 'ISSUED_PENDING_SIGN'
          : 'NOT_ISSUED',
        insuranceStatus: policy?.status ?? 'NOT_ISSUED',
        insuranceIssuanceMode: policy?.issuanceMode ?? 'NONE',
      };
    });
  }

  batchIssueInsurance(bookingIds: string[], insurerCode: string, batchReference?: string) {
    const windows = bookingIds.map((bookingId) => {
      const booking = this.bookingsService.getBookingById(bookingId);
      const drivers = this.bookingsService.listAuthorizedDrivers(bookingId).map((d) => d.userId);
      return {
        bookingId: booking.id,
        startAt: booking.startAt,
        endAt: booking.endAt,
        authorizedDriverIds: drivers.length > 0 ? drivers : [booking.renterId],
      };
    });
    return this.contractInsuranceService.batchIssuePolicies(windows, insurerCode, batchReference);
  }

  getLedgerReconciliation() {
    return this.ledgerService.getReconciliationReport();
  }

  exportLedgerReconciliation(format: 'csv' | 'json' = 'csv') {
    const report = this.ledgerService.getReconciliationReport();
    const filename = `drivo-ledger-reconciliation-${report.asOfDate}.${format}`;
    if (format === 'json') {
      return {
        format,
        filename,
        content: JSON.stringify(report, null, 2),
      };
    }

    const header = 'journalId,referenceType,referenceId,debitTotalVnd,creditTotalVnd,createdAt';
    const rows = report.journals.map(
      (j) =>
        `${j.journalId},${j.referenceType},${j.referenceId},${j.debitTotalVnd},${j.creditTotalVnd},${j.createdAt}`,
    );
    return {
      format,
      filename,
      content: [header, ...rows].join('\n'),
    };
  }

  getTaxReports(period?: string) {
    return this.taxEngineService.getTaxReport(period);
  }

  getTaxCertificate(ownerId: string, period?: string) {
    const owner = this.authService.getUserById(ownerId);
    const decryptedTaxId = this.authService.decryptTaxIdForJit(owner.id);
    return this.taxEngineService.generateTaxCertificate(ownerId, decryptedTaxId, period);
  }

  listDisputes() {
    return this.bookingsService.listDisputes().map((dispute) => {
      const evidenceItems = this.mediaService.listByBooking(dispute.bookingId).map((media) => ({
        mediaId: media.mediaId,
        checkpointCode: media.checkpointCode,
        sha256Hash: media.sha256Hash,
        serverTimestamp: media.serverTimestamp,
        isMockedGps: media.isMockedGps,
        wormProtected: media.wormRetentionEnabled,
      }));
      return {
        ...dispute,
        evidenceItems,
      };
    });
  }

  resolveDispute(
    disputeId: string,
    awardedOwnerVnd: number,
    resolutionNote: string,
    lossOfUseDays = 0,
  ) {
    return this.bookingsService.resolveDispute(
      disputeId,
      awardedOwnerVnd,
      resolutionNote,
      lossOfUseDays,
    );
  }

  listSosAlerts() {
    return this.bookingsService.listSosAlerts();
  }

  getPoliceEvidencePack(bookingId: string) {
    const booking = this.bookingsService.getBookingById(bookingId);
    const renter = this.authService.getUserById(booking.renterId);
    const contract = this.contractInsuranceService.getOptionalContract(booking.id);
    const evidenceHashes = this.mediaService.listByBooking(booking.id).map((m) => m.sha256Hash);

    return {
      bookingId: booking.id,
      generatedAt: new Date().toISOString(),
      legalBasis: 'Điều 174 & Điều 175 Bộ luật Hình sự 2015 (sửa đổi 2017)',
      remoteEngineCutoffAllowed: false as const,
      renterAccountLocked: renter.isLockedForSop,
      contractNumber: contract?.contractNumber ?? `DRIVO-EC-${booking.id.slice(0, 8).toUpperCase()}`,
      evidenceHashes,
    };
  }

  listBlacklist(): readonly BlacklistEntryRecord[] {
    return [...this.blacklist];
  }

  addBlacklistEntry(input: {
    entityType: 'USER' | 'BANK_ACCOUNT' | 'DEVICE_FINGERPRINT' | 'PHONE';
    entityValue: string;
    reason: string;
  }): BlacklistEntryRecord {
    if (!input.entityValue?.trim() || !input.reason?.trim()) {
      throw new BadRequestException({
        code: 'INVALID_BLACKLIST_ENTRY',
        message: 'entityValue and reason are required.',
      });
    }
    const fieldTypeForHash =
      input.entityType === 'BANK_ACCOUNT'
        ? SensitivePiiFieldType.BANK_ACCOUNT_NUMBER
        : SensitivePiiFieldType.CCCD_NUMBER;
    const entry: BlacklistEntryRecord = {
      id: randomUUID(),
      entityType: input.entityType,
      maskedValue: maskIdentifier(input.entityValue, 3, 4),
      rawValueHash: this.kmsEncryption.computeBlindIndex(input.entityValue.trim(), fieldTypeForHash),
      reason: input.reason.trim(),
      createdAt: new Date().toISOString(),
    };
    this.blacklist.push(entry);
    return entry;
  }

  runVehicleExpiryScan(asOfDate?: Date) {
    return this.vehiclesService.runDocumentExpiryScan(asOfDate);
  }

  runSettlement24hScan(now?: Date) {
    return this.bookingsService.runSettlement24hScan(now);
  }

  runOverdueSopScan(now?: Date) {
    return this.bookingsService.runOverdueSopScan(now);
  }

  revealPiiJit(
    operatorId: string,
    operatorRole: AdminRole | string | undefined,
    input: {
      entityType: PiiAccessEntityType;
      entityId: string;
      fieldName: PiiAccessFieldName;
      reasonCode?: PiiAccessReasonCode | string;
      ticketId?: string;
      reason: string;
    },
  ) {
    const validatedRole = this.assertValidAdminRole(operatorRole);
    const validatedReasonCode = this.assertValidReasonCode(input.reasonCode);
    const validatedTicketId = this.assertValidTicketId(input.ticketId);
    const minReasonLength = this.systemConfigService.getInteger(
      'observability.pii_reveal_min_reason_length',
    );

    if (!input.reason || input.reason.trim().length < minReasonLength) {
      throw new BadRequestException({
        code: 'PII_REVEAL_REASON_TOO_SHORT',
        message: `A documented business reason (>= ${minReasonLength} characters) is mandatory for JIT PII reveal.`,
      });
    }

    let revealedValue: string | null = null;
    if (input.entityType === 'VEHICLE' && input.fieldName === 'LICENSE_PLATE') {
      revealedValue = this.vehiclesService.getVehicleById(input.entityId).licensePlate;
    } else if (input.entityType === 'EKYC') {
      const ekyc = this.ekycService
        .listVerifications()
        .find((item) => item.id === input.entityId || item.userId === input.entityId);
      if (!ekyc) {
        throw new NotFoundException({ code: 'EKYC_NOT_FOUND', message: 'eKYC record not found.' });
      }
      const user = this.authService.getUserById(ekyc.userId);
      if (input.fieldName === 'CCCD_NUMBER') {
        revealedValue = this.ekycService.decryptCccdForJit(ekyc.id) ?? 'N/A';
      } else if (input.fieldName === 'GPLX_NUMBER') {
        revealedValue = this.ekycService.decryptLicenseNumberForJit(ekyc.userId) ?? 'N/A';
      } else if (input.fieldName === 'PASSPORT_NUMBER') {
        revealedValue = this.passportIcaoService?.decryptPassportNumberForJit(ekyc.userId) ?? 'N/A';
      } else if (input.fieldName === 'TAX_ID_MST') {
        revealedValue = this.authService.decryptTaxIdForJit(ekyc.userId) ?? 'N/A';
      } else if (input.fieldName === 'PHONE_NUMBER') {
        revealedValue = user.phoneNumber;
      } else if (input.fieldName === 'FULL_NAME') {
        revealedValue = user.fullName;
      } else if (input.fieldName === 'BANK_ACCOUNT') {
        revealedValue = this.authService.decryptBankAccountForJit(user.id) ?? 'N/A';
      }
    } else if (input.entityType === 'USER') {
      let authUser: ReturnType<AuthService['getUserById']> | null = null;
      try {
        authUser = this.authService.getUserById(input.entityId);
      } catch {
        authUser = null;
      }
      const overlay = this.directoryUserOverlays.get(input.entityId);
      if (!authUser && !overlay) {
        throw new NotFoundException({
          code: 'USER_NOT_FOUND',
          message: `User ${input.entityId} not found.`,
        });
      }

      if (input.fieldName === 'PHONE_NUMBER') {
        revealedValue = authUser?.phoneNumber ?? overlay?.rawPhone ?? 'N/A';
      } else if (input.fieldName === 'FULL_NAME') {
        revealedValue = authUser?.fullName ?? overlay?.rawFullName ?? 'N/A';
      } else if (input.fieldName === 'BANK_ACCOUNT') {
        revealedValue =
          (authUser ? this.authService.decryptBankAccountForJit(authUser.id) : null) ??
          overlay?.rawBankAccount ??
          'N/A';
      } else if (input.fieldName === 'TAX_ID_MST') {
        revealedValue =
          (authUser ? this.authService.decryptTaxIdForJit(authUser.id) : null) ??
          overlay?.rawTaxCode ??
          'N/A';
      } else if (input.fieldName === 'CCCD_NUMBER') {
        revealedValue =
          (authUser ? this.ekycService.decryptCccdForJit(authUser.id) : null) ??
          overlay?.rawIdNumber ??
          'N/A';
      } else if (input.fieldName === 'GPLX_NUMBER') {
        revealedValue =
          (authUser ? this.ekycService.decryptLicenseNumberForJit(authUser.id) : null) ?? 'N/A';
      } else if (input.fieldName === 'PASSPORT_NUMBER') {
        revealedValue =
          (authUser ? this.passportIcaoService?.decryptPassportNumberForJit(authUser.id) : null) ??
          'N/A';
      }
    } else if (input.entityType === 'B2B_ACCOUNT') {
      const secrets = this.b2bAccountSecrets.get(input.entityId);
      if (!secrets) {
        throw new NotFoundException({
          code: 'B2B_ACCOUNT_NOT_FOUND',
          message: `B2B corporate account ${input.entityId} not found.`,
        });
      }
      if (input.fieldName === 'TAX_ID_MST') {
        revealedValue = secrets.taxCode;
      } else if (input.fieldName === 'FULL_NAME') {
        revealedValue = secrets.legalRepresentative;
      } else if (input.fieldName === 'PHONE_NUMBER') {
        revealedValue = secrets.contactPhone;
      }
    } else if (input.entityType === 'BOOKING') {
      const booking = this.bookingsService.getBookingById(input.entityId);
      const renter = this.authService.getUserById(booking.renterId);
      if (input.fieldName === 'PHONE_NUMBER') {
        revealedValue = renter.phoneNumber;
      } else if (input.fieldName === 'FULL_NAME') {
        revealedValue = renter.fullName;
      }
    }

    if (revealedValue === null) {
      throw new BadRequestException({
        code: 'UNSUPPORTED_PII_FIELD',
        message: `Field ${input.fieldName} is not supported for entity ${input.entityType}.`,
      });
    }

    const expiresInSeconds = this.systemConfigService.getInteger('ttl.pii_reveal_seconds');
    const expiresAt = new Date(Date.now() + expiresInSeconds * 1000).toISOString();

    const auditEntry = this.piiAccessAuditService.append({
      operatorId,
      operatorRole: validatedRole,
      entityType: input.entityType,
      entityId: input.entityId,
      fieldName: input.fieldName,
      reasonCode: validatedReasonCode,
      ticketId: validatedTicketId,
      reason: input.reason.trim(),
      expiresAt,
    });

    this.piiRevealCountByReason.set(
      validatedReasonCode,
      (this.piiRevealCountByReason.get(validatedReasonCode) ?? 0) + 1,
    );

    return {
      auditId: auditEntry.auditId,
      entityType: auditEntry.entityType,
      entityId: auditEntry.entityId,
      fieldName: auditEntry.fieldName,
      reasonCode: auditEntry.reasonCode,
      ticketId: auditEntry.ticketId,
      revealedValue,
      expiresInSeconds,
      expiresAt,
      appendOnly: true as const,
      loggedAt: auditEntry.loggedAt,
    };
  }

  revealEmergencyPhoneJit(
    operatorId: string,
    operatorRole: AdminRole | string | undefined,
    bookingId: string,
    input: {
      targetParty: 'RENTER' | 'OWNER';
      reasonCode?: PiiAccessReasonCode | string;
      ticketId?: string;
      reason: string;
    },
  ) {
    const validatedRole = this.assertValidAdminRole(operatorRole);
    const validatedReasonCode = this.assertValidReasonCode(input.reasonCode);
    const validatedTicketId = this.assertValidTicketId(input.ticketId);
    const minReasonLength = this.systemConfigService.getInteger(
      'observability.pii_reveal_min_reason_length',
    );
    if (!input.reason || input.reason.trim().length < minReasonLength) {
      throw new BadRequestException({
        code: 'PII_REVEAL_REASON_TOO_SHORT',
        message: `A documented business reason (>= ${minReasonLength} characters) is mandatory for emergency phone reveal.`,
      });
    }
    if (input.targetParty !== 'RENTER' && input.targetParty !== 'OWNER') {
      throw new BadRequestException({
        code: 'INVALID_EMERGENCY_TARGET_PARTY',
        message: 'targetParty must be RENTER or OWNER.',
      });
    }

    const booking = this.bookingsService.getBookingById(bookingId);
    const targetUserId = input.targetParty === 'RENTER' ? booking.renterId : booking.ownerId;
    const targetUser = this.authService.getUserById(targetUserId);
    const expiresInSeconds = this.systemConfigService.getInteger('ttl.pii_reveal_seconds');
    const expiresAt = new Date(Date.now() + expiresInSeconds * 1000).toISOString();

    const auditEntry = this.piiAccessAuditService.append({
      operatorId,
      operatorRole: validatedRole,
      entityType: 'BOOKING',
      entityId: booking.id,
      fieldName: 'PHONE_NUMBER',
      reasonCode: validatedReasonCode,
      ticketId: validatedTicketId,
      reason: `[EMERGENCY_${input.targetParty}] ${input.reason.trim()}`,
      expiresAt,
    });

    this.piiRevealCountByReason.set(
      validatedReasonCode,
      (this.piiRevealCountByReason.get(validatedReasonCode) ?? 0) + 1,
    );

    return {
      auditId: auditEntry.auditId,
      bookingId: booking.id,
      targetParty: input.targetParty,
      reasonCode: auditEntry.reasonCode,
      ticketId: auditEntry.ticketId,
      phoneNumber: targetUser.phoneNumber,
      expiresInSeconds,
      expiresAt,
      appendOnly: true as const,
      loggedAt: auditEntry.loggedAt,
    };
  }

  deletePiiAuditLog(auditId: string): never {
    return this.piiAccessAuditService.deleteAuditLog(auditId);
  }

  listPiiAuditLogs(): readonly PiiRevealAuditRecord[] {
    return this.piiAccessAuditService.listAll();
  }

  private assertValidAdminRole(role: AdminRole | string | undefined): AdminRole {
    if (!role || !Object.values(AdminRole).includes(role as AdminRole)) {
      throw new ForbiddenException({
        code: 'ADMIN_ROLE_REQUIRED_FOR_PII_REVEAL',
        message: 'Valid x-admin-role header is strictly required for JIT PII reveal.',
      });
    }
    return role as AdminRole;
  }

  private assertValidReasonCode(
    reasonCode: PiiAccessReasonCode | string | undefined,
  ): PiiAccessReasonCode {
    if (
      !reasonCode ||
      !Object.values(PiiAccessReasonCode).includes(reasonCode as PiiAccessReasonCode)
    ) {
      throw new BadRequestException({
        code: 'PII_REVEAL_INVALID_REASON_CODE',
        message: `Mandatory reasonCode must be one of: ${Object.values(PiiAccessReasonCode).join(', ')}.`,
      });
    }
    return reasonCode as PiiAccessReasonCode;
  }

  private assertValidTicketId(ticketId: string | undefined): string {
    const clean = ticketId?.trim() ?? '';
    if (clean.length < 3) {
      throw new BadRequestException({
        code: 'PII_REVEAL_TICKET_ID_REQUIRED',
        message: 'A non-empty ticketId reference is strictly required for JIT PII reveal.',
      });
    }
    return clean;
  }
}
