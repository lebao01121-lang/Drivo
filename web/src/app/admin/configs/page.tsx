'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import {
  AlertTriangle,
  CheckCircle2,
  KeyRound,
  Lock,
  RotateCcw,
  Save,
  SlidersHorizontal,
  ToggleLeft,
  ToggleRight,
} from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import { fetchFeatureFlags, saveFeatureFlags } from '@/lib/api-client';
import { formatPercent, formatVietnamDateTime, formatVnd } from '@/lib/format';
import { OFFLINE_PREVIEW_FEATURE_FLAGS } from '@/lib/offline-preview';
import type {
  DataSourceMode,
  FeatureFlagItem,
  FeatureFlagsPayload,
  FeatureWave,
  OpenApiConfigCategory,
  SystemConfigItem,
} from '@/lib/types';

const WAVE_META: Record<
  FeatureWave,
  { title: string; badgeClass: string; note: string }
> = {
  V20_PRECONDITION: {
    title: 'Phase 3 V2.0 — Precondition Feature Flags (flag_v20_*)',
    badgeClass: 'bg-[#0F2336] text-white',
    note: 'Cờ mở theo điều kiện tiên quyết: Tier-2 IoT Certified, Dual-GPS SOC, Biển vàng NĐ 158, B2B VAT-Ready, Passport ICAO 9303 và ML v2 (>= 10.000 chuyến gán nhãn).',
  },
  WAVE_1: {
    title: 'Nhịp 1 V1.5 — Vận hành cốt lõi & Bảo đảm thẻ',
    badgeClass: 'border border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]',
    note: 'Pre-auth 3DS2 Hosted, Mini-SaaS Đội xe, Tự động hóa Dispute/Micro-Claim & Anti-Fraud Engine.',
  },
  WAVE_2_GATE1: {
    title: 'Nhịp 2 V1.5 — Mở sau khi đạt Gate 1 (CM1/CM2 & Vận hành ổn định)',
    badgeClass: 'border border-[#00A9C6]/30 bg-[#E0F4F8] text-[#008BA3]',
    note: 'Mở rộng Hà Nội (HAN), nhân rộng Kho ưu đãi/Referral có chống gian lận & Checkout Web.',
  },
  WAVE_3_TRUST: {
    title: 'Nhịp 3 V1.5 — Trust Score SHADOW_MODE vs LIVE_MODE (>= 90 ngày dữ liệu)',
    badgeClass: 'bg-[#0F2336]/10 text-[#0F2336]',
    note: 'Chỉ bật LIVE_MODE sau khi có tối thiểu 90 ngày dữ liệu vận hành thực tế & rà soát Luật 91/2025.',
  },
  CIRCUIT_BREAKER: {
    title: 'Kill-Switch & Fine Support Circuit Breaker (Cảnh báo 70% · Tự đóng 80%)',
    badgeClass: 'bg-red-100 text-red-900',
    note: 'Gói hỗ trợ phạt nguội thí điểm tự ngắt khi tỷ lệ tổn thất đạt hoặc vượt 80%.',
  },
  MVP: {
    title: 'Nền tảng MVP cốt lõi (TP.HCM)',
    badgeClass: 'bg-slate-200 text-slate-800',
    note: 'Cờ vận hành gốc từ giai đoạn MVP TP.HCM.',
  },
};

const WAVE_ORDER: FeatureWave[] = [
  'V20_PRECONDITION',
  'WAVE_1',
  'WAVE_2_GATE1',
  'WAVE_3_TRUST',
  'CIRCUIT_BREAKER',
  'MVP',
];

const CATEGORY_LABELS: Record<OpenApiConfigCategory, string> = {
  TAX: 'Thuế khấu trừ NĐ 117/2025 (GTGT + TNCN)',
  PRICING: 'Hoa hồng sàn 2 đầu (c_o / c_r)',
  RESERVE: 'Rolling Reserve & Trần dự phòng (BR-05)',
  FINES: 'Cọc giữ lại bảo đảm Phạt nguội (BR-08)',
  CANCELLATION: 'Ma trận Chính sách Hủy chuyến (BR-02)',
  SURCHARGE: 'Trần Phụ phí phát sinh & Loss of Use (BR-03 / BR-04)',
  EV: 'Tham số Xe điện EV & ΔSoC (BR-13)',
  TTL: 'Thời hạn hiệu lực (TTL) & Khóa an toàn',
  ELIGIBILITY: 'Điều kiện GPLX, Non-NFC & Sức khỏe Lịch (BR-01 / BR-12)',
};

function formatPreviewValue(item: SystemConfigItem, num: number): string {
  if (!Number.isFinite(num)) return 'Giá trị không hợp lệ';
  if (item.unit.includes('tỷ lệ')) {
    return formatPercent(num, 1);
  }
  if (item.unit.startsWith('VND')) {
    return `${formatVnd(num)}${item.unit.includes('/') ? ` (${item.unit})` : ''}`;
  }
  return `${num} ${item.unit}`;
}

export default function AdminConfigsPage() {
  const {
    role,
    roleDef,
    configs,
    configSource,
    configLoading,
    refreshConfigs,
    updateConfigValue,
  } = useAdminContext();

  const [draftValues, setDraftValues] = useState<Record<string, string>>({});
  const [savingKey, setSavingKey] = useState<string | null>(null);
  const [featurePayload, setFeaturePayload] = useState<FeatureFlagsPayload>(
    OFFLINE_PREVIEW_FEATURE_FLAGS,
  );
  const [flagsSource, setFlagsSource] = useState<DataSourceMode>('offline_preview');
  const [savingFlags, setSavingFlags] = useState(false);
  const [statusMessage, setStatusMessage] = useState<{
    type: 'success' | 'error';
    text: string;
  } | null>(null);

  const loadFlags = useCallback(async () => {
    const res = await fetchFeatureFlags(role);
    setFeaturePayload(res.data);
    setFlagsSource(res.source);
  }, [role]);

  useEffect(() => {
    void loadFlags();
  }, [loadFlags]);

  const grouped = useMemo(() => {
    const map = new Map<OpenApiConfigCategory, SystemConfigItem[]>();
    for (const item of configs) {
      const list = map.get(item.category) ?? [];
      list.push(item);
      map.set(item.category, list);
    }
    return Array.from(map.entries());
  }, [configs]);

  const dirtyKeys = useMemo(() => {
    return configs
      .filter((item) => {
        const draft = draftValues[item.key];
        if (draft === undefined) return false;
        const parsed = Number(draft);
        return Number.isFinite(parsed) && parsed !== item.value;
      })
      .map((item) => item.key);
  }, [configs, draftValues]);

  async function handleSaveSingle(item: SystemConfigItem) {
    if (!roleDef.canEditConfigs) return;
    const raw = draftValues[item.key];
    const parsed = raw !== undefined ? Number(raw) : item.value;

    if (!Number.isFinite(parsed)) {
      setStatusMessage({
        type: 'error',
        text: `Tham số ${item.key} phải là giá trị số hợp lệ.`,
      });
      return;
    }

    if (item.valueType === 'INTEGER' && !Number.isInteger(parsed)) {
      setStatusMessage({
        type: 'error',
        text: `Tham số ${item.key} yêu cầu số nguyên (VND hoặc số ngày/phút/giờ).`,
      });
      return;
    }

    if (parsed < item.min || parsed > item.max) {
      setStatusMessage({
        type: 'error',
        text: `Tham số ${item.key} phải nằm trong khoảng [${item.min}, ${item.max}].`,
      });
      return;
    }

    setSavingKey(item.key);
    const res = await updateConfigValue(item.key, parsed, item.description);
    setSavingKey(null);

    if (res.ok) {
      setDraftValues((prev) => {
        const next = { ...prev };
        delete next[item.key];
        return next;
      });
      setStatusMessage({ type: 'success', text: res.message });
    } else {
      setStatusMessage({ type: 'error', text: res.message });
    }
  }

  async function handleSaveFlagsAndSpki() {
    if (!roleDef.canEditConfigs) return;
    const primary = featurePayload.spkiPins.primaryPinSha256.trim();
    const backup = featurePayload.spkiPins.backupPinSha256.trim();
    if (!primary.startsWith('sha256/') || !backup.startsWith('sha256/')) {
      setStatusMessage({
        type: 'error',
        text: 'Mã SPKI Pin bắt buộc bắt đầu bằng tiền tố sha256/ (định dạng Base64 SHA-256).',
      });
      return;
    }

    setSavingFlags(true);
    const res = await saveFeatureFlags(role, {
      ...featurePayload,
      spkiPins: {
        ...featurePayload.spkiPins,
        primaryPinSha256: primary,
        backupPinSha256: backup,
        updatedAt: new Date().toISOString(),
      },
    });
    setFlagsSource(res.source);
    setSavingFlags(false);
    setStatusMessage({
      type: 'success',
      text:
        res.source === 'live'
          ? 'Đã lưu Feature Flags & cấu hình xoay vòng SPKI Pin lên Backend (/v1/admin/feature-flags).'
          : 'Đã cập nhật Feature Flags & SPKI Pin trên phiên xem trước cục bộ (Offline Preview).',
    });
  }

  return (
    <RbacGuard section="configs">
      <div className="space-y-6">
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <h1 className="text-2xl font-bold tracking-tight text-[#0F2336]">
              Tham số Động (<code>system_configs</code>), Feature Flags &amp; SPKI Pin Rotation
            </h1>
            <p className="mt-1 text-sm text-slate-600">
              Nguồn cấu hình tập trung cho thuế NĐ 117/2025, hoa hồng, Rolling Reserve, Loss of Use,
              BR-02/BR-03, EV ΔSoC, cờ tính năng MVP và xoay vòng chứng chỉ TLS SPKI cho ứng dụng
              di động.
            </p>
          </div>

          <div className="flex items-center gap-2">
            {dirtyKeys.length > 0 && (
              <button
                type="button"
                onClick={() => setDraftValues({})}
                className="inline-flex items-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3 py-2 text-xs font-semibold text-slate-700 hover:bg-slate-50"
              >
                <RotateCcw className="h-3.5 w-3.5" />
                <span>Hoàn tác ({dirtyKeys.length})</span>
              </button>
            )}
          </div>
        </div>

        <DataSourceBanner
          source={configSource}
          endpointLabel="/admin/system-configs"
          loading={configLoading}
          onRefresh={() => {
            void refreshConfigs();
            void loadFlags();
          }}
        />

        {!roleDef.canEditConfigs && (
          <div className="flex items-center gap-2.5 rounded-xl border border-amber-200 bg-amber-50 px-4 py-3 text-xs font-medium text-amber-950">
            <Lock className="h-4 w-4 shrink-0 text-amber-700" />
            <span>
              Vai trò <strong>{roleDef.role}</strong> chỉ có quyền xem. Chuyển sang{' '}
              <strong>SUPER_ADMIN</strong> để chỉnh sửa <code>system_configs</code>, Feature Flags
              và SPKI Pin Rotation.
            </span>
          </div>
        )}

        {statusMessage && (
          <div
            className={`flex items-center gap-2 rounded-xl border px-4 py-3 text-xs font-semibold ${
              statusMessage.type === 'success'
                ? 'border-emerald-200 bg-emerald-50 text-emerald-900'
                : 'border-red-200 bg-red-50 text-red-900'
            }`}
          >
            <CheckCircle2 className="h-4 w-4 shrink-0" />
            <span>{statusMessage.text}</span>
          </div>
        )}

        {/* 3-Wave V1.5 Feature Flags, Kill-Switches & SPKI Pin Rotation Panel */}
        <section className="overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm">
          <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 bg-slate-50 px-5 py-3.5">
            <div className="flex items-center gap-2">
              <KeyRound className="h-4 w-4 text-drivo-emerald" />
              <h2 className="text-sm font-bold text-slate-900">
                Điều khiển Cờ Tính năng V2.0 Preconditions, 3 Nhịp V1.5, Kill-Switch &amp; Xoay vòng SPKI Pin
              </h2>
            </div>
            <span className="rounded-full bg-white px-2.5 py-0.5 font-mono text-[11px] text-slate-500 ring-1 ring-slate-200">
              GET /v1/feature-flags · PUT /v1/admin/feature-flags (
              {flagsSource === 'live' ? 'Live' : 'Offline Preview'})
            </span>
          </div>

          {/* Live Status Strip: Trust Score Mode & Fine Support Circuit Breaker */}
          <div className="grid gap-3 border-b border-[#E2E8F0] bg-[#F8FAFC] px-5 py-3.5 md:grid-cols-2">
            <div className="flex items-center justify-between rounded-xl border border-[#00A9C6]/30 bg-[#E0F4F8]/60 px-4 py-2.5 text-xs">
              <div>
                <div className="font-bold text-[#0F2336]">Chế độ Trust Score (Nhịp 3)</div>
                <div className="text-[11px] text-[#008BA3]">
                  Mặc định SHADOW_MODE cho đến khi đủ tối thiểu 90 ngày dữ liệu vận hành
                </div>
              </div>
              <span
                className={`rounded-full px-2.5 py-1 font-mono text-[11px] font-bold ${
                  featurePayload.trustScoreMode === 'LIVE_MODE'
                    ? 'bg-[#059669] text-white'
                    : 'bg-[#0F2336] text-white'
                }`}
              >
                {featurePayload.trustScoreMode}
              </span>
            </div>

            <div
              className={`flex items-center justify-between rounded-xl border px-4 py-2.5 text-xs ${
                featurePayload.fineSupportLossRatio >= 0.8
                  ? 'border-red-300 bg-red-50 text-red-950'
                  : featurePayload.fineSupportLossRatio >= 0.7
                    ? 'border-amber-300 bg-amber-50 text-amber-950'
                    : 'border-emerald-200 bg-emerald-50 text-emerald-950'
              }`}
            >
              <div>
                <div className="flex items-center gap-1.5 font-bold">
                  <AlertTriangle className="h-3.5 w-3.5" />
                  <span>Fine Support Circuit Breaker</span>
                </div>
                <div className="text-[11px] opacity-85">
                  Tỷ lệ tổn thất hiện tại:{' '}
                  <strong>{formatPercent(featurePayload.fineSupportLossRatio, 1)}</strong> (Cảnh
                  báo ≥70% · Tự ngắt ≥80%)
                </div>
              </div>
              <span
                className={`rounded-full px-2.5 py-1 font-mono text-[11px] font-bold ${
                  featurePayload.fineSupportLossRatio >= 0.8
                    ? 'bg-red-600 text-white'
                    : featurePayload.fineSupportLossRatio >= 0.7
                      ? 'bg-amber-500 text-white'
                      : 'bg-emerald-600 text-white'
                }`}
              >
                {featurePayload.fineSupportLossRatio >= 0.8
                  ? 'AUTO_TRIPPED'
                  : featurePayload.fineSupportLossRatio >= 0.7
                    ? 'WARN_70%'
                    : 'HEALTHY'}
              </span>
            </div>
          </div>

          <div className="grid gap-6 p-5 lg:grid-cols-12">
            {/* 3-Wave Grouped Flags */}
            <div className="space-y-4 lg:col-span-7">
              {WAVE_ORDER.map((wave) => {
                const waveFlags: FeatureFlagItem[] = featurePayload.flags.filter(
                  (f) => f.wave === wave,
                );
                if (waveFlags.length === 0) return null;
                const meta = WAVE_META[wave];
                return (
                  <div
                    key={wave}
                    className="rounded-xl border border-slate-200 bg-slate-50/40 p-3.5"
                  >
                    <div className="mb-2.5 flex flex-wrap items-center justify-between gap-2">
                      <span
                        className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold ${meta.badgeClass}`}
                      >
                        {meta.title}
                      </span>
                    </div>
                    <p className="mb-3 text-[11px] text-slate-600">{meta.note}</p>
                    <div className="space-y-2.5">
                      {waveFlags.map((flag) => (
                        <div
                          key={flag.key}
                          className="flex items-start justify-between gap-3 rounded-xl border border-slate-200 bg-white p-3"
                        >
                          <div>
                            <div className="flex flex-wrap items-center gap-2">
                              <span className="text-xs font-bold text-slate-900">{flag.label}</span>
                              {flag.gateNote && (
                                <span className="rounded bg-amber-100 px-1.5 py-0.5 text-[10px] font-semibold text-amber-900">
                                  {flag.gateNote}
                                </span>
                              )}
                            </div>
                            <code className="text-[11px] font-mono text-slate-500">{flag.key}</code>
                            <p className="mt-1 text-[11px] text-slate-600">{flag.description}</p>
                          </div>
                          <button
                            type="button"
                            disabled={!roleDef.canEditConfigs}
                            onClick={() =>
                              setFeaturePayload((prev) => {
                                const nextFlags = prev.flags.map((f) =>
                                  f.key === flag.key ? { ...f, enabled: !f.enabled } : f,
                                );
                                const nextTrustLive = nextFlags.find(
                                  (f) => f.key === 'flag_v15_trust_score_live',
                                )?.enabled;
                                return {
                                  ...prev,
                                  flags: nextFlags,
                                  trustScoreMode: nextTrustLive ? 'LIVE_MODE' : 'SHADOW_MODE',
                                };
                              })
                            }
                            className="shrink-0 disabled:opacity-50"
                            aria-label={`Chuyển trạng thái ${flag.key}`}
                          >
                            {flag.enabled ? (
                              <ToggleRight className="h-7 w-7 text-[#10B981]" />
                            ) : (
                              <ToggleLeft className="h-7 w-7 text-slate-400" />
                            )}
                          </button>
                        </div>
                      ))}
                    </div>
                  </div>
                );
              })}
            </div>

            {/* SPKI Pins */}
            <div className="space-y-3 lg:col-span-5">
              <h3 className="text-xs font-bold uppercase tracking-wider text-slate-500">
                SPKI TLS Pin Rotation (Chứng chỉ chính &amp; dự phòng cho app Flutter)
              </h3>
              <div className="space-y-3 rounded-xl border border-slate-200 bg-slate-50/70 p-4 text-xs">
                <div>
                  <label className="block font-semibold text-slate-700">
                    Primary SPKI Pin (SHA-256)
                  </label>
                  <input
                    type="text"
                    disabled={!roleDef.canEditConfigs}
                    value={featurePayload.spkiPins.primaryPinSha256}
                    onChange={(e) =>
                      setFeaturePayload((prev) => ({
                        ...prev,
                        spkiPins: { ...prev.spkiPins, primaryPinSha256: e.target.value },
                      }))
                    }
                    className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900 disabled:bg-slate-100"
                  />
                </div>

                <div>
                  <label className="block font-semibold text-slate-700">
                    Backup SPKI Pin (SHA-256 — Dự phòng xoay vòng)
                  </label>
                  <input
                    type="text"
                    disabled={!roleDef.canEditConfigs}
                    value={featurePayload.spkiPins.backupPinSha256}
                    onChange={(e) =>
                      setFeaturePayload((prev) => ({
                        ...prev,
                        spkiPins: { ...prev.spkiPins, backupPinSha256: e.target.value },
                      }))
                    }
                    className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900 disabled:bg-slate-100"
                  />
                </div>

                <div>
                  <label className="block font-semibold text-slate-700">
                    Mốc thời gian xoay vòng dự kiến (ISO 8601)
                  </label>
                  <input
                    type="text"
                    disabled={!roleDef.canEditConfigs}
                    value={featurePayload.spkiPins.rotationEffectiveAt}
                    onChange={(e) =>
                      setFeaturePayload((prev) => ({
                        ...prev,
                        spkiPins: { ...prev.spkiPins, rotationEffectiveAt: e.target.value },
                      }))
                    }
                    className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900 disabled:bg-slate-100"
                  />
                </div>

                <div className="flex items-center justify-between pt-2">
                  <span className="text-[11px] text-slate-500">
                    Chỉ lưu mã băm công khai SPKI, không lưu khóa bí mật.
                  </span>
                  <button
                    type="button"
                    disabled={!roleDef.canEditConfigs || savingFlags}
                    onClick={() => void handleSaveFlagsAndSpki()}
                    className="inline-flex items-center gap-1.5 rounded-lg bg-[#059669] px-4 py-2 text-xs font-semibold text-white shadow-sm transition hover:bg-[#047857] disabled:cursor-not-allowed disabled:opacity-50"
                  >
                    <Save className="h-3.5 w-3.5" />
                    <span>{savingFlags ? 'Đang lưu...' : 'Lưu Flags & SPKI'}</span>
                  </button>
                </div>
              </div>
            </div>
          </div>
        </section>

        {/* System Configs Sections */}
        <div className="space-y-5">
          {grouped.map(([category, items]) => (
            <section
              key={category}
              className="overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm"
            >
              <div className="flex items-center gap-2 border-b border-[#E2E8F0] bg-[#F8FAFC] px-5 py-3.5">
                <SlidersHorizontal className="h-4 w-4 text-[#008BA3]" />
                <h2 className="text-sm font-bold text-[#0F2336]">
                  {CATEGORY_LABELS[category] ?? category}
                </h2>
                <span className="ml-auto rounded-full bg-white px-2 py-0.5 font-mono text-[11px] text-slate-500 ring-1 ring-[#E2E8F0]">
                  {items.length} tham số
                </span>
              </div>

              <div className="divide-y divide-slate-100">
                {items.map((item) => {
                  const inputStr = draftValues[item.key] ?? String(item.value);
                  const parsed = Number(inputStr);
                  const isDirty =
                    draftValues[item.key] !== undefined &&
                    Number.isFinite(parsed) &&
                    parsed !== item.value;
                  const outOfRange =
                    !Number.isFinite(parsed) ||
                    parsed < item.min ||
                    parsed > item.max ||
                    (item.valueType === 'INTEGER' && !Number.isInteger(parsed));

                  return (
                    <div
                      key={item.key}
                      className={`grid gap-4 px-5 py-4 lg:grid-cols-12 lg:items-center ${
                        isDirty ? 'bg-[#E0F4F8]/40' : ''
                      }`}
                    >
                      <div className="lg:col-span-6">
                        <div className="flex flex-wrap items-center gap-2">
                          <span className="text-sm font-bold text-[#0F2336]">{item.label}</span>
                          <code className="rounded bg-[#F8FAFC] px-1.5 py-0.5 font-mono text-[11px] text-slate-700 ring-1 ring-[#E2E8F0]">
                            {item.key}
                          </code>
                          {isDirty && (
                            <span className="rounded bg-[#E0F4F8] px-1.5 py-0.5 text-[10px] font-bold text-[#008BA3]">
                              Chưa lưu
                            </span>
                          )}
                        </div>
                        <p className="mt-1 text-xs text-slate-600">{item.description}</p>
                        <div className="mt-1 text-[11px] text-slate-400">
                          Biên độ hợp lệ: [{item.min} .. {item.max}] · Cập nhật:{' '}
                          {formatVietnamDateTime(item.updatedAt)}
                        </div>
                      </div>

                      <div className="lg:col-span-4">
                        <div className="flex items-center gap-2">
                          <input
                            type="number"
                            value={inputStr}
                            min={item.min}
                            max={item.max}
                            step={item.step}
                            disabled={!roleDef.canEditConfigs}
                            onChange={(e) =>
                              setDraftValues((prev) => ({
                                ...prev,
                                [item.key]: e.target.value,
                              }))
                            }
                            aria-label={item.label}
                            className={`w-full rounded-lg border px-3 py-2 font-mono text-sm font-semibold focus:outline-none focus:ring-2 disabled:bg-slate-100 disabled:text-slate-500 ${
                              outOfRange
                                ? 'border-red-400 bg-red-50 text-red-900 focus:ring-red-200'
                                : 'border-slate-300 bg-white text-[#0F2336] focus:border-[#00A9C6] focus:ring-[#00A9C6]/20'
                            }`}
                          />
                          <span className="shrink-0 font-mono text-xs text-slate-500">
                            {item.unit}
                          </span>
                        </div>
                        <div
                          className={`mt-1 text-[11px] ${
                            outOfRange ? 'font-semibold text-red-700' : 'text-slate-500'
                          }`}
                        >
                          {outOfRange
                            ? `Giá trị ngoài ngưỡng [${item.min}, ${item.max}] hoặc sai kiểu ${item.valueType}`
                            : `Hiển thị: ${formatPreviewValue(item, parsed)}`}
                        </div>
                      </div>

                      <div className="flex justify-end lg:col-span-2">
                        <button
                          type="button"
                          disabled={
                            !roleDef.canEditConfigs ||
                            !isDirty ||
                            outOfRange ||
                            savingKey === item.key
                          }
                          onClick={() => void handleSaveSingle(item)}
                          className="inline-flex items-center gap-1.5 rounded-lg bg-[#00A9C6] px-3.5 py-2 text-xs font-semibold text-white shadow-sm transition hover:bg-[#008BA3] disabled:cursor-not-allowed disabled:bg-slate-200 disabled:text-slate-500"
                        >
                          <Save className="h-3.5 w-3.5" />
                          <span>{savingKey === item.key ? 'Đang lưu...' : 'Lưu'}</span>
                        </button>
                      </div>
                    </div>
                  );
                })}
              </div>
            </section>
          ))}
        </div>
      </div>
    </RbacGuard>
  );
}
