'use client';

import { useMemo, useState } from 'react';
import {
  AlertOctagon,
  CalendarPlus,
  CheckCircle2,
  Filter,
  ShieldCheck,
  XCircle,
} from 'lucide-react';
import { useLocale } from '@/components/i18n/LocaleProvider';
import { useB2bContext } from '@/components/b2b/B2bProvider';
import { formatVnd } from '@/lib/format';
import { FALLBACK_SEO_VEHICLES } from '@/lib/seo-catalog';
import { OFFLINE_PREVIEW_CHAUFFEUR_LISTINGS } from '@/lib/v20-preview';
import type { B2bVatSupplierType, CityCode, CorporateBookingItem } from '@/lib/types';

interface B2bSupplyCandidate {
  id: string;
  serviceMode: CorporateBookingItem['serviceMode'];
  cityCode: CityCode;
  title: string;
  supplierName: string;
  b2bSupplierType: B2bVatSupplierType;
  isB2bVatReady: boolean;
  monthlyRateVnd: number;
  dailyRateVnd: number;
  yellowPlate?: string;
}

const B2B_SUPPLY_CATALOG: B2bSupplyCandidate[] = [
  ...FALLBACK_SEO_VEHICLES.map((v) => ({
    id: v.vehicleId,
    serviceMode: 'SELF_DRIVE_LONG_TERM' as const,
    cityCode: v.cityCode,
    title: v.title,
    supplierName: v.isB2bVatReady
      ? v.b2bSupplierType === 'HOUSEHOLD_BUSINESS_VAT'
        ? 'HKD Cho thuê Xe Mỹ Khê (Xuất VAT)'
        : v.b2bSupplierType === 'APPROVED_RESELLER_MODEL'
          ? 'Drivo Approved Mobility Reseller JSC'
          : 'Công ty TNHH Đội xe Pháp nhân Drivo Partner'
      : 'Chủ xe Cá nhân P2P (Không xuất hóa đơn GTGT)',
    b2bSupplierType: v.b2bSupplierType ?? 'INDIVIDUAL_P2P_NO_VAT',
    isB2bVatReady: Boolean(v.isB2bVatReady),
    monthlyRateVnd: v.monthlyAllInVnd,
    dailyRateVnd: v.dailyAllInVnd,
  })),
  ...OFFLINE_PREVIEW_CHAUFFEUR_LISTINGS.map((c) => ({
    id: c.listingId,
    serviceMode: 'YELLOW_PLATE_CHAUFFEUR' as const,
    cityCode: c.cityCode,
    title: `${c.vehicleTitle} (${c.plateNumber})`,
    supplierName: c.enterpriseName,
    b2bSupplierType: c.b2bSupplierType,
    isB2bVatReady: true,
    monthlyRateVnd: c.fullDay8hAllInVnd * 22,
    dailyRateVnd: c.fullDay8hAllInVnd,
    yellowPlate: c.plateNumber,
  })),
];

export default function B2bBookingsPage() {
  const { locale } = useLocale();
  const isEn = locale === 'en';
  const {
    account,
    employees,
    bookings,
    role,
    availableCreditVnd,
    submitBooking,
    approveOrRejectBooking,
  } = useB2bContext();

  const [requireVatInvoice, setRequireVatInvoice] = useState<boolean>(true);
  const [modeFilter, setModeFilter] = useState<'ALL' | 'SELF_DRIVE' | 'CHAUFFEUR'>('ALL');
  const [cityFilter, setCityFilter] = useState<CityCode | 'ALL'>('ALL');
  const [selectedSupplyId, setSelectedSupplyId] = useState<string>(B2B_SUPPLY_CATALOG[0]?.id ?? '');
  const [durationType, setDurationType] = useState<'DAILY_5D' | 'MONTHLY_1M' | 'YEARLY_12M'>(
    'MONTHLY_1M',
  );
  const [vehicleQty, setVehicleQty] = useState<number>(1);
  const [costCenterId, setCostCenterId] = useState<string>(
    account.costCenters[0]?.costCenterId ?? 'cc-sales',
  );
  const [driverId, setDriverId] = useState<string>(employees[0]?.employeeId ?? 'emp-001');
  const [startDate, setStartDate] = useState<string>('2026-12-20');
  const [feedback, setFeedback] = useState<{ ok: boolean; text: string } | null>(null);
  const [submitting, setSubmitting] = useState<boolean>(false);

  const filteredCatalog = useMemo(() => {
    return B2B_SUPPLY_CATALOG.filter((item) => {
      if (requireVatInvoice && !item.isB2bVatReady) return false;
      if (modeFilter === 'SELF_DRIVE' && item.serviceMode === 'YELLOW_PLATE_CHAUFFEUR') return false;
      if (modeFilter === 'CHAUFFEUR' && item.serviceMode !== 'YELLOW_PLATE_CHAUFFEUR') return false;
      if (cityFilter !== 'ALL' && item.cityCode !== cityFilter) return false;
      return true;
    });
  }, [requireVatInvoice, modeFilter, cityFilter]);

  const hiddenNonVatCount = useMemo(
    () => B2B_SUPPLY_CATALOG.filter((i) => !i.isB2bVatReady).length,
    [],
  );

  const selectedVehicle =
    filteredCatalog.find((v) => v.id === selectedSupplyId) ?? filteredCatalog[0] ?? null;

  const orderTotalVnd = useMemo(() => {
    if (!selectedVehicle) return 0;
    const unitTotal =
      durationType === 'DAILY_5D'
        ? selectedVehicle.dailyRateVnd * 5
        : durationType === 'MONTHLY_1M'
          ? selectedVehicle.monthlyRateVnd
          : Math.round(selectedVehicle.monthlyRateVnd * 11.2); // Yearly corporate discount
    return unitTotal * vehicleQty;
  }, [selectedVehicle, durationType, vehicleQty]);

  const exceedsCreditLimit = orderTotalVnd > availableCreditVnd;
  const canApprove = role === 'COMPANY_ADMIN' || role === 'DEPT_APPROVER';

  const handleCreateOrder = async () => {
    setFeedback(null);
    if (!selectedVehicle) return;
    const driver = employees.find((e) => e.employeeId === driverId) ?? employees[0];
    if (!driver) return;
    setSubmitting(true);
    const durationLabel =
      durationType === 'DAILY_5D'
        ? `${vehicleQty} xe × 5 ngày`
        : durationType === 'MONTHLY_1M'
          ? `${vehicleQty} xe × 1 tháng (30 ngày)`
          : `${vehicleQty} xe × Hợp đồng năm (12 tháng)`;

    const res = await submitBooking({
      vehicleId: selectedVehicle.id,
      costCenterId,
      authorizedDriverUserId: driver.employeeId,
      driverName:
        selectedVehicle.serviceMode === 'YELLOW_PLATE_CHAUFFEUR'
          ? `Tài xế biển vàng (${selectedVehicle.yellowPlate ?? 'NĐ 158'})`
          : driver.fullName,
      serviceMode:
        selectedVehicle.serviceMode === 'YELLOW_PLATE_CHAUFFEUR'
          ? 'YELLOW_PLATE_CHAUFFEUR'
          : durationType === 'DAILY_5D'
            ? 'SELF_DRIVE_BUSINESS'
            : 'SELF_DRIVE_LONG_TERM',
      cityCode: selectedVehicle.cityCode,
      vehicleTitle: selectedVehicle.title,
      supplierName: selectedVehicle.supplierName,
      b2bSupplierType: selectedVehicle.b2bSupplierType,
      isB2bVatReady: selectedVehicle.isB2bVatReady,
      startDate,
      endDate: '2027-01-20',
      durationLabel,
      requireVatInvoice,
      totalAllInVnd: orderTotalVnd,
      vehicleQuantity: vehicleQty,
    });
    setFeedback({ ok: res.ok, text: res.message });
    setSubmitting(false);
  };

  return (
    <div className="space-y-6">
      <div>
        <span className="inline-flex items-center gap-1.5 rounded-full border border-[#00A9C6]/30 bg-[#E0F4F8] px-3 py-1 text-xs font-bold text-[#008BA3]">
          <CalendarPlus className="h-3.5 w-3.5" />
          <span>{isEn ? 'Corporate Bookings · VAT Filter & Credit Guard' : 'Đặt xe B2B dài hạn / theo lô · Lọc chuẩn VAT'}</span>
        </span>
        <h1 className="mt-2 text-2xl font-extrabold tracking-tight text-[#0F2336]">
          {isEn
            ? 'Book B2B Fleet (Self-Drive & Yellow-Plate Chauffeur) + Dept Approval'
            : 'Đặt xe Doanh nghiệp (Tự lái / Có tài xế biển vàng) & Duyệt Phòng ban'}
        </h1>
      </div>

      {/* Create Corporate Booking Builder */}
      <section className="rounded-2xl border border-[#E2E8F0] bg-white p-5 shadow-sm">
        {/* Mandatory VAT Filter Toggle */}
        <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-[#C6EFE0] bg-[#F2FBF7] p-4">
          <label className="flex cursor-pointer items-start gap-2.5 text-xs">
            <input
              type="checkbox"
              checked={requireVatInvoice}
              onChange={(e) => setRequireVatInvoice(e.target.checked)}
              className="mt-0.5 h-4 w-4 rounded border-[#10B981] text-[#059669] accent-[#059669]"
            />
            <div>
              <div className="font-extrabold text-[#0F2336]">
                {isEn
                  ? 'VAT Invoice Required (Auto-filter ONLY is_b2b_vat_ready = true)'
                  : 'Yêu cầu xuất Hóa đơn GTGT (Tự động lọc CHỈ xe is_b2b_vat_ready = true)'}
              </div>
              <p className="mt-0.5 text-[11px] text-[#059669]">
                {isEn
                  ? `Allowed VAT suppliers: LEGAL_ENTITY_FLEET, HOUSEHOLD_BUSINESS_VAT, APPROVED_RESELLER_MODEL. (${hiddenNonVatCount} non-VAT individual P2P cars automatically hidden when checked.)`
                  : `Chỉ hiển thị nguồn xe LEGAL_ENTITY_FLEET, HOUSEHOLD_BUSINESS_VAT và APPROVED_RESELLER_MODEL. (${hiddenNonVatCount} xe cá nhân P2P không xuất VAT tự động bị loại trừ khi bật.)`}
              </p>
            </div>
          </label>

          <div className="flex flex-wrap items-center gap-1.5 text-xs">
            <Filter className="h-3.5 w-3.5 text-slate-500" />
            {(
              [
                { id: 'ALL', label: isEn ? 'All' : 'Tất cả' },
                { id: 'SELF_DRIVE', label: isEn ? 'Self-Drive' : 'Tự lái' },
                { id: 'CHAUFFEUR', label: isEn ? 'Yellow-Plate' : 'Có tài xế biển vàng' },
              ] as const
            ).map((m) => (
              <button
                key={m.id}
                type="button"
                onClick={() => setModeFilter(m.id)}
                className={`rounded-lg px-2.5 py-1 font-bold transition ${
                  modeFilter === m.id
                    ? 'bg-[#00A9C6] text-white shadow-sm'
                    : 'bg-white text-slate-700 ring-1 ring-[#E2E8F0] hover:bg-[#F8FAFC]'
                }`}
              >
                {m.label}
              </button>
            ))}
            <select
              value={cityFilter}
              onChange={(e) => setCityFilter(e.target.value as CityCode | 'ALL')}
              className="rounded-lg border border-slate-300 bg-white px-2 py-1 text-xs font-bold"
            >
              <option value="ALL">5 Cities</option>
              <option value="SGN">SGN</option>
              <option value="HAN">HAN</option>
              <option value="DAD">DAD</option>
              <option value="CXR">CXR</option>
              <option value="PQC">PQC</option>
            </select>
          </div>
        </div>

        {/* Form Controls */}
        <div className="mt-5 grid gap-4 lg:grid-cols-12 text-xs">
          <div className="lg:col-span-5">
            <label className="mb-1 block font-bold text-slate-700">
              {isEn
                ? `Eligible Vehicles (${filteredCatalog.length})`
                : `Chọn phương tiện đạt chuẩn (${filteredCatalog.length})`}
            </label>
            <select
              value={selectedVehicle?.id ?? ''}
              onChange={(e) => setSelectedSupplyId(e.target.value)}
              className="w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-semibold text-slate-900"
            >
              {filteredCatalog.map((item) => (
                <option key={item.id} value={item.id}>
                  [{item.cityCode}] {item.title} — {item.b2bSupplierType}
                </option>
              ))}
            </select>
            {selectedVehicle && (
              <div className="mt-2 flex flex-wrap items-center gap-1.5 text-[11px]">
                <span className="inline-flex items-center gap-1 rounded bg-emerald-100 px-2 py-0.5 font-mono font-bold text-emerald-900">
                  <ShieldCheck className="h-3 w-3" />
                  <span>{selectedVehicle.b2bSupplierType}</span>
                </span>
                <span className="text-slate-600">{selectedVehicle.supplierName}</span>
              </div>
            )}
          </div>

          <div className="lg:col-span-2">
            <label className="mb-1 block font-bold text-slate-700">
              {isEn ? 'Contract Term' : 'Kỳ hạn thuê'}
            </label>
            <select
              value={durationType}
              onChange={(e) =>
                setDurationType(e.target.value as 'DAILY_5D' | 'MONTHLY_1M' | 'YEARLY_12M')
              }
              className="w-full rounded-lg border border-slate-300 bg-white px-2.5 py-2 font-semibold"
            >
              <option value="DAILY_5D">{isEn ? '5-Day Trip' : 'Công tác 5 ngày'}</option>
              <option value="MONTHLY_1M">{isEn ? 'Monthly (30d)' : 'Thuê tháng (30 ngày)'}</option>
              <option value="YEARLY_12M">{isEn ? 'Yearly (12 mo)' : 'Hợp đồng năm (12 tháng)'}</option>
            </select>
          </div>

          <div className="lg:col-span-1">
            <label className="mb-1 block font-bold text-slate-700">
              {isEn ? 'Qty' : 'SL xe'}
            </label>
            <input
              type="number"
              min={1}
              max={10}
              value={vehicleQty}
              onChange={(e) => setVehicleQty(Math.max(1, Number(e.target.value) || 1))}
              className="w-full rounded-lg border border-slate-300 px-2.5 py-2 font-mono font-bold"
            />
          </div>

          <div className="lg:col-span-2">
            <label className="mb-1 block font-bold text-slate-700">Cost Center</label>
            <select
              value={costCenterId}
              onChange={(e) => setCostCenterId(e.target.value)}
              className="w-full rounded-lg border border-slate-300 bg-white px-2.5 py-2 font-semibold"
            >
              {account.costCenters.map((cc) => (
                <option key={cc.costCenterId} value={cc.costCenterId}>
                  {cc.code}
                </option>
              ))}
            </select>
          </div>

          <div className="lg:col-span-2">
            <label className="mb-1 block font-bold text-slate-700">
              {isEn ? 'Authorized Driver' : 'Nhân viên lái'}
            </label>
            <select
              value={driverId}
              onChange={(e) => setDriverId(e.target.value)}
              className="w-full rounded-lg border border-slate-300 bg-white px-2.5 py-2 font-semibold"
            >
              {employees.map((emp) => (
                <option key={emp.employeeId} value={emp.employeeId}>
                  {emp.fullName} ({emp.ekycNfcStatus === 'VERIFIED_NFC' ? 'NFC ✓' : 'Pending'})
                </option>
              ))}
            </select>
          </div>
        </div>

        {/* Credit Limit Guard + Order Submission Strip */}
        <div className="mt-5 flex flex-col justify-between gap-4 rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-4 sm:flex-row sm:items-center">
          <div className="text-xs">
            <div className="flex flex-wrap items-center gap-3">
              <span>
                {isEn ? 'Start date:' : 'Ngày bắt đầu:'}{' '}
                <input
                  type="date"
                  value={startDate}
                  onChange={(e) => setStartDate(e.target.value)}
                  className="ml-1 rounded border border-slate-300 bg-white px-2 py-0.5 font-mono text-xs"
                />
              </span>
              <span>
                {isEn ? 'Available B2B Credit:' : 'Hạn mức công nợ khả dụng:'}{' '}
                <strong className="font-mono text-[#008BA3]">
                  {formatVnd(availableCreditVnd)}
                </strong>
              </span>
            </div>
            <div className="mt-1.5 text-sm font-extrabold text-[#0F2336]">
              {isEn ? 'Estimated Postpaid Order Total:' : 'Tổng giá trị đơn ghi công nợ B2B:'}{' '}
              <span
                className={`font-mono ${
                  exceedsCreditLimit ? 'text-red-600' : 'text-[#059669]'
                }`}
              >
                {formatVnd(orderTotalVnd)}
              </span>
            </div>
          </div>

          <button
            type="button"
            disabled={submitting || exceedsCreditLimit || !selectedVehicle}
            onClick={() => void handleCreateOrder()}
            className="rounded-xl bg-[#00A9C6] px-5 py-3 text-xs font-bold text-white shadow-sm transition hover:bg-[#008BA3] disabled:cursor-not-allowed disabled:bg-slate-300 disabled:text-slate-600"
          >
            {submitting
              ? '...'
              : isEn
                ? 'Submit for Department Approval'
                : 'Gửi đơn chờ Duyệt Phòng ban'}
          </button>
        </div>

        {/* Over-Credit-Limit Guard Red Alert */}
        {exceedsCreditLimit && (
          <div className="mt-3 flex items-start gap-2.5 rounded-xl border-2 border-red-300 bg-red-50 p-3.5 text-xs text-red-950">
            <AlertOctagon className="mt-0.5 h-5 w-5 shrink-0 text-red-600" />
            <div>
              <div className="font-extrabold uppercase">
                {isEn
                  ? 'OVER-CREDIT-LIMIT GUARD TRIGGERED — ORDER BLOCKED'
                  : 'CẢNH BÁO VƯỢT HẠN MỨC CÔNG NỢ B2B — ĐÃ KHÓA ĐẶT ĐƠN'}
              </div>
              <p className="mt-0.5">
                {isEn
                  ? `Order total (${formatVnd(orderTotalVnd)}) exceeds available postpaid credit headroom (${formatVnd(availableCreditVnd)}). Settle open billing statements via TGTT/Bank or reduce vehicle quantity / term.`
                  : `Giá trị đơn (${formatVnd(orderTotalVnd)}) vượt hạn mức công nợ khả dụng (${formatVnd(availableCreditVnd)}). Vui lòng đối soát thanh toán bảng kê qua TGTT/Ngân hàng hoặc giảm số lượng/kỳ hạn.`}
              </p>
            </div>
          </div>
        )}

        {feedback && (
          <div
            className={`mt-3 rounded-xl border px-4 py-3 text-xs font-semibold ${
              feedback.ok
                ? 'border-emerald-200 bg-emerald-50 text-emerald-900'
                : 'border-red-200 bg-red-50 text-red-900'
            }`}
          >
            {feedback.text}
          </div>
        )}
      </section>

      {/* Department Approval Queue & All Corporate Bookings */}
      <section className="overflow-hidden rounded-2xl border border-[#E2E8F0] bg-white shadow-sm">
        <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[#E2E8F0] bg-[#F8FAFC] px-5 py-3.5">
          <h2 className="text-sm font-bold text-[#0F2336]">
            {isEn
              ? 'Department Approval Queue & Corporate Bookings'
              : 'Hàng đợi Duyệt Phòng ban & Danh sách Đơn B2B'}
          </h2>
          <span className="text-xs text-slate-500">
            {canApprove
              ? isEn
                ? `Active role ${role} can approve/reject pending trips`
                : `Vai trò ${role} có quyền duyệt / từ chối đơn phòng ban`
              : isEn
                ? 'Switch to COMPANY_ADMIN or DEPT_APPROVER to approve'
                : 'Chuyển vai trò COMPANY_ADMIN / DEPT_APPROVER để duyệt'}
          </span>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-200 bg-white text-slate-500">
              <tr>
                <th className="px-4 py-3 font-semibold">Booking / Cost Center</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Vehicle & Supplier VAT Model' : 'Phương tiện & Nguồn VAT'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Driver & Term' : 'Tài xế & Kỳ hạn'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Total' : 'Tổng tiền'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Approval Action' : 'Trạng thái / Phê duyệt'}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {bookings.map((b) => (
                <tr key={b.bookingId} className="hover:bg-slate-50/70">
                  <td className="px-4 py-3">
                    <div className="font-mono font-bold text-[#0F2336]">{b.bookingId}</div>
                    <div className="font-mono text-[11px] font-semibold text-[#008BA3]">
                      {b.costCenterCode} · {b.cityCode}
                    </div>
                  </td>
                  <td className="px-4 py-3">
                    <div className="font-semibold text-[#0F2336]">{b.vehicleTitle}</div>
                    <div className="mt-0.5 flex flex-wrap items-center gap-1.5 text-[10px]">
                      <span className="rounded border border-[#C6EFE0] bg-[#F2FBF7] px-1.5 py-0.5 font-mono font-bold text-[#059669]">
                        {b.b2bSupplierType}
                      </span>
                      <span className="text-slate-500">{b.supplierName}</span>
                    </div>
                  </td>
                  <td className="px-4 py-3">
                    <div className="font-medium text-slate-800">{b.driverName}</div>
                    <div className="text-[11px] text-slate-500">{b.durationLabel}</div>
                  </td>
                  <td className="px-4 py-3 font-mono font-bold text-[#0F2336]">
                    {formatVnd(b.totalAllInVnd)}
                  </td>
                  <td className="px-4 py-3">
                    {b.approvalStatus === 'PENDING_DEPT_APPROVAL' && canApprove ? (
                      <div className="flex flex-wrap gap-1.5">
                        <button
                          type="button"
                          onClick={() => void approveOrRejectBooking(b.bookingId, 'APPROVED')}
                          className="inline-flex items-center gap-1 rounded-lg bg-[#059669] px-2.5 py-1 text-[11px] font-bold text-white transition hover:bg-[#047857]"
                        >
                          <CheckCircle2 className="h-3 w-3" />
                          <span>{isEn ? 'Approve' : 'Duyệt'}</span>
                        </button>
                        <button
                          type="button"
                          onClick={() => void approveOrRejectBooking(b.bookingId, 'REJECTED')}
                          className="inline-flex items-center gap-1 rounded-lg border border-red-300 bg-red-50 px-2.5 py-1 text-[11px] font-bold text-red-700 hover:bg-red-100"
                        >
                          <XCircle className="h-3 w-3" />
                          <span>{isEn ? 'Reject' : 'Từ chối'}</span>
                        </button>
                      </div>
                    ) : (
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
                    )}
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
