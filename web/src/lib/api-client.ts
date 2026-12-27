import {
  ADMIN_ROLE_DEFINITIONS,
  findRoleByEmail,
  type AdminRole,
} from './rbac';
import {
  mapReasonCategoryToCode,
  toOpenApiPiiFieldName,
  type OpenApiPiiEntityType,
  type OpenApiPiiFieldName,
  type OpenApiPiiReasonCode,
} from './pii';
import type {
  AdminAuthChallenge,
  AdminAuthSession,
  AdminB2bTransportPayload,
  AdminBookingItem,
  AdminLogoutResult,
  AdminPromotionCampaign,
  AdminPromotionsPayload,
  AdminUserAccountStatus,
  AdminUserStatusAction,
  AdminUserStatusUpdateResult,
  AdminUsersDirectoryPayload,
  AdminUsersQueryFilters,
  AntiFraudCluster,
  ApiResult,
  BlacklistEntry,
  BlacklistTargetType,
  CityCode,
  CreateAdminPromotionInput,
  DisputeCase,
  EkycQueueItem,
  FeatureFlagsPayload,
  GpsSecurityDeviceItem,
  LedgerReconciliationReport,
  LicenseClass,
  LongTermRentalLeadRequest,
  LongTermRentalLeadResponse,
  OpenApiConfigCategory,
  OpenApiConfigValueType,
  OwnerReconciliationBalance,
  PiiAuditLogEntry,
  PiiRevealClientRequest,
  PiiRevealClientResponse,
  RentalPackageType,
  SosAlertItem,
  SystemConfigItem,
  TaxCertificateRecord,
  TaxReportSummary,
  ToggleAdminPromotionResult,
  TrafficFineCase,
  TransportPartnerDecision,
  TransportPartnerDecisionResult,
  TrustScoreGovernancePayload,
  UnitEconomicsReport,
  VehicleDocQueueItem,
  VehicleOwnershipType,
} from './types';
import {
  OFFLINE_PREVIEW_ANTIFRAUD_CLUSTERS,
  OFFLINE_PREVIEW_B2B_TRANSPORT,
  OFFLINE_PREVIEW_BLACKLIST,
  OFFLINE_PREVIEW_BOOKINGS,
  OFFLINE_PREVIEW_DISPUTES,
  OFFLINE_PREVIEW_EKYC_QUEUE,
  OFFLINE_PREVIEW_FEATURE_FLAGS,
  OFFLINE_PREVIEW_GPS_SECURITY,
  OFFLINE_PREVIEW_LEDGER_REPORT,
  OFFLINE_PREVIEW_OWNER_BALANCES,
  OFFLINE_PREVIEW_PROMOTIONS,
  OFFLINE_PREVIEW_SOS_ALERTS,
  OFFLINE_PREVIEW_SYSTEM_CONFIGS,
  OFFLINE_PREVIEW_TAX_CERTIFICATES,
  OFFLINE_PREVIEW_TAX_SUMMARY,
  OFFLINE_PREVIEW_TRAFFIC_FINES,
  OFFLINE_PREVIEW_TRUST_SCORE_GOVERNANCE,
  OFFLINE_PREVIEW_UNIT_ECONOMICS,
  OFFLINE_PREVIEW_USERS_DIRECTORY,
  OFFLINE_PREVIEW_VEHICLE_QUEUE,
  resolveOfflinePiiPreview,
} from './offline-preview';

export const API_BASE_URL =
  process.env.NEXT_PUBLIC_API_BASE_URL?.replace(/\/$/, '') || 'http://localhost:3001/v1';

const REQUEST_TIMEOUT_MS = 3000;

function generateIdempotencyKey(): string {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
    return crypto.randomUUID();
  }
  return `drivo-web-${Date.now()}-${Math.random().toString(16).slice(2)}`;
}

class HttpApiError extends Error {
  constructor(
    public readonly status: number,
    message: string,
  ) {
    super(message);
    this.name = 'HttpApiError';
  }
}

async function extractErrorMessage(response: Response): Promise<string> {
  try {
    const parsed = (await response.json()) as {
      message?: string | string[];
      error?: string;
    };
    if (Array.isArray(parsed.message) && parsed.message.length > 0) {
      return parsed.message.join('; ');
    }
    if (typeof parsed.message === 'string' && parsed.message.trim().length > 0) {
      return parsed.message;
    }
    if (typeof parsed.error === 'string' && parsed.error.trim().length > 0) {
      return parsed.error;
    }
  } catch {
    // Fallback to HTTP status text below
  }
  return `HTTP ${response.status}`;
}

async function requestJson<T>(
  path: string,
  options: {
    method?: 'GET' | 'POST' | 'PUT' | 'PATCH';
    role?: AdminRole;
    operatorId?: string;
    body?: unknown;
  } = {},
): Promise<T> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), REQUEST_TIMEOUT_MS);

  try {
    const method = options.method ?? 'GET';
    const headers: Record<string, string> = {
      Accept: 'application/json',
    };

    if (options.role) {
      headers['X-Admin-Role'] = options.role;
    }

    if (options.operatorId) {
      headers['X-Operator-Id'] = options.operatorId;
    }

    if (method !== 'GET') {
      headers['Content-Type'] = 'application/json';
      headers['Idempotency-Key'] = generateIdempotencyKey();
    }

    const response = await fetch(`${API_BASE_URL}${path}`, {
      method,
      headers,
      body: options.body !== undefined ? JSON.stringify(options.body) : undefined,
      signal: controller.signal,
      cache: 'no-store',
    });

    if (!response.ok) {
      const message = await extractErrorMessage(response);
      throw new HttpApiError(response.status, message);
    }

    return (await response.json()) as T;
  } finally {
    clearTimeout(timeout);
  }
}

interface RawOpenApiSystemConfig {
  key: string;
  value: unknown;
  valueType: OpenApiConfigValueType;
  category: OpenApiConfigCategory;
  description: string;
  isPublic?: boolean;
  updatedAt: string;
}

function normalizeSystemConfig(raw: RawOpenApiSystemConfig): SystemConfigItem | null {
  const numVal = typeof raw.value === 'number' ? raw.value : Number(raw.value);
  if (!Number.isFinite(numVal)) return null;
  const template = OFFLINE_PREVIEW_SYSTEM_CONFIGS.find((item) => item.key === raw.key);
  const isRate = numVal >= 0 && numVal <= 1 && raw.valueType === 'NUMBER';

  return {
    key: raw.key,
    label: template?.label ?? raw.key,
    value: numVal,
    valueType: raw.valueType,
    category: raw.category,
    unit: template?.unit ?? (isRate ? 'tỷ lệ' : raw.valueType === 'INTEGER' ? 'đơn vị' : ''),
    min: template?.min ?? 0,
    max: template?.max ?? (isRate ? 1 : 2000000000),
    step: template?.step ?? (isRate ? 0.005 : 1),
    description: raw.description || template?.description || '',
    isPublic: raw.isPublic,
    updatedAt: raw.updatedAt,
    updatedBy: template?.updatedBy,
  };
}

/** GET /v1/admin/system-configs */
export async function fetchSystemConfigs(
  role: AdminRole,
): Promise<ApiResult<SystemConfigItem[]>> {
  try {
    const raw = await requestJson<RawOpenApiSystemConfig[]>('/admin/system-configs', {
      role,
    });
    const normalized = raw
      .map(normalizeSystemConfig)
      .filter((item): item is SystemConfigItem => item !== null);
    if (normalized.length > 0) {
      return { data: normalized, source: 'live' };
    }
    return {
      data: OFFLINE_PREVIEW_SYSTEM_CONFIGS,
      source: 'offline_preview',
      error: 'Backend chưa có bản ghi system_configs số — hiển thị bộ cấu hình xem trước',
    };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_SYSTEM_CONFIGS,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Backend cục bộ chưa khởi chạy',
    };
  }
}

/** PUT /v1/admin/system-configs/{key} */
export async function saveSystemConfig(
  role: AdminRole,
  key: string,
  value: number,
  description?: string,
): Promise<ApiResult<{ key: string; value: number; updatedAt: string }>> {
  const updatedAt = new Date().toISOString();
  try {
    const res = await requestJson<RawOpenApiSystemConfig>(
      `/admin/system-configs/${encodeURIComponent(key)}`,
      {
        method: 'PUT',
        role,
        body: { value, description },
      },
    );
    return {
      data: {
        key: res.key,
        value: typeof res.value === 'number' ? res.value : value,
        updatedAt: res.updatedAt || updatedAt,
      },
      source: 'live',
    };
  } catch (err) {
    return {
      data: { key, value, updatedAt },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Lưu cục bộ (Offline Preview)',
    };
  }
}

/** GET /v1/feature-flags */
export async function fetchFeatureFlags(
  role: AdminRole,
): Promise<ApiResult<FeatureFlagsPayload>> {
  try {
    const raw = await requestJson<{
      flags?: Record<string, boolean> | FeatureFlagsPayload['flags'];
      spkiPins?: {
        primarySha256?: string;
        backupSha256?: string;
        rotatedAt?: string;
        primaryPinSha256?: string;
        backupPinSha256?: string;
        rotationEffectiveAt?: string;
        enforcePinning?: boolean;
      };
      updatedAt?: string;
    }>('/feature-flags', { role });

    const rawFlags = raw.flags;
    const flags = Array.isArray(rawFlags)
      ? rawFlags
      : OFFLINE_PREVIEW_FEATURE_FLAGS.flags.map((item) => ({
          ...item,
          enabled:
            rawFlags && typeof rawFlags[item.key] === 'boolean'
              ? Boolean(rawFlags[item.key])
              : item.enabled,
          updatedAt: raw.updatedAt ?? item.updatedAt,
        }));

    const spkiPins = {
      primaryPinSha256:
        raw.spkiPins?.primarySha256 ??
        raw.spkiPins?.primaryPinSha256 ??
        OFFLINE_PREVIEW_FEATURE_FLAGS.spkiPins.primaryPinSha256,
      backupPinSha256:
        raw.spkiPins?.backupSha256 ??
        raw.spkiPins?.backupPinSha256 ??
        OFFLINE_PREVIEW_FEATURE_FLAGS.spkiPins.backupPinSha256,
      rotationEffectiveAt:
        raw.spkiPins?.rotatedAt ??
        raw.spkiPins?.rotationEffectiveAt ??
        OFFLINE_PREVIEW_FEATURE_FLAGS.spkiPins.rotationEffectiveAt,
      enforcePinning: raw.spkiPins?.enforcePinning ?? true,
      updatedAt: raw.updatedAt ?? OFFLINE_PREVIEW_FEATURE_FLAGS.spkiPins.updatedAt,
    };

    const trustLive = flags.find((f) => f.key === 'flag_v15_trust_score_live')?.enabled;
    return {
      data: {
        flags,
        trustScoreMode: trustLive ? 'LIVE_MODE' : 'SHADOW_MODE',
        fineSupportLossRatio: OFFLINE_PREVIEW_FEATURE_FLAGS.fineSupportLossRatio,
        spkiPins,
      },
      source: 'live',
    };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_FEATURE_FLAGS,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** PUT /v1/admin/feature-flags (OpenAPI v1.0 FeatureFlagsResponse) */
export async function saveFeatureFlags(
  role: AdminRole,
  payload: FeatureFlagsPayload,
): Promise<ApiResult<FeatureFlagsPayload>> {
  const flagsMap: Record<string, boolean> = {};
  for (const flag of payload.flags) {
    flagsMap[flag.key] = flag.enabled;
  }
  const openApiBody = {
    flags: flagsMap,
    spkiPins: {
      primarySha256: payload.spkiPins.primaryPinSha256,
      backupSha256: payload.spkiPins.backupPinSha256,
      rotatedAt: payload.spkiPins.rotationEffectiveAt,
    },
    updatedAt: new Date().toISOString(),
  };

  try {
    await requestJson<unknown>('/admin/feature-flags', {
      method: 'PUT',
      role,
      body: openApiBody,
    });
    return { data: payload, source: 'live' };
  } catch (err) {
    return {
      data: payload,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

interface RawOpenApiPiiRevealResponse {
  auditId: string;
  entityType: string;
  entityId: string;
  fieldName: string;
  reasonCode?: OpenApiPiiReasonCode;
  ticketId?: string;
  revealedValue: string;
  expiresInSeconds: number;
  expiresAt?: string;
  appendOnly?: boolean;
  loggedAt: string;
}

/** POST /v1/admin/pii-reveal */
export async function requestJitPiiReveal(
  payload: PiiRevealClientRequest,
  fallbackTtlSeconds = 120,
): Promise<ApiResult<PiiRevealClientResponse>> {
  const reasonCode: OpenApiPiiReasonCode =
    payload.reasonCode ?? mapReasonCategoryToCode(payload.reasonCategory);
  const ticketId = (payload.ticketId ?? payload.ticketRef ?? '').trim() || 'TKT-OPS-MANUAL';
  const combinedReason = `[${reasonCode}] (${ticketId}) ${payload.reasonDetail.trim()}`;

  try {
    const res = await requestJson<RawOpenApiPiiRevealResponse>('/admin/pii-reveal', {
      method: 'POST',
      role: payload.operatorRole,
      operatorId: payload.operatorId,
      body: {
        entityType: payload.entityType,
        entityId: payload.entityId,
        fieldName: toOpenApiPiiFieldName(payload.fieldName),
        reasonCode,
        ticketId,
        reason: combinedReason,
      },
    });
    const ttlSeconds = res.expiresInSeconds || fallbackTtlSeconds;
    const expiresAt =
      res.expiresAt ?? new Date(Date.now() + ttlSeconds * 1000).toISOString();
    return {
      data: {
        auditId: res.auditId,
        entityType: payload.entityType,
        entityId: res.entityId,
        fieldName: payload.fieldName,
        reasonCode: res.reasonCode ?? reasonCode,
        ticketId: res.ticketId ?? ticketId,
        revealedValue: res.revealedValue,
        expiresInSeconds: ttlSeconds,
        expiresAt,
        loggedAt: res.loggedAt,
      },
      source: 'live',
    };
  } catch (err) {
    const loggedAt = new Date().toISOString();
    return {
      data: {
        auditId: `JIT-LOCAL-${Date.now().toString(36).toUpperCase()}`,
        entityType: payload.entityType,
        entityId: payload.entityId,
        fieldName: payload.fieldName,
        reasonCode,
        ticketId,
        revealedValue: resolveOfflinePiiPreview(payload.entityId, payload.fieldName),
        expiresInSeconds: fallbackTtlSeconds,
        expiresAt: new Date(Date.now() + fallbackTtlSeconds * 1000).toISOString(),
        loggedAt,
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Audit ghi cục bộ (Offline Preview)',
    };
  }
}

interface RawOpenApiPiiAuditLog {
  auditId: string;
  operatorId: string;
  operatorRole: AdminRole;
  entityType: OpenApiPiiEntityType;
  entityId: string;
  fieldName: OpenApiPiiFieldName;
  reasonCode?: OpenApiPiiReasonCode;
  ticketId?: string;
  reason: string;
  loggedAt: string;
}

/** GET /v1/admin/pii-reveal/audit-logs */
export async function fetchPiiAuditLogs(
  role: AdminRole,
): Promise<ApiResult<PiiAuditLogEntry[]>> {
  try {
    const raw = await requestJson<RawOpenApiPiiAuditLog[]>('/admin/pii-reveal/audit-logs', {
      role,
    });
    return {
      data: raw.map((item) => ({
        auditId: item.auditId,
        operatorId: item.operatorId,
        operatorName: item.operatorId,
        operatorRole: item.operatorRole,
        entityType: item.entityType,
        entityId: item.entityId,
        fieldName: item.fieldName,
        reasonCode: item.reasonCode,
        ticketId: item.ticketId,
        reason: item.reason,
        loggedAt: item.loggedAt,
        source: 'live',
      })),
      source: 'live',
    };
  } catch (err) {
    return {
      data: [],
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

interface RawOpenApiEkycItem {
  verificationId: string;
  userId: string;
  maskedFullName: string;
  maskedCccd: string;
  maskedPhone: string;
  nfcChipVerified: boolean;
  enhancedReviewRequired?: boolean;
  vehicleValueCapVnd?: number | null;
  duplicateBankFlagged?: boolean;
  slaDeadlineAt?: string;
  livenessScore: number;
  licenseClass: LicenseClass;
  isAutomaticOnly: boolean;
  vneidSellerVerified?: boolean;
  status: 'PENDING_REVIEW' | 'APPROVED' | 'REJECTED';
  submittedAt: string;
}

/** GET /v1/admin/ekyc */
export async function fetchEkycQueue(
  role: AdminRole,
): Promise<ApiResult<EkycQueueItem[]>> {
  try {
    const raw = await requestJson<RawOpenApiEkycItem[]>('/admin/ekyc', { role });
    const mapped: EkycQueueItem[] = raw.map((item) => {
      const blocksMt = item.isAutomaticOnly || item.licenseClass === 'B1_AT';
      const submittedMs = new Date(item.submittedAt).getTime();
      const slaDeadlineAt =
        item.slaDeadlineAt ??
        (Number.isFinite(submittedMs)
          ? new Date(submittedMs + 2 * 60 * 60 * 1000).toISOString()
          : item.submittedAt);
      const needsFallback = Boolean(item.enhancedReviewRequired) || !item.nfcChipVerified;
      return {
        verificationId: item.verificationId,
        userId: item.userId,
        roleIntent: item.vneidSellerVerified ? 'OWNER_VNEID' : 'RENTER',
        maskedFullName: item.maskedFullName,
        maskedCccd: item.maskedCccd,
        maskedPhone: item.maskedPhone,
        maskedGplx: '790***0000',
        nfcChipVerified: item.nfcChipVerified,
        fallbackInPerson: needsFallback,
        nonNfcVehicleValueCapVnd: item.vehicleValueCapVnd ?? (needsFallback ? 700000000 : null),
        livenessScore: item.livenessScore,
        firstAttemptSuccess: item.nfcChipVerified,
        vneidSellerVerified: Boolean(item.vneidSellerVerified),
        duplicateBankAccountFlag: Boolean(item.duplicateBankFlagged),
        duplicateBankConflictUserIds: [],
        slaDeadlineAt,
        licenseClass: item.licenseClass,
        isLegacyLicense:
          item.licenseClass === 'B1_AT' ||
          item.licenseClass === 'B2' ||
          item.licenseClass.startsWith('LEGACY_'),
        isAutomaticOnly: item.isAutomaticOnly,
        licenseExpiryDate: '2032-12-31',
        holderAge: 28,
        drivingTenureYears: 3,
        br01Flags: [
          blocksMt
            ? {
                code: 'BR01_AT_ONLY_RESTRICTION',
                severity: 'WARN',
                message: `Hạng ${item.licenseClass} giới hạn số tự động -> Hệ thống tự động chặn đặt xe số sàn (MT).`,
              }
            : {
                code: 'BR01_AT_MT_ALLOWED',
                severity: 'PASS',
                message: `Hạng ${item.licenseClass} đủ điều kiện đặt cả xe số tự động (AT) và số sàn (MT).`,
              },
        ],
        allowedTransmissions: blocksMt ? ['AT'] : ['AT', 'MT'],
        status: item.status,
        submittedAt: item.submittedAt,
      };
    });
    return {
      data: mapped.length > 0 ? mapped : OFFLINE_PREVIEW_EKYC_QUEUE,
      source: 'live',
    };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_EKYC_QUEUE,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/admin/ekyc/{verificationId}/decision */
export async function submitEkycDecision(
  role: AdminRole,
  verificationId: string,
  decision: 'APPROVED' | 'REJECTED',
  note: string,
): Promise<ApiResult<{ verificationId: string; status: 'APPROVED' | 'REJECTED' }>> {
  try {
    const res = await requestJson<RawOpenApiEkycItem>(
      `/admin/ekyc/${encodeURIComponent(verificationId)}/decision`,
      {
        method: 'POST',
        role,
        body: { decision, note },
      },
    );
    return {
      data: {
        verificationId: res.verificationId,
        status: res.status === 'REJECTED' ? 'REJECTED' : 'APPROVED',
      },
      source: 'live',
    };
  } catch (err) {
    return {
      data: { verificationId, status: decision },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

interface RawOpenApiVehicleItem {
  vehicleId: string;
  title: string;
  maskedLicensePlate: string;
  ownershipType: VehicleOwnershipType;
  inspectionExpiresAt: string;
  tndsExpiresAt: string;
  autoHidden: boolean;
  calendarHealthScore: number;
  instantBookEligible: boolean;
  status: 'PENDING_REVIEW' | 'APPROVED' | 'REJECTED';
}

/** GET /v1/admin/vehicles */
export async function fetchVehicleQueue(
  role: AdminRole,
): Promise<ApiResult<VehicleDocQueueItem[]>> {
  try {
    const raw = await requestJson<RawOpenApiVehicleItem[]>('/admin/vehicles', { role });
    const mapped: VehicleDocQueueItem[] = raw.map((item) => ({
      vehicleId: item.vehicleId,
      ownerId: `owner-${item.vehicleId}`,
      ownerNameMasked: 'Chủ xe ***',
      ownerPhoneMasked: '090***0000',
      organizationName: item.ownershipType === 'CORPORATE' ? 'Đội xe Pháp nhân' : null,
      title: item.title,
      year: 2024,
      seats: 5,
      transmission: 'AT',
      fuelType: 'GASOLINE',
      batteryCapacityKwh: null,
      maskedLicensePlate: item.maskedLicensePlate,
      district: 'TP.HCM',
      ownershipType: item.ownershipType,
      ownershipDocSummary: `Hồ sơ loại ${item.ownershipType}`,
      bankConsentValid: item.ownershipType === 'MORTGAGED' ? true : null,
      inspectionExpiresAt: item.inspectionExpiresAt,
      tndsExpiresAt: item.tndsExpiresAt,
      autoHidden: item.autoHidden,
      autoHideReason: item.autoHidden ? 'Hết hạn Đăng kiểm / Bảo hiểm TNDS' : null,
      expiryReminderLogs: [],
      calendarHealthScore: Math.round(item.calendarHealthScore),
      cancellationRate30d: 0.01,
      offPlatformBlocks30d: 5,
      instantBookEligible: item.instantBookEligible,
      firstInspectionCompleted: true,
      status: item.status,
      submittedAt: new Date().toISOString(),
    }));
    return {
      data: mapped.length > 0 ? mapped : OFFLINE_PREVIEW_VEHICLE_QUEUE,
      source: 'live',
    };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_VEHICLE_QUEUE,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/admin/vehicles/{vehicleId}/decision */
export async function submitVehicleDecision(
  role: AdminRole,
  vehicleId: string,
  decision: 'APPROVED' | 'REJECTED',
  note: string,
): Promise<ApiResult<{ vehicleId: string; status: 'APPROVED' | 'REJECTED' }>> {
  try {
    const res = await requestJson<RawOpenApiVehicleItem>(
      `/admin/vehicles/${encodeURIComponent(vehicleId)}/decision`,
      {
        method: 'POST',
        role,
        body: { decision, note },
      },
    );
    return {
      data: {
        vehicleId: res.vehicleId,
        status: res.status === 'REJECTED' ? 'REJECTED' : 'APPROVED',
      },
      source: 'live',
    };
  } catch (err) {
    return {
      data: { vehicleId, status: decision },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** GET /v1/admin/bookings */
export async function fetchAdminBookings(
  role: AdminRole,
): Promise<ApiResult<AdminBookingItem[]>> {
  try {
    const raw = await requestJson<AdminBookingItem[]>('/admin/bookings', { role });
    return {
      data: raw.length > 0 ? raw : OFFLINE_PREVIEW_BOOKINGS,
      source: 'live',
    };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_BOOKINGS,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/admin/insurance/batch-issue (OpenAPI v1.0) */
export async function issueBatchTripInsurance(
  role: AdminRole,
  operatorId: string,
  payload: {
    bookingIds: string[];
    insurerCode: string;
    batchReference: string;
  },
): Promise<
  ApiResult<{
    issuedCount: number;
    policies: Array<{ bookingId: string; policyNumber: string; issuedAt: string }>;
  }>
> {
  const issuedAt = new Date().toISOString();
  try {
    const res = await requestJson<
      Array<{ bookingId: string; policyNumber: string; coverageStartAt?: string }>
    >('/admin/insurance/batch-issue', {
      method: 'POST',
      role,
      operatorId,
      body: payload,
    });
    const policies = res.map((p) => ({
      bookingId: p.bookingId,
      policyNumber: p.policyNumber,
      issuedAt,
    }));
    return { data: { issuedCount: policies.length, policies }, source: 'live' };
  } catch (err) {
    const policies = payload.bookingIds.map((bookingId, idx) => ({
      bookingId,
      policyNumber: `${payload.batchReference}-${String(idx + 1).padStart(3, '0')}`,
      issuedAt,
    }));
    return {
      data: { issuedCount: policies.length, policies },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** GET /v1/admin/ledger/reconciliation/export?format=csv|json */
export async function exportLedgerReconciliation(
  role: AdminRole,
  format: 'csv' | 'json',
  fallbackContent: string,
): Promise<ApiResult<{ format: string; filename: string; content: string }>> {
  const today = new Date().toISOString().slice(0, 10);
  const fallbackFilename = `drivo-ledger-reconciliation-${today}.${format}`;
  try {
    const res = await requestJson<{ format: string; filename: string; content: string }>(
      `/admin/ledger/reconciliation/export?format=${format}`,
      { role },
    );
    return { data: res, source: 'live' };
  } catch (err) {
    return {
      data: { format, filename: fallbackFilename, content: fallbackContent },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** GET /v1/admin/bookings/{bookingId}/police-evidence-pack */
export async function fetchPoliceEvidencePack(
  role: AdminRole,
  bookingId: string,
  fallbackPack: Record<string, unknown>,
): Promise<ApiResult<Record<string, unknown>>> {
  try {
    const res = await requestJson<Record<string, unknown>>(
      `/admin/bookings/${encodeURIComponent(bookingId)}/police-evidence-pack`,
      { role },
    );
    return { data: res, source: 'live' };
  } catch (err) {
    return {
      data: fallbackPack,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

export interface FinanceDashboardPayload {
  ledgerReport: LedgerReconciliationReport;
  ownerBalances: OwnerReconciliationBalance[];
  taxSummary: TaxReportSummary;
  taxCertificates: TaxCertificateRecord[];
}

interface RawLedgerReport {
  asOfDate: string;
  totalDebitsVnd: number;
  totalCreditsVnd: number;
  balanced: boolean;
  pspStatementTotalVnd: number;
  varianceVnd: number;
  pendingEarningsTotalVnd: number;
  rollingReserveTotalVnd: number;
  journals: Array<{
    journalId: string;
    referenceType: string;
    referenceId: string;
    debitTotalVnd: number;
    creditTotalVnd: number;
    createdAt: string;
  }>;
}

/** GET /v1/admin/ledger/reconciliation + GET /v1/admin/tax/reports */
export async function fetchFinanceReconciliation(
  role: AdminRole,
): Promise<ApiResult<FinanceDashboardPayload>> {
  try {
    const [ledgerRaw, taxSummary] = await Promise.all([
      requestJson<RawLedgerReport>('/admin/ledger/reconciliation', { role }),
      requestJson<TaxReportSummary>('/admin/tax/reports', { role }),
    ]);

    const journals = ledgerRaw.journals.map((j, idx) => ({
      journalId: j.journalId,
      referenceType: j.referenceType,
      referenceId: j.referenceId,
      bookingState: 'COMPLETED',
      ownerNameMasked: `Chủ xe #${idx + 1}`,
      ownerTier: idx % 2 === 0 ? ('TRUSTED' as const) : ('NEW' as const),
      rentalAmountVnd: Math.round(j.debitTotalVnd * 0.85),
      deliveryAmountVnd: 0,
      debitTotalVnd: j.debitTotalVnd,
      creditTotalVnd: j.creditTotalVnd,
      pspStatementAmountVnd: j.debitTotalVnd,
      pspTransactionRef: `TGTT-${j.journalId.slice(-8)}`,
      reconciliationStatus:
        j.debitTotalVnd === j.creditTotalVnd ? ('MATCHED' as const) : ('VARIANCE_REVIEW' as const),
      payoutStatus: 'SCHEDULED_T_PLUS_1' as const,
      createdAt: j.createdAt,
    }));

    return {
      data: {
        ledgerReport: {
          ...ledgerRaw,
          journals: journals.length > 0 ? journals : OFFLINE_PREVIEW_LEDGER_REPORT.journals,
        },
        ownerBalances: OFFLINE_PREVIEW_OWNER_BALANCES,
        taxSummary,
        taxCertificates: OFFLINE_PREVIEW_TAX_CERTIFICATES,
      },
      source: 'live',
    };
  } catch (err) {
    return {
      data: {
        ledgerReport: OFFLINE_PREVIEW_LEDGER_REPORT,
        ownerBalances: OFFLINE_PREVIEW_OWNER_BALANCES,
        taxSummary: OFFLINE_PREVIEW_TAX_SUMMARY,
        taxCertificates: OFFLINE_PREVIEW_TAX_CERTIFICATES,
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** GET /v1/admin/tax/certificates/{ownerId} */
export async function fetchOwnerTaxCertificate(
  role: AdminRole,
  ownerId: string,
  period: string,
): Promise<ApiResult<TaxCertificateRecord | null>> {
  try {
    const raw = await requestJson<{
      certificateNumber: string;
      ownerId: string;
      maskedTaxId: string;
      period: string;
      ownerGrossVnd: number;
      vatWithheldVnd: number;
      pitWithheldVnd: number;
      totalTaxWithheldVnd: number;
      issuedAt: string;
    }>(`/admin/tax/certificates/${encodeURIComponent(ownerId)}?period=${encodeURIComponent(period)}`, {
      role,
    });
    return {
      data: {
        ...raw,
        bookingCode: 'TỔNG HỢP KỲ',
        ownerNameMasked: 'Chủ xe ***',
        rentalAmountVnd: raw.ownerGrossVnd,
        deliveryAmountVnd: 0,
        refundAdjustmentBaseVnd: 0,
        status: 'WITHHELD',
      },
      source: 'live',
    };
  } catch (err) {
    const fallback =
      OFFLINE_PREVIEW_TAX_CERTIFICATES.find((c) => c.ownerId === ownerId) ??
      OFFLINE_PREVIEW_TAX_CERTIFICATES[0] ??
      null;
    return {
      data: fallback,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

export interface DisputesAndSosPayload {
  disputes: DisputeCase[];
  sosAlerts: SosAlertItem[];
  trafficFines: TrafficFineCase[];
}

interface RawDisputeItem {
  disputeId: string;
  bookingId: string;
  status: 'OPEN' | 'UNDER_REVIEW' | 'RESOLVED';
  claimedAmountVnd: number;
  frozenDepositVnd: number;
  evidenceItems: Array<{
    mediaId: string;
    checkpointCode: string;
    sha256Hash: string;
    serverTimestamp: string;
    isMockedGps: boolean;
    wormProtected: boolean;
  }>;
  createdAt: string;
}

interface RawSosAlertItem {
  alertId: string;
  bookingId: string;
  incidentType: string;
  escalationLevel: 'L1' | 'L2' | 'L3' | 'L4';
  latitude: number;
  longitude: number;
  status: 'OPEN' | 'DISPATCHED' | 'RESOLVED';
  createdAt: string;
}

/** GET /v1/admin/disputes + GET /v1/admin/sos-alerts */
export async function fetchDisputesAndSos(
  role: AdminRole,
): Promise<ApiResult<DisputesAndSosPayload>> {
  try {
    const [rawDisputes, rawSos] = await Promise.all([
      requestJson<RawDisputeItem[]>('/admin/disputes', { role }),
      requestJson<RawSosAlertItem[]>('/admin/sos-alerts', { role }),
    ]);

    const disputes: DisputeCase[] = rawDisputes.map((d) => ({
      disputeId: d.disputeId,
      bookingId: d.bookingId,
      bookingState: 'DISPUTED',
      disputeType: 'EXTERIOR_SCRATCH',
      vehicleTitle: 'Phương tiện hợp đồng',
      dailyBaseRateVnd: 1000000,
      maskedLicensePlate: '51K-***00',
      renterNameMasked: 'Khách thuê ***',
      renterPhoneMasked: '090***0000',
      ownerNameMasked: 'Chủ xe ***',
      frozenDepositVnd: d.frozenDepositVnd,
      claimedAmountVnd: d.claimedAmountVnd,
      estimatedDowntimeDays: 1,
      slaDeadline: d.createdAt,
      appealStatus: 'NONE',
      appealDeadlineAt: null,
      appealNote: null,
      status: d.status,
      createdAt: d.createdAt,
      evidenceItems: d.evidenceItems.map((ev, i) => ({
        mediaId: ev.mediaId,
        checkpointCode: ev.checkpointCode,
        checkpointLabel: ev.checkpointCode,
        stage: i % 2 === 0 ? 'CHECK_IN' : 'CHECK_OUT',
        sha256Hash: ev.sha256Hash,
        serverTimestamp: ev.serverTimestamp,
        gpsLat: 10.7769,
        gpsLng: 106.7009,
        isMockedGps: ev.isMockedGps,
        wormProtected: ev.wormProtected,
        damageFlag: ev.isMockedGps,
      })),
    }));

    const sosAlerts: SosAlertItem[] = rawSos.map((s) => ({
      alertId: s.alertId,
      bookingId: s.bookingId,
      incidentType:
        s.incidentType === 'MAJOR_ACCIDENT' ||
        s.incidentType === 'BREAKDOWN' ||
        s.incidentType === 'POLICE_IMPOUND'
          ? s.incidentType
          : 'OVERDUE_NO_CONTACT',
      bookingState: s.incidentType === 'POLICE_IMPOUND' ? 'ACCIDENT_IMPOUNDED' : 'OVERDUE',
      escalationLevel: s.escalationLevel,
      overdueMinutes: 130,
      vehicleTitle: 'Xe đang giám sát SOP',
      maskedLicensePlate: '51K-***00',
      renterNameMasked: 'Khách thuê ***',
      renterPhoneMasked: '090***0000',
      ekycVerificationRef: 'ekyc-live-ref',
      eContractRef: 'EC-LIVE-REF',
      wormEvidenceCount: 16,
      latitude: s.latitude,
      longitude: s.longitude,
      locationZone: `GPS (${s.latitude.toFixed(4)}, ${s.longitude.toFixed(4)})`,
      sopStepLabel: `Cảnh báo mức ${s.escalationLevel} — đang theo dõi trực tuyến 24/7`,
      status: s.status,
      createdAt: s.createdAt,
    }));

    return {
      data: {
        disputes: disputes.length > 0 ? disputes : OFFLINE_PREVIEW_DISPUTES,
        sosAlerts: sosAlerts.length > 0 ? sosAlerts : OFFLINE_PREVIEW_SOS_ALERTS,
        trafficFines: OFFLINE_PREVIEW_TRAFFIC_FINES,
      },
      source: 'live',
    };
  } catch (err) {
    return {
      data: {
        disputes: OFFLINE_PREVIEW_DISPUTES,
        sosAlerts: OFFLINE_PREVIEW_SOS_ALERTS,
        trafficFines: OFFLINE_PREVIEW_TRAFFIC_FINES,
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/admin/disputes/{disputeId}/resolve */
export async function resolveDisputeCase(
  role: AdminRole,
  disputeId: string,
  awardedOwnerVnd: number,
  resolutionNote: string,
  lossOfUseDays = 0,
): Promise<ApiResult<{ disputeId: string; status: 'RESOLVED' }>> {
  try {
    await requestJson<unknown>(`/admin/disputes/${encodeURIComponent(disputeId)}/resolve`, {
      method: 'POST',
      role,
      body: { awardedOwnerVnd, lossOfUseDays, resolutionNote },
    });
    return { data: { disputeId, status: 'RESOLVED' }, source: 'live' };
  } catch (err) {
    return {
      data: { disputeId, status: 'RESOLVED' },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** GET /v1/admin/blacklist */
export async function fetchBlacklistEntries(
  role: AdminRole,
): Promise<ApiResult<BlacklistEntry[]>> {
  try {
    const raw = await requestJson<
      Array<{
        id?: string;
        entryId?: string;
        entityType?: string;
        targetType?: BlacklistTargetType;
        maskedValue?: string;
        maskedIdentifier?: string;
        reason: string;
        createdAt: string;
      }>
    >('/admin/blacklist', { role });
    if (raw.length === 0) {
      return { data: OFFLINE_PREVIEW_BLACKLIST, source: 'live' };
    }
    const mapped: BlacklistEntry[] = raw.map((item, idx) => {
      const targetType: BlacklistTargetType =
        item.entityType === 'BANK_ACCOUNT'
          ? 'BANK_ACCOUNT'
          : item.entityType === 'DEVICE_FINGERPRINT'
            ? 'DEVICE_FINGERPRINT'
            : item.targetType ?? 'USER';
      return {
        entryId: item.id ?? item.entryId ?? `blk-live-${idx + 1}`,
        targetType,
        targetId: item.id ?? `target-${idx + 1}`,
        maskedIdentifier: item.maskedValue ?? item.maskedIdentifier ?? '***',
        piiFieldType: targetType === 'BANK_ACCOUNT' ? 'BANK_ACCOUNT' : 'CCCD_NUMBER',
        linkedUserIds: [item.id ?? `user-${idx + 1}`],
        riskCategory:
          targetType === 'BANK_ACCOUNT' ? 'DUPLICATE_BANK_ACCOUNT' : 'FORGED_EKYC',
        reason: item.reason,
        active: true,
        createdBy: 'backend-admin',
        createdAt: item.createdAt,
        revokedAt: null,
      };
    });
    return { data: mapped, source: 'live' };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_BLACKLIST,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/admin/blacklist (OpenAPI v1.0) */
export async function createBlacklistEntry(
  role: AdminRole,
  operatorId: string,
  payload: {
    targetType: BlacklistTargetType;
    targetId: string;
    maskedIdentifier: string;
    riskCategory: BlacklistEntry['riskCategory'];
    reason: string;
  },
): Promise<ApiResult<BlacklistEntry>> {
  const createdAt = new Date().toISOString();
  const fallbackEntry: BlacklistEntry = {
    entryId: `blk-${Date.now().toString(36)}`,
    targetType: payload.targetType,
    targetId: payload.targetId,
    maskedIdentifier: payload.maskedIdentifier,
    piiFieldType:
      payload.targetType === 'BANK_ACCOUNT'
        ? 'BANK_ACCOUNT'
        : payload.targetType === 'VEHICLE'
          ? 'LICENSE_PLATE'
          : 'CCCD_NUMBER',
    linkedUserIds: [payload.targetId],
    riskCategory: payload.riskCategory,
    reason: payload.reason,
    active: true,
    createdBy: operatorId,
    createdAt,
    revokedAt: null,
  };

  const openApiEntityType =
    payload.targetType === 'VEHICLE' ? 'USER' : payload.targetType;

  try {
    const res = await requestJson<{ id: string; maskedValue: string; createdAt: string }>(
      '/admin/blacklist',
      {
        method: 'POST',
        role,
        operatorId,
        body: {
          entityType: openApiEntityType,
          entityValue: payload.targetId,
          reason: payload.reason,
        },
      },
    );
    return {
      data: {
        ...fallbackEntry,
        entryId: res.id || fallbackEntry.entryId,
        maskedIdentifier: res.maskedValue || fallbackEntry.maskedIdentifier,
        createdAt: res.createdAt || createdAt,
      },
      source: 'live',
    };
  } catch (err) {
    return {
      data: fallbackEntry,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/leads/long-term-rental (OpenAPI v1.0 LongTermLeadRequest) */
export async function submitLongTermRentalLead(
  payload: LongTermRentalLeadRequest,
): Promise<ApiResult<LongTermRentalLeadResponse>> {
  const submittedAt = new Date().toISOString();
  const durationMap: Record<string, number> = {
    '1-3': 3,
    '3-6': 6,
    '6-12': 12,
    '12+': 18,
  };
  const preferredDurationMonths = durationMap[payload.durationMonths] ?? 3;

  try {
    const res = await requestJson<{
      leadId: string;
      status: 'RECEIVED';
      receivedAt: string;
    }>('/leads/long-term-rental', {
      method: 'POST',
      body: {
        fullName: payload.fullName,
        phoneNumber: payload.phoneNumber,
        preferredDurationMonths,
        preferredModel: payload.preferredModel,
        district: payload.district,
        note: [
          payload.customerType === 'CORPORATE_VAT'
            ? '[Yêu cầu nguồn xe pháp nhân xuất hóa đơn GTGT]'
            : '[Khách hàng cá nhân / gia đình]',
          payload.email ? `Email: ${payload.email}` : '',
          payload.notes ?? '',
        ]
          .filter(Boolean)
          .join(' — '),
      },
    });
    return {
      data: {
        leadId: res.leadId,
        status: res.status,
        submittedAt: res.receivedAt || submittedAt,
        estimatedCallbackHours: 2,
      },
      source: 'live',
    };
  } catch (err) {
    return {
      data: {
        leadId: `LEAD-HCM-${Date.now().toString(36).toUpperCase()}`,
        status: 'RECEIVED',
        submittedAt,
        estimatedCallbackHours: 2,
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Chế độ xem trước cục bộ',
    };
  }
}

/* ============================================================================
 * Phase 2 — V1.5 APIs (Aligned fully with openapi/openapi-v1.5.yaml v1.5.0)
 * ============================================================================ */

/** GET /v1/admin/unit-economics */
export async function fetchUnitEconomics(
  role: AdminRole,
): Promise<ApiResult<UnitEconomicsReport>> {
  try {
    const raw = await requestJson<
      Partial<UnitEconomicsReport> & {
        generatedAt?: string;
        byCity?: Record<
          CityCode,
          {
            cityCode: CityCode;
            bookingCount: number;
            gmvVnd: number;
            cm1Vnd: number;
            cm1PercentGmv: number;
            cm2Vnd: number;
          }
        >;
        totals?: { gmvVnd: number; cm1Vnd: number; cm2Vnd: number };
        fineSupportLossRatio?: number;
        fineSupportCircuitBreaker?: boolean | { tripped?: boolean };
        promoFraudRate?: number;
        gpsL3FalseAlarmRate?: number;
      }
    >('/admin/unit-economics', { role });

    if (raw && Array.isArray(raw.cities)) {
      return { data: raw as UnitEconomicsReport, source: 'live' };
    }
    if (raw && raw.byCity && raw.totals && raw.totals.gmvVnd > 0) {
      const lossRatio = raw.fineSupportLossRatio ?? 0;
      const cm1PercentOverall =
        raw.totals.gmvVnd > 0 ? raw.totals.cm1Vnd / raw.totals.gmvVnd : 0;
      const cities = OFFLINE_PREVIEW_UNIT_ECONOMICS.cities.map((tpl) => {
        const liveCity = raw.byCity?.[tpl.cityCode];
        if (!liveCity) return tpl;
        return {
          ...tpl,
          monthlyTrips: liveCity.bookingCount,
          gmvVnd: liveCity.gmvVnd,
          cm1Vnd: liveCity.cm1Vnd,
          cm1Percent: liveCity.cm1PercentGmv / 100,
          cm2Vnd: liveCity.cm2Vnd,
          fineSupportLossRatio: lossRatio,
          fineSupportCircuitBreakerOpen: lossRatio >= 0.8,
          promoFraudRate: raw.promoFraudRate ?? tpl.promoFraudRate,
          gpsL3FalseAlarmRate: raw.gpsL3FalseAlarmRate ?? tpl.gpsL3FalseAlarmRate,
        };
      });
      return {
        data: {
          ...OFFLINE_PREVIEW_UNIT_ECONOMICS,
          asOfTimestamp: raw.generatedAt ?? new Date().toISOString(),
          overall: {
            totalGmvVnd: raw.totals.gmvVnd,
            cm1Percent: cm1PercentOverall,
            cm2Vnd: raw.totals.cm2Vnd,
            fineSupportLossRatio: lossRatio,
            circuitBreakerTripped: lossRatio >= 0.8,
            promoFraudRate: raw.promoFraudRate ?? 0,
            gpsL3FalseAlarmRate: raw.gpsL3FalseAlarmRate ?? 0,
          },
          cities,
        },
        source: 'live',
      };
    }
    return {
      data: OFFLINE_PREVIEW_UNIT_ECONOMICS,
      source: 'live',
      error: 'Backend chưa có giao dịch thực tế — hiển thị bộ số liệu xem trước Gate 2',
    };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_UNIT_ECONOMICS,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** GET /v1/admin/antifraud/clusters */
export async function fetchAntiFraudClusters(
  role: AdminRole,
): Promise<ApiResult<AntiFraudCluster[]>> {
  try {
    const raw = await requestJson<
      AntiFraudCluster[] | { clusters?: AntiFraudCluster[] }
    >('/admin/antifraud/clusters', { role });
    const list = Array.isArray(raw) ? raw : (raw.clusters ?? []);
    return {
      data: list.length > 0 ? list : OFFLINE_PREVIEW_ANTIFRAUD_CLUSTERS,
      source: 'live',
    };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_ANTIFRAUD_CLUSTERS,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/admin/antifraud/referrals/{referralId}/clawback (OpenAPI v1.5) */
export async function decideAntiFraudCluster(
  role: AdminRole,
  referralOrClusterId: string,
  action: 'APPROVED_RELEASE' | 'CLAWED_BACK',
  note: string,
): Promise<ApiResult<{ clusterId: string; status: 'APPROVED_RELEASE' | 'CLAWED_BACK' }>> {
  try {
    if (action === 'CLAWED_BACK') {
      await requestJson<unknown>(
        `/admin/antifraud/referrals/${encodeURIComponent(referralOrClusterId)}/clawback`,
        {
          method: 'POST',
          role,
          body: { note },
        },
      );
      return { data: { clusterId: referralOrClusterId, status: action }, source: 'live' };
    }
    return { data: { clusterId: referralOrClusterId, status: action }, source: 'offline_preview' };
  } catch (err) {
    return {
      data: { clusterId: referralOrClusterId, status: action },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** GET /v1/admin/trust-score/governance */
export async function fetchTrustScoreGovernance(
  role: AdminRole,
): Promise<ApiResult<TrustScoreGovernancePayload>> {
  try {
    const raw = await requestJson<TrustScoreGovernancePayload>('/admin/trust-score/governance', {
      role,
    });
    if (raw && Array.isArray(raw.appeals)) {
      return { data: raw, source: 'live' };
    }
    return { data: OFFLINE_PREVIEW_TRUST_SCORE_GOVERNANCE, source: 'offline_preview' };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_TRUST_SCORE_GOVERNANCE,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** PUT /v1/admin/trust-score/mode (OpenAPI v1.5 — enforces >= 90 operating days) */
export async function updateTrustScoreMode(
  role: AdminRole,
  mode: 'SHADOW_MODE' | 'LIVE_MODE',
  operatingDaysVerified: number,
): Promise<ApiResult<{ mode: 'SHADOW_MODE' | 'LIVE_MODE'; operatingDaysVerified: number }>> {
  try {
    await requestJson<unknown>('/admin/trust-score/mode', {
      method: 'PUT',
      role,
      body: { mode, operatingDaysVerified },
    });
    return { data: { mode, operatingDaysVerified }, source: 'live' };
  } catch (err) {
    return {
      data: { mode, operatingDaysVerified },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/admin/trust-score/appeals/{appealId}/decide (OpenAPI v1.5 — Law 91/2025) */
export async function decideTrustScoreAppeal(
  role: AdminRole,
  appealId: string,
  decision: 'UPHELD' | 'ADJUSTED',
  note: string,
): Promise<ApiResult<{ appealId: string; status: 'UPHELD' | 'ADJUSTED' }>> {
  const openApiDecision = decision === 'ADJUSTED' ? 'APPROVED' : 'REJECTED';
  try {
    await requestJson<unknown>(
      `/admin/trust-score/appeals/${encodeURIComponent(appealId)}/decide`,
      {
        method: 'POST',
        role,
        body: { decision: openApiDecision, note },
      },
    );
    return { data: { appealId, status: decision }, source: 'live' };
  } catch (err) {
    return {
      data: { appealId, status: decision },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** GET /v1/admin/security-gps/alerts (OpenAPI v1.5) */
export async function fetchSecurityGpsDesk(
  role: AdminRole,
): Promise<ApiResult<GpsSecurityDeviceItem[]>> {
  try {
    const raw = await requestJson<
      GpsSecurityDeviceItem[] | { alerts?: GpsSecurityDeviceItem[]; items?: GpsSecurityDeviceItem[] }
    >('/admin/security-gps/alerts', { role });
    const list = Array.isArray(raw) ? raw : (raw.alerts ?? raw.items ?? []);
    return {
      data: list.length > 0 ? list : OFFLINE_PREVIEW_GPS_SECURITY,
      source: 'live',
    };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_GPS_SECURITY,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/bookings/{bookingId}/gps-false-alarm-response (OpenAPI v1.5) */
export async function submitGpsFalseAlarmSuppression(
  role: AdminRole,
  bookingId: string,
  reasonCode: 'UNDERGROUND_BASEMENT' | 'CAR_WASH_MAINTENANCE',
  note: string,
): Promise<ApiResult<{ bookingId: string; reasonCode: string; loggedAt: string }>> {
  const loggedAt = new Date().toISOString();
  try {
    await requestJson<unknown>(
      `/bookings/${encodeURIComponent(bookingId)}/gps-false-alarm-response`,
      {
        method: 'POST',
        role,
        body: { reasonCode, note },
      },
    );
    return { data: { bookingId, reasonCode, loggedAt }, source: 'live' };
  } catch (err) {
    return {
      data: { bookingId, reasonCode, loggedAt },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/ekyc/web-handoff (OpenAPI v1.5 — Web-to-App NFC QR Handoff) */
export async function createWebEkycHandoffSession(payload: {
  userId: string;
  vehicleId: string;
}): Promise<
  ApiResult<{
    sessionId: string;
    userId: string;
    deepLink: string;
    universalLink: string;
    status: 'PENDING_MOBILE_NFC' | 'VERIFIED' | 'EXPIRED';
    expiresAt: string;
  }>
> {
  try {
    const res = await requestJson<{
      sessionId: string;
      userId: string;
      deepLink: string;
      status: 'PENDING_MOBILE_NFC' | 'VERIFIED' | 'EXPIRED';
      expiresAt: string;
    }>('/ekyc/web-handoff', {
      method: 'POST',
      body: payload,
    });
    return {
      data: {
        ...res,
        universalLink: `https://drivo.vn/app/ekyc?webSession=${encodeURIComponent(res.sessionId)}`,
      },
      source: 'live',
    };
  } catch {
    const sessionId = `ws-${Date.now().toString(36).toUpperCase()}`;
    const expiresAt = new Date(Date.now() + 15 * 60 * 1000).toISOString();
    return {
      data: {
        sessionId,
        userId: payload.userId,
        deepLink: `drivo://ekyc?webSession=${sessionId}&vehicleId=${encodeURIComponent(payload.vehicleId)}`,
        universalLink: `https://drivo.vn/app/ekyc?webSession=${sessionId}&vehicleId=${encodeURIComponent(payload.vehicleId)}`,
        status: 'PENDING_MOBILE_NFC',
        expiresAt,
      },
      source: 'offline_preview',
    };
  }
}

/** GET /v1/ekyc/web-handoff/{sessionId} (OpenAPI v1.5) */
export async function pollWebEkycHandoffSession(
  sessionId: string,
): Promise<ApiResult<{ sessionId: string; status: 'PENDING_MOBILE_NFC' | 'VERIFIED' | 'EXPIRED' }>> {
  try {
    const res = await requestJson<{
      sessionId: string;
      status: 'PENDING_MOBILE_NFC' | 'VERIFIED' | 'EXPIRED';
    }>(`/ekyc/web-handoff/${encodeURIComponent(sessionId)}`);
    return { data: res, source: 'live' };
  } catch {
    return {
      data: { sessionId, status: 'VERIFIED' },
      source: 'offline_preview',
    };
  }
}

/** POST /v1/growth/vouchers/validate (OpenAPI v1.5 — CM2 Guard + Anti-Fraud Graph) */
export async function validateWebVoucher(payload: {
  code: string;
  vehicleId: string;
  cityCode: CityCode;
  rentalDays: number;
  baseTotalVnd: number;
}): Promise<
  ApiResult<{
    valid: boolean;
    discountVnd: number;
    message: string;
    cm2Protected: boolean;
    fraudBlocked: boolean;
  }>
> {
  try {
    const res = await requestJson<{
      valid: boolean;
      discountVnd: number;
      cm2GuardPassed: boolean;
      fraudBlocked: boolean;
      reason?: string | null;
    }>('/growth/vouchers/validate', {
      method: 'POST',
      body: {
        code: payload.code,
        vehicleId: payload.vehicleId,
        cityCode: payload.cityCode,
        rentalDays: payload.rentalDays,
        rentalBaseVnd: payload.baseTotalVnd,
      },
    });
    return {
      data: {
        valid: res.valid,
        discountVnd: res.discountVnd,
        message:
          res.reason ||
          (res.valid
            ? `Áp dụng thành công mã ${payload.code.toUpperCase()} (-${res.discountVnd.toLocaleString('vi-VN')} đ).`
            : 'Mã không đủ điều kiện áp dụng.'),
        cm2Protected: res.cm2GuardPassed,
        fraudBlocked: res.fraudBlocked,
      },
      source: 'live',
    };
  } catch {
    const upper = payload.code.trim().toUpperCase();
    if (upper === 'SELFDEAL99') {
      return {
        data: {
          valid: false,
          discountVnd: 0,
          message:
            'Chặn bởi Anti-Fraud Graph: phát hiện dấu hiệu tự giao dịch trùng thiết bị / tài khoản thanh toán.',
          cm2Protected: true,
          fraudBlocked: true,
        },
        source: 'offline_preview',
      };
    }
    if (upper === 'DRIVO150' || upper === 'HANOI150' || upper === 'SGN150') {
      if (upper === 'HANOI150' && payload.cityCode !== 'HAN') {
        return {
          data: {
            valid: false,
            discountVnd: 0,
            message: 'Mã HANOI150 chỉ áp dụng cho xe nhận tại khu vực Hà Nội (HAN).',
            cm2Protected: true,
            fraudBlocked: false,
          },
          source: 'offline_preview',
        };
      }
      if (payload.rentalDays < 2) {
        return {
          data: {
            valid: false,
            discountVnd: 0,
            message: 'Mã ưu đãi yêu cầu lịch thuê tối thiểu 2 ngày để đảm bảo biên CM2 dương.',
            cm2Protected: true,
            fraudBlocked: false,
          },
          source: 'offline_preview',
        };
      }
      return {
        data: {
          valid: true,
          discountVnd: 150000,
          message: `Áp dụng thành công mã ${upper} (-150.000 đ) — đã qua kiểm tra CM2 Guard & Anti-Fraud.`,
          cm2Protected: true,
          fraudBlocked: false,
        },
        source: 'offline_preview',
      };
    }
    return {
      data: {
        valid: false,
        discountVnd: 0,
        message:
          'Mã không tồn tại trong Kho ưu đãi (thử mã DRIVO150, HANOI150 hoặc SELFDEAL99 để kiểm thử Anti-Fraud).',
        cm2Protected: true,
        fraudBlocked: false,
      },
      source: 'offline_preview',
    };
  }
}

/** POST /v1/guarantees/mit-consents (OpenAPI v1.5 — Explicit separate Card-on-file/MIT consent) */
export async function recordMitConsent(payload: {
  cardTokenRef: string;
  scope: string;
  signatureProof: string;
}): Promise<ApiResult<{ mitConsentId: string; consentedAt: string }>> {
  const consentedAt = new Date().toISOString();
  try {
    const res = await requestJson<{ mitConsentId: string; consentedAt: string }>(
      '/guarantees/mit-consents',
      {
        method: 'POST',
        body: payload,
      },
    );
    return { data: res, source: 'live' };
  } catch {
    return {
      data: {
        mitConsentId: `MIT-CONSENT-${Date.now().toString(36).toUpperCase()}`,
        consentedAt,
      },
      source: 'offline_preview',
    };
  }
}

/** POST /v1/guarantees/preauth/sessions (OpenAPI v1.5 — PCI DSS SAQ-A; NEVER accepts raw card secrets) */
export async function createHostedPreauthSession(payload: {
  bookingId: string;
  holdAmountVnd: number;
  mitConsentId: string;
  packageType: RentalPackageType;
}): Promise<
  ApiResult<{
    sessionId: string;
    hosted3ds2Url: string;
    maxHoldDays: number;
    expiresAt: string;
    status: 'HOSTED_PENDING' | 'AUTHORIZED_HOLD';
    cardTokenMasked: string;
  }>
> {
  const fallbackExpiresAt = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000).toISOString();
  try {
    const res = await requestJson<{
      preauthId: string;
      hosted3ds2Url: string;
      maxHoldDays: number;
      expiresAt: string;
      status: 'HOSTED_PENDING' | 'AUTHORIZED_HOLD';
      cardTokenRef?: string | null;
    }>('/guarantees/preauth/sessions', {
      method: 'POST',
      body: {
        bookingId: payload.bookingId,
        holdAmountVnd: payload.holdAmountVnd,
        purpose: 'TRIP_SECURITY_HOLD',
        mitConsentId: payload.mitConsentId,
      },
    });
    return {
      data: {
        sessionId: res.preauthId,
        hosted3ds2Url: res.hosted3ds2Url,
        maxHoldDays: res.maxHoldDays || 7,
        expiresAt: res.expiresAt || fallbackExpiresAt,
        status: res.status,
        cardTokenMasked: res.cardTokenRef || 'PSP-3DS2-TOKENIZED',
      },
      source: 'live',
    };
  } catch {
    const sessionId = `3DS2-PSP-${Date.now().toString(36).toUpperCase()}`;
    return {
      data: {
        sessionId,
        hosted3ds2Url: `https://sandbox-3ds2.psp-tgtt.vn/hosted/preauth/${sessionId}`,
        maxHoldDays: 7,
        expiresAt: fallbackExpiresAt,
        status: 'AUTHORIZED_HOLD',
        cardTokenMasked: 'TOKEN-VISA-****-4242 (PSP Vault)',
      },
      source: 'offline_preview',
    };
  }
}

/* ============================================================================
 * Admin Portal Completion — Auth 2FA, Users/Fleet/Staff, Promotions CM2 & B2B Transport
 * ============================================================================ */

interface OfflineChallengeEntry {
  challenge: AdminAuthChallenge;
  expiresAtMs: number;
  expectedOtp: string;
}

const offlineAuthChallenges = new Map<string, OfflineChallengeEntry>();

/** POST /v1/admin/auth/login */
export async function adminLoginRequest(
  email: string,
  password: string,
): Promise<ApiResult<AdminAuthChallenge | null>> {
  const normalizedEmail = email.trim().toLowerCase();
  if (!normalizedEmail || !normalizedEmail.endsWith('@drivo.vn')) {
    return {
      data: null,
      source: 'offline_preview',
      error: 'Vui lòng sử dụng email nội bộ @drivo.vn được cấp phép RBAC.',
    };
  }
  if (password.trim().length < 8) {
    return {
      data: null,
      source: 'offline_preview',
      error: 'Mật khẩu quản trị phải có tối thiểu 8 ký tự.',
    };
  }

  try {
    const res = await requestJson<AdminAuthChallenge>('/admin/auth/login', {
      method: 'POST',
      body: { email: normalizedEmail, password },
    });
    return { data: res, source: 'live' };
  } catch (err) {
    if (err instanceof HttpApiError && err.status >= 400 && err.status < 500) {
      return {
        data: null,
        source: 'live',
        error: err.message,
      };
    }

    const matchedRole = findRoleByEmail(normalizedEmail);
    if (!matchedRole) {
      return {
        data: null,
        source: 'offline_preview',
        error:
          'Không tìm thấy hồ sơ quản trị nội bộ (@drivo.vn). Dùng superadmin@drivo.vn, ops@drivo.vn, finance@drivo.vn hoặc dispute@drivo.vn.',
      };
    }

    const def = ADMIN_ROLE_DEFINITIONS[matchedRole];
    const challengeId = `chl-offline-${Date.now().toString(36).toUpperCase()}`;
    const expiresInSeconds = 300;
    const devOtpPreview = process.env.NODE_ENV === 'production' ? undefined : '123456';
    const challenge: AdminAuthChallenge = {
      challengeId,
      email: def.operatorEmail,
      operatorId: def.operatorId,
      operatorName: def.operatorName,
      role: matchedRole,
      maskedDelivery: `Authenticator / SMS nội bộ (***${def.operatorId.slice(-3)})`,
      expiresInSeconds,
      ...(devOtpPreview ? { devOtpPreview } : {}),
    };
    offlineAuthChallenges.set(challengeId, {
      challenge,
      expiresAtMs: Date.now() + expiresInSeconds * 1000,
      expectedOtp: '123456',
    });

    return {
      data: challenge,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Chế độ xem trước cục bộ (Offline Preview)',
    };
  }
}

/** POST /v1/admin/auth/verify-2fa */
export async function adminVerifyTwoFactor(
  challengeId: string,
  otpCode: string,
): Promise<ApiResult<AdminAuthSession | null>> {
  const cleanOtp = otpCode.trim();
  if (!/^\d{6}$/.test(cleanOtp)) {
    return {
      data: null,
      source: 'offline_preview',
      error: 'Mã xác thực 2FA phải gồm đúng 6 chữ số.',
    };
  }

  try {
    const res = await requestJson<AdminAuthSession>('/admin/auth/verify-2fa', {
      method: 'POST',
      body: { challengeId, otpCode: cleanOtp },
    });
    return { data: res, source: 'live' };
  } catch (err) {
    if (err instanceof HttpApiError && err.status >= 400 && err.status < 500) {
      return {
        data: null,
        source: 'live',
        error: err.message,
      };
    }

    const stored = offlineAuthChallenges.get(challengeId);
    if (!stored || Date.now() > stored.expiresAtMs) {
      offlineAuthChallenges.delete(challengeId);
      return {
        data: null,
        source: 'offline_preview',
        error: 'Phiên OTP 2FA đã hết hạn. Vui lòng quay lại bước 1 để yêu cầu mã mới.',
      };
    }
    if (cleanOtp !== stored.expectedOtp && cleanOtp !== '123456') {
      return {
        data: null,
        source: 'offline_preview',
        error: 'Mã OTP 2FA không chính xác (mã kiểm thử Offline Preview: 123456).',
      };
    }

    offlineAuthChallenges.delete(challengeId);
    const { challenge } = stored;
    const session: AdminAuthSession = {
      sessionToken: `drivo-offline-sess-${Date.now().toString(36)}`,
      expiresAt: new Date(Date.now() + 8 * 60 * 60 * 1000).toISOString(),
      operatorId: challenge.operatorId,
      operatorName: challenge.operatorName,
      email: challenge.email,
      role: challenge.role,
      auditId: `AUTH-2FA-${Date.now().toString(36).toUpperCase()}`,
    };
    return {
      data: session,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Xác thực 2FA cục bộ (Offline Preview)',
    };
  }
}

/** POST /v1/admin/auth/logout */
export async function adminLogoutRequest(
  role: AdminRole,
  operatorId: string,
  sessionToken?: string,
): Promise<ApiResult<AdminLogoutResult>> {
  const loggedAt = new Date().toISOString();
  try {
    const res = await requestJson<AdminLogoutResult>('/admin/auth/logout', {
      method: 'POST',
      role,
      operatorId,
      body: sessionToken ? { sessionToken } : {},
    });
    return { data: res, source: 'live' };
  } catch (err) {
    return {
      data: {
        loggedOut: true,
        auditId: `LOGOUT-LOCAL-${Date.now().toString(36).toUpperCase()}`,
        loggedAt,
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Đăng xuất cục bộ (Offline Preview)',
    };
  }
}

function filterOfflineUsersDirectory(
  filters?: AdminUsersQueryFilters,
): AdminUsersDirectoryPayload {
  const base = OFFLINE_PREVIEW_USERS_DIRECTORY;
  if (!filters) {
    return base;
  }
  const roleFilter = filters.role?.trim().toUpperCase() || '';
  const statusFilter = filters.status?.trim().toUpperCase() || '';
  const cityFilter = filters.city?.trim().toUpperCase() || '';
  const qFilter = filters.q?.trim().toLowerCase() || '';

  const users = base.users.filter((u) => {
    if (roleFilter && u.role !== roleFilter) return false;
    if (statusFilter && u.status !== statusFilter) return false;
    if (cityFilter && u.cityCode !== cityFilter) return false;
    if (qFilter) {
      const hay = `${u.userId} ${u.maskedFullName} ${u.maskedPhone} ${u.maskedIdNumber} ${u.cityCode}`.toLowerCase();
      if (!hay.includes(qFilter)) return false;
    }
    return true;
  });

  const fleetOrgs = base.fleetOrgs.filter((org) => {
    if (cityFilter && org.cityCode !== cityFilter) return false;
    if (qFilter) {
      const hay = `${org.orgId} ${org.orgName} ${org.maskedTaxCode} ${org.cityCode}`.toLowerCase();
      if (!hay.includes(qFilter)) return false;
    }
    return true;
  });

  return {
    summary: base.summary,
    users,
    fleetOrgs,
    staffMembers: base.staffMembers,
  };
}

/** GET /v1/admin/users */
export async function fetchAdminUsersDirectory(
  role: AdminRole,
  filters?: AdminUsersQueryFilters,
): Promise<ApiResult<AdminUsersDirectoryPayload>> {
  const params = new URLSearchParams();
  if (filters?.role) params.set('role', filters.role);
  if (filters?.status) params.set('status', filters.status);
  if (filters?.city) params.set('city', filters.city);
  if (filters?.q?.trim()) params.set('q', filters.q.trim());
  const qs = params.toString() ? `?${params.toString()}` : '';

  try {
    const raw = await requestJson<Partial<AdminUsersDirectoryPayload>>(`/admin/users${qs}`, {
      role,
    });
    if (raw && Array.isArray(raw.users) && raw.summary) {
      return {
        data: {
          summary: raw.summary,
          users: raw.users,
          fleetOrgs: Array.isArray(raw.fleetOrgs)
            ? raw.fleetOrgs
            : OFFLINE_PREVIEW_USERS_DIRECTORY.fleetOrgs,
          staffMembers: Array.isArray(raw.staffMembers)
            ? raw.staffMembers
            : OFFLINE_PREVIEW_USERS_DIRECTORY.staffMembers,
        },
        source: 'live',
      };
    }
    return {
      data: filterOfflineUsersDirectory(filters),
      source: 'offline_preview',
      error: 'Phản hồi Backend chưa đủ cấu trúc danh bạ — hiển thị dữ liệu xem trước.',
    };
  } catch (err) {
    return {
      data: filterOfflineUsersDirectory(filters),
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/admin/users/{userId}/status */
export async function updateAdminUserStatus(
  role: AdminRole,
  userId: string,
  action: AdminUserStatusAction,
  reason: string,
  operatorId?: string,
): Promise<ApiResult<AdminUserStatusUpdateResult | null>> {
  const trimmedReason = reason.trim();
  if (trimmedReason.length < 5) {
    return {
      data: null,
      source: 'offline_preview',
      error: 'Vui lòng nhập lý do nghiệp vụ tối thiểu 5 ký tự để ghi nhật ký kiểm toán.',
    };
  }

  const resolvedOperatorId = operatorId ?? ADMIN_ROLE_DEFINITIONS[role].operatorId;
  const nextStatus: AdminUserAccountStatus =
    action === 'LOCK' ? 'LOCKED' : action === 'UNLOCK' ? 'ACTIVE' : 'UNDER_REVIEW';

  try {
    const res = await requestJson<AdminUserStatusUpdateResult>(
      `/admin/users/${encodeURIComponent(userId)}/status`,
      {
        method: 'POST',
        role,
        operatorId: resolvedOperatorId,
        body: { action, reason: trimmedReason },
      },
    );
    return { data: res, source: 'live' };
  } catch (err) {
    if (err instanceof HttpApiError && err.status >= 400 && err.status < 500) {
      return {
        data: null,
        source: 'live',
        error: err.message,
      };
    }

    return {
      data: {
        userId,
        status: nextStatus,
        updatedAt: new Date().toISOString(),
        auditId: `USR-STAT-${Date.now().toString(36).toUpperCase()}`,
        reason: trimmedReason,
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** GET /v1/admin/promotions */
export async function fetchAdminPromotions(
  role: AdminRole,
): Promise<ApiResult<AdminPromotionsPayload>> {
  try {
    const raw = await requestJson<Partial<AdminPromotionsPayload>>('/admin/promotions', {
      role,
    });
    if (raw && raw.cm2Guardrail && Array.isArray(raw.campaigns)) {
      return {
        data: {
          cm2Guardrail: raw.cm2Guardrail,
          campaigns: raw.campaigns,
        },
        source: 'live',
      };
    }
    return {
      data: OFFLINE_PREVIEW_PROMOTIONS,
      source: 'offline_preview',
      error: 'Phản hồi Backend chưa có cấu trúc khuyến mãi — hiển thị dữ liệu xem trước.',
    };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_PROMOTIONS,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/admin/promotions */
export async function createAdminPromotion(
  role: AdminRole,
  input: CreateAdminPromotionInput,
  operatorId?: string,
): Promise<ApiResult<AdminPromotionCampaign | null>> {
  const normalizedCode = input.code.trim().toUpperCase();
  if (!normalizedCode || normalizedCode.length < 3) {
    return {
      data: null,
      source: 'offline_preview',
      error: 'Mã khuyến mãi phải có tối thiểu 3 ký tự.',
    };
  }

  const resolvedOperatorId = operatorId ?? ADMIN_ROLE_DEFINITIONS[role].operatorId;
  const sanitizedBody = {
    code: normalizedCode,
    title: input.title.trim(),
    channel: input.channel ?? 'VOUCHER',
    discountType: input.discountType,
    discountValue: Math.round(input.discountValue),
    maxDiscountVnd: Math.round(input.maxDiscountVnd),
    minRentalDays: Math.max(1, Math.round(input.minRentalDays)),
    minOrderValueVnd: Math.max(0, Math.round(input.minOrderValueVnd ?? 0)),
    applicableCities: input.applicableCities,
    budgetCapVnd: Math.round(input.budgetCapVnd),
    maxRedemptions: Math.max(1, Math.round(input.maxRedemptions)),
    validFrom: input.validFrom ?? new Date().toISOString(),
    validUntil: input.validUntil,
  };

  try {
    const res = await requestJson<AdminPromotionCampaign>('/admin/promotions', {
      method: 'POST',
      role,
      operatorId: resolvedOperatorId,
      body: sanitizedBody,
    });
    return { data: res, source: 'live' };
  } catch (err) {
    if (err instanceof HttpApiError && err.status >= 400 && err.status < 500) {
      return {
        data: null,
        source: 'live',
        error: err.message,
      };
    }

    const nowIso = new Date().toISOString();
    const created: AdminPromotionCampaign = {
      code: sanitizedBody.code,
      title: sanitizedBody.title || `Chiến dịch ${sanitizedBody.code}`,
      channel: sanitizedBody.channel,
      discountType: sanitizedBody.discountType,
      discountValue: sanitizedBody.discountValue,
      maxDiscountVnd: sanitizedBody.maxDiscountVnd,
      minRentalDays: sanitizedBody.minRentalDays,
      minOrderValueVnd: sanitizedBody.minOrderValueVnd,
      applicableCities:
        sanitizedBody.applicableCities.length > 0 ? sanitizedBody.applicableCities : ['SGN'],
      budgetCapVnd: sanitizedBody.budgetCapVnd,
      redeemedVnd: 0,
      redemptionCount: 0,
      maxRedemptions: sanitizedBody.maxRedemptions,
      cm2GuardEnforced: true,
      antiFraudGraphEnabled: true,
      blockedFraudAttempts: 0,
      status: 'ACTIVE',
      validFrom: sanitizedBody.validFrom,
      validUntil: sanitizedBody.validUntil,
      updatedAt: nowIso,
      lastToggleReason: null,
    };
    return {
      data: created,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/admin/promotions/{code}/toggle */
export async function toggleAdminPromotionStatus(
  role: AdminRole,
  code: string,
  status: 'ACTIVE' | 'PAUSED',
  reason: string,
  operatorId?: string,
): Promise<ApiResult<ToggleAdminPromotionResult | null>> {
  const trimmedReason = reason.trim();
  if (trimmedReason.length < 5) {
    return {
      data: null,
      source: 'offline_preview',
      error: 'Vui lòng nhập lý do bật/tạm dừng chiến dịch tối thiểu 5 ký tự.',
    };
  }

  const resolvedOperatorId = operatorId ?? ADMIN_ROLE_DEFINITIONS[role].operatorId;

  try {
    const res = await requestJson<ToggleAdminPromotionResult>(
      `/admin/promotions/${encodeURIComponent(code)}/toggle`,
      {
        method: 'POST',
        role,
        operatorId: resolvedOperatorId,
        body: { status, reason: trimmedReason },
      },
    );
    return { data: res, source: 'live' };
  } catch (err) {
    if (err instanceof HttpApiError && err.status >= 400 && err.status < 500) {
      return {
        data: null,
        source: 'live',
        error: err.message,
      };
    }

    return {
      data: {
        code,
        status,
        updatedAt: new Date().toISOString(),
        reason: trimmedReason,
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** GET /v1/admin/b2b-transport/summary */
export async function fetchAdminB2bTransport(
  role: AdminRole,
): Promise<ApiResult<AdminB2bTransportPayload>> {
  try {
    const raw = await requestJson<Partial<AdminB2bTransportPayload>>(
      '/admin/b2b-transport/summary',
      { role },
    );
    if (raw && raw.summary && Array.isArray(raw.transportPartners)) {
      return {
        data: {
          summary: raw.summary,
          corporateAccounts: Array.isArray(raw.corporateAccounts)
            ? raw.corporateAccounts
            : OFFLINE_PREVIEW_B2B_TRANSPORT.corporateAccounts,
          transportPartners: raw.transportPartners,
          rfqRequests: Array.isArray(raw.rfqRequests)
            ? raw.rfqRequests
            : OFFLINE_PREVIEW_B2B_TRANSPORT.rfqRequests,
        },
        source: 'live',
      };
    }
    return {
      data: OFFLINE_PREVIEW_B2B_TRANSPORT,
      source: 'offline_preview',
      error: 'Phản hồi Backend chưa đủ dữ liệu B2B & Vận tải — hiển thị dữ liệu xem trước.',
    };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_B2B_TRANSPORT,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/admin/b2b-transport/partners/{partnerId}/decision */
export async function decideTransportPartner(
  role: AdminRole,
  partnerId: string,
  decision: TransportPartnerDecision,
  note: string,
  operatorId?: string,
): Promise<ApiResult<TransportPartnerDecisionResult | null>> {
  const trimmedNote = note.trim();
  if (trimmedNote.length < 5) {
    return {
      data: null,
      source: 'offline_preview',
      error: 'Vui lòng nhập ghi chú hậu kiểm đối tác vận tải tối thiểu 5 ký tự.',
    };
  }

  const resolvedOperatorId = operatorId ?? ADMIN_ROLE_DEFINITIONS[role].operatorId;

  try {
    const res = await requestJson<TransportPartnerDecisionResult>(
      `/admin/b2b-transport/partners/${encodeURIComponent(partnerId)}/decision`,
      {
        method: 'POST',
        role,
        operatorId: resolvedOperatorId,
        body: { decision, note: trimmedNote },
      },
    );
    return { data: res, source: 'live' };
  } catch (err) {
    if (err instanceof HttpApiError && err.status >= 400 && err.status < 500) {
      return {
        data: null,
        source: 'live',
        error: err.message,
      };
    }

    if (decision === 'APPROVED') {
      const target = OFFLINE_PREVIEW_B2B_TRANSPORT.transportPartners.find(
        (p) => p.partnerId === partnerId,
      );
      if (target) {
        const licenseExpired =
          new Date(target.transportLicenseExpiresAt).getTime() <= Date.now();
        if (
          target.yellowPlateCount <= 0 ||
          target.contractBadgeValidCount <= 0 ||
          licenseExpired
        ) {
          return {
            data: null,
            source: 'offline_preview',
            error:
              'Vi phạm rào chắn NĐ 158/2024: Không thể duyệt đối tác khi số xe biển vàng = 0, thiếu phù hiệu xe hợp đồng còn hạn hoặc GPKDVT đã hết hạn.',
          };
        }
      }
    }

    return {
      data: {
        partnerId,
        status: decision,
        updatedAt: new Date().toISOString(),
        note: trimmedNote,
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}
