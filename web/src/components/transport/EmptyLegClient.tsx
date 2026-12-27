'use client';

import { useEffect, useMemo, useState } from 'react';
import Link from 'next/link';
import {
  BadgeCheck,
  Ban,
  CheckCircle2,
  Clock,
  Route,
  ShieldCheck,
  Sparkles,
  Users,
} from 'lucide-react';
import { useLocale } from '@/components/i18n/LocaleProvider';
import { formatVietnamDate, formatVietnamDateTime, formatVnd } from '@/lib/format';
import {
  EMPTY_LEG_WHOLE_CHARTER_NOTE,
  EMPTY_LEG_WHOLE_CHARTER_NOTE_EN,
} from '@/lib/legal';
import { bookWholeVehicleEmptyLeg, fetchEmptyLegCorridors } from '@/lib/v20-api';
import { OFFLINE_PREVIEW_EMPTY_LEGS } from '@/lib/v20-preview';
import type { CityCode, EmptyLegCorridorItem } from '@/lib/types';

export function EmptyLegClient() {
  const { locale } = useLocale();
  const isEn = locale === 'en';

  const [corridors, setCorridors] = useState<EmptyLegCorridorItem[]>(OFFLINE_PREVIEW_EMPTY_LEGS);
  const [cityFilter, setCityFilter] = useState<CityCode | 'ALL'>('ALL');
  const [selectedId, setSelectedId] = useState<string>(
    OFFLINE_PREVIEW_EMPTY_LEGS[0]?.corridorId ?? '',
  );
  const [manifestText, setManifestText] = useState<string>(
    'Nguyễn Minh Triết\nTrần Thu Hà\nPhạm Gia Khánh',
  );
  const [bookingResult, setBookingResult] = useState<{
    corridorId: string;
    emptyLegBookingId: string;
    status: string;
    matchingMode: string;
    contractRef: string;
    charterPriceVnd: number;
  } | null>(null);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState<boolean>(false);

  useEffect(() => {
    void fetchEmptyLegCorridors().then((res) => {
      if (res.data.length > 0) setCorridors(res.data);
    });
  }, []);

  const filtered = useMemo(
    () =>
      cityFilter === 'ALL'
        ? corridors
        : corridors.filter((c) => c.cityCode === cityFilter),
    [corridors, cityFilter],
  );

  const selected =
    filtered.find((c) => c.corridorId === selectedId) ?? filtered[0] ?? corridors[0];

  const handleBookWholeVehicle = async () => {
    setErrorMsg(null);
    if (!selected) return;

    const names = manifestText
      .split('\n')
      .map((line) => line.trim())
      .filter((line) => line.length >= 2);

    if (names.length === 0) {
      setErrorMsg(
        isEn
          ? 'Please enter at least 1 passenger name in the Mandatory Passenger Manifest.'
          : 'Vui lòng nhập ít nhất 1 họ tên hành khách trong Danh sách Hành khách bắt buộc.',
      );
      return;
    }

    setSubmitting(true);
    const res = await bookWholeVehicleEmptyLeg({
      corridor: selected,
      passengers: names.map((fullName) => ({ fullName })),
    });
    setBookingResult({
      corridorId: selected.corridorId,
      emptyLegBookingId: res.data.emptyLegBookingId,
      status: res.data.status,
      matchingMode: res.data.matchingMode,
      contractRef: res.data.electronicTransportContractRef,
      charterPriceVnd: res.data.charterPriceVnd,
    });
    setCorridors((prev) =>
      prev.map((c) =>
        c.corridorId === selected.corridorId
          ? {
              ...c,
              status:
                res.data.status === 'PENDING_OPS_CONCIERGE'
                  ? 'PENDING_OPS_APPROVAL'
                  : 'BOOKED',
            }
          : c,
      ),
    );
    setSubmitting(false);
  };

  return (
    <div className="space-y-8">
      {/* Emerald ND 158/2024 + DRIVO Banner WHOLE_VEHICLE_CHARTER_ONLY Compliance Header */}
      <section className="drivo-banner-gradient rounded-2xl border-l-4 border-[#10B981] p-6 text-white shadow-md">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex flex-wrap items-center gap-2">
            <span className="inline-flex items-center gap-1.5 rounded-full bg-[#10B981] px-3 py-1 text-xs font-extrabold text-white shadow-sm">
              <ShieldCheck className="h-3.5 w-3.5" />
              <span>{isEn ? 'DECREE 158/2024 · YELLOW PLATE' : 'NĐ 158/2024 · BIỂN VÀNG'}</span>
            </span>
            <span className="inline-flex items-center gap-1.5 rounded-full bg-amber-400 px-3 py-1 font-mono text-xs font-extrabold text-[#0F2336]">
              <Route className="h-3.5 w-3.5" />
              <span>WHOLE_VEHICLE_CHARTER_ONLY</span>
            </span>
            <span className="inline-flex items-center gap-1 rounded-full bg-red-600/95 px-3 py-1 text-[11px] font-bold text-white">
              <Ban className="h-3.5 w-3.5" />
              <span>
                {isEn
                  ? 'NO Single-Seat Sales · NO Pooling · NO Self-Drive Drop-Off'
                  : 'Cấm bán ghế lẻ · Cấm ghép khách · Cấm tự lái bỏ xe tại điểm đến'}
              </span>
            </span>
          </div>

          <Link
            href="/co-tai-xe"
            className="rounded-full border border-white/30 bg-white/10 px-3.5 py-1.5 text-xs font-bold text-white transition hover:bg-white/20"
          >
            {isEn ? 'All Yellow-Plate Chauffeur Cars →' : 'Tất cả xe Có tài xế biển vàng →'}
          </Link>
        </div>

        <h1 className="mt-4 text-2xl font-extrabold tracking-tight sm:text-3xl">
          {isEn
            ? 'Empty-Leg Whole-Vehicle Charters Across 5 Provinces'
            : 'Chuyến Empty-Leg Chiều Rỗng Nguyên Xe (5 Khu vực Trọng điểm)'}
        </h1>
        <p className="mt-2 max-w-4xl text-xs leading-relaxed text-[#E4F5F8]/90 sm:text-sm">
          {isEn ? EMPTY_LEG_WHOLE_CHARTER_NOTE_EN : EMPTY_LEG_WHOLE_CHARTER_NOTE}
        </p>
      </section>

      {/* City Tabs */}
      <div className="flex flex-wrap items-center gap-2">
        {(['ALL', 'SGN', 'HAN', 'DAD', 'CXR', 'PQC'] as const).map((code) => (
          <button
            key={code}
            type="button"
            onClick={() => setCityFilter(code)}
            className={`rounded-full px-3.5 py-1.5 text-xs font-bold transition ${
              cityFilter === code
                ? 'bg-[#00A9C6] text-white shadow-sm'
                : 'border border-[#E2E8F0] bg-white text-[#0F2336] hover:border-[#00A9C6] hover:bg-[#E0F4F8]/60'
            }`}
          >
            {code === 'ALL' ? (isEn ? 'All 5 Corridors' : 'Cả 5 tỉnh/thành') : code}
          </button>
        ))}
      </div>

      {/* Corridors + Whole-Vehicle Charter Booking Box */}
      <div className="grid gap-6 lg:grid-cols-12">
        <div className="space-y-4 lg:col-span-7">
          {filtered.map((item) => {
            const isSelected = selected?.corridorId === item.corridorId;
            return (
              <article
                key={item.corridorId}
                onClick={() => {
                  setSelectedId(item.corridorId);
                  setErrorMsg(null);
                }}
                className={`cursor-pointer rounded-2xl border p-5 shadow-sm transition ${
                  isSelected
                    ? 'border-[#00A9C6] bg-[#E4F5F8]/35 ring-2 ring-[#00A9C6]/25'
                    : 'border-[#E2E8F0] bg-white hover:border-[#00A9C6]/60'
                }`}
              >
                <div className="flex flex-wrap items-start justify-between gap-3">
                  <div>
                    <div className="flex flex-wrap items-center gap-1.5">
                      <span className="rounded border-2 border-[#0F2336] bg-amber-400 px-2 py-0.5 font-mono text-[11px] font-extrabold text-[#0F2336]">
                        {item.yellowPlate}
                      </span>
                      <span className="rounded-full bg-[#0F2336] px-2.5 py-0.5 font-mono text-[10px] font-bold text-amber-300">
                        {item.bookingMode}
                      </span>
                      <span
                        className={`rounded-full px-2.5 py-0.5 font-mono text-[10px] font-bold ${
                          item.dispatchMode === 'AUTO_MATCH'
                            ? 'bg-[#F2FBF7] text-[#059669] ring-1 ring-[#10B981]/25'
                            : 'bg-[#E0F4F8] text-[#008BA3]'
                        }`}
                      >
                        {item.dispatchMode}
                      </span>
                    </div>
                    <h2 className="mt-2.5 text-base font-extrabold text-[#0F2336]">
                      {item.originLabel}
                    </h2>
                    <p className="mt-0.5 text-xs text-slate-600">
                      {item.vehicleTitle} ({item.seats}{' '}
                      {isEn ? 'seats whole car' : 'chỗ nguyên xe'}) · {item.distanceKm} km
                    </p>
                  </div>

                  <div className="text-right">
                    <span className="inline-flex items-center gap-1 rounded-full bg-[#FEF3C7] px-2.5 py-0.5 font-mono text-[11px] font-extrabold text-[#92400E]">
                      <Sparkles className="h-3 w-3" />
                      <span>-{item.discountPercent}% vs outbound</span>
                    </span>
                    <div className="mt-1 font-mono text-xs text-slate-400 line-through">
                      {formatVnd(item.standardOutboundCharterVnd)}
                    </div>
                    <div className="font-mono text-xl font-extrabold text-[#008BA3]">
                      {formatVnd(item.emptyLegAllInVnd)}
                    </div>
                    <div className="text-[10px] font-semibold text-slate-500">
                      {isEn ? 'Whole Vehicle All-in' : 'Nguyên xe kèm tài xế'}
                    </div>
                  </div>
                </div>

                <div className="mt-4 grid gap-2 rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-3 text-[11px] sm:grid-cols-3">
                  <div>
                    <div className="text-slate-500">
                      {isEn ? 'Departure Window' : 'Khung giờ chạy'}
                    </div>
                    <div className="mt-0.5 font-mono font-bold text-[#0F2336]">
                      {formatVietnamDateTime(item.departureWindowStart).slice(0, 16)}
                    </div>
                  </div>
                  <div>
                    <div className="text-slate-500">
                      {isEn ? 'Transport Enterprise' : 'Đơn vị GPKD'}
                    </div>
                    <div className="mt-0.5 font-semibold text-[#0F2336]">{item.enterpriseName}</div>
                    <div className="font-mono text-[10px] font-semibold text-[#059669]">
                      {item.transportLicenseNo}
                    </div>
                  </div>
                  <div>
                    <div className="text-slate-500">
                      {isEn ? 'Contract Badge & Driver' : 'Phù hiệu & Tài xế'}
                    </div>
                    <div className="mt-0.5 font-semibold text-[#0F2336]">
                      {item.driverName} ({item.driverContinuousHoursUsed}h/4h)
                    </div>
                    <div className="font-mono text-[10px] text-slate-600">
                      {item.contractBadgeNo} · {formatVietnamDate(item.contractBadgeExpiresAt)}
                    </div>
                  </div>
                </div>
              </article>
            );
          })}
        </div>

        {/* Right 5 Columns: Whole-Vehicle Charter Checkout */}
        <aside className="lg:col-span-5">
          <div className="sticky top-20 space-y-4 rounded-2xl border border-[#E2E8F0] bg-white p-5 shadow-md">
            <div>
              <span className="inline-flex items-center gap-1 rounded-full bg-[#0F2336] px-2.5 py-0.5 font-mono text-[10px] font-bold text-amber-300">
                WHOLE_VEHICLE_CHARTER_ONLY
              </span>
              <h3 className="mt-2 text-base font-extrabold text-[#0F2336]">
                {selected?.originLabel}
              </h3>
              <p className="text-xs text-slate-600">
                {selected?.vehicleTitle} · {selected?.yellowPlate}
              </p>
            </div>

            <div className="rounded-xl border border-[#00A9C6]/30 bg-[#E0F4F8]/65 p-3 text-xs text-[#0F2336]">
              <div className="flex items-center gap-1.5 font-bold text-[#008BA3]">
                <Clock className="h-3.5 w-3.5" />
                <span>
                  {selected?.dispatchMode === 'MANUAL_CONCIERGE_PILOT'
                    ? isEn
                      ? 'Mode: MANUAL_CONCIERGE_PILOT (Ops Dispatch Confirmation)'
                      : 'Chế độ: MANUAL_CONCIERGE_PILOT (Điều phối Ops duyệt chuyến)'
                    : isEn
                      ? 'Mode: AUTO_MATCH (Instant Whole-Vehicle Lock)'
                      : 'Chế độ: AUTO_MATCH (Khớp nguyên chuyến tức thời)'}
                </span>
              </div>
              <p className="mt-1 text-[11px] leading-relaxed text-slate-700">
                {selected?.dispatchMode === 'MANUAL_CONCIERGE_PILOT'
                  ? isEn
                    ? 'After submitting your passenger manifest, Drivo Concierge Ops confirms the return convoy slot before locking TGTT capture.'
                    : 'Sau khi gửi Danh sách hành khách, đội điều phối Drivo xác nhận lịch xe quay đầu trước khi thu lệnh TGTT.'
                  : isEn
                    ? 'Corridor approved for automated whole-vehicle charter booking with Decree 158 Electronic Contract.'
                    : 'Tuyến đạt chuẩn tự động khớp nguyên xe hợp đồng kèm phát hành Hợp đồng vận tải NĐ 158.'}
              </p>
            </div>

            <div className="rounded-xl border border-[#10B981]/30 bg-[#F2FBF7] p-3.5 text-xs">
              <div className="flex items-center justify-between">
                <span className="text-slate-600">
                  {isEn ? 'Standard Outbound Charter' : 'Giá chiều đi tiêu chuẩn'}
                </span>
                <span className="font-mono text-slate-400 line-through">
                  {formatVnd(selected?.standardOutboundCharterVnd ?? 0)}
                </span>
              </div>
              <div className="mt-1 flex items-center justify-between text-sm font-extrabold text-[#0F2336]">
                <span>{isEn ? 'Whole-Vehicle Empty-Leg' : 'Giá Empty-Leg nguyên xe'}</span>
                <span className="font-mono text-lg text-[#008BA3]">
                  {formatVnd(selected?.emptyLegAllInVnd ?? 0)}
                </span>
              </div>
              <div className="mt-1 flex items-center gap-1 text-[11px] font-bold text-[#059669]">
                <BadgeCheck className="h-3.5 w-3.5 text-[#10B981]" />
                <span>
                  {isEn
                    ? `Saves ${selected?.discountPercent}% · Strictly 1 private group per vehicle`
                    : `Tiết kiệm ${selected?.discountPercent}% · Dành riêng 1 đoàn nguyên xe`}
                </span>
              </div>
            </div>

            <div className="text-xs">
              <label
                htmlFor="empty-leg-manifest"
                className="mb-1.5 flex items-center gap-1.5 font-bold text-[#0F2336]"
              >
                <Users className="h-3.5 w-3.5 text-[#00A9C6]" />
                <span>
                  {isEn
                    ? 'Mandatory Passenger Manifest (1 full name per line)'
                    : 'Danh sách Hành khách bắt buộc (mỗi dòng 1 họ tên)'}
                </span>
              </label>
              <textarea
                id="empty-leg-manifest"
                rows={4}
                value={manifestText}
                onChange={(e) => setManifestText(e.target.value)}
                className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-2.5 text-xs text-[#0F2336] focus:border-[#00A9C6] focus:bg-white focus:outline-none"
              />
            </div>

            {errorMsg && (
              <p className="rounded-xl border border-red-200 bg-red-50 px-3 py-2 text-xs font-semibold text-red-800">
                {errorMsg}
              </p>
            )}

            {bookingResult && bookingResult.corridorId === selected?.corridorId ? (
              <div className="space-y-1.5 rounded-xl border border-[#10B981]/40 bg-[#F2FBF7] p-4 text-xs text-[#0F2336]">
                <div className="flex items-center gap-1.5 font-extrabold text-[#059669]">
                  <CheckCircle2 className="h-4 w-4 text-[#10B981]" />
                  <span>
                    {bookingResult.status === 'PENDING_OPS_CONCIERGE'
                      ? isEn
                        ? 'Submitted to Concierge Ops (MANUAL_CONCIERGE_PILOT)'
                        : 'Đã gửi Điều phối Ops xác nhận (MANUAL_CONCIERGE_PILOT)'
                      : isEn
                        ? 'Whole-Vehicle Charter Confirmed (AUTO_MATCH)'
                        : 'Đã khóa nguyên chuyến thành công (AUTO_MATCH)'}
                  </span>
                </div>
                <div className="font-mono text-[11px]">
                  ID: <strong>{bookingResult.emptyLegBookingId}</strong> · NĐ 158:{' '}
                  <strong>{bookingResult.contractRef}</strong>
                </div>
              </div>
            ) : (
              <button
                type="button"
                disabled={submitting}
                onClick={() => void handleBookWholeVehicle()}
                className="drivo-cta-gradient w-full rounded-full px-4 py-3 text-sm font-bold text-white shadow-md disabled:opacity-50"
              >
                {submitting
                  ? isEn
                    ? 'Booking Whole-Vehicle Charter...'
                    : 'Đang khóa nguyên chuyến...'
                  : isEn
                    ? `Book Whole Vehicle (${formatVnd(selected?.emptyLegAllInVnd ?? 0)})`
                    : `Đặt nguyên chuyến Empty-Leg (${formatVnd(selected?.emptyLegAllInVnd ?? 0)})`}
              </button>
            )}
          </div>
        </aside>
      </div>
    </div>
  );
}
