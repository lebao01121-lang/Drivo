'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import {
  AlertOctagon,
  AlertTriangle,
  CheckCircle2,
  PauseCircle,
  PlayCircle,
  Plus,
  Search,
  ShieldAlert,
  ShieldCheck,
  TicketPercent,
  X,
} from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import {
  createAdminPromotion,
  fetchAdminPromotions,
  toggleAdminPromotionStatus,
} from '@/lib/api-client';
import { formatVietnamDate, formatVnd } from '@/lib/format';
import type {
  AdminCm2GuardrailSummary,
  AdminPromotionCampaign,
  AdminPromotionChannel,
  AdminPromotionDiscountType,
  AdminPromotionStatus,
  AdminPromotionsPayload,
  CityCode,
  DataSourceMode,
} from '@/lib/types';

const ALL_CITIES: ReadonlyArray<{ code: CityCode; label: string }> = [
  { code: 'SGN', label: 'TP.HCM (SGN)' },
  { code: 'HAN', label: 'Hà Nội (HAN)' },
  { code: 'DAD', label: 'Đà Nẵng (DAD)' },
  { code: 'CXR', label: 'Nha Trang (CXR)' },
  { code: 'PQC', label: 'Phú Quốc (PQC)' },
];

const CHANNEL_META: Record<AdminPromotionChannel, { label: string; className: string }> = {
  VOUCHER: {
    label: 'Voucher',
    className: 'border-[#00A9C6]/35 bg-[#E0F4F8] text-[#008BA3]',
  },
  REFERRAL_TWO_WAY: {
    label: 'Giới thiệu 2 chiều',
    className: 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]',
  },
  FIRST_TRIP: {
    label: 'Chuyến đầu / Khách lặp lại',
    className: 'border-[#0F2336]/20 bg-[#0F2336]/5 text-[#0F2336]',
  },
  CITY_EXPANSION: {
    label: 'Mở rộng TP',
    className: 'border-amber-300 bg-amber-50 text-amber-900',
  },
};

const STATUS_META: Record<AdminPromotionStatus, { label: string; className: string }> = {
  ACTIVE: {
    label: 'Đang chạy',
    className: 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]',
  },
  PAUSED: {
    label: 'Tạm dừng',
    className: 'border-amber-300 bg-amber-50 text-amber-900',
  },
  EXHAUSTED: {
    label: 'Hết ngân sách',
    className: 'border-slate-300 bg-slate-100 text-slate-700',
  },
  EXPIRED: {
    label: 'Hết hạn',
    className: 'border-red-200 bg-red-50 text-red-700',
  },
};

function guardrailVisual(status: AdminCm2GuardrailSummary['status']) {
  if (status === 'BREACHED') {
    return {
      badge: 'CIRCUIT_BREAKER (Vượt ngưỡng CM2)',
      containerClass: 'border-red-300 bg-red-50/90 text-red-950',
      badgeClass: 'bg-red-700 text-white',
      barClass: 'bg-red-600',
      note: 'Tỷ lệ chi khuyến mãi vượt trần cấu hình máy chủ — ưu tiên tạm dừng khẩn cấp các mã tiêu ngân sách lớn để bảo vệ biên CM2 dương.',
    };
  }
  if (status === 'WARNING') {
    return {
      badge: 'WARNING (Cận ngưỡng CM2)',
      containerClass: 'border-amber-300 bg-amber-50/90 text-amber-950',
      badgeClass: 'bg-amber-600 text-white',
      barClass: 'bg-amber-500',
      note: 'Tỷ lệ chi ưu đãi đang tiến gần ngưỡng trần CM2 do máy chủ cấu hình — cân nhắc siết minRentalDays hoặc tạm dừng mã ngoài cao điểm.',
    };
  }
  return {
    badge: 'HEALTHY (Trong biên CM2 dương)',
    containerClass: 'border-[#C6EFE0] bg-[#F2FBF7] text-[#0F2336]',
    badgeClass: 'bg-[#059669] text-white',
    barClass: 'bg-[#10B981]',
    note: 'Tỷ lệ chi ưu đãi nằm trong giới hạn an toàn do máy chủ cấu hình. Anti-Fraud Graph và điều kiện COMPLETED + X ngày đang bật cho toàn bộ chiến dịch.',
  };
}

function getDefaultValidUntilDate(): string {
  const target = new Date(Date.now() + 45 * 24 * 60 * 60 * 1000);
  const yyyy = target.getFullYear();
  const mm = String(target.getMonth() + 1).padStart(2, '0');
  const dd = String(target.getDate()).padStart(2, '0');
  return `${yyyy}-${mm}-${dd}`;
}

interface PendingToggleTarget {
  campaign: AdminPromotionCampaign;
  nextStatus: 'ACTIVE' | 'PAUSED';
}

export default function AdminPromotionsPage() {
  const { role, roleDef } = useAdminContext();

  const [payload, setPayload] = useState<AdminPromotionsPayload | null>(null);
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState(true);

  const [statusFilter, setStatusFilter] = useState<'ALL' | AdminPromotionStatus>('ALL');
  const [channelFilter, setChannelFilter] = useState<'ALL' | AdminPromotionChannel>('ALL');
  const [searchQuery, setSearchQuery] = useState('');

  const [banner, setBanner] = useState<{
    tone: 'success' | 'error';
    message: string;
  } | null>(null);

  // Toggle status modal state
  const [toggleTarget, setToggleTarget] = useState<PendingToggleTarget | null>(null);
  const [toggleReason, setToggleReason] = useState('');
  const [toggleError, setToggleError] = useState<string | null>(null);
  const [toggling, setToggling] = useState(false);

  // Create modal state
  const [createOpen, setCreateOpen] = useState(false);
  const [code, setCode] = useState('');
  const [title, setTitle] = useState('');
  const [channel, setChannel] = useState<AdminPromotionChannel>('VOUCHER');
  const [discountType, setDiscountType] = useState<AdminPromotionDiscountType>('FIXED_VND');
  const [discountValue, setDiscountValue] = useState('150000');
  const [maxDiscountVnd, setMaxDiscountVnd] = useState('150000');
  const [minRentalDays, setMinRentalDays] = useState('2');
  const [minOrderValueVnd, setMinOrderValueVnd] = useState('1500000');
  const [applicableCities, setApplicableCities] = useState<CityCode[]>(['SGN', 'HAN']);
  const [budgetCapVnd, setBudgetCapVnd] = useState('50000000');
  const [maxRedemptions, setMaxRedemptions] = useState('300');
  const [validUntil, setValidUntil] = useState<string>(getDefaultValidUntilDate);
  const [createError, setCreateError] = useState<string | null>(null);
  const [creating, setCreating] = useState(false);

  const loadPromotions = useCallback(async () => {
    setLoading(true);
    const res = await fetchAdminPromotions(role);
    setPayload(res.data);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadPromotions();
  }, [loadPromotions]);

  const guardrail = payload?.cm2Guardrail;
  const campaigns = useMemo(() => payload?.campaigns ?? [], [payload]);

  const filteredCampaigns = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return campaigns.filter((c) => {
      if (statusFilter !== 'ALL' && c.status !== statusFilter) return false;
      if (channelFilter !== 'ALL' && c.channel !== channelFilter) return false;
      if (q) {
        const hay = `${c.code} ${c.title} ${c.applicableCities.join(' ')}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }, [campaigns, statusFilter, channelFilter, searchQuery]);

  const totalFraudBlocked = useMemo(
    () => campaigns.reduce((sum, item) => sum + item.blockedFraudAttempts, 0),
    [campaigns],
  );

  function openToggleModal(campaign: AdminPromotionCampaign, nextStatus: 'ACTIVE' | 'PAUSED') {
    setToggleTarget({ campaign, nextStatus });
    setToggleReason('');
    setToggleError(null);
  }

  async function handleConfirmToggle(e: React.FormEvent) {
    e.preventDefault();
    if (!toggleTarget) return;

    const trimmed = toggleReason.trim();
    if (trimmed.length < 5) {
      setToggleError('Vui lòng nhập lý do bật/tạm dừng chiến dịch tối thiểu 5 ký tự.');
      return;
    }

    setToggling(true);
    setToggleError(null);

    const res = await toggleAdminPromotionStatus(
      role,
      toggleTarget.campaign.code,
      toggleTarget.nextStatus,
      trimmed,
      roleDef.operatorId,
    );

    if (!res.data) {
      setToggleError(res.error ?? 'Không thể cập nhật trạng thái chiến dịch.');
      setToggling(false);
      return;
    }

    const updated = res.data;
    setPayload((prev) => {
      if (!prev) return prev;
      const nextCampaigns = prev.campaigns.map((item) =>
        item.code === updated.code
          ? {
              ...item,
              status: updated.status,
              updatedAt: updated.updatedAt,
              lastToggleReason: updated.reason,
            }
          : item,
      );
      const activeCampaigns = nextCampaigns.filter((c) => c.status === 'ACTIVE').length;
      return {
        cm2Guardrail: {
          ...prev.cm2Guardrail,
          activeCampaigns,
        },
        campaigns: nextCampaigns,
      };
    });

    setBanner({
      tone: 'success',
      message: `Đã ${updated.status === 'PAUSED' ? 'tạm dừng khẩn cấp' : 'kích hoạt lại'} mã ${updated.code} (${res.source === 'live' ? 'Backend Live' : 'Offline Preview'}).`,
    });
    setToggling(false);
    setToggleTarget(null);
    setToggleReason('');
  }

  function toggleCitySelection(city: CityCode) {
    setApplicableCities((prev) =>
      prev.includes(city) ? prev.filter((item) => item !== city) : [...prev, city],
    );
  }

  function resetCreateForm() {
    setCode('');
    setTitle('');
    setChannel('VOUCHER');
    setDiscountType('FIXED_VND');
    setDiscountValue('150000');
    setMaxDiscountVnd('150000');
    setMinRentalDays('2');
    setMinOrderValueVnd('1500000');
    setApplicableCities(['SGN', 'HAN']);
    setBudgetCapVnd('50000000');
    setMaxRedemptions('300');
    setValidUntil(getDefaultValidUntilDate());
    setCreateError(null);
  }

  async function handleCreateCampaign(e: React.FormEvent) {
    e.preventDefault();
    setCreateError(null);

    const normalizedCode = code.trim().toUpperCase();
    if (!/^[A-Z0-9_-]{3,24}$/.test(normalizedCode)) {
      setCreateError(
        'Mã ưu đãi phải gồm 3–24 ký tự viết hoa không dấu (A-Z, 0-9, gạch ngang hoặc gạch dưới).',
      );
      return;
    }
    if (campaigns.some((c) => c.code.toUpperCase() === normalizedCode)) {
      setCreateError(`Mã ưu đãi ${normalizedCode} đã tồn tại trong danh sách chiến dịch.`);
      return;
    }

    const trimmedTitle = title.trim();
    if (trimmedTitle.length < 5) {
      setCreateError('Tiêu đề chiến dịch cần tối thiểu 5 ký tự.');
      return;
    }

    const parsedDiscount = Number(discountValue);
    const parsedMaxDiscount = Number(maxDiscountVnd);
    const parsedMinDays = Number(minRentalDays);
    const parsedMinOrder = Number(minOrderValueVnd);
    const parsedBudgetCap = Number(budgetCapVnd);
    const parsedMaxRedemptions = Number(maxRedemptions);

    if (
      !Number.isInteger(parsedDiscount) ||
      parsedDiscount <= 0 ||
      !Number.isInteger(parsedMaxDiscount) ||
      parsedMaxDiscount <= 0
    ) {
      setCreateError('Giá trị giảm và mức giảm tối đa phải là số nguyên dương (VND hoặc %).');
      return;
    }

    if (discountType === 'PERCENT' && (parsedDiscount < 1 || parsedDiscount > 50)) {
      setCreateError('Mức giảm theo phần trăm phải là số nguyên từ 1 đến 50 để bảo vệ biên CM2.');
      return;
    }

    if (discountType === 'FIXED_VND' && parsedDiscount < 10000) {
      setCreateError('Mức giảm cố định tối thiểu là 10.000 đ (số nguyên VND).');
      return;
    }

    if (discountType === 'FIXED_VND' && parsedMaxDiscount < parsedDiscount) {
      setCreateError('Mức giảm tối đa (VND) không được nhỏ hơn mức giảm cố định.');
      return;
    }

    if (!Number.isInteger(parsedMinDays) || parsedMinDays < 1) {
      setCreateError('Số ngày thuê tối thiểu phải là số nguyên lớn hơn hoặc bằng 1.');
      return;
    }

    if (!Number.isInteger(parsedMinOrder) || parsedMinOrder < 0) {
      setCreateError('Giá trị đơn tối thiểu (VND) phải là số nguyên không âm.');
      return;
    }

    if (applicableCities.length === 0) {
      setCreateError('Vui lòng chọn ít nhất 1 thành phố áp dụng.');
      return;
    }

    if (!Number.isInteger(parsedBudgetCap) || parsedBudgetCap < parsedMaxDiscount) {
      setCreateError(
        'Ngân sách trần chiến dịch (VND nguyên) phải lớn hơn hoặc bằng mức giảm tối đa.',
      );
      return;
    }

    if (!Number.isInteger(parsedMaxRedemptions) || parsedMaxRedemptions < 1) {
      setCreateError('Giới hạn lượt sử dụng phải là số nguyên dương.');
      return;
    }

    const validUntilIso = validUntil ? `${validUntil}T23:59:59+07:00` : '';
    const validUntilMs = new Date(validUntilIso).getTime();
    if (!validUntil || !Number.isFinite(validUntilMs) || validUntilMs <= Date.now()) {
      setCreateError('Ngày hết hạn phải hợp lệ và nằm trong tương lai.');
      return;
    }

    setCreating(true);

    const res = await createAdminPromotion(
      role,
      {
        code: normalizedCode,
        title: trimmedTitle,
        channel,
        discountType,
        discountValue: parsedDiscount,
        maxDiscountVnd: discountType === 'FIXED_VND' ? parsedDiscount : parsedMaxDiscount,
        minRentalDays: parsedMinDays,
        minOrderValueVnd: parsedMinOrder,
        applicableCities,
        budgetCapVnd: parsedBudgetCap,
        maxRedemptions: parsedMaxRedemptions,
        validUntil: validUntilIso,
      },
      roleDef.operatorId,
    );

    if (!res.data) {
      setCreateError(res.error ?? 'Không thể tạo mã ưu đãi mới.');
      setCreating(false);
      return;
    }

    const created = res.data;
    setPayload((prev) => {
      if (!prev) return prev;
      const nextCampaigns = [created, ...prev.campaigns];
      return {
        cm2Guardrail: {
          ...prev.cm2Guardrail,
          activeCampaigns: nextCampaigns.filter((c) => c.status === 'ACTIVE').length,
          totalBudgetCapVnd: prev.cm2Guardrail.totalBudgetCapVnd + created.budgetCapVnd,
        },
        campaigns: nextCampaigns,
      };
    });

    setBanner({
      tone: 'success',
      message: `Đã phát hành mã ưu đãi ${created.code} với CM2 Guard & Anti-Fraud Graph (${res.source === 'live' ? 'Backend Live' : 'Offline Preview'}).`,
    });
    setCreating(false);
    setCreateOpen(false);
    resetCreateForm();
  }

  const ratioFillPercent = guardrail
    ? Math.min(
        100,
        guardrail.maxPromoSpendRatioPct > 0
          ? (guardrail.currentPromoSpendRatioPct / guardrail.maxPromoSpendRatioPct) * 100
          : 0,
      )
    : 0;

  const guardrailStyle = guardrail ? guardrailVisual(guardrail.status) : null;

  return (
    <RbacGuard section="promotions">
      <div className="space-y-6">
        {/* Header */}
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <h1 className="text-2xl font-bold tracking-tight text-[#0F2336]">
              Quản lý Mã ưu đãi &amp; Giới thiệu CM2 Guard
            </h1>
            <p className="mt-1 text-sm text-slate-600">
              Điều phối Voucher, ưu đãi mở rộng thành phố và thưởng giới thiệu 2 chiều (giải ngân
              sau <code>COMPLETED + X ngày</code>) gắn liền bảo vệ biên lợi nhuận CM2 và Anti-Fraud
              Graph.
            </p>
          </div>
          <button
            type="button"
            onClick={() => {
              resetCreateForm();
              setCreateOpen(true);
            }}
            className="inline-flex items-center justify-center gap-1.5 rounded-xl bg-[#00A9C6] px-4 py-2.5 text-xs font-bold text-white shadow-sm transition hover:bg-[#008BA3]"
          >
            <Plus className="h-4 w-4" />
            <span>Tạo mã ưu đãi mới</span>
          </button>
        </div>

        <DataSourceBanner
          source={source}
          endpointLabel="/admin/promotions"
          loading={loading}
          onRefresh={loadPromotions}
        />

        {/* Top CM2 & Referral Guardrail Banner */}
        {guardrail && guardrailStyle && (
          <section className={`rounded-2xl border p-5 shadow-sm ${guardrailStyle.containerClass}`}>
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div className="flex items-start gap-3">
                <span className="mt-0.5 flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-white/80 text-[#0F2336] shadow-sm">
                  {guardrail.status === 'BREACHED' ? (
                    <AlertOctagon className="h-5 w-5 text-red-700" />
                  ) : guardrail.status === 'WARNING' ? (
                    <AlertTriangle className="h-5 w-5 text-amber-700" />
                  ) : (
                    <ShieldCheck className="h-5 w-5 text-[#059669]" />
                  )}
                </span>
                <div>
                  <div className="flex flex-wrap items-center gap-2">
                    <h2 className="text-sm font-bold text-[#0F2336]">
                      Rào chắn CM2 &amp; Tỷ lệ Chi Khuyến mãi / GMV (Đọc động từ Máy chủ)
                    </h2>
                    <span
                      className={`rounded-full px-2.5 py-0.5 font-mono text-[10px] font-bold ${guardrailStyle.badgeClass}`}
                    >
                      {guardrailStyle.badge}
                    </span>
                  </div>
                  <p className="mt-1 text-xs leading-relaxed opacity-90">{guardrailStyle.note}</p>
                </div>
              </div>

              <div className="text-right font-mono">
                <div className="text-lg font-extrabold text-[#0F2336]">
                  {guardrail.currentPromoSpendRatioPct.toFixed(2)}%{' '}
                  <span className="text-xs font-semibold text-slate-500">
                    / trần {guardrail.maxPromoSpendRatioPct.toFixed(2)}%
                  </span>
                </div>
                <div className="text-[11px] text-slate-500">
                  Mức sử dụng trần CM2: {ratioFillPercent.toFixed(1)}%
                </div>
              </div>
            </div>

            <div className="mt-4 h-2.5 w-full overflow-hidden rounded-full bg-white/90 ring-1 ring-black/5">
              <div
                className={`h-full rounded-full transition-all ${guardrailStyle.barClass}`}
                style={{ width: `${ratioFillPercent}%` }}
              />
            </div>
          </section>
        )}

        {/* KPI Cards */}
        {guardrail && (
          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
            <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
              <div className="text-xs text-slate-500">Chiến dịch đang kích hoạt</div>
              <div className="mt-1 font-mono text-xl font-bold text-[#059669]">
                {guardrail.activeCampaigns}{' '}
                <span className="text-xs font-normal text-slate-500">
                  / {campaigns.length} chiến dịch
                </span>
              </div>
              <div className="mt-0.5 text-[11px] text-slate-500">
                Toàn bộ bật CM2 Guard &amp; Anti-Fraud
              </div>
            </div>

            <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
              <div className="text-xs text-slate-500">Ngân sách đã giải ngân</div>
              <div className="mt-1 font-mono text-xl font-bold text-[#008BA3]">
                {formatVnd(guardrail.totalRedeemedVnd)}
              </div>
              <div className="mt-0.5 font-mono text-[11px] text-slate-500">
                Trần tổng: {formatVnd(guardrail.totalBudgetCapVnd)}
              </div>
            </div>

            <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
              <div className="text-xs text-slate-500">Ngân sách khả dụng còn lại</div>
              <div className="mt-1 font-mono text-xl font-bold text-[#0F2336]">
                {formatVnd(Math.max(0, guardrail.totalBudgetCapVnd - guardrail.totalRedeemedVnd))}
              </div>
              <div className="mt-0.5 text-[11px] text-slate-500">
                Hạch toán theo đơn vị VND nguyên
              </div>
            </div>

            <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
              <div className="text-xs text-slate-500">Thu hồi thưởng Referral (Clawback)</div>
              <div className="mt-1 font-mono text-xl font-bold text-amber-800">
                {guardrail.referralClawbackCount} lượt
              </div>
              <div className="mt-0.5 text-[11px] text-slate-500">
                {totalFraudBlocked} lần chặn tự giao dịch Anti-Fraud
              </div>
            </div>
          </div>
        )}

        {banner && (
          <div
            className={`flex items-start justify-between gap-3 rounded-xl border px-4 py-3 text-xs font-medium ${
              banner.tone === 'success'
                ? 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]'
                : 'border-red-200 bg-red-50 text-red-800'
            }`}
          >
            <div className="flex items-center gap-2">
              {banner.tone === 'success' ? (
                <CheckCircle2 className="h-4 w-4 shrink-0" />
              ) : (
                <AlertTriangle className="h-4 w-4 shrink-0" />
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

        {/* Filters bar */}
        <div className="space-y-3 rounded-2xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
          <div className="flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
            {/* Status filter */}
            <div className="flex flex-wrap items-center gap-1.5">
              {(['ALL', 'ACTIVE', 'PAUSED', 'EXHAUSTED', 'EXPIRED'] as const).map((status) => (
                <button
                  key={status}
                  type="button"
                  onClick={() => setStatusFilter(status)}
                  className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                    statusFilter === status
                      ? 'bg-[#0F2336] text-white'
                      : 'border border-[#E2E8F0] bg-white text-slate-600 hover:bg-[#F8FAFC]'
                  }`}
                >
                  {status === 'ALL' ? `Tất cả (${campaigns.length})` : STATUS_META[status].label}
                </button>
              ))}
            </div>

            {/* Search */}
            <div className="relative w-full lg:max-w-xs">
              <Search className="pointer-events-none absolute left-3 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-slate-400" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Tìm theo mã, tên chiến dịch, TP..."
                className="w-full rounded-lg border border-slate-300 py-1.5 pl-8 pr-3 text-xs text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
              />
            </div>
          </div>

          {/* Channel / Type filter */}
          <div className="flex flex-wrap items-center gap-1.5 border-t border-slate-100 pt-3">
            <span className="mr-1 text-[11px] font-semibold text-slate-500">Loại chiến dịch:</span>
            {(['ALL', 'VOUCHER', 'REFERRAL_TWO_WAY', 'FIRST_TRIP', 'CITY_EXPANSION'] as const).map(
              (ch) => (
                <button
                  key={ch}
                  type="button"
                  onClick={() => setChannelFilter(ch)}
                  className={`rounded-full px-3 py-1 text-[11px] font-semibold transition ${
                    channelFilter === ch
                      ? 'bg-[#00A9C6] text-white shadow-sm'
                      : 'border border-[#E2E8F0] bg-[#F8FAFC] text-slate-600 hover:bg-slate-100'
                  }`}
                >
                  {ch === 'ALL' ? 'Tất cả loại' : CHANNEL_META[ch].label}
                </button>
              ),
            )}
          </div>
        </div>

        {/* Campaigns List */}
        {filteredCampaigns.length === 0 ? (
          <div className="rounded-2xl border border-dashed border-[#E2E8F0] bg-white p-10 text-center text-sm text-slate-500">
            Không có chiến dịch ưu đãi nào khớp bộ lọc hiện tại.
          </div>
        ) : (
          <div className="space-y-4">
            {filteredCampaigns.map((campaign) => {
              const chMeta = CHANNEL_META[campaign.channel];
              const stMeta = STATUS_META[campaign.status];
              const budgetUsedPct =
                campaign.budgetCapVnd > 0
                  ? Math.min(100, (campaign.redeemedVnd / campaign.budgetCapVnd) * 100)
                  : 0;
              const redemptionPct =
                campaign.maxRedemptions > 0
                  ? Math.min(100, (campaign.redemptionCount / campaign.maxRedemptions) * 100)
                  : 0;

              return (
                <article
                  key={campaign.code}
                  className={`rounded-2xl border bg-white p-5 shadow-sm ${
                    campaign.status === 'PAUSED'
                      ? 'border-amber-200'
                      : campaign.status === 'EXPIRED'
                        ? 'border-slate-200 opacity-85'
                        : 'border-[#E2E8F0]'
                  }`}
                >
                  <div className="flex flex-wrap items-start justify-between gap-4 border-b border-slate-100 pb-4">
                    <div className="space-y-1.5">
                      <div className="flex flex-wrap items-center gap-2">
                        <span className="inline-flex items-center gap-1.5 rounded-lg bg-[#0F2336] px-2.5 py-1 font-mono text-xs font-bold text-[#7CE7F8]">
                          <TicketPercent className="h-3.5 w-3.5 text-[#00A9C6]" />
                          <span>{campaign.code}</span>
                        </span>
                        <span
                          className={`rounded-full border px-2.5 py-0.5 text-[11px] font-semibold ${chMeta.className}`}
                        >
                          {chMeta.label}
                        </span>
                        <span
                          className={`rounded-full border px-2.5 py-0.5 text-[11px] font-bold ${stMeta.className}`}
                        >
                          {stMeta.label}
                        </span>
                        {campaign.cm2GuardEnforced && (
                          <span className="rounded-md border border-[#C6EFE0] bg-[#F2FBF7] px-2 py-0.5 text-[10px] font-bold text-[#059669]">
                            CM2 Guard ON
                          </span>
                        )}
                      </div>
                      <h3 className="text-sm font-bold text-[#0F2336]">{campaign.title}</h3>
                      <div className="flex flex-wrap items-center gap-1.5 text-[11px] text-slate-500">
                        <span>Hiệu lực:</span>
                        <strong className="font-mono text-[#0F2336]">
                          {formatVietnamDate(campaign.validFrom)} →{' '}
                          {formatVietnamDate(campaign.validUntil)}
                        </strong>
                        <span>·</span>
                        <span>Áp dụng TP:</span>
                        {campaign.applicableCities.map((city) => (
                          <span
                            key={city}
                            className="rounded bg-slate-100 px-1.5 py-0.5 font-mono text-[10px] font-bold text-[#0F2336]"
                          >
                            {city}
                          </span>
                        ))}
                      </div>
                    </div>

                    {/* Discount summary + Toggle action */}
                    <div className="flex flex-col items-start gap-2 sm:items-end">
                      <div className="rounded-xl border border-[#00A9C6]/30 bg-[#E0F4F8]/70 px-3 py-1.5 text-right">
                        <div className="font-mono text-sm font-extrabold text-[#008BA3]">
                          {campaign.discountType === 'FIXED_VND'
                            ? `Giảm ${formatVnd(campaign.discountValue)}`
                            : `Giảm ${campaign.discountValue}% (tối đa ${formatVnd(campaign.maxDiscountVnd)})`}
                        </div>
                        <div className="text-[11px] text-slate-600">
                          Thuê ≥ <strong>{campaign.minRentalDays} ngày</strong> · Đơn ≥{' '}
                          <span className="font-mono font-semibold">
                            {formatVnd(campaign.minOrderValueVnd)}
                          </span>
                        </div>
                      </div>

                      {campaign.status === 'ACTIVE' && (
                        <button
                          type="button"
                          onClick={() => openToggleModal(campaign, 'PAUSED')}
                          className="inline-flex items-center gap-1.5 rounded-lg border border-amber-300 bg-amber-50 px-3 py-1.5 text-xs font-semibold text-amber-900 transition hover:bg-amber-600 hover:text-white"
                        >
                          <PauseCircle className="h-3.5 w-3.5" />
                          <span>Tạm dừng khẩn cấp</span>
                        </button>
                      )}

                      {campaign.status === 'PAUSED' && (
                        <button
                          type="button"
                          onClick={() => openToggleModal(campaign, 'ACTIVE')}
                          className="inline-flex items-center gap-1.5 rounded-lg bg-[#059669] px-3.5 py-1.5 text-xs font-semibold text-white shadow-sm transition hover:bg-[#047857]"
                        >
                          <PlayCircle className="h-3.5 w-3.5" />
                          <span>Kích hoạt lại</span>
                        </button>
                      )}
                    </div>
                  </div>

                  {/* Progress & metrics */}
                  <div className="mt-4 grid gap-4 md:grid-cols-3">
                    <div className="rounded-xl bg-[#F8FAFC] p-3">
                      <div className="flex items-center justify-between text-[11px]">
                        <span className="font-medium text-slate-500">Tiến độ ngân sách</span>
                        <span className="font-mono font-bold text-[#0F2336]">
                          {budgetUsedPct.toFixed(1)}%
                        </span>
                      </div>
                      <div className="mt-1.5 h-2 overflow-hidden rounded-full bg-slate-200">
                        <div
                          className={`h-full rounded-full ${
                            budgetUsedPct >= 85 ? 'bg-amber-500' : 'bg-[#00A9C6]'
                          }`}
                          style={{ width: `${budgetUsedPct}%` }}
                        />
                      </div>
                      <div className="mt-1.5 font-mono text-[11px] text-slate-600">
                        <strong className="text-[#0F2336]">{formatVnd(campaign.redeemedVnd)}</strong>{' '}
                        / {formatVnd(campaign.budgetCapVnd)}
                      </div>
                    </div>

                    <div className="rounded-xl bg-[#F8FAFC] p-3">
                      <div className="flex items-center justify-between text-[11px]">
                        <span className="font-medium text-slate-500">Lượt sử dụng mã</span>
                        <span className="font-mono font-bold text-[#0F2336]">
                          {redemptionPct.toFixed(1)}%
                        </span>
                      </div>
                      <div className="mt-1.5 h-2 overflow-hidden rounded-full bg-slate-200">
                        <div
                          className="h-full rounded-full bg-[#10B981]"
                          style={{ width: `${redemptionPct}%` }}
                        />
                      </div>
                      <div className="mt-1.5 font-mono text-[11px] text-slate-600">
                        <strong className="text-[#0F2336]">
                          {campaign.redemptionCount.toLocaleString('vi-VN')}
                        </strong>{' '}
                        / {campaign.maxRedemptions.toLocaleString('vi-VN')} lượt
                      </div>
                    </div>

                    <div className="rounded-xl bg-[#F8FAFC] p-3">
                      <div className="text-[11px] font-medium text-slate-500">
                        Kiểm soát Anti-Fraud Graph
                      </div>
                      <div className="mt-1.5 flex items-center gap-2">
                        <ShieldAlert className="h-4 w-4 text-amber-700" />
                        <span className="font-mono text-sm font-bold text-[#0F2336]">
                          {campaign.blockedFraudAttempts} lượt bị chặn
                        </span>
                      </div>
                      <div className="mt-1 text-[11px] text-slate-500">
                        {campaign.antiFraudGraphEnabled
                          ? 'Tự động chặn trùng thiết bị / IP / thẻ thanh toán'
                          : 'Đang tắt kiểm tra đồ thị'}
                      </div>
                    </div>
                  </div>

                  {campaign.lastToggleReason && (
                    <div className="mt-3 rounded-lg border border-amber-200 bg-amber-50/70 px-3 py-2 text-xs text-amber-950">
                      <span className="font-semibold">Lý do cập nhật gần nhất:</span>{' '}
                      {campaign.lastToggleReason}
                    </div>
                  )}
                </article>
              );
            })}
          </div>
        )}

        {/* Toggle Pause / Resume Modal */}
        {toggleTarget && (
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="toggle-promo-title"
            className="fixed inset-0 z-50 flex items-center justify-center bg-[#0F2336]/65 p-4 backdrop-blur-sm"
          >
            <div className="w-full max-w-lg rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-2xl">
              <div className="flex items-start justify-between gap-3 border-b border-[#E2E8F0] pb-4">
                <div>
                  <h3 id="toggle-promo-title" className="text-base font-bold text-[#0F2336]">
                    {toggleTarget.nextStatus === 'PAUSED'
                      ? `Tạm dừng khẩn cấp mã ${toggleTarget.campaign.code}`
                      : `Kích hoạt lại mã ${toggleTarget.campaign.code}`}
                  </h3>
                  <p className="mt-0.5 text-xs text-slate-500">{toggleTarget.campaign.title}</p>
                </div>
                <button
                  type="button"
                  onClick={() => setToggleTarget(null)}
                  className="rounded-lg p-1.5 text-slate-400 hover:bg-[#F8FAFC] hover:text-[#0F2336]"
                >
                  <X className="h-4 w-4" />
                </button>
              </div>

              <form onSubmit={handleConfirmToggle} className="mt-4 space-y-4">
                <div>
                  <label
                    htmlFor="promo-toggle-reason"
                    className="block text-xs font-semibold text-[#0F2336]"
                  >
                    Lý do điều chỉnh trạng thái (bắt buộc ≥ 5 ký tự)
                  </label>
                  <textarea
                    id="promo-toggle-reason"
                    rows={3}
                    required
                    value={toggleReason}
                    onChange={(e) => setToggleReason(e.target.value)}
                    placeholder="VD: Tạm dừng giai đoạn cao điểm cuối tuần để giữ biên CM2 dương tại thị trường..."
                    className="mt-1.5 w-full rounded-lg border border-slate-300 px-3 py-2 text-xs text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
                  />
                  {toggleError && (
                    <p className="mt-1.5 text-xs font-medium text-red-700">{toggleError}</p>
                  )}
                </div>

                <div className="flex items-center justify-end gap-2">
                  <button
                    type="button"
                    onClick={() => setToggleTarget(null)}
                    className="rounded-lg border border-slate-300 px-4 py-2 text-xs font-semibold text-slate-700 hover:bg-[#F8FAFC]"
                  >
                    Hủy
                  </button>
                  <button
                    type="submit"
                    disabled={toggling}
                    className={`rounded-lg px-4 py-2 text-xs font-semibold text-white shadow-sm transition disabled:opacity-60 ${
                      toggleTarget.nextStatus === 'PAUSED'
                        ? 'bg-amber-600 hover:bg-amber-700'
                        : 'bg-[#059669] hover:bg-[#047857]'
                    }`}
                  >
                    {toggling
                      ? 'Đang cập nhật...'
                      : toggleTarget.nextStatus === 'PAUSED'
                        ? 'Xác nhận Tạm dừng'
                        : 'Xác nhận Kích hoạt'}
                  </button>
                </div>
              </form>
            </div>
          </div>
        )}

        {/* Create New Campaign Modal */}
        {createOpen && (
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="create-promo-title"
            className="fixed inset-0 z-50 flex items-center justify-center overflow-y-auto bg-[#0F2336]/65 p-4 backdrop-blur-sm"
          >
            <div className="my-8 w-full max-w-2xl rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-2xl">
              <div className="flex items-start justify-between gap-3 border-b border-[#E2E8F0] pb-4">
                <div>
                  <h3 id="create-promo-title" className="text-base font-bold text-[#0F2336]">
                    Tạo mã ưu đãi mới (Tích hợp CM2 Guard &amp; Anti-Fraud)
                  </h3>
                  <p className="mt-0.5 text-xs text-slate-500">
                    Mọi thông số tiền tệ nhập số nguyên VND; hệ thống tự động áp dụng kiểm tra CM2
                    và chống tự giao dịch khi phát hành.
                  </p>
                </div>
                <button
                  type="button"
                  onClick={() => setCreateOpen(false)}
                  className="rounded-lg p-1.5 text-slate-400 hover:bg-[#F8FAFC] hover:text-[#0F2336]"
                >
                  <X className="h-4 w-4" />
                </button>
              </div>

              <form onSubmit={handleCreateCampaign} className="mt-4 space-y-4">
                <div className="grid gap-3 sm:grid-cols-2">
                  <div>
                    <label className="block text-xs font-semibold text-[#0F2336]">
                      Mã ưu đãi (In hoa, không dấu)
                    </label>
                    <input
                      type="text"
                      required
                      value={code}
                      onChange={(e) => setCode(e.target.value.toUpperCase())}
                      placeholder="VD: DRIVO200"
                      className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs uppercase text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
                    />
                  </div>

                  <div>
                    <label className="block text-xs font-semibold text-[#0F2336]">
                      Kênh chiến dịch
                    </label>
                    <select
                      value={channel}
                      onChange={(e) => setChannel(e.target.value as AdminPromotionChannel)}
                      className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-xs text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
                    >
                      <option value="VOUCHER">Voucher ưu đãi (VOUCHER)</option>
                      <option value="REFERRAL_TWO_WAY">
                        Giới thiệu 2 chiều (REFERRAL_TWO_WAY)
                      </option>
                      <option value="FIRST_TRIP">Chuyến đầu / Khách lặp lại (FIRST_TRIP)</option>
                      <option value="CITY_EXPANSION">Mở rộng thành phố (CITY_EXPANSION)</option>
                    </select>
                  </div>
                </div>

                <div>
                  <label className="block text-xs font-semibold text-[#0F2336]">
                    Tên chiến dịch hiển thị
                  </label>
                  <input
                    type="text"
                    required
                    value={title}
                    onChange={(e) => setTitle(e.target.value)}
                    placeholder="VD: Ưu đãi hành trình 2 ngày cuối tuần tại TP.HCM & Hà Nội"
                    className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 text-xs text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
                  />
                </div>

                <div className="grid gap-3 sm:grid-cols-3">
                  <div>
                    <label className="block text-xs font-semibold text-[#0F2336]">
                      Hình thức giảm
                    </label>
                    <select
                      value={discountType}
                      onChange={(e) => {
                        const next = e.target.value as AdminPromotionDiscountType;
                        setDiscountType(next);
                        if (next === 'PERCENT') {
                          setDiscountValue('8');
                          setMaxDiscountVnd('200000');
                        } else {
                          setDiscountValue('150000');
                          setMaxDiscountVnd('150000');
                        }
                      }}
                      className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-xs text-[#0F2336]"
                    >
                      <option value="FIXED_VND">Số tiền cố định (VND)</option>
                      <option value="PERCENT">Phần trăm (%) có trần</option>
                    </select>
                  </div>

                  <div>
                    <label className="block text-xs font-semibold text-[#0F2336]">
                      {discountType === 'FIXED_VND'
                        ? 'Mức giảm (VND nguyên)'
                        : 'Tỷ lệ giảm (%, 1–50)'}
                    </label>
                    <input
                      type="number"
                      step={1}
                      min={1}
                      required
                      value={discountValue}
                      onChange={(e) => {
                        setDiscountValue(e.target.value);
                        if (discountType === 'FIXED_VND') {
                          setMaxDiscountVnd(e.target.value);
                        }
                      }}
                      className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-[#0F2336]"
                    />
                  </div>

                  <div>
                    <label className="block text-xs font-semibold text-[#0F2336]">
                      Mức giảm tối đa (VND)
                    </label>
                    <input
                      type="number"
                      step={1000}
                      min={10000}
                      required
                      disabled={discountType === 'FIXED_VND'}
                      value={maxDiscountVnd}
                      onChange={(e) => setMaxDiscountVnd(e.target.value)}
                      className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-[#0F2336] disabled:bg-slate-100"
                    />
                  </div>
                </div>

                <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                  <div>
                    <label className="block text-xs font-semibold text-[#0F2336]">
                      Số ngày tối thiểu
                    </label>
                    <input
                      type="number"
                      step={1}
                      min={1}
                      required
                      value={minRentalDays}
                      onChange={(e) => setMinRentalDays(e.target.value)}
                      className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-[#0F2336]"
                    />
                  </div>

                  <div>
                    <label className="block text-xs font-semibold text-[#0F2336]">
                      Đơn tối thiểu (VND)
                    </label>
                    <input
                      type="number"
                      step={10000}
                      min={0}
                      required
                      value={minOrderValueVnd}
                      onChange={(e) => setMinOrderValueVnd(e.target.value)}
                      className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-[#0F2336]"
                    />
                  </div>

                  <div>
                    <label className="block text-xs font-semibold text-[#0F2336]">
                      Trần ngân sách (VND)
                    </label>
                    <input
                      type="number"
                      step={100000}
                      min={10000}
                      required
                      value={budgetCapVnd}
                      onChange={(e) => setBudgetCapVnd(e.target.value)}
                      className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-[#0F2336]"
                    />
                  </div>

                  <div>
                    <label className="block text-xs font-semibold text-[#0F2336]">
                      Lượt dùng tối đa
                    </label>
                    <input
                      type="number"
                      step={1}
                      min={1}
                      required
                      value={maxRedemptions}
                      onChange={(e) => setMaxRedemptions(e.target.value)}
                      className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-[#0F2336]"
                    />
                  </div>
                </div>

                <div className="grid gap-3 sm:grid-cols-2">
                  <div>
                    <span className="block text-xs font-semibold text-[#0F2336]">
                      Thành phố áp dụng (chọn ít nhất 1)
                    </span>
                    <div className="mt-1.5 flex flex-wrap gap-1.5">
                      {ALL_CITIES.map((city) => {
                        const selected = applicableCities.includes(city.code);
                        return (
                          <button
                            key={city.code}
                            type="button"
                            onClick={() => toggleCitySelection(city.code)}
                            className={`rounded-lg border px-2.5 py-1.5 font-mono text-[11px] font-bold transition ${
                              selected
                                ? 'border-[#00A9C6] bg-[#00A9C6] text-white'
                                : 'border-[#E2E8F0] bg-[#F8FAFC] text-slate-600 hover:bg-slate-100'
                            }`}
                          >
                            {city.code}
                          </button>
                        );
                      })}
                    </div>
                  </div>

                  <div>
                    <label className="block text-xs font-semibold text-[#0F2336]">
                      Hiệu lực đến ngày
                    </label>
                    <input
                      type="date"
                      required
                      value={validUntil}
                      onChange={(e) => setValidUntil(e.target.value)}
                      className="mt-1.5 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-[#0F2336]"
                    />
                  </div>
                </div>

                {createError && (
                  <div className="rounded-xl border border-red-200 bg-red-50 px-3.5 py-2.5 text-xs font-medium text-red-800">
                    {createError}
                  </div>
                )}

                <div className="flex items-center justify-end gap-2 border-t border-[#E2E8F0] pt-4">
                  <button
                    type="button"
                    onClick={() => setCreateOpen(false)}
                    className="rounded-lg border border-slate-300 px-4 py-2 text-xs font-semibold text-slate-700 hover:bg-[#F8FAFC]"
                  >
                    Hủy
                  </button>
                  <button
                    type="submit"
                    disabled={creating}
                    className="inline-flex items-center gap-1.5 rounded-lg bg-[#00A9C6] px-4 py-2 text-xs font-bold text-white shadow-sm transition hover:bg-[#008BA3] disabled:opacity-60"
                  >
                    <Plus className="h-3.5 w-3.5" />
                    <span>{creating ? 'Đang phát hành...' : 'Phát hành mã ưu đãi'}</span>
                  </button>
                </div>
              </form>
            </div>
          </div>
        )}
      </div>
    </RbacGuard>
  );
}
