'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import {
  AlertOctagon,
  AlertTriangle,
  Ban,
  Briefcase,
  Building2,
  CalendarDays,
  CheckCircle2,
  ClipboardList,
  FileCheck2,
  Search,
  ShieldAlert,
  ShieldCheck,
  Truck,
  X,
  XCircle,
} from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { JitPiiField } from '@/components/admin/JitPiiField';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import {
  decideTransportPartner,
  fetchAdminB2bTransport,
} from '@/lib/api-client';
import {
  daysUntil,
  formatVietnamDate,
  formatVietnamDateTime,
  formatVnd,
} from '@/lib/format';
import {
  EMPTY_LEG_WHOLE_CHARTER_NOTE,
  YELLOW_PLATE_SEPARATION_NOTE,
} from '@/lib/legal';
import { canRevealScope } from '@/lib/rbac';
import type {
  AdminB2bAccountRecord,
  AdminB2bTransportPayload,
  AdminRfqRequestRecord,
  AdminTransportPartnerRecord,
  B2bVatSupplierType,
  CityCode,
  DataSourceMode,
  RfqEventType,
  TransportPartnerDecision,
  TransportPartnerStatus,
} from '@/lib/types';

type B2bTransportTab = 'corporate' | 'partners' | 'rfq';

const CITY_OPTIONS: ReadonlyArray<{ code: CityCode; label: string }> = [
  { code: 'SGN', label: 'TP.HCM (SGN)' },
  { code: 'HAN', label: 'Hà Nội (HAN)' },
  { code: 'DAD', label: 'Đà Nẵng (DAD)' },
  { code: 'CXR', label: 'Nha Trang (CXR)' },
  { code: 'PQC', label: 'Phú Quốc (PQC)' },
];

const PARTNER_STATUS_META: Record<
  TransportPartnerStatus,
  { label: string; className: string }
> = {
  APPROVED: {
    label: 'Đã duyệt NĐ 158',
    className: 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]',
  },
  PENDING_REVIEW: {
    label: 'Chờ hậu kiểm',
    className: 'border-amber-300 bg-amber-50 text-amber-900',
  },
  REJECTED: {
    label: 'Từ chối hồ sơ',
    className: 'border-red-200 bg-red-50 text-red-700',
  },
  SUSPENDED: {
    label: 'Tạm đình chỉ',
    className: 'border-red-300 bg-red-100 text-red-900',
  },
};

const RFQ_EVENT_LABELS: Record<RfqEventType, string> = {
  CORPORATE_SUMMIT: 'Hội nghị Doanh nghiệp',
  AIRPORT_VIP_DELEGATION: 'Đón đoàn VIP Sân bay',
  MULTI_STOP_ROADSHOW: 'Roadshow đa điểm',
  WEDDING_CONVOY: 'Đoàn xe Sự kiện / Cưới hỏi',
};

const RFQ_STATUS_META: Record<
  AdminRfqRequestRecord['status'],
  { label: string; className: string }
> = {
  BIDDING_OPEN: {
    label: 'Đang mở chào giá',
    className: 'border-[#00A9C6]/35 bg-[#E0F4F8] text-[#008BA3]',
  },
  AWARDED_TGTT: {
    label: 'Đã chốt cọc TGTT',
    className: 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]',
  },
  EXPIRED: {
    label: 'Hết hạn báo giá',
    className: 'border-slate-200 bg-slate-100 text-slate-600',
  },
};

function supplierTypeLabel(
  supplierType: Exclude<B2bVatSupplierType, 'INDIVIDUAL_P2P_NO_VAT'>,
): string {
  switch (supplierType) {
    case 'LEGAL_ENTITY_FLEET':
      return 'Pháp nhân Đội xe (VAT)';
    case 'HOUSEHOLD_BUSINESS_VAT':
      return 'HKD xuất Hóa đơn GTGT';
    case 'APPROVED_RESELLER_MODEL':
      return 'Đối tác Phân phối chuẩn VAT';
  }
}

function reconciliationBadge(
  status: AdminB2bAccountRecord['reconciliationStatus'],
): { label: string; className: string } {
  switch (status) {
    case 'CURRENT':
      return {
        label: 'Đúng hạn đối soát',
        className: 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]',
      };
    case 'DUE_SOON':
      return {
        label: 'Sắp đến kỳ thanh toán',
        className: 'border-amber-300 bg-amber-50 text-amber-900',
      };
    default:
      return {
        label: 'Quá hạn công nợ',
        className: 'border-red-300 bg-red-50 text-red-800',
      };
  }
}

function decisionLabel(decision: TransportPartnerDecision): string {
  switch (decision) {
    case 'APPROVED':
      return 'Phê duyệt đối tác';
    case 'REJECTED':
      return 'Từ chối hồ sơ';
    case 'SUSPENDED':
      return 'Tạm đình chỉ';
  }
}

export default function AdminB2bTransportPage() {
  const { role, roleDef } = useAdminContext();
  const canRevealB2bPii = canRevealScope(role, 'b2b_transport');

  const [payload, setPayload] = useState<AdminB2bTransportPayload | null>(null);
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState(true);

  const [activeTab, setActiveTab] = useState<B2bTransportTab>('partners');
  const [cityFilter, setCityFilter] = useState<CityCode | ''>('');
  const [partnerStatusFilter, setPartnerStatusFilter] = useState<'ALL' | TransportPartnerStatus>(
    'ALL',
  );
  const [rfqStatusFilter, setRfqStatusFilter] = useState<'ALL' | AdminRfqRequestRecord['status']>(
    'ALL',
  );
  const [searchQuery, setSearchQuery] = useState('');

  const [noteByPartnerId, setNoteByPartnerId] = useState<Record<string, string>>({});
  const [errorByPartnerId, setErrorByPartnerId] = useState<Record<string, string>>({});
  const [submittingPartnerId, setSubmittingPartnerId] = useState<string | null>(null);

  const [banner, setBanner] = useState<{
    tone: 'success' | 'error';
    message: string;
  } | null>(null);

  const loadData = useCallback(async () => {
    setLoading(true);
    const res = await fetchAdminB2bTransport(role);
    setPayload(res.data);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadData();
  }, [loadData]);

  const corporateAccounts = useMemo(() => payload?.corporateAccounts ?? [], [payload]);
  const transportPartners = useMemo(() => payload?.transportPartners ?? [], [payload]);
  const rfqRequests = useMemo(() => payload?.rfqRequests ?? [], [payload]);

  const summary = useMemo(() => {
    if (!payload) {
      return {
        activeCorporateAccounts: 0,
        vatReadyVehicles: 0,
        approvedYellowPlatePartners: 0,
        pendingTransportReviews: 0,
        openRfqCount: 0,
        emptyLegMode: 'WHOLE_VEHICLE_CHARTER_ONLY' as const,
      };
    }
    return payload.summary;
  }, [payload]);

  const filteredCorporate = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return corporateAccounts.filter((acc) => {
      if (cityFilter && acc.cityCode !== cityFilter) return false;
      if (q) {
        const hay = `${acc.accountId} ${acc.companyName} ${acc.frameworkContractCode} ${acc.maskedTaxCode} ${acc.cityCode}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }, [corporateAccounts, cityFilter, searchQuery]);

  const filteredPartners = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return transportPartners.filter((p) => {
      if (cityFilter && p.cityCode !== cityFilter) return false;
      if (partnerStatusFilter !== 'ALL' && p.status !== partnerStatusFilter) return false;
      if (q) {
        const hay = `${p.partnerId} ${p.enterpriseName} ${p.transportLicenseNo} ${p.maskedTaxCode} ${p.cityCode}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }, [transportPartners, cityFilter, partnerStatusFilter, searchQuery]);

  const filteredRfqs = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return rfqRequests.filter((r) => {
      if (cityFilter && r.cityCode !== cityFilter) return false;
      if (rfqStatusFilter !== 'ALL' && r.status !== rfqStatusFilter) return false;
      if (q) {
        const hay = `${r.rfqId} ${r.title} ${r.requesterCompany} ${r.cityCode}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }, [rfqRequests, cityFilter, rfqStatusFilter, searchQuery]);

  async function handlePartnerDecision(
    partner: AdminTransportPartnerRecord,
    decision: TransportPartnerDecision,
  ) {
    const note = (noteByPartnerId[partner.partnerId] ?? '').trim();
    if (note.length < 5) {
      setErrorByPartnerId((prev) => ({
        ...prev,
        [partner.partnerId]:
          'Vui lòng nhập ghi chú hậu kiểm NĐ 158 tối thiểu 5 ký tự trước khi xác nhận.',
      }));
      return;
    }

    setSubmittingPartnerId(partner.partnerId);
    setErrorByPartnerId((prev) => {
      const next = { ...prev };
      delete next[partner.partnerId];
      return next;
    });

    const res = await decideTransportPartner(
      role,
      partner.partnerId,
      decision,
      note,
      roleDef.operatorId,
    );

    if (!res.data) {
      const errMsg =
        res.error ??
        'Không thể cập nhật đối tác vận tải do không đáp ứng điều kiện NĐ 158/2024/NĐ-CP.';
      setErrorByPartnerId((prev) => ({
        ...prev,
        [partner.partnerId]: errMsg,
      }));
      setBanner({
        tone: 'error',
        message: `[${partner.partnerId}] ${errMsg}`,
      });
      setSubmittingPartnerId(null);
      return;
    }

    const decided = res.data;
    setPayload((prev) => {
      if (!prev) return prev;
      const nextPartners = prev.transportPartners.map((item) =>
        item.partnerId === decided.partnerId
          ? {
              ...item,
              status: decided.status,
              reviewNote: decided.note,
              updatedAt: decided.updatedAt,
            }
          : item,
      );
      const approvedYellowPlatePartners = nextPartners.filter(
        (p) => p.status === 'APPROVED',
      ).length;
      const pendingTransportReviews = nextPartners.filter(
        (p) => p.status === 'PENDING_REVIEW',
      ).length;
      return {
        ...prev,
        summary: {
          ...prev.summary,
          approvedYellowPlatePartners,
          pendingTransportReviews,
        },
        transportPartners: nextPartners,
      };
    });

    setNoteByPartnerId((prev) => ({ ...prev, [partner.partnerId]: '' }));
    setBanner({
      tone: 'success',
      message: `Đã cập nhật "${decisionLabel(decided.status)}" cho ${partner.enterpriseName} (${decided.partnerId} · ${res.source === 'live' ? 'Backend Live' : 'Offline Preview'}).`,
    });
    setSubmittingPartnerId(null);
  }

  return (
    <RbacGuard section="b2b_transport">
      <div className="space-y-6">
        {/* Header */}
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <h1 className="text-2xl font-bold tracking-tight text-[#0F2336]">
              B2B Doanh nghiệp VAT &amp; Đối tác Biển vàng NĐ 158/2024
            </h1>
            <p className="mt-1 text-sm text-slate-600">
              Quản trị hạn mức công nợ doanh nghiệp B2B xuất hóa đơn GTGT (<code>is_b2b_vat_ready</code>),
              hậu kiểm đối tác vận tải Biển số vàng theo Nghị định 158/2024/NĐ-CP và giám sát Yêu
              cầu Báo giá sự kiện (RFQ) thuê nguyên chuyến.
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <span
              className={`inline-flex items-center gap-1.5 rounded-full border px-3 py-1 text-xs font-semibold ${
                canRevealB2bPii
                  ? 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]'
                  : 'border-slate-200 bg-slate-100 text-slate-600'
              }`}
            >
              <ShieldCheck className="h-3.5 w-3.5" />
              <span>
                {canRevealB2bPii ? 'Quyền JIT PII: b2b_transport' : 'Chỉ xem MST/PII che'}
              </span>
            </span>
          </div>
        </div>

        <DataSourceBanner
          source={source}
          endpointLabel="/admin/b2b-transport/summary"
          loading={loading}
          onRefresh={loadData}
        />

        {/* Mandatory Legal Guardrail Callout */}
        <section className="rounded-2xl border border-[#00A9C6]/35 bg-[#E0F4F8]/65 p-4 text-xs leading-relaxed text-[#0F2336]">
          <div className="flex items-center gap-2 font-bold text-[#008BA3]">
            <ShieldAlert className="h-4 w-4 shrink-0" />
            <span>Rào chắn Pháp lý Bắt buộc — Nghị định 158/2024/NĐ-CP &amp; B2B VAT</span>
          </div>
          <ul className="mt-2 space-y-1.5 text-slate-700">
            <li>
              <strong className="text-[#0F2336]">1. Tách biệt Biển số vàng:</strong>{' '}
              {YELLOW_PLATE_SEPARATION_NOTE}
            </li>
            <li>
              <strong className="text-[#0F2336]">2. Empty-Leg &amp; Xe hợp đồng:</strong>{' '}
              {EMPTY_LEG_WHOLE_CHARTER_NOTE}
            </li>
            <li>
              <strong className="text-[#0F2336]">3. Chuẩn xuất Hóa đơn GTGT B2B:</strong> Đơn hàng
              Doanh nghiệp B2B yêu cầu VAT chỉ được khớp phương tiện gắn cờ{' '}
              <code className="rounded bg-white px-1.5 py-0.5 font-mono font-bold text-[#008BA3]">
                is_b2b_vat_ready
              </code>{' '}
              (Pháp nhân Đội xe / HKD xuất VAT / Reseller hợp pháp), tách biệt với xe cá nhân P2P.
            </li>
          </ul>
        </section>

        {/* Top KPI Strip */}
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-6">
          <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Doanh nghiệp B2B</div>
            <div className="mt-1 font-mono text-xl font-bold text-[#0F2336]">
              {summary.activeCorporateAccounts}
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">Hợp đồng nguyên tắc hoạt động</div>
          </div>

          <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Xe đạt chuẩn VAT</div>
            <div className="mt-1 font-mono text-xl font-bold text-[#008BA3]">
              {summary.vatReadyVehicles} xe
            </div>
            <div className="mt-0.5 font-mono text-[11px] text-slate-500">is_b2b_vat_ready</div>
          </div>

          <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Đối tác Biển vàng duyệt</div>
            <div className="mt-1 font-mono text-xl font-bold text-[#059669]">
              {summary.approvedYellowPlatePartners}
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">Đủ GPKDVT &amp; phù hiệu</div>
          </div>

          <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Chờ hậu kiểm NĐ 158</div>
            <div
              className={`mt-1 font-mono text-xl font-bold ${
                summary.pendingTransportReviews > 0 ? 'text-amber-700' : 'text-[#059669]'
              }`}
            >
              {summary.pendingTransportReviews}
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">Hồ sơ cần rà soát</div>
          </div>

          <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">RFQ sự kiện đang mở</div>
            <div className="mt-1 font-mono text-xl font-bold text-[#0F2336]">
              {summary.openRfqCount}
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">Đấu giá kín nguyên chuyến</div>
          </div>

          <div className="rounded-xl border border-[#00A9C6]/35 bg-[#0F2336] p-4 text-white shadow-sm">
            <div className="text-[11px] font-medium text-slate-300">Chế độ Empty-Leg</div>
            <div className="mt-1.5 inline-flex rounded-md bg-[#00A9C6]/25 px-2 py-0.5 font-mono text-[10px] font-bold text-[#7CE7F8]">
              MANUAL_CONCIERGE_PILOT
            </div>
            <div className="mt-1 font-mono text-[10px] text-emerald-300">
              {summary.emptyLegMode}
            </div>
          </div>
        </div>

        {banner && (
          <div
            className={`flex items-start justify-between gap-3 rounded-xl border px-4 py-3 text-xs font-medium ${
              banner.tone === 'success'
                ? 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]'
                : 'border-red-300 bg-red-50 text-red-900'
            }`}
          >
            <div className="flex items-start gap-2">
              {banner.tone === 'success' ? (
                <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0" />
              ) : (
                <AlertOctagon className="mt-0.5 h-4 w-4 shrink-0 text-red-700" />
              )}
              <span>{banner.message}</span>
            </div>
            <button
              type="button"
              onClick={() => setBanner(null)}
              className="rounded p-0.5 hover:bg-black/5"
              aria-label="Đóng thông báo"
            >
              <X className="h-3.5 w-3.5" />
            </button>
          </div>
        )}

        {/* Tabs & Shared Filters */}
        <div className="flex flex-col gap-3 border-b border-[#E2E8F0] pb-3 lg:flex-row lg:items-center lg:justify-between">
          <div className="flex flex-wrap gap-2">
            {(
              [
                {
                  id: 'partners' as const,
                  label: `Đối tác Vận tải Biển vàng NĐ 158 (${transportPartners.length})`,
                  icon: Truck,
                },
                {
                  id: 'corporate' as const,
                  label: `Doanh nghiệp B2B & VAT (${corporateAccounts.length})`,
                  icon: Building2,
                },
                {
                  id: 'rfq' as const,
                  label: `Yêu cầu Báo giá Sự kiện — RFQ (${rfqRequests.length})`,
                  icon: ClipboardList,
                },
              ] as const
            ).map((tab) => {
              const Icon = tab.icon;
              return (
                <button
                  key={tab.id}
                  type="button"
                  onClick={() => setActiveTab(tab.id)}
                  className={`inline-flex items-center gap-2 rounded-xl px-3.5 py-2 text-xs font-semibold transition ${
                    activeTab === tab.id
                      ? 'bg-[#00A9C6] text-white shadow-sm'
                      : 'border border-[#E2E8F0] bg-white text-slate-700 hover:bg-[#F8FAFC]'
                  }`}
                >
                  <Icon className="h-3.5 w-3.5" />
                  <span>{tab.label}</span>
                </button>
              );
            })}
          </div>

          <div className="flex flex-wrap items-center gap-2">
            <div className="relative">
              <Search className="pointer-events-none absolute left-2.5 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-slate-400" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Tìm doanh nghiệp, GPKD, RFQ..."
                className="w-52 rounded-lg border border-slate-300 py-1.5 pl-8 pr-2.5 text-xs text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
              />
            </div>

            <select
              aria-label="Lọc theo thành phố"
              value={cityFilter}
              onChange={(e) => setCityFilter(e.target.value as CityCode | '')}
              className="rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 text-xs font-medium text-[#0F2336]"
            >
              <option value="">Tất cả 5 TP</option>
              {CITY_OPTIONS.map((city) => (
                <option key={city.code} value={city.code}>
                  {city.label}
                </option>
              ))}
            </select>
          </div>
        </div>

        {/* TAB 1: CORPORATE B2B ACCOUNTS & VAT */}
        {activeTab === 'corporate' && (
          <section className="space-y-4">
            {filteredCorporate.length === 0 ? (
              <div className="rounded-2xl border border-dashed border-[#E2E8F0] bg-white p-10 text-center text-sm text-slate-500">
                Không có tài khoản doanh nghiệp B2B nào phù hợp bộ lọc.
              </div>
            ) : (
              filteredCorporate.map((acc) => {
                const recon = reconciliationBadge(acc.reconciliationStatus);
                const creditUtilPct =
                  acc.creditLimitVnd > 0
                    ? Math.min(100, (acc.postpaidUsedVnd / acc.creditLimitVnd) * 100)
                    : 0;

                return (
                  <article
                    key={acc.accountId}
                    className="rounded-2xl border border-[#E2E8F0] bg-white p-5 shadow-sm"
                  >
                    <div className="flex flex-wrap items-start justify-between gap-3 border-b border-slate-100 pb-4">
                      <div>
                        <div className="flex flex-wrap items-center gap-2">
                          <span className="font-mono text-xs font-bold text-slate-500">
                            {acc.accountId}
                          </span>
                          <span className="rounded bg-[#0F2336] px-2 py-0.5 font-mono text-[10px] font-bold text-white">
                            {acc.cityCode}
                          </span>
                          <span
                            className={`rounded-full border px-2.5 py-0.5 text-[11px] font-bold ${
                              acc.status === 'ACTIVE'
                                ? 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]'
                                : 'border-red-300 bg-red-50 text-red-800'
                            }`}
                          >
                            {acc.status === 'ACTIVE' ? 'Đang hoạt động' : 'Tạm ngưng'}
                          </span>
                          <span
                            className={`rounded-full border px-2.5 py-0.5 text-[11px] font-semibold ${recon.className}`}
                          >
                            {recon.label}
                          </span>
                        </div>
                        <h3 className="mt-1.5 text-base font-bold text-[#0F2336]">
                          {acc.companyName}
                        </h3>
                        <p className="mt-0.5 text-xs text-slate-500">
                          Hợp đồng nguyên tắc:{' '}
                          <code className="font-mono font-semibold text-[#0F2336]">
                            {acc.frameworkContractCode}
                          </code>{' '}
                          · Cập nhật: {formatVietnamDateTime(acc.updatedAt)}
                        </p>
                      </div>

                      <div className="flex flex-wrap items-center gap-2">
                        <span className="inline-flex items-center gap-1 rounded-lg border border-[#00A9C6]/35 bg-[#E0F4F8] px-2.5 py-1 text-xs font-semibold text-[#008BA3]">
                          <Briefcase className="h-3.5 w-3.5" />
                          <span>
                            {acc.billingCycle === 'MONTHLY'
                              ? 'Đối soát Tháng (MONTHLY T+15)'
                              : 'Đối soát Quý (QUARTERLY)'}
                          </span>
                        </span>
                        <span className="inline-flex items-center gap-1 rounded-lg border border-[#C6EFE0] bg-[#F2FBF7] px-2.5 py-1 text-xs font-semibold text-[#059669]">
                          <FileCheck2 className="h-3.5 w-3.5" />
                          <span>VAT Ready ({acc.vatInvoicesIssuedMtd} HĐ kỳ này)</span>
                        </span>
                      </div>
                    </div>

                    {/* PII + Financial Grid */}
                    <div className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                      <div className="rounded-xl bg-[#F8FAFC] p-3">
                        <div className="text-[11px] text-slate-500">Mã số thuế DN (MST)</div>
                        <div className="mt-1">
                          <JitPiiField
                            maskedValue={acc.maskedTaxCode}
                            entityType="B2B_ACCOUNT"
                            entityId={acc.accountId}
                            fieldName="TAX_ID"
                            rbacScope="b2b_transport"
                            compact
                          />
                        </div>
                      </div>

                      <div className="rounded-xl bg-[#F8FAFC] p-3">
                        <div className="text-[11px] text-slate-500">Người đại diện pháp luật</div>
                        <div className="mt-1">
                          <JitPiiField
                            maskedValue={acc.legalRepresentativeMasked}
                            entityType="B2B_ACCOUNT"
                            entityId={acc.accountId}
                            fieldName="FULL_NAME"
                            rbacScope="b2b_transport"
                            compact
                          />
                        </div>
                      </div>

                      <div className="rounded-xl bg-[#F8FAFC] p-3">
                        <div className="text-[11px] text-slate-500">
                          Ký quỹ bảo đảm tại TGTT
                        </div>
                        <div className="mt-1 font-mono text-sm font-bold text-[#0F2336]">
                          {formatVnd(acc.guaranteeDepositVnd)}
                        </div>
                        <div className="text-[10px] text-slate-500">
                          {acc.activeDriversCount} tài xế nhân viên đã cấp quyền
                        </div>
                      </div>

                      <div className="rounded-xl bg-[#F8FAFC] p-3">
                        <div className="flex items-center justify-between text-[11px]">
                          <span className="text-slate-500">Công nợ / Hạn mức</span>
                          <span className="font-mono font-bold text-[#0F2336]">
                            {creditUtilPct.toFixed(1)}%
                          </span>
                        </div>
                        <div className="mt-1.5 h-2 overflow-hidden rounded-full bg-slate-200">
                          <div
                            className={`h-full rounded-full ${
                              creditUtilPct >= 80 ? 'bg-amber-500' : 'bg-[#00A9C6]'
                            }`}
                            style={{ width: `${creditUtilPct}%` }}
                          />
                        </div>
                        <div className="mt-1.5 font-mono text-[11px] text-slate-600">
                          <strong className="text-[#008BA3]">
                            {formatVnd(acc.postpaidUsedVnd)}
                          </strong>{' '}
                          / {formatVnd(acc.creditLimitVnd)}
                        </div>
                      </div>
                    </div>
                  </article>
                );
              })
            )}
          </section>
        )}

        {/* TAB 2: YELLOW-PLATE TRANSPORT PARTNERS (ND 158/2024) */}
        {activeTab === 'partners' && (
          <section className="space-y-4">
            <div className="flex flex-wrap items-center gap-1.5">
              {(['ALL', 'PENDING_REVIEW', 'APPROVED', 'REJECTED', 'SUSPENDED'] as const).map(
                (st) => (
                  <button
                    key={st}
                    type="button"
                    onClick={() => setPartnerStatusFilter(st)}
                    className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                      partnerStatusFilter === st
                        ? 'bg-[#0F2336] text-white'
                        : 'border border-[#E2E8F0] bg-white text-slate-600 hover:bg-[#F8FAFC]'
                    }`}
                  >
                    {st === 'ALL'
                      ? `Tất cả đối tác (${transportPartners.length})`
                      : PARTNER_STATUS_META[st].label}
                  </button>
                ),
              )}
            </div>

            {filteredPartners.length === 0 ? (
              <div className="rounded-2xl border border-dashed border-[#E2E8F0] bg-white p-10 text-center text-sm text-slate-500">
                Không có đối tác vận tải nào phù hợp điều kiện lọc.
              </div>
            ) : (
              filteredPartners.map((partner) => {
                const stMeta = PARTNER_STATUS_META[partner.status];
                const licenseDaysLeft = daysUntil(partner.transportLicenseExpiresAt);
                const licenseExpired = licenseDaysLeft <= 0;
                const partnerError = errorByPartnerId[partner.partnerId];
                const isSubmitting = submittingPartnerId === partner.partnerId;

                return (
                  <article
                    key={partner.partnerId}
                    className={`rounded-2xl border bg-white p-5 shadow-sm ${
                      !partner.nd158Compliant
                        ? 'border-amber-300 ring-1 ring-amber-100'
                        : 'border-[#E2E8F0]'
                    }`}
                  >
                    <div className="flex flex-wrap items-start justify-between gap-3 border-b border-slate-100 pb-4">
                      <div>
                        <div className="flex flex-wrap items-center gap-2">
                          <span className="font-mono text-xs font-bold text-slate-500">
                            {partner.partnerId}
                          </span>
                          <span className="rounded bg-[#0F2336] px-2 py-0.5 font-mono text-[10px] font-bold text-white">
                            {partner.cityCode}
                          </span>
                          <span
                            className={`rounded-full border px-2.5 py-0.5 text-[11px] font-bold ${stMeta.className}`}
                          >
                            {stMeta.label}
                          </span>
                          <span
                            className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-0.5 text-[11px] font-bold ${
                              partner.nd158Compliant
                                ? 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]'
                                : 'border-red-200 bg-red-50 text-red-700'
                            }`}
                          >
                            {partner.nd158Compliant ? (
                              <CheckCircle2 className="h-3 w-3" />
                            ) : (
                              <AlertTriangle className="h-3 w-3" />
                            )}
                            <span>
                              {partner.nd158Compliant
                                ? 'Đạt chuẩn NĐ 158/2024'
                                : 'Chưa đủ điều kiện NĐ 158/2024'}
                            </span>
                          </span>
                        </div>

                        <h3 className="mt-1.5 text-base font-bold text-[#0F2336]">
                          {partner.enterpriseName}
                        </h3>

                        <div className="mt-1 flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-slate-600">
                          <span>
                            GPKDVT:{' '}
                            <code className="font-mono font-bold text-[#0F2336]">
                              {partner.transportLicenseNo}
                            </code>
                          </span>
                          <span>·</span>
                          <span
                            className={
                              licenseExpired ? 'font-bold text-red-700' : 'text-slate-600'
                            }
                          >
                            Hạn GPKDVT: {formatVietnamDate(partner.transportLicenseExpiresAt)}{' '}
                            {licenseExpired
                              ? '(ĐÃ HẾT HẠN)'
                              : `(còn ${licenseDaysLeft} ngày)`}
                          </span>
                        </div>
                      </div>

                      <div className="flex flex-wrap items-center gap-2 text-[11px]">
                        <span className="rounded-lg border border-[#C6EFE0] bg-[#F2FBF7] px-2.5 py-1 font-semibold text-[#059669]">
                          B2B VAT Ready · {supplierTypeLabel(partner.vatSupplierType)}
                        </span>
                        <span className="rounded-lg border border-[#00A9C6]/35 bg-[#E0F4F8] px-2.5 py-1 font-mono font-semibold text-[#008BA3]">
                          Empty-Leg: WHOLE_VEHICLE_CHARTER_ONLY
                        </span>
                      </div>
                    </div>

                    {/* Verification Metrics + MST JIT PII */}
                    <div className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
                      <div className="rounded-xl bg-[#F8FAFC] p-3">
                        <div className="text-[11px] text-slate-500">MST Pháp nhân / HTX</div>
                        <div className="mt-1">
                          <JitPiiField
                            maskedValue={partner.maskedTaxCode}
                            entityType="B2B_ACCOUNT"
                            entityId={partner.partnerId}
                            fieldName="TAX_ID"
                            rbacScope="b2b_transport"
                            compact
                          />
                        </div>
                      </div>

                      <div
                        className={`rounded-xl p-3 ${
                          partner.yellowPlateCount > 0 ? 'bg-amber-50/70' : 'bg-red-50'
                        }`}
                      >
                        <div className="text-[11px] text-slate-600">Xe Biển số màu vàng</div>
                        <div
                          className={`mt-1 font-mono text-sm font-bold ${
                            partner.yellowPlateCount > 0 ? 'text-amber-900' : 'text-red-700'
                          }`}
                        >
                          {partner.yellowPlateCount} xe
                        </div>
                        <div className="text-[10px] text-slate-500">
                          {partner.yellowPlateCount > 0
                            ? 'Đã xác minh biển vàng kinh doanh'
                            : 'Chặn duyệt NĐ 158'}
                        </div>
                      </div>

                      <div
                        className={`rounded-xl p-3 ${
                          partner.contractBadgeValidCount > 0 ? 'bg-[#F2FBF7]' : 'bg-red-50'
                        }`}
                      >
                        <div className="text-[11px] text-slate-600">Phù hiệu xe hợp đồng</div>
                        <div
                          className={`mt-1 font-mono text-sm font-bold ${
                            partner.contractBadgeValidCount > 0 ? 'text-[#059669]' : 'text-red-700'
                          }`}
                        >
                          {partner.contractBadgeValidCount} phù hiệu còn hạn
                        </div>
                        <div className="text-[10px] text-slate-500">
                          {partner.qualifiedDriversCount} tài xế đạt hạng GPLX
                        </div>
                      </div>

                      <div className="rounded-xl bg-[#F8FAFC] p-3">
                        <div className="text-[11px] text-slate-500">Bảo hiểm hành khách</div>
                        <div
                          className={`mt-1 text-xs font-bold ${
                            partner.passengerInsuranceValid ? 'text-[#059669]' : 'text-red-700'
                          }`}
                        >
                          {partner.passengerInsuranceValid
                            ? 'Hợp lệ (Bắt buộc NĐ 158)'
                            : 'Chưa đạt / Thiếu hồ sơ'}
                        </div>
                        <div className="text-[10px] text-slate-500">TNDS &amp; hành khách</div>
                      </div>

                      <div className="rounded-xl bg-[#F8FAFC] p-3">
                        <div className="text-[11px] text-slate-500">Quy tắc giờ lái tài xế</div>
                        <div
                          className={`mt-1 text-xs font-bold ${
                            partner.driverHoursRuleCompliant ? 'text-[#059669]' : 'text-amber-800'
                          }`}
                        >
                          {partner.driverHoursRuleCompliant
                            ? 'Đạt (≤4h liên tục / ≤10h ngày)'
                            : 'Cần đối soát lịch ca'}
                        </div>
                        <div className="text-[10px] text-slate-500">
                          Cập nhật: {formatVietnamDate(partner.updatedAt)}
                        </div>
                      </div>
                    </div>

                    {partner.reviewNote && (
                      <div className="mt-3 rounded-xl border border-slate-200 bg-[#F8FAFC] px-3.5 py-2.5 text-xs text-slate-700">
                        <span className="font-semibold text-[#0F2336]">Ghi chú hồ sơ gần nhất:</span>{' '}
                        {partner.reviewNote}
                      </div>
                    )}

                    {/* ND 158 rejection / validation error callout */}
                    {partnerError && (
                      <div className="mt-3 flex items-start gap-2 rounded-xl border border-red-300 bg-red-50 px-3.5 py-3 text-xs font-semibold text-red-900">
                        <AlertOctagon className="mt-0.5 h-4 w-4 shrink-0 text-red-700" />
                        <span>{partnerError}</span>
                      </div>
                    )}

                    {/* Decision controls */}
                    <div className="mt-4 flex flex-col gap-3 border-t border-slate-100 pt-4 sm:flex-row sm:items-center sm:justify-between">
                      <input
                        type="text"
                        value={noteByPartnerId[partner.partnerId] ?? ''}
                        onChange={(e) =>
                          setNoteByPartnerId((prev) => ({
                            ...prev,
                            [partner.partnerId]: e.target.value,
                          }))
                        }
                        placeholder="Nhập ghi chú hậu kiểm NĐ 158 (bắt buộc ≥ 5 ký tự)..."
                        className="w-full rounded-lg border border-slate-300 px-3 py-2 text-xs text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20 sm:max-w-md"
                      />

                      <div className="flex flex-wrap items-center gap-2">
                        <button
                          type="button"
                          disabled={isSubmitting}
                          onClick={() => void handlePartnerDecision(partner, 'APPROVED')}
                          className="inline-flex items-center gap-1.5 rounded-lg bg-[#059669] px-3.5 py-2 text-xs font-semibold text-white shadow-sm transition hover:bg-[#047857] disabled:opacity-60"
                        >
                          <CheckCircle2 className="h-3.5 w-3.5" />
                          <span>Duyệt đối tác</span>
                        </button>

                        <button
                          type="button"
                          disabled={isSubmitting}
                          onClick={() => void handlePartnerDecision(partner, 'REJECTED')}
                          className="inline-flex items-center gap-1.5 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs font-semibold text-red-700 transition hover:bg-red-600 hover:text-white disabled:opacity-60"
                        >
                          <XCircle className="h-3.5 w-3.5" />
                          <span>Từ chối</span>
                        </button>

                        <button
                          type="button"
                          disabled={isSubmitting}
                          onClick={() => void handlePartnerDecision(partner, 'SUSPENDED')}
                          className="inline-flex items-center gap-1.5 rounded-lg border border-amber-300 bg-amber-50 px-3 py-2 text-xs font-semibold text-amber-900 transition hover:bg-amber-600 hover:text-white disabled:opacity-60"
                        >
                          <Ban className="h-3.5 w-3.5" />
                          <span>Tạm đình chỉ</span>
                        </button>
                      </div>
                    </div>
                  </article>
                );
              })
            )}
          </section>
        )}

        {/* TAB 3: EVENT RFQ REQUESTS */}
        {activeTab === 'rfq' && (
          <section className="space-y-4">
            <div className="flex flex-wrap items-center gap-1.5">
              {(['ALL', 'BIDDING_OPEN', 'AWARDED_TGTT', 'EXPIRED'] as const).map((st) => (
                <button
                  key={st}
                  type="button"
                  onClick={() => setRfqStatusFilter(st)}
                  className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                    rfqStatusFilter === st
                      ? 'bg-[#0F2336] text-white'
                      : 'border border-[#E2E8F0] bg-white text-slate-600 hover:bg-[#F8FAFC]'
                  }`}
                >
                  {st === 'ALL'
                    ? `Tất cả RFQ (${rfqRequests.length})`
                    : RFQ_STATUS_META[st].label}
                </button>
              ))}
            </div>

            <div className="overflow-hidden rounded-2xl border border-[#E2E8F0] bg-white shadow-sm">
              <div className="overflow-x-auto">
                <table className="w-full text-left text-xs">
                  <thead className="border-b border-[#E2E8F0] bg-[#F8FAFC] text-[11px] uppercase tracking-wider text-slate-500">
                    <tr>
                      <th className="px-4 py-3 font-semibold">Mã RFQ &amp; Sự kiện</th>
                      <th className="px-4 py-3 font-semibold">Doanh nghiệp yêu cầu</th>
                      <th className="px-4 py-3 font-semibold">TP &amp; Ngày phục vụ</th>
                      <th className="px-4 py-3 font-semibold">Quy mô đoàn xe</th>
                      <th className="px-4 py-3 text-right font-semibold">Chào giá tốt nhất</th>
                      <th className="px-4 py-3 font-semibold">Pháp lý &amp; VAT</th>
                      <th className="px-4 py-3 font-semibold">Trạng thái</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#E2E8F0]">
                    {filteredRfqs.length === 0 ? (
                      <tr>
                        <td colSpan={7} className="px-4 py-10 text-center text-slate-500">
                          Không có yêu cầu báo giá sự kiện (RFQ) nào khớp bộ lọc.
                        </td>
                      </tr>
                    ) : (
                      filteredRfqs.map((rfq) => {
                        const st = RFQ_STATUS_META[rfq.status];
                        return (
                          <tr key={rfq.rfqId} className="hover:bg-[#F8FAFC]">
                            <td className="px-4 py-3.5">
                              <div className="flex flex-wrap items-center gap-1.5">
                                <span className="font-mono font-bold text-[#008BA3]">
                                  {rfq.rfqId}
                                </span>
                                <span className="rounded bg-slate-100 px-1.5 py-0.5 text-[10px] font-semibold text-slate-700">
                                  {RFQ_EVENT_LABELS[rfq.eventType]}
                                </span>
                              </div>
                              <div className="mt-1 max-w-sm font-semibold text-[#0F2336]">
                                {rfq.title}
                              </div>
                            </td>
                            <td className="px-4 py-3.5 font-medium text-[#0F2336]">
                              {rfq.requesterCompany}
                            </td>
                            <td className="px-4 py-3.5">
                              <span className="rounded bg-[#0F2336] px-2 py-0.5 font-mono text-[10px] font-bold text-white">
                                {rfq.cityCode}
                              </span>
                              <div className="mt-1 inline-flex items-center gap-1 font-mono text-[11px] text-slate-600">
                                <CalendarDays className="h-3 w-3 text-slate-400" />
                                <span>{formatVietnamDate(rfq.eventDate)}</span>
                              </div>
                            </td>
                            <td className="px-4 py-3.5 font-mono">
                              <div className="font-bold text-[#0F2336]">{rfq.vehicleCount} xe</div>
                              <div className="text-[11px] text-slate-500">
                                {rfq.passengerCount} hành khách
                              </div>
                            </td>
                            <td className="px-4 py-3.5 text-right font-mono">
                              <div className="font-bold text-[#059669]">
                                {rfq.lowestBidVnd !== null
                                  ? formatVnd(rfq.lowestBidVnd)
                                  : 'Chưa có chào giá'}
                              </div>
                              <div className="text-[11px] text-slate-500">
                                {rfq.bidsCount} hồ sơ chào giá
                              </div>
                            </td>
                            <td className="px-4 py-3.5">
                              <div className="flex flex-col gap-1">
                                <span className="inline-flex w-fit rounded border border-[#00A9C6]/35 bg-[#E0F4F8] px-1.5 py-0.5 font-mono text-[10px] font-semibold text-[#008BA3]">
                                  {rfq.charterMode}
                                </span>
                                {rfq.requireVatInvoice && (
                                  <span className="inline-flex w-fit rounded border border-[#C6EFE0] bg-[#F2FBF7] px-1.5 py-0.5 text-[10px] font-semibold text-[#059669]">
                                    Yêu cầu Hóa đơn GTGT
                                  </span>
                                )}
                              </div>
                            </td>
                            <td className="px-4 py-3.5">
                              <span
                                className={`inline-flex rounded-full border px-2.5 py-0.5 text-[11px] font-bold ${st.className}`}
                              >
                                {st.label}
                              </span>
                              <div className="mt-1 text-[10px] text-slate-400">
                                Tạo: {formatVietnamDate(rfq.createdAt)}
                              </div>
                            </td>
                          </tr>
                        );
                      })
                    )}
                  </tbody>
                </table>
              </div>
            </div>
          </section>
        )}
      </div>
    </RbacGuard>
  );
}
