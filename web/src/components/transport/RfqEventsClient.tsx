'use client';

import { useEffect, useState } from 'react';
import {
  BadgeCheck,
  CheckCircle2,
  Clock,
  Gavel,
  MapPin,
  Plus,
  Send,
  ShieldCheck,
  Trash2,
} from 'lucide-react';
import { useLocale } from '@/components/i18n/LocaleProvider';
import { formatVietnamDate, formatVnd } from '@/lib/format';
import {
  fetchRfqEvents,
  selectRfqBidAndConvertTgtt,
  submitEventRfq,
} from '@/lib/v20-api';
import { OFFLINE_PREVIEW_RFQS } from '@/lib/v20-preview';
import type { CityCode, RfqBidItem, RfqEventRecord, RfqEventType } from '@/lib/types';

function formatCountdown(expiresAtIso: string, nowMs: number): string {
  const diffSec = Math.max(0, Math.floor((new Date(expiresAtIso).getTime() - nowMs) / 1000));
  const mins = Math.floor(diffSec / 60);
  const secs = diffSec % 60;
  return `${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`;
}

export function RfqEventsClient() {
  const { locale } = useLocale();
  const isEn = locale === 'en';

  const [rfqs, setRfqs] = useState<RfqEventRecord[]>(OFFLINE_PREVIEW_RFQS);
  const [activeRfqId, setActiveRfqId] = useState<string>(OFFLINE_PREVIEW_RFQS[0]?.rfqId ?? '');
  const [nowMs, setNowMs] = useState<number>(() => Date.now());

  // Form state
  const [eventType, setEventType] = useState<RfqEventType>('WEDDING_CONVOY');
  const [cityCode, setCityCode] = useState<CityCode>('SGN');
  const [title, setTitle] = useState<string>(
    'Đoàn xe Lễ cưới & Đưa đón gia đình hai họ Quận 1 — Thủ Đức',
  );
  const [eventDate, setEventDate] = useState<string>('2026-12-22');
  const [durationDays, setDurationDays] = useState<number>(1);
  const [vehicleCount, setVehicleCount] = useState<number>(3);
  const [passengerCount, setPassengerCount] = useState<number>(22);
  const [stops, setStops] = useState<string[]>([
    'Nhà riêng Thảo Điền, TP. Thủ Đức',
    'Khách sạn Caravelle, Quận 1',
    'Trung tâm Tiệc cưới GEM Center',
  ]);
  const [requireVatInvoice, setRequireVatInvoice] = useState<boolean>(true);
  const [submittingRfq, setSubmittingRfq] = useState<boolean>(false);

  const [awardResult, setAwardResult] = useState<{
    rfqId: string;
    winningBidId: string;
    bookingCode: string;
    contractRef: string;
    tgttPaymentRef: string;
    enterpriseName: string;
    amountVnd: number;
  } | null>(null);
  const [awardingBidId, setAwardingBidId] = useState<string | null>(null);

  useEffect(() => {
    void fetchRfqEvents().then((res) => {
      if (res.data.length > 0) setRfqs(res.data);
    });
  }, []);

  useEffect(() => {
    const id = setInterval(() => setNowMs(Date.now()), 1000);
    return () => clearInterval(id);
  }, []);

  const activeRfq = rfqs.find((r) => r.rfqId === activeRfqId) ?? rfqs[0];

  const handleSubmitRfq = async () => {
    const cleanedStops = stops.map((s) => s.trim()).filter(Boolean);
    if (!title.trim() || cleanedStops.length < 2) return;
    setSubmittingRfq(true);
    const res = await submitEventRfq({
      eventType,
      cityCode,
      title: title.trim(),
      eventDate,
      durationDays,
      vehicleCount,
      passengerCount,
      stops: cleanedStops,
      requireVatInvoice,
    });
    setRfqs((prev) => [res.data, ...prev]);
    setActiveRfqId(res.data.rfqId);
    setAwardResult(null);
    setSubmittingRfq(false);
  };

  const handleSelectBid = async (rfq: RfqEventRecord, bid: RfqBidItem) => {
    setAwardingBidId(bid.bidId);
    const res = await selectRfqBidAndConvertTgtt({
      rfqId: rfq.rfqId,
      bidId: bid.bidId,
      passengers: [
        { fullName: 'Trưởng đoàn Sự kiện (Danh sách đính kèm)' },
        { fullName: 'Đại diện Tổ chức / Gia đình' },
      ],
    });
    setRfqs((prev) =>
      prev.map((item) =>
        item.rfqId === rfq.rfqId
          ? {
              ...item,
              status: 'AWARDED_TGTT',
              bids: item.bids.map((b) => ({
                ...b,
                status: b.bidId === bid.bidId ? 'AWARDED' : 'EXPIRED',
              })),
            }
          : item,
      ),
    );
    setAwardResult({
      rfqId: res.data.rfqId,
      winningBidId: res.data.winningBidId,
      bookingCode: res.data.bookingCode,
      contractRef: res.data.contractRef,
      tgttPaymentRef: res.data.tgttPaymentRef,
      enterpriseName: bid.enterpriseName,
      amountVnd: bid.allInBidVnd,
    });
    setAwardingBidId(null);
  };

  return (
    <div className="space-y-8">
      {/* Emerald ND 158/2024 Yellow-Plate RFQ Compliance Header Banner */}
      <section className="rounded-2xl border border-[#10B981]/40 bg-gradient-to-r from-[#F2FBF7] via-white to-[#E4F5F8] p-6 shadow-sm">
        <div className="flex flex-wrap items-center gap-2">
          <span className="inline-flex items-center gap-1.5 rounded-full bg-[#059669] px-3.5 py-1 text-xs font-extrabold text-white shadow-sm">
            <ShieldCheck className="h-3.5 w-3.5" />
            <span>{isEn ? 'DECREE 158/2024 COMPLIANCE' : 'TUÂN THỦ NĐ 158/2024/NĐ-CP'}</span>
          </span>
          <span className="inline-flex items-center gap-1.5 rounded-full bg-[#00A9C6] px-3 py-1 text-xs font-bold text-white">
            <Gavel className="h-3.5 w-3.5" />
            <span>
              {isEn
                ? 'MULTI-STOP · WEDDING · CORPORATE EVENT RFQ'
                : 'ĐẤU GIÁ HÀNH TRÌNH ĐA ĐIỂM · ĐÁM CƯỚI · SỰ KIỆN (RFQ)'}
            </span>
          </span>
          <span className="rounded border-2 border-[#0F2336] bg-amber-400 px-2.5 py-0.5 font-mono text-[11px] font-extrabold text-[#0F2336]">
            YELLOW-PLATE PARTNERS ONLY
          </span>
        </div>

        <h1 className="mt-3 text-2xl font-extrabold tracking-tight text-[#0F2336] sm:text-3xl">
          {isEn
            ? 'Request All-in Yellow-Plate Bids & Convert to TGTT in 1 Click'
            : 'Gửi yêu cầu RFQ & So sánh Báo giá All-in từ Đối tác Biển Vàng'}
        </h1>
        <p className="mt-2 max-w-3xl text-xs leading-relaxed text-slate-600 sm:text-sm">
          {isEn
            ? 'Only licensed Transport Enterprises with valid GPKD, yellow plates, and Contract Badges can bid. Compare transparent All-in quotes with live TTL countdowns and convert your winning bid directly into a TGTT booking.'
            : 'Chỉ các Doanh nghiệp / HTX vận tải đủ GPKD, xe biển vàng và Phù hiệu xe hợp đồng còn hạn được gửi báo giá All-in. So sánh song song kèm đồng hồ TTL và chuyển đổi 1 chạm sang thanh toán TGTT.'}
        </p>
      </section>

      <div className="grid gap-6 lg:grid-cols-12">
        {/* Left 5 Columns: Submit New Multi-Stop / Event RFQ Form */}
        <section className="space-y-4 rounded-2xl border border-[#E2E8F0] bg-white p-5 shadow-sm lg:col-span-5">
          <h2 className="text-base font-extrabold text-[#0F2336]">
            {isEn
              ? '1. Submit New Event / Multi-Stop RFQ'
              : '1. Tạo yêu cầu Báo giá Sự kiện (RFQ)'}
          </h2>

          <div className="grid grid-cols-2 gap-3 text-xs">
            <div>
              <label className="mb-1 block font-bold text-[#0F2336]">
                {isEn ? 'Event Type' : 'Loại hành trình'}
              </label>
              <select
                value={eventType}
                onChange={(e) => setEventType(e.target.value as RfqEventType)}
                className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-2.5 py-2 font-semibold text-[#0F2336] focus:border-[#00A9C6] focus:bg-white focus:outline-none"
              >
                <option value="WEDDING_CONVOY">
                  {isEn ? 'Wedding Convoy' : 'Đoàn xe Đám cưới'}
                </option>
                <option value="CORPORATE_SUMMIT">
                  {isEn ? 'Corporate Summit / MICE' : 'Hội nghị / Sự kiện DN'}
                </option>
                <option value="MULTI_STOP_ROADSHOW">
                  {isEn ? 'Multi-Stop Roadshow' : 'Hành trình Đa điểm'}
                </option>
                <option value="AIRPORT_VIP_DELEGATION">
                  {isEn ? 'Airport VIP Delegation' : 'Đưa đón Đoàn VIP Sân bay'}
                </option>
              </select>
            </div>

            <div>
              <label className="mb-1 block font-bold text-[#0F2336]">
                {isEn ? 'City Hub' : 'Thành phố'}
              </label>
              <select
                value={cityCode}
                onChange={(e) => setCityCode(e.target.value as CityCode)}
                className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-2.5 py-2 font-semibold text-[#0F2336] focus:border-[#00A9C6] focus:bg-white focus:outline-none"
              >
                <option value="SGN">TP.HCM (SGN)</option>
                <option value="HAN">Hà Nội (HAN)</option>
                <option value="DAD">Đà Nẵng (DAD)</option>
                <option value="CXR">Nha Trang (CXR)</option>
                <option value="PQC">Phú Quốc (PQC)</option>
              </select>
            </div>
          </div>

          <div className="text-xs">
            <label className="mb-1 block font-bold text-[#0F2336]">
              {isEn ? 'Event Title & Fleet Requirement' : 'Tiêu đề sự kiện & Yêu cầu đoàn xe'}
            </label>
            <input
              type="text"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-3 py-2 text-[#0F2336] focus:border-[#00A9C6] focus:bg-white focus:outline-none"
            />
          </div>

          <div className="grid grid-cols-3 gap-2.5 text-xs">
            <div>
              <label className="mb-1 block font-bold text-[#0F2336]">
                {isEn ? 'Start Date' : 'Ngày khởi hành'}
              </label>
              <input
                type="date"
                value={eventDate}
                onChange={(e) => setEventDate(e.target.value)}
                className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-2 py-1.5 font-mono text-[#0F2336]"
              />
            </div>
            <div>
              <label className="mb-1 block font-bold text-[#0F2336]">
                {isEn ? 'Vehicles' : 'Số lượng xe'}
              </label>
              <input
                type="number"
                min={1}
                max={20}
                value={vehicleCount}
                onChange={(e) => setVehicleCount(Number(e.target.value) || 1)}
                className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-2.5 py-1.5 font-mono text-[#0F2336]"
              />
            </div>
            <div>
              <label className="mb-1 block font-bold text-[#0F2336]">
                {isEn ? 'Passengers' : 'Số khách'}
              </label>
              <input
                type="number"
                min={2}
                max={200}
                value={passengerCount}
                onChange={(e) => setPassengerCount(Number(e.target.value) || 4)}
                className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-2.5 py-1.5 font-mono text-[#0F2336]"
              />
            </div>
          </div>

          <div className="grid grid-cols-2 gap-2.5 text-xs">
            <div>
              <label className="mb-1 block font-bold text-[#0F2336]">
                {isEn ? 'Duration (days)' : 'Số ngày phục vụ'}
              </label>
              <input
                type="number"
                min={1}
                max={14}
                value={durationDays}
                onChange={(e) => setDurationDays(Number(e.target.value) || 1)}
                className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-2.5 py-1.5 font-mono text-[#0F2336]"
              />
            </div>
            <label className="mt-5 flex cursor-pointer items-center gap-2 font-bold text-[#0F2336]">
              <input
                type="checkbox"
                checked={requireVatInvoice}
                onChange={(e) => setRequireVatInvoice(e.target.checked)}
                className="rounded border-slate-300 accent-[#00A9C6]"
              />
              <span>{isEn ? 'Require VAT e-Invoice' : 'Yêu cầu Hóa đơn GTGT'}</span>
            </label>
          </div>

          {/* Multi-stop Itinerary Builder */}
          <div className="space-y-2 rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-3 text-xs">
            <div className="flex items-center justify-between">
              <span className="inline-flex items-center gap-1 font-bold text-[#0F2336]">
                <MapPin className="h-3.5 w-3.5 text-[#00A9C6]" />
                <span>{isEn ? 'Multi-Stop Itinerary' : 'Lộ trình đa điểm'}</span>
              </span>
              <button
                type="button"
                onClick={() => setStops((prev) => [...prev, ''])}
                className="inline-flex items-center gap-1 rounded-full border border-[#00A9C6]/40 bg-white px-2.5 py-0.5 text-[11px] font-bold text-[#008BA3] transition hover:bg-[#E0F4F8]"
              >
                <Plus className="h-3 w-3" />
                <span>{isEn ? 'Add stop' : 'Thêm điểm'}</span>
              </button>
            </div>
            {stops.map((stop, idx) => (
              <div key={idx} className="flex items-center gap-1.5">
                <span className="flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-[#00A9C6] font-mono text-[10px] font-bold text-white">
                  {idx + 1}
                </span>
                <input
                  type="text"
                  value={stop}
                  onChange={(e) =>
                    setStops((prev) => prev.map((s, i) => (i === idx ? e.target.value : s)))
                  }
                  placeholder={isEn ? `Stop #${idx + 1}` : `Điểm dừng #${idx + 1}`}
                  className="flex-1 rounded-lg border border-[#E2E8F0] bg-white px-2.5 py-1.5 text-xs text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
                />
                {stops.length > 2 && (
                  <button
                    type="button"
                    onClick={() => setStops((prev) => prev.filter((_, i) => i !== idx))}
                    aria-label="Remove stop"
                    className="text-slate-400 hover:text-red-600"
                  >
                    <Trash2 className="h-3.5 w-3.5" />
                  </button>
                )}
              </div>
            ))}
          </div>

          <button
            type="button"
            disabled={submittingRfq}
            onClick={() => void handleSubmitRfq()}
            className="drivo-cta-gradient flex w-full items-center justify-center gap-2 rounded-full px-4 py-3 text-sm font-bold text-white shadow-md disabled:opacity-50"
          >
            <Send className="h-4 w-4" />
            <span>
              {submittingRfq
                ? isEn
                  ? 'Broadcasting RFQ to Yellow-Plate Partners...'
                  : 'Đang phát yêu cầu RFQ tới đối tác biển vàng...'
                : isEn
                  ? 'Submit RFQ & Receive All-in Bids'
                  : 'Gửi yêu cầu RFQ & Nhận báo giá All-in'}
            </span>
          </button>
        </section>

        {/* Right 7 Columns: Side-by-Side Yellow-Plate Bid Comparator */}
        <section className="space-y-4 lg:col-span-7">
          {/* Active RFQ Switcher */}
          <div className="flex flex-wrap items-center gap-2">
            {rfqs.map((r) => (
              <button
                key={r.rfqId}
                type="button"
                onClick={() => setActiveRfqId(r.rfqId)}
                className={`rounded-xl border px-3 py-2 text-left text-xs transition ${
                  activeRfq?.rfqId === r.rfqId
                    ? 'border-[#00A9C6] bg-[#E0F4F8] text-[#008BA3] shadow-sm'
                    : 'border-[#E2E8F0] bg-white text-[#0F2336] hover:border-[#00A9C6]/50'
                }`}
              >
                <div className="font-mono font-bold">{r.rfqId}</div>
                <div className="max-w-[200px] truncate text-[11px]">{r.title}</div>
              </button>
            ))}
          </div>

          {activeRfq && (
            <div className="space-y-4 rounded-2xl border border-[#E2E8F0] bg-white p-5 shadow-sm">
              <div className="flex flex-wrap items-start justify-between gap-2 border-b border-[#E2E8F0] pb-3">
                <div>
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="rounded-full bg-[#0F2336] px-2.5 py-0.5 font-mono text-[10px] font-bold text-white">
                      {activeRfq.cityCode}
                    </span>
                    <span className="rounded-full bg-[#E0F4F8] px-2.5 py-0.5 text-[10px] font-bold text-[#008BA3]">
                      {activeRfq.vehicleCount} {isEn ? 'cars' : 'xe'} · {activeRfq.passengerCount}{' '}
                      {isEn ? 'pax' : 'khách'} · {activeRfq.durationDays}{' '}
                      {isEn ? 'day(s)' : 'ngày'}
                    </span>
                    <span className="rounded-full bg-[#F2FBF7] px-2.5 py-0.5 text-[10px] font-bold text-[#059669] ring-1 ring-[#10B981]/25">
                      {activeRfq.bids.length} {isEn ? 'Yellow-Plate Bids' : 'Báo giá biển vàng'}
                    </span>
                  </div>
                  <h2 className="mt-2 text-base font-extrabold text-[#0F2336]">
                    {activeRfq.title}
                  </h2>
                  <p className="mt-1 text-xs text-slate-500">{activeRfq.stops.join(' → ')}</p>
                </div>
              </div>

              {awardResult && awardResult.rfqId === activeRfq.rfqId && (
                <div className="rounded-xl border border-[#10B981]/40 bg-[#F2FBF7] p-4 text-xs text-[#0F2336]">
                  <div className="flex items-center gap-1.5 font-extrabold text-[#059669]">
                    <CheckCircle2 className="h-4 w-4 text-[#10B981]" />
                    <span>
                      {isEn
                        ? 'Winning Bid Converted to TGTT Booking & NĐ 158 Contract!'
                        : 'Đã chọn báo giá & Chuyển sang Đặt cọc TGTT + Hợp đồng NĐ 158!'}
                    </span>
                  </div>
                  <div className="mt-2 grid gap-1 font-mono text-[11px] sm:grid-cols-2">
                    <span>Partner: {awardResult.enterpriseName}</span>
                    <span>Total: {formatVnd(awardResult.amountVnd)}</span>
                    <span>Booking Code: {awardResult.bookingCode}</span>
                    <span>TGTT Ref: {awardResult.tgttPaymentRef}</span>
                  </div>
                </div>
              )}

              {/* Side-by-Side Bids Grid */}
              <div className="grid gap-4 md:grid-cols-2">
                {activeRfq.bids.map((bid) => {
                  const ttlText = formatCountdown(bid.ttlExpiresAt, nowMs);
                  const isAwarded = bid.status === 'AWARDED';
                  const isClosed = bid.status === 'EXPIRED';
                  return (
                    <article
                      key={bid.bidId}
                      className={`flex flex-col justify-between rounded-2xl border p-4 transition ${
                        isAwarded
                          ? 'border-[#10B981] bg-[#F2FBF7]/70 ring-2 ring-[#10B981]/25'
                          : isClosed
                            ? 'border-[#E2E8F0] bg-[#F8FAFC] opacity-65'
                            : 'border-[#E2E8F0] bg-white hover:border-[#00A9C6]'
                      }`}
                    >
                      <div className="space-y-3">
                        <div className="flex items-start justify-between gap-2">
                          <div>
                            <div className="inline-flex items-center gap-1 text-[10px] font-bold text-[#059669]">
                              <BadgeCheck className="h-3.5 w-3.5 text-[#10B981]" />
                              <span>{bid.transportLicenseNo}</span>
                            </div>
                            <h3 className="mt-1 text-sm font-extrabold text-[#0F2336]">
                              {bid.enterpriseName}
                            </h3>
                          </div>
                          <span className="inline-flex items-center gap-1 rounded-full bg-[#FEF3C7] px-2.5 py-1 font-mono text-[11px] font-extrabold text-[#92400E]">
                            <Clock className="h-3 w-3" />
                            <span>TTL {ttlText}</span>
                          </span>
                        </div>

                        <div className="flex flex-wrap gap-1">
                          {bid.yellowPlates.map((plate) => (
                            <span
                              key={plate}
                              className="rounded border border-[#0F2336] bg-amber-400 px-1.5 py-0.5 font-mono text-[10px] font-extrabold text-[#0F2336]"
                            >
                              {plate}
                            </span>
                          ))}
                        </div>

                        <div className="rounded-xl border border-[#00A9C6]/25 bg-[#E4F5F8]/55 p-3">
                          <div className="text-[10px] font-bold uppercase tracking-wide text-[#008BA3]">
                            {isEn ? 'All-in Quote Total' : 'Tổng báo giá All-in trọn gói'}
                          </div>
                          <div className="mt-0.5 font-mono text-xl font-extrabold text-[#008BA3]">
                            {formatVnd(bid.allInBidVnd)}
                          </div>
                          <div className="mt-1 text-[11px] text-slate-600">{bid.fleetSummary}</div>
                        </div>

                        <div className="space-y-1 text-[11px] text-slate-600">
                          <p>
                            <strong className="text-[#0F2336]">
                              {isEn ? 'Driver Shift Plan:' : 'Kế hoạch ca lái:'}
                            </strong>{' '}
                            {bid.driverShiftPlan}
                          </p>
                          <p>
                            <strong className="text-[#0F2336]">
                              {isEn ? 'Badge Expiry:' : 'Hạn Phù hiệu:'}
                            </strong>{' '}
                            {formatVietnamDate(bid.contractBadgeExpiresAt)} · ★ {bid.partnerScore}
                          </p>
                        </div>

                        <ul className="space-y-1 text-[11px] font-medium text-[#059669]">
                          {bid.inclusions.map((inc) => (
                            <li key={inc}>✓ {inc}</li>
                          ))}
                        </ul>
                        <ul className="space-y-0.5 text-[11px] text-slate-500">
                          {bid.exclusions.map((exc) => (
                            <li key={exc}>• {exc}</li>
                          ))}
                        </ul>
                      </div>

                      <div className="mt-4 border-t border-[#E2E8F0] pt-3">
                        <button
                          type="button"
                          disabled={
                            activeRfq.status === 'AWARDED_TGTT' || awardingBidId === bid.bidId
                          }
                          onClick={() => void handleSelectBid(activeRfq, bid)}
                          className={`w-full rounded-full px-3.5 py-2.5 text-xs font-bold transition ${
                            isAwarded
                              ? 'bg-[#059669] text-white'
                              : activeRfq.status === 'AWARDED_TGTT'
                                ? 'cursor-not-allowed bg-slate-200 text-slate-500'
                                : 'drivo-cta-gradient text-white shadow-sm disabled:cursor-not-allowed disabled:opacity-50'
                          }`}
                        >
                          {isAwarded
                            ? isEn
                              ? '✓ Awarded & Converted to TGTT'
                              : '✓ Đã chốt & Chuyển đặt TGTT'
                            : awardingBidId === bid.bidId
                              ? isEn
                                ? 'Converting to TGTT...'
                                : 'Đang khởi tạo lệnh TGTT...'
                              : isEn
                                ? '1-Click Select & Book via TGTT'
                                : 'Chọn báo giá & Đặt TGTT 1 chạm'}
                        </button>
                      </div>
                    </article>
                  );
                })}
              </div>
            </div>
          )}
        </section>
      </div>
    </div>
  );
}
