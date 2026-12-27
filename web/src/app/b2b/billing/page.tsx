'use client';

import { useState } from 'react';
import {
  CheckCircle2,
  Download,
  FileCode2,
  FileSpreadsheet,
  FileText,
  Landmark,
} from 'lucide-react';
import { useLocale } from '@/components/i18n/LocaleProvider';
import { useB2bContext } from '@/components/b2b/B2bProvider';
import { BilingualLegalPreview } from '@/components/legal/BilingualLegalPreview';
import { formatVietnamDate, formatVnd } from '@/lib/format';
import type { CorporateVatInvoiceItem } from '@/lib/types';

function triggerFileDownload(filename: string, content: string, mimeType: string) {
  const blob = new Blob([content], { type: mimeType });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  URL.revokeObjectURL(url);
}

function buildVatXmlPayload(inv: CorporateVatInvoiceItem): string {
  return `<?xml version="1.0" encoding="UTF-8"?>
<HDon>
  <DLHDon Id="ID-${inv.invoiceId}">
    <TTChung>
      <PBan>2.0.1</PBan>
      <THDon>HOA DON GIA TRI GIA TANG</THDon>
      <KHMSHDon>1</KHMSHDon>
      <KHHDon>${inv.invoiceSerial}</KHHDon>
      <SHDon>${inv.invoiceNumber}</SHDon>
      <NLap>${inv.issuedAt.slice(0, 10)}</NLap>
      <DVTTe>VND</DVTTe>
      <HTTToan>CK/TGTT</HTTToan>
    </TTChung>
    <NDHDon>
      <NBan>
        <Ten>${inv.supplierName}</Ten>
        <MST>${inv.supplierTaxId}</MST>
        <MoHinhVAT>${inv.supplierType}</MoHinhVAT>
      </NBan>
      <NMua>
        <Ten>${inv.buyerCompanyName}</Ten>
        <MST>${inv.buyerTaxIdMst}</MST>
      </NMua>
      <TToan>
        <TgTCThue>${inv.subtotalVnd}</TgTCThue>
        <TSuat>${inv.vatRatePercent}%</TSuat>
        <TgTThue>${inv.vatAmountVnd}</TgTThue>
        <TgTTTBSo>${inv.totalVnd}</TgTTTBSo>
      </TToan>
    </NDHDon>
  </DLHDon>
  <MCCQT>${inv.taxAuthorityCode}</MCCQT>
</HDon>`;
}

function buildVatPrintablePdfDocument(inv: CorporateVatInvoiceItem): string {
  return `DRIVO B2B VAT E-INVOICE (TT78 / ND123)
============================================================
Invoice Serial / Number : ${inv.invoiceSerial} / ${inv.invoiceNumber}
Tax Authority Code (CQT): ${inv.taxAuthorityCode}
Issued At               : ${inv.issuedAt}
Booking / Statement Ref : ${inv.bookingRef} / ${inv.statementId}
------------------------------------------------------------
Seller (VAT Eligible)   : ${inv.supplierName}
Seller Tax ID (MST)     : ${inv.supplierTaxId}
VAT Eligibility Model   : ${inv.supplierType}
Buyer Company           : ${inv.buyerCompanyName}
Buyer Tax ID (MST)      : ${inv.buyerTaxIdMst}
------------------------------------------------------------
Subtotal (VND)          : ${inv.subtotalVnd.toLocaleString('vi-VN')} VND
VAT (${inv.vatRatePercent}%)              : ${inv.vatAmountVnd.toLocaleString('vi-VN')} VND
TOTAL PAYABLE (VND)     : ${inv.totalVnd.toLocaleString('vi-VN')} VND
Settlement Channel      : Licensed TGTT / Corporate Bank Transfer
============================================================`;
}

export default function B2bBillingPage() {
  const { locale } = useLocale();
  const isEn = locale === 'en';
  const {
    account,
    statements,
    vatInvoices,
    availableCreditVnd,
    markStatementReconciled,
  } = useB2bContext();

  const [reconcilingId, setReconcilingId] = useState<string | null>(null);
  const [downloadMessage, setDownloadMessage] = useState<string | null>(null);

  const handleReconcile = async (statementId: string, refCode: string) => {
    setReconcilingId(statementId);
    await markStatementReconciled(statementId, `${refCode}-IBFT`);
    setReconcilingId(null);
    setDownloadMessage(
      isEn
        ? `Reconciled statement ${statementId} via TGTT / Corporate Bank Transfer & restored B2B Postpaid Credit Limit.`
        : `Đã đối soát thanh toán bảng kê ${statementId} qua TGTT / Ngân hàng & khôi phục Hạn mức công nợ B2B.`,
    );
  };

  return (
    <div className="space-y-6">
      <div>
        <span className="inline-flex items-center gap-1.5 rounded-full border border-[#C6EFE0] bg-[#F2FBF7] px-3 py-1 text-xs font-bold text-[#059669]">
          <FileSpreadsheet className="h-3.5 w-3.5" />
          <span>{isEn ? 'Postpaid Billing, TGTT Reconciliation & VAT Vault' : 'Công nợ Trả sau, Đối soát TGTT & Kho Hóa đơn GTGT'}</span>
        </span>
        <h1 className="mt-2 text-2xl font-extrabold tracking-tight text-[#0F2336]">
          {isEn
            ? 'Postpaid Corporate Statements, Contracts & VAT e-Invoice Vault (PDF & XML)'
            : 'Bảng kê Công nợ Trả sau, Hợp đồng Điện tử & Kho Hóa đơn GTGT (PDF & XML)'}
        </h1>
        <p className="mt-1 text-sm text-slate-600">
          {isEn
            ? 'All postpaid cycles reconcile directly via SBV-licensed TGTT / Corporate Bank Transfer into the Double-Entry Ledger.'
            : 'Toàn bộ bảng kê trả sau theo tháng/quý được đối soát chuyển khoản trực tiếp qua đối tác TGTT / Ngân hàng NHNN vào Sổ cái kép.'}
        </p>
      </div>

      {/* Billing Summary Strip */}
      <section className="grid gap-4 sm:grid-cols-3">
        <div className="rounded-2xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
          <div className="text-xs font-semibold text-slate-500">
            {isEn ? 'Current Postpaid Balance Used' : 'Công nợ trả sau hiện tại'}
          </div>
          <div className="mt-1 font-mono text-2xl font-extrabold text-[#0F2336]">
            {formatVnd(account.postpaidBalanceUsedVnd)}
          </div>
          <div className="mt-1 text-[11px] text-slate-500">
            {isEn ? 'Credit Limit:' : 'Hạn mức công nợ B2B:'} {formatVnd(account.creditLimitVnd)}
          </div>
        </div>
        <div className="rounded-2xl border border-[#C6EFE0] bg-[#F2FBF7]/60 p-4 shadow-sm">
          <div className="text-xs font-semibold text-slate-600">
            {isEn ? 'Available Credit Headroom' : 'Hạn mức công nợ khả dụng'}
          </div>
          <div className="mt-1 font-mono text-2xl font-extrabold text-[#059669]">
            {formatVnd(availableCreditVnd)}
          </div>
          <div className="mt-1 text-[11px] text-slate-500">
            {isEn ? 'Billing Cycle:' : 'Chu kỳ đối soát:'} {account.billingCycle}
          </div>
        </div>
        <div className="rounded-2xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
          <div className="flex items-center gap-1 text-xs font-semibold text-slate-500">
            <Landmark className="h-3.5 w-3.5 text-[#008BA3]" />
            <span>{isEn ? 'Corporate Guarantee Deposit' : 'Ký quỹ Bảo lãnh Công nợ'}</span>
          </div>
          <div className="mt-1 font-mono text-2xl font-extrabold text-[#008BA3]">
            {formatVnd(account.guaranteeDepositVnd)}
          </div>
          <div className="mt-1 text-[11px] text-slate-500">{account.guaranteeHeldAt}</div>
        </div>
      </section>

      {downloadMessage && (
        <div className="flex items-center gap-2 rounded-xl border border-[#C6EFE0] bg-[#F2FBF7] px-4 py-3 text-xs font-semibold text-[#059669]">
          <CheckCircle2 className="h-4 w-4 shrink-0 text-[#059669]" />
          <span>{downloadMessage}</span>
        </div>
      )}

      {/* Postpaid Statements Table */}
      <section className="overflow-hidden rounded-2xl border border-[#E2E8F0] bg-white shadow-sm">
        <div className="border-b border-[#E2E8F0] bg-[#F8FAFC] px-5 py-3.5">
          <h2 className="text-sm font-bold text-[#0F2336]">
            {isEn
              ? 'Postpaid Billing Statements & TGTT / Bank Transfer Reconciliation'
              : 'Bảng kê Công nợ Trả sau (Tháng/Quý) & Đối soát Chuyển khoản TGTT/Ngân hàng'}
          </h2>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-200 bg-white text-slate-500">
              <tr>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Statement / Cycle' : 'Mã Bảng kê / Kỳ'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Trips & Breakdown' : 'Chuyến & Thuế GTGT'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Total Payable' : 'Tổng thanh toán'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'TGTT / Bank Reference' : 'Nội dung CK TGTT / NH'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Reconciliation' : 'Trạng thái Đối soát'}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {statements.map((st) => (
                <tr key={st.statementId} className="hover:bg-slate-50/70">
                  <td className="px-4 py-3">
                    <div className="font-mono font-bold text-[#0F2336]">{st.statementId}</div>
                    <div className="text-[11px] text-slate-500">
                      {st.periodLabel} · {isEn ? 'Due' : 'Hạn TT'}: {formatVietnamDate(st.dueDate)}
                    </div>
                  </td>
                  <td className="px-4 py-3 text-[11px] text-slate-600">
                    <div>
                      {st.tripCount} {isEn ? 'trips' : 'chuyến'} · Sub: {formatVnd(st.subtotalExclVatVnd)}
                    </div>
                    <div>VAT: {formatVnd(st.vatVnd)}</div>
                  </td>
                  <td className="px-4 py-3 font-mono font-extrabold text-[#0F2336]">
                    {formatVnd(st.totalPayableVnd)}
                  </td>
                  <td className="px-4 py-3">
                    <div className="font-mono text-[11px] font-bold text-[#008BA3]">
                      {st.tgttTransferRef}
                    </div>
                    <div className="text-[10px] text-slate-500">{st.bankAccountDest}</div>
                  </td>
                  <td className="px-4 py-3">
                    {st.reconciliationStatus === 'PAID_RECONCILED' ? (
                      <span className="inline-flex items-center gap-1 rounded-full border border-[#C6EFE0] bg-[#F2FBF7] px-2.5 py-1 text-[10px] font-bold text-[#059669]">
                        <CheckCircle2 className="h-3 w-3" />
                        <span>PAID_RECONCILED</span>
                      </span>
                    ) : (
                      <button
                        type="button"
                        disabled={reconcilingId === st.statementId}
                        onClick={() => void handleReconcile(st.statementId, st.tgttTransferRef)}
                        className="rounded-lg bg-[#059669] px-3 py-1.5 text-[11px] font-bold text-white transition hover:bg-[#047857] disabled:opacity-50"
                      >
                        {reconcilingId === st.statementId
                          ? '...'
                          : isEn
                            ? 'Confirm Bank/TGTT Transfer'
                            : 'Xác nhận Đối soát CK TGTT'}
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>

      {/* VAT e-Invoice Vault (PDF & XML Download) */}
      <section className="overflow-hidden rounded-2xl border border-[#00A9C6]/30 bg-white shadow-sm">
        <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[#00A9C6]/20 bg-[#E0F4F8]/60 px-5 py-3.5">
          <div>
            <h2 className="text-sm font-bold text-[#0F2336]">
              {isEn
                ? 'VAT e-Invoice Vault (PDF & XML Download — Circular 78 / Decree 123)'
                : 'Kho Hóa đơn GTGT Điện tử (Tải PDF & XML — TT 78 / NĐ 123)'}
            </h2>
            <p className="text-xs text-slate-600">
              {isEn
                ? 'Issued exclusively from VAT-compliant partners (LEGAL_ENTITY_FLEET, HOUSEHOLD_BUSINESS_VAT, APPROVED_RESELLER_MODEL).'
                : 'Phát hành đồng bộ từ nhà cung cấp đủ điều kiện VAT (LEGAL_ENTITY_FLEET, HOUSEHOLD_BUSINESS_VAT, APPROVED_RESELLER_MODEL).'}
            </p>
          </div>
          <span className="rounded-full bg-white px-2.5 py-1 font-mono text-[11px] font-bold text-[#008BA3] ring-1 ring-[#00A9C6]/30">
            {vatInvoices.length} e-Invoices
          </span>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-[#E2E8F0] bg-white text-slate-500">
              <tr>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Serial / No. / CQT Code' : 'Ký hiệu / Số HĐ / Mã CQT'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'VAT Supplier & Model' : 'Đơn vị xuất & Mô hình VAT'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Booking Ref' : 'Mã đơn'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Subtotal / VAT / Total' : 'Trước thuế / VAT / Tổng'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Download PDF & XML' : 'Tải xuống PDF & XML'}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {vatInvoices.map((inv) => (
                <tr key={inv.invoiceId} className="hover:bg-[#F8FAFC]">
                  <td className="px-4 py-3">
                    <div className="font-mono font-bold text-[#0F2336]">
                      {inv.invoiceSerial} · {inv.invoiceNumber}
                    </div>
                    <div className="font-mono text-[10px] text-slate-500">
                      CQT: {inv.taxAuthorityCode.slice(0, 18)}...
                    </div>
                  </td>
                  <td className="px-4 py-3">
                    <div className="font-semibold text-[#0F2336]">{inv.supplierName}</div>
                    <div className="mt-0.5 flex flex-wrap items-center gap-1.5 text-[10px]">
                      <span className="rounded border border-[#C6EFE0] bg-[#F2FBF7] px-1.5 py-0.5 font-mono font-bold text-[#059669]">
                        {inv.supplierType}
                      </span>
                      <span className="font-mono text-slate-500">MST {inv.supplierTaxId}</span>
                    </div>
                  </td>
                  <td className="px-4 py-3 font-mono text-[11px] font-semibold text-[#008BA3]">
                    {inv.bookingRef}
                  </td>
                  <td className="px-4 py-3 font-mono text-[11px]">
                    <div className="text-slate-600">
                      {formatVnd(inv.subtotalVnd)} + VAT {formatVnd(inv.vatAmountVnd)}
                    </div>
                    <div className="font-bold text-[#0F2336]">{formatVnd(inv.totalVnd)}</div>
                  </td>
                  <td className="px-4 py-3">
                    <div className="flex flex-wrap gap-1.5">
                      <button
                        type="button"
                        onClick={() => {
                          triggerFileDownload(
                            `VAT-${inv.invoiceSerial}-${inv.invoiceNumber}.pdf.txt`,
                            buildVatPrintablePdfDocument(inv),
                            'text/plain;charset=utf-8',
                          );
                          setDownloadMessage(
                            isEn
                              ? `Downloaded VAT e-Invoice PDF summary ${inv.invoiceSerial}/${inv.invoiceNumber}.`
                              : `Đã tải bản PDF hóa đơn GTGT ${inv.invoiceSerial}/${inv.invoiceNumber}.`,
                          );
                        }}
                        className="inline-flex items-center gap-1 rounded-lg bg-[#0F2336] px-2.5 py-1.5 text-[11px] font-bold text-white transition hover:bg-[#1B3654]"
                      >
                        <FileText className="h-3 w-3" />
                        <span>PDF</span>
                        <Download className="h-3 w-3" />
                      </button>

                      <button
                        type="button"
                        onClick={() => {
                          triggerFileDownload(
                            `VAT-${inv.invoiceSerial}-${inv.invoiceNumber}.xml`,
                            buildVatXmlPayload(inv),
                            'application/xml;charset=utf-8',
                          );
                          setDownloadMessage(
                            isEn
                              ? `Downloaded standard TT78 XML e-Invoice ${inv.invoiceSerial}/${inv.invoiceNumber}.xml.`
                              : `Đã tải tệp XML chuẩn TT78 ${inv.invoiceSerial}/${inv.invoiceNumber}.xml.`,
                          );
                        }}
                        className="inline-flex items-center gap-1 rounded-lg border border-[#00A9C6]/35 bg-[#E0F4F8] px-2.5 py-1.5 text-[11px] font-bold text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white"
                      >
                        <FileCode2 className="h-3 w-3" />
                        <span>XML</span>
                        <Download className="h-3 w-3" />
                      </button>
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>

      {/* Bilingual Electronic Corporate Framework Contract Preview */}
      <BilingualLegalPreview
        mode="B2B_FRAMEWORK"
        corporateCompanyName={account.companyName}
        corporateTaxId={account.taxIdMst}
      />
    </div>
  );
}
