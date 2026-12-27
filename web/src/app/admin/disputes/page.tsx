'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  AlertOctagon,
  AlertTriangle,
  Camera,
  CheckCircle2,
  Clock,
  Download,
  FileCheck2,
  Fingerprint,
  Gavel,
  Lock,
  MapPin,
  PhoneCall,
  ShieldAlert,
  Siren,
  X,
} from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { JitPiiField } from '@/components/admin/JitPiiField';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import {
  fetchDisputesAndSos,
  fetchPoliceEvidencePack,
  resolveDisputeCase,
} from '@/lib/api-client';
import { formatPercent, formatVietnamDate, formatVietnamDateTime, formatVnd } from '@/lib/format';
import { REMOTE_CUTOFF_SAFETY_RULE } from '@/lib/legal';
import { computeLossOfUseCapped } from '@/lib/offline-preview';
import type {
  DataSourceMode,
  DisputeCase,
  EscalationLevel,
  SosAlertItem,
  TrafficFineCase,
  WormEvidenceItem,
} from '@/lib/types';

const ESCALATION_META: Record<
  EscalationLevel,
  { label: string; badgeClass: string; next: EscalationLevel | null }
> = {
  L1: {
    label: 'L1 — T+30p Nhắc tự động & liên hệ đầu mối',
    badgeClass: 'bg-[#E0F4F8] text-[#008BA3]',
    next: 'L2',
  },
  L2: {
    label: 'L2 — T+2h OVERDUE Mất liên hệ / Điều phối cứu hộ',
    badgeClass: 'bg-amber-100 text-amber-900',
    next: 'L3',
  },
  L3: {
    label: 'L3 — T+6h Trích xuất hồ sơ pháp lý & cảnh báo cao',
    badgeClass: 'bg-orange-100 text-orange-900',
    next: 'L4',
  },
  L4: {
    label: 'L4 — T+24h SOP Nghi chiếm đoạt / Phối hợp cơ quan chức năng',
    badgeClass: 'bg-red-100 text-red-900',
    next: null,
  },
};

function groupEvidencePairs(items: WormEvidenceItem[]) {
  const byCode = new Map<
    string,
    { code: string; label: string; checkIn?: WormEvidenceItem; checkOut?: WormEvidenceItem }
  >();
  for (const item of items) {
    const existing = byCode.get(item.checkpointCode) ?? {
      code: item.checkpointCode,
      label: item.checkpointLabel,
    };
    if (item.stage === 'CHECK_IN') existing.checkIn = item;
    else existing.checkOut = item;
    byCode.set(item.checkpointCode, existing);
  }
  return Array.from(byCode.values());
}

function downloadJsonFile(filename: string, data: unknown) {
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

function EvidenceCard({
  ev,
  placeholderLabel,
}: {
  ev?: WormEvidenceItem;
  placeholderLabel: string;
}) {
  if (!ev) {
    return (
      <div className="flex items-center justify-center rounded-xl border border-dashed border-slate-300 bg-slate-50 p-4 text-xs text-slate-400">
        {placeholderLabel}
      </div>
    );
  }

  return (
    <div
      className={`rounded-xl border p-3.5 text-xs ${
        ev.isMockedGps
          ? 'border-red-300 bg-red-50/60'
          : ev.damageFlag
            ? 'border-amber-300 bg-amber-50/40'
            : 'border-slate-200 bg-slate-50/70'
      }`}
    >
      <div className="flex items-center justify-between gap-2">
        <span
          className={`rounded px-2 py-0.5 font-mono text-[10px] font-bold ${
            ev.stage === 'CHECK_IN'
              ? 'bg-[#F2FBF7] text-[#059669]'
              : 'bg-[#E0F4F8] text-[#008BA3]'
          }`}
        >
          {ev.stage}
        </span>

        <div className="flex items-center gap-1.5">
          {ev.wormProtected && (
            <span className="inline-flex items-center gap-0.5 rounded bg-[#0F2336] px-1.5 py-0.5 font-mono text-[10px] font-semibold text-white">
              <Lock className="h-2.5 w-2.5" />
              WORM
            </span>
          )}
          <span
            className={`inline-flex items-center gap-0.5 rounded px-1.5 py-0.5 font-mono text-[10px] font-bold ${
              ev.isMockedGps ? 'bg-red-600 text-white' : 'bg-emerald-100 text-emerald-800'
            }`}
          >
            <MapPin className="h-2.5 w-2.5" />
            {ev.isMockedGps ? 'isMocked: TRUE' : 'GPS thật'}
          </span>
        </div>
      </div>

      <div className="mt-2 rounded-lg border border-slate-200 bg-slate-900/95 p-3 font-mono text-[11px] text-slate-200">
        <div className="flex items-center justify-between text-[10px] text-emerald-300">
          <span>WATERMARK ISOLATE · {ev.mediaId}</span>
          <span>
            {ev.gpsLat.toFixed(5)}, {ev.gpsLng.toFixed(5)}
          </span>
        </div>
        <div className="mt-1.5 flex items-center gap-1.5 text-[10px] text-slate-300">
          <Clock className="h-3 w-3 shrink-0 text-slate-400" />
          <span>Server TS: {formatVietnamDateTime(ev.serverTimestamp)}</span>
        </div>
        <div className="mt-1 flex items-start gap-1.5 break-all text-[10px] text-slate-400">
          <Fingerprint className="mt-0.5 h-3 w-3 shrink-0 text-amber-300" />
          <span>SHA-256: {ev.sha256Hash}</span>
        </div>
        {(ev.odoReadingKm !== undefined || ev.evSocPercent !== undefined) && (
          <div className="mt-2 flex flex-wrap gap-2 border-t border-slate-700 pt-2 text-[11px] text-white">
            {ev.odoReadingKm !== undefined && (
              <span>ODO: {ev.odoReadingKm.toLocaleString('vi-VN')} km</span>
            )}
            {ev.fuelBars && <span>Nhiên liệu: {ev.fuelBars}</span>}
            {ev.evSocPercent !== undefined && <span>Pin EV: {ev.evSocPercent}% SoC</span>}
          </div>
        )}
      </div>

      {ev.damageNote && (
        <p className="mt-2 rounded-lg bg-white/90 px-2.5 py-1.5 text-[11px] font-medium text-slate-800 ring-1 ring-slate-200">
          {ev.damageNote}
        </p>
      )}
    </div>
  );
}

export default function AdminDisputesPage() {
  const { role, configs } = useAdminContext();
  const [activeTab, setActiveTab] = useState<'disputes' | 'sos' | 'fines'>('disputes');
  const [disputes, setDisputes] = useState<DisputeCase[]>([]);
  const [sosAlerts, setSosAlerts] = useState<SosAlertItem[]>([]);
  const [trafficFines, setTrafficFines] = useState<TrafficFineCase[]>([]);
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState(true);
  const [allocationById, setAllocationById] = useState<Record<string, string>>({});
  const [downtimeDaysById, setDowntimeDaysById] = useState<Record<string, number>>({});
  const [selectedFineDossier, setSelectedFineDossier] = useState<TrafficFineCase | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);

  const loadData = useCallback(async () => {
    setLoading(true);
    const res = await fetchDisputesAndSos(role);
    setDisputes(res.data.disputes);
    setSosAlerts(res.data.sosAlerts);
    setTrafficFines(res.data.trafficFines);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadData();
  }, [loadData]);

  async function handleResolveDispute(item: DisputeCase) {
    const downtimeDays = downtimeDaysById[item.disputeId] ?? item.estimatedDowntimeDays;
    const lou = computeLossOfUseCapped(item.dailyBaseRateVnd, downtimeDays, configs);
    const rawDamage = Number(allocationById[item.disputeId] ?? item.claimedAmountVnd) || 0;
    const totalAward = Math.max(0, Math.min(item.frozenDepositVnd, Math.round(rawDamage + lou.finalVnd)));
    const renterRefund = Math.max(0, item.frozenDepositVnd - totalAward);
    const note = `Thiệt hại ${formatVnd(rawDamage)} + Loss of Use (${lou.effectiveDays} ngày có trần) ${formatVnd(lou.finalVnd)} = Chủ xe ${formatVnd(totalAward)} · Hoàn khách qua TGTT ${formatVnd(renterRefund)}`;

    const res = await resolveDisputeCase(role, item.disputeId, totalAward, note, lou.effectiveDays);

    setDisputes((prev) =>
      prev.map((d) =>
        d.disputeId === item.disputeId
          ? {
              ...d,
              status: res.data.status,
              appealStatus: d.appealStatus === 'APPEAL_SUBMITTED' ? 'APPEAL_RESOLVED' : d.appealStatus,
              resolutionSummary: note,
            }
          : d,
      ),
    );
    setFeedback(
      res.source === 'live'
        ? `Đã gửi quyết định phân bổ vụ việc ${item.disputeId} lên Backend.`
        : `Đã chốt quyết định phân bổ cọc cho ${item.disputeId} [Offline Preview]: ${note}.`,
    );
  }

  function handleEscalateSos(alert: SosAlertItem) {
    const nextLevel = ESCALATION_META[alert.escalationLevel].next;
    if (!nextLevel) return;
    setSosAlerts((prev) =>
      prev.map((s) =>
        s.alertId === alert.alertId
          ? {
              ...s,
              escalationLevel: nextLevel,
              status: 'DISPATCHED',
              sopStepLabel: `Đã nâng cấp lên ${ESCALATION_META[nextLevel].label} bởi trực ban 24/7`,
            }
          : s,
      ),
    );
    setFeedback(`Đã nâng cấp cảnh báo ${alert.alertId} (${alert.bookingId}) lên mức ${nextLevel}.`);
  }

  async function handleExportPolicePack(alert: SosAlertItem) {
    const fallbackPack = {
      packType: 'DRIVO_POLICE_LEGAL_EVIDENCE_PACK',
      legalBasis: 'Điều 174 & Điều 175 Bộ luật Hình sự 2015 — Hỗ trợ trình báo cơ quan công an',
      remoteEngineCutoffAllowed: false,
      safetyPolicyNotice: REMOTE_CUTOFF_SAFETY_RULE,
      generatedAt: new Date().toISOString(),
      bookingId: alert.bookingId,
      escalationLevel: alert.escalationLevel,
      overdueMinutes: alert.overdueMinutes,
      renterAccountLocked: alert.escalationLevel === 'L3' || alert.escalationLevel === 'L4',
      ekycVerificationRef: alert.ekycVerificationRef,
      contractNumber: alert.eContractRef,
      wormEvidenceCount: alert.wormEvidenceCount,
      maskedPlate: alert.maskedLicensePlate,
      lastKnownZone: alert.locationZone,
      coordinates: { lat: alert.latitude, lng: alert.longitude },
      note: 'Số định danh gốc được trích xuất từ kho mã hóa theo lệnh yêu cầu của cơ quan điều tra kèm nhật ký JIT Audit.',
    };

    const res = await fetchPoliceEvidencePack(role, alert.bookingId, fallbackPack);
    downloadJsonFile(`police-evidence-pack-${alert.bookingId}.json`, res.data);
    setFeedback(
      `Đã xuất Hồ sơ pháp lý trình báo công an cho đơn ${alert.bookingId} (${res.source === 'live' ? 'Backend Live' : 'Offline Preview'}).`,
    );
  }

  function handleGenerateCsgtDossier(fine: TrafficFineCase) {
    const dossierCode = `HSGT-CSGT-${new Date().getFullYear()}-${fine.fineId.slice(-5).toUpperCase()}`;
    const updated: TrafficFineCase = {
      ...fine,
      explanationDossierCode: dossierCode,
      status: 'EXPLANATION_GENERATED',
    };
    setTrafficFines((prev) => prev.map((f) => (f.fineId === fine.fineId ? updated : f)));
    setSelectedFineDossier(updated);
    setFeedback(`Đã sinh Hồ sơ giải trình CSGT có watermark ${dossierCode} cho vụ ${fine.fineId}.`);
  }

  return (
    <RbacGuard section="disputes">
      <div className="space-y-6">
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <h1 className="text-2xl font-bold tracking-tight text-[#0F2336]">
              Dispute WORM 16+ điểm, Phạt nguội BR-08 &amp; SOS / OVERDUE 24/7
            </h1>
            <p className="mt-1 text-sm text-slate-600">
              So sánh song song ảnh Check-in vs Check-out bất biến WORM, tính Loss of Use có trần,
              theo dõi kháng nghị 1 lần, trực ban SOS L1–L4 và Trung tâm Phạt nguội NĐ 168/2024.
            </p>
          </div>

          <div className="inline-flex flex-wrap rounded-xl border border-[#E2E8F0] bg-white p-1 shadow-sm">
            <button
              type="button"
              onClick={() => setActiveTab('disputes')}
              className={`rounded-lg px-3 py-2 text-xs font-semibold transition ${
                activeTab === 'disputes'
                  ? 'bg-[#0F2336] text-white'
                  : 'text-slate-600 hover:text-[#0F2336]'
              }`}
            >
              Tranh chấp WORM ({disputes.length})
            </button>
            <button
              type="button"
              onClick={() => setActiveTab('sos')}
              className={`inline-flex items-center gap-1.5 rounded-lg px-3 py-2 text-xs font-semibold transition ${
                activeTab === 'sos'
                  ? 'bg-drivo-danger text-white'
                  : 'text-slate-600 hover:text-[#0F2336]'
              }`}
            >
              <Siren className="h-3.5 w-3.5" />
              <span>SOS / OVERDUE ({sosAlerts.length})</span>
            </button>
            <button
              type="button"
              onClick={() => setActiveTab('fines')}
              className={`inline-flex items-center gap-1.5 rounded-lg px-3 py-2 text-xs font-semibold transition ${
                activeTab === 'fines'
                  ? 'bg-[#00A9C6] text-white'
                  : 'text-slate-600 hover:text-[#0F2336]'
              }`}
            >
              <Gavel className="h-3.5 w-3.5" />
              <span>Phạt nguội BR-08 ({trafficFines.length})</span>
            </button>
          </div>
        </div>

        <DataSourceBanner
          source={source}
          endpointLabel={activeTab === 'sos' ? '/admin/sos-alerts' : '/admin/disputes'}
          loading={loading}
          onRefresh={loadData}
        />

        {feedback && (
          <div className="rounded-xl border border-[#00A9C6]/35 bg-[#E0F4F8] px-4 py-3 text-xs font-medium text-[#008BA3]">
            {feedback}
          </div>
        )}

        {/* TAB 1: DISPUTE CENTER & SIDE-BY-SIDE WORM COMPARATOR + LOSS OF USE + APPEAL */}
        {activeTab === 'disputes' && (
          <div className="space-y-5">
            {disputes.map((item) => {
              const mockedCount = item.evidenceItems.filter((ev) => ev.isMockedGps).length;
              const pairs = groupEvidencePairs(item.evidenceItems);
              const downtimeDays = downtimeDaysById[item.disputeId] ?? item.estimatedDowntimeDays;
              const lou = computeLossOfUseCapped(item.dailyBaseRateVnd, downtimeDays, configs);

              return (
                <article
                  key={item.disputeId}
                  className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm"
                >
                  <div className="flex flex-wrap items-start justify-between gap-4 border-b border-slate-100 pb-4">
                    <div>
                      <div className="flex flex-wrap items-center gap-2">
                        <span className="font-mono text-xs font-bold text-slate-500">
                          {item.disputeId}
                        </span>
                        <span className="rounded bg-[#0F2336] px-2 py-0.5 font-mono text-[11px] font-bold text-white">
                          {item.bookingId}
                        </span>
                        <span className="rounded bg-amber-100 px-2 py-0.5 text-[11px] font-bold text-amber-900">
                          {item.bookingState}
                        </span>
                        <span
                          className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold ${
                            item.status === 'RESOLVED'
                              ? 'bg-[#F2FBF7] text-[#059669]'
                              : 'bg-red-100 text-red-800'
                          }`}
                        >
                          {item.status}
                        </span>
                        {item.appealStatus !== 'NONE' && (
                          <span className="rounded-full bg-[#E0F4F8] px-2.5 py-0.5 text-[11px] font-bold text-[#008BA3]">
                            Kháng nghị 1 lần: {item.appealStatus}
                          </span>
                        )}
                      </div>
                      <h2 className="mt-2 text-base font-bold text-slate-900">
                        {item.vehicleTitle} — Loại tranh chấp: {item.disputeType}
                      </h2>
                      <div className="mt-2 flex flex-wrap items-center gap-4 text-xs text-slate-600">
                        <span className="inline-flex items-center gap-1.5">
                          <span>Biển số:</span>
                          <JitPiiField
                            maskedValue={item.maskedLicensePlate}
                            entityType="BOOKING"
                            entityId={item.bookingId}
                            fieldName="LICENSE_PLATE"
                            rbacScope="dispute"
                            compact
                          />
                        </span>
                        <span className="inline-flex items-center gap-1.5">
                          <span>SĐT Khách:</span>
                          <JitPiiField
                            maskedValue={item.renterPhoneMasked}
                            entityType="BOOKING"
                            entityId={item.bookingId}
                            fieldName="PHONE_NUMBER"
                            rbacScope="dispute"
                            compact
                          />
                        </span>
                      </div>
                    </div>

                    <div className="flex flex-col items-end gap-1 text-right text-xs">
                      <div className="rounded-xl bg-slate-50 px-3.5 py-2 ring-1 ring-slate-200">
                        <div className="text-[11px] text-slate-500">Cọc đóng băng tại TGTT</div>
                        <div className="font-mono text-sm font-extrabold text-slate-900">
                          {formatVnd(item.frozenDepositVnd)}
                        </div>
                        <div className="text-[11px] text-red-700">
                          Yêu cầu thiệt hại: <strong>{formatVnd(item.claimedAmountVnd)}</strong>
                        </div>
                      </div>
                      {mockedCount > 0 && (
                        <span className="inline-flex items-center gap-1 rounded-md bg-red-100 px-2 py-1 text-[11px] font-bold text-red-800">
                          <AlertOctagon className="h-3.5 w-3.5" />
                          <span>Phát hiện {mockedCount} ảnh có isMocked GPS = true</span>
                        </span>
                      )}
                    </div>
                  </div>

                  {/* 1-Time Appeal SLA Banner */}
                  {item.appealStatus !== 'NONE' && (
                    <div className="mt-4 rounded-xl border border-[#00A9C6]/30 bg-[#E0F4F8]/55 p-3.5 text-xs text-[#0F2336]">
                      <div className="flex flex-wrap items-center justify-between gap-2 font-bold">
                        <span>Theo dõi quyền Kháng nghị 1 lần trong SLA (BR-07)</span>
                        {item.appealDeadlineAt && (
                          <span className="font-mono text-[11px] text-[#008BA3]">
                            Hạn SLA kháng nghị: {formatVietnamDateTime(item.appealDeadlineAt)}
                          </span>
                        )}
                      </div>
                      {item.appealNote && <p className="mt-1">{item.appealNote}</p>}
                    </div>
                  )}

                  {/* Side-by-Side Check-in vs Check-out Comparator */}
                  <div className="mt-4">
                    <div className="flex items-center justify-between">
                      <h3 className="flex items-center gap-1.5 text-xs font-bold uppercase tracking-wider text-slate-700">
                        <Camera className="h-4 w-4 text-[#008BA3]" />
                        <span>
                          So sánh song song Check-in (trái) ⇄ Check-out (phải) — Bằng chứng WORM 16+
                          điểm
                        </span>
                      </h3>
                      <span className="text-[11px] text-slate-500">
                        SLA phân xử: {formatVietnamDateTime(item.slaDeadline)}
                      </span>
                    </div>

                    <div className="mt-3 space-y-3">
                      {pairs.map((pair) => (
                        <div
                          key={pair.code}
                          className="rounded-xl border border-slate-200 bg-slate-50/40 p-3"
                        >
                          <div className="mb-2 flex items-center justify-between text-xs">
                            <span className="font-bold text-slate-900">{pair.label}</span>
                            <code className="rounded bg-white px-2 py-0.5 font-mono text-[10px] text-slate-600 ring-1 ring-slate-200">
                              {pair.code}
                            </code>
                          </div>
                          <div className="grid gap-3 md:grid-cols-2">
                            <EvidenceCard
                              ev={pair.checkIn}
                              placeholderLabel="Chưa có ảnh Check-in cho điểm này"
                            />
                            <EvidenceCard
                              ev={pair.checkOut}
                              placeholderLabel="Chưa có ảnh Check-out cho điểm này"
                            />
                          </div>
                        </div>
                      ))}
                    </div>
                  </div>

                  {/* Loss of Use Capped Compensation Calculator (BR-04) */}
                  <div className="mt-4 rounded-xl border border-[#00A9C6]/30 bg-[#E0F4F8]/50 p-4 text-xs">
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      <span className="font-bold text-[#008BA3]">
                        Bộ tính Loss of Use có trần (Bồi thường ngày xe nằm xưởng — BR-04)
                      </span>
                      <span className="font-mono text-[11px] text-slate-600">
                        Tham số động: {formatPercent(lou.dailyRatio, 0)} giá ngày · tối đa{' '}
                        {lou.maxDays} ngày · trần {formatVnd(lou.capVnd)}
                      </span>
                    </div>
                    <div className="mt-3 grid gap-3 sm:grid-cols-3 sm:items-center">
                      <div>
                        <label className="block text-[11px] font-semibold text-slate-700">
                          Số ngày nằm xưởng có biên bản garage
                        </label>
                        <input
                          type="number"
                          min={0}
                          max={30}
                          value={downtimeDays}
                          onChange={(e) =>
                            setDowntimeDaysById((prev) => ({
                              ...prev,
                              [item.disputeId]: Math.max(0, Number(e.target.value) || 0),
                            }))
                          }
                          className="mt-1 w-28 rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 font-mono text-xs font-semibold text-[#0F2336]"
                        />
                      </div>
                      <div className="text-[11px] text-slate-700">
                        Đơn giá ngày xe: <strong className="font-mono">{formatVnd(item.dailyBaseRateVnd)}</strong>
                        <span className="block">
                          Số ngày tính hiệu lực: <strong className="font-mono">{lou.effectiveDays} ngày</strong>
                        </span>
                      </div>
                      <div className="rounded-lg bg-white p-2.5 text-right ring-1 ring-[#00A9C6]/30">
                        <div className="text-[11px] text-slate-500">Mức Loss of Use áp dụng</div>
                        <div className="font-mono text-sm font-extrabold text-[#008BA3]">
                          {formatVnd(lou.finalVnd)}
                        </div>
                        {lou.isCapped && (
                          <span className="text-[10px] font-semibold text-amber-700">
                            Đã áp trần Quy chế sàn
                          </span>
                        )}
                      </div>
                    </div>
                  </div>

                  {/* Resolution Bar */}
                  <div className="mt-4 flex flex-col gap-3 border-t border-slate-100 pt-4 sm:flex-row sm:items-center sm:justify-between">
                    {item.resolutionSummary ? (
                      <div className="flex items-center gap-2 text-xs font-semibold text-[#059669]">
                        <CheckCircle2 className="h-4 w-4 shrink-0" />
                        <span>{item.resolutionSummary}</span>
                      </div>
                    ) : (
                      <>
                        <div className="flex flex-wrap items-center gap-2 text-xs">
                          <label className="font-semibold text-slate-700">
                            Thiệt hại thực tế (VND, chưa gồm Loss of Use):
                          </label>
                          <input
                            type="number"
                            min={0}
                            max={item.frozenDepositVnd}
                            step={50000}
                            value={allocationById[item.disputeId] ?? String(item.claimedAmountVnd)}
                            onChange={(e) =>
                              setAllocationById((prev) => ({
                                ...prev,
                                [item.disputeId]: e.target.value,
                              }))
                            }
                            className="w-40 rounded-lg border border-slate-300 px-3 py-1.5 font-mono text-xs text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
                          />
                        </div>

                        <button
                          type="button"
                          onClick={() => void handleResolveDispute(item)}
                          className="inline-flex items-center gap-1.5 rounded-lg bg-[#00A9C6] px-4 py-2 text-xs font-semibold text-white shadow-sm transition hover:bg-[#008BA3]"
                        >
                          <CheckCircle2 className="h-3.5 w-3.5" />
                          <span>Chốt phân bổ cọc TGTT (+ Loss of Use)</span>
                        </button>
                      </>
                    )}
                  </div>
                </article>
              );
            })}
          </div>
        )}

        {/* TAB 2: 24/7 SOS & OVERDUE SOP DESK + POLICE LEGAL EVIDENCE PACK */}
        {activeTab === 'sos' && (
          <div className="space-y-4">
            <div className="flex items-start gap-3 rounded-xl border border-red-200 bg-drivo-dangerSoft p-4 text-xs text-red-950">
              <ShieldAlert className="mt-0.5 h-5 w-5 shrink-0 text-drivo-danger" />
              <div>
                <div className="font-bold text-drivo-danger">{REMOTE_CUTOFF_SAFETY_RULE}</div>
                <p className="mt-1 text-red-900/90">
                  Mọi sự cố quá hạn trả xe thực thi thang SOP 4 mức: <strong>T+30p (L1)</strong> →{' '}
                  <strong>T+2h OVERDUE (L2)</strong> → <strong>T+6h (L3)</strong> →{' '}
                  <strong>T+24h (L4 khóa tài khoản &amp; xuất Hồ sơ pháp lý trình báo công an)</strong>
                  .
                </p>
              </div>
            </div>

            {sosAlerts.map((alert) => {
              const meta = ESCALATION_META[alert.escalationLevel];

              return (
                <article
                  key={alert.alertId}
                  className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm"
                >
                  <div className="flex flex-wrap items-start justify-between gap-4 border-b border-slate-100 pb-4">
                    <div>
                      <div className="flex flex-wrap items-center gap-2">
                        <span className="font-mono text-xs font-bold text-slate-500">
                          {alert.alertId}
                        </span>
                        <span className="rounded bg-[#0F2336] px-2 py-0.5 font-mono text-[11px] font-bold text-white">
                          {alert.bookingId}
                        </span>
                        <span className="rounded bg-red-100 px-2 py-0.5 text-[11px] font-bold text-red-800">
                          {alert.bookingState}
                        </span>
                        <span
                          className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold ${meta.badgeClass}`}
                        >
                          {meta.label}
                        </span>
                      </div>

                      <h2 className="mt-2 text-base font-bold text-slate-900">
                        {alert.vehicleTitle} — {alert.incidentType}
                      </h2>
                      <p className="mt-1 flex items-center gap-1.5 text-xs text-slate-600">
                        <MapPin className="h-3.5 w-3.5 text-drivo-danger" />
                        <span>{alert.locationZone}</span>
                        <span className="font-mono text-slate-400">
                          ({alert.latitude.toFixed(4)}, {alert.longitude.toFixed(4)})
                        </span>
                      </p>
                    </div>

                    <div className="text-right text-xs">
                      <span
                        className={`inline-flex items-center gap-1 rounded-full px-3 py-1 font-bold ${
                          alert.status === 'OPEN'
                            ? 'bg-red-600 text-white'
                            : alert.status === 'DISPATCHED'
                              ? 'bg-amber-100 text-amber-900'
                              : 'bg-emerald-100 text-emerald-800'
                        }`}
                      >
                        <AlertTriangle className="h-3.5 w-3.5" />
                        <span>{alert.status}</span>
                      </span>
                      {alert.overdueMinutes > 0 && (
                        <div className="mt-1.5 font-mono text-xs font-bold text-red-700">
                          Quá hạn: {Math.floor(alert.overdueMinutes / 60)}h{' '}
                          {alert.overdueMinutes % 60}p
                        </div>
                      )}
                      <div className="mt-0.5 text-[11px] text-slate-500">
                        Tín hiệu gần nhất: {formatVietnamDateTime(alert.createdAt)}
                      </div>
                    </div>
                  </div>

                  {/* Masked Emergency PII with JIT Reveal */}
                  <div className="mt-4 grid gap-3 sm:grid-cols-3">
                    <div className="rounded-xl bg-slate-50 p-3">
                      <div className="text-[11px] text-slate-500">Biển kiểm soát</div>
                      <div className="mt-1">
                        <JitPiiField
                          maskedValue={alert.maskedLicensePlate}
                          entityType="BOOKING"
                          entityId={alert.bookingId}
                          fieldName="LICENSE_PLATE"
                          rbacScope="sos"
                          compact
                        />
                      </div>
                    </div>

                    <div className="rounded-xl bg-slate-50 p-3">
                      <div className="text-[11px] text-slate-500">Khách thuê</div>
                      <div className="mt-1">
                        <JitPiiField
                          maskedValue={alert.renterNameMasked}
                          entityType="BOOKING"
                          entityId={alert.bookingId}
                          fieldName="FULL_NAME"
                          rbacScope="sos"
                          compact
                        />
                      </div>
                    </div>

                    <div className="rounded-xl bg-slate-50 p-3">
                      <div className="text-[11px] text-slate-500">
                        SĐT khẩn cấp (mở qua CSKH theo BR-09)
                      </div>
                      <div className="mt-1">
                        <JitPiiField
                          maskedValue={alert.renterPhoneMasked}
                          entityType="BOOKING"
                          entityId={alert.bookingId}
                          fieldName="PHONE_NUMBER"
                          rbacScope="sos"
                          compact
                        />
                      </div>
                    </div>
                  </div>

                  <div className="mt-4 flex flex-col gap-3 rounded-xl border border-slate-200 bg-slate-50 p-3.5 sm:flex-row sm:items-center sm:justify-between">
                    <p className="text-xs font-medium text-slate-800">{alert.sopStepLabel}</p>
                    <div className="flex flex-wrap shrink-0 items-center gap-2">
                      <button
                        type="button"
                        onClick={() => void handleExportPolicePack(alert)}
                        className="inline-flex items-center gap-1 rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-xs font-semibold text-slate-800 hover:bg-slate-100"
                      >
                        <Download className="h-3.5 w-3.5 text-[#008BA3]" />
                        <span>Xuất Police Evidence Pack</span>
                      </button>
                      <span className="inline-flex items-center gap-1 rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-xs font-semibold text-slate-700">
                        <PhoneCall className="h-3.5 w-3.5 text-[#059669]" />
                        <span>Hotline 24/7</span>
                      </span>
                      {meta.next && (
                        <button
                          type="button"
                          onClick={() => handleEscalateSos(alert)}
                          className="inline-flex items-center gap-1 rounded-lg bg-drivo-danger px-3.5 py-1.5 text-xs font-semibold text-white shadow-sm hover:bg-red-700"
                        >
                          <Siren className="h-3.5 w-3.5" />
                          <span>Nâng thang SOP → {meta.next}</span>
                        </button>
                      )}
                    </div>
                  </div>
                </article>
              );
            })}
          </div>
        )}

        {/* TAB 3: TRAFFIC FINES CENTER (BR-08 / ND 168/2024) */}
        {activeTab === 'fines' && (
          <div className="space-y-4">
            <div className="rounded-xl border border-[#00A9C6]/30 bg-[#E0F4F8]/60 p-4 text-xs text-slate-700">
              <div className="font-bold text-[#008BA3]">
                Trung tâm Phạt nguội BR-08 (NĐ 168/2024/NĐ-CP) — Tra cứu &amp; Xác minh thủ công
              </div>
              <p className="mt-1">
                Không dùng bot vượt CAPTCHA cổng nhà nước. Chủ xe tải thông báo từ VNeTraffic /
                VNeID → hệ thống đối chiếu khung giờ hợp đồng <code>[start_at, end_at]</code>, lưu
                chứng cứ tối thiểu 12 tháng và sinh Hồ sơ giải trình CSGT có watermark (hợp đồng là
                chứng cứ giải trình, không &ldquo;chuyển giao&rdquo; trách nhiệm hành chính).
              </p>
            </div>

            {trafficFines.map((fine) => (
              <article
                key={fine.fineId}
                className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm"
              >
                <div className="flex flex-wrap items-start justify-between gap-4 border-b border-slate-100 pb-4">
                  <div>
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="font-mono text-xs font-bold text-slate-500">
                        {fine.fineId}
                      </span>
                      <span className="rounded bg-slate-100 px-2 py-0.5 font-mono text-[11px] font-bold text-slate-800">
                        {fine.authorityNoticeCode}
                      </span>
                      <span
                        className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold ${
                          fine.status === 'EXPLANATION_GENERATED'
                            ? 'bg-emerald-100 text-emerald-800'
                            : 'bg-amber-100 text-amber-900'
                        }`}
                      >
                        {fine.status}
                      </span>
                    </div>
                    <h2 className="mt-2 text-base font-bold text-slate-900">
                      {fine.vehicleTitle} — {fine.violationSummary}
                    </h2>
                    <p className="mt-1 text-xs text-slate-600">
                      Thời điểm vi phạm: <strong>{formatVietnamDateTime(fine.violationAt)}</strong> ·{' '}
                      {fine.violationLocation}
                    </p>
                  </div>

                  <div className="rounded-xl bg-slate-50 px-3.5 py-2 text-right text-xs ring-1 ring-slate-200">
                    <div className="text-[11px] text-slate-500">Mức phạt theo thông báo</div>
                    <div className="font-mono text-sm font-extrabold text-red-700">
                      {formatVnd(fine.fineAmountVnd)}
                    </div>
                    <div className="text-[11px] text-slate-500">
                      Cọc giữ lại 30 ngày tại TGTT: <strong>{formatVnd(fine.fineHoldHeldVnd)}</strong>
                    </div>
                  </div>
                </div>

                <div className="mt-4 grid gap-3 sm:grid-cols-3 text-xs">
                  <div className="rounded-xl bg-slate-50 p-3">
                    <div className="text-[11px] text-slate-500">Biển kiểm soát</div>
                    <div className="mt-1">
                      <JitPiiField
                        maskedValue={fine.maskedLicensePlate}
                        entityType="VEHICLE"
                        entityId={fine.vehicleId}
                        fieldName="LICENSE_PLATE"
                        rbacScope="dispute"
                        compact
                      />
                    </div>
                  </div>

                  <div className="rounded-xl bg-slate-50 p-3">
                    <div className="text-[11px] text-slate-500">Khớp hợp đồng tự động</div>
                    <div className="mt-1 font-mono font-bold text-drivo-emerald">
                      {fine.matchedBookingId ?? 'Chưa khớp chuyến'}
                    </div>
                    {fine.bookingWindowStart && fine.bookingWindowEnd && (
                      <div className="text-[10px] text-slate-500">
                        {formatVietnamDate(fine.bookingWindowStart)} →{' '}
                        {formatVietnamDate(fine.bookingWindowEnd)}
                      </div>
                    )}
                  </div>

                  <div className="rounded-xl bg-slate-50 p-3">
                    <div className="text-[11px] text-slate-500">Lưu trữ chứng cứ ≥ 12 tháng</div>
                    <div className="mt-1 font-mono font-bold text-slate-900">
                      Đến {formatVietnamDate(fine.retentionUntil)}
                    </div>
                    <div className="text-[10px] text-slate-500">
                      Hồ sơ: {fine.explanationDossierCode ?? 'Chưa xuất'}
                    </div>
                  </div>
                </div>

                <div className="mt-4 flex flex-wrap items-center justify-end gap-2 border-t border-slate-100 pt-3">
                  {fine.explanationDossierCode ? (
                    <button
                      type="button"
                      onClick={() => setSelectedFineDossier(fine)}
                      className="inline-flex items-center gap-1.5 rounded-lg border border-[#00A9C6]/35 bg-[#E0F4F8] px-3.5 py-2 text-xs font-semibold text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white"
                    >
                      <FileCheck2 className="h-3.5 w-3.5" />
                      <span>Xem Hồ sơ giải trình CSGT (Watermark)</span>
                    </button>
                  ) : (
                    <button
                      type="button"
                      onClick={() => handleGenerateCsgtDossier(fine)}
                      className="inline-flex items-center gap-1.5 rounded-lg bg-[#059669] px-3.5 py-2 text-xs font-semibold text-white transition hover:bg-[#047857]"
                    >
                      <FileCheck2 className="h-3.5 w-3.5" />
                      <span>Sinh Hồ sơ giải trình CSGT</span>
                    </button>
                  )}
                </div>
              </article>
            ))}
          </div>
        )}

        {/* Watermarked CSGT Explanation Dossier Preview Modal */}
        {selectedFineDossier && (
          <div
            role="dialog"
            aria-modal="true"
            className="fixed inset-0 z-50 flex items-center justify-center bg-[#0F2336]/65 p-4 backdrop-blur-sm"
          >
            <div className="w-full max-w-2xl rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-2xl">
              <div className="flex items-start justify-between border-b border-[#E2E8F0] pb-4">
                <div>
                  <span className="rounded bg-[#E0F4F8] px-2 py-0.5 font-mono text-[11px] font-bold text-[#008BA3]">
                    WATERMARK: CHỈ DÙNG GIẢI TRÌNH CƠ QUAN CSGT — {selectedFineDossier.explanationDossierCode}
                  </span>
                  <h3 className="mt-2 text-lg font-bold text-[#0F2336]">
                    Hồ sơ giải trình xác định người điều khiển phương tiện (NĐ 168/2024)
                  </h3>
                </div>
                <button
                  type="button"
                  onClick={() => setSelectedFineDossier(null)}
                  className="rounded-lg p-1.5 text-slate-400 hover:bg-slate-100"
                >
                  <X className="h-4 w-4" />
                </button>
              </div>

              <div className="mt-4 space-y-3 text-xs">
                <div className="rounded-xl border border-slate-200 bg-slate-50 p-4">
                  <div className="grid gap-2 sm:grid-cols-2">
                    <div>
                      <span className="text-slate-500">Số thông báo vi phạm:</span>{' '}
                      <strong className="font-mono">{selectedFineDossier.authorityNoticeCode}</strong>
                    </div>
                    <div>
                      <span className="text-slate-500">Mã hợp đồng điện tử khớp giờ:</span>{' '}
                      <strong className="font-mono">{selectedFineDossier.matchedBookingId}</strong>
                    </div>
                    <div>
                      <span className="text-slate-500">Thời điểm vi phạm:</span>{' '}
                      <strong>{formatVietnamDateTime(selectedFineDossier.violationAt)}</strong>
                    </div>
                    <div>
                      <span className="text-slate-500">Thời hạn lưu trữ tối thiểu:</span>{' '}
                      <strong>{formatVietnamDate(selectedFineDossier.retentionUntil)} (≥ 12 tháng)</strong>
                    </div>
                  </div>
                </div>

                <p className="rounded-lg bg-amber-50 p-3 text-[11px] text-amber-950">
                  <strong>Lưu ý pháp lý:</strong> Hợp đồng thuê xe tự lái điện tử và biên bản bàn
                  giao 16+ điểm lưu WORM là <strong>chứng cứ pháp lý</strong> hỗ trợ chủ xe giải
                  trình với cơ quan CSGT nhằm xác định người điều khiển phương tiện tại thời điểm vi
                  phạm, không làm phát sinh giao dịch chuyển giao trách nhiệm hành chính trái quy
                  định.
                </p>
              </div>

              <div className="mt-5 flex justify-end gap-2">
                <button
                  type="button"
                  onClick={() =>
                    downloadJsonFile(
                      `${selectedFineDossier.explanationDossierCode ?? 'csgt-dossier'}.json`,
                      selectedFineDossier,
                    )
                  }
                  className="inline-flex items-center gap-1.5 rounded-lg border border-slate-300 bg-white px-4 py-2 text-xs font-semibold text-slate-800 hover:bg-slate-50"
                >
                  <Download className="h-3.5 w-3.5" />
                  <span>Tải gói hồ sơ JSON</span>
                </button>
                <button
                  type="button"
                  onClick={() => setSelectedFineDossier(null)}
                  className="rounded-lg bg-[#0F2336] px-4 py-2 text-xs font-semibold text-white hover:bg-[#1B3654]"
                >
                  Đóng
                </button>
              </div>
            </div>
          </div>
        )}
      </div>
    </RbacGuard>
  );
}
