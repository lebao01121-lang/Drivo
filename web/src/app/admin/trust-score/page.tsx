'use client';

import { useCallback, useEffect, useState } from 'react';
import { CheckCircle2, Lock, Scale, ShieldCheck, XCircle } from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { JitPiiField } from '@/components/admin/JitPiiField';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import {
  decideTrustScoreAppeal,
  fetchTrustScoreGovernance,
  updateTrustScoreMode,
} from '@/lib/api-client';
import { formatPercent, formatVietnamDateTime, formatVnd } from '@/lib/format';
import { OFFLINE_PREVIEW_TRUST_SCORE_GOVERNANCE } from '@/lib/offline-preview';
import type { DataSourceMode, TrustScoreGovernancePayload } from '@/lib/types';

export default function AdminTrustScorePage() {
  const { role, roleDef } = useAdminContext();
  const [gov, setGov] = useState<TrustScoreGovernancePayload>(
    OFFLINE_PREVIEW_TRUST_SCORE_GOVERNANCE,
  );
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState<boolean>(true);
  const [appealNotes, setAppealNotes] = useState<Record<string, string>>({});
  const [statusNotice, setStatusNotice] = useState<{
    type: 'success' | 'error';
    text: string;
  } | null>(null);

  const loadGovernance = useCallback(async () => {
    setLoading(true);
    const res = await fetchTrustScoreGovernance(role);
    setGov(res.data);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadGovernance();
  }, [loadGovernance]);

  const readyForLive = gov.operatingDaysCompleted >= gov.minOperatingDaysForLive;

  async function handleSwitchMode(targetMode: 'SHADOW_MODE' | 'LIVE_MODE') {
    if (!roleDef.canEditConfigs) {
      setStatusNotice({
        type: 'error',
        text: 'Chỉ vai trò SUPER_ADMIN mới được phép chuyển đổi chế độ SHADOW_MODE / LIVE_MODE.',
      });
      return;
    }
    if (targetMode === 'LIVE_MODE' && !readyForLive) {
      setStatusNotice({
        type: 'error',
        text: `Chưa đạt điều kiện Gate Nhịp 3: hệ thống mới hoàn tất ${gov.operatingDaysCompleted}/${gov.minOperatingDaysForLive} ngày dữ liệu vận hành. Bắt buộc duy trì SHADOW_MODE.`,
      });
      return;
    }
    const res = await updateTrustScoreMode(role, targetMode, gov.operatingDaysCompleted);
    setGov((prev) => ({ ...prev, mode: res.data.mode }));
    setStatusNotice({
      type: 'success',
      text: `Đã cập nhật chế độ Trust Score sang ${res.data.mode} (${res.source === 'live' ? 'Live API' : 'Offline Preview'}).`,
    });
  }

  async function handleDecideAppeal(appealId: string, decision: 'UPHELD' | 'ADJUSTED') {
    const note =
      appealNotes[appealId]?.trim() ||
      (decision === 'ADJUSTED'
        ? 'Đã rà soát hồ sơ tranh chấp có biên bản xác nhận — chấp thuận khôi phục điểm.'
        : 'Đã rà soát nhật ký chuyến đi — giữ nguyên xếp hạng hiện hành.');
    const res = await decideTrustScoreAppeal(role, appealId, decision, note);
    setGov((prev) => ({
      ...prev,
      appeals: prev.appeals.map((a) =>
        a.appealId === appealId ? { ...a, status: res.data.status } : a,
      ),
    }));
    setStatusNotice({
      type: 'success',
      text: `Đã lưu kết quả rà soát con người (Luật 91/2025) cho hồ sơ ${appealId}: ${decision}.`,
    });
  }

  return (
    <RbacGuard section="trust_score">
      <div className="space-y-6">
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <span className="inline-flex items-center gap-1.5 rounded-full border border-[#00A9C6]/30 bg-[#E0F4F8] px-3 py-1 text-xs font-semibold text-[#008BA3]">
              <Scale className="h-3.5 w-3.5" />
              <span>Quản trị Trust Score • Luật 91/2025/QH15 (PDP)</span>
            </span>
            <h1 className="mt-2 text-2xl font-bold tracking-tight text-[#0F2336]">
              SHADOW_MODE vs LIVE_MODE &amp; Kháng nghị Rà soát Con người
            </h1>
            <p className="mt-1 text-sm text-slate-600">
              Kiểm soát điều kiện đủ tối thiểu 90 ngày dữ liệu nội sàn trước khi bật miễn/giảm cọc
              tự động, đồng thời đảm bảo quyền yêu cầu con người xem xét lại theo Luật Bảo vệ dữ liệu
              cá nhân.
            </p>
          </div>

          <span
            className={`inline-flex items-center gap-2 rounded-xl px-4 py-2 font-mono text-xs font-extrabold ${
              gov.mode === 'LIVE_MODE'
                ? 'bg-[#059669] text-white'
                : 'bg-[#0F2336] text-white'
            }`}
          >
            <ShieldCheck className="h-4 w-4" />
            <span>{gov.mode}</span>
          </span>
        </div>

        <DataSourceBanner
          source={source}
          endpointLabel="/admin/trust-score/governance"
          loading={loading}
          onRefresh={() => void loadGovernance()}
        />

        {statusNotice && (
          <div
            className={`rounded-xl border px-4 py-3 text-xs font-semibold ${
              statusNotice.type === 'success'
                ? 'border-emerald-200 bg-emerald-50 text-emerald-900'
                : 'border-red-200 bg-red-50 text-red-900'
            }`}
          >
            {statusNotice.text}
          </div>
        )}

        {/* Readiness & Lawful Data Boundary Panel */}
        <section className="grid gap-5 lg:grid-cols-12">
          <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm lg:col-span-7">
            <h2 className="text-sm font-bold text-slate-900">
              Kiểm soát chuyển đổi SHADOW_MODE → LIVE_MODE (Nhịp 3)
            </h2>
            <div className="mt-4">
              <div className="flex items-center justify-between text-xs font-semibold">
                <span className="text-slate-600">Tiến độ tích lũy dữ liệu vận hành thực tế</span>
                <span className="font-mono text-slate-900">
                  {gov.operatingDaysCompleted} / {gov.minOperatingDaysForLive} ngày
                </span>
              </div>
              <div className="mt-2 h-2.5 w-full overflow-hidden rounded-full bg-slate-100">
                <div
                  style={{
                    width: `${Math.min(100, Math.round((gov.operatingDaysCompleted / gov.minOperatingDaysForLive) * 100))}%`,
                  }}
                  className={`h-full ${readyForLive ? 'bg-[#10B981]' : 'bg-[#00A9C6]'}`}
                />
              </div>
              <p className="mt-2 text-xs text-slate-600">
                {readyForLive
                  ? 'Đã đạt ngưỡng >= 90 ngày dữ liệu vận hành. SUPER_ADMIN có thể cân nhắc chuyển sang LIVE_MODE.'
                  : `Còn thiếu ${gov.minOperatingDaysForLive - gov.operatingDaysCompleted} ngày vận hành. Hệ thống tự động khóa chế độ LIVE_MODE để tránh phân hạng sai lệch.`}
              </p>
            </div>

            <div className="mt-4 flex flex-wrap gap-2">
              <button
                type="button"
                disabled={gov.mode === 'SHADOW_MODE'}
                onClick={() => void handleSwitchMode('SHADOW_MODE')}
                className="rounded-lg border border-[#00A9C6]/40 bg-[#E0F4F8] px-3.5 py-2 text-xs font-bold text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white disabled:opacity-50"
              >
                Duy trì SHADOW_MODE (Quan sát không tác động cọc)
              </button>
              <button
                type="button"
                onClick={() => void handleSwitchMode('LIVE_MODE')}
                className={`inline-flex items-center gap-1.5 rounded-lg px-3.5 py-2 text-xs font-bold text-white transition ${
                  readyForLive
                    ? 'bg-[#059669] hover:bg-[#047857]'
                    : 'bg-slate-400 hover:bg-slate-500'
                }`}
              >
                {!readyForLive && <Lock className="h-3.5 w-3.5" />}
                <span>Kích hoạt LIVE_MODE</span>
              </button>
            </div>
          </div>

          <div className="rounded-2xl border border-[#00A9C6]/30 bg-[#E0F4F8]/60 p-5 text-xs text-[#0F2336] shadow-sm lg:col-span-5">
            <h2 className="text-sm font-bold text-[#0F2336]">
              Nguyên tắc Dữ liệu Hợp pháp &amp; 4 Điều kiện Miễn cọc
            </h2>
            <ul className="mt-2.5 space-y-2 leading-relaxed">
              <li>
                • <strong>Chỉ dùng tín hiệu nội sàn hợp pháp:</strong> Số chuyến hoàn thành, tỷ lệ
                trả xe đúng giờ, lịch sử không tranh chấp/phạt nguội, eKYC NFC đã duyệt.
              </li>
              <li>
                • <strong>Nghiêm cấm hoàn toàn nguồn ngoài trái phép:</strong> Không truy vấn dữ
                liệu BHXH, CIC hay tự động bơm điểm 5 sao ảo.
              </li>
              <li>
                • <strong>Miễn cọc Hạng S bắt buộc đủ 4 điều kiện đồng thời:</strong> (1){' '}
                <code>LIVE_MODE</code> bật, (2) Khách đạt Hạng S, (3) Xe có thiết bị GPS hoạt động,
                (4) Chủ xe bật tùy chọn <code>zeroDepositOptIn</code>.
              </li>
            </ul>
          </div>
        </section>

        {/* Tier Distribution */}
        <section className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          {gov.tierDistribution.map((item) => (
            <div
              key={item.tier}
              className="rounded-2xl border border-slate-200 bg-white p-4 shadow-sm"
            >
              <div className="flex items-center justify-between">
                <span className="rounded-lg bg-[#0F2336] px-2.5 py-1 font-mono text-xs font-extrabold text-white">
                  Hạng {item.tier}
                </span>
                <span className="font-mono text-sm font-bold text-slate-900">
                  {item.userCount.toLocaleString('vi-VN')} khách
                </span>
              </div>
              <div className="mt-3 text-xs font-semibold text-slate-800">
                {item.depositMultiplierLabel}
              </div>
              <div className="mt-1 text-[11px] text-slate-500">
                Trần giá trị xe: {formatVnd(item.maxVehicleValueCapVnd)}
              </div>
            </div>
          ))}
        </section>

        {/* Law 91/2025 Human Review Appeals Queue */}
        <section className="overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm">
          <div className="border-b border-slate-200 bg-slate-50 px-5 py-3.5">
            <h2 className="text-sm font-bold text-slate-900">
              Hàng đợi Kháng nghị Rà soát Con người (Luật 91/2025 — Xử lý quyết định tự động)
            </h2>
          </div>

          <div className="divide-y divide-slate-100">
            {gov.appeals.map((appeal) => (
              <div key={appeal.appealId} className="space-y-3 p-5">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div className="flex flex-wrap items-center gap-2 text-xs">
                    <span className="font-mono font-bold text-slate-900">{appeal.appealId}</span>
                    <span className="font-semibold text-slate-800">{appeal.maskedName}</span>
                    <JitPiiField
                      maskedValue={appeal.maskedPhone}
                      entityType="USER"
                      entityId={appeal.userId}
                      fieldName="PHONE_NUMBER"
                      rbacScope="trust_score"
                      compact
                    />
                    <span className="rounded bg-slate-100 px-2 py-0.5 font-mono font-bold text-slate-700">
                      Hạng {appeal.currentTier} · {appeal.scorePoints} điểm
                    </span>
                  </div>

                  <span
                    className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold ${
                      appeal.status === 'ADJUSTED'
                        ? 'bg-emerald-100 text-emerald-900'
                        : appeal.status === 'UPHELD'
                          ? 'bg-slate-200 text-slate-800'
                          : 'bg-amber-100 text-amber-900'
                    }`}
                  >
                    {appeal.status === 'PENDING_HUMAN_REVIEW'
                      ? 'Chờ con người rà soát'
                      : appeal.status === 'ADJUSTED'
                        ? 'Đã chấp thuận điều chỉnh'
                        : 'Giữ nguyên điểm'}
                  </span>
                </div>

                <div className="grid gap-3 rounded-xl bg-slate-50 p-3 text-xs sm:grid-cols-4">
                  <div>
                    <span className="text-slate-500">Chuyến hoàn thành:</span>{' '}
                    <strong>{appeal.completedTrips}</strong>
                  </div>
                  <div>
                    <span className="text-slate-500">Đúng giờ:</span>{' '}
                    <strong>{formatPercent(appeal.onTimeRate, 1)}</strong>
                  </div>
                  <div>
                    <span className="text-slate-500">Số tranh chấp:</span>{' '}
                    <strong>{appeal.disputeCount}</strong>
                  </div>
                  <div>
                    <span className="text-slate-500">Gửi lúc:</span>{' '}
                    <strong>{formatVietnamDateTime(appeal.submittedAt)}</strong>
                  </div>
                </div>

                <p className="text-xs leading-relaxed text-slate-700">
                  <strong>Nội dung kháng nghị của khách thuê:</strong> {appeal.appealReason}
                </p>

                {appeal.status === 'PENDING_HUMAN_REVIEW' && (
                  <div className="flex flex-col gap-2 pt-1 sm:flex-row">
                    <input
                      type="text"
                      value={appealNotes[appeal.appealId] ?? ''}
                      onChange={(e) =>
                        setAppealNotes((prev) => ({ ...prev, [appeal.appealId]: e.target.value }))
                      }
                      placeholder="Nhập kết luận rà soát của nhân sự vận hành (lưu nhật ký Luật 91/2025)..."
                      className="flex-1 rounded-lg border border-slate-300 px-3 py-2 text-xs text-slate-900"
                    />
                    <button
                      type="button"
                      onClick={() => void handleDecideAppeal(appeal.appealId, 'ADJUSTED')}
                      className="inline-flex items-center justify-center gap-1.5 rounded-lg bg-drivo-emerald px-3.5 py-2 text-xs font-bold text-white hover:bg-emerald-800"
                    >
                      <CheckCircle2 className="h-3.5 w-3.5" />
                      <span>Chấp thuận điều chỉnh</span>
                    </button>
                    <button
                      type="button"
                      onClick={() => void handleDecideAppeal(appeal.appealId, 'UPHELD')}
                      className="inline-flex items-center justify-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3.5 py-2 text-xs font-bold text-slate-700 hover:bg-slate-50"
                    >
                      <XCircle className="h-3.5 w-3.5" />
                      <span>Giữ nguyên</span>
                    </button>
                  </div>
                )}
              </div>
            ))}
          </div>
        </section>
      </div>
    </RbacGuard>
  );
}
