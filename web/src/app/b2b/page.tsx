'use client';

import Link from 'next/link';
import {
  ArrowRight,
  Building2,
  CalendarPlus,
  FileSpreadsheet,
  Landmark,
  ShieldCheck,
  Users,
} from 'lucide-react';
import { useLocale } from '@/components/i18n/LocaleProvider';
import { useB2bContext } from '@/components/b2b/B2bProvider';
import { formatPercent, formatVnd } from '@/lib/format';

export default function B2bExecutiveDashboardPage() {
  const { locale, t } = useLocale();
  const isEn = locale === 'en';
  const { account, employees, bookings, vatInvoices, availableCreditVnd } = useB2bContext();

  const utilizationRate =
    account.creditLimitVnd > 0 ? account.postpaidBalanceUsedVnd / account.creditLimitVnd : 0;
  const utilizationPct = Math.min(100, Math.round(utilizationRate * 100));
  const verifiedDriversCount = employees.filter(
    (e) => e.ekycNfcStatus === 'VERIFIED_NFC',
  ).length;
  const pendingApprovalCount = bookings.filter(
    (b) => b.approvalStatus === 'PENDING_DEPT_APPROVAL',
  ).length;

  return (
    <div className="space-y-6">
      {/* Executive Header */}
      <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
        <div>
          <span className="inline-flex items-center gap-1.5 rounded-full border border-[#00A9C6]/30 bg-[#E0F4F8] px-3 py-1 text-xs font-bold text-[#008BA3]">
            <Building2 className="h-3.5 w-3.5" />
            <span>{t.b2b.portalName} · {account.billingCycle}</span>
          </span>
          <h1 className="mt-2 text-2xl font-extrabold tracking-tight text-[#0F2336]">
            {isEn ? 'Executive Corporate Mobility Dashboard' : 'Tổng quan Điều hành Công tác B2B'}
          </h1>
          <p className="mt-1 text-sm text-slate-600">
            {account.companyName} · MST <code className="font-mono font-bold text-[#0F2336]">{account.taxIdMst}</code> ·{' '}
            {isEn ? 'Framework Contract:' : 'HĐ Nguyên tắc:'}{' '}
            <code className="font-mono">{account.frameworkContractCode}</code>
          </p>
        </div>

        <div className="flex flex-wrap gap-2">
          <Link
            href="/b2b/bookings"
            className="inline-flex items-center gap-1.5 rounded-xl bg-[#00A9C6] px-4 py-2.5 text-xs font-bold text-white shadow-sm transition hover:bg-[#008BA3]"
          >
            <CalendarPlus className="h-4 w-4" />
            <span>{isEn ? 'New B2B Booking' : 'Đặt xe B2B mới'}</span>
          </Link>
          <Link
            href="/b2b/billing"
            className="inline-flex items-center gap-1.5 rounded-xl border border-[#E2E8F0] bg-white px-4 py-2.5 text-xs font-bold text-[#0F2336] transition hover:bg-[#F8FAFC]"
          >
            <FileSpreadsheet className="h-4 w-4 text-[#059669]" />
            <span>{isEn ? 'VAT e-Invoice Vault' : 'Kho Hóa đơn VAT'}</span>
          </Link>
        </div>
      </div>

      {/* Credit Limit vs Postpaid Balance Gauge */}
      <section className="rounded-2xl border border-[#00A9C6]/30 bg-white p-6 shadow-sm">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="flex items-center gap-2 text-xs font-bold uppercase tracking-wider text-[#008BA3]">
              <Landmark className="h-4 w-4" />
              <span>{t.b2b.creditLimitLabel}</span>
            </div>
            <div className="mt-2 flex flex-wrap items-baseline gap-3">
              <span className="font-mono text-3xl font-extrabold text-[#0F2336]">
                {formatVnd(account.postpaidBalanceUsedVnd)}
              </span>
              <span className="text-sm font-medium text-slate-500">
                / {formatVnd(account.creditLimitVnd)} ({formatPercent(utilizationRate, 1)})
              </span>
            </div>
            <p className="mt-1 text-xs text-slate-500">
              {t.b2b.guaranteeLabel}: <strong className="font-mono text-[#0F2336]">{formatVnd(account.guaranteeDepositVnd)}</strong> ({account.guaranteeHeldAt})
            </p>
          </div>

          <div className="rounded-xl border border-[#C6EFE0] bg-[#F2FBF7] px-4 py-3 text-right">
            <div className="text-[11px] font-semibold text-[#059669]">
              {t.b2b.availableHeadroom}
            </div>
            <div className="mt-0.5 font-mono text-xl font-extrabold text-[#059669]">
              {formatVnd(availableCreditVnd)}
            </div>
            <div className="text-[10px] text-[#059669]">
              {isEn ? 'Over-limit bookings auto-blocked' : 'Tự động chặn đơn vượt hạn mức'}
            </div>
          </div>
        </div>

        {/* Gauge Bar */}
        <div className="mt-4">
          <div className="h-3.5 w-full overflow-hidden rounded-full bg-[#F8FAFC] ring-1 ring-[#E2E8F0]">
            <div
              style={{ width: `${utilizationPct}%` }}
              className={`h-full rounded-full transition-all ${
                utilizationRate >= 0.85
                  ? 'bg-red-600'
                  : utilizationRate >= 0.7
                    ? 'bg-amber-500'
                    : 'bg-[#00A9C6]'
              }`}
            />
          </div>
          <div className="mt-1.5 flex justify-between text-[11px] text-slate-500">
            <span>0 đ</span>
            <span>
              {isEn ? '70% Warning Threshold' : 'Ngưỡng cảnh báo 70%'}:{' '}
              {formatVnd(account.creditLimitVnd * 0.7)}
            </span>
            <span>
              {isEn ? 'Hard Credit Cap' : 'Trần công nợ'}: {formatVnd(account.creditLimitVnd)}
            </span>
          </div>
        </div>
      </section>

      {/* Summary KPIs */}
      <section className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <div className="rounded-2xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
          <div className="text-xs font-semibold text-slate-500">
            {isEn ? 'Authorized Drivers (NFC Ready)' : 'Tài xế nhân viên (Đạt NFC)'}
          </div>
          <div className="mt-1 font-mono text-2xl font-extrabold text-[#0F2336]">
            {verifiedDriversCount} / {employees.length}
          </div>
          <Link href="/b2b/employees" className="mt-2 inline-flex items-center gap-1 text-xs font-semibold text-[#008BA3] hover:underline">
            <span>{isEn ? 'Manage & Invite' : 'Quản lý & Mời tài xế'}</span>
            <ArrowRight className="h-3 w-3" />
          </Link>
        </div>

        <div className="rounded-2xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
          <div className="text-xs font-semibold text-slate-500">
            {isEn ? 'Active & Scheduled B2B Trips' : 'Chuyến công tác B2B'}
          </div>
          <div className="mt-1 font-mono text-2xl font-extrabold text-[#059669]">
            {bookings.length}
          </div>
          <div className="mt-2 text-xs text-slate-500">
            {isEn ? `${pendingApprovalCount} awaiting department approval` : `${pendingApprovalCount} đơn chờ trưởng bộ phận duyệt`}
          </div>
        </div>

        <div className="rounded-2xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
          <div className="text-xs font-semibold text-slate-500">
            {isEn ? 'VAT e-Invoices in Vault' : 'Hóa đơn GTGT trong Kho'}
          </div>
          <div className="mt-1 font-mono text-2xl font-extrabold text-[#008BA3]">
            {vatInvoices.length}
          </div>
          <Link href="/b2b/billing" className="mt-2 inline-flex items-center gap-1 text-xs font-semibold text-[#008BA3] hover:underline">
            <span>{isEn ? 'Download PDF & XML' : 'Tải PDF & XML ngay'}</span>
            <ArrowRight className="h-3 w-3" />
          </Link>
        </div>

        <div className="rounded-2xl border border-[#C6EFE0] bg-[#F2FBF7]/70 p-4 shadow-sm">
          <div className="flex items-center gap-1 text-xs font-semibold text-[#059669]">
            <ShieldCheck className="h-3.5 w-3.5 text-[#059669]" />
            <span>{isEn ? 'VAT Supply Compliance' : 'Chuẩn nguồn xe VAT'}</span>
          </div>
          <div className="mt-1 text-sm font-extrabold text-[#0F2336]">is_b2b_vat_ready</div>
          <div className="mt-2 text-[11px] text-slate-600">
            LEGAL_ENTITY · HKD_VAT · RESELLER
          </div>
        </div>
      </section>

      {/* Spend by Cost Center / Department */}
      <section className="rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-sm">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div>
            <h2 className="text-base font-bold text-[#0F2336]">
              {isEn
                ? 'Travel Spend by Cost Center / Department'
                : 'Chi phí Công tác theo Trung tâm Chi phí (Cost Center / Phòng ban)'}
            </h2>
            <p className="text-xs text-slate-500">
              {isEn
                ? 'Real-time monthly tracking against approved department budgets.'
                : 'Theo dõi ngân sách thực chi theo thời gian thực cho từng khối/phòng ban.'}
            </p>
          </div>
          <Link
            href="/b2b/employees"
            className="inline-flex items-center gap-1 text-xs font-semibold text-[#008BA3] hover:underline"
          >
            <Users className="h-3.5 w-3.5" />
            <span>{isEn ? 'Department Directory →' : 'Danh bạ phòng ban →'}</span>
          </Link>
        </div>

        <div className="mt-5 grid gap-4 md:grid-cols-3">
          {account.costCenters.map((cc) => {
            const pct = Math.min(100, Math.round((cc.spentMtdVnd / cc.monthlyBudgetVnd) * 100));
            return (
              <div
                key={cc.costCenterId}
                className="rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-4 text-xs"
              >
                <div className="flex items-center justify-between">
                  <span className="rounded bg-[#E0F4F8] px-2 py-0.5 font-mono text-[11px] font-bold text-[#008BA3]">
                    {cc.code}
                  </span>
                  <span className="font-mono font-bold text-slate-700">{pct}%</span>
                </div>
                <h3 className="mt-2 text-sm font-bold text-[#0F2336]">{cc.name}</h3>
                <p className="mt-0.5 text-[11px] text-slate-500">
                  {isEn ? 'Approver:' : 'Người duyệt:'} {cc.approverName}
                </p>

                <div className="mt-3 h-2 w-full overflow-hidden rounded-full bg-slate-200">
                  <div
                    style={{ width: `${pct}%` }}
                    className={`h-full rounded-full ${
                      pct >= 85 ? 'bg-amber-500' : 'bg-[#10B981]'
                    }`}
                  />
                </div>
                <div className="mt-2 flex justify-between font-mono text-[11px]">
                  <strong className="text-[#0F2336]">{formatVnd(cc.spentMtdVnd)}</strong>
                  <span className="text-slate-500">/ {formatVnd(cc.monthlyBudgetVnd)}</span>
                </div>
              </div>
            );
          })}
        </div>
      </section>

      {/* Active Corporate Trips Table */}
      <section className="overflow-hidden rounded-2xl border border-[#E2E8F0] bg-white shadow-sm">
        <div className="flex items-center justify-between border-b border-[#E2E8F0] bg-[#F8FAFC] px-5 py-3.5">
          <h2 className="text-sm font-bold text-[#0F2336]">
            {isEn ? 'Active & Upcoming Corporate Trips' : 'Chuyến đi Doanh nghiệp đang triển khai'}
          </h2>
          <Link href="/b2b/bookings" className="text-xs font-semibold text-[#008BA3] hover:underline">
            {isEn ? 'Manage all bookings →' : 'Quản lý toàn bộ đơn →'}
          </Link>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-[#E2E8F0] bg-white text-slate-500">
              <tr>
                <th className="px-4 py-3 font-semibold">Booking / Cost Center</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Vehicle & Service' : 'Phương tiện & Dịch vụ'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Authorized Driver' : 'Tài xế phụ trách'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'VAT Eligibility' : 'Chuẩn VAT'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Total All-in' : 'Tổng chi phí'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Approval' : 'Phê duyệt'}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {bookings.map((b) => (
                <tr key={b.bookingId} className="hover:bg-[#F8FAFC]">
                  <td className="px-4 py-3">
                    <div className="font-mono font-bold text-[#0F2336]">{b.bookingId}</div>
                    <div className="font-mono text-[11px] font-semibold text-[#008BA3]">{b.costCenterCode} · {b.cityCode}</div>
                  </td>
                  <td className="px-4 py-3">
                    <div className="font-semibold text-[#0F2336]">{b.vehicleTitle}</div>
                    <div className="text-[11px] text-slate-500">{b.durationLabel}</div>
                  </td>
                  <td className="px-4 py-3 font-medium text-slate-800">{b.driverName}</td>
                  <td className="px-4 py-3">
                    <span className="rounded-full border border-[#C6EFE0] bg-[#F2FBF7] px-2 py-0.5 font-mono text-[10px] font-bold text-[#059669]">
                      {b.b2bSupplierType}
                    </span>
                  </td>
                  <td className="px-4 py-3 font-mono font-bold text-[#0F2336]">
                    {formatVnd(b.totalAllInVnd)}
                  </td>
                  <td className="px-4 py-3">
                    <span
                      className={`rounded-full px-2.5 py-0.5 text-[10px] font-bold ${
                        b.approvalStatus === 'APPROVED'
                          ? 'bg-emerald-100 text-emerald-900'
                          : b.approvalStatus === 'REJECTED'
                            ? 'bg-red-100 text-red-900'
                            : 'bg-amber-100 text-amber-900'
                      }`}
                    >
                      {b.approvalStatus}
                    </span>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
    </div>
  );
}
