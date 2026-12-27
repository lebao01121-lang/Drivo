import type { AdminRole } from './rbac';
import type { OpenApiPiiEntityType, OpenApiPiiReasonCode, PiiFieldType } from './pii';

export type DataSourceMode = 'live' | 'offline_preview';

export interface ApiResult<T> {
  data: T;
  source: DataSourceMode;
  error?: string;
}

export type CityCode = 'SGN' | 'HAN' | 'DAD' | 'CXR' | 'PQC';

export type RentalPackageType =
  | 'DAILY'
  | 'HOURLY_4H_8H_KEYLESS'
  | 'PACKAGE_12H_STAFFED'
  | 'MONTHLY_SIMPLE';

export type OpenApiConfigValueType = 'NUMBER' | 'INTEGER' | 'BOOLEAN' | 'STRING' | 'JSON';

export type OpenApiConfigCategory =
  | 'TAX'
  | 'PRICING'
  | 'RESERVE'
  | 'CANCELLATION'
  | 'SURCHARGE'
  | 'ELIGIBILITY'
  | 'TTL'
  | 'EV'
  | 'FINES';

export interface SystemConfigItem {
  key: string;
  label: string;
  value: number;
  valueType: OpenApiConfigValueType;
  category: OpenApiConfigCategory;
  unit: string;
  min: number;
  max: number;
  step: number;
  description: string;
  isPublic?: boolean;
  updatedAt: string;
  updatedBy?: string;
}

export type BookingStatus =
  | 'PENDING_PAYMENT'
  | 'PENDING_APPROVAL'
  | 'CONFIRMED'
  | 'AWAITING_FINAL_PAYMENT'
  | 'READY_FOR_HANDOVER'
  | 'IN_PROGRESS'
  | 'OVERDUE'
  | 'ACCIDENT_IMPOUNDED'
  | 'SETTLEMENT_WINDOW_24H'
  | 'DISPUTED'
  | 'COMPLETED'
  | 'CANCELLED';

export type LicenseClass =
  | 'B'
  | 'C1'
  | 'C'
  | 'D1'
  | 'D2'
  | 'D'
  | 'B1_AT'
  | 'B2'
  | 'LEGACY_C'
  | 'LEGACY_D'
  | 'LEGACY_E';

export type EkycDecisionStatus = 'PENDING_REVIEW' | 'APPROVED' | 'REJECTED';

export interface EkycQueueItem {
  verificationId: string;
  userId: string;
  roleIntent: 'RENTER' | 'SECONDARY_DRIVER' | 'OWNER_VNEID';
  maskedFullName: string;
  maskedCccd: string;
  maskedPhone: string;
  maskedGplx: string;
  maskedBankAccount?: string;
  nfcChipVerified: boolean;
  fallbackInPerson: boolean;
  nonNfcVehicleValueCapVnd: number | null;
  livenessScore: number;
  firstAttemptSuccess: boolean;
  vneidSellerVerified: boolean;
  duplicateBankAccountFlag: boolean;
  duplicateBankConflictUserIds: string[];
  slaDeadlineAt: string;
  licenseClass: LicenseClass;
  isLegacyLicense: boolean;
  isAutomaticOnly: boolean;
  licenseExpiryDate: string;
  holderAge: number;
  drivingTenureYears: number;
  br01Flags: Array<{
    code: string;
    severity: 'PASS' | 'WARN' | 'BLOCK';
    message: string;
  }>;
  allowedTransmissions: Array<'AT' | 'MT'>;
  status: EkycDecisionStatus;
  submittedAt: string;
  reviewerNote?: string;
}

export type VehicleOwnershipType = 'PERSONAL' | 'MORTGAGED' | 'AUTHORIZED' | 'CORPORATE';

export type VehicleReviewStatus = 'PENDING_REVIEW' | 'APPROVED' | 'REJECTED';

export interface DocExpiryReminderLog {
  id: string;
  docType: 'INSPECTION' | 'TNDS_INSURANCE';
  thresholdDays: 30 | 15 | 7 | 0;
  channel: 'PUSH_AND_SMS' | 'AUTO_HIDE_JOB';
  sentAt: string;
  summary: string;
}

export interface VehicleDocQueueItem {
  vehicleId: string;
  ownerId: string;
  ownerNameMasked: string;
  ownerPhoneMasked: string;
  organizationName: string | null;
  title: string;
  year: number;
  seats: number;
  transmission: 'AT' | 'MT';
  fuelType: 'GASOLINE' | 'DIESEL' | 'HYBRID' | 'EV';
  batteryCapacityKwh: number | null;
  maskedLicensePlate: string;
  district: string;
  ownershipType: VehicleOwnershipType;
  ownershipDocSummary: string;
  bankConsentValid: boolean | null;
  inspectionExpiresAt: string;
  tndsExpiresAt: string;
  autoHidden: boolean;
  autoHideReason: string | null;
  expiryReminderLogs: DocExpiryReminderLog[];
  calendarHealthScore: number;
  cancellationRate30d: number;
  offPlatformBlocks30d: number;
  instantBookEligible: boolean;
  firstInspectionCompleted: boolean;
  status: VehicleReviewStatus;
  submittedAt: string;
}

export type InsuranceIssuanceStatus =
  | 'ISSUED_API'
  | 'ISSUED_BATCH_MANUAL'
  | 'PENDING_BATCH_ISSUE'
  | 'NOT_REQUIRED_YET';

export type EContractStatus = 'NOT_GENERATED' | 'AWAITING_SIGNATURE' | 'SIGNED_CA';

export interface AdminBookingItem {
  bookingId: string;
  vehicleId: string;
  vehicleTitle: string;
  maskedLicensePlate: string;
  renterId: string;
  renterNameMasked: string;
  renterPhoneMasked: string;
  ownerId: string;
  ownerNameMasked: string;
  secondaryDriverCount: number;
  status: BookingStatus;
  instantBook: boolean;
  startAt: string;
  endAt: string;
  totalCustomerVnd: number;
  securityDepositVnd: number;
  paidRentalVnd: number;
  paidDepositVnd: number;
  eContractStatus: EContractStatus;
  eContractCode: string | null;
  insuranceStatus: InsuranceIssuanceStatus;
  insuranceProvider: string;
  insurancePolicyNumber: string | null;
  insuranceIssuedAt: string | null;
  lastTransitionReason: string;
  updatedAt: string;
}

export interface LedgerJournalSummary {
  journalId: string;
  referenceType: string;
  referenceId: string;
  bookingState: string;
  ownerNameMasked: string;
  ownerTier: 'NEW' | 'TRUSTED';
  rentalAmountVnd: number;
  deliveryAmountVnd: number;
  debitTotalVnd: number;
  creditTotalVnd: number;
  pspStatementAmountVnd: number;
  pspTransactionRef: string;
  reconciliationStatus: 'MATCHED' | 'VARIANCE_REVIEW' | 'HOLD_24H_WINDOW';
  payoutStatus: 'SCHEDULED_T_PLUS_1' | 'PAID_BY_PSP' | 'ON_HOLD';
  createdAt: string;
}

export interface LedgerReconciliationReport {
  asOfDate: string;
  totalDebitsVnd: number;
  totalCreditsVnd: number;
  balanced: boolean;
  pspStatementTotalVnd: number;
  varianceVnd: number;
  pendingEarningsTotalVnd: number;
  rollingReserveTotalVnd: number;
  journals: LedgerJournalSummary[];
}

export interface OwnerReconciliationBalance {
  ownerId: string;
  ownerNameMasked: string;
  maskedTaxId: string;
  maskedBankAccount: string;
  bankName: string;
  ownerTier: 'NEW' | 'TRUSTED';
  bankChangeLockedUntil: string | null;
  pending_earnings: number;
  reconciliation_balance: number;
  rolling_reserve_held: number;
  negative_balance_offset: number;
  holiday_commitment_deposit: number;
  holidayCalendarUnlocked: boolean;
}

export interface TaxReportSummary {
  period: string;
  totalOwnerGrossVnd: number;
  totalVatWithheldVnd: number;
  totalPitWithheldVnd: number;
  totalTaxWithheldVnd: number;
  adjustmentCount: number;
}

export interface TaxCertificateRecord {
  certificateNumber: string;
  bookingCode: string;
  ownerId: string;
  ownerNameMasked: string;
  maskedTaxId: string;
  period: string;
  rentalAmountVnd: number;
  deliveryAmountVnd: number;
  refundAdjustmentBaseVnd: number;
  ownerGrossVnd: number;
  vatWithheldVnd: number;
  pitWithheldVnd: number;
  totalTaxWithheldVnd: number;
  eInvoiceNumber?: string;
  platformFeeVnd?: number;
  status: 'WITHHELD' | 'ADJUSTED_REFUND' | 'DECLARED_TO_TAX_AUTHORITY';
  issuedAt: string;
}

export interface WormEvidenceItem {
  mediaId: string;
  checkpointCode: string;
  checkpointLabel: string;
  stage: 'CHECK_IN' | 'CHECK_OUT';
  sha256Hash: string;
  serverTimestamp: string;
  gpsLat: number;
  gpsLng: number;
  isMockedGps: boolean;
  wormProtected: boolean;
  odoReadingKm?: number;
  evSocPercent?: number;
  fuelBars?: string;
  damageFlag: boolean;
  damageNote?: string;
}

export type AppealStatus = 'NONE' | 'APPEAL_SUBMITTED' | 'APPEAL_RESOLVED';

export interface DisputeCase {
  disputeId: string;
  bookingId: string;
  bookingState: 'DISPUTED' | 'SETTLEMENT_WINDOW_24H' | 'ACCIDENT_IMPOUNDED';
  disputeType: 'EXTERIOR_SCRATCH' | 'UNDERBODY_HIDDEN_24H' | 'EV_SOC_MISMATCH' | 'LATE_RETURN_SURCHARGE';
  vehicleTitle: string;
  dailyBaseRateVnd: number;
  maskedLicensePlate: string;
  renterNameMasked: string;
  renterPhoneMasked: string;
  ownerNameMasked: string;
  frozenDepositVnd: number;
  claimedAmountVnd: number;
  estimatedDowntimeDays: number;
  slaDeadline: string;
  appealStatus: AppealStatus;
  appealDeadlineAt: string | null;
  appealNote: string | null;
  status: 'OPEN' | 'UNDER_REVIEW' | 'RESOLVED';
  resolutionSummary?: string;
  createdAt: string;
  evidenceItems: WormEvidenceItem[];
}

export type EscalationLevel = 'L1' | 'L2' | 'L3' | 'L4';

export interface SosAlertItem {
  alertId: string;
  bookingId: string;
  incidentType: 'OVERDUE_NO_CONTACT' | 'MAJOR_ACCIDENT' | 'BREAKDOWN' | 'POLICE_IMPOUND';
  bookingState: 'OVERDUE' | 'ACCIDENT_IMPOUNDED' | 'IN_PROGRESS';
  escalationLevel: EscalationLevel;
  overdueMinutes: number;
  vehicleTitle: string;
  maskedLicensePlate: string;
  renterNameMasked: string;
  renterPhoneMasked: string;
  ekycVerificationRef: string;
  eContractRef: string;
  wormEvidenceCount: number;
  latitude: number;
  longitude: number;
  locationZone: string;
  sopStepLabel: string;
  status: 'OPEN' | 'DISPATCHED' | 'RESOLVED';
  createdAt: string;
}

export interface TrafficFineCase {
  fineId: string;
  authorityNoticeCode: string;
  vehicleId: string;
  vehicleTitle: string;
  maskedLicensePlate: string;
  violationAt: string;
  violationLocation: string;
  violationSummary: string;
  fineAmountVnd: number;
  matchedBookingId: string | null;
  bookingWindowStart: string | null;
  bookingWindowEnd: string | null;
  renterNameMasked: string | null;
  renterPhoneMasked: string | null;
  fineHoldHeldVnd: number;
  explanationDossierCode: string | null;
  retentionUntil: string;
  status: 'MATCHED' | 'UNMATCHED' | 'EXPLANATION_GENERATED' | 'SETTLED';
  submittedAt: string;
}

export type BlacklistTargetType = 'USER' | 'DEVICE_FINGERPRINT' | 'BANK_ACCOUNT' | 'VEHICLE';

export interface BlacklistEntry {
  entryId: string;
  targetType: BlacklistTargetType;
  targetId: string;
  maskedIdentifier: string;
  piiFieldType: PiiFieldType;
  linkedUserIds: string[];
  riskCategory: 'DUPLICATE_BANK_ACCOUNT' | 'SUSPECTED_THEFT_OVERDUE' | 'FORGED_EKYC' | 'REPEATED_OFF_PLATFORM';
  reason: string;
  active: boolean;
  createdBy: string;
  createdAt: string;
  revokedAt: string | null;
}

export type FeatureWave =
  | 'MVP'
  | 'WAVE_1'
  | 'WAVE_2_GATE1'
  | 'WAVE_3_TRUST'
  | 'CIRCUIT_BREAKER'
  | 'V20_PRECONDITION';

export interface FeatureFlagItem {
  key: string;
  label: string;
  wave: FeatureWave;
  enabled: boolean;
  description: string;
  gateNote?: string;
  updatedAt: string;
}

export interface SpkiPinConfig {
  primaryPinSha256: string;
  backupPinSha256: string;
  rotationEffectiveAt: string;
  enforcePinning: boolean;
  updatedAt: string;
}

export interface FeatureFlagsPayload {
  flags: FeatureFlagItem[];
  trustScoreMode: 'SHADOW_MODE' | 'LIVE_MODE';
  fineSupportLossRatio: number;
  spkiPins: SpkiPinConfig;
}

/* Phase 2 V1.5 Admin Governance Types */
export interface CityUnitEconomics {
  cityCode: CityCode;
  cityName: string;
  activeGateFlag: string;
  activeVehicles: number;
  monthlyTrips: number;
  gmvVnd: number;
  cm1Vnd: number;
  cm1Percent: number;
  promoSpendVnd: number;
  cm2Vnd: number;
  fineSupportLossRatio: number;
  fineSupportCircuitBreakerOpen: boolean;
  promoFraudRate: number;
  gpsL3FalseAlarmRate: number;
  repeat90dRate: number;
  ownerCancelRate: number;
  disputeRate: number;
  nps: number;
}

export interface UnitEconomicsReport {
  asOfTimestamp: string;
  gate2Targets: {
    minCm1Percent: number;
    minCm2Vnd: number;
    fineSupportWarningRatio: number;
    fineSupportBreakerRatio: number;
    maxPromoFraudRate: number;
    maxGpsL3FalseAlarmRate: number;
  };
  overall: {
    totalGmvVnd: number;
    cm1Percent: number;
    cm2Vnd: number;
    fineSupportLossRatio: number;
    circuitBreakerTripped: boolean;
    promoFraudRate: number;
    gpsL3FalseAlarmRate: number;
  };
  cities: CityUnitEconomics[];
}

export interface AntiFraudCluster {
  clusterId: string;
  cityCode: CityCode;
  signalType:
    | 'SHARED_DEVICE_FINGERPRINT'
    | 'SHARED_IP_SUBNET'
    | 'SHARED_BANK_CARD_HASH'
    | 'CIRCULAR_RENTER_OWNER';
  riskScore: number;
  sharedSignalHash: string;
  linkedMembers: Array<{
    userId: string;
    role: 'RENTER' | 'OWNER';
    maskedName: string;
    maskedPhone: string;
    maskedCccd: string;
  }>;
  flaggedPromoVnd: number;
  pendingReferralRewardVnd: number;
  detectedAt: string;
  summary: string;
  status: 'OPEN' | 'APPROVED_RELEASE' | 'CLAWED_BACK';
}

export interface TrustScoreAppealItem {
  appealId: string;
  userId: string;
  maskedName: string;
  maskedPhone: string;
  currentTier: 'S' | 'A' | 'B' | 'C';
  scorePoints: number;
  completedTrips: number;
  onTimeRate: number;
  disputeCount: number;
  appealReason: string;
  submittedAt: string;
  status: 'PENDING_HUMAN_REVIEW' | 'UPHELD' | 'ADJUSTED';
}

export interface TrustScoreGovernancePayload {
  mode: 'SHADOW_MODE' | 'LIVE_MODE';
  operatingDaysCompleted: number;
  minOperatingDaysForLive: number;
  tierDistribution: Array<{
    tier: 'S' | 'A' | 'B' | 'C';
    userCount: number;
    depositMultiplierLabel: string;
    maxVehicleValueCapVnd: number;
  }>;
  appeals: TrustScoreAppealItem[];
}

export interface GpsSecurityDeviceItem {
  deviceId: string;
  vehicleId: string;
  bookingId: string;
  cityCode: CityCode;
  vehicleTitle: string;
  maskedLicensePlate: string;
  renterNameMasked: string;
  renterPhoneMasked: string;
  ownerRefreshMode: 'COARSE_15_30M' | 'REALTIME_WS_L3_PLUS';
  latitude: number;
  longitude: number;
  locationZone: string;
  speedKmh: number;
  batteryVolts: number;
  signalDbm: number;
  theftRiskScore: number;
  sopLevel: EscalationLevel;
  falseAlarmResponse: 'NONE' | 'BASEMENT_PARKING' | 'CAR_WASH_MAINTENANCE';
  falseAlarmLoggedAt: string | null;
  remoteEngineCutoffAllowed: false;
  lastPacketAt: string;
}

export interface PiiRevealClientRequest {
  entityType: OpenApiPiiEntityType;
  entityId: string;
  fieldName: PiiFieldType;
  reasonCode?: OpenApiPiiReasonCode;
  reasonCategory: string;
  reasonDetail: string;
  ticketId?: string;
  ticketRef?: string;
  operatorRole: AdminRole;
  operatorId: string;
  operatorName: string;
}

export interface PiiRevealClientResponse {
  auditId: string;
  entityType: OpenApiPiiEntityType;
  entityId: string;
  fieldName: PiiFieldType;
  reasonCode: OpenApiPiiReasonCode;
  ticketId: string;
  revealedValue: string;
  expiresInSeconds: number;
  expiresAt: string;
  loggedAt: string;
}

export interface PiiAuditLogEntry {
  auditId: string;
  operatorId: string;
  operatorName: string;
  operatorRole: AdminRole;
  entityType: OpenApiPiiEntityType;
  entityId: string;
  fieldName: PiiFieldType;
  reasonCode?: OpenApiPiiReasonCode;
  ticketId?: string;
  reason: string;
  loggedAt: string;
  source: DataSourceMode;
}

export type B2bVatSupplierType =
  | 'LEGAL_ENTITY_FLEET'
  | 'HOUSEHOLD_BUSINESS_VAT'
  | 'APPROVED_RESELLER_MODEL'
  | 'INDIVIDUAL_P2P_NO_VAT';

/* Sprint 9, V1.5 & V2.0 Marketplace SEO Types */
export interface SeoDistrict {
  slug: string;
  cityCode?: CityCode;
  name: string;
  shortName: string;
  highlight: string;
  seoDescription: string;
  pickupHotspots: string[];
  availableCount: number;
  minDailyAllInVnd: number;
}

export interface SeoModel {
  slug: string;
  name: string;
  brand: string;
  segment: string;
  seats: number;
  transmission: 'AT' | 'MT';
  fuelType: 'GASOLINE' | 'DIESEL' | 'HYBRID' | 'EV';
  batteryCapacityKwh: number | null;
  licenseRequirementNote: string;
  minDailyAllInVnd: number;
  typicalDailyBaseVnd: number;
  seoDescription: string;
  highlights: string[];
}

export interface SeoVehicleCard {
  vehicleId: string;
  title: string;
  cityCode: CityCode;
  modelSlug: string;
  districtSlug: string;
  districtLabel: string;
  segment: 'STANDARD' | 'LUXURY';
  year: number;
  seats: number;
  transmission: 'AT' | 'MT';
  fuelType: 'GASOLINE' | 'DIESEL' | 'HYBRID' | 'EV';
  batteryCapacityKwh: number | null;
  evRangeKm: number | null;
  evChargingPort: 'CCS2_DC_AC' | 'TYPE2_AC' | null;
  ownerChargingPolicy: string | null;
  dailyBaseRateVnd: number;
  dailyAllInVnd: number;
  standardDays: number;
  standardTripTotalVnd: number;
  hourly4hAllInVnd?: number | null;
  package12hAllInVnd: number | null;
  monthlyAllInVnd: number;
  securityDepositVnd: number;
  preAuthHoldMinVnd: number;
  preAuthHoldMaxVnd: number;
  instantBookEnabled: boolean;
  calendarHealthScore: number;
  isStaffedFleet: boolean;
  hasTier2Keyless?: boolean;
  hasActiveGps: boolean;
  hasDualGps?: boolean;
  zeroDepositOptIn: boolean;
  isP2pBlurred: boolean;
  blurRadiusMeters: number;
  displayLat: number;
  displayLng: number;
  deliveryAvailable: boolean;
  isB2bVatReady?: boolean;
  b2bSupplierType?: B2bVatSupplierType;
}

export interface LongTermRentalLeadRequest {
  fullName: string;
  phoneNumber: string;
  email?: string;
  district: string;
  preferredModel: string;
  durationMonths: string;
  customerType: 'INDIVIDUAL' | 'CORPORATE_VAT';
  notes?: string;
  consentBasicContact: boolean;
}

export interface LongTermRentalLeadResponse {
  leadId: string;
  status: 'RECEIVED';
  submittedAt: string;
  estimatedCallbackHours: number;
}

/* ============================================================================
 * Phase 3 V2.0 Types: WS 3 (Yellow-Plate Transport), WS 4 (B2B), WS 2 & 6 (SOC & Gate 3)
 * ============================================================================ */

export interface PassengerManifestItem {
  fullName: string;
  idOrPassport?: string;
  phone?: string;
}

export interface YellowPlateChauffeurListing {
  listingId: string;
  cityCode: CityCode;
  vehicleTitle: string;
  seats: number;
  segment: 'EXECUTIVE_SEDAN' | 'MPV_7' | 'VIP_LIMO_9' | 'BUS_16';
  plateNumber: string;
  plateColor: 'YELLOW';
  enterpriseName: string;
  transportLicenseNo: string;
  transportLicenseExpiresAt: string;
  contractBadgeNo: string;
  contractBadgeExpiresAt: string;
  commercialInspectionExpiresAt: string;
  passengerInsurancePolicy: string;
  driverId: string;
  driverName: string;
  driverLicenseClass: 'D1' | 'D2' | 'D' | 'B';
  driverExperienceYears: number;
  driverRating: number;
  continuousDrivingHoursUsed: number;
  dailyDrivingHoursUsed: number;
  maxContinuousHours: 4;
  maxDailyHours: 10;
  hourlyAllInVnd: number;
  fullDay8hAllInVnd: number;
  airportTransferAllInVnd: number;
  isB2bVatReady: true;
  b2bSupplierType: 'LEGAL_ENTITY_FLEET';
}

export interface ChauffeurBookingConfirmation {
  bookingId: string;
  contractCode: string;
  listingId: string;
  enterpriseName: string;
  transportLicenseNo: string;
  yellowPlate: string;
  contractBadgeNo: string;
  driverName: string;
  pickupLocation: string;
  dropoffLocation: string;
  departureAt: string;
  servicePackage: 'AIRPORT_TRANSFER' | 'CITY_8H' | 'INTERCITY_DAY';
  passengers: PassengerManifestItem[];
  totalAllInVnd: number;
  tgttPaymentRef: string;
  status: 'CONFIRMED_YELLOW_PLATE';
  createdAt: string;
}

export type EmptyLegDispatchMode = 'MANUAL_CONCIERGE_PILOT' | 'AUTO_MATCH';

export interface EmptyLegCorridorItem {
  corridorId: string;
  cityCode: CityCode;
  originLabel: string;
  destinationLabel: string;
  distanceKm: number;
  departureWindowStart: string;
  departureWindowEnd: string;
  bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY';
  dispatchMode: EmptyLegDispatchMode;
  vehicleTitle: string;
  seats: number;
  yellowPlate: string;
  enterpriseName: string;
  transportLicenseNo: string;
  contractBadgeNo: string;
  contractBadgeExpiresAt: string;
  driverName: string;
  driverContinuousHoursUsed: number;
  driverDailyHoursUsed: number;
  standardOutboundCharterVnd: number;
  emptyLegAllInVnd: number;
  discountPercent: number;
  status: 'AVAILABLE' | 'PENDING_OPS_APPROVAL' | 'BOOKED';
}

export type RfqEventType = 'WEDDING_CONVOY' | 'CORPORATE_SUMMIT' | 'MULTI_STOP_ROADSHOW' | 'AIRPORT_VIP_DELEGATION';

export interface RfqBidItem {
  bidId: string;
  rfqId: string;
  enterpriseName: string;
  transportLicenseNo: string;
  yellowPlates: string[];
  contractBadgeExpiresAt: string;
  fleetSummary: string;
  allInBidVnd: number;
  vatIncluded: boolean;
  driverShiftPlan: string;
  inclusions: string[];
  exclusions: string[];
  ttlExpiresAt: string;
  partnerScore: number;
  status: 'OPEN' | 'AWARDED' | 'EXPIRED';
}

export interface RfqEventRecord {
  rfqId: string;
  eventType: RfqEventType;
  cityCode: CityCode;
  title: string;
  eventDate: string;
  durationDays: number;
  vehicleCount: number;
  passengerCount: number;
  stops: string[];
  requireVatInvoice: boolean;
  status: 'BIDDING_OPEN' | 'AWARDED_TGTT' | 'EXPIRED';
  createdAt: string;
  bids: RfqBidItem[];
}

/* WS 4 — B2B Corporate Portal Types */
export type CorporateRole = 'COMPANY_ADMIN' | 'DEPT_APPROVER' | 'AUTHORIZED_EMPLOYEE';

export interface CorporateCostCenter {
  costCenterId: string;
  code: string;
  name: string;
  approverName: string;
  monthlyBudgetVnd: number;
  spentMtdVnd: number;
  activeTripsCount: number;
}

export interface CorporateAccountProfile {
  accountId: string;
  companyName: string;
  taxIdMst: string;
  businessLicenseGpkd: string;
  legalRepresentative: string;
  frameworkContractCode: string;
  frameworkValidUntil: string;
  billingCycle: 'MONTHLY' | 'QUARTERLY';
  creditLimitVnd: number;
  postpaidBalanceUsedVnd: number;
  guaranteeDepositVnd: number;
  guaranteeHeldAt: string;
  costCenters: CorporateCostCenter[];
}

export interface CorporateEmployeeDriver {
  employeeId: string;
  fullName: string;
  email: string;
  phoneMasked: string;
  role: CorporateRole;
  costCenterCode: string;
  costCenterName: string;
  ekycNfcStatus: 'VERIFIED_NFC' | 'PENDING_MOBILE_NFC' | 'EXPIRED';
  gplxStatus: 'VALID_AT_MT' | 'VALID_AT_ONLY' | 'PENDING_UPLOAD' | 'EXPIRED';
  licenseClass: string;
  inviteStatus: 'ACTIVE' | 'INVITED';
  inviteDeepLink?: string;
  totalCorporateTrips: number;
  lastTripAt: string | null;
}

export interface CorporateBookingItem {
  bookingId: string;
  serviceMode: 'SELF_DRIVE_LONG_TERM' | 'SELF_DRIVE_BUSINESS' | 'YELLOW_PLATE_CHAUFFEUR';
  cityCode: CityCode;
  vehicleTitle: string;
  supplierName: string;
  b2bSupplierType: B2bVatSupplierType;
  isB2bVatReady: boolean;
  costCenterCode: string;
  driverName: string;
  startDate: string;
  endDate: string;
  durationLabel: string;
  vatInvoiceRequested: boolean;
  totalAllInVnd: number;
  approvalStatus: 'PENDING_DEPT_APPROVAL' | 'APPROVED' | 'REJECTED';
  tripStatus: 'SCHEDULED' | 'IN_PROGRESS' | 'COMPLETED';
  createdAt: string;
}

export interface CorporateBillingStatement {
  statementId: string;
  periodLabel: string;
  cycle: 'MONTHLY' | 'QUARTERLY';
  tripCount: number;
  subtotalExclVatVnd: number;
  vatVnd: number;
  totalPayableVnd: number;
  dueDate: string;
  tgttTransferRef: string;
  bankAccountDest: string;
  reconciliationStatus: 'OPEN' | 'PAID_RECONCILED' | 'OVERDUE';
  paidAt: string | null;
}

export interface CorporateVatInvoiceItem {
  invoiceId: string;
  invoiceSerial: string;
  invoiceNumber: string;
  taxAuthorityCode: string;
  statementId: string;
  bookingRef: string;
  issuedAt: string;
  supplierName: string;
  supplierTaxId: string;
  supplierType: Exclude<B2bVatSupplierType, 'INDIVIDUAL_P2P_NO_VAT'>;
  buyerCompanyName: string;
  buyerTaxIdMst: string;
  subtotalVnd: number;
  vatRatePercent: number;
  vatAmountVnd: number;
  totalVnd: number;
  pdfReady: boolean;
  xmlReady: boolean;
}

/* WS 2 & 6 — Admin V2.0 SOC 24/7 & Gate 3 Scorecard Types */
export type SocIncidentStatus = 'OPEN' | 'ACKNOWLEDGED' | 'DISPATCHED_POLICE' | 'RESOLVED';

export type DualGpsAnomalyType =
  | 'PRIMARY_WIRE_CUT_SECONDARY_MOVING'
  | 'PRIMARY_SPOOFED_STATIONARY_SECONDARY_MOVING'
  | 'GSM_GPS_JAMMING_SIGNATURE'
  | 'BORDER_PORT_CHOPSHOP_GEOFENCE'
  | 'OVERDUE_HIGH_SPEED_NIGHT'
  | 'HEALTHY_DUAL_SYNC';

export interface DualGpsSocVehicleTicket {
  ticketId: string;
  bookingId: string;
  vehicleId: string;
  cityCode: CityCode;
  vehicleTitle: string;
  maskedLicensePlate: string;
  renterNameMasked: string;
  renterPhoneMasked: string;
  sopLevel: EscalationLevel;
  anomalyType: DualGpsAnomalyType;
  anomalySummary: string;
  primaryWired: {
    deviceId: string;
    powerConnected: boolean;
    accIgnitionOn: boolean;
    batteryVolts: number;
    speedKmh: number;
    gsmSignalDbm: number;
    latitude: number;
    longitude: number;
    lastPacketAt: string;
  };
  secondaryHiddenBattery: {
    deviceId: string;
    batteryPercent: number;
    motionDetected: boolean;
    speedKmh: number;
    highFreqWakeMode: boolean;
    latitude: number;
    longitude: number;
    installLocationPolicy: 'SOC_RESTRICTED_NEVER_EXPOSED_TO_RENTER';
    lastHeartbeatAt: string;
  };
  ownerPrivacyMode: 'COARSE_15_30M' | 'REALTIME_WS_L3_PLUS';
  remoteEngineCutoffAllowed: false;
  createdAt: string;
  slaDeadlineAt: string;
  slaTargetMs: 600000;
  status: SocIncidentStatus;
  acknowledgedAt: string | null;
  acknowledgedBy: string | null;
  acknowledgedSlaMs: number | null;
  fcmCriticalSent: boolean;
  smsVoiceFallbackSent: boolean;
}

export interface Gate3CityStatus {
  cityCode: CityCode;
  cityName: string;
  regionLabel: string;
  activeVehicles: number;
  monthlyTrips: number;
  cm1Percent: number;
  cm2Vnd: number;
  dualGpsCoverageRate: number;
  tier2KeylessVehicles: number;
  rescuePartnerName: string;
  rescueHotline: string;
  rescueActive247: boolean;
  avgRescueDispatchMinutes: number;
  activeGateFlag: string;
}

export interface Gate3ScorecardReport {
  asOfTimestamp: string;
  overallGate3Ready: boolean;
  targets: {
    minMonthlyTrips: 5000;
    maxBurnMultiple: 2.0;
    minCitiesPositiveCm1: 2;
    minTier2IotUnlockSla: 0.995;
    maxSocL4ResponseMinutes: 10;
    minMlLabeledTripsGate: 10000;
    targetDualGpsFleetCoverage: 0.3;
  };
  metrics: {
    monthlyTripsTotal: number;
    burnMultiple: number;
    citiesWithPositiveCm1: number;
    tier2IotUnlockSla: number;
    tier2FallbackBreakdown: {
      l1Ble4gRate: number;
      l2KeypadOtpRate: number;
      l3EmergencyKeyboxRate: number;
    };
    socL4P50ResponseMinutes: number;
    socL4P95ResponseMinutes: number;
    dualGpsFleetCoverageRate: number;
    internationalPassportBookingsMonth: number;
    b2bGmvShareRate: number;
  };
  trustScoreMlV2: {
    decisionMode: 'CHAMPION_CHALLENGER_SHADOW' | 'ACTIVE_DECISION';
    labeledCompletedTrips: number;
    minLabeledTripsRequired: 10000;
    activeDecisionBlockedByGate: boolean;
    championRuleV1Auc: number;
    challengerMlV2Auc: number;
    calibrationBrierScore: number;
    lawfulSignalsOnly: true;
    topReasonCodesSample: Array<{ code: string; labelVi: string; labelEn: string }>;
  };
  cities: Gate3CityStatus[];
}

/* ============================================================================
 * Admin Portal Completion — Auth 2FA, Users/Fleet/Staff, Promotions CM2 & B2B Transport
 * ============================================================================ */

export interface AdminAuthChallenge {
  challengeId: string;
  email: string;
  operatorId: string;
  operatorName: string;
  role: AdminRole;
  maskedDelivery: string;
  expiresInSeconds: number;
  devOtpPreview?: string;
}

export interface AdminAuthSession {
  sessionToken: string;
  expiresAt: string;
  operatorId: string;
  operatorName: string;
  email: string;
  role: AdminRole;
  auditId: string;
}

export interface AdminLogoutResult {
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
  cityCode: CityCode;
  status: AdminUserAccountStatus;
  ekycStatus: 'VERIFIED_NFC' | 'PENDING_REVIEW' | 'FALLBACK_IN_PERSON' | 'UNVERIFIED';
  vneidVerified: boolean;
  trustTier: 'S' | 'A' | 'B' | 'C';
  trustScore: number;
  completedTrips: number;
  activeVehiclesCount: number;
  disputeCount: number;
  riskFlags: string[];
  lastStatusReason?: string | null;
  createdAt: string;
  lastActiveAt: string;
}

export interface AdminFleetOrgRecord {
  orgId: string;
  orgName: string;
  maskedTaxCode: string;
  cityCode: CityCode;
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

export interface AdminUsersDirectorySummary {
  totalUsers: number;
  activeRenters: number;
  verifiedOwners: number;
  lockedAccounts: number;
  fleetOrganizations: number;
  adminOperators: number;
}

export interface AdminUsersDirectoryPayload {
  summary: AdminUsersDirectorySummary;
  users: AdminUserRecord[];
  fleetOrgs: AdminFleetOrgRecord[];
  staffMembers: AdminStaffRecord[];
}

export interface AdminUsersQueryFilters {
  role?: string;
  status?: string;
  city?: CityCode | '';
  q?: string;
}

export interface AdminUserStatusUpdateResult {
  userId: string;
  status: AdminUserAccountStatus;
  updatedAt: string;
  auditId: string;
  reason: string;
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
  applicableCities: CityCode[];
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
  lastToggleReason?: string | null;
}

export interface AdminCm2GuardrailSummary {
  currentPromoSpendRatioPct: number;
  maxPromoSpendRatioPct: number;
  activeCampaigns: number;
  totalRedeemedVnd: number;
  totalBudgetCapVnd: number;
  referralClawbackCount: number;
  status: 'HEALTHY' | 'WARNING' | 'BREACHED';
}

export interface AdminPromotionsPayload {
  cm2Guardrail: AdminCm2GuardrailSummary;
  campaigns: AdminPromotionCampaign[];
}

export interface CreateAdminPromotionInput {
  code: string;
  title: string;
  channel?: AdminPromotionChannel;
  discountType: AdminPromotionDiscountType;
  discountValue: number;
  maxDiscountVnd: number;
  minRentalDays: number;
  minOrderValueVnd?: number;
  applicableCities: CityCode[];
  budgetCapVnd: number;
  maxRedemptions: number;
  validFrom?: string;
  validUntil: string;
}

export interface ToggleAdminPromotionResult {
  code: string;
  status: 'ACTIVE' | 'PAUSED';
  updatedAt: string;
  reason: string;
}

export type TransportPartnerDecision = 'APPROVED' | 'REJECTED' | 'SUSPENDED';
export type TransportPartnerStatus = 'PENDING_REVIEW' | 'APPROVED' | 'REJECTED' | 'SUSPENDED';

export interface AdminB2bAccountRecord {
  accountId: string;
  companyName: string;
  maskedTaxCode: string;
  cityCode: CityCode;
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
  cityCode: CityCode;
  transportLicenseNo: string;
  transportLicenseExpiresAt: string;
  yellowPlateCount: number;
  contractBadgeValidCount: number;
  qualifiedDriversCount: number;
  vatSupplierType: Exclude<B2bVatSupplierType, 'INDIVIDUAL_P2P_NO_VAT'>;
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
  eventType: RfqEventType;
  cityCode: CityCode;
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

export interface AdminB2bTransportSummary {
  activeCorporateAccounts: number;
  vatReadyVehicles: number;
  approvedYellowPlatePartners: number;
  pendingTransportReviews: number;
  openRfqCount: number;
  emptyLegMode: 'WHOLE_VEHICLE_CHARTER_ONLY';
}

export interface AdminB2bTransportPayload {
  summary: AdminB2bTransportSummary;
  corporateAccounts: AdminB2bAccountRecord[];
  transportPartners: AdminTransportPartnerRecord[];
  rfqRequests: AdminRfqRequestRecord[];
}

export interface TransportPartnerDecisionResult {
  partnerId: string;
  status: TransportPartnerDecision;
  updatedAt: string;
  note: string;
}
