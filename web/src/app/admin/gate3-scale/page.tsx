'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  CheckCircle2,
  Cpu,
  Gauge,
  KeyRound,
  LifeBuoy,
  Lock,
  ShieldAlert,
  TrendingUp,
} from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import { formatPercent, formatVietnamDateTime, formatVnd } from '@/lib/format';
import { fetchGate3Scorecard } from '@/lib/v20-api';
import { OFFLINE_PREVIEW_GATE3_SCORECARD } from '@/lib/v20-preview';
import type { DataSourceMode, Gate3ScorecardReport } from '@/lib/types';

export default function AdminGate3ScalePage() {
  const { role } = useAdminContext();
  const [report, setReport] = useState<Gate3ScorecardReport>(OFFLINE_PREVIEW_GATE3_SCORECARD);
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState<boolean>(true);

  const loadScorecard = useCallback(async () => {
    setLoading(true);
    const res = await fetchGate3Scorecard(role);
    setReport(res.data);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadScorecard();
  }, [loadScorecard]);

  const tripsPass = report.metrics.monthlyTripsTotal >= report.targets.minMonthlyTrips;
  const burnPass = report.metrics.burnMultiple <= report.targets.maxBurnMultiple;
  const citiesCm1Pass =
    report.metrics.citiesWithPositiveCm1 >= report.targets.minCitiesPositiveCm1;
  const iotSlaPass = report.metrics.tier2IotUnlockSla >= report.targets.minTier2IotUnlockSla;
  const socSlaPass =
    report.metrics.socL4P95ResponseMinutes < report.targets.maxSocL4ResponseMinutes;
  const mlProgressPct = Math.min(
    100,
    Math.round(
      (report.trustScoreMlV2.labeledCompletedTrips /
        report.trustScoreMlV2.minLabeledTripsRequired) *
        100,
    ),
  );

  return (
    <RbacGuard section="gate3_scale">
      <div className="space-y-6">
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <span className="inline-flex items-center gap-1.5 rounded-full border border-[#00A9C6]/30 bg-[#E0F4F8] px-3 py-1 text-xs font-extrabold text-[#008BA3]">
              <Gauge className="h-3.5 w-3.5" />
              <span>PHASE 3 V2.0 · GATE 3 EXECUTIVE SCORECARD (5 CITIES)</span>
            </span>
            <h1 className="mt-2 text-2xl font-extrabold tracking-tight text-[#0F2336]">
              Bảng điểm Điều hành Gate 3 &amp; Quy mô 5 Thành phố
            </h1>
            <p className="mt-1 text-sm text-slate-600">
              Giám sát tổng thể KPI Mở rộng Toàn quốc: Chuyến/tháng, Burn Multiple, Số thành phố đạt
              CM1 &gt; 0, SLA Chìa khóa số Tier-2 IoT, SLA SOC L4, Cổng ML Trust Score v2 và Mạng
              lưới Cứu hộ 24/7 tại SGN · HAN · DAD · CXR · PQC.
            </p>
          </div>

          <div
            className={`inline-flex items-center gap-2 rounded-xl border px-4 py-2.5 text-xs font-extrabold shadow-sm ${
              report.overallGate3Ready
                ? 'border-emerald-300 bg-emerald-50 text-emerald-900'
                : 'border-amber-300 bg-amber-50 text-amber-900'
            }`}
          >
            <CheckCircle2 className="h-4 w-4 text-emerald-600" />
            <span>
              {report.overallGate3Ready ? 'GATE 3 TARGETS: ON TRACK' : 'GATE 3: MONITORING'}
            </span>
          </div>
        </div>

        <DataSourceBanner
          source={source}
          endpointLabel="/admin/gate3-scorecard"
          loading={loading}
          onRefresh={() => void loadScorecard()}
        />

        {/* Core Gate 3 KPI Cards */}
        <section className="grid gap-4 sm:grid-cols-2 xl:grid-cols-5">
          {/* 1. Monthly Trips >= 5,000 */}
          <div className="rounded-2xl border border-slate-200 bg-white p-4 shadow-sm">
            <div className="flex items-center justify-between gap-1">
              <span className="text-xs font-semibold text-slate-500">Chuyến hoàn tất / tháng</span>
              <span
                className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                  tripsPass ? 'bg-emerald-100 text-emerald-900' : 'bg-amber-100 text-amber-900'
                }`}
              >
                ≥ 5.000
              </span>
            </div>
            <div className="mt-2 font-mono text-2xl font-extrabold text-slate-950">
              {report.metrics.monthlyTripsTotal.toLocaleString('vi-VN')}
            </div>
            <div className="mt-1 text-[11px] text-slate-500">
              Tỷ trọng B2B GMV: {formatPercent(report.metrics.b2bGmvShareRate, 1)}
            </div>
          </div>

          {/* 2. Burn Multiple <= 2.0 */}
          <div className="rounded-2xl border border-slate-200 bg-white p-4 shadow-sm">
            <div className="flex items-center justify-between gap-1">
              <span className="text-xs font-semibold text-slate-500">Burn Multiple</span>
              <span
                className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                  burnPass ? 'bg-emerald-100 text-emerald-900' : 'bg-red-100 text-red-900'
                }`}
              >
                ≤ {report.targets.maxBurnMultiple.toFixed(1)}x
              </span>
            </div>
            <div className="mt-2 font-mono text-2xl font-extrabold text-drivo-emerald">
              {report.metrics.burnMultiple.toFixed(2)}x
            </div>
            <div className="mt-1 text-[11px] text-slate-500">
              Hiệu quả vốn tăng trưởng Gate 3
            </div>
          </div>

          {/* 3. Cities with CM1 > 0 >= 2 */}
          <div className="rounded-2xl border border-slate-200 bg-white p-4 shadow-sm">
            <div className="flex items-center justify-between gap-1">
              <span className="text-xs font-semibold text-slate-500">Thành phố CM1 &gt; 0</span>
              <span
                className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                  citiesCm1Pass ? 'bg-emerald-100 text-emerald-900' : 'bg-amber-100 text-amber-900'
                }`}
              >
                ≥ {report.targets.minCitiesPositiveCm1} / 5 TP
              </span>
            </div>
            <div className="mt-2 font-mono text-2xl font-extrabold text-slate-950">
              {report.metrics.citiesWithPositiveCm1} / 5 TP
            </div>
            <div className="mt-1 text-[11px] text-slate-500">
              SGN · HAN · DAD · CXR dương CM1
            </div>
          </div>

          {/* 4. Tier-2 IoT Unlock SLA >= 99.5% */}
          <div className="rounded-2xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
            <div className="flex items-center justify-between gap-1">
              <span className="flex items-center gap-1 text-xs font-semibold text-slate-500">
                <KeyRound className="h-3.5 w-3.5 text-[#008BA3]" />
                <span>Tier-2 IoT Unlock</span>
              </span>
              <span
                className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                  iotSlaPass ? 'bg-[#F2FBF7] text-[#059669]' : 'bg-red-100 text-red-900'
                }`}
              >
                ≥ 99,5%
              </span>
            </div>
            <div className="mt-2 font-mono text-2xl font-extrabold text-[#008BA3]">
              {formatPercent(report.metrics.tier2IotUnlockSla, 2)}
            </div>
            <div className="mt-1 text-[10px] text-slate-500">
              L1 BLE {formatPercent(report.metrics.tier2FallbackBreakdown.l1Ble4gRate, 1)} · L2 OTP{' '}
              {formatPercent(report.metrics.tier2FallbackBreakdown.l2KeypadOtpRate, 2)} · L3 Box{' '}
              {formatPercent(report.metrics.tier2FallbackBreakdown.l3EmergencyKeyboxRate, 2)}
            </div>
          </div>

          {/* 5. L4 SOC Response SLA < 10m */}
          <div className="rounded-2xl border border-slate-200 bg-white p-4 shadow-sm">
            <div className="flex items-center justify-between gap-1">
              <span className="flex items-center gap-1 text-xs font-semibold text-slate-500">
                <ShieldAlert className="h-3.5 w-3.5 text-rose-600" />
                <span>L4 SOC Response</span>
              </span>
              <span
                className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                  socSlaPass ? 'bg-emerald-100 text-emerald-900' : 'bg-red-100 text-red-900'
                }`}
              >
                &lt; 10 phút
              </span>
            </div>
            <div className="mt-2 font-mono text-2xl font-extrabold text-drivo-emerald">
              {report.metrics.socL4P50ResponseMinutes.toFixed(1)}p
              <span className="ml-1 text-xs font-semibold text-slate-500">
                (P95: {report.metrics.socL4P95ResponseMinutes.toFixed(1)}p)
              </span>
            </div>
            <div className="mt-1 text-[11px] text-slate-500">
              Phủ Dual-GPS: {formatPercent(report.metrics.dualGpsFleetCoverageRate, 1)} (Mục tiêu ≥ 30%)
            </div>
          </div>
        </section>

        {/* Trust Score ML v2 Champion-Challenger Hard Gate (>= 10,000 labeled trips) */}
        <section className="rounded-2xl border border-[#00A9C6]/30 bg-white p-6 shadow-sm">
          <div className="flex flex-wrap items-start justify-between gap-4 border-b border-slate-100 pb-4">
            <div>
              <span className="inline-flex items-center gap-1.5 rounded-full border border-[#00A9C6]/30 bg-[#E0F4F8] px-3 py-1 text-xs font-bold text-[#008BA3]">
                <Cpu className="h-3.5 w-3.5" />
                <span>TRUST SCORE ML V2 · CHAMPION–CHALLENGER GOVERNANCE</span>
              </span>
              <h2 className="mt-2 text-base font-bold text-[#0F2336]">
                Cổng Cứng Dữ liệu Gán nhãn (≥ 10.000 chuyến hoàn tất trước ACTIVE_DECISION)
              </h2>
              <p className="mt-1 text-xs text-slate-600">
                Chỉ sử dụng tín hiệu hợp pháp phát sinh trên Drivo (<strong>không sử dụng dữ liệu CIC / BHXH</strong>),
                xuất Top 3 Reason Codes giải trình song ngữ và bảo toàn quyền kháng nghị con người
                theo Luật 91/2025.
              </p>
            </div>

            <div className="flex flex-col items-end gap-1">
              <span className="inline-flex items-center gap-1.5 rounded-full bg-amber-100 px-3 py-1 font-mono text-xs font-extrabold text-amber-950">
                <Lock className="h-3.5 w-3.5" />
                <span>{report.trustScoreMlV2.decisionMode}</span>
              </span>
              {report.trustScoreMlV2.activeDecisionBlockedByGate && (
                <span className="text-[11px] font-semibold text-red-700">
                  ACTIVE_DECISION HARD-BLOCKED (&lt; 10.000 chuyến)
                </span>
              )}
            </div>
          </div>

          <div className="mt-4 grid gap-5 lg:grid-cols-12">
            <div className="space-y-3 lg:col-span-5">
              <div className="flex items-center justify-between text-xs font-bold text-slate-800">
                <span>Tiến độ chuyến hoàn tất gán nhãn</span>
                <span className="font-mono text-[#008BA3]">
                  {report.trustScoreMlV2.labeledCompletedTrips.toLocaleString('vi-VN')} /{' '}
                  {report.trustScoreMlV2.minLabeledTripsRequired.toLocaleString('vi-VN')} ({mlProgressPct}%)
                </span>
              </div>
              <div className="h-3 w-full overflow-hidden rounded-full bg-slate-100">
                <div
                  style={{ width: `${mlProgressPct}%` }}
                  className="h-full rounded-full bg-[#00A9C6]"
                />
              </div>

              <div className="grid grid-cols-3 gap-2.5 pt-2 text-xs">
                <div className="rounded-xl bg-[#F8FAFC] p-3">
                  <div className="text-[10px] text-slate-500">Champion Rule v1 AUC</div>
                  <div className="mt-0.5 font-mono text-base font-extrabold text-[#0F2336]">
                    {report.trustScoreMlV2.championRuleV1Auc.toFixed(3)}
                  </div>
                </div>
                <div className="rounded-xl border border-[#00A9C6]/25 bg-[#E0F4F8]/60 p-3">
                  <div className="text-[10px] text-[#008BA3]">Challenger ML v2 AUC</div>
                  <div className="mt-0.5 font-mono text-base font-extrabold text-[#0F2336]">
                    {report.trustScoreMlV2.challengerMlV2Auc.toFixed(3)}
                  </div>
                </div>
                <div className="rounded-xl bg-[#F2FBF7] p-3">
                  <div className="text-[10px] text-slate-500">Brier Calibration</div>
                  <div className="mt-0.5 font-mono text-base font-extrabold text-[#059669]">
                    {report.trustScoreMlV2.calibrationBrierScore.toFixed(3)}
                  </div>
                </div>
              </div>
            </div>

            <div className="space-y-2 rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-4 text-xs lg:col-span-7">
              <div className="font-bold text-[#0F2336]">
                Mẫu Top 3 Explainable Reason Codes (Bắt buộc giải trình minh bạch VI / EN)
              </div>
              <ul className="space-y-2">
                {report.trustScoreMlV2.topReasonCodesSample.map((rc) => (
                  <li key={rc.code} className="rounded-lg bg-white p-2.5 ring-1 ring-[#E2E8F0]">
                    <span className="rounded bg-[#E0F4F8] px-1.5 py-0.5 font-mono text-[10px] font-bold text-[#008BA3]">
                      {rc.code}
                    </span>
                    <p className="mt-1 font-medium text-slate-900">{rc.labelVi}</p>
                    <p className="text-[11px] text-slate-500">{rc.labelEn}</p>
                  </li>
                ))}
              </ul>
            </div>
          </div>
        </section>

        {/* 5-City Scale & 24/7 Rescue Network Status Table */}
        <section className="overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm">
          <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 bg-slate-50 px-5 py-3.5">
            <div className="flex items-center gap-2">
              <TrendingUp className="h-4 w-4 text-drivo-emerald" />
              <h2 className="text-sm font-bold text-slate-950">
                Hiệu quả 5 Thành phố (SGN · HAN · DAD · CXR · PQC) &amp; Mạng lưới Cứu hộ 24/7
              </h2>
            </div>
            <span className="font-mono text-[11px] text-slate-500">
              Cập nhật: {formatVietnamDateTime(report.asOfTimestamp)}
            </span>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-200 bg-white text-slate-500">
                <tr>
                  <th className="px-4 py-3 font-semibold">Thành phố / Hub</th>
                  <th className="px-4 py-3 font-semibold">Xe / Chuyến tháng</th>
                  <th className="px-4 py-3 font-semibold">CM1 % &amp; CM2</th>
                  <th className="px-4 py-3 font-semibold">Dual-GPS &amp; Tier-2 IoT</th>
                  <th className="px-4 py-3 font-semibold">Đối tác Cứu hộ 24/7</th>
                  <th className="px-4 py-3 font-semibold">SLA Cứu hộ</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {report.cities.map((c) => {
                  const cm1Positive = c.cm1Percent > 0;
                  return (
                    <tr key={c.cityCode} className="hover:bg-slate-50/70">
                      <td className="px-4 py-3">
                        <div className="flex items-center gap-2">
                          <span className="rounded bg-[#0F2336] px-1.5 py-0.5 font-mono text-[10px] font-bold text-white">
                            {c.cityCode}
                          </span>
                          <span className="font-bold text-slate-950">{c.cityName}</span>
                        </div>
                        <div className="mt-0.5 text-[11px] text-slate-500">{c.regionLabel}</div>
                      </td>
                      <td className="px-4 py-3 font-mono text-slate-800">
                        <strong>{c.activeVehicles}</strong> xe ·{' '}
                        <strong>{c.monthlyTrips.toLocaleString('vi-VN')}</strong> chuyến
                      </td>
                      <td className="px-4 py-3 font-mono">
                        <span
                          className={`rounded-full px-2 py-0.5 text-[11px] font-extrabold ${
                            cm1Positive
                              ? 'bg-emerald-100 text-emerald-900'
                              : 'bg-amber-100 text-amber-900'
                          }`}
                        >
                          CM1 {c.cm1Percent > 0 ? `+${c.cm1Percent.toFixed(1)}%` : `${c.cm1Percent.toFixed(1)}%`}
                        </span>
                        <div className="mt-1 text-[11px] text-slate-600">
                          CM2: {formatVnd(c.cm2Vnd)}
                        </div>
                      </td>
                      <td className="px-4 py-3 font-mono text-[11px] text-slate-700">
                        <div>Dual-GPS: {formatPercent(c.dualGpsCoverageRate, 0)}</div>
                        <div>Tier-2 IoT: {c.tier2KeylessVehicles} xe</div>
                      </td>
                      <td className="px-4 py-3">
                        <div className="flex items-center gap-1 font-semibold text-slate-900">
                          <LifeBuoy className="h-3.5 w-3.5 text-drivo-emerald" />
                          <span>{c.rescuePartnerName}</span>
                        </div>
                        <div className="font-mono text-[11px] font-semibold text-[#008BA3]">
                          Hotline: {c.rescueHotline}
                        </div>
                      </td>
                      <td className="px-4 py-3">
                        <span className="inline-flex items-center gap-1 rounded-full bg-emerald-100 px-2.5 py-0.5 font-mono text-[10px] font-bold text-emerald-900">
                          <span>24/7 ONLINE · ~{c.avgRescueDispatchMinutes}p</span>
                        </span>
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
