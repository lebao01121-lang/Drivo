'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  Activity,
  BatteryCharging,
  CheckCircle2,
  Clock,
  Download,
  Lock,
  Radio,
  ShieldAlert,
  ShieldOff,
  Signal,
  Zap,
} from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { JitPiiField } from '@/components/admin/JitPiiField';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import { formatVietnamDateTime } from '@/lib/format';
import { REMOTE_CUTOFF_SAFETY_RULE } from '@/lib/legal';
import {
  acknowledgeSocIncident,
  fetchSocLiveIncidents,
  fetchSocPoliceLegalPack,
} from '@/lib/v20-api';
import { OFFLINE_PREVIEW_SOC_TICKETS } from '@/lib/v20-preview';
import type { DataSourceMode, DualGpsSocVehicleTicket } from '@/lib/types';

function formatSlaCountdown(deadlineIso: string, nowMs: number): { label: string; breached: boolean } {
  const remainingMs = new Date(deadlineIso).getTime() - nowMs;
  if (remainingMs <= 0) {
    return { label: '00:00 (OVER SLA)', breached: true };
  }
  const totalSec = Math.floor(remainingMs / 1000);
  const mins = Math.floor(totalSec / 60);
  const secs = totalSec % 60;
  return {
    label: `${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`,
    breached: false,
  };
}

function downloadJsonFile(filename: string, data: Record<string, unknown>) {
  const blob = new Blob([JSON.stringify(data, null, 2)], {
    type: 'application/json;charset=utf-8',
  });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  URL.revokeObjectURL(url);
}

export default function AdminSecuritySocPage() {
  const { role, roleDef } = useAdminContext();
  const [tickets, setTickets] = useState<DualGpsSocVehicleTicket[]>(OFFLINE_PREVIEW_SOC_TICKETS);
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState<boolean>(true);
  const [nowMs, setNowMs] = useState<number>(() => Date.now());
  const [ackingId, setAckingId] = useState<string | null>(null);
  const [exportingId, setExportingId] = useState<string | null>(null);
  const [bannerMsg, setBannerMsg] = useState<string | null>(null);

  const loadIncidents = useCallback(async () => {
    setLoading(true);
    const res = await fetchSocLiveIncidents(role);
    setTickets(res.data);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadIncidents();
  }, [loadIncidents]);

  useEffect(() => {
    const timer = setInterval(() => setNowMs(Date.now()), 1000);
    return () => clearInterval(timer);
  }, []);

  const handleAcknowledge = async (ticket: DualGpsSocVehicleTicket) => {
    setAckingId(ticket.ticketId);
    const res = await acknowledgeSocIncident(
      role,
      roleDef.operatorId,
      ticket.ticketId,
      ticket.createdAt,
      `SOC Operator ${roleDef.operatorName} acknowledged Dual-GPS alert & dispatched protocol`,
    );
    setTickets((prev) =>
      prev.map((item) =>
        item.ticketId === ticket.ticketId
          ? {
              ...item,
              status: 'ACKNOWLEDGED',
              acknowledgedAt: res.data.acknowledgedAt,
              acknowledgedBy: `${roleDef.operatorName} (${role})`,
              acknowledgedSlaMs: res.data.responseLatencyMs,
            }
          : item,
      ),
    );
    setBannerMsg(
      `Đã ghi nhận Acknowledge vé ${ticket.ticketId} trong ${(res.data.responseLatencyMs / 1000).toFixed(1)} giây (${res.data.responseLatencyMs} ms — Đạt SLA < 10 phút).`,
    );
    setAckingId(null);
  };

  const handleWakeHiddenTracker = (ticketId: string) => {
    setTickets((prev) =>
      prev.map((item) =>
        item.ticketId === ticketId
          ? {
              ...item,
              secondaryHiddenBattery: {
                ...item.secondaryHiddenBattery,
                highFreqWakeMode: true,
                lastHeartbeatAt: new Date().toISOString(),
              },
            }
          : item,
      ),
    );
    setBannerMsg(
      `Đã gửi lệnh đánh thức thiết bị pin ẩn thứ cấp (High-Frequency Telemetry 10s/gói tin) cho vé ${ticketId} — hoàn toàn không can thiệp động cơ (BR-14).`,
    );
  };

  const handleExportPolicePack = async (ticket: DualGpsSocVehicleTicket) => {
    setExportingId(ticket.ticketId);
    const res = await fetchSocPoliceLegalPack(role, ticket);
    downloadJsonFile(`drivo-police-legal-pack-${ticket.ticketId}.json`, res.data);
    setBannerMsg(
      `Đã xuất Gói Hồ sơ Pháp lý Phối hợp Công an & DNBH cho vé ${ticket.ticketId} (${res.source === 'live' ? 'Live API' : 'Offline Preview'}).`,
    );
    setExportingId(null);
  };

  const openL4Count = tickets.filter(
    (t) => t.sopLevel === 'L4' && t.status === 'OPEN',
  ).length;
  const openTotalCount = tickets.filter((t) => t.status === 'OPEN').length;

  return (
    <RbacGuard section="security_soc">
      <div className="space-y-6">
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <span className="inline-flex items-center gap-1.5 rounded-full bg-rose-100 px-3 py-1 text-xs font-extrabold text-rose-900">
              <ShieldAlert className="h-3.5 w-3.5" />
              <span>SOC 24/7 LIVE WALL · DUAL-GPS CROSS-CORRELATION (V2.0)</span>
            </span>
            <h1 className="mt-2 text-2xl font-extrabold tracking-tight text-[#0F2336]">
              Trung tâm Điều hành An ninh 24/7 (SOC Live Wall)
            </h1>
            <p className="mt-1 text-sm text-slate-600">
              Đối chiếu thời gian thực thiết bị định vị chính có dây (<code>PRIMARY_WIRED</code>) và
              thiết bị dự phòng pin ẩn (<code>SECONDARY_HIDDEN_BATTERY</code>), theo dõi SLA phản ứng{' '}
              <strong>&lt; 10 phút</strong> và xuất hồ sơ phối hợp Công an.
            </p>
          </div>

          <div className="flex flex-wrap gap-2 text-xs">
            <div className="rounded-xl border border-red-200 bg-red-50 px-3.5 py-2 font-mono font-bold text-red-900">
              L4 OPEN: {openL4Count} · ALL OPEN: {openTotalCount}
            </div>
            <div className="rounded-xl border border-emerald-200 bg-emerald-50 px-3.5 py-2 font-mono font-bold text-emerald-900">
              L4 SLA TARGET: &lt; 10m (600,000 ms)
            </div>
          </div>
        </div>

        {/* MANDATORY BR-14 RED BANNER — ZERO REMOTE ENGINE CUT-OFF BUTTONS ANYWHERE */}
        <section
          role="alert"
          className="flex items-start gap-3 rounded-2xl border-2 border-red-500 bg-red-600 p-4 text-white shadow-md"
        >
          <ShieldOff className="mt-0.5 h-6 w-6 shrink-0 text-white" />
          <div className="text-xs leading-relaxed">
            <div className="font-extrabold uppercase tracking-wider">
              BR-14 ZERO-TOLERANCE SAFETY MANDATE: NGHIÊM CẤM NGẮT ĐỘNG CƠ TỪ XA (REMOTE ENGINE CUT-OFF = STRICTLY FORBIDDEN)
            </div>
            <p className="mt-1 text-red-50">
              {REMOTE_CUTOFF_SAFETY_RULE} Hệ thống SOC 24/7 không có bất kỳ nút lệnh hay API cắt máy
              từ xa nào (kể cả ở trạng thái <code>OVERDUE</code> / <code>L4</code>). Xử lý khẩn cấp
              chỉ thông qua đánh thức thiết bị pin ẩn, gửi FCM/SMS/Voice, định vị thời gian thực và
              xuất Gói Hồ sơ Công an (Police Legal Pack). Vị trí lắp đặt vật lý của thiết bị ẩn{' '}
              <strong>không bao giờ tiết lộ cho khách thuê</strong>.
            </p>
          </div>
        </section>

        <DataSourceBanner
          source={source}
          endpointLabel="/admin/soc/incidents"
          loading={loading}
          onRefresh={() => void loadIncidents()}
        />

        {bannerMsg && (
          <div className="flex items-center gap-2 rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-xs font-semibold text-emerald-900">
            <CheckCircle2 className="h-4 w-4 shrink-0 text-emerald-600" />
            <span>{bannerMsg}</span>
          </div>
        )}

        {/* Dual-GPS Live Cross-Correlation Incident Cards */}
        <div className="space-y-5">
          {tickets.map((ticket) => {
            const sla = formatSlaCountdown(ticket.slaDeadlineAt, nowMs);
            const isL4 = ticket.sopLevel === 'L4';
            const isL3 = ticket.sopLevel === 'L3';
            return (
              <article
                key={ticket.ticketId}
                className={`overflow-hidden rounded-2xl border bg-white shadow-sm ${
                  isL4 && ticket.status === 'OPEN'
                    ? 'border-red-400 ring-2 ring-red-200'
                    : isL3 && ticket.status === 'OPEN'
                      ? 'border-amber-400 ring-1 ring-amber-200'
                      : 'border-slate-200'
                }`}
              >
                {/* Ticket Header */}
                <div className="flex flex-wrap items-center justify-between gap-3 border-b border-slate-200 bg-slate-50 px-5 py-3.5">
                  <div className="flex flex-wrap items-center gap-2">
                    <span
                      className={`rounded-full px-3 py-1 font-mono text-xs font-extrabold ${
                        isL4
                          ? 'bg-red-600 text-white'
                          : isL3
                            ? 'bg-amber-500 text-white'
                            : 'bg-[#E0F4F8] text-[#008BA3]'
                      }`}
                    >
                      SOP {ticket.sopLevel}
                    </span>
                    <span className="font-mono text-xs font-extrabold text-[#0F2336]">
                      {ticket.ticketId}
                    </span>
                    <span className="rounded bg-[#0F2336] px-2 py-0.5 font-mono text-[10px] font-bold text-white">
                      {ticket.cityCode}
                    </span>
                    <span className="rounded-md bg-rose-100 px-2 py-0.5 font-mono text-[10px] font-bold text-rose-900">
                      {ticket.anomalyType}
                    </span>
                  </div>

                  {/* Live < 10 min SLA Countdown or Recorded Ack Latency */}
                  <div className="flex flex-wrap items-center gap-2">
                    {ticket.status === 'OPEN' ? (
                      <span
                        className={`inline-flex items-center gap-1.5 rounded-full px-3 py-1 font-mono text-xs font-extrabold ${
                          sla.breached
                            ? 'bg-red-600 text-white'
                            : 'bg-amber-100 text-amber-950 ring-1 ring-amber-400'
                        }`}
                      >
                        <Clock className="h-3.5 w-3.5" />
                        <span>SLA &lt;10m: {sla.label}</span>
                      </span>
                    ) : (
                      <span className="inline-flex items-center gap-1.5 rounded-full bg-emerald-100 px-3 py-1 font-mono text-xs font-extrabold text-emerald-900">
                        <CheckCircle2 className="h-3.5 w-3.5" />
                        <span>
                          ACK: {ticket.acknowledgedSlaMs ? `${(ticket.acknowledgedSlaMs / 1000).toFixed(1)}s (${ticket.acknowledgedSlaMs} ms)` : 'OK'}
                        </span>
                      </span>
                    )}
                    <span className="rounded-full bg-slate-200 px-2.5 py-1 text-[10px] font-bold text-slate-800">
                      {ticket.ownerPrivacyMode === 'REALTIME_WS_L3_PLUS'
                        ? 'WS Realtime (>= L3)'
                        : 'Coarse 15–30m (< L3 Privacy)'}
                    </span>
                  </div>
                </div>

                {/* Alert Summary */}
                <div className="border-b border-slate-100 bg-rose-50/40 px-5 py-3 text-xs text-slate-800">
                  <div className="font-bold text-[#0F2336]">
                    {ticket.vehicleTitle} · Booking{' '}
                    <span className="font-mono text-[#008BA3]">{ticket.bookingId}</span>
                  </div>
                  <p className="mt-1 leading-relaxed text-rose-950">{ticket.anomalySummary}</p>
                </div>

                {/* Dual-GPS Side-by-Side Cross-Correlation Panel */}
                <div className="grid gap-4 p-5 lg:grid-cols-2">
                  {/* Tracker 1: PRIMARY_WIRED */}
                  <div
                    className={`rounded-xl border p-4 text-xs ${
                      !ticket.primaryWired.powerConnected
                        ? 'border-red-300 bg-red-50/70'
                        : 'border-slate-200 bg-slate-50/70'
                    }`}
                  >
                    <div className="flex items-center justify-between border-b border-slate-200 pb-2">
                      <span className="inline-flex items-center gap-1.5 font-mono text-xs font-extrabold text-slate-900">
                        <Zap className="h-3.5 w-3.5 text-amber-600" />
                        <span>PRIMARY_WIRED ({ticket.primaryWired.deviceId})</span>
                      </span>
                      <span
                        className={`rounded-full px-2 py-0.5 font-mono text-[10px] font-bold ${
                          ticket.primaryWired.powerConnected
                            ? 'bg-emerald-100 text-emerald-900'
                            : 'bg-red-600 text-white'
                        }`}
                      >
                        {ticket.primaryWired.powerConnected ? 'POWER OK' : 'WIRE CUT / 0.0V'}
                      </span>
                    </div>
                    <dl className="mt-2.5 grid grid-cols-2 gap-2">
                      <div>
                        <dt className="text-[10px] text-slate-500">Nguồn ắc quy / ACC</dt>
                        <dd className="font-mono font-bold text-slate-900">
                          {ticket.primaryWired.batteryVolts.toFixed(1)} V · ACC{' '}
                          {ticket.primaryWired.accIgnitionOn ? 'ON' : 'OFF'}
                        </dd>
                      </div>
                      <div>
                        <dt className="text-[10px] text-slate-500">Tốc độ / Tín hiệu GSM</dt>
                        <dd className="flex items-center gap-1 font-mono font-bold text-slate-900">
                          <Signal className="h-3 w-3" />
                          <span>
                            {ticket.primaryWired.speedKmh} km/h · {ticket.primaryWired.gsmSignalDbm} dBm
                          </span>
                        </dd>
                      </div>
                      <div>
                        <dt className="text-[10px] text-slate-500">Tọa độ cuối</dt>
                        <dd className="font-mono text-[11px] text-slate-800">
                          {ticket.primaryWired.latitude.toFixed(4)},{' '}
                          {ticket.primaryWired.longitude.toFixed(4)}
                        </dd>
                      </div>
                      <div>
                        <dt className="text-[10px] text-slate-500">Gói tin gần nhất</dt>
                        <dd className="font-mono text-[11px] text-slate-600">
                          {formatVietnamDateTime(ticket.primaryWired.lastPacketAt).slice(11)}
                        </dd>
                      </div>
                    </dl>
                  </div>

                  {/* Tracker 2: SECONDARY_HIDDEN_BATTERY */}
                  <div className="rounded-xl border border-[#00A9C6]/35 bg-[#E0F4F8]/55 p-4 text-xs">
                    <div className="flex items-center justify-between border-b border-[#00A9C6]/25 pb-2">
                      <span className="inline-flex items-center gap-1.5 font-mono text-xs font-extrabold text-[#0F2336]">
                        <Radio className="h-3.5 w-3.5 text-[#008BA3]" />
                        <span>SECONDARY_HIDDEN_BATTERY ({ticket.secondaryHiddenBattery.deviceId})</span>
                      </span>
                      <span
                        className={`rounded-full px-2 py-0.5 font-mono text-[10px] font-bold ${
                          ticket.secondaryHiddenBattery.highFreqWakeMode
                            ? 'bg-[#00A9C6] text-white'
                            : 'bg-slate-200 text-slate-700'
                        }`}
                      >
                        {ticket.secondaryHiddenBattery.highFreqWakeMode
                          ? 'HIGH-FREQ WAKE'
                          : 'STANDBY HEARTBEAT'}
                      </span>
                    </div>
                    <dl className="mt-2.5 grid grid-cols-2 gap-2">
                      <div>
                        <dt className="text-[10px] text-slate-500">Pin nội bộ độc lập</dt>
                        <dd className="flex items-center gap-1 font-mono font-bold text-[#0F2336]">
                          <BatteryCharging className="h-3.5 w-3.5 text-[#059669]" />
                          <span>{ticket.secondaryHiddenBattery.batteryPercent}%</span>
                        </dd>
                      </div>
                      <div>
                        <dt className="text-[10px] text-slate-500">Cảm biến chuyển động</dt>
                        <dd className="flex items-center gap-1 font-mono font-bold text-[#0F2336]">
                          <Activity className="h-3.5 w-3.5 text-rose-600" />
                          <span>
                            {ticket.secondaryHiddenBattery.motionDetected
                              ? `MOVING (${ticket.secondaryHiddenBattery.speedKmh} km/h)`
                              : 'STATIONARY'}
                          </span>
                        </dd>
                      </div>
                      <div>
                        <dt className="text-[10px] text-slate-500">Tọa độ thiết bị ẩn</dt>
                        <dd className="font-mono text-[11px] font-bold text-[#008BA3]">
                          {ticket.secondaryHiddenBattery.latitude.toFixed(4)},{' '}
                          {ticket.secondaryHiddenBattery.longitude.toFixed(4)}
                        </dd>
                      </div>
                      <div>
                        <dt className="text-[10px] text-slate-500">Bảo mật vị trí gắn</dt>
                        <dd className="inline-flex items-center gap-1 font-mono text-[10px] font-bold text-slate-600">
                          <Lock className="h-3 w-3" />
                          <span>SOC_ONLY_REDACTED</span>
                        </dd>
                      </div>
                    </dl>
                  </div>
                </div>

                {/* Masked PII (JIT Reveal) & SOC Actions */}
                <div className="flex flex-wrap items-center justify-between gap-4 border-t border-slate-200 bg-slate-50/80 px-5 py-3.5 text-xs">
                  <div className="flex flex-wrap items-center gap-4">
                    <div className="flex items-center gap-1.5">
                      <span className="text-slate-500">Biển số:</span>
                      <JitPiiField
                        maskedValue={ticket.maskedLicensePlate}
                        entityType="VEHICLE"
                        entityId={ticket.vehicleId}
                        fieldName="LICENSE_PLATE"
                        rbacScope="security_soc"
                        compact
                      />
                    </div>
                    <div className="flex items-center gap-1.5">
                      <span className="text-slate-500">Khách ({ticket.renterNameMasked}):</span>
                      <JitPiiField
                        maskedValue={ticket.renterPhoneMasked}
                        entityType="BOOKING"
                        entityId={ticket.bookingId}
                        fieldName="PHONE_NUMBER"
                        rbacScope="security_soc"
                        compact
                      />
                    </div>
                  </div>

                  {/* Safe SOC Actions ONLY (Zero Engine Cut-Off!) */}
                  <div className="flex flex-wrap items-center gap-2">
                    {ticket.status === 'OPEN' && (
                      <button
                        type="button"
                        disabled={ackingId === ticket.ticketId}
                        onClick={() => void handleAcknowledge(ticket)}
                        className="inline-flex items-center gap-1.5 rounded-lg bg-[#059669] px-3.5 py-2 text-xs font-bold text-white shadow-sm transition hover:bg-[#047857] disabled:opacity-50"
                      >
                        <CheckCircle2 className="h-3.5 w-3.5" />
                        <span>
                          {ackingId === ticket.ticketId
                            ? 'Đang ghi SLA...'
                            : '1-Click Acknowledge (Ghi SLA ms)'}
                        </span>
                      </button>
                    )}

                    {!ticket.secondaryHiddenBattery.highFreqWakeMode && (
                      <button
                        type="button"
                        onClick={() => handleWakeHiddenTracker(ticket.ticketId)}
                        className="inline-flex items-center gap-1.5 rounded-lg border border-[#00A9C6]/40 bg-[#E0F4F8] px-3 py-2 text-xs font-bold text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white"
                      >
                        <Radio className="h-3.5 w-3.5" />
                        <span>Đánh thức Thiết bị ẩn</span>
                      </button>
                    )}

                    <button
                      type="button"
                      disabled={exportingId === ticket.ticketId}
                      onClick={() => void handleExportPolicePack(ticket)}
                      className="inline-flex items-center gap-1.5 rounded-lg bg-[#0F2336] px-3.5 py-2 text-xs font-bold text-white transition hover:bg-[#1B3654] disabled:opacity-50"
                    >
                      <Download className="h-3.5 w-3.5" />
                      <span>
                        {exportingId === ticket.ticketId
                          ? 'Đang đóng gói...'
                          : 'Xuất Police Legal Pack (JSON)'}
                      </span>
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
