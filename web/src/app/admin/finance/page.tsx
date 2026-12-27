'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  CalendarHeart,
  CheckCircle2,
  Download,
  FileSpreadsheet,
  FileText,
  Landmark,
  Lock,
  Receipt,
  Scale,
  ShieldAlert,
  X,
} from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { JitPiiField } from '@/components/admin/JitPiiField';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import {
  exportLedgerReconciliation,
  fetchFinanceReconciliation,
  fetchOwnerTaxCertificate,
  type FinanceDashboardPayload,
} from '@/lib/api-client';
import { formatPercent, formatVietnamDateTime, formatVnd } from '@/lib/format';
import { TAX_ENGINE_COPY, TGTT_CUSTODY_COPY } from '@/lib/legal';
import {
  computeDynamicFinanceBreakdown,
  getConfigNumber,
} from '@/lib/offline-preview';
import type { DataSourceMode, TaxCertificateRecord } from '@/lib/types';

function triggerFileDownload(filename: string, content: string, mimeType: string) {
  const blob = new Blob([content], { type: mimeType });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  document.body.appendChild(link);
  link.click();
  link.remove();
  URL.revokeObjectURL(url);
}

export default function AdminFinancePage() {
  const { role, configs } = useAdminContext();
  const [payload, setPayload] = useState<FinanceDashboardPayload | null>(null);
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState(true);
  const [selectedCert, setSelectedCert] = useState<TaxCertificateRecord | null>(null);
  const [certTab, setCertTab] = useState<'tax_cert' | 'einvoice'>('tax_cert');
  const [certSource, setCertSource] = useState<DataSourceMode>('offline_preview');
  const [exportNote, setExportNote] = useState<string | null>(null);

  const loadFinance = useCallback(async () => {
    setLoading(true);
    const res = await fetchFinanceReconciliation(role);
    setPayload(res.data);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadFinance();
  }, [loadFinance]);

  // All business parameters read dynamically from system_configs
  const vatRate = getConfigNumber(configs, ['tax.self_drive.vat_rate', 'tax_vat_rate']);
  const pitRate = getConfigNumber(configs, ['tax.self_drive.pit_rate', 'tax_pit_rate']);
  const totalTaxRate = vatRate + pitRate;
  const ownerCommRate = getConfigNumber(configs, ['pricing.commission.owner_rate', 'commission_owner_rate']);
  const newReserveRate = getConfigNumber(configs, ['reserve.new_owner_rate', 'rolling_reserve_new_rate']);
  const newReserveDays = getConfigNumber(configs, ['reserve.new_owner_hold_days', 'rolling_reserve_new_days']);
  const trustedReserveRate = getConfigNumber(configs, ['reserve.trusted_owner_rate', 'rolling_reserve_trusted_rate']);
  const reserveCapVnd = getConfigNumber(configs, ['reserve.cap_vnd', 'rolling_reserve_cap_vnd']);

  const ledger = payload?.ledgerReport;
  const balances = payload?.ownerBalances ?? [];
  const taxCertificates = payload?.taxCertificates ?? [];

  async function handleExportReconciliation(format: 'csv' | 'json') {
    if (!ledger) return;

    const fallbackContent =
      format === 'json'
        ? JSON.stringify(
            {
              exportedAt: new Date().toISOString(),
              asOfDate: ledger.asOfDate,
              balanced: ledger.balanced,
              totalDebitsVnd: ledger.totalDebitsVnd,
              totalCreditsVnd: ledger.totalCreditsVnd,
              pspStatementTotalVnd: ledger.pspStatementTotalVnd,
              varianceVnd: ledger.varianceVnd,
              pendingEarningsTotalVnd: ledger.pendingEarningsTotalVnd,
              rollingReserveTotalVnd: ledger.rollingReserveTotalVnd,
              journals: ledger.journals,
            },
            null,
            2,
          )
        : [
            '\uFEFFjournalId,bookingRef,pspRef,debitVnd,creditVnd,pspStatementVnd,varianceVnd,status,payoutStatus',
            ...ledger.journals.map(
              (j) =>
                `${j.journalId},${j.referenceId},${j.pspTransactionRef},${j.debitTotalVnd},${j.creditTotalVnd},${j.pspStatementAmountVnd},${j.debitTotalVnd - j.pspStatementAmountVnd},${j.reconciliationStatus},${j.payoutStatus}`,
            ),
          ].join('\n');

    const res = await exportLedgerReconciliation(role, format, fallbackContent);
    triggerFileDownload(
      res.data.filename,
      res.data.content,
      format === 'csv' ? 'text/csv;charset=utf-8' : 'application/json;charset=utf-8',
    );
    setExportNote(
      `Đã xuất tệp đối soát ${res.data.filename} (${res.source === 'live' ? 'Backend Live' : 'Offline Preview'}).`,
    );
  }

  async function handlePreviewCertificate(
    record: TaxCertificateRecord,
    initialTab: 'tax_cert' | 'einvoice' = 'tax_cert',
  ) {
    const res = await fetchOwnerTaxCertificate(role, record.ownerId, record.period);
    setCertSource(res.source);
    setCertTab(initialTab);
    const netBase = record.rentalAmountVnd + record.deliveryAmountVnd + record.refundAdjustmentBaseVnd;
    const vat = Math.round(netBase * vatRate);
    const pit = Math.round(netBase * pitRate);
    const platformFee = Math.round(record.rentalAmountVnd * ownerCommRate);
    setSelectedCert({
      ...(res.data ?? record),
      ownerNameMasked: record.ownerNameMasked,
      bookingCode: record.bookingCode,
      eInvoiceNumber: record.eInvoiceNumber ?? `HDGTGT-DRV-${record.period.replace('-', '')}`,
      platformFeeVnd: platformFee,
      ownerGrossVnd: netBase,
      vatWithheldVnd: vat,
      pitWithheldVnd: pit,
      totalTaxWithheldVnd: vat + pit,
    });
  }

  const dynamicTaxTotals = taxCertificates.reduce(
    (acc, rec) => {
      const netBase = rec.rentalAmountVnd + rec.deliveryAmountVnd + rec.refundAdjustmentBaseVnd;
      const vat = Math.round(netBase * vatRate);
      const pit = Math.round(netBase * pitRate);
      return {
        gross: acc.gross + netBase,
        vat: acc.vat + vat,
        pit: acc.pit + pit,
        total: acc.total + vat + pit,
      };
    },
    { gross: 0, vat: 0, pit: 0, total: 0 },
  );

  return (
    <RbacGuard section="finance">
      <div className="space-y-6">
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <h1 className="text-2xl font-bold tracking-tight text-[#0F2336]">
              Sổ cái kép T+1, Đối soát TGTT &amp; Tax Engine (NĐ 117/2025)
            </h1>
            <p className="mt-1 text-sm text-slate-600">
              Đối soát Nợ/Có khớp sao kê TGTT kèm xuất CSV/JSON, quản lý{' '}
              <strong>Thu nhập chờ thanh toán</strong> (<code>pending_earnings</code>),{' '}
              <strong>Số dư đối soát</strong> (<code>reconciliation_balance</code>), Rolling
              Reserve, Ký quỹ cam kết Lễ Tết và Chứng từ / Hóa đơn điện tử.
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <button
              type="button"
              onClick={() => void handleExportReconciliation('csv')}
              className="inline-flex items-center gap-1.5 rounded-lg border border-[#E2E8F0] bg-white px-3.5 py-2 text-xs font-semibold text-[#0F2336] shadow-sm hover:bg-[#F8FAFC]"
            >
              <Download className="h-3.5 w-3.5 text-[#059669]" />
              <span>Xuất đối soát CSV</span>
            </button>
            <button
              type="button"
              onClick={() => void handleExportReconciliation('json')}
              className="inline-flex items-center gap-1.5 rounded-lg border border-[#E2E8F0] bg-white px-3.5 py-2 text-xs font-semibold text-[#0F2336] shadow-sm hover:bg-[#F8FAFC]"
            >
              <Download className="h-3.5 w-3.5 text-[#008BA3]" />
              <span>Xuất đối soát JSON</span>
            </button>
          </div>
        </div>

        <DataSourceBanner
          source={source}
          endpointLabel="/admin/ledger/reconciliation"
          loading={loading}
          onRefresh={loadFinance}
        />

        {exportNote && (
          <div className="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-2.5 text-xs font-semibold text-emerald-900">
            {exportNote}
          </div>
        )}

        {/* Legal custody reminder */}
        <div className="rounded-xl border border-[#00A9C6]/30 bg-[#E0F4F8]/60 p-4 text-xs leading-relaxed text-slate-700">
          <div className="flex items-center gap-2 font-bold text-[#008BA3]">
            <Landmark className="h-4 w-4" />
            <span>Nguyên tắc Dòng tiền Hợp pháp (NĐ 52/2024 &amp; TT 40/2024/TT-NHNN)</span>
          </div>
          <p className="mt-1">{TGTT_CUSTODY_COPY}</p>
        </div>

        {/* Top KPI Cards */}
        {ledger && (
          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
            <div className="rounded-2xl border border-slate-200 bg-white p-4 shadow-sm">
              <div className="flex items-center justify-between text-xs text-slate-500">
                <span>Bất biến Sổ cái kép (Nợ = Có)</span>
                <Scale className="h-4 w-4 text-drivo-emerald" />
              </div>
              <div className="mt-2 font-mono text-lg font-extrabold text-slate-900">
                {formatVnd(ledger.totalDebitsVnd)}
              </div>
              <div className="mt-1 flex items-center gap-1 text-[11px] font-semibold text-emerald-700">
                <CheckCircle2 className="h-3.5 w-3.5" />
                <span>
                  {ledger.balanced
                    ? 'Cân đối SUM(Debit) === SUM(Credit)'
                    : 'Cảnh báo lệch sổ cái'}
                </span>
              </div>
            </div>

            <div className="rounded-2xl border border-slate-200 bg-white p-4 shadow-sm">
              <div className="text-xs text-slate-500">Chênh lệch đối soát sao kê TGTT</div>
              <div
                className={`mt-2 font-mono text-lg font-extrabold ${
                  ledger.varianceVnd === 0 ? 'text-drivo-emerald' : 'text-red-700'
                }`}
              >
                {formatVnd(ledger.varianceVnd)}
              </div>
              <div className="mt-1 text-[11px] text-slate-500">
                Sao kê TGTT: {formatVnd(ledger.pspStatementTotalVnd)} (ngày {ledger.asOfDate})
              </div>
            </div>

            <div className="rounded-2xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
              <div className="text-xs text-slate-500">Tổng Thu nhập chờ thanh toán</div>
              <div className="mt-2 font-mono text-lg font-extrabold text-[#008BA3]">
                {formatVnd(ledger.pendingEarningsTotalVnd)}
              </div>
              <div className="mt-1 text-[11px] text-slate-500">
                <code>pending_earnings</code> · Chi trả T+1 sau cửa sổ 24h
              </div>
            </div>

            <div className="rounded-2xl border border-slate-200 bg-white p-4 shadow-sm">
              <div className="text-xs text-slate-500">Rolling Reserve đang trích giữ</div>
              <div className="mt-2 font-mono text-lg font-extrabold text-amber-700">
                {formatVnd(ledger.rollingReserveTotalVnd)}
              </div>
              <div className="mt-1 text-[11px] text-slate-500">
                Mới: {formatPercent(newReserveRate, 0)}/{newReserveDays}d · Uy tín:{' '}
                {formatPercent(trustedReserveRate, 0)} (trần {formatVnd(reserveCapVnd)})
              </div>
            </div>
          </div>
        )}

        {/* Section 1: Double-Entry Ledger T+1 <-> PSP Reconciliation Table */}
        <section className="overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm">
          <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 bg-slate-50 px-5 py-4">
            <div>
              <h2 className="text-sm font-bold text-slate-900">
                1. Bảng Đối soát Sổ cái kép T+1 ↔ Sao kê TGTT (Tính toán động theo system_configs)
              </h2>
              <p className="text-xs text-slate-500">
                Thuế suất hiện hành {formatPercent(totalTaxRate)} (GTGT {formatPercent(vatRate)} +
                TNCN {formatPercent(pitRate)}), hoa hồng chủ xe {formatPercent(ownerCommRate)}.
              </p>
            </div>
            <span className="inline-flex items-center gap-1 rounded-full bg-emerald-50 px-2.5 py-1 text-[11px] font-semibold text-emerald-800">
              <FileSpreadsheet className="h-3.5 w-3.5" />
              <span>Tất cả giá trị VND nguyên</span>
            </span>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-200 bg-white text-[11px] uppercase tracking-wider text-slate-500">
                <tr>
                  <th className="px-4 py-3 font-semibold">Mã Bút toán / Hợp đồng</th>
                  <th className="px-4 py-3 font-semibold">Chủ xe &amp; Hạng</th>
                  <th className="px-4 py-3 text-right font-semibold">Nợ / Có Sổ cái</th>
                  <th className="px-4 py-3 text-right font-semibold">Sao kê TGTT</th>
                  <th className="px-4 py-3 text-right font-semibold">Thuế NĐ 117 (động)</th>
                  <th className="px-4 py-3 text-right font-semibold">Rolling Reserve</th>
                  <th className="px-4 py-3 text-right font-semibold">Thực nhận T+1</th>
                  <th className="px-4 py-3 font-semibold">Trạng thái Đối soát</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-200">
                {(ledger?.journals ?? []).map((row) => {
                  const calc = computeDynamicFinanceBreakdown(
                    row.rentalAmountVnd,
                    row.deliveryAmountVnd,
                    row.ownerTier,
                    configs,
                  );
                  const balanced = row.debitTotalVnd === row.creditTotalVnd;
                  const pspDiff = row.debitTotalVnd - row.pspStatementAmountVnd;

                  return (
                    <tr key={row.journalId} className="hover:bg-slate-50/70">
                      <td className="px-4 py-3.5">
                        <div className="font-mono font-bold text-slate-900">{row.journalId}</div>
                        <div className="font-mono text-[11px] text-slate-500">
                          {row.referenceId} · {row.pspTransactionRef}
                        </div>
                      </td>
                      <td className="px-4 py-3.5">
                        <div className="font-medium text-slate-900">{row.ownerNameMasked}</div>
                        <span
                          className={`mt-0.5 inline-block rounded px-1.5 py-0.5 text-[10px] font-bold ${
                            row.ownerTier === 'TRUSTED'
                              ? 'bg-emerald-50 text-emerald-800'
                              : 'bg-amber-50 text-amber-800'
                          }`}
                        >
                          {row.ownerTier === 'TRUSTED'
                            ? `Uy tín (${formatPercent(trustedReserveRate, 0)})`
                            : `Chủ xe mới (${formatPercent(newReserveRate, 0)}/${newReserveDays}d)`}
                        </span>
                      </td>
                      <td className="px-4 py-3.5 text-right font-mono">
                        <div className="font-semibold text-slate-900">
                          {formatVnd(row.debitTotalVnd)}
                        </div>
                        <div
                          className={`text-[10px] ${
                            balanced ? 'text-emerald-700' : 'font-bold text-red-700'
                          }`}
                        >
                          {balanced ? 'Nợ = Có khớp' : 'Lệch Nợ/Có!'}
                        </div>
                      </td>
                      <td className="px-4 py-3.5 text-right font-mono">
                        <div className="font-semibold text-slate-900">
                          {formatVnd(row.pspStatementAmountVnd)}
                        </div>
                        <div className="text-[10px] text-slate-500">Lệch: {formatVnd(pspDiff)}</div>
                      </td>
                      <td className="px-4 py-3.5 text-right font-mono text-slate-800">
                        <div>{formatVnd(calc.taxWithheld)}</div>
                        <div className="text-[10px] text-slate-500">
                          {formatPercent(calc.totalTaxRate)} trên {formatVnd(calc.ownerGross)}
                        </div>
                      </td>
                      <td className="px-4 py-3.5 text-right font-mono text-amber-800">
                        {formatVnd(calc.reserveHold)}
                      </td>
                      <td className="px-4 py-3.5 text-right font-mono font-bold text-drivo-emerald">
                        {formatVnd(calc.ownerNetPayout)}
                      </td>
                      <td className="px-4 py-3.5">
                        <span
                          className={`inline-flex rounded-full px-2 py-0.5 text-[10px] font-bold ${
                            row.reconciliationStatus === 'MATCHED'
                              ? 'bg-[#F2FBF7] text-[#059669]'
                              : row.reconciliationStatus === 'HOLD_24H_WINDOW'
                                ? 'bg-[#E0F4F8] text-[#008BA3]'
                                : 'bg-red-100 text-red-800'
                          }`}
                        >
                          {row.reconciliationStatus}
                        </span>
                        <div className="mt-0.5 text-[10px] text-slate-500">{row.payoutStatus}</div>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </section>

        {/* Section 2: Owner Reconciliation Balances & Holiday Commitment Deposits */}
        <section className="overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm">
          <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 bg-slate-50 px-5 py-4">
            <div>
              <h2 className="text-sm font-bold text-slate-900">
                2. Thu nhập chờ thanh toán, Số dư đối soát &amp; Ký quỹ cam kết Lễ Tết (tại TGTT)
              </h2>
              <p className="text-xs text-slate-500">
                Tài khoản nhận chi hộ chính chủ trùng eKYC (khóa 72h khi đổi TK); Ký quỹ cam kết Lễ
                Tết gửi trực tiếp tại TGTT theo BR-02 / Điều 328 BLDS để chống bùng kèo cao điểm.
              </p>
            </div>
            <span className="inline-flex items-center gap-1 rounded-full bg-amber-50 px-2.5 py-1 text-[11px] font-semibold text-amber-900">
              <CalendarHeart className="h-3.5 w-3.5" />
              <span>
                Tổng Ký quỹ Lễ Tết tại TGTT:{' '}
                {formatVnd(balances.reduce((s, b) => s + b.holiday_commitment_deposit, 0))}
              </span>
            </span>
          </div>

          <div className="divide-y divide-slate-200">
            {balances.map((item) => (
              <div
                key={item.ownerId}
                className="grid gap-4 p-5 lg:grid-cols-12 lg:items-center"
              >
                <div className="lg:col-span-4">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="font-bold text-slate-900">{item.ownerNameMasked}</span>
                    <span className="rounded bg-slate-100 px-1.5 py-0.5 font-mono text-[11px] text-slate-600">
                      {item.ownerId}
                    </span>
                  </div>
                  <div className="mt-2 space-y-1.5 text-xs">
                    <div className="flex items-center gap-2">
                      <span className="text-slate-500">TK {item.bankName}:</span>
                      <JitPiiField
                        maskedValue={item.maskedBankAccount}
                        entityType="USER"
                        entityId={item.ownerId}
                        fieldName="BANK_ACCOUNT"
                        rbacScope="finance"
                        compact
                      />
                    </div>
                    <div className="flex items-center gap-2">
                      <span className="text-slate-500">MST / Định danh:</span>
                      <JitPiiField
                        maskedValue={item.maskedTaxId}
                        entityType="USER"
                        entityId={item.ownerId}
                        fieldName="TAX_ID"
                        rbacScope="finance"
                        compact
                      />
                    </div>
                  </div>
                  {item.bankChangeLockedUntil && (
                    <div className="mt-2 inline-flex items-center gap-1 rounded-md bg-amber-50 px-2 py-1 text-[11px] font-semibold text-amber-900">
                      <Lock className="h-3 w-3" />
                      <span>
                        Đang khóa chi trả 72h đến {formatVietnamDateTime(item.bankChangeLockedUntil)}
                      </span>
                    </div>
                  )}
                </div>

                <dl className="grid grid-cols-2 gap-3 sm:grid-cols-4 lg:col-span-8">
                  <div className="rounded-xl bg-slate-50 p-3">
                    <dt className="text-[11px] text-slate-500">
                      Thu nhập chờ thanh toán
                      <span className="block font-mono text-[10px]">pending_earnings</span>
                    </dt>
                    <dd className="mt-1 font-mono text-sm font-bold text-[#008BA3]">
                      {formatVnd(item.pending_earnings)}
                    </dd>
                  </div>

                  <div className="rounded-xl bg-slate-50 p-3">
                    <dt className="text-[11px] text-slate-500">
                      Số dư đối soát kỳ này
                      <span className="block font-mono text-[10px]">reconciliation_balance</span>
                    </dt>
                    <dd className="mt-1 font-mono text-sm font-bold text-drivo-emerald">
                      {formatVnd(item.reconciliation_balance)}
                    </dd>
                  </div>

                  <div className="rounded-xl bg-slate-50 p-3">
                    <dt className="text-[11px] text-slate-500">
                      Rolling Reserve giữ lại
                      <span className="block font-mono text-[10px]">
                        {item.ownerTier === 'TRUSTED'
                          ? `${formatPercent(trustedReserveRate, 0)} (Uy tín)`
                          : `${formatPercent(newReserveRate, 0)} / ${newReserveDays} ngày`}
                      </span>
                    </dt>
                    <dd className="mt-1 font-mono text-sm font-bold text-amber-800">
                      {formatVnd(item.rolling_reserve_held)}
                    </dd>
                  </div>

                  <div className="rounded-xl bg-amber-50/70 p-3 ring-1 ring-amber-200/80">
                    <dt className="text-[11px] text-amber-950">
                      Ký quỹ Lễ Tết (TGTT)
                      <span className="block font-mono text-[10px] text-amber-800">
                        {item.holidayCalendarUnlocked ? 'Đã mở lịch Lễ' : 'Chưa ký quỹ'}
                      </span>
                    </dt>
                    <dd className="mt-1 font-mono text-xs font-bold text-slate-900">
                      <span>{formatVnd(item.holiday_commitment_deposit)}</span>
                      <span
                        className={`block text-[10px] font-semibold ${
                          item.negative_balance_offset > 0 ? 'text-red-700' : 'text-slate-500'
                        }`}
                      >
                        Bù trừ âm: -{formatVnd(item.negative_balance_offset)}
                      </span>
                    </dd>
                  </div>
                </dl>
              </div>
            ))}
          </div>
        </section>

        {/* Section 3: ND 117/2025 Tax Engine Report & Certificate / E-Invoice Preview */}
        <section className="overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm">
          <div className="flex flex-wrap items-center justify-between gap-3 border-b border-slate-200 bg-slate-50 px-5 py-4">
            <div>
              <h2 className="text-sm font-bold text-slate-900">
                3. Báo cáo Khấu trừ Thuế NĐ 117/2025 &amp; Xem trước Chứng từ / Hóa đơn điện tử
              </h2>
              <p className="text-xs text-slate-500">{TAX_ENGINE_COPY}</p>
            </div>
            <div className="flex flex-wrap gap-2 text-xs">
              <span className="rounded-lg bg-white px-3 py-1.5 font-mono shadow-sm ring-1 ring-slate-200">
                Tổng doanh thu chịu thuế: <strong>{formatVnd(dynamicTaxTotals.gross)}</strong>
              </span>
              <span className="rounded-lg bg-drivo-emeraldSoft px-3 py-1.5 font-mono text-drivo-emerald">
                Tổng thuế khấu trừ ({formatPercent(totalTaxRate)}):{' '}
                <strong>{formatVnd(dynamicTaxTotals.total)}</strong>
              </span>
            </div>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-200 bg-white text-[11px] uppercase tracking-wider text-slate-500">
                <tr>
                  <th className="px-4 py-3 font-semibold">Số Chứng từ / Hợp đồng</th>
                  <th className="px-4 py-3 font-semibold">Chủ xe &amp; MST</th>
                  <th className="px-4 py-3 text-right font-semibold">Owner_Gross (R + D)</th>
                  <th className="px-4 py-3 text-right font-semibold">Điều chỉnh hoàn/hủy</th>
                  <th className="px-4 py-3 text-right font-semibold">
                    GTGT ({formatPercent(vatRate)})
                  </th>
                  <th className="px-4 py-3 text-right font-semibold">
                    TNCN ({formatPercent(pitRate)})
                  </th>
                  <th className="px-4 py-3 text-right font-semibold">Tổng khấu trừ</th>
                  <th className="px-4 py-3 font-semibold">Chứng từ &amp; Hóa đơn</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-200">
                {taxCertificates.map((rec) => {
                  const baseBeforeAdj = rec.rentalAmountVnd + rec.deliveryAmountVnd;
                  const netBase = baseBeforeAdj + rec.refundAdjustmentBaseVnd;
                  const vat = Math.round(netBase * vatRate);
                  const pit = Math.round(netBase * pitRate);

                  return (
                    <tr key={rec.certificateNumber} className="hover:bg-slate-50/70">
                      <td className="px-4 py-3.5">
                        <div className="font-mono font-bold text-slate-900">
                          {rec.certificateNumber}
                        </div>
                        <div className="font-mono text-[11px] text-slate-500">
                          {rec.bookingCode} · Kỳ {rec.period}
                        </div>
                      </td>
                      <td className="px-4 py-3.5">
                        <div className="font-medium text-slate-900">{rec.ownerNameMasked}</div>
                        <div className="mt-0.5 font-mono text-[11px] text-slate-500">
                          MST: {rec.maskedTaxId}
                        </div>
                      </td>
                      <td className="px-4 py-3.5 text-right font-mono">
                        {formatVnd(baseBeforeAdj)}
                      </td>
                      <td className="px-4 py-3.5 text-right font-mono">
                        <span
                          className={
                            rec.refundAdjustmentBaseVnd < 0
                              ? 'font-semibold text-amber-700'
                              : 'text-slate-400'
                          }
                        >
                          {formatVnd(rec.refundAdjustmentBaseVnd)}
                        </span>
                      </td>
                      <td className="px-4 py-3.5 text-right font-mono">{formatVnd(vat)}</td>
                      <td className="px-4 py-3.5 text-right font-mono">{formatVnd(pit)}</td>
                      <td className="px-4 py-3.5 text-right font-mono font-bold text-slate-900">
                        {formatVnd(vat + pit)}
                      </td>
                      <td className="px-4 py-3.5">
                        <div className="flex flex-wrap gap-1.5">
                          <button
                            type="button"
                            onClick={() => void handlePreviewCertificate(rec, 'tax_cert')}
                            className="inline-flex items-center gap-1 rounded-lg border border-[#00A9C6]/35 bg-[#E0F4F8] px-2.5 py-1.5 text-[11px] font-semibold text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white"
                          >
                            <FileText className="h-3.5 w-3.5" />
                            <span>Chứng từ thuế</span>
                          </button>
                          <button
                            type="button"
                            onClick={() => void handlePreviewCertificate(rec, 'einvoice')}
                            className="inline-flex items-center gap-1 rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 text-[11px] font-semibold text-slate-700 transition hover:bg-slate-100"
                          >
                            <Receipt className="h-3.5 w-3.5" />
                            <span>HĐ Phí sàn</span>
                          </button>
                        </div>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </section>

        {/* Tax Certificate & Platform Fee E-Invoice Preview Modal */}
        {selectedCert && (
          <div
            role="dialog"
            aria-modal="true"
            className="fixed inset-0 z-50 flex items-center justify-center bg-[#0F2336]/65 p-4 backdrop-blur-sm"
          >
            <div className="w-full max-w-2xl rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-2xl">
              <div className="flex items-start justify-between border-b border-[#E2E8F0] pb-4">
                <div>
                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      onClick={() => setCertTab('tax_cert')}
                      className={`rounded-md px-2.5 py-1 text-[11px] font-bold transition ${
                        certTab === 'tax_cert'
                          ? 'bg-[#059669] text-white'
                          : 'bg-[#F8FAFC] text-slate-600'
                      }`}
                    >
                      Chứng từ khấu trừ NĐ 117/2025
                    </button>
                    <button
                      type="button"
                      onClick={() => setCertTab('einvoice')}
                      className={`rounded-md px-2.5 py-1 text-[11px] font-bold transition ${
                        certTab === 'einvoice'
                          ? 'bg-[#00A9C6] text-white'
                          : 'bg-[#F8FAFC] text-slate-600'
                      }`}
                    >
                      Hóa đơn điện tử Phí sàn
                    </button>
                  </div>
                  <h3 className="mt-2 text-lg font-bold text-slate-900">
                    {certTab === 'tax_cert'
                      ? `Chứng từ khấu trừ thuế GTGT & TNCN — ${selectedCert.certificateNumber}`
                      : `Hóa đơn GTGT Phí dịch vụ Sàn — ${selectedCert.eInvoiceNumber ?? 'HDGTGT-DRV'}`}
                  </h3>
                  <p className="text-xs text-slate-500">
                    Nguồn dữ liệu: {certSource === 'live' ? 'Backend API Live' : 'Offline Preview'}{' '}
                    · Kỳ kê khai: {selectedCert.period}
                  </p>
                </div>
                <button
                  type="button"
                  onClick={() => setSelectedCert(null)}
                  className="rounded-lg p-1.5 text-slate-400 hover:bg-slate-100 hover:text-slate-700"
                >
                  <X className="h-4 w-4" />
                </button>
              </div>

              <div className="mt-4 space-y-4 text-xs">
                <div className="grid gap-3 rounded-xl border border-slate-200 bg-slate-50 p-4 sm:grid-cols-2">
                  <div>
                    <div className="text-slate-500">Đơn vị phát hành</div>
                    <div className="mt-0.5 font-bold text-slate-900">
                      Công ty Cổ phần Công nghệ Drivo (Sàn TMĐT có chức năng thanh toán)
                    </div>
                  </div>
                  <div>
                    <div className="text-slate-500">Cá nhân kinh doanh / Chủ xe</div>
                    <div className="mt-0.5 font-bold text-slate-900">
                      {selectedCert.ownerNameMasked}
                    </div>
                    <div className="mt-1">
                      <JitPiiField
                        maskedValue={selectedCert.maskedTaxId}
                        entityType="USER"
                        entityId={selectedCert.ownerId}
                        fieldName="TAX_ID"
                        rbacScope="finance"
                        compact
                      />
                    </div>
                  </div>
                </div>

                {certTab === 'tax_cert' ? (
                  <div className="rounded-xl border border-slate-200 p-4">
                    <div className="mb-2 font-bold text-slate-900">
                      Chi tiết khoản thuế khấu trừ (tính theo tỷ lệ động trong system_configs)
                    </div>
                    <div className="space-y-2">
                      <div className="flex justify-between">
                        <span className="text-slate-600">
                          Doanh thu tính thuế sau điều chỉnh (Owner_Gross = R + Delivery)
                        </span>
                        <span className="font-mono font-semibold">
                          {formatVnd(selectedCert.ownerGrossVnd)}
                        </span>
                      </div>
                      <div className="flex justify-between">
                        <span className="text-slate-600">
                          Thuế GTGT khấu trừ ({formatPercent(vatRate)})
                        </span>
                        <span className="font-mono font-semibold">
                          {formatVnd(selectedCert.vatWithheldVnd)}
                        </span>
                      </div>
                      <div className="flex justify-between">
                        <span className="text-slate-600">
                          Thuế TNCN khấu trừ ({formatPercent(pitRate)})
                        </span>
                        <span className="font-mono font-semibold">
                          {formatVnd(selectedCert.pitWithheldVnd)}
                        </span>
                      </div>
                      <div className="flex justify-between border-t border-slate-200 pt-2 text-sm font-bold text-slate-900">
                        <span>Tổng số thuế đã khấu trừ &amp; nộp thay NSNN</span>
                        <span className="font-mono text-drivo-emerald">
                          {formatVnd(selectedCert.totalTaxWithheldVnd)}
                        </span>
                      </div>
                    </div>
                  </div>
                ) : (
                  <div className="rounded-xl border border-slate-200 p-4">
                    <div className="mb-2 font-bold text-slate-900">
                      Chi tiết Hóa đơn GTGT Phí dịch vụ Sàn (Hoa hồng chủ xe c_o ={' '}
                      {formatPercent(ownerCommRate)})
                    </div>
                    <div className="space-y-2">
                      <div className="flex justify-between">
                        <span className="text-slate-600">
                          Phí dịch vụ kết nối &amp; công nghệ sàn (đã gồm VAT dịch vụ)
                        </span>
                        <span className="font-mono font-semibold">
                          {formatVnd(selectedCert.platformFeeVnd ?? 0)}
                        </span>
                      </div>
                      <div className="flex justify-between">
                        <span className="text-slate-600">Hợp đồng tham chiếu</span>
                        <span className="font-mono font-semibold">{selectedCert.bookingCode}</span>
                      </div>
                      <div className="flex justify-between border-t border-slate-200 pt-2 text-sm font-bold text-slate-900">
                        <span>Tổng thanh toán hóa đơn dịch vụ sàn</span>
                        <span className="font-mono text-[#008BA3]">
                          {formatVnd(selectedCert.platformFeeVnd ?? 0)}
                        </span>
                      </div>
                    </div>
                  </div>
                )}

                <div className="flex items-start gap-2 rounded-lg bg-amber-50 p-3 text-[11px] text-amber-900">
                  <ShieldAlert className="mt-0.5 h-4 w-4 shrink-0" />
                  <span>
                    Bản xem trước phục vụ kiểm tra dữ liệu Tax Engine &amp; kế toán. Chứng từ pháp
                    lý chính thức được ký số và lưu trữ điện tử theo kỳ quyết toán.
                  </span>
                </div>
              </div>

              <div className="mt-5 flex justify-end">
                <button
                  type="button"
                  onClick={() => setSelectedCert(null)}
                  className="rounded-lg bg-[#0F2336] px-4 py-2 text-xs font-semibold text-white hover:bg-[#1B3654]"
                >
                  Đóng xem trước
                </button>
              </div>
            </div>
          </div>
        )}
      </div>
    </RbacGuard>
  );
}
