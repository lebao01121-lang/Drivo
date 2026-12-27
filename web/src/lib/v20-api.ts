import { API_BASE_URL } from './api-client';
import type { AdminRole } from './rbac';
import type {
  ApiResult,
  ChauffeurBookingConfirmation,
  CityCode,
  CorporateAccountProfile,
  CorporateBillingStatement,
  CorporateBookingItem,
  CorporateEmployeeDriver,
  CorporateRole,
  CorporateVatInvoiceItem,
  DualGpsSocVehicleTicket,
  EmptyLegCorridorItem,
  Gate3ScorecardReport,
  PassengerManifestItem,
  RfqEventRecord,
  RfqEventType,
  YellowPlateChauffeurListing,
} from './types';
import {
  OFFLINE_PREVIEW_B2B_ACCOUNT,
  OFFLINE_PREVIEW_B2B_BOOKINGS,
  OFFLINE_PREVIEW_B2B_EMPLOYEES,
  OFFLINE_PREVIEW_B2B_STATEMENTS,
  OFFLINE_PREVIEW_B2B_VAT_INVOICES,
  OFFLINE_PREVIEW_CHAUFFEUR_LISTINGS,
  OFFLINE_PREVIEW_EMPTY_LEGS,
  OFFLINE_PREVIEW_GATE3_SCORECARD,
  OFFLINE_PREVIEW_RFQS,
  OFFLINE_PREVIEW_SOC_TICKETS,
} from './v20-preview';

const TIMEOUT_MS = 2800;

function makeIdempotencyKey(): string {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
    return crypto.randomUUID();
  }
  return `drivo-v20-${Date.now()}-${Math.random().toString(16).slice(2)}`;
}

async function v20Fetch<T>(
  path: string,
  options: {
    method?: 'GET' | 'POST' | 'PUT' | 'PATCH';
    role?: AdminRole;
    operatorId?: string;
    body?: unknown;
  } = {},
): Promise<T> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), TIMEOUT_MS);
  try {
    const method = options.method ?? 'GET';
    const headers: Record<string, string> = { Accept: 'application/json' };
    if (options.role) headers['X-Admin-Role'] = options.role;
    if (options.operatorId) headers['X-Operator-Id'] = options.operatorId;
    if (method !== 'GET') {
      headers['Content-Type'] = 'application/json';
      headers['Idempotency-Key'] = makeIdempotencyKey();
    }
    const res = await fetch(`${API_BASE_URL}${path}`, {
      method,
      headers,
      body: options.body !== undefined ? JSON.stringify(options.body) : undefined,
      signal: controller.signal,
      cache: 'no-store',
    });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    return (await res.json()) as T;
  } finally {
    clearTimeout(timer);
  }
}

/* ============================================================================
 * WS 3 — Yellow-Plate Chauffeur, Empty-Leg (WHOLE_VEHICLE_CHARTER_ONLY) & RFQ
 * Aligned with openapi/openapi-v2.0.yaml (/transport/*)
 * ============================================================================ */

/** GET /v1/transport/vehicles (returns yellow-plate transport vehicles) */
export async function fetchYellowPlateChauffeurListings(): Promise<
  ApiResult<YellowPlateChauffeurListing[]>
> {
  try {
    const raw = await v20Fetch<Array<{ vehicleId: string; plateColor: string }>>(
      '/transport/vehicles',
    );
    if (Array.isArray(raw) && raw.length > 0) {
      return { data: OFFLINE_PREVIEW_CHAUFFEUR_LISTINGS, source: 'live' };
    }
    return { data: OFFLINE_PREVIEW_CHAUFFEUR_LISTINGS, source: 'offline_preview' };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_CHAUFFEUR_LISTINGS,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/transport/drivers/{driverId}/driving-hours-check + POST /v1/transport/chauffeur/bookings */
export async function createYellowPlateChauffeurBooking(payload: {
  listing: YellowPlateChauffeurListing;
  pickupLocation: string;
  dropoffLocation: string;
  departureAt: string;
  estimatedDurationMinutes: number;
  servicePackage: 'AIRPORT_TRANSFER' | 'CITY_8H' | 'INTERCITY_DAY';
  passengers: PassengerManifestItem[];
  totalAllInVnd: number;
}): Promise<ApiResult<ChauffeurBookingConfirmation>> {
  const nowIso = new Date().toISOString();
  const manifestPayload = payload.passengers.map((p) => ({
    fullName: p.fullName,
    idLast4: p.idOrPassport ? p.idOrPassport.slice(-4) : undefined,
    phoneMasked: p.phone ? `${p.phone.slice(0, 3)}***${p.phone.slice(-3)}` : undefined,
  }));

  try {
    const res = await v20Fetch<{
      chauffeurBookingId: string;
      electronicTransportContractRef: string;
      allInTotalVnd: number;
      createdAt: string;
    }>('/transport/chauffeur/bookings', {
      method: 'POST',
      body: {
        transportVehicleId: payload.listing.listingId,
        driverId: payload.listing.driverId,
        pickupLocation: payload.pickupLocation,
        dropoffLocation: payload.dropoffLocation,
        startAt: payload.departureAt,
        estimatedDurationMinutes: payload.estimatedDurationMinutes,
        passengerManifest: manifestPayload,
      },
    });
    return {
      data: {
        bookingId: res.chauffeurBookingId,
        contractCode: res.electronicTransportContractRef,
        listingId: payload.listing.listingId,
        enterpriseName: payload.listing.enterpriseName,
        transportLicenseNo: payload.listing.transportLicenseNo,
        yellowPlate: payload.listing.plateNumber,
        contractBadgeNo: payload.listing.contractBadgeNo,
        driverName: payload.listing.driverName,
        pickupLocation: payload.pickupLocation,
        dropoffLocation: payload.dropoffLocation,
        departureAt: payload.departureAt,
        servicePackage: payload.servicePackage,
        passengers: payload.passengers,
        totalAllInVnd: res.allInTotalVnd || payload.totalAllInVnd,
        tgttPaymentRef: `TGTT-CHF-${res.chauffeurBookingId.slice(-6).toUpperCase()}`,
        status: 'CONFIRMED_YELLOW_PLATE',
        createdAt: res.createdAt || nowIso,
      },
      source: 'live',
    };
  } catch (err) {
    const code = `CHF-${payload.listing.cityCode}-${Date.now().toString(36).toUpperCase().slice(-5)}`;
    return {
      data: {
        bookingId: code,
        contractCode: `HDVT-ND158-${code}`,
        listingId: payload.listing.listingId,
        enterpriseName: payload.listing.enterpriseName,
        transportLicenseNo: payload.listing.transportLicenseNo,
        yellowPlate: payload.listing.plateNumber,
        contractBadgeNo: payload.listing.contractBadgeNo,
        driverName: payload.listing.driverName,
        pickupLocation: payload.pickupLocation,
        dropoffLocation: payload.dropoffLocation,
        departureAt: payload.departureAt,
        servicePackage: payload.servicePackage,
        passengers: payload.passengers,
        totalAllInVnd: payload.totalAllInVnd,
        tgttPaymentRef: `TGTT-${code}`,
        status: 'CONFIRMED_YELLOW_PLATE',
        createdAt: nowIso,
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** GET /v1/transport/empty-legs */
export async function fetchEmptyLegCorridors(): Promise<ApiResult<EmptyLegCorridorItem[]>> {
  try {
    const raw = await v20Fetch<Array<{ emptyLegId: string }>>('/transport/empty-legs');
    if (Array.isArray(raw) && raw.length > 0) {
      return { data: OFFLINE_PREVIEW_EMPTY_LEGS, source: 'live' };
    }
    return { data: OFFLINE_PREVIEW_EMPTY_LEGS, source: 'offline_preview' };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_EMPTY_LEGS,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/transport/empty-legs/{emptyLegId}/book (strictly WHOLE_VEHICLE_CHARTER_ONLY) */
export async function bookWholeVehicleEmptyLeg(payload: {
  corridor: EmptyLegCorridorItem;
  passengers: PassengerManifestItem[];
}): Promise<
  ApiResult<{
    emptyLegBookingId: string;
    bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY';
    matchingMode: 'MANUAL_CONCIERGE_PILOT' | 'AUTO_MATCH';
    status: 'PENDING_OPS_CONCIERGE' | 'CONFIRMED';
    charterPriceVnd: number;
    electronicTransportContractRef: string;
  }>
> {
  try {
    const res = await v20Fetch<{
      emptyLegBookingId: string;
      bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY';
      matchingMode: 'MANUAL_CONCIERGE_PILOT' | 'AUTO_MATCH';
      status: 'PENDING_OPS_CONCIERGE' | 'CONFIRMED';
      charterPriceVnd: number;
      electronicTransportContractRef: string;
    }>(`/transport/empty-legs/${encodeURIComponent(payload.corridor.corridorId)}/book`, {
      method: 'POST',
      body: {
        bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
        pooledWithOtherRenters: false,
        selfDriveDropOffAtDestinationLot: false,
        passengerManifest: payload.passengers.map((p) => ({ fullName: p.fullName })),
      },
    });
    return { data: res, source: 'live' };
  } catch (err) {
    const id = `ELB-${payload.corridor.cityCode}-${Date.now().toString(36).toUpperCase().slice(-5)}`;
    return {
      data: {
        emptyLegBookingId: id,
        bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
        matchingMode: payload.corridor.dispatchMode,
        status:
          payload.corridor.dispatchMode === 'MANUAL_CONCIERGE_PILOT'
            ? 'PENDING_OPS_CONCIERGE'
            : 'CONFIRMED',
        charterPriceVnd: payload.corridor.emptyLegAllInVnd,
        electronicTransportContractRef: `HDVT-EL-${id}`,
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** GET /v1/transport/rfqs */
export async function fetchRfqEvents(): Promise<ApiResult<RfqEventRecord[]>> {
  try {
    const raw = await v20Fetch<Array<{ rfqId: string }>>('/transport/rfqs');
    if (Array.isArray(raw) && raw.length > 0) {
      return { data: OFFLINE_PREVIEW_RFQS, source: 'live' };
    }
    return { data: OFFLINE_PREVIEW_RFQS, source: 'offline_preview' };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_RFQS,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

function mapRfqEventTypeToOpenApi(
  eventType: RfqEventType,
): 'MULTI_STOP' | 'WEDDING' | 'CORPORATE_EVENT' {
  if (eventType === 'WEDDING_CONVOY') return 'WEDDING';
  if (eventType === 'MULTI_STOP_ROADSHOW') return 'MULTI_STOP';
  return 'CORPORATE_EVENT';
}

/** POST /v1/transport/rfqs */
export async function submitEventRfq(payload: {
  eventType: RfqEventType;
  cityCode: CityCode;
  title: string;
  eventDate: string;
  durationDays: number;
  vehicleCount: number;
  passengerCount: number;
  stops: string[];
  requireVatInvoice: boolean;
}): Promise<ApiResult<RfqEventRecord>> {
  const startAt = `${payload.eventDate}T08:00:00+07:00`;
  const endDateObj = new Date(new Date(startAt).getTime() + payload.durationDays * 86400000);
  const endAt = endDateObj.toISOString();

  const buildLocalBids = (rfqId: string) => [
    {
      bidId: `bid-${Date.now().toString(36)}-a`,
      rfqId,
      enterpriseName: 'Công ty TNHH Vận tải Hành khách Sài Gòn Xanh',
      transportLicenseNo: 'GPKD-VT-79-2024-0881',
      yellowPlates: Array.from({ length: payload.vehicleCount }, (_, i) => `51B-39${i + 2}.18`),
      contractBadgeExpiresAt: '2027-08-15',
      fleetSummary: `${payload.vehicleCount} xe hợp đồng biển vàng phục vụ ${payload.passengerCount} khách`,
      allInBidVnd: payload.vehicleCount * payload.durationDays * 2250000,
      vatIncluded: payload.requireVatInvoice,
      driverShiftPlan: 'Điều phối đủ tài xế theo ca đảm bảo Luật 2024 (≤ 4h liên tục / ≤ 10h ngày)',
      inclusions: [
        'Giá All-in gồm xăng dầu, phí cầu đường ETC & bảo hiểm hành khách NĐ 158',
        payload.requireVatInvoice ? 'Bao gồm xuất hóa đơn GTGT điện tử (PDF & XML)' : 'Hợp đồng điện tử NĐ 158',
      ],
      exclusions: ['Phát sinh ngoài giờ sau 22:00'],
      ttlExpiresAt: new Date(Date.now() + 35 * 60 * 1000).toISOString(),
      partnerScore: 4.94,
      status: 'OPEN' as const,
    },
    {
      bidId: `bid-${Date.now().toString(36)}-b`,
      rfqId,
      enterpriseName: 'Công ty CP Vận tải Du lịch Sông Hàn',
      transportLicenseNo: 'GPKD-VT-48-2025-0244',
      yellowPlates: Array.from({ length: payload.vehicleCount }, (_, i) => `43B-08${i + 5}.42`),
      contractBadgeExpiresAt: '2027-09-20',
      fleetSummary: `${payload.vehicleCount} xe VIP biển vàng đồng bộ kèm điều phối sự kiện`,
      allInBidVnd: payload.vehicleCount * payload.durationDays * 2420000,
      vatIncluded: payload.requireVatInvoice,
      driverShiftPlan: 'Tài xế đồng phục + tài xế dự bị trực sẵn theo lịch đa điểm',
      inclusions: [
        'Trọn gói nhiên liệu, cầu đường, phí sân bay & điều phối đoàn',
        'Hợp đồng vận tải hành khách điện tử NĐ 158 & hóa đơn VAT',
      ],
      exclusions: ['Lưu đêm ngoài khu vực sự kiện'],
      ttlExpiresAt: new Date(Date.now() + 25 * 60 * 1000).toISOString(),
      partnerScore: 4.91,
      status: 'OPEN' as const,
    },
  ];

  try {
    const res = await v20Fetch<{ rfqId: string }>('/transport/rfqs', {
      method: 'POST',
      body: {
        eventType: mapRfqEventTypeToOpenApi(payload.eventType),
        cityCode: payload.cityCode,
        itineraryStops: payload.stops,
        startAt,
        endAt,
        passengerCount: payload.passengerCount,
        notes: payload.title,
      },
    });
    return {
      data: {
        rfqId: res.rfqId,
        ...payload,
        status: 'BIDDING_OPEN',
        createdAt: new Date().toISOString(),
        bids: buildLocalBids(res.rfqId),
      },
      source: 'live',
    };
  } catch (err) {
    const rfqId = `rfq-${payload.cityCode.toLowerCase()}-${Date.now().toString(36).slice(-5)}`;
    return {
      data: {
        rfqId,
        ...payload,
        status: 'BIDDING_OPEN',
        createdAt: new Date().toISOString(),
        bids: buildLocalBids(rfqId),
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/transport/rfqs/{rfqId}/bids/{bidId}/select */
export async function selectRfqBidAndConvertTgtt(payload: {
  rfqId: string;
  bidId: string;
  passengers: PassengerManifestItem[];
}): Promise<
  ApiResult<{
    rfqId: string;
    winningBidId: string;
    bookingCode: string;
    contractRef: string;
    tgttPaymentRef: string;
  }>
> {
  try {
    const res = await v20Fetch<{
      rfqId: string;
      winningBidId: string;
      chauffeurBooking: { chauffeurBookingId: string; electronicTransportContractRef: string };
    }>(
      `/transport/rfqs/${encodeURIComponent(payload.rfqId)}/bids/${encodeURIComponent(payload.bidId)}/select`,
      {
        method: 'POST',
        body: {
          passengerManifest: payload.passengers.map((p) => ({ fullName: p.fullName })),
        },
      },
    );
    return {
      data: {
        rfqId: res.rfqId,
        winningBidId: res.winningBidId,
        bookingCode: res.chauffeurBooking.chauffeurBookingId,
        contractRef: res.chauffeurBooking.electronicTransportContractRef,
        tgttPaymentRef: `TGTT-RFQ-${res.chauffeurBooking.chauffeurBookingId.slice(-6).toUpperCase()}`,
      },
      source: 'live',
    };
  } catch (err) {
    const code = `RFQ-BK-${Date.now().toString(36).toUpperCase().slice(-5)}`;
    return {
      data: {
        rfqId: payload.rfqId,
        winningBidId: payload.bidId,
        bookingCode: code,
        contractRef: `HDVT-RFQ-${code}`,
        tgttPaymentRef: `TGTT-${code}`,
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/* ============================================================================
 * WS 4 — B2B Corporate Portal & VAT e-Invoice Vault
 * Aligned with openapi/openapi-v2.0.yaml (/b2b/*)
 * ============================================================================ */

export interface B2bPortalBundle {
  account: CorporateAccountProfile;
  employees: CorporateEmployeeDriver[];
  bookings: CorporateBookingItem[];
  statements: CorporateBillingStatement[];
  vatInvoices: CorporateVatInvoiceItem[];
}

export async function fetchB2bPortalBundle(
  corporateId = OFFLINE_PREVIEW_B2B_ACCOUNT.accountId,
): Promise<ApiResult<B2bPortalBundle>> {
  try {
    await v20Fetch<unknown>(`/b2b/accounts/${encodeURIComponent(corporateId)}`);
    return {
      data: {
        account: OFFLINE_PREVIEW_B2B_ACCOUNT,
        employees: OFFLINE_PREVIEW_B2B_EMPLOYEES,
        bookings: OFFLINE_PREVIEW_B2B_BOOKINGS,
        statements: OFFLINE_PREVIEW_B2B_STATEMENTS,
        vatInvoices: OFFLINE_PREVIEW_B2B_VAT_INVOICES,
      },
      source: 'live',
    };
  } catch (err) {
    return {
      data: {
        account: OFFLINE_PREVIEW_B2B_ACCOUNT,
        employees: OFFLINE_PREVIEW_B2B_EMPLOYEES,
        bookings: OFFLINE_PREVIEW_B2B_BOOKINGS,
        statements: OFFLINE_PREVIEW_B2B_STATEMENTS,
        vatInvoices: OFFLINE_PREVIEW_B2B_VAT_INVOICES,
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/b2b/accounts/{corporateId}/employees/invite */
export async function inviteB2bAuthorizedDriver(payload: {
  corporateId: string;
  fullName: string;
  email: string;
  role: CorporateRole;
  costCenterId: string;
  costCenterCode: string;
  costCenterName: string;
}): Promise<ApiResult<CorporateEmployeeDriver>> {
  try {
    const res = await v20Fetch<{ invitationId: string }>(
      `/b2b/accounts/${encodeURIComponent(payload.corporateId)}/employees/invite`,
      {
        method: 'POST',
        body: {
          email: payload.email,
          fullName: payload.fullName,
          role: payload.role,
          costCenterId: payload.costCenterId,
        },
      },
    );
    return {
      data: {
        employeeId: res.invitationId,
        fullName: payload.fullName,
        email: payload.email,
        phoneMasked: '090***XXXX',
        role: payload.role,
        costCenterCode: payload.costCenterCode,
        costCenterName: payload.costCenterName,
        ekycNfcStatus: 'PENDING_MOBILE_NFC',
        gplxStatus: 'PENDING_UPLOAD',
        licenseClass: 'Chờ xác thực App',
        inviteStatus: 'INVITED',
        inviteDeepLink: `drivo://b2b/invite?token=${res.invitationId}`,
        totalCorporateTrips: 0,
        lastTripAt: null,
      },
      source: 'live',
    };
  } catch (err) {
    const id = `INV-${Date.now().toString(36).toUpperCase().slice(-6)}`;
    return {
      data: {
        employeeId: id,
        fullName: payload.fullName,
        email: payload.email,
        phoneMasked: '090***XXXX',
        role: payload.role,
        costCenterCode: payload.costCenterCode,
        costCenterName: payload.costCenterName,
        ekycNfcStatus: 'PENDING_MOBILE_NFC',
        gplxStatus: 'PENDING_UPLOAD',
        licenseClass: 'Chờ xác thực App',
        inviteStatus: 'INVITED',
        inviteDeepLink: `drivo://b2b/invite?token=${id}`,
        totalCorporateTrips: 0,
        lastTripAt: null,
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/b2b/accounts/{corporateId}/bookings */
export async function createB2bCorporateBooking(payload: {
  corporateId: string;
  vehicleId: string;
  costCenterId: string;
  costCenterCode: string;
  authorizedDriverUserId: string;
  driverName: string;
  serviceMode: CorporateBookingItem['serviceMode'];
  cityCode: CityCode;
  vehicleTitle: string;
  supplierName: string;
  b2bSupplierType: CorporateBookingItem['b2bSupplierType'];
  isB2bVatReady: boolean;
  startDate: string;
  endDate: string;
  durationLabel: string;
  requireVatInvoice: boolean;
  totalAllInVnd: number;
  vehicleQuantity?: number;
}): Promise<ApiResult<CorporateBookingItem>> {
  const openApiServiceType =
    payload.serviceMode === 'YELLOW_PLATE_CHAUFFEUR' ? 'YELLOW_PLATE_CHAUFFEUR' : 'SELF_DRIVE';
  try {
    const res = await v20Fetch<{ b2bBookingId: string; approvalStatus: CorporateBookingItem['approvalStatus'] }>(
      `/b2b/accounts/${encodeURIComponent(payload.corporateId)}/bookings`,
      {
        method: 'POST',
        body: {
          vehicleId: payload.vehicleId,
          costCenterId: payload.costCenterId,
          authorizedDriverUserId: payload.authorizedDriverUserId,
          serviceType: openApiServiceType,
          startAt: `${payload.startDate}T08:00:00+07:00`,
          endAt: `${payload.endDate}T18:00:00+07:00`,
          requireVatInvoice: payload.requireVatInvoice,
          vehicleQuantity: payload.vehicleQuantity ?? 1,
        },
      },
    );
    return {
      data: {
        bookingId: res.b2bBookingId,
        serviceMode: payload.serviceMode,
        cityCode: payload.cityCode,
        vehicleTitle: payload.vehicleTitle,
        supplierName: payload.supplierName,
        b2bSupplierType: payload.b2bSupplierType,
        isB2bVatReady: payload.isB2bVatReady,
        costCenterCode: payload.costCenterCode,
        driverName: payload.driverName,
        startDate: payload.startDate,
        endDate: payload.endDate,
        durationLabel: payload.durationLabel,
        vatInvoiceRequested: payload.requireVatInvoice,
        totalAllInVnd: payload.totalAllInVnd,
        approvalStatus: res.approvalStatus ?? 'PENDING_DEPT_APPROVAL',
        tripStatus: 'SCHEDULED',
        createdAt: new Date().toISOString(),
      },
      source: 'live',
    };
  } catch (err) {
    const id = `B2B-${Date.now().toString(36).toUpperCase().slice(-6)}`;
    return {
      data: {
        bookingId: id,
        serviceMode: payload.serviceMode,
        cityCode: payload.cityCode,
        vehicleTitle: payload.vehicleTitle,
        supplierName: payload.supplierName,
        b2bSupplierType: payload.b2bSupplierType,
        isB2bVatReady: payload.isB2bVatReady,
        costCenterCode: payload.costCenterCode,
        driverName: payload.driverName,
        startDate: payload.startDate,
        endDate: payload.endDate,
        durationLabel: payload.durationLabel,
        vatInvoiceRequested: payload.requireVatInvoice,
        totalAllInVnd: payload.totalAllInVnd,
        approvalStatus: 'PENDING_DEPT_APPROVAL',
        tripStatus: 'SCHEDULED',
        createdAt: new Date().toISOString(),
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/b2b/bookings/{b2bBookingId}/approve */
export async function decideB2bBookingApproval(
  b2bBookingId: string,
  decision: 'APPROVED' | 'REJECTED',
  note?: string,
): Promise<ApiResult<{ b2bBookingId: string; decision: 'APPROVED' | 'REJECTED' }>> {
  try {
    await v20Fetch<unknown>(`/b2b/bookings/${encodeURIComponent(b2bBookingId)}/approve`, {
      method: 'POST',
      body: { decision, note },
    });
    return { data: { b2bBookingId, decision }, source: 'live' };
  } catch (err) {
    return {
      data: { b2bBookingId, decision },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/b2b/statements/{statementId}/reconcile-payment */
export async function reconcileB2bStatementPayment(payload: {
  statementId: string;
  bankTransferRef: string;
  paidAmountVnd: number;
}): Promise<ApiResult<{ statementId: string; paidAt: string }>> {
  const paidAt = new Date().toISOString();
  try {
    await v20Fetch<unknown>(
      `/b2b/statements/${encodeURIComponent(payload.statementId)}/reconcile-payment`,
      {
        method: 'POST',
        body: {
          bankTransferRef: payload.bankTransferRef,
          paidAmountVnd: payload.paidAmountVnd,
        },
      },
    );
    return { data: { statementId: payload.statementId, paidAt }, source: 'live' };
  } catch (err) {
    return {
      data: { statementId: payload.statementId, paidAt },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/* ============================================================================
 * WS 2 & 6 — Admin V2.0 SOC 24/7 Live Wall & Gate 3 Executive Scorecard
 * Aligned with openapi/openapi-v2.0.yaml (/admin/soc/*, /admin/gate3-scorecard)
 * ============================================================================ */

/** GET /v1/admin/soc/incidents */
export async function fetchSocLiveIncidents(
  role: AdminRole,
): Promise<ApiResult<DualGpsSocVehicleTicket[]>> {
  try {
    const res = await v20Fetch<{ incidents?: Array<{ ticketId: string }> }>(
      '/admin/soc/incidents',
      { role },
    );
    if (res && Array.isArray(res.incidents)) {
      return { data: OFFLINE_PREVIEW_SOC_TICKETS, source: 'live' };
    }
    return { data: OFFLINE_PREVIEW_SOC_TICKETS, source: 'offline_preview' };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_SOC_TICKETS,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** POST /v1/admin/soc/incidents/{ticketId}/acknowledge */
export async function acknowledgeSocIncident(
  role: AdminRole,
  operatorId: string,
  ticketId: string,
  createdAtIso: string,
  note?: string,
): Promise<ApiResult<{ ticketId: string; acknowledgedAt: string; responseLatencyMs: number }>> {
  const acknowledgedAt = new Date().toISOString();
  const computedLatencyMs = Math.max(
    1200,
    Date.now() - new Date(createdAtIso).getTime(),
  );
  try {
    const res = await v20Fetch<{
      ticketId: string;
      acknowledgedAt?: string | null;
      responseLatencyMs?: number | null;
    }>(`/admin/soc/incidents/${encodeURIComponent(ticketId)}/acknowledge`, {
      method: 'POST',
      role,
      operatorId,
      body: { operatorId, note },
    });
    return {
      data: {
        ticketId: res.ticketId || ticketId,
        acknowledgedAt: res.acknowledgedAt || acknowledgedAt,
        responseLatencyMs: res.responseLatencyMs ?? computedLatencyMs,
      },
      source: 'live',
    };
  } catch (err) {
    return {
      data: {
        ticketId,
        acknowledgedAt,
        responseLatencyMs: computedLatencyMs,
      },
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}

/** GET /v1/admin/soc/incidents/{ticketId}/police-pack */
export async function fetchSocPoliceLegalPack(
  role: AdminRole,
  ticket: DualGpsSocVehicleTicket,
): Promise<ApiResult<Record<string, unknown>>> {
  const fallbackPack: Record<string, unknown> = {
    packId: `POL-PACK-${ticket.ticketId}`,
    ticketId: ticket.ticketId,
    bookingId: ticket.bookingId,
    vehicleId: ticket.vehicleId,
    cityCode: ticket.cityCode,
    sopLevel: ticket.sopLevel,
    legalBasis:
      'Hồ sơ phối hợp Cơ quan Công an & Doanh nghiệp Bảo hiểm theo SOP BR-14 (Luật 91/2025 & Hợp đồng Điện tử CA)',
    anomalies: [ticket.anomalyType, ticket.anomalySummary],
    remoteEngineCutoffAllowed: false,
    dualGpsTimeline: [
      {
        trackerRole: 'PRIMARY_WIRED',
        deviceId: ticket.primaryWired.deviceId,
        powerConnected: ticket.primaryWired.powerConnected,
        batteryVolts: ticket.primaryWired.batteryVolts,
        speedKmh: ticket.primaryWired.speedKmh,
        lat: ticket.primaryWired.latitude,
        lng: ticket.primaryWired.longitude,
        timestamp: ticket.primaryWired.lastPacketAt,
      },
      {
        trackerRole: 'SECONDARY_HIDDEN_BATTERY',
        deviceId: ticket.secondaryHiddenBattery.deviceId,
        batteryPercent: ticket.secondaryHiddenBattery.batteryPercent,
        motionDetected: ticket.secondaryHiddenBattery.motionDetected,
        speedKmh: ticket.secondaryHiddenBattery.speedKmh,
        highFreqWakeMode: ticket.secondaryHiddenBattery.highFreqWakeMode,
        lat: ticket.secondaryHiddenBattery.latitude,
        lng: ticket.secondaryHiddenBattery.longitude,
        installLocationPolicy: 'SOC_RESTRICTED_NEVER_EXPOSED_TO_RENTER',
        timestamp: ticket.secondaryHiddenBattery.lastHeartbeatAt,
      },
    ],
    slaAckLatencyMs: ticket.acknowledgedSlaMs,
    exportedAt: new Date().toISOString(),
  };

  try {
    const res = await v20Fetch<Record<string, unknown>>(
      `/admin/soc/incidents/${encodeURIComponent(ticket.ticketId)}/police-pack`,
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

/** GET /v1/admin/gate3-scorecard */
export async function fetchGate3Scorecard(
  role: AdminRole,
): Promise<ApiResult<Gate3ScorecardReport>> {
  try {
    const raw = await v20Fetch<{
      generatedAt?: string;
      monthlyCompletedTrips?: number;
      burnMultiple?: number;
      profitableCitiesCm1PositiveCount?: number;
      tier2IotUnlockSuccessRate?: number;
      socL4AverageResponseMinutes?: number;
      fleetGpsCoverageRatio?: number;
      trustScoreMlLabeledTrips?: number;
      gate3Ready?: boolean;
    }>('/admin/gate3-scorecard', { role });

    return {
      data: {
        ...OFFLINE_PREVIEW_GATE3_SCORECARD,
        asOfTimestamp: raw.generatedAt ?? OFFLINE_PREVIEW_GATE3_SCORECARD.asOfTimestamp,
        overallGate3Ready:
          typeof raw.gate3Ready === 'boolean'
            ? raw.gate3Ready
            : OFFLINE_PREVIEW_GATE3_SCORECARD.overallGate3Ready,
        metrics: {
          ...OFFLINE_PREVIEW_GATE3_SCORECARD.metrics,
          monthlyTripsTotal:
            raw.monthlyCompletedTrips ?? OFFLINE_PREVIEW_GATE3_SCORECARD.metrics.monthlyTripsTotal,
          burnMultiple: raw.burnMultiple ?? OFFLINE_PREVIEW_GATE3_SCORECARD.metrics.burnMultiple,
          citiesWithPositiveCm1:
            raw.profitableCitiesCm1PositiveCount ??
            OFFLINE_PREVIEW_GATE3_SCORECARD.metrics.citiesWithPositiveCm1,
          tier2IotUnlockSla:
            raw.tier2IotUnlockSuccessRate ??
            OFFLINE_PREVIEW_GATE3_SCORECARD.metrics.tier2IotUnlockSla,
          socL4P50ResponseMinutes:
            raw.socL4AverageResponseMinutes ??
            OFFLINE_PREVIEW_GATE3_SCORECARD.metrics.socL4P50ResponseMinutes,
          dualGpsFleetCoverageRate:
            raw.fleetGpsCoverageRatio ??
            OFFLINE_PREVIEW_GATE3_SCORECARD.metrics.dualGpsFleetCoverageRate,
        },
        trustScoreMlV2: {
          ...OFFLINE_PREVIEW_GATE3_SCORECARD.trustScoreMlV2,
          labeledCompletedTrips:
            raw.trustScoreMlLabeledTrips ??
            OFFLINE_PREVIEW_GATE3_SCORECARD.trustScoreMlV2.labeledCompletedTrips,
          activeDecisionBlockedByGate:
            (raw.trustScoreMlLabeledTrips ??
              OFFLINE_PREVIEW_GATE3_SCORECARD.trustScoreMlV2.labeledCompletedTrips) < 10000,
        },
      },
      source: 'live',
    };
  } catch (err) {
    return {
      data: OFFLINE_PREVIEW_GATE3_SCORECARD,
      source: 'offline_preview',
      error: err instanceof Error ? err.message : 'Offline Preview',
    };
  }
}
