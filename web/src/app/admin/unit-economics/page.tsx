'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  AlertOctagon,
  AlertTriangle,
  CheckCircle2,
  ShieldAlert,
  TrendingUp,
} from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import { fetchUnitEconomics } from '@/lib/api-client';
import { formatPercent, formatVietnamDateTime, formatVnd } from '@/lib/format';
import { OFFLINE_PREVIEW_UNIT_ECONOMICS } from '@/lib/offline-preview';
import type { CityCode, DataSourceMode, UnitEconomicsReport } from '@/lib/types';

export default function AdminUnitEconomicsPage() {
  const { role } = useAdminContext();
  const [report, setReport] = useState<UnitEconomicsReport>(OFFLINE_PREVIEW_UNIT_ECONOMICS);
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState<boolean>(true);
  const [selectedCity, setSelectedCity] = useState<'ALL' | CityCode>('ALL');
  const [simulatedLossRatio, setSimulatedLossRatio] = useState<number | null>(null);

  const loadData = useCallback(async () => {
    setLoading(true);
    const res = await fetchUnitEconomics(role);
    setReport(res.data);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadData();
  }, [loadData]);

  const activeCityData =
    selectedCity === 'ALL'
      ? null
      : report.cities.find((c) => c.cityCode === selectedCity) ?? null;

  const displayGmv = activeCityData ? activeCityData.gmvVnd : report.overall.totalGmvVnd;
  const displayCm1Pct = activeCityData ? activeCityData.cm1Percent : report.overall.cm1Percent;
  const displayCm2Vnd = activeCityData ? activeCityData.cm2Vnd : report.overall.cm2Vnd;
  const baseLossRatio = activeCityData
    ? activeCityData.fineSupportLossRatio
    : report.overall.fineSupportLossRatio;
  const displayLossRatio = simulatedLossRatio ?? baseLossRatio;
  const displayPromoFraud = activeCityData
    ? activeCityData.promoFraudRate
    : report.overall.promoFraudRate;
  const displayGpsFalseAlarm = activeCityData
    ? activeCityData.gpsL3FalseAlarmRate
    : report.overall.gpsL3FalseAlarmRate;

  const breakerTripped = displayLossRatio >= report.gate2Targets.fineSupportBreakerRatio;
  const breakerWarning =
    !breakerTripped && displayLossRatio >= report.gate2Targets.fineSupportWarningRatio;

  return (
    <RbacGuard section="unit_economics">
      <div className="space-y-6">
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <span className="inline-flex items-center gap-1.5 rounded-full border border-[#C6EFE0] bg-[#F2FBF7] px-3 py-1 text-xs font-semibold text-[#059669]">
              <TrendingUp className="h-3.5 w-3.5" />
              <span>Gate 1 &amp; Gate 2 Realtime Governance • V1.5</span>
            </span>
            <h1 className="mt-2 text-2xl font-bold tracking-tight text-[#0F2336]">
              Unit Economics &amp; Circuit Breaker (SGN / HAN)
            </h1>
            <p className="mt-1 text-sm text-slate-600">
              Theo dõi hiệu quả kinh tế đơn vị theo thời gian thực: GMV, CM1 %, CM2, tỷ lệ tổn thất
              gói hỗ trợ phạt nguội (cảnh báo 70%, tự ngắt 80%), tỷ lệ gian lận ưu đãi và cảnh báo
              giả GPS L3.
            </p>
          </div>

          <div className="flex flex-wrap gap-1.5 rounded-xl border border-slate-200 bg-white p-1 shadow-sm">
            {(
              [
                { id: 'ALL', label: 'Toàn hệ thống (SGN + HAN)' },
                { id: 'SGN', label: 'TP.HCM (SGN)' },
                { id: 'HAN', label: 'Hà Nội (HAN)' },
              ] as const
            ).map((tab) => (
              <button
                key={tab.id}
                type="button"
                onClick={() => {
                  setSelectedCity(tab.id);
                  setSimulatedLossRatio(null);
                }}
                className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                  selectedCity === tab.id
                    ? 'bg-[#00A9C6] text-white shadow-sm'
                    : 'text-slate-600 hover:bg-[#F8FAFC]'
                }`}
              >
                {tab.label}
              </button>
            ))}
          </div>
        </div>

        <DataSourceBanner
          source={source}
          endpointLabel="/admin/unit-economics"
          loading={loading}
          onRefresh={() => void loadData()}
        />

        {/* Fine Support Circuit Breaker Alert Strip */}
        <section
          className={`rounded-2xl border p-5 shadow-sm ${
            breakerTripped
              ? 'border-red-300 bg-red-50 text-red-950'
              : breakerWarning
                ? 'border-amber-300 bg-amber-50 text-amber-950'
                : 'border-emerald-200 bg-emerald-50 text-emerald-950'
          }`}
        >
          <div className="flex flex-col justify-between gap-4 lg:flex-row lg:items-center">
            <div className="flex items-start gap-3">
              {breakerTripped ? (
                <AlertOctagon className="mt-0.5 h-6 w-6 shrink-0 text-red-600" />
              ) : breakerWarning ? (
                <AlertTriangle className="mt-0.5 h-6 w-6 shrink-0 text-amber-600" />
              ) : (
                <CheckCircle2 className="mt-0.5 h-6 w-6 shrink-0 text-emerald-600" />
              )}
              <div>
                <div className="flex flex-wrap items-center gap-2">
                  <h2 className="text-sm font-extrabold">
                    Fine Support Pilot Circuit Breaker:{' '}
                    {breakerTripped
                      ? 'ĐÃ TỰ ĐỘNG NGẮT GÓI (>= 80%)'
                      : breakerWarning
                        ? 'CẢNH BÁO VÀNG (70% – 79,9%)'
                        : 'HOẠT ĐỘNG AN TOÀN (< 70%)'}
                  </h2>
                  <span className="rounded-full bg-white/80 px-2.5 py-0.5 font-mono text-xs font-bold">
                    fine_support_loss_ratio = {formatPercent(displayLossRatio, 1)}
                  </span>
                </div>
                <p className="mt-1 text-xs opacity-90">
                  Ngưỡng quản trị Gate 2: Cảnh báo vàng tại{' '}
                  <strong>{formatPercent(report.gate2Targets.fineSupportWarningRatio, 0)}</strong> ·
                  Tự động khóa <code>flag_v15_fine_support_pilot = false</code> tại{' '}
                  <strong>{formatPercent(report.gate2Targets.fineSupportBreakerRatio, 0)}</strong>.
                </p>
              </div>
            </div>

            {/* Interactive Stress Test Simulator */}
            <div className="rounded-xl border border-black/10 bg-white/80 px-4 py-2.5 text-xs text-slate-800">
              <div className="flex items-center justify-between gap-3">
                <label htmlFor="loss-ratio-sim" className="font-semibold">
                  Mô phỏng Stress ngưỡng ngắt:
                </label>
                <span className="font-mono font-bold">{formatPercent(displayLossRatio, 1)}</span>
              </div>
              <div className="mt-1.5 flex items-center gap-2">
                <input
                  id="loss-ratio-sim"
                  type="range"
                  min={0.3}
                  max={0.95}
                  step={0.01}
                  value={displayLossRatio}
                  onChange={(e) => setSimulatedLossRatio(Number(e.target.value))}
                  className="w-40 accent-[#00A9C6]"
                />
                {simulatedLossRatio !== null && (
                  <button
                    type="button"
                    onClick={() => setSimulatedLossRatio(null)}
                    className="text-[11px] font-semibold text-[#008BA3] underline"
                  >
                    Về thực tế
                  </button>
                )}
              </div>
            </div>
          </div>
        </section>

        {/* Core Gate 2 KPI Grid */}
        <section className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
          <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <div className="text-xs font-semibold text-slate-500">Tổng giá trị giao dịch (GMV)</div>
            <div className="mt-1.5 font-mono text-2xl font-extrabold text-slate-950">
              {formatVnd(displayGmv)}
            </div>
            <div className="mt-2 text-[11px] text-slate-500">
              Cập nhật lúc: {formatVietnamDateTime(report.asOfTimestamp)}
            </div>
          </div>

          <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <div className="flex items-center justify-between">
              <span className="text-xs font-semibold text-slate-500">Biên lợi nhuận gộp CM1 %</span>
              <span
                className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                  displayCm1Pct >= report.gate2Targets.minCm1Percent
                    ? 'bg-emerald-100 text-emerald-900'
                    : 'bg-red-100 text-red-900'
                }`}
              >
                Mục tiêu ≥ {formatPercent(report.gate2Targets.minCm1Percent, 1)}
              </span>
            </div>
            <div className="mt-1.5 font-mono text-2xl font-extrabold text-drivo-emerald">
              {formatPercent(displayCm1Pct, 1)}
            </div>
            <div className="mt-2 text-[11px] text-slate-500">
              Đảm bảo CM1 &gt; 0 cho cả gói 12h đội xe có nhân sự và thuê ngày.
            </div>
          </div>

          <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <div className="flex items-center justify-between">
              <span className="text-xs font-semibold text-slate-500">
                Biên sau ưu đãi CM2 (Sau Kho ưu đãi)
              </span>
              <span
                className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                  displayCm2Vnd > report.gate2Targets.minCm2Vnd
                    ? 'bg-emerald-100 text-emerald-900'
                    : 'bg-red-100 text-red-900'
                }`}
              >
                Mục tiêu &gt; 0 đ
              </span>
            </div>
            <div className="mt-1.5 font-mono text-2xl font-extrabold text-slate-950">
              {formatVnd(displayCm2Vnd)}
            </div>
            <div className="mt-2 text-[11px] text-slate-500">
              Được bảo vệ trực tiếp bởi CM2 Guard trên mọi mã giảm giá.
            </div>
          </div>

          <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <div className="flex items-center justify-between">
              <span className="text-xs font-semibold text-slate-500">
                Tỷ lệ gian lận ưu đãi (promo_fraud_rate)
              </span>
              <span
                className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                  displayPromoFraud <= report.gate2Targets.maxPromoFraudRate
                    ? 'bg-emerald-100 text-emerald-900'
                    : 'bg-red-100 text-red-900'
                }`}
              >
                Trần ≤ {formatPercent(report.gate2Targets.maxPromoFraudRate, 1)}
              </span>
            </div>
            <div className="mt-1.5 font-mono text-2xl font-extrabold text-slate-950">
              {formatPercent(displayPromoFraud, 2)}
            </div>
            <div className="mt-2 text-[11px] text-slate-500">
              Chặn tự giao dịch bởi Anti-Fraud Relationship Graph.
            </div>
          </div>

          <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <div className="flex items-center justify-between">
              <span className="text-xs font-semibold text-slate-500">
                Cảnh báo giả GPS L3 (gps_l3_false_alarm_rate)
              </span>
              <span
                className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                  displayGpsFalseAlarm <= report.gate2Targets.maxGpsL3FalseAlarmRate
                    ? 'bg-emerald-100 text-emerald-900'
                    : 'bg-amber-100 text-amber-900'
                }`}
              >
                Trần ≤ {formatPercent(report.gate2Targets.maxGpsL3FalseAlarmRate, 1)}
              </span>
            </div>
            <div className="mt-1.5 font-mono text-2xl font-extrabold text-slate-950">
              {formatPercent(displayGpsFalseAlarm, 2)}
            </div>
            <div className="mt-2 text-[11px] text-slate-500">
              Đã tích hợp nút xác nhận 1 chạm tầng hầm / rửa xe cho khách thuê.
            </div>
          </div>

          <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <div className="flex items-center justify-between">
              <span className="text-xs font-semibold text-slate-500">
                Trạng thái Circuit Breaker Phạt nguội
              </span>
              <ShieldAlert className="h-4 w-4 text-[#008BA3]" />
            </div>
            <div className="mt-1.5 font-mono text-2xl font-extrabold text-slate-950">
              {formatPercent(displayLossRatio, 1)}
            </div>
            <div className="mt-2 h-2 w-full overflow-hidden rounded-full bg-slate-100">
              <div
                style={{ width: `${Math.min(100, Math.round(displayLossRatio * 100))}%` }}
                className={`h-full transition-all ${
                  breakerTripped
                    ? 'bg-red-600'
                    : breakerWarning
                      ? 'bg-amber-500'
                      : 'bg-drivo-emerald'
                }`}
              />
            </div>
          </div>
        </section>

        {/* Per-City Breakdown Table (SGN vs HAN) */}
        <section className="overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm">
          <div className="border-b border-slate-200 bg-slate-50 px-5 py-3.5">
            <h2 className="text-sm font-bold text-slate-900">
              Bảng đối chiếu Hiệu quả Đơn vị theo Thành phố (SGN TP.HCM vs HAN Hà Nội)
            </h2>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-200 bg-slate-50/60 text-slate-600">
                <tr>
                  <th className="px-4 py-3 font-semibold">Thành phố / Cờ Gate</th>
                  <th className="px-4 py-3 font-semibold">Xe / Chuyến</th>
                  <th className="px-4 py-3 font-semibold">GMV</th>
                  <th className="px-4 py-3 font-semibold">CM1 %</th>
                  <th className="px-4 py-3 font-semibold">CM2</th>
                  <th className="px-4 py-3 font-semibold">Loss Ratio Phạt</th>
                  <th className="px-4 py-3 font-semibold">Promo Fraud</th>
                  <th className="px-4 py-3 font-semibold">GPS L3 False</th>
                  <th className="px-4 py-3 font-semibold">Repeat 90d / NPS</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {report.cities.map((city) => {
                  const isWarn =
                    city.fineSupportLossRatio >= report.gate2Targets.fineSupportWarningRatio;
                  const isTrip =
                    city.fineSupportLossRatio >= report.gate2Targets.fineSupportBreakerRatio;
                  return (
                    <tr key={city.cityCode} className="hover:bg-slate-50/70">
                      <td className="px-4 py-3">
                        <div className="font-bold text-slate-900">
                          {city.cityCode} — {city.cityName}
                        </div>
                        <code className="text-[10px] text-slate-500">{city.activeGateFlag}</code>
                      </td>
                      <td className="px-4 py-3 font-mono text-slate-700">
                        {city.activeVehicles} xe · {city.monthlyTrips} đơn
                      </td>
                      <td className="px-4 py-3 font-mono font-bold text-slate-900">
                        {formatVnd(city.gmvVnd)}
                      </td>
                      <td className="px-4 py-3 font-mono font-bold text-drivo-emerald">
                        {formatPercent(city.cm1Percent, 1)}
                      </td>
                      <td className="px-4 py-3 font-mono font-semibold text-slate-900">
                        {formatVnd(city.cm2Vnd)}
                      </td>
                      <td className="px-4 py-3">
                        <span
                          className={`rounded-full px-2 py-0.5 font-mono text-[11px] font-bold ${
                            isTrip
                              ? 'bg-red-100 text-red-900'
                              : isWarn
                                ? 'bg-amber-100 text-amber-900'
                                : 'bg-emerald-100 text-emerald-900'
                          }`}
                        >
                          {formatPercent(city.fineSupportLossRatio, 1)}
                        </span>
                      </td>
                      <td className="px-4 py-3 font-mono text-slate-700">
                        {formatPercent(city.promoFraudRate, 2)}
                      </td>
                      <td className="px-4 py-3 font-mono text-slate-700">
                        {formatPercent(city.gpsL3FalseAlarmRate, 2)}
                      </td>
                      <td className="px-4 py-3 font-mono text-slate-700">
                        {formatPercent(city.repeat90dRate, 1)} · NPS {city.nps}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </section>
      </div>
    </RbacGuard>
  );
}
