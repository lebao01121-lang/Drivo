'use client';

import Link from 'next/link';
import { useCallback, useEffect, useState } from 'react';
import {
  AlertCircle,
  AlertOctagon,
  CheckCircle2,
  Clock,
  Cpu,
  ShieldAlert,
  ShieldCheck,
  UserCheck,
  XCircle,
} from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { JitPiiField } from '@/components/admin/JitPiiField';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import { fetchEkycQueue, submitEkycDecision } from '@/lib/api-client';
import { formatPercent, formatVietnamDate, formatVietnamDateTime, formatVnd } from '@/lib/format';
import { getConfigNumber } from '@/lib/offline-preview';
import type { DataSourceMode, EkycQueueItem } from '@/lib/types';

type QueueTab = 'ALL' | 'RENTER_AND_SECONDARY' | 'VNEID_SELLER' | 'NON_NFC_FALLBACK';

function computeSlaBadge(slaDeadlineAt: string, status: EkycQueueItem['status']) {
  if (status !== 'PENDING_REVIEW') {
    return {
      label: status === 'APPROVED' ? 'Đã hoàn tất trong SLA' : 'Đã đóng hồ sơ',
      className: 'border-slate-200 bg-slate-100 text-slate-600',
    };
  }
  const diffMinutes = Math.round((new Date(slaDeadlineAt).getTime() - Date.now()) / 60000);
  if (diffMinutes <= 0) {
    return {
      label: 'Quá hạn SLA ≤ 2h — Ưu tiên xử lý ngay',
      className: 'border-red-300 bg-red-50 text-red-800',
    };
  }
  if (diffMinutes <= 30) {
    return {
      label: `SLA còn ${diffMinutes} phút (≤ 2h)`,
      className: 'border-amber-300 bg-amber-50 text-amber-900',
    };
  }
  return {
    label: `SLA còn ${diffMinutes} phút (≤ 2h)`,
    className: 'border-emerald-200 bg-emerald-50 text-emerald-800',
  };
}

export default function AdminEkycPage() {
  const { role, configs } = useAdminContext();
  const pocTargetRate = getConfigNumber(configs, ['ekyc.poc_first_attempt_target_rate'], 0.85);
  const nonNfcValueCapVnd = getConfigNumber(
    configs,
    ['ekyc.non_nfc_vehicle_value_cap_vnd'],
    700000000,
  );

  const [items, setItems] = useState<EkycQueueItem[]>([]);
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState(true);
  const [activeTab, setActiveTab] = useState<QueueTab>('ALL');
  const [filterStatus, setFilterStatus] = useState<'ALL' | 'PENDING_REVIEW' | 'APPROVED' | 'REJECTED'>('ALL');
  const [noteById, setNoteById] = useState<Record<string, string>>({});
  const [feedback, setFeedback] = useState<string | null>(null);

  const loadQueue = useCallback(async () => {
    setLoading(true);
    const res = await fetchEkycQueue(role);
    setItems(res.data);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadQueue();
  }, [loadQueue]);

  async function handleDecision(id: string, decision: 'APPROVED' | 'REJECTED') {
    const note = (noteById[id] ?? '').trim();
    if (decision === 'REJECTED' && note.length < 5) {
      setFeedback('Vui lòng nhập lý do từ chối tối thiểu 5 ký tự trước khi bấm Từ chối.');
      return;
    }

    const res = await submitEkycDecision(role, id, decision, note || 'Đạt hậu kiểm eKYC & BR-01');
    setItems((prev) =>
      prev.map((item) =>
        item.verificationId === id
          ? { ...item, status: res.data.status, reviewerNote: note || item.reviewerNote }
          : item,
      ),
    );
    setFeedback(
      res.source === 'live'
        ? `Đã gửi quyết định ${decision} cho hồ sơ ${id} lên Backend.`
        : `Đã ghi nhận ${decision} cho hồ sơ ${id} (chế độ Offline Preview).`,
    );
  }

  const tabFiltered = items.filter((item) => {
    if (activeTab === 'VNEID_SELLER') return item.roleIntent === 'OWNER_VNEID';
    if (activeTab === 'NON_NFC_FALLBACK') return item.fallbackInPerson || !item.nfcChipVerified;
    if (activeTab === 'RENTER_AND_SECONDARY') return item.roleIntent !== 'OWNER_VNEID';
    return true;
  });

  const filtered =
    filterStatus === 'ALL'
      ? tabFiltered
      : tabFiltered.filter((item) => item.status === filterStatus);

  const firstAttemptCount = items.filter((i) => i.firstAttemptSuccess).length;
  const firstAttemptRate = items.length > 0 ? firstAttemptCount / items.length : 0;
  const duplicateBankCount = items.filter((i) => i.duplicateBankAccountFlag).length;
  const nonNfcCount = items.filter((i) => i.fallbackInPerson || !i.nfcChipVerified).length;

  return (
    <RbacGuard section="ekyc">
      <div className="space-y-6">
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <h1 className="text-2xl font-bold tracking-tight text-[#0F2336]">
              Hàng đợi hậu kiểm eKYC NFC, VNeID Chủ xe &amp; GPLX (BR-01)
            </h1>
            <p className="mt-1 text-sm text-slate-600">
              Hậu kiểm bán thủ công (SLA ≤ 2 giờ hành chính): đối chiếu chip NFC CCCD, luồng dự
              phòng không NFC (trần giá trị xe), xác thực người bán VNeID (Luật 122/2025) và phát
              hiện trùng tài khoản ngân hàng nhận chi hộ.
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            {(['ALL', 'PENDING_REVIEW', 'APPROVED', 'REJECTED'] as const).map((status) => (
              <button
                key={status}
                type="button"
                onClick={() => setFilterStatus(status)}
                className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                  filterStatus === status
                    ? 'bg-[#0F2336] text-white'
                    : 'border border-[#E2E8F0] bg-white text-slate-600 hover:bg-[#F8FAFC]'
                }`}
              >
                {status === 'ALL'
                  ? `Tất cả (${tabFiltered.length})`
                  : status === 'PENDING_REVIEW'
                    ? 'Chờ duyệt'
                    : status === 'APPROVED'
                      ? 'Đã duyệt'
                      : 'Từ chối'}
              </button>
            ))}
          </div>
        </div>

        <DataSourceBanner
          source={source}
          endpointLabel="/admin/ekyc"
          loading={loading}
          onRefresh={loadQueue}
        />

        {/* Operational Queue Tabs */}
        <div className="flex flex-wrap gap-2 border-b border-slate-200 pb-3">
          {(
            [
              { id: 'ALL', label: `Tất cả hồ sơ (${items.length})` },
              {
                id: 'RENTER_AND_SECONDARY',
                label: `Khách thuê & Lái phụ (${items.filter((i) => i.roleIntent !== 'OWNER_VNEID').length})`,
              },
              {
                id: 'VNEID_SELLER',
                label: `Xác thực VNeID Chủ xe (${items.filter((i) => i.roleIntent === 'OWNER_VNEID').length})`,
              },
              {
                id: 'NON_NFC_FALLBACK',
                label: `Dự phòng không NFC (${nonNfcCount})`,
              },
            ] as const
          ).map((tab) => (
            <button
              key={tab.id}
              type="button"
              onClick={() => setActiveTab(tab.id)}
              className={`rounded-xl px-3.5 py-2 text-xs font-semibold transition ${
                activeTab === tab.id
                  ? 'bg-[#00A9C6] text-white shadow-sm'
                  : 'border border-[#E2E8F0] bg-white text-slate-700 hover:bg-[#F8FAFC]'
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>

        {/* KPI strip */}
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Tỷ lệ đọc NFC thành công lần đầu (PoC 1)</div>
            <div className="mt-1 font-mono text-xl font-bold text-drivo-emerald">
              {formatPercent(firstAttemptRate, 1)}
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">
              Mục tiêu ≥ {formatPercent(pocTargetRate, 0)} ({firstAttemptCount}/{items.length} hồ sơ)
            </div>
          </div>

          <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Hồ sơ chờ duyệt (SLA ≤ 2 giờ)</div>
            <div className="mt-1 font-mono text-xl font-bold text-slate-900">
              {items.filter((i) => i.status === 'PENDING_REVIEW').length} hồ sơ
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">
              Hậu kiểm bán thủ công GPLX &amp; VNeID
            </div>
          </div>

          <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Luồng dự phòng không NFC</div>
            <div className="mt-1 font-mono text-xl font-bold text-amber-700">
              {nonNfcCount} hồ sơ
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">
              Trần giá trị xe: {formatVnd(nonNfcValueCapVnd)} (từ system_configs)
            </div>
          </div>

          <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Cờ trùng TK ngân hàng (Anti-Fraud)</div>
            <div
              className={`mt-1 font-mono text-xl font-bold ${
                duplicateBankCount > 0 ? 'text-red-700' : 'text-emerald-700'
              }`}
            >
              {duplicateBankCount} cảnh báo
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">
              Chặn tự động duyệt nếu trùng TK nhận tiền
            </div>
          </div>
        </div>

        {feedback && (
          <div className="rounded-xl border border-[#00A9C6]/35 bg-[#E0F4F8] px-4 py-3 text-xs font-medium text-[#008BA3]">
            {feedback}
          </div>
        )}

        {/* Queue Cards */}
        <div className="space-y-4">
          {filtered.map((item) => {
            const sla = computeSlaBadge(item.slaDeadlineAt, item.status);
            const valueCap = item.nonNfcVehicleValueCapVnd ?? nonNfcValueCapVnd;

            return (
              <article
                key={item.verificationId}
                className={`rounded-2xl border bg-white p-5 shadow-sm ${
                  item.duplicateBankAccountFlag ? 'border-red-300 ring-1 ring-red-200' : 'border-slate-200'
                }`}
              >
                <div className="flex flex-wrap items-start justify-between gap-4 border-b border-slate-100 pb-4">
                  <div>
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="font-mono text-xs font-bold text-slate-500">
                        {item.verificationId}
                      </span>
                      <span className="rounded-md bg-slate-100 px-2 py-0.5 text-[11px] font-semibold text-slate-700">
                        {item.roleIntent === 'OWNER_VNEID'
                          ? 'Chủ xe (VNeID Luật 122/2025)'
                          : item.roleIntent === 'SECONDARY_DRIVER'
                            ? 'Người lái phụ'
                            : 'Khách thuê chính'}
                      </span>
                      <span
                        className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold ${
                          item.status === 'APPROVED'
                            ? 'bg-emerald-100 text-emerald-800'
                            : item.status === 'REJECTED'
                              ? 'bg-red-100 text-red-800'
                              : 'bg-amber-100 text-amber-800'
                        }`}
                      >
                        {item.status}
                      </span>
                      <span
                        className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-0.5 text-[11px] font-semibold ${sla.className}`}
                      >
                        <Clock className="h-3 w-3" />
                        <span>{sla.label}</span>
                      </span>
                    </div>
                    <p className="mt-1 text-xs text-slate-500">
                      Nộp lúc {formatVietnamDateTime(item.submittedAt)} · User ID:{' '}
                      <code className="font-mono">{item.userId}</code>
                    </p>
                  </div>

                  {/* NFC + Fallback + Liveness + VNeID badges */}
                  <div className="flex flex-wrap items-center gap-2 text-xs">
                    {item.nfcChipVerified ? (
                      <span className="inline-flex items-center gap-1 rounded-lg border border-emerald-200 bg-emerald-50 px-2.5 py-1 font-semibold text-emerald-800">
                        <Cpu className="h-3.5 w-3.5" />
                        <span>Chip NFC Passive Auth OK</span>
                      </span>
                    ) : (
                      <span className="inline-flex items-center gap-1 rounded-lg border border-amber-300 bg-amber-50 px-2.5 py-1 font-bold text-amber-900">
                        <ShieldAlert className="h-3.5 w-3.5" />
                        <span>
                          Dự phòng không NFC · Hậu kiểm tăng cường (Trần xe {formatVnd(valueCap)})
                        </span>
                      </span>
                    )}

                    <span className="inline-flex items-center gap-1 rounded-lg border border-[#E2E8F0] bg-[#F8FAFC] px-2.5 py-1 font-mono font-semibold text-[#0F2336]">
                      <UserCheck className="h-3.5 w-3.5 text-[#008BA3]" />
                      <span>Liveness {formatPercent(item.livenessScore, 1)}</span>
                    </span>

                    {item.roleIntent === 'OWNER_VNEID' && (
                      <span
                        className={`inline-flex items-center gap-1 rounded-lg border px-2.5 py-1 font-semibold ${
                          item.vneidSellerVerified
                            ? 'border-[#00A9C6]/30 bg-[#E0F4F8] text-[#008BA3]'
                            : 'border-red-200 bg-red-50 text-red-800'
                        }`}
                      >
                        <ShieldCheck className="h-3.5 w-3.5" />
                        <span>
                          {item.vneidSellerVerified ? 'VNeID Người bán OK' : 'Thiếu VNeID'}
                        </span>
                      </span>
                    )}
                  </div>
                </div>

                {/* Duplicate Bank Account Anti-Fraud Alert */}
                {item.duplicateBankAccountFlag && (
                  <div className="mt-4 flex flex-wrap items-center justify-between gap-3 rounded-xl border border-red-300 bg-red-50 p-3.5 text-xs text-red-950">
                    <div className="flex items-start gap-2.5">
                      <AlertOctagon className="mt-0.5 h-4 w-4 shrink-0 text-red-700" />
                      <div>
                        <div className="font-bold text-red-800">
                          CẢNH BÁO GIAN LẬN — TRÙNG TÀI KHOẢN NGÂN HÀNG NHẬN CHI HỘ
                        </div>
                        <p className="mt-0.5">
                          Số tài khoản liên kết trùng khớp với tài khoản đã đăng ký của:{' '}
                          <code className="rounded bg-red-100 px-1.5 py-0.5 font-mono font-bold">
                            {item.duplicateBankConflictUserIds.join(', ') || 'Hệ thống Anti-Fraud'}
                          </code>
                          . Bắt buộc xác minh chủ sở hữu thực tế trước khi duyệt.
                        </p>
                      </div>
                    </div>
                    <Link
                      href="/admin/blacklist"
                      className="rounded-lg border border-red-300 bg-white px-3 py-1.5 font-semibold text-red-700 hover:bg-red-700 hover:text-white"
                    >
                      Mở Anti-Fraud / Blacklist →
                    </Link>
                  </div>
                )}

                {/* Masked PII Fields + JIT Reveal */}
                <div className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                  <div className="rounded-xl bg-slate-50 p-3">
                    <div className="text-[11px] font-medium text-slate-500">Họ tên pháp lý</div>
                    <div className="mt-1">
                      <JitPiiField
                        maskedValue={item.maskedFullName}
                        entityType="EKYC"
                        entityId={item.verificationId}
                        fieldName="FULL_NAME"
                        rbacScope="ekyc"
                        compact
                      />
                    </div>
                  </div>

                  <div className="rounded-xl bg-slate-50 p-3">
                    <div className="text-[11px] font-medium text-slate-500">CCCD gắn chip</div>
                    <div className="mt-1">
                      <JitPiiField
                        maskedValue={item.maskedCccd}
                        entityType="EKYC"
                        entityId={item.verificationId}
                        fieldName="CCCD_NUMBER"
                        rbacScope="ekyc"
                        compact
                      />
                    </div>
                  </div>

                  <div className="rounded-xl bg-slate-50 p-3">
                    <div className="text-[11px] font-medium text-slate-500">Số điện thoại</div>
                    <div className="mt-1">
                      <JitPiiField
                        maskedValue={item.maskedPhone}
                        entityType="EKYC"
                        entityId={item.verificationId}
                        fieldName="PHONE_NUMBER"
                        rbacScope="ekyc"
                        compact
                      />
                    </div>
                  </div>

                  <div className="rounded-xl bg-slate-50 p-3">
                    <div className="text-[11px] font-medium text-slate-500">
                      {item.maskedBankAccount ? 'TK Ngân hàng chính chủ' : 'Số GPLX (OCR)'}
                    </div>
                    <div className="mt-1">
                      {item.maskedBankAccount ? (
                        <JitPiiField
                          maskedValue={item.maskedBankAccount}
                          entityType="EKYC"
                          entityId={item.verificationId}
                          fieldName="BANK_ACCOUNT"
                          rbacScope="ekyc"
                          compact
                        />
                      ) : (
                        <JitPiiField
                          maskedValue={item.maskedGplx}
                          entityType="EKYC"
                          entityId={item.verificationId}
                          fieldName="GPLX_NUMBER"
                          rbacScope="ekyc"
                          compact
                        />
                      )}
                    </div>
                  </div>
                </div>

                {/* BR-01 Rule Engine Analysis */}
                <div className="mt-4 rounded-xl border border-slate-200 bg-white p-4">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <div className="flex flex-wrap items-center gap-2 text-xs">
                      <span className="font-bold text-slate-900">Đánh giá Rule Engine BR-01:</span>
                      <span className="rounded bg-[#0F2336] px-2 py-0.5 font-mono font-bold text-white">
                        Hạng {item.licenseClass}
                      </span>
                      <span className="rounded bg-slate-100 px-2 py-0.5 text-slate-700">
                        {item.isLegacyLicense ? 'Bằng cũ còn hạn' : 'Bằng mới sau 01/01/2025'}
                      </span>
                      <span
                        className={`rounded px-2 py-0.5 font-semibold ${
                          item.isAutomaticOnly
                            ? 'bg-amber-100 text-amber-900'
                            : 'bg-emerald-100 text-emerald-900'
                        }`}
                      >
                        {item.isAutomaticOnly ? 'Hạn chế số tự động (AT only)' : 'Được lái AT & MT'}
                      </span>
                    </div>
                    <div className="text-xs text-slate-500">
                      Hết hạn:{' '}
                      <strong className="font-mono">
                        {formatVietnamDate(item.licenseExpiryDate)}
                      </strong>{' '}
                      · Tuổi: <strong>{item.holderAge}</strong> · Thâm niên:{' '}
                      <strong>{item.drivingTenureYears} năm</strong>
                    </div>
                  </div>

                  <ul className="mt-3 space-y-1.5">
                    {item.br01Flags.map((flag) => (
                      <li
                        key={flag.code}
                        className={`flex items-start gap-2 rounded-lg px-3 py-2 text-xs ${
                          flag.severity === 'BLOCK'
                            ? 'bg-red-50 text-red-900'
                            : flag.severity === 'WARN'
                              ? 'bg-amber-50 text-amber-900'
                              : 'bg-emerald-50 text-emerald-900'
                        }`}
                      >
                        {flag.severity === 'PASS' ? (
                          <CheckCircle2 className="mt-0.5 h-3.5 w-3.5 shrink-0" />
                        ) : (
                          <AlertCircle className="mt-0.5 h-3.5 w-3.5 shrink-0" />
                        )}
                        <div>
                          <code className="mr-1.5 font-mono font-bold">{flag.code}</code>
                          <span>{flag.message}</span>
                        </div>
                      </li>
                    ))}
                  </ul>
                </div>

                {/* Action Bar */}
                <div className="mt-4 flex flex-col gap-3 border-t border-slate-100 pt-4 sm:flex-row sm:items-center sm:justify-between">
                  <input
                    type="text"
                    value={noteById[item.verificationId] ?? ''}
                    onChange={(e) =>
                      setNoteById((prev) => ({
                        ...prev,
                        [item.verificationId]: e.target.value,
                      }))
                    }
                    placeholder="Ghi chú hậu kiểm (bắt buộc nếu từ chối hồ sơ)..."
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 text-xs text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20 sm:max-w-md"
                  />

                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      onClick={() => void handleDecision(item.verificationId, 'REJECTED')}
                      className="inline-flex items-center gap-1.5 rounded-lg border border-red-200 bg-red-50 px-3.5 py-2 text-xs font-semibold text-red-700 transition hover:bg-red-600 hover:text-white"
                    >
                      <XCircle className="h-3.5 w-3.5" />
                      <span>Từ chối</span>
                    </button>
                    <button
                      type="button"
                      disabled={item.duplicateBankAccountFlag}
                      onClick={() => void handleDecision(item.verificationId, 'APPROVED')}
                      title={
                        item.duplicateBankAccountFlag
                          ? 'Bị chặn do trùng tài khoản ngân hàng — xử lý tại Anti-Fraud trước'
                          : 'Phê duyệt hồ sơ'
                      }
                      className="inline-flex items-center gap-1.5 rounded-lg bg-[#059669] px-4 py-2 text-xs font-semibold text-white shadow-sm transition hover:bg-[#047857] disabled:cursor-not-allowed disabled:opacity-50"
                    >
                      <CheckCircle2 className="h-3.5 w-3.5" />
                      <span>Phê duyệt hồ sơ</span>
                    </button>
                  </div>
                </div>
              </article>
            );
          })}
        </div>
      </div>
    </RbacGuard>
  );
}
