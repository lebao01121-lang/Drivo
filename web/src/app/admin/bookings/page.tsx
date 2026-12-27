'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  CheckCircle2,
  ClipboardCheck,
  FileSignature,
  ShieldAlert,
  ShieldCheck,
  Users,
} from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { JitPiiField } from '@/components/admin/JitPiiField';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import { fetchAdminBookings, issueBatchTripInsurance } from '@/lib/api-client';
import { formatVietnamDateTime, formatVnd } from '@/lib/format';
import { INSURANCE_DEDUCTIBLE_COPY } from '@/lib/legal';
import type { AdminBookingItem, BookingStatus, DataSourceMode } from '@/lib/types';

const ALL_12_BOOKING_STATES: BookingStatus[] = [
  'PENDING_PAYMENT',
  'PENDING_APPROVAL',
  'CONFIRMED',
  'AWAITING_FINAL_PAYMENT',
  'READY_FOR_HANDOVER',
  'IN_PROGRESS',
  'OVERDUE',
  'ACCIDENT_IMPOUNDED',
  'SETTLEMENT_WINDOW_24H',
  'DISPUTED',
  'COMPLETED',
  'CANCELLED',
];

const STATE_BADGE_STYLES: Record<BookingStatus, string> = {
  PENDING_PAYMENT: 'bg-slate-100 text-slate-700',
  PENDING_APPROVAL: 'bg-amber-100 text-amber-900',
  CONFIRMED: 'bg-[#E0F4F8] text-[#008BA3]',
  AWAITING_FINAL_PAYMENT: 'bg-[#0F2336]/10 text-[#0F2336]',
  READY_FOR_HANDOVER: 'bg-[#E0F4F8] text-[#0F2336]',
  IN_PROGRESS: 'bg-[#F2FBF7] text-[#059669]',
  OVERDUE: 'bg-red-600 text-white',
  ACCIDENT_IMPOUNDED: 'bg-red-900 text-white',
  SETTLEMENT_WINDOW_24H: 'bg-[#E0F4F8] text-[#008BA3]',
  DISPUTED: 'bg-orange-100 text-orange-900',
  COMPLETED: 'bg-[#059669] text-white',
  CANCELLED: 'bg-slate-200 text-slate-600',
};

export default function AdminBookingsPage() {
  const { role, roleDef } = useAdminContext();
  const [bookings, setBookings] = useState<AdminBookingItem[]>([]);
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState(true);
  const [selectedState, setSelectedState] = useState<'ALL' | BookingStatus>('ALL');
  const [onlyPendingInsurance, setOnlyPendingInsurance] = useState(false);
  const [selectedIds, setSelectedIds] = useState<string[]>([]);
  const [insurerCode, setInsurerCode] = useState<'MIC' | 'DBV' | 'PVI'>('MIC');
  const [batchRef, setBatchRef] = useState('BATCH-HCM-20261213');
  const [issuing, setIssuing] = useState(false);
  const [feedback, setFeedback] = useState<string | null>(null);

  const loadBookings = useCallback(async () => {
    setLoading(true);
    const res = await fetchAdminBookings(role);
    setBookings(res.data);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadBookings();
  }, [loadBookings]);

  const pendingInsuranceBookings = bookings.filter(
    (b) => b.insuranceStatus === 'PENDING_BATCH_ISSUE',
  );

  const visibleBookings = bookings.filter((b) => {
    if (onlyPendingInsurance && b.insuranceStatus !== 'PENDING_BATCH_ISSUE') return false;
    if (selectedState !== 'ALL' && b.status !== selectedState) return false;
    return true;
  });

  function toggleSelection(bookingId: string) {
    setSelectedIds((prev) =>
      prev.includes(bookingId) ? prev.filter((id) => id !== bookingId) : [...prev, bookingId],
    );
  }

  async function handleBatchIssueInsurance() {
    if (!roleDef.canIssueBatchInsurance || selectedIds.length === 0) return;
    setIssuing(true);
    const res = await issueBatchTripInsurance(role, roleDef.operatorId, {
      bookingIds: selectedIds,
      insurerCode,
      batchReference: batchRef.trim() || `BATCH-${Date.now()}`,
    });

    const issuedMap = new Map(res.data.policies.map((p) => [p.bookingId, p]));
    setBookings((prev) =>
      prev.map((item) => {
        const policy = issuedMap.get(item.bookingId);
        if (!policy) return item;
        return {
          ...item,
          insuranceStatus: 'ISSUED_BATCH_MANUAL',
          insuranceProvider: `${insurerCode} (Batch/Thủ công Gate 0)`,
          insurancePolicyNumber: policy.policyNumber,
          insuranceIssuedAt: policy.issuedAt,
        };
      }),
    );

    setSelectedIds([]);
    setIssuing(false);
    setFeedback(
      res.source === 'live'
        ? `Đã cấp chứng nhận bảo hiểm chuyến batch cho ${res.data.issuedCount} đơn qua Backend (${insurerCode}).`
        : `Đã cấp chứng nhận bảo hiểm chuyến batch cho ${res.data.issuedCount} đơn [Offline Preview — ${insurerCode}].`,
    );
  }

  return (
    <RbacGuard section="bookings">
      <div className="space-y-6">
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <h1 className="text-2xl font-bold tracking-tight text-[#0F2336]">
              Quản lý Đơn đặt xe (12 trạng thái), Hợp đồng CA &amp; Bảo hiểm Batch
            </h1>
            <p className="mt-1 text-sm text-slate-600">
              Giám sát vòng đời Booking State Machine 12 trạng thái, trạng thái Hợp đồng điện tử
              Luật GDĐT 2023 và cổng cấp Bảo hiểm vật chất theo chuyến dự phòng batch/thủ công (Gate
              0 safeguard).
            </p>
          </div>
          <label className="inline-flex cursor-pointer items-center gap-2 rounded-xl border border-amber-300 bg-amber-50 px-3.5 py-2 text-xs font-semibold text-amber-950">
            <input
              type="checkbox"
              checked={onlyPendingInsurance}
              onChange={(e) => setOnlyPendingInsurance(e.target.checked)}
              className="h-4 w-4 rounded border-amber-400 text-[#008BA3] accent-[#00A9C6]"
            />
            <span>Chỉ xem đơn chờ cấp Bảo hiểm ({pendingInsuranceBookings.length})</span>
          </label>
        </div>

        <DataSourceBanner
          source={source}
          endpointLabel="/admin/bookings"
          loading={loading}
          onRefresh={loadBookings}
        />

        {/* 12-State Canonical Filter Strip */}
        <section className="rounded-2xl border border-slate-200 bg-white p-4 shadow-sm">
          <div className="mb-2.5 flex items-center justify-between text-xs">
            <span className="font-bold text-[#0F2336]">
              Bộ lọc 12 trạng thái chuẩn Booking State Machine
            </span>
            <button
              type="button"
              onClick={() => setSelectedState('ALL')}
              className={`font-semibold ${
                selectedState === 'ALL' ? 'text-[#008BA3] underline' : 'text-slate-500'
              }`}
            >
              Xem tất cả ({bookings.length})
            </button>
          </div>
          <div className="flex flex-wrap gap-1.5">
            {ALL_12_BOOKING_STATES.map((state) => {
              const count = bookings.filter((b) => b.status === state).length;
              const active = selectedState === state;
              return (
                <button
                  key={state}
                  type="button"
                  onClick={() => setSelectedState(active ? 'ALL' : state)}
                  className={`inline-flex items-center gap-1 rounded-lg border px-2 py-1 font-mono text-[11px] font-semibold transition ${
                    active
                      ? 'border-[#00A9C6] bg-[#00A9C6] text-white'
                      : 'border-[#E2E8F0] bg-[#F8FAFC] text-slate-700 hover:bg-[#E0F4F8] hover:text-[#008BA3]'
                  }`}
                >
                  <span>{state}</span>
                  <span
                    className={`rounded px-1 text-[10px] ${
                      active ? 'bg-white/20 text-white' : 'bg-white text-slate-500'
                    }`}
                  >
                    {count}
                  </span>
                </button>
              );
            })}
          </div>
        </section>

        {/* Gate 0 Safeguard: Batch / Manual Trip Insurance Issuance Console */}
        <section className="rounded-2xl border border-[#00A9C6]/30 bg-[#E0F4F8]/55 p-5 shadow-sm">
          <div className="flex flex-col justify-between gap-4 lg:flex-row lg:items-center">
            <div>
              <div className="flex items-center gap-2 text-sm font-bold text-[#0F2336]">
                <ShieldCheck className="h-4 w-4 text-[#008BA3]" />
                <span>
                  Bảng điều khiển Cấp Bảo hiểm chuyến Batch / Thủ công (Gate 0 Safeguard — Rủi ro
                  R16)
                </span>
              </div>
              <p className="mt-1 text-xs text-slate-700">
                Nếu cổng API thời gian thực của DNBH chậm tiến độ hoặc bảo trì, vận hành chọn các
                đơn chưa cấp đơn bảo hiểm để phát hành lô chứng nhận qua cổng đối tác trước giờ bàn
                giao. {INSURANCE_DEDUCTIBLE_COPY}
              </p>
            </div>

            <div className="flex flex-wrap items-center gap-2 text-xs">
              <select
                value={insurerCode}
                onChange={(e) => setInsurerCode(e.target.value as 'MIC' | 'DBV' | 'PVI')}
                className="rounded-lg border border-[#00A9C6]/40 bg-white px-2.5 py-2 font-semibold text-[#0F2336]"
                aria-label="Chọn doanh nghiệp bảo hiểm"
              >
                <option value="MIC">MIC — Bảo hiểm Quân Đội</option>
                <option value="DBV">DBV — Bảo hiểm Hàng Không</option>
                <option value="PVI">PVI — Bảo hiểm PVI</option>
              </select>

              <input
                type="text"
                value={batchRef}
                onChange={(e) => setBatchRef(e.target.value)}
                placeholder="Mã lô bảo hiểm..."
                className="w-44 rounded-lg border border-[#00A9C6]/40 bg-white px-2.5 py-2 font-mono text-xs text-[#0F2336]"
              />

              <button
                type="button"
                disabled={!roleDef.canIssueBatchInsurance || selectedIds.length === 0 || issuing}
                onClick={() => void handleBatchIssueInsurance()}
                className="inline-flex items-center gap-1.5 rounded-lg bg-[#059669] px-4 py-2 font-semibold text-white shadow-sm transition hover:bg-[#047857] disabled:cursor-not-allowed disabled:opacity-50"
              >
                <ClipboardCheck className="h-4 w-4" />
                <span>
                  {issuing
                    ? 'Đang phát hành...'
                    : `Cấp Bảo hiểm Batch (${selectedIds.length} đơn)`}
                </span>
              </button>
            </div>
          </div>
          {!roleDef.canIssueBatchInsurance && (
            <p className="mt-2 text-[11px] font-semibold text-amber-900">
              Vai trò {role} chỉ có quyền xem. Chuyển sang OPS_REVIEWER hoặc SUPER_ADMIN để phát
              hành lô bảo hiểm.
            </p>
          )}
        </section>

        {feedback && (
          <div className="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-xs font-semibold text-emerald-900">
            {feedback}
          </div>
        )}

        {/* Booking Cards */}
        <div className="space-y-4">
          {visibleBookings.map((b) => {
            const needsInsurance = b.insuranceStatus === 'PENDING_BATCH_ISSUE';
            const checked = selectedIds.includes(b.bookingId);

            return (
              <article
                key={b.bookingId}
                className={`rounded-2xl border bg-white p-5 shadow-sm ${
                  needsInsurance ? 'border-amber-300' : 'border-slate-200'
                }`}
              >
                <div className="flex flex-wrap items-start justify-between gap-4 border-b border-slate-100 pb-4">
                  <div className="flex items-start gap-3">
                    {needsInsurance && (
                      <input
                        type="checkbox"
                        checked={checked}
                        onChange={() => toggleSelection(b.bookingId)}
                        aria-label={`Chọn cấp bảo hiểm cho đơn ${b.bookingId}`}
                        className="mt-1 h-4 w-4 rounded border-slate-300 text-drivo-emerald"
                      />
                    )}
                    <div>
                      <div className="flex flex-wrap items-center gap-2">
                        <span className="font-mono text-sm font-bold text-slate-900">
                          {b.bookingId}
                        </span>
                        <span
                          className={`rounded-md px-2 py-0.5 font-mono text-[11px] font-bold ${STATE_BADGE_STYLES[b.status]}`}
                        >
                          {b.status}
                        </span>
                        <span className="rounded bg-slate-100 px-2 py-0.5 text-[11px] font-medium text-slate-700">
                          {b.instantBook ? 'Instant Book' : 'Request-to-Book'}
                        </span>
                        {b.secondaryDriverCount > 0 && (
                          <span className="inline-flex items-center gap-1 rounded bg-[#E0F4F8] px-2 py-0.5 text-[11px] font-semibold text-[#008BA3]">
                            <Users className="h-3 w-3" />
                            <span>+{b.secondaryDriverCount} người lái phụ (đã eKYC)</span>
                          </span>
                        )}
                      </div>
                      <h2 className="mt-1.5 text-sm font-bold text-slate-800">{b.vehicleTitle}</h2>
                      <p className="mt-0.5 text-xs text-slate-500">
                        Lịch thuê: {formatVietnamDateTime(b.startAt)} →{' '}
                        {formatVietnamDateTime(b.endAt)}
                      </p>
                    </div>
                  </div>

                  {/* E-Contract & Insurance Badges */}
                  <div className="flex flex-wrap items-center gap-2 text-xs">
                    <span
                      className={`inline-flex items-center gap-1 rounded-lg border px-2.5 py-1 font-semibold ${
                        b.eContractStatus === 'SIGNED_CA'
                          ? 'border-emerald-200 bg-emerald-50 text-emerald-800'
                          : 'border-amber-200 bg-amber-50 text-amber-800'
                      }`}
                    >
                      <FileSignature className="h-3.5 w-3.5" />
                      <span>
                        Hợp đồng CA: {b.eContractStatus}
                        {b.eContractCode ? ` (${b.eContractCode})` : ''}
                      </span>
                    </span>

                    <span
                      className={`inline-flex items-center gap-1 rounded-lg border px-2.5 py-1 font-bold ${
                        needsInsurance
                          ? 'border-red-300 bg-red-50 text-red-800'
                          : 'border-teal-200 bg-teal-50 text-teal-900'
                      }`}
                    >
                      {needsInsurance ? (
                        <ShieldAlert className="h-3.5 w-3.5" />
                      ) : (
                        <CheckCircle2 className="h-3.5 w-3.5" />
                      )}
                      <span>
                        {needsInsurance
                          ? 'CHỜ CẤP BẢO HIỂM BATCH'
                          : `BH: ${b.insurancePolicyNumber ?? b.insuranceStatus}`}
                      </span>
                    </span>
                  </div>
                </div>

                {/* Details Grid */}
                <div className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                  <div className="rounded-xl bg-slate-50 p-3 text-xs">
                    <div className="text-[11px] text-slate-500">Biển kiểm soát</div>
                    <div className="mt-1">
                      <JitPiiField
                        maskedValue={b.maskedLicensePlate}
                        entityType="BOOKING"
                        entityId={b.bookingId}
                        fieldName="LICENSE_PLATE"
                        rbacScope="booking"
                        compact
                      />
                    </div>
                  </div>

                  <div className="rounded-xl bg-slate-50 p-3 text-xs">
                    <div className="text-[11px] text-slate-500">Khách thuê &amp; SĐT</div>
                    <div className="mt-1">
                      <JitPiiField
                        maskedValue={b.renterPhoneMasked}
                        entityType="BOOKING"
                        entityId={b.bookingId}
                        fieldName="PHONE_NUMBER"
                        rbacScope="booking"
                        compact
                      />
                    </div>
                  </div>

                  <div className="rounded-xl bg-slate-50 p-3 text-xs">
                    <div className="text-[11px] text-slate-500">Thanh toán TGTT (2 nhịp)</div>
                    <div className="mt-1 font-mono font-bold text-slate-900">
                      Đã thu: {formatVnd(b.paidRentalVnd)} / {formatVnd(b.totalCustomerVnd)}
                    </div>
                    <div className="text-[11px] text-slate-500">
                      Cọc bảo đảm: {formatVnd(b.paidDepositVnd)} / {formatVnd(b.securityDepositVnd)}
                    </div>
                  </div>

                  <div className="rounded-xl bg-slate-50 p-3 text-xs">
                    <div className="text-[11px] text-slate-500">Bảo hiểm vật chất chuyến</div>
                    <div className="mt-1 font-semibold text-slate-900">{b.insuranceProvider}</div>
                    <div className="font-mono text-[11px] text-slate-500">
                      {b.insurancePolicyNumber ?? 'Chưa phát hành số đơn'}
                    </div>
                  </div>
                </div>

                <div className="mt-3 rounded-lg bg-slate-50 px-3 py-2 text-xs text-slate-600">
                  <strong className="text-slate-800">Audit chuyển trạng thái gần nhất:</strong>{' '}
                  {b.lastTransitionReason}{' '}
                  <span className="font-mono text-[11px] text-slate-400">
                    ({formatVietnamDateTime(b.updatedAt)})
                  </span>
                </div>
              </article>
            );
          })}
        </div>
      </div>
    </RbacGuard>
  );
}
