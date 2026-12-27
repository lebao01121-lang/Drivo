'use client';

import { useEffect, useMemo, useState } from 'react';
import Link from 'next/link';
import {
  AlertTriangle,
  BadgeCheck,
  CheckCircle2,
  Clock,
  FileCheck2,
  Plus,
  ShieldCheck,
  Trash2,
  UserCheck,
  Users,
} from 'lucide-react';
import { useLocale } from '@/components/i18n/LocaleProvider';
import { BilingualLegalPreview } from '@/components/legal/BilingualLegalPreview';
import { formatVietnamDate, formatVnd } from '@/lib/format';
import {
  LEGAL_SLOGAN,
  LEGAL_SLOGAN_EN,
  YELLOW_PLATE_SEPARATION_NOTE,
  YELLOW_PLATE_SEPARATION_NOTE_EN,
} from '@/lib/legal';
import {
  createYellowPlateChauffeurBooking,
  fetchYellowPlateChauffeurListings,
} from '@/lib/v20-api';
import { OFFLINE_PREVIEW_CHAUFFEUR_LISTINGS } from '@/lib/v20-preview';
import type {
  ChauffeurBookingConfirmation,
  CityCode,
  PassengerManifestItem,
  YellowPlateChauffeurListing,
} from '@/lib/types';

type ServicePkg = 'AIRPORT_TRANSFER' | 'CITY_8H' | 'INTERCITY_DAY';

const PKG_DURATION_HOURS: Record<ServicePkg, number> = {
  AIRPORT_TRANSFER: 1.5,
  CITY_8H: 3.0,
  INTERCITY_DAY: 4.5,
};

export function ChauffeurBookingClient() {
  const { locale } = useLocale();
  const isEn = locale === 'en';

  const [listings, setListings] = useState<YellowPlateChauffeurListing[]>(
    OFFLINE_PREVIEW_CHAUFFEUR_LISTINGS,
  );
  const [cityFilter, setCityFilter] = useState<CityCode | 'ALL'>('ALL');
  const [selectedId, setSelectedId] = useState<string>(
    OFFLINE_PREVIEW_CHAUFFEUR_LISTINGS[0]?.listingId ?? '',
  );
  const [servicePkg, setServicePkg] = useState<ServicePkg>('AIRPORT_TRANSFER');
  const [pickupLocation, setPickupLocation] = useState<string>(
    'Sân bay Quốc tế Tân Sơn Nhất — Ga T2',
  );
  const [dropoffLocation, setDropoffLocation] = useState<string>(
    'Khách sạn Park Hyatt, Quận 1, TP.HCM',
  );
  const [departureDate, setDepartureDate] = useState<string>('2026-12-16T09:00');
  const [passengers, setPassengers] = useState<PassengerManifestItem[]>([
    { fullName: 'Nguyễn Minh Triết', idOrPassport: '079090018821', phone: '0909424518' },
    { fullName: 'David Alexander Miller', idOrPassport: 'US-P9482104', phone: '0908112233' },
  ]);
  const [formError, setFormError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState<boolean>(false);
  const [confirmation, setConfirmation] = useState<ChauffeurBookingConfirmation | null>(null);

  useEffect(() => {
    void fetchYellowPlateChauffeurListings().then((res) => {
      if (res.data.length > 0) setListings(res.data);
    });
  }, []);

  const filtered = useMemo(
    () =>
      cityFilter === 'ALL'
        ? listings
        : listings.filter((item) => item.cityCode === cityFilter),
    [listings, cityFilter],
  );

  const selectedListing =
    filtered.find((l) => l.listingId === selectedId) ?? filtered[0] ?? listings[0];

  const tripDrivingHours = PKG_DURATION_HOURS[servicePkg];
  const projectedContinuousHours =
    (selectedListing?.continuousDrivingHoursUsed ?? 0) + tripDrivingHours;
  const projectedDailyHours = (selectedListing?.dailyDrivingHoursUsed ?? 0) + tripDrivingHours;
  const driverHoursViolation =
    projectedContinuousHours > (selectedListing?.maxContinuousHours ?? 4) ||
    projectedDailyHours > (selectedListing?.maxDailyHours ?? 10);

  const totalAllInVnd = useMemo(() => {
    if (!selectedListing) return 0;
    if (servicePkg === 'AIRPORT_TRANSFER') return selectedListing.airportTransferAllInVnd;
    if (servicePkg === 'CITY_8H') return selectedListing.fullDay8hAllInVnd;
    return Math.round(selectedListing.fullDay8hAllInVnd * 1.35);
  }, [selectedListing, servicePkg]);

  const addPassenger = () => {
    if (selectedListing && passengers.length >= selectedListing.seats - 1) return;
    setPassengers((prev) => [...prev, { fullName: '', idOrPassport: '', phone: '' }]);
  };

  const updatePassenger = (
    idx: number,
    field: keyof PassengerManifestItem,
    value: string,
  ) => {
    setPassengers((prev) =>
      prev.map((p, i) => (i === idx ? { ...p, [field]: value } : p)),
    );
  };

  const removePassenger = (idx: number) => {
    if (passengers.length <= 1) return;
    setPassengers((prev) => prev.filter((_, i) => i !== idx));
  };

  const handleSubmit = async () => {
    setFormError(null);
    if (!selectedListing) return;

    if (driverHoursViolation) {
      setFormError(
        isEn
          ? 'Blocked by Law 2024 Driving Hours Guard: projected driving time exceeds 4h continuous or 10h daily limit. Please select another compliant driver or shorter leg.'
          : 'Bị chặn bởi Kiểm soát Giờ lái Luật TTATGTĐB 2024: thời gian lái dự kiến vượt trần 4 giờ liên tục hoặc 10 giờ/ngày. Vui lòng chọn tài xế khác đủ quỹ giờ lái.',
      );
      return;
    }

    const validPassengers = passengers.filter((p) => p.fullName.trim().length >= 2);
    if (validPassengers.length === 0) {
      setFormError(
        isEn
          ? 'Mandatory Passenger Manifest (Decree 158/2024): Enter at least 1 passenger full name before issuing the Electronic Transport Contract.'
          : 'Bắt buộc khai báo Danh sách hành khách theo NĐ 158/2024: Vui lòng nhập họ tên tối thiểu 1 hành khách trước khi lập Hợp đồng vận tải điện tử.',
      );
      return;
    }

    if (!pickupLocation.trim() || !dropoffLocation.trim()) {
      setFormError(
        isEn
          ? 'Please enter both pickup and drop-off addresses.'
          : 'Vui lòng nhập đầy đủ điểm đón và điểm trả khách.',
      );
      return;
    }

    setSubmitting(true);
    const res = await createYellowPlateChauffeurBooking({
      listing: selectedListing,
      pickupLocation: pickupLocation.trim(),
      dropoffLocation: dropoffLocation.trim(),
      departureAt: `${departureDate}:00+07:00`,
      estimatedDurationMinutes: Math.round(tripDrivingHours * 60),
      servicePackage: servicePkg,
      passengers: validPassengers,
      totalAllInVnd,
    });
    setConfirmation(res.data);
    setSubmitting(false);
  };

  return (
    <div className="space-y-8">
      {/* Emerald ND 158/2024 Yellow-Plate Compliance Header Banner */}
      <section className="rounded-2xl border border-[#10B981]/40 bg-gradient-to-r from-[#F2FBF7] via-white to-[#E4F5F8] p-6 shadow-sm">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex flex-wrap items-center gap-2">
            <span className="inline-flex items-center gap-1.5 rounded-full bg-[#059669] px-3.5 py-1 text-xs font-extrabold text-white shadow-sm">
              <ShieldCheck className="h-3.5 w-3.5" />
              <span>
                {isEn
                  ? 'DECREE 158/2024 COMPLIANCE · YELLOW-PLATE CHAUFFEUR'
                  : 'TUÂN THỦ NĐ 158/2024/NĐ-CP · XE CÓ TÀI XẾ BIỂN VÀNG'}
              </span>
            </span>
            <span className="inline-flex items-center gap-1 rounded border-2 border-[#0F2336] bg-amber-400 px-2.5 py-0.5 font-mono text-[11px] font-extrabold text-[#0F2336]">
              <UserCheck className="h-3 w-3" />
              <span>{isEn ? 'COMMERCIAL YELLOW PLATE' : 'BIỂN VÀNG KINH DOANH'}</span>
            </span>
            <span className="rounded-full bg-[#0F2336] px-2.5 py-1 text-[11px] font-bold text-white">
              {isEn ? 'Strictly Separated from Self-Drive' : 'Tách biệt hoàn toàn với Xe Tự Lái'}
            </span>
          </div>

          <div className="flex flex-wrap gap-2 text-xs font-bold">
            <Link
              href="/empty-leg"
              className="rounded-full border border-[#10B981]/40 bg-[#F2FBF7] px-3.5 py-1.5 text-[#059669] transition hover:bg-[#059669] hover:text-white"
            >
              {isEn ? 'Whole-Vehicle Empty-Leg →' : 'Empty-Leg nguyên chuyến →'}
            </Link>
            <Link
              href="/rfq-su-kien"
              className="rounded-full border border-[#00A9C6]/40 bg-[#E0F4F8] px-3.5 py-1.5 text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white"
            >
              {isEn ? 'Event & Wedding RFQ →' : 'RFQ Sự kiện / Đám cưới →'}
            </Link>
          </div>
        </div>

        <h1 className="mt-4 text-2xl font-extrabold tracking-tight text-[#0F2336] sm:text-3xl">
          {isEn
            ? 'Licensed Yellow-Plate Chauffeur Service Across 5 Cities'
            : 'Đặt xe Có tài xế Biển Vàng Hợp đồng trên 5 Thành phố'}
        </h1>
        <p className="mt-2 text-xs leading-relaxed text-slate-700 sm:text-sm">
          {isEn ? YELLOW_PLATE_SEPARATION_NOTE_EN : YELLOW_PLATE_SEPARATION_NOTE}
        </p>
        <p className="mt-2 inline-flex items-center gap-1.5 rounded-full bg-[#F2FBF7] px-3 py-1 text-xs font-bold text-[#059669] ring-1 ring-[#10B981]/25">
          <BadgeCheck className="h-3.5 w-3.5 text-[#10B981]" />
          <span>{isEn ? LEGAL_SLOGAN_EN : LEGAL_SLOGAN}</span>
        </p>
      </section>

      {/* 5-City Filter */}
      <div className="flex flex-wrap items-center gap-2">
        <span className="text-xs font-bold uppercase tracking-wider text-slate-500">
          {isEn ? 'Filter City:' : 'Chọn thành phố:'}
        </span>
        {(['ALL', 'SGN', 'HAN', 'DAD', 'CXR', 'PQC'] as const).map((code) => (
          <button
            key={code}
            type="button"
            onClick={() => setCityFilter(code)}
            className={`rounded-full px-3.5 py-1.5 text-xs font-bold transition ${
              cityFilter === code
                ? 'bg-[#00A9C6] text-white shadow-sm'
                : 'border border-[#E2E8F0] bg-white text-[#0F2336] hover:border-[#00A9C6] hover:bg-[#E0F4F8]/60'
            }`}
          >
            {code === 'ALL' ? (isEn ? 'All 5 Cities' : 'Tất cả 5 TP') : code}
          </button>
        ))}
      </div>

      {/* Main Split: Yellow-Plate Fleet List (7 cols) + Manifest & Contract Booking Panel (5 cols) */}
      <div className="grid gap-6 lg:grid-cols-12">
        <div className="space-y-4 lg:col-span-7">
          {filtered.map((item) => {
            const isSelected = selectedListing?.listingId === item.listingId;
            const highHours =
              item.continuousDrivingHoursUsed >= 3.2 || item.dailyDrivingHoursUsed >= 8.0;
            return (
              <article
                key={item.listingId}
                onClick={() => {
                  setSelectedId(item.listingId);
                  setConfirmation(null);
                  setFormError(null);
                }}
                className={`cursor-pointer rounded-2xl border p-5 shadow-sm transition ${
                  isSelected
                    ? 'border-[#00A9C6] bg-[#E4F5F8]/35 ring-2 ring-[#00A9C6]/25'
                    : 'border-[#E2E8F0] bg-white hover:border-[#00A9C6]/60'
                }`}
              >
                <div className="flex flex-wrap items-start justify-between gap-3">
                  <div>
                    <div className="flex flex-wrap items-center gap-2">
                      {/* Authentic Yellow Commercial License Plate */}
                      <span className="rounded border-2 border-[#0F2336] bg-amber-400 px-2.5 py-0.5 font-mono text-xs font-extrabold text-[#0F2336] shadow-sm">
                        {item.plateNumber}
                      </span>
                      <span className="rounded-full bg-[#0F2336] px-2.5 py-0.5 text-[10px] font-bold text-white">
                        {item.cityCode}
                      </span>
                      <span className="inline-flex items-center gap-1 rounded-full bg-[#F2FBF7] px-2.5 py-0.5 text-[10px] font-bold text-[#059669] ring-1 ring-[#10B981]/25">
                        <BadgeCheck className="h-3 w-3 text-[#10B981]" />
                        <span>GPKD: {item.transportLicenseNo}</span>
                      </span>
                      <span className="rounded-full bg-[#E0F4F8] px-2.5 py-0.5 text-[10px] font-bold text-[#008BA3]">
                        VAT B2B-Ready
                      </span>
                    </div>
                    <h2 className="mt-2.5 text-base font-extrabold text-[#0F2336]">
                      {item.vehicleTitle}
                    </h2>
                    <p className="text-xs font-medium text-slate-600">{item.enterpriseName}</p>
                  </div>

                  <div className="text-right">
                    <div className="text-[11px] font-semibold text-slate-500">
                      {isEn ? 'Full Day 8h All-in' : 'Gói 8 giờ All-in'}
                    </div>
                    <div className="font-mono text-lg font-extrabold text-[#008BA3]">
                      {formatVnd(item.fullDay8hAllInVnd)}
                    </div>
                    <div className="text-[11px] text-slate-500">
                      {isEn ? 'Airport:' : 'Đón tiễn SB:'}{' '}
                      <strong className="font-mono text-[#0F2336]">
                        {formatVnd(item.airportTransferAllInVnd)}
                      </strong>
                    </div>
                  </div>
                </div>

                {/* Decree 158 Compliance Grid */}
                <div className="mt-4 grid gap-2.5 rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-3 text-[11px] sm:grid-cols-3">
                  <div>
                    <div className="text-slate-500">
                      {isEn ? 'Contract Badge (Phù hiệu)' : 'Phù hiệu Xe hợp đồng'}
                    </div>
                    <div className="mt-0.5 font-mono font-bold text-[#0F2336]">
                      {item.contractBadgeNo}
                    </div>
                    <div className="text-[10px] font-semibold text-[#059669]">
                      {isEn ? 'Valid until' : 'Hạn đến'}:{' '}
                      {formatVietnamDate(item.contractBadgeExpiresAt)}
                    </div>
                  </div>
                  <div>
                    <div className="text-slate-500">
                      {isEn ? 'Commercial Inspection & PAX Ins.' : 'Đăng kiểm KD & BH Hành khách'}
                    </div>
                    <div className="mt-0.5 font-mono font-bold text-[#0F2336]">
                      {item.passengerInsurancePolicy}
                    </div>
                    <div className="text-[10px] text-slate-600">
                      {isEn ? 'Inspection' : 'ĐK KD'}:{' '}
                      {formatVietnamDate(item.commercialInspectionExpiresAt)}
                    </div>
                  </div>
                  <div>
                    <div className="text-slate-500">
                      {isEn ? 'Professional Driver' : 'Tài xế Chuyên nghiệp'}
                    </div>
                    <div className="mt-0.5 font-bold text-[#0F2336]">
                      {item.driverName} ({item.driverLicenseClass})
                    </div>
                    <div className="text-[10px] text-slate-600">
                      {item.driverExperienceYears} {isEn ? 'yrs exp' : 'năm KN'} · ★{' '}
                      {item.driverRating}
                    </div>
                  </div>
                </div>

                {/* Law 2024 Driving Hours 4h / 10h Compliance Indicator */}
                <div
                  className={`mt-3 flex flex-wrap items-center justify-between gap-2 rounded-xl border px-3 py-2 text-xs ${
                    highHours
                      ? 'border-amber-300 bg-[#FEF3C7] text-[#92400E]'
                      : 'border-[#10B981]/30 bg-[#F2FBF7] text-[#059669]'
                  }`}
                >
                  <span className="inline-flex items-center gap-1.5 font-semibold">
                    <Clock className="h-3.5 w-3.5" />
                    <span>
                      {isEn
                        ? 'Law 2024 Driving Hours Guard (Max 4h cont. / 10h daily):'
                        : 'Kiểm soát Giờ lái Luật 2024 (Trần 4h liên tục / 10h ngày):'}
                    </span>
                  </span>
                  <span className="font-mono font-bold">
                    {item.continuousDrivingHoursUsed}h/4h · {item.dailyDrivingHoursUsed}h/10h{' '}
                    {highHours
                      ? isEn
                        ? '(Near Limit — Short Leg Only)'
                        : '(Sắp chạm trần — Chỉ chặng ngắn)'
                      : isEn
                        ? '✓ Compliant'
                        : '✓ Đạt chuẩn'}
                  </span>
                </div>
              </article>
            );
          })}
        </div>

        {/* Right 5 Columns: Booking + Mandatory Passenger Manifest */}
        <aside className="lg:col-span-5">
          <div className="sticky top-20 space-y-4 rounded-2xl border border-[#E2E8F0] bg-white p-5 shadow-md">
            <div className="flex items-center justify-between border-b border-[#E2E8F0] pb-3">
              <div>
                <span className="text-[11px] font-bold uppercase tracking-wider text-[#059669]">
                  {isEn ? 'Decree 158 Chauffeur Checkout' : 'Đặt xe Biển Vàng NĐ 158'}
                </span>
                <h3 className="text-base font-extrabold text-[#0F2336]">
                  {selectedListing?.vehicleTitle}
                </h3>
              </div>
              <span className="rounded border-2 border-[#0F2336] bg-amber-400 px-2 py-0.5 font-mono text-xs font-extrabold text-[#0F2336]">
                {selectedListing?.plateNumber}
              </span>
            </div>

            {/* Package Selector */}
            <div className="grid grid-cols-3 gap-1.5 text-xs">
              {(
                [
                  { id: 'AIRPORT_TRANSFER', label: isEn ? 'Airport (1.5h)' : 'Đón SB (1.5h)' },
                  { id: 'CITY_8H', label: isEn ? 'City 8h (3h drive)' : 'Nội đô 8h' },
                  { id: 'INTERCITY_DAY', label: isEn ? 'Intercity (4.5h)' : 'Liên tỉnh (4.5h)' },
                ] as const
              ).map((pkg) => (
                <button
                  key={pkg.id}
                  type="button"
                  onClick={() => setServicePkg(pkg.id)}
                  className={`rounded-xl border px-2 py-2 font-bold transition ${
                    servicePkg === pkg.id
                      ? 'border-[#00A9C6] bg-[#E0F4F8] text-[#008BA3]'
                      : 'border-[#E2E8F0] bg-[#F8FAFC] text-[#0F2336] hover:border-[#00A9C6]/50'
                  }`}
                >
                  {pkg.label}
                </button>
              ))}
            </div>

            {/* Live Law 2024 Driving Hours Check Alert */}
            {driverHoursViolation && (
              <div className="flex items-start gap-2 rounded-xl border border-red-300 bg-red-50 p-3 text-xs text-red-900">
                <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-red-600" />
                <div>
                  <div className="font-bold">
                    {isEn
                      ? 'Law 2024 Driving Hours Limit Exceeded'
                      : 'Vượt giới hạn Giờ lái Luật TTATGTĐB 2024'}
                  </div>
                  <p className="mt-0.5">
                    {isEn
                      ? `Projected ${projectedContinuousHours.toFixed(1)}h continuous (max 4h) / ${projectedDailyHours.toFixed(1)}h daily (max 10h) for driver ${selectedListing?.driverName}. Select another driver or shorter transfer.`
                      : `Dự kiến ${projectedContinuousHours.toFixed(1)}h liên tục (trần 4h) / ${projectedDailyHours.toFixed(1)}h ngày (trần 10h) cho tài xế ${selectedListing?.driverName}. Chọn xe khác hoặc gói chặng ngắn hơn.`}
                  </p>
                </div>
              </div>
            )}

            {/* Route Inputs */}
            <div className="space-y-2.5 text-xs">
              <div>
                <label className="mb-1 block font-bold text-[#0F2336]">
                  {isEn ? 'Pickup Location' : 'Điểm đón khách'}
                </label>
                <input
                  type="text"
                  value={pickupLocation}
                  onChange={(e) => setPickupLocation(e.target.value)}
                  className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-3 py-2 text-[#0F2336] focus:border-[#00A9C6] focus:bg-white focus:outline-none"
                />
              </div>
              <div>
                <label className="mb-1 block font-bold text-[#0F2336]">
                  {isEn ? 'Drop-off / Itinerary Destination' : 'Điểm trả khách / Lịch trình'}
                </label>
                <input
                  type="text"
                  value={dropoffLocation}
                  onChange={(e) => setDropoffLocation(e.target.value)}
                  className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-3 py-2 text-[#0F2336] focus:border-[#00A9C6] focus:bg-white focus:outline-none"
                />
              </div>
              <div>
                <label className="mb-1 block font-bold text-[#0F2336]">
                  {isEn ? 'Departure Time' : 'Thời gian khởi hành'}
                </label>
                <input
                  type="datetime-local"
                  value={departureDate}
                  onChange={(e) => setDepartureDate(e.target.value)}
                  className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-3 py-2 font-mono text-[#0F2336] focus:border-[#00A9C6] focus:bg-white focus:outline-none"
                />
              </div>
            </div>

            {/* Mandatory Passenger Manifest Input (NĐ 158/2024) */}
            <div className="space-y-2.5 rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-3.5 text-xs">
              <div className="flex items-center justify-between">
                <span className="inline-flex items-center gap-1.5 font-bold text-[#0F2336]">
                  <Users className="h-3.5 w-3.5 text-[#00A9C6]" />
                  <span>
                    {isEn
                      ? `Mandatory Passenger Manifest (${passengers.length}/${(selectedListing?.seats ?? 7) - 1})`
                      : `Danh sách Hành khách bắt buộc (${passengers.length}/${(selectedListing?.seats ?? 7) - 1})`}
                  </span>
                </span>
                <button
                  type="button"
                  onClick={addPassenger}
                  className="inline-flex items-center gap-1 rounded-full border border-[#00A9C6]/40 bg-white px-2.5 py-1 text-[11px] font-bold text-[#008BA3] transition hover:bg-[#E0F4F8]"
                >
                  <Plus className="h-3 w-3" />
                  <span>{isEn ? 'Add' : 'Thêm'}</span>
                </button>
              </div>
              <p className="text-[11px] text-slate-500">
                {isEn
                  ? 'Required by Decree 158/2024/ND-CP to attach to the Electronic Passenger Transport Contract.'
                  : 'Bắt buộc theo NĐ 158/2024/NĐ-CP để đính kèm Hợp đồng vận tải hành khách điện tử.'}
              </p>

              <div className="space-y-2">
                {passengers.map((p, idx) => (
                  <div
                    key={idx}
                    className="grid grid-cols-12 items-center gap-1.5 rounded-lg bg-white p-2 ring-1 ring-[#E2E8F0]"
                  >
                    <input
                      type="text"
                      value={p.fullName}
                      onChange={(e) => updatePassenger(idx, 'fullName', e.target.value)}
                      placeholder={isEn ? 'Full Name *' : 'Họ tên hành khách *'}
                      className="col-span-6 rounded border border-[#E2E8F0] px-2 py-1 text-[11px] text-[#0F2336]"
                    />
                    <input
                      type="text"
                      value={p.idOrPassport ?? ''}
                      onChange={(e) => updatePassenger(idx, 'idOrPassport', e.target.value)}
                      placeholder={isEn ? 'ID / Passport' : 'CCCD / Hộ chiếu'}
                      className="col-span-5 rounded border border-[#E2E8F0] px-2 py-1 font-mono text-[11px] text-[#0F2336]"
                    />
                    <button
                      type="button"
                      onClick={() => removePassenger(idx)}
                      disabled={passengers.length <= 1}
                      aria-label="Remove passenger"
                      className="col-span-1 flex justify-center text-slate-400 hover:text-red-600 disabled:opacity-30"
                    >
                      <Trash2 className="h-3.5 w-3.5" />
                    </button>
                  </div>
                ))}
              </div>
            </div>

            {/* Price Summary */}
            <div className="rounded-xl border border-[#00A9C6]/30 bg-[#E4F5F8]/60 p-3.5 text-xs">
              <div className="flex items-center justify-between font-bold text-[#0F2336]">
                <span>{isEn ? 'Total All-in Charter (TGTT)' : 'Tổng giá All-in (qua TGTT)'}</span>
                <span className="font-mono text-lg font-extrabold text-[#008BA3]">
                  {formatVnd(totalAllInVnd)}
                </span>
              </div>
              <p className="mt-1 text-[11px] text-slate-600">
                {isEn
                  ? 'Includes fuel, licensed driver, passenger insurance & Electronic Decree 158 Contract.'
                  : 'Đã gồm tài xế biển vàng, nhiên liệu, bảo hiểm hành khách & Hợp đồng điện tử NĐ 158.'}
              </p>
            </div>

            {formError && (
              <p className="rounded-xl border border-red-200 bg-red-50 px-3 py-2 text-xs font-semibold text-red-800">
                {formError}
              </p>
            )}

            {confirmation ? (
              <div className="space-y-2.5 rounded-xl border border-[#10B981]/40 bg-[#F2FBF7] p-4 text-xs text-[#0F2336]">
                <div className="flex items-center gap-1.5 font-extrabold text-[#059669]">
                  <CheckCircle2 className="h-4 w-4 text-[#10B981]" />
                  <span>
                    {isEn
                      ? 'Yellow-Plate Chauffeur Booking Confirmed'
                      : 'Đã lập Hợp đồng Vận tải Biển Vàng thành công'}
                  </span>
                </div>
                <div className="grid grid-cols-2 gap-1 font-mono text-[11px]">
                  <span>Booking ID:</span>
                  <strong className="text-right">{confirmation.bookingId}</strong>
                  <span>NĐ 158 Contract:</span>
                  <strong className="text-right">{confirmation.contractCode}</strong>
                  <span>TGTT Ref:</span>
                  <strong className="text-right">{confirmation.tgttPaymentRef}</strong>
                  <span>Yellow Plate:</span>
                  <strong className="text-right">{confirmation.yellowPlate}</strong>
                </div>
              </div>
            ) : (
              <button
                type="button"
                disabled={submitting || driverHoursViolation}
                onClick={() => void handleSubmit()}
                className="drivo-cta-gradient flex w-full items-center justify-center gap-2 rounded-full px-4 py-3 text-sm font-bold text-white shadow-md disabled:cursor-not-allowed disabled:opacity-50"
              >
                <FileCheck2 className="h-4 w-4" />
                <span>
                  {submitting
                    ? isEn
                      ? 'Issuing Decree 158 Contract...'
                      : 'Đang phát hành Hợp đồng NĐ 158...'
                    : isEn
                      ? `Confirm & Pay via TGTT (${formatVnd(totalAllInVnd)})`
                      : `Xác nhận & Lập Hợp đồng NĐ 158 (${formatVnd(totalAllInVnd)})`}
                </span>
              </button>
            )}

            <p className="flex items-center gap-1.5 text-[11px] text-slate-600">
              <ShieldCheck className="h-3.5 w-3.5 text-[#10B981]" />
              <span>
                {isEn
                  ? 'Custodied via licensed TGTT · Eligible for B2B VAT e-Invoice.'
                  : 'Thanh toán qua đối tác TGTT NHNN · Hỗ trợ xuất hóa đơn GTGT doanh nghiệp.'}
              </span>
            </p>
          </div>
        </aside>
      </div>

      {/* Live Electronic Passenger Transport Contract Preview (Decree 158/2024 — Bilingual VI/EN) */}
      <BilingualLegalPreview
        mode="YELLOW_PLATE_CHAUFFEUR"
        vehicleTitle={selectedListing?.vehicleTitle}
        cityLabel={selectedListing?.cityCode}
        yellowPlate={selectedListing?.plateNumber}
        enterpriseName={selectedListing?.enterpriseName}
        transportLicenseNo={selectedListing?.transportLicenseNo}
        contractBadgeNo={selectedListing?.contractBadgeNo}
        passengerCount={passengers.filter((p) => p.fullName.trim().length > 0).length}
      />
    </div>
  );
}
