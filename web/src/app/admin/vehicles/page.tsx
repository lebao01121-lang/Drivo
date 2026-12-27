'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  AlertTriangle,
  BellRing,
  Building2,
  CalendarCheck,
  CheckCircle2,
  EyeOff,
  FileText,
  XCircle,
  Zap,
} from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { JitPiiField } from '@/components/admin/JitPiiField';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import { fetchVehicleQueue, submitVehicleDecision } from '@/lib/api-client';
import { daysUntil, formatPercent, formatVietnamDate, formatVietnamDateTime } from '@/lib/format';
import { getConfigNumber } from '@/lib/offline-preview';
import type { DataSourceMode, VehicleDocQueueItem, VehicleOwnershipType } from '@/lib/types';

const OWNERSHIP_LABELS: Record<VehicleOwnershipType, { label: string; badgeClass: string }> = {
  PERSONAL: {
    label: 'Xe cá nhân chính chủ',
    badgeClass: 'bg-slate-100 text-slate-800',
  },
  MORTGAGED: {
    label: 'Xe trả góp (Thế chấp NH)',
    badgeClass: 'bg-amber-100 text-amber-900',
  },
  AUTHORIZED: {
    label: 'Xe ủy quyền công chứng',
    badgeClass: 'bg-[#0F2336]/10 text-[#0F2336]',
  },
  CORPORATE: {
    label: 'Xe pháp nhân / Công ty',
    badgeClass: 'bg-[#E0F4F8] text-[#008BA3]',
  },
};

export default function AdminVehiclesPage() {
  const { role, configs } = useAdminContext();
  const instantBookMinScore = getConfigNumber(
    configs,
    ['calendar.instant_book_min_health_score'],
    85,
  );
  const [vehicles, setVehicles] = useState<VehicleDocQueueItem[]>([]);
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState(true);
  const [noteById, setNoteById] = useState<Record<string, string>>({});
  const [feedback, setFeedback] = useState<string | null>(null);

  const loadVehicles = useCallback(async () => {
    setLoading(true);
    const res = await fetchVehicleQueue(role);
    setVehicles(res.data);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadVehicles();
  }, [loadVehicles]);

  async function handleDecision(vehicleId: string, decision: 'APPROVED' | 'REJECTED') {
    const note = (noteById[vehicleId] ?? '').trim();
    const res = await submitVehicleDecision(
      role,
      vehicleId,
      decision,
      note || 'Hoàn tất duyệt hồ sơ pháp lý phương tiện',
    );
    setVehicles((prev) =>
      prev.map((v) =>
        v.vehicleId === vehicleId ? { ...v, status: res.data.status } : v,
      ),
    );
    setFeedback(
      res.source === 'live'
        ? `Đã cập nhật trạng thái ${decision} cho xe ${vehicleId} trên Backend.`
        : `Đã cập nhật trạng thái ${decision} cho xe ${vehicleId} (Offline Preview).`,
    );
  }

  return (
    <RbacGuard section="vehicles">
      <div className="space-y-6">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-[#0F2336]">
            Hàng đợi duyệt Hồ sơ pháp lý Xe &amp; Sức khỏe Lịch (BR-12)
          </h1>
          <p className="mt-1 text-sm text-slate-600">
            Kiểm duyệt cà vẹt (hỗ trợ xe thế chấp ngân hàng, ủy quyền công chứng, xe công ty), tự
            động ẩn xe hết hạn đăng kiểm / TNDS và kiểm tra ngưỡng Calendar Health cho Instant Book.
          </p>
        </div>

        <DataSourceBanner
          source={source}
          endpointLabel="/admin/vehicles"
          loading={loading}
          onRefresh={loadVehicles}
        />

        {feedback && (
          <div className="rounded-xl border border-[#00A9C6]/35 bg-[#E0F4F8] px-4 py-3 text-xs font-medium text-[#008BA3]">
            {feedback}
          </div>
        )}

        <div className="space-y-4">
          {vehicles.map((veh) => {
            const ownerBadge = OWNERSHIP_LABELS[veh.ownershipType];
            const inspectionDays = daysUntil(veh.inspectionExpiresAt);
            const tndsDays = daysUntil(veh.tndsExpiresAt);
            const expiredDocs = inspectionDays <= 0 || tndsDays <= 0;
            const autoHidden = veh.autoHidden || expiredDocs;

            return (
              <article
                key={veh.vehicleId}
                className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm"
              >
                <div className="flex flex-wrap items-start justify-between gap-4 border-b border-slate-100 pb-4">
                  <div>
                    <div className="flex flex-wrap items-center gap-2">
                      <h2 className="text-base font-bold text-slate-900">{veh.title}</h2>
                      <span className="rounded bg-slate-100 px-2 py-0.5 font-mono text-xs font-semibold text-slate-700">
                        {veh.year} · {veh.seats} chỗ · {veh.transmission} · {veh.fuelType}
                      </span>
                      <span
                        className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold ${ownerBadge.badgeClass}`}
                      >
                        {ownerBadge.label}
                      </span>
                      <span
                        className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold ${
                          veh.status === 'APPROVED'
                            ? 'bg-emerald-100 text-emerald-800'
                            : veh.status === 'REJECTED'
                              ? 'bg-red-100 text-red-800'
                              : 'bg-amber-100 text-amber-800'
                        }`}
                      >
                        {veh.status}
                      </span>
                    </div>

                    <div className="mt-1.5 flex flex-wrap items-center gap-3 text-xs text-slate-500">
                      <span className="font-mono">{veh.vehicleId}</span>
                      <span>· {veh.district}</span>
                      {veh.organizationName && (
                        <span className="inline-flex items-center gap-1 font-medium text-[#0F2336]">
                          <Building2 className="h-3.5 w-3.5 text-[#008BA3]" />
                          {veh.organizationName}
                        </span>
                      )}
                    </div>
                  </div>

                  {/* Auto-hide & Instant Book eligibility */}
                  <div className="flex flex-wrap items-center gap-2 text-xs">
                    {autoHidden ? (
                      <span className="inline-flex items-center gap-1.5 rounded-lg border border-red-200 bg-red-50 px-3 py-1.5 font-bold text-red-700">
                        <EyeOff className="h-3.5 w-3.5" />
                        <span>TỰ ĐỘNG ẨN — Hết hạn Đăng kiểm / TNDS</span>
                      </span>
                    ) : (
                      <span className="inline-flex items-center gap-1.5 rounded-lg border border-emerald-200 bg-emerald-50 px-3 py-1.5 font-semibold text-emerald-800">
                        <CheckCircle2 className="h-3.5 w-3.5" />
                        <span>Giấy tờ lưu hành hợp lệ</span>
                      </span>
                    )}

                    <span
                      className={`inline-flex items-center gap-1.5 rounded-lg border px-3 py-1.5 font-semibold ${
                        veh.instantBookEligible && !autoHidden
                          ? 'border-[#00A9C6]/35 bg-[#E0F4F8] text-[#008BA3]'
                          : 'border-slate-200 bg-slate-100 text-slate-600'
                      }`}
                    >
                      <Zap className="h-3.5 w-3.5" />
                      <span>
                        {veh.instantBookEligible && !autoHidden
                          ? 'Đủ chuẩn Instant Book'
                          : 'Chỉ Request-to-Book'}
                      </span>
                    </span>
                  </div>
                </div>

                {/* Masked PII + Docs */}
                <div className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                  <div className="rounded-xl bg-slate-50 p-3">
                    <div className="text-[11px] font-medium text-slate-500">Biển kiểm soát</div>
                    <div className="mt-1">
                      <JitPiiField
                        maskedValue={veh.maskedLicensePlate}
                        entityType="VEHICLE"
                        entityId={veh.vehicleId}
                        fieldName="LICENSE_PLATE"
                        rbacScope="vehicle"
                        compact
                      />
                    </div>
                  </div>

                  <div className="rounded-xl bg-slate-50 p-3">
                    <div className="text-[11px] font-medium text-slate-500">Liên hệ Chủ xe</div>
                    <div className="mt-1">
                      <JitPiiField
                        maskedValue={veh.ownerPhoneMasked}
                        entityType="VEHICLE"
                        entityId={veh.vehicleId}
                        fieldName="PHONE_NUMBER"
                        rbacScope="vehicle"
                        compact
                      />
                    </div>
                  </div>

                  <div className="rounded-xl bg-slate-50 p-3">
                    <div className="text-[11px] font-medium text-slate-500">Hạn Đăng kiểm</div>
                    <div className="mt-1 flex items-center gap-1.5 font-mono text-xs font-bold">
                      <span
                        className={
                          inspectionDays <= 0
                            ? 'text-red-700'
                            : inspectionDays <= 30
                              ? 'text-amber-700'
                              : 'text-slate-900'
                        }
                      >
                        {formatVietnamDate(veh.inspectionExpiresAt)}
                      </span>
                      <span className="text-[10px] font-normal text-slate-500">
                        ({inspectionDays <= 0 ? 'Đã hết hạn' : `còn ${inspectionDays} ngày`})
                      </span>
                    </div>
                  </div>

                  <div className="rounded-xl bg-slate-50 p-3">
                    <div className="text-[11px] font-medium text-slate-500">
                      Bảo hiểm TNDS bắt buộc
                    </div>
                    <div className="mt-1 flex items-center gap-1.5 font-mono text-xs font-bold">
                      <span
                        className={
                          tndsDays <= 0
                            ? 'text-red-700'
                            : tndsDays <= 30
                              ? 'text-amber-700'
                              : 'text-slate-900'
                        }
                      >
                        {formatVietnamDate(veh.tndsExpiresAt)}
                      </span>
                      <span className="text-[10px] font-normal text-slate-500">
                        ({tndsDays <= 0 ? 'Đã hết hạn' : `còn ${tndsDays} ngày`})
                      </span>
                    </div>
                  </div>
                </div>

                {/* Legal Dossier & Calendar Health */}
                <div className="mt-4 grid gap-4 lg:grid-cols-2">
                  <div className="rounded-xl border border-slate-200 p-4 text-xs">
                    <div className="flex items-center gap-1.5 font-bold text-[#0F2336]">
                      <FileText className="h-4 w-4 text-[#008BA3]" />
                      <span>Hồ sơ sở hữu &amp; Kiểm định thực tế lần đầu</span>
                    </div>
                    <p className="mt-2 leading-relaxed text-slate-600">{veh.ownershipDocSummary}</p>
                    <div className="mt-2.5 flex flex-wrap gap-2">
                      <span
                        className={`rounded-md px-2 py-0.5 font-semibold ${
                          veh.firstInspectionCompleted
                            ? 'bg-[#F2FBF7] text-[#059669]'
                            : 'bg-amber-50 text-amber-800'
                        }`}
                      >
                        {veh.firstInspectionCompleted
                          ? 'Đã kiểm định thực tế tại TP.HCM'
                          : 'Chờ đội BD kiểm định thực tế lần đầu'}
                      </span>
                      {veh.fuelType === 'EV' && (
                        <span className="rounded-md bg-[#E0F4F8] px-2 py-0.5 font-semibold text-[#008BA3]">
                          EV {veh.batteryCapacityKwh ?? '--'} kWh (Không gắn nhãn miễn phí sạc mặc
                          định — BR-13)
                        </span>
                      )}
                    </div>
                    {veh.autoHideReason && (
                      <div className="mt-2.5 flex items-start gap-1.5 rounded-lg bg-red-50 p-2.5 text-red-800">
                        <AlertTriangle className="mt-0.5 h-3.5 w-3.5 shrink-0" />
                        <span>{veh.autoHideReason}</span>
                      </div>
                    )}
                  </div>

                  <div className="rounded-xl border border-slate-200 p-4 text-xs">
                    <div className="flex items-center justify-between">
                      <span className="flex items-center gap-1.5 font-bold text-slate-900">
                        <CalendarCheck className="h-4 w-4 text-drivo-emerald" />
                        <span>Điểm Sức khỏe Lịch (Calendar Health — BR-12)</span>
                      </span>
                      <span className="font-mono text-sm font-extrabold text-slate-900">
                        {veh.calendarHealthScore}/100
                      </span>
                    </div>
                    <div className="mt-2 h-2.5 w-full overflow-hidden rounded-full bg-slate-200">
                      <div
                        className={`h-full rounded-full ${
                          veh.calendarHealthScore >= instantBookMinScore
                            ? 'bg-drivo-emerald'
                            : veh.calendarHealthScore >= instantBookMinScore - 15
                              ? 'bg-amber-500'
                              : 'bg-red-500'
                        }`}
                        style={{ width: `${Math.min(100, Math.max(0, veh.calendarHealthScore))}%` }}
                      />
                    </div>
                    <div className="mt-3 grid grid-cols-2 gap-2 text-[11px] text-slate-600">
                      <div>
                        Tỷ lệ hủy 30 ngày:{' '}
                        <strong className="font-mono text-slate-900">
                          {formatPercent(veh.cancellationRate30d, 1)}
                        </strong>
                      </div>
                      <div>
                        Chặn lịch ngoài sàn 2 chạm (30 ngày):{' '}
                        <strong className="font-mono text-slate-900">
                          {veh.offPlatformBlocks30d} lần
                        </strong>
                      </div>
                    </div>
                  </div>
                </div>

                {/* 30 / 15 / 7-day Automated Expiry Reminder Log */}
                {veh.expiryReminderLogs.length > 0 && (
                  <div className="mt-4 rounded-xl border border-slate-200 bg-slate-50/70 p-4 text-xs">
                    <div className="flex items-center justify-between gap-2">
                      <span className="flex items-center gap-1.5 font-bold text-slate-900">
                        <BellRing className="h-3.5 w-3.5 text-amber-600" />
                        <span>Nhật ký nhắc hết hạn Đăng kiểm / TNDS tự động (30 / 15 / 7 ngày)</span>
                      </span>
                      <span className="font-mono text-[11px] text-slate-500">
                        {veh.expiryReminderLogs.length} bản ghi
                      </span>
                    </div>
                    <ul className="mt-2.5 space-y-1.5">
                      {veh.expiryReminderLogs.map((log) => (
                        <li
                          key={log.id}
                          className="flex flex-wrap items-center justify-between gap-2 rounded-lg bg-white px-3 py-2 ring-1 ring-slate-200/70"
                        >
                          <div className="flex flex-wrap items-center gap-2">
                            <span
                              className={`rounded px-1.5 py-0.5 font-mono text-[10px] font-bold ${
                                log.thresholdDays === 0
                                  ? 'bg-red-100 text-red-800'
                                  : log.thresholdDays === 7
                                    ? 'bg-amber-100 text-amber-900'
                                    : 'bg-[#E0F4F8] text-[#008BA3]'
                              }`}
                            >
                              {log.thresholdDays === 0 ? 'AUTO-HIDE' : `Mốc ${log.thresholdDays} ngày`}
                            </span>
                            <span className="font-medium text-slate-800">{log.summary}</span>
                          </div>
                          <span className="font-mono text-[11px] text-slate-400">
                            {formatVietnamDateTime(log.sentAt)}
                          </span>
                        </li>
                      ))}
                    </ul>
                  </div>
                )}

                {/* Decision bar */}
                <div className="mt-4 flex flex-col gap-3 border-t border-slate-100 pt-4 sm:flex-row sm:items-center sm:justify-between">
                  <input
                    type="text"
                    value={noteById[veh.vehicleId] ?? ''}
                    onChange={(e) =>
                      setNoteById((prev) => ({ ...prev, [veh.vehicleId]: e.target.value }))
                    }
                    placeholder="Ghi chú duyệt hồ sơ xe / yêu cầu bổ sung đăng kiểm..."
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 text-xs text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20 sm:max-w-md"
                  />

                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      onClick={() => void handleDecision(veh.vehicleId, 'REJECTED')}
                      className="inline-flex items-center gap-1.5 rounded-lg border border-red-200 bg-red-50 px-3.5 py-2 text-xs font-semibold text-red-700 transition hover:bg-red-600 hover:text-white"
                    >
                      <XCircle className="h-3.5 w-3.5" />
                      <span>Từ chối</span>
                    </button>
                    <button
                      type="button"
                      disabled={autoHidden}
                      onClick={() => void handleDecision(veh.vehicleId, 'APPROVED')}
                      className="inline-flex items-center gap-1.5 rounded-lg bg-[#059669] px-4 py-2 text-xs font-semibold text-white shadow-sm transition hover:bg-[#047857] disabled:cursor-not-allowed disabled:opacity-50"
                      title={
                        autoHidden
                          ? 'Không thể duyệt mở hiển thị khi Đăng kiểm hoặc TNDS đã hết hạn'
                          : 'Phê duyệt xe lên sàn'
                      }
                    >
                      <CheckCircle2 className="h-3.5 w-3.5" />
                      <span>Phê duyệt xe</span>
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
