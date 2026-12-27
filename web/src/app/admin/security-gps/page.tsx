'use client';

import { useCallback, useEffect, useState } from 'react';
import { AlertOctagon, BatteryCharging, Radio, Radar, ShieldOff, Signal } from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { JitPiiField } from '@/components/admin/JitPiiField';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import { fetchSecurityGpsDesk, submitGpsFalseAlarmSuppression } from '@/lib/api-client';
import { formatVietnamDateTime } from '@/lib/format';
import { OFFLINE_PREVIEW_GPS_SECURITY } from '@/lib/offline-preview';
import type { DataSourceMode, GpsSecurityDeviceItem } from '@/lib/types';

export default function AdminSecurityGpsPage() {
  const { role } = useAdminContext();
  const [devices, setDevices] = useState<GpsSecurityDeviceItem[]>(OFFLINE_PREVIEW_GPS_SECURITY);
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState<boolean>(true);
  const [feedback, setFeedback] = useState<string | null>(null);

  const loadDesk = useCallback(async () => {
    setLoading(true);
    const res = await fetchSecurityGpsDesk(role);
    setDevices(res.data);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadDesk();
  }, [loadDesk]);

  async function handleLogFalseAlarm(
    device: GpsSecurityDeviceItem,
    reasonCode: 'UNDERGROUND_BASEMENT' | 'CAR_WASH_MAINTENANCE',
  ) {
    const label =
      reasonCode === 'UNDERGROUND_BASEMENT'
        ? 'Xe đang đỗ tầng hầm (suy hao tín hiệu GSM/GPS)'
        : 'Xe đang rửa xe / bảo dưỡng ngắn hạn';
    const res = await submitGpsFalseAlarmSuppression(role, device.bookingId, reasonCode, label);
    setDevices((prev) =>
      prev.map((d) =>
        d.deviceId === device.deviceId
          ? {
              ...d,
              sopLevel: 'L1',
              ownerRefreshMode: 'COARSE_15_30M',
              falseAlarmResponse:
                reasonCode === 'UNDERGROUND_BASEMENT'
                  ? 'BASEMENT_PARKING'
                  : 'CAR_WASH_MAINTENANCE',
              falseAlarmLoggedAt: res.data.loggedAt,
            }
          : d,
      ),
    );
    setFeedback(
      `Đã ghi nhận cảnh báo giả (${label}) cho đơn ${device.bookingId} và hạ mức xuống L1 / chế độ thô 15–30 phút.`,
    );
  }

  return (
    <RbacGuard section="security_gps">
      <div className="space-y-6">
        <div>
          <span className="inline-flex items-center gap-1.5 rounded-full bg-red-50 px-3 py-1 text-xs font-semibold text-red-800">
            <Radar className="h-3.5 w-3.5" />
            <span>IotGateway Fleet GPS Security Desk • BR-14</span>
          </span>
          <h1 className="mt-2 text-2xl font-bold tracking-tight text-[#0F2336]">
            Bàn An ninh GPS Đội xe &amp; Giám sát SOP L1–L4
          </h1>
          <p className="mt-1 text-sm text-slate-600">
            Giám sát telemetry thiết bị GPS cho xe có gắn phần cứng, phân tách chặt chế độ thô 15–30
            phút (bảo vệ quyền riêng tư dưới mức L3) với WebSocket realtime (chỉ bật khi &ge; L3).
          </p>
        </div>

        {/* Mandatory BR-14 Prohibition Banner */}
        <section className="flex items-start gap-3 rounded-2xl border-2 border-red-300 bg-red-50 p-4 text-red-950 shadow-sm">
          <ShieldOff className="mt-0.5 h-6 w-6 shrink-0 text-red-600" />
          <div className="text-xs leading-relaxed">
            <div className="font-extrabold uppercase tracking-wide text-red-900">
              QUY TẮC AN TOÀN BẮT BUỘC (BR-14): NGHIÊM CẤM CẮT MÁY TỪ XA (REMOTE ENGINE CUT-OFF =
              FORBIDDEN)
            </div>
            <p className="mt-1">
              Hệ thống Drivo <strong>không cung cấp và nghiêm cấm mọi thao tác cắt động cơ từ xa</strong>{' '}
              trên phương tiện đang lưu thông để phòng ngừa tai nạn giao thông nghiêm trọng. Mọi tình
              huống mức L3–L4 được xử lý bằng định vị WebSocket realtime, khóa lịch, xuất gói hồ sơ
              chứng cứ và phối hợp cơ quan công an / bảo hiểm theo SOP 24/7.
            </p>
          </div>
        </section>

        <DataSourceBanner
          source={source}
          endpointLabel="/admin/security-gps/alerts"
          loading={loading}
          onRefresh={() => void loadDesk()}
        />

        {feedback && (
          <div className="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-xs font-semibold text-emerald-900">
            {feedback}
          </div>
        )}

        <div className="grid gap-5 lg:grid-cols-2">
          {devices.map((dev) => {
            const isRealtimeL3Plus = dev.ownerRefreshMode === 'REALTIME_WS_L3_PLUS';
            return (
              <article
                key={dev.deviceId}
                className={`rounded-2xl border bg-white p-5 shadow-sm ${
                  isRealtimeL3Plus ? 'border-red-300 ring-1 ring-red-200' : 'border-slate-200'
                }`}
              >
                <div className="flex flex-wrap items-start justify-between gap-2 border-b border-slate-100 pb-3">
                  <div>
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="rounded bg-[#0F2336] px-2 py-0.5 text-[10px] font-bold text-white">
                        {dev.cityCode}
                      </span>
                      <span className="font-mono text-xs font-bold text-slate-900">
                        {dev.bookingId}
                      </span>
                      <span className="font-mono text-[11px] text-slate-500">{dev.deviceId}</span>
                    </div>
                    <h2 className="mt-1.5 text-sm font-bold text-slate-900">{dev.vehicleTitle}</h2>
                  </div>

                  <div className="flex flex-col items-end gap-1">
                    <span
                      className={`rounded-full px-2.5 py-0.5 font-mono text-xs font-extrabold ${
                        dev.sopLevel === 'L3' || dev.sopLevel === 'L4'
                          ? 'bg-red-600 text-white'
                          : dev.sopLevel === 'L2'
                            ? 'bg-amber-500 text-white'
                            : 'bg-emerald-100 text-emerald-900'
                      }`}
                    >
                      SOP {dev.sopLevel}
                    </span>
                    <span
                      className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                        isRealtimeL3Plus
                          ? 'bg-red-100 text-red-900'
                          : 'bg-[#E0F4F8] text-[#008BA3]'
                      }`}
                    >
                      {isRealtimeL3Plus ? 'WS Realtime (>= L3)' : 'Thô 15–30p (< L3 Privacy)'}
                    </span>
                  </div>
                </div>

                {/* Telemetry Stats */}
                <div className="mt-3 grid grid-cols-2 gap-2.5 sm:grid-cols-4 text-xs">
                  <div className="rounded-xl bg-slate-50 p-2.5">
                    <div className="text-[10px] text-slate-500">Tốc độ</div>
                    <div className="mt-0.5 font-mono font-bold text-slate-900">
                      {dev.speedKmh} km/h
                    </div>
                  </div>
                  <div className="rounded-xl bg-slate-50 p-2.5">
                    <div className="flex items-center gap-1 text-[10px] text-slate-500">
                      <BatteryCharging className="h-3 w-3" />
                      <span>Ắc quy</span>
                    </div>
                    <div className="mt-0.5 font-mono font-bold text-slate-900">
                      {dev.batteryVolts.toFixed(1)} V
                    </div>
                  </div>
                  <div className="rounded-xl bg-slate-50 p-2.5">
                    <div className="flex items-center gap-1 text-[10px] text-slate-500">
                      <Signal className="h-3 w-3" />
                      <span>Tín hiệu</span>
                    </div>
                    <div className="mt-0.5 font-mono font-bold text-slate-900">
                      {dev.signalDbm} dBm
                    </div>
                  </div>
                  <div className="rounded-xl bg-slate-50 p-2.5">
                    <div className="flex items-center gap-1 text-[10px] text-slate-500">
                      <AlertOctagon className="h-3 w-3" />
                      <span>Risk Score</span>
                    </div>
                    <div
                      className={`mt-0.5 font-mono font-bold ${
                        dev.theftRiskScore >= 70 ? 'text-red-600' : 'text-slate-900'
                      }`}
                    >
                      {dev.theftRiskScore}/100
                    </div>
                  </div>
                </div>

                {/* Location & Masked PII */}
                <div className="mt-3 space-y-2 rounded-xl border border-slate-200 bg-slate-50/70 p-3 text-xs">
                  <div className="flex items-center justify-between gap-2">
                    <span className="text-slate-500">Khu vực &amp; Tọa độ:</span>
                    <span className="text-right font-semibold text-slate-900">
                      {dev.locationZone} ({dev.latitude.toFixed(4)}, {dev.longitude.toFixed(4)})
                    </span>
                  </div>
                  <div className="flex items-center justify-between gap-2">
                    <span className="text-slate-500">Biển số (che mặc định):</span>
                    <JitPiiField
                      maskedValue={dev.maskedLicensePlate}
                      entityType="VEHICLE"
                      entityId={dev.vehicleId}
                      fieldName="LICENSE_PLATE"
                      rbacScope="security_gps"
                      compact
                    />
                  </div>
                  <div className="flex items-center justify-between gap-2">
                    <span className="text-slate-500">Khách thuê ({dev.renterNameMasked}):</span>
                    <JitPiiField
                      maskedValue={dev.renterPhoneMasked}
                      entityType="BOOKING"
                      entityId={dev.bookingId}
                      fieldName="PHONE_NUMBER"
                      rbacScope="security_gps"
                      compact
                    />
                  </div>
                  <div className="flex items-center justify-between gap-2 text-[11px] text-slate-500">
                    <span className="flex items-center gap-1">
                      <Radio className="h-3 w-3" />
                      <span>Gói tin gần nhất:</span>
                    </span>
                    <span className="font-mono">{formatVietnamDateTime(dev.lastPacketAt)}</span>
                  </div>
                </div>

                {/* False Alarm Status & 1-Tap Log Controls */}
                <div className="mt-3 flex flex-wrap items-center justify-between gap-2 border-t border-slate-100 pt-3">
                  <div className="text-[11px] text-slate-600">
                    {dev.falseAlarmResponse !== 'NONE' ? (
                      <span className="font-semibold text-emerald-800">
                        ✓ Đã log cảnh báo giả: {dev.falseAlarmResponse}
                      </span>
                    ) : (
                      <span>Ghi nhận xác nhận 1 chạm từ khách thuê:</span>
                    )}
                  </div>

                  <div className="flex flex-wrap gap-1.5">
                    <button
                      type="button"
                      onClick={() => void handleLogFalseAlarm(dev, 'UNDERGROUND_BASEMENT')}
                      className="rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 text-[11px] font-semibold text-slate-700 hover:bg-slate-50"
                    >
                      Xe đỗ tầng hầm
                    </button>
                    <button
                      type="button"
                      onClick={() => void handleLogFalseAlarm(dev, 'CAR_WASH_MAINTENANCE')}
                      className="rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 text-[11px] font-semibold text-slate-700 hover:bg-slate-50"
                    >
                      Đang rửa xe / bảo dưỡng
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
