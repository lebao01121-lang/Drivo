'use client';

import { useMemo, useState } from 'react';
import Link from 'next/link';
import {
  BatteryCharging,
  Building2,
  List,
  Map as MapIcon,
  RotateCcw,
  Search,
  ShieldCheck,
  Sparkles,
  Zap,
} from 'lucide-react';
import { DrivoVehicleHeroSvg } from '@/components/brand/DrivoBrandMark';
import { useLocale } from '@/components/i18n/LocaleProvider';
import { SeoVehicleCardItem } from '@/components/seo/SeoVehicleCardItem';
import { formatVnd } from '@/lib/format';
import { LEGAL_SLOGAN, LEGAL_SLOGAN_EN } from '@/lib/legal';
import type { CityCode, RentalPackageType, SeoVehicleCard } from '@/lib/types';

interface MarketplaceSearchClientProps {
  vehicles: SeoVehicleCard[];
  initialCity: CityCode | 'ALL';
  initialEvOnly?: boolean;
  hanoiGateEnabled?: boolean;
}

const CITY_BOUNDS: Record<
  CityCode,
  { minLat: number; maxLat: number; minLng: number; maxLng: number; labelVi: string; labelEn: string }
> = {
  SGN: {
    minLat: 10.71,
    maxLat: 10.84,
    minLng: 106.62,
    maxLng: 106.79,
    labelVi: 'TP. Hồ Chí Minh (SGN)',
    labelEn: 'Ho Chi Minh City (SGN)',
  },
  HAN: {
    minLat: 20.99,
    maxLat: 21.24,
    minLng: 105.74,
    maxLng: 105.89,
    labelVi: 'Hà Nội (HAN)',
    labelEn: 'Hanoi (HAN)',
  },
  DAD: {
    minLat: 16.01,
    maxLat: 16.12,
    minLng: 108.15,
    maxLng: 108.28,
    labelVi: 'Đà Nẵng (DAD)',
    labelEn: 'Da Nang (DAD)',
  },
  CXR: {
    minLat: 11.98,
    maxLat: 12.28,
    minLng: 109.14,
    maxLng: 109.26,
    labelVi: 'Nha Trang (CXR)',
    labelEn: 'Nha Trang (CXR)',
  },
  PQC: {
    minLat: 10.12,
    maxLat: 10.28,
    minLng: 103.92,
    maxLng: 104.04,
    labelVi: 'Phú Quốc (PQC)',
    labelEn: 'Phu Quoc (PQC)',
  },
};

function projectToMapPercent(
  lat: number,
  lng: number,
  city: CityCode,
): { x: number; y: number } {
  const b = CITY_BOUNDS[city];
  const xRaw = ((lng - b.minLng) / (b.maxLng - b.minLng)) * 78 + 11;
  const yRaw = (1 - (lat - b.minLat) / (b.maxLat - b.minLat)) * 74 + 13;
  return {
    x: Math.max(10, Math.min(90, xRaw)),
    y: Math.max(12, Math.min(88, yRaw)),
  };
}

export function MarketplaceSearchClient({
  vehicles,
  initialCity,
  initialEvOnly = false,
  hanoiGateEnabled = true,
}: MarketplaceSearchClientProps) {
  const { locale } = useLocale();
  const isEn = locale === 'en';

  const [cityFilter, setCityFilter] = useState<CityCode | 'ALL'>(initialCity);
  const [viewMode, setViewMode] = useState<'LIST' | 'MAP'>('LIST');
  const [packageFilter, setPackageFilter] = useState<RentalPackageType>('DAILY');
  const [segmentFilter, setSegmentFilter] = useState<'ALL' | 'STANDARD' | 'LUXURY'>('ALL');
  const [seatsFilter, setSeatsFilter] = useState<'ALL' | '5' | '7'>('ALL');
  const [transmissionFilter, setTransmissionFilter] = useState<'ALL' | 'AT' | 'MT'>('ALL');
  const [evOnly, setEvOnly] = useState<boolean>(initialEvOnly);
  const [minRangeKm, setMinRangeKm] = useState<number>(0);
  const [chargingPortFilter, setChargingPortFilter] = useState<'ALL' | 'CCS2_DC_AC' | 'TYPE2_AC'>(
    'ALL',
  );
  const [minBatteryKwh, setMinBatteryKwh] = useState<number>(0);
  const [instantBookOnly, setInstantBookOnly] = useState<boolean>(false);
  const [zeroDepositOnly, setZeroDepositOnly] = useState<boolean>(false);
  const [b2bVatReadyOnly, setB2bVatReadyOnly] = useState<boolean>(false);
  const [keyword, setKeyword] = useState<string>('');
  const [selectedMapVehicleId, setSelectedMapVehicleId] = useState<string | null>(null);

  const filtered = useMemo(() => {
    const q = keyword.trim().toLowerCase();
    return vehicles.filter((v) => {
      if (cityFilter !== 'ALL' && v.cityCode !== cityFilter) return false;
      if (segmentFilter !== 'ALL' && v.segment !== segmentFilter) return false;
      if (seatsFilter === '5' && v.seats !== 5) return false;
      if (seatsFilter === '7' && v.seats < 7) return false;
      if (transmissionFilter !== 'ALL' && v.transmission !== transmissionFilter) return false;
      if (evOnly && v.fuelType !== 'EV') return false;
      if (evOnly && minRangeKm > 0 && (v.evRangeKm ?? 0) < minRangeKm) return false;
      if (evOnly && chargingPortFilter !== 'ALL' && v.evChargingPort !== chargingPortFilter) {
        return false;
      }
      if (evOnly && minBatteryKwh > 0 && (v.batteryCapacityKwh ?? 0) < minBatteryKwh) {
        return false;
      }
      if (packageFilter === 'HOURLY_4H_8H_KEYLESS' && (!v.hasTier2Keyless || !v.hourly4hAllInVnd)) {
        return false;
      }
      if (packageFilter === 'PACKAGE_12H_STAFFED' && (!v.isStaffedFleet || !v.package12hAllInVnd)) {
        return false;
      }
      if (instantBookOnly && !v.instantBookEnabled) return false;
      if (zeroDepositOnly && !(v.hasActiveGps && v.zeroDepositOptIn)) return false;
      if (b2bVatReadyOnly && !v.isB2bVatReady) return false;
      if (
        q &&
        !v.title.toLowerCase().includes(q) &&
        !v.districtLabel.toLowerCase().includes(q)
      ) {
        return false;
      }
      return true;
    });
  }, [
    vehicles,
    cityFilter,
    segmentFilter,
    seatsFilter,
    transmissionFilter,
    evOnly,
    minRangeKm,
    chargingPortFilter,
    minBatteryKwh,
    packageFilter,
    instantBookOnly,
    zeroDepositOnly,
    b2bVatReadyOnly,
    keyword,
  ]);

  const mapCity: CityCode = cityFilter === 'ALL' ? 'SGN' : cityFilter;
  const mapVehicles = useMemo(
    () => filtered.filter((v) => v.cityCode === mapCity),
    [filtered, mapCity],
  );
  const activeMapVehicle =
    mapVehicles.find((v) => v.vehicleId === selectedMapVehicleId) ?? mapVehicles[0] ?? null;

  const resetFilters = () => {
    setSegmentFilter('ALL');
    setSeatsFilter('ALL');
    setTransmissionFilter('ALL');
    setEvOnly(false);
    setMinRangeKm(0);
    setChargingPortFilter('ALL');
    setMinBatteryKwh(0);
    setPackageFilter('DAILY');
    setInstantBookOnly(false);
    setZeroDepositOnly(false);
    setB2bVatReadyOnly(false);
    setKeyword('');
  };

  return (
    <div className="space-y-6">
      {/* Ice-Wash Header Banner (Bilingual) */}
      <div className="drivo-hero-ice rounded-2xl border border-[#E2E8F0] p-6 shadow-sm">
        <div className="flex flex-wrap items-end justify-between gap-4">
          <div>
            <p className="text-xs font-bold uppercase tracking-wider text-[#008BA3]">
              {isEn
                ? 'DRIVO Marketplace V2.0 • 5 Cities (SGN · HAN · DAD · CXR · PQC)'
                : 'DRIVO Marketplace V2.0 • 5 Thành phố (SGN · HAN · DAD · CXR · PQC)'}
            </p>
            <h1 className="mt-1 text-2xl font-extrabold tracking-tight text-[#0F2336] sm:text-3xl">
              {isEn
                ? 'Search Self-Drive Cars & Direct Web Checkout'
                : 'Tìm xe ô tô tự lái & Đặt trực tiếp trên Web'}
            </h1>
            <p className="mt-2 max-w-3xl text-sm text-slate-600">
              {isEn
                ? 'Compare transparent 2-layer All-in prices across 5 cities, filter EV specs, Tier-2 Keyless 4h–8h hourly rentals, and B2B VAT-ready vehicles. Looking for a driver? Use our isolated Yellow-Plate Chauffeur flow.'
                : 'So sánh giá All-in 2 lớp minh bạch trên 5 thành phố, lọc xe điện EV, thuê theo giờ 4h–8h (Tier-2 Keyless), xe đạt chuẩn xuất VAT B2B hoặc bản đồ làm mờ khu vực P2P.'}
            </p>
          </div>

          <Link
            href="/co-tai-xe"
            className="inline-flex items-center gap-1.5 rounded-full border border-amber-400 bg-[#FEF3C7] px-4 py-2 text-xs font-bold text-[#92400E] transition hover:bg-amber-200"
          >
            <span>
              {isEn
                ? 'Need a Chauffeur? Switch to Yellow-Plate →'
                : 'Cần tài xế? Sang luồng Biển Vàng →'}
            </span>
          </Link>
        </div>
      </div>

      {/* Multi-city & Package Control Bar */}
      <section className="rounded-2xl border border-[#E2E8F0] bg-white p-5 shadow-sm">
        <div className="flex flex-wrap items-center justify-between gap-4 border-b border-[#E2E8F0] pb-4">
          <div className="flex flex-wrap items-center gap-2">
            <span className="text-xs font-bold uppercase tracking-wide text-slate-500">
              {isEn ? 'Active Cities:' : '5 Thành phố:'}
            </span>
            {(
              [
                { code: 'ALL', label: isEn ? 'All 5 Cities' : 'Tất cả 5 TP' },
                { code: 'SGN', label: isEn ? 'HCMC (SGN)' : 'TP.HCM (SGN)' },
                { code: 'HAN', label: isEn ? 'Hanoi (HAN)' : 'Hà Nội (HAN)' },
                { code: 'DAD', label: isEn ? 'Da Nang (DAD)' : 'Đà Nẵng (DAD)' },
                { code: 'CXR', label: isEn ? 'Nha Trang (CXR)' : 'Nha Trang (CXR)' },
                { code: 'PQC', label: isEn ? 'Phu Quoc (PQC)' : 'Phú Quốc (PQC)' },
              ] as const
            ).map((item) => (
              <button
                key={item.code}
                type="button"
                onClick={() => setCityFilter(item.code)}
                className={`rounded-full px-3.5 py-1.5 text-xs font-bold transition ${
                  cityFilter === item.code
                    ? 'bg-[#00A9C6] text-white shadow-sm'
                    : 'border border-[#E2E8F0] bg-[#F8FAFC] text-[#0F2336] hover:border-[#00A9C6] hover:bg-[#E0F4F8]/60'
                }`}
              >
                {item.label}
              </button>
            ))}
            {hanoiGateEnabled && (
              <span className="rounded-full bg-[#F2FBF7] px-2.5 py-1 text-[11px] font-bold text-[#059669] ring-1 ring-[#10B981]/25">
                5-City Scale: ON
              </span>
            )}
          </div>

          {/* Segmented Danh sách | Bản đồ Pill Toggle (#00A9C6 Active) */}
          <div
            role="group"
            aria-label={isEn ? 'View mode toggle' : 'Chế độ hiển thị Danh sách hoặc Bản đồ'}
            className="inline-flex items-center gap-1 rounded-full border border-[#E2E8F0] bg-[#F8FAFC] p-1"
          >
            <button
              type="button"
              onClick={() => setViewMode('LIST')}
              className={`inline-flex items-center gap-1.5 rounded-full px-4 py-1.5 text-xs font-bold transition ${
                viewMode === 'LIST'
                  ? 'bg-[#00A9C6] text-white shadow-sm'
                  : 'text-[#0F2336]/75 hover:text-[#0F2336]'
              }`}
            >
              <List className="h-3.5 w-3.5" />
              <span>{isEn ? `List (${filtered.length})` : `Danh sách (${filtered.length})`}</span>
            </button>
            <button
              type="button"
              onClick={() => setViewMode('MAP')}
              className={`inline-flex items-center gap-1.5 rounded-full px-4 py-1.5 text-xs font-bold transition ${
                viewMode === 'MAP'
                  ? 'bg-[#00A9C6] text-white shadow-sm'
                  : 'text-[#0F2336]/75 hover:text-[#0F2336]'
              }`}
            >
              <MapIcon className="h-3.5 w-3.5" />
              <span>{isEn ? 'Map' : 'Bản đồ'}</span>
            </button>
          </div>
        </div>

        {/* Package Selector */}
        <div className="mt-4 grid gap-3 lg:grid-cols-12">
          <div className="lg:col-span-8">
            <label className="mb-1.5 block text-xs font-bold text-[#0F2336]">
              {isEn ? 'Self-Drive Rental Packages' : 'Gói thuê ô tô tự lái'}
            </label>
            <div className="flex flex-wrap gap-2">
              {(
                [
                  {
                    id: 'DAILY',
                    label: isEn ? 'Daily (24h)' : 'Theo ngày (24h)',
                    hint: isEn ? 'All 5 cities' : 'Cốt lõi 5 TP',
                  },
                  {
                    id: 'HOURLY_4H_8H_KEYLESS',
                    label: isEn ? 'Hourly 4h–8h (Tier-2 Keyless)' : 'Theo giờ 4h–8h (Keyless)',
                    hint: isEn ? 'Tier-2 IoT & CM1 > 0' : 'Xe IoT Tier-2 & CM1 > 0',
                  },
                  {
                    id: 'PACKAGE_12H_STAFFED',
                    label: isEn ? '12h Staffed Fleet' : 'Gói 12h (Bãi xe)',
                    hint: 'CM1 > 0',
                  },
                  {
                    id: 'MONTHLY_SIMPLE',
                    label: isEn ? 'Monthly (30d)' : 'Thuê tháng (30 ngày)',
                    hint: isEn ? 'Standard & B2B' : 'Cá nhân & B2B',
                  },
                ] as const
              ).map((pkg) => (
                <button
                  key={pkg.id}
                  type="button"
                  onClick={() => setPackageFilter(pkg.id)}
                  className={`rounded-xl border px-3.5 py-2 text-left transition ${
                    packageFilter === pkg.id
                      ? 'border-[#00A9C6] bg-[#E0F4F8] text-[#008BA3] shadow-sm'
                      : 'border-[#E2E8F0] bg-white text-[#0F2336] hover:border-[#00A9C6]/50 hover:bg-[#F8FAFC]'
                  }`}
                >
                  <div className="text-xs font-bold">{pkg.label}</div>
                  <div className="text-[10px] opacity-80">{pkg.hint}</div>
                </button>
              ))}
            </div>
          </div>

          <div className="lg:col-span-4">
            <label
              htmlFor="search-vehicle-keyword"
              className="mb-1.5 block text-xs font-bold text-[#0F2336]"
            >
              {isEn
                ? 'Search model or district / airport'
                : 'Tìm theo dòng xe hoặc quận / sân bay'}
            </label>
            <div className="relative">
              <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
              <input
                id="search-vehicle-keyword"
                type="text"
                value={keyword}
                onChange={(e) => setKeyword(e.target.value)}
                placeholder={
                  isEn
                    ? 'e.g. VinFast VF 8, Xpander, Da Nang, Cam Ranh, PQC...'
                    : 'Chẳng hạn: VinFast VF 8, Xpander, Đà Nẵng, Cam Ranh, Phú Quốc...'
                }
                className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] py-2.5 pl-9 pr-3.5 text-sm text-[#0F2336] placeholder:text-slate-400 focus:border-[#00A9C6] focus:bg-white focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
              />
            </div>
          </div>
        </div>

        {/* Advanced Filter Grid */}
        <div className="mt-4 grid gap-3 border-t border-[#E2E8F0] pt-4 sm:grid-cols-2 lg:grid-cols-5">
          <div>
            <label className="mb-1 block text-xs font-bold text-[#0F2336]">
              {isEn ? 'Segment' : 'Phân khúc'}
            </label>
            <select
              value={segmentFilter}
              onChange={(e) =>
                setSegmentFilter(e.target.value as 'ALL' | 'STANDARD' | 'LUXURY')
              }
              className="w-full rounded-xl border border-[#E2E8F0] bg-white px-3 py-2 text-xs font-semibold text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
            >
              <option value="ALL">{isEn ? 'All segments' : 'Tất cả phân khúc'}</option>
              <option value="STANDARD">{isEn ? 'Standard' : 'Phổ thông (Standard)'}</option>
              <option value="LUXURY">{isEn ? 'Luxury' : 'Cao cấp (Luxury)'}</option>
            </select>
          </div>

          <div>
            <label className="mb-1 block text-xs font-bold text-[#0F2336]">
              {isEn ? 'Seats' : 'Số chỗ ngồi'}
            </label>
            <select
              value={seatsFilter}
              onChange={(e) => setSeatsFilter(e.target.value as 'ALL' | '5' | '7')}
              className="w-full rounded-xl border border-[#E2E8F0] bg-white px-3 py-2 text-xs font-semibold text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
            >
              <option value="ALL">{isEn ? '5 & 7 seats' : '5 chỗ & 7 chỗ'}</option>
              <option value="5">{isEn ? '5 seats (Sedan/CUV)' : '5 chỗ (Sedan / CUV)'}</option>
              <option value="7">
                {isEn ? '7+ seats (MPV/SUV)' : '7 chỗ trở lên (MPV / SUV)'}
              </option>
            </select>
          </div>

          <div>
            <label className="mb-1 block text-xs font-bold text-[#0F2336]">
              {isEn ? 'Transmission (BR-01)' : 'Hộp số (BR-01)'}
            </label>
            <select
              value={transmissionFilter}
              onChange={(e) => setTransmissionFilter(e.target.value as 'ALL' | 'AT' | 'MT')}
              className="w-full rounded-xl border border-[#E2E8F0] bg-white px-3 py-2 text-xs font-semibold text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
            >
              <option value="ALL">{isEn ? 'AT & MT' : 'Tự động (AT) & Số sàn (MT)'}</option>
              <option value="AT">{isEn ? 'Automatic (AT)' : 'Số tự động (AT)'}</option>
              <option value="MT">{isEn ? 'Manual (MT — BR-01 checked)' : 'Số sàn (MT)'}</option>
            </select>
          </div>

          {/* Interactive Filter Chips (#E0F4F8 Active State) */}
          <div className="flex flex-col justify-end gap-2 sm:col-span-2">
            <div className="flex flex-wrap items-center gap-2">
              <label
                className={`inline-flex cursor-pointer items-center gap-1.5 rounded-full border px-3 py-1.5 text-xs font-bold transition ${
                  evOnly
                    ? 'border-[#00A9C6] bg-[#E0F4F8] text-[#008BA3]'
                    : 'border-[#E2E8F0] bg-[#F8FAFC] text-[#0F2336] hover:border-[#00A9C6]/50'
                }`}
              >
                <input
                  type="checkbox"
                  checked={evOnly}
                  onChange={(e) => setEvOnly(e.target.checked)}
                  className="sr-only"
                />
                <BatteryCharging className="h-3.5 w-3.5 text-[#10B981]" />
                <span>{isEn ? 'EV Only' : 'Chỉ xe điện (EV)'}</span>
              </label>

              <label
                className={`inline-flex cursor-pointer items-center gap-1.5 rounded-full border px-3 py-1.5 text-xs font-bold transition ${
                  instantBookOnly
                    ? 'border-[#00A9C6] bg-[#E0F4F8] text-[#008BA3]'
                    : 'border-[#E2E8F0] bg-[#F8FAFC] text-[#0F2336] hover:border-[#00A9C6]/50'
                }`}
              >
                <input
                  type="checkbox"
                  checked={instantBookOnly}
                  onChange={(e) => setInstantBookOnly(e.target.checked)}
                  className="sr-only"
                />
                <Zap className="h-3.5 w-3.5 text-[#00A9C6]" />
                <span>Instant Book</span>
              </label>

              <label
                className={`inline-flex cursor-pointer items-center gap-1.5 rounded-full border px-3 py-1.5 text-xs font-bold transition ${
                  b2bVatReadyOnly
                    ? 'border-[#00A9C6] bg-[#E0F4F8] text-[#008BA3]'
                    : 'border-[#E2E8F0] bg-[#F8FAFC] text-[#0F2336] hover:border-[#00A9C6]/50'
                }`}
              >
                <input
                  type="checkbox"
                  checked={b2bVatReadyOnly}
                  onChange={(e) => setB2bVatReadyOnly(e.target.checked)}
                  className="sr-only"
                />
                <Building2 className="h-3.5 w-3.5 text-[#059669]" />
                <span>{isEn ? 'B2B VAT-Ready' : 'Xuất hóa đơn VAT'}</span>
              </label>

              <label
                className={`inline-flex cursor-pointer items-center gap-1.5 rounded-full border px-3 py-1.5 text-xs font-bold transition ${
                  zeroDepositOnly
                    ? 'border-[#00A9C6] bg-[#E0F4F8] text-[#008BA3]'
                    : 'border-[#E2E8F0] bg-[#F8FAFC] text-[#0F2336] hover:border-[#00A9C6]/50'
                }`}
              >
                <input
                  type="checkbox"
                  checked={zeroDepositOnly}
                  onChange={(e) => setZeroDepositOnly(e.target.checked)}
                  className="sr-only"
                />
                <Sparkles className="h-3.5 w-3.5 text-amber-600" />
                <span>{isEn ? 'Tier-S Zero Deposit' : 'Miễn cọc Hạng S'}</span>
              </label>

              <button
                type="button"
                onClick={resetFilters}
                className="inline-flex items-center gap-1 rounded-full px-2.5 py-1.5 text-xs font-bold text-slate-500 transition hover:bg-[#F8FAFC] hover:text-[#0F2336]"
              >
                <RotateCcw className="h-3 w-3" />
                <span>{isEn ? 'Reset' : 'Đặt lại'}</span>
              </button>
            </div>
          </div>
        </div>

        {/* Dedicated EV Filters */}
        {evOnly && (
          <div className="mt-4 rounded-xl border border-[#10B981]/35 bg-[#F2FBF7] p-4">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <p className="text-xs font-bold text-[#0F2336]">
                {isEn
                  ? 'EV Filters (BR-13 — ΔSoC ±3% reconciliation via WORM / OEM telemetry)'
                  : 'Bộ lọc chuyên biệt Xe điện EV (BR-13 — Đối soát ΔSoC ±3% qua ảnh WORM / OEM)'}
              </p>
              <Link
                href="/thue-xe-dien"
                className="text-xs font-bold text-[#008BA3] underline"
              >
                {isEn ? 'Open Dedicated EV Hub →' : 'Xem trang chuyên biệt Thuê xe điện →'}
              </Link>
            </div>
            <div className="mt-3 grid gap-3 sm:grid-cols-3">
              <div>
                <label className="mb-1 block text-xs font-semibold text-[#0F2336]">
                  {isEn ? 'Min Range (km)' : 'Tầm hoạt động tối thiểu'}
                </label>
                <select
                  value={minRangeKm}
                  onChange={(e) => setMinRangeKm(Number(e.target.value))}
                  className="w-full rounded-xl border border-[#10B981]/35 bg-white px-3 py-1.5 text-xs font-semibold text-[#0F2336]"
                >
                  <option value={0}>{isEn ? 'Any range' : 'Mọi tầm hoạt động'}</option>
                  <option value={300}>300+ km</option>
                  <option value={400}>400+ km</option>
                </select>
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold text-[#0F2336]">
                  {isEn ? 'Charging Port' : 'Chuẩn cổng sạc AC/DC'}
                </label>
                <select
                  value={chargingPortFilter}
                  onChange={(e) =>
                    setChargingPortFilter(
                      e.target.value as 'ALL' | 'CCS2_DC_AC' | 'TYPE2_AC',
                    )
                  }
                  className="w-full rounded-xl border border-[#10B981]/35 bg-white px-3 py-1.5 text-xs font-semibold text-[#0F2336]"
                >
                  <option value="ALL">{isEn ? 'All ports' : 'Tất cả chuẩn cổng sạc'}</option>
                  <option value="CCS2_DC_AC">CCS2 (DC + AC)</option>
                  <option value="TYPE2_AC">Type 2 (AC)</option>
                </select>
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold text-[#0F2336]">
                  {isEn ? 'Min Battery (kWh)' : 'Dung lượng pin tối thiểu (kWh)'}
                </label>
                <select
                  value={minBatteryKwh}
                  onChange={(e) => setMinBatteryKwh(Number(e.target.value))}
                  className="w-full rounded-xl border border-[#10B981]/35 bg-white px-3 py-1.5 text-xs font-semibold text-[#0F2336]"
                >
                  <option value={0}>{isEn ? 'Any battery' : 'Mọi dung lượng pin'}</option>
                  <option value={40}>40+ kWh</option>
                  <option value={80}>80+ kWh (VF 8)</option>
                </select>
              </div>
            </div>
          </div>
        )}
      </section>

      {/* Standardized Legal Slogan Banner */}
      <div className="flex items-center gap-2 rounded-xl border border-[#10B981]/30 bg-[#F2FBF7] px-4 py-3 text-xs font-semibold text-[#0F2336]">
        <ShieldCheck className="h-4 w-4 shrink-0 text-[#059669]" />
        <span>{isEn ? LEGAL_SLOGAN_EN : LEGAL_SLOGAN}</span>
      </div>

      {/* Results Area: List vs Stylized P2P Blur-Circle Map */}
      {filtered.length === 0 ? (
        <div className="rounded-2xl border border-dashed border-[#CBD5E1] bg-white p-10 text-center">
          <p className="text-base font-extrabold text-[#0F2336]">
            {isEn
              ? 'No matching vehicles for current filter combination'
              : 'Chưa có xe phù hợp với tổ hợp bộ lọc hiện tại'}
          </p>
          <p className="mt-1 text-sm text-slate-600">
            {isEn
              ? 'Note: Hourly 4h–8h requires Tier-2 Keyless IoT & CM1 > 0, and 12h package requires Staffed Fleet. Try Daily (24h) or reset filters.'
              : 'Lưu ý: Gói 4h–8h chỉ áp dụng cho xe IoT Tier-2 Keyless đạt CM1 > 0 và gói 12h chỉ áp dụng đội xe có nhân sự. Hãy thử chuyển sang Theo ngày (24h).'}
          </p>
          <button
            type="button"
            onClick={resetFilters}
            className="drivo-cta-gradient mt-4 rounded-full px-5 py-2.5 text-xs font-bold text-white shadow-sm"
          >
            {isEn ? 'Show all vehicles' : 'Xem toàn bộ danh sách xe'}
          </button>
        </div>
      ) : viewMode === 'LIST' ? (
        <div className="grid gap-5 md:grid-cols-2 lg:grid-cols-3">
          {filtered.map((vehicle) => (
            <div key={vehicle.vehicleId} className="flex flex-col gap-2">
              <SeoVehicleCardItem vehicle={vehicle} />
              {packageFilter !== 'DAILY' && (
                <div className="rounded-xl border border-[#00A9C6]/30 bg-[#E0F4F8] px-3.5 py-2 text-xs text-[#0F2336]">
                  {packageFilter === 'HOURLY_4H_8H_KEYLESS' && vehicle.hourly4hAllInVnd ? (
                    <span>
                      <strong className="text-[#008BA3]">
                        {isEn ? 'Hourly 4h (Tier-2 Keyless):' : 'Gói 4 giờ (Keyless Tier-2):'}
                      </strong>{' '}
                      {formatVnd(vehicle.hourly4hAllInVnd)} / 4h All-in
                    </span>
                  ) : packageFilter === 'PACKAGE_12H_STAFFED' && vehicle.package12hAllInVnd ? (
                    <span>
                      <strong className="text-[#008BA3]">
                        {isEn
                          ? '12h Staffed Fleet (CM1 > 0):'
                          : 'Gói 12h Staffed Fleet (CM1 > 0):'}
                      </strong>{' '}
                      {formatVnd(vehicle.package12hAllInVnd)} / 12h All-in
                    </span>
                  ) : (
                    <span>
                      <strong className="text-[#008BA3]">
                        {isEn ? 'Monthly Package:' : 'Gói Thuê tháng:'}
                      </strong>{' '}
                      {formatVnd(vehicle.monthlyAllInVnd)} / 30 {isEn ? 'days' : 'ngày'}
                    </span>
                  )}
                </div>
              )}
            </div>
          ))}
        </div>
      ) : (
        <section className="grid gap-5 lg:grid-cols-3">
          {/* Interactive Stylized P2P Blur-Circle Spatial Map Canvas */}
          <div className="rounded-2xl border border-[#E2E8F0] bg-white p-4 shadow-sm lg:col-span-2">
            <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
              <div>
                <h2 className="text-sm font-extrabold text-[#0F2336]">
                  {isEn ? 'P2P Blurred Map Area:' : 'Bản đồ làm mờ P2P khu vực'}{' '}
                  {isEn ? CITY_BOUNDS[mapCity].labelEn : CITY_BOUNDS[mapCity].labelVi} (
                  {mapVehicles.length})
                </h2>
                <p className="text-xs text-slate-500">
                  {isEn
                    ? 'Dashed teal circles indicate 750m P2P privacy blur zones protecting private owners before TGTT booking confirmation.'
                    : 'Vòng tròn nét đứt màu Electric Teal thể hiện vùng làm mờ vị trí P2P (750m) bảo vệ địa chỉ chủ xe cá nhân trước khi hoàn tất đặt cọc qua TGTT.'}
                </p>
              </div>
              <div className="flex flex-wrap gap-1.5">
                {(['SGN', 'HAN', 'DAD', 'CXR', 'PQC'] as const).map((code) => (
                  <button
                    key={code}
                    type="button"
                    onClick={() => setCityFilter(code)}
                    className={`rounded-full border px-2.5 py-1 text-[11px] font-bold transition ${
                      mapCity === code
                        ? 'border-[#00A9C6] bg-[#00A9C6] text-white'
                        : 'border-[#E2E8F0] bg-[#F8FAFC] text-[#0F2336] hover:border-[#00A9C6]'
                    }`}
                  >
                    {code}
                  </button>
                ))}
              </div>
            </div>

            <div className="relative h-[440px] overflow-hidden rounded-2xl border border-[#00A9C6]/30 bg-gradient-to-br from-[#E4F5F8] via-[#F4FAFC] to-[#F2FBF7]">
              {/* Stylized Vector Urban Road & River Backdrop */}
              <svg
                viewBox="0 0 800 440"
                preserveAspectRatio="none"
                aria-hidden="true"
                className="pointer-events-none absolute inset-0 h-full w-full"
              >
                {/* Soft park & water blocks */}
                <path
                  d="M 520 0 C 560 95, 480 185, 590 275 C 660 330, 740 375, 800 410 L 800 0 Z"
                  fill="#00A9C6"
                  opacity="0.08"
                />
                <ellipse cx="145" cy="340" rx="115" ry="62" fill="#10B981" opacity="0.09" />
                <ellipse cx="640" cy="110" rx="85" ry="48" fill="#10B981" opacity="0.08" />

                {/* Arterial boulevards */}
                <path
                  d="M -20 110 Q 220 140 440 95 T 820 130"
                  stroke="#FFFFFF"
                  strokeWidth="12"
                  fill="none"
                  opacity="0.85"
                />
                <path
                  d="M -20 270 Q 260 225 510 295 T 820 250"
                  stroke="#FFFFFF"
                  strokeWidth="10"
                  fill="none"
                  opacity="0.8"
                />
                <path
                  d="M 190 -10 Q 230 210 175 450"
                  stroke="#FFFFFF"
                  strokeWidth="9"
                  fill="none"
                  opacity="0.75"
                />
                <path
                  d="M 480 -10 Q 430 200 505 450"
                  stroke="#FFFFFF"
                  strokeWidth="10"
                  fill="none"
                  opacity="0.8"
                />

                {/* Fine city grid */}
                <path
                  d="M 0 60 H 800 M 0 180 H 800 M 0 340 H 800 M 90 0 V 440 M 320 0 V 440 M 640 0 V 440"
                  stroke="#94A3B8"
                  strokeOpacity="0.16"
                  strokeWidth="1"
                />
              </svg>

              <div className="pointer-events-none absolute bottom-3 left-3 inline-flex items-center gap-1.5 rounded-full bg-white/95 px-3 py-1.5 text-[11px] font-bold text-[#0F2336] shadow-sm ring-1 ring-[#E2E8F0]">
                <span className="h-2.5 w-2.5 rounded-full border-2 border-dashed border-[#00A9C6] bg-[#00A9C6]/25" />
                <span>
                  PostGIS Adaptive Radius • P2P Blur 750m •{' '}
                  {isEn ? CITY_BOUNDS[mapCity].labelEn : CITY_BOUNDS[mapCity].labelVi}
                </span>
              </div>

              {mapVehicles.map((v) => {
                const pos = projectToMapPercent(v.displayLat, v.displayLng, mapCity);
                const selected = activeMapVehicle?.vehicleId === v.vehicleId;
                return (
                  <div
                    key={v.vehicleId}
                    style={{ left: `${pos.x}%`, top: `${pos.y}%` }}
                    className="absolute -translate-x-1/2 -translate-y-1/2"
                  >
                    {v.isP2pBlurred && (
                      <div
                        className={`pointer-events-none absolute left-1/2 top-1/2 h-24 w-24 -translate-x-1/2 -translate-y-1/2 rounded-full border-2 border-dashed transition ${
                          selected
                            ? 'border-[#00A9C6] bg-[#00A9C6]/20 shadow-inner'
                            : 'border-[#00A9C6]/45 bg-[#00A9C6]/10'
                        }`}
                      />
                    )}
                    <button
                      type="button"
                      onClick={() => setSelectedMapVehicleId(v.vehicleId)}
                      className={`relative z-10 whitespace-nowrap rounded-full px-3.5 py-1.5 font-mono text-xs font-extrabold shadow-md transition ${
                        selected
                          ? 'scale-105 bg-[#00A9C6] text-white ring-4 ring-[#00A9C6]/30'
                          : 'border border-[#E2E8F0] bg-white text-[#0F2336] hover:border-[#00A9C6] hover:text-[#008BA3]'
                      }`}
                    >
                      {formatVnd(v.dailyAllInVnd)}
                      {v.fuelType === 'EV' ? ' ⚡' : ''}
                    </button>
                  </div>
                );
              })}
            </div>
          </div>

          {/* Selected Map Pin Drawer */}
          <div className="flex flex-col justify-between overflow-hidden rounded-2xl border border-[#E2E8F0] bg-white shadow-sm">
            {activeMapVehicle ? (
              <div className="flex h-full flex-col justify-between">
                <div>
                  <div className="relative border-b border-[#E2E8F0] bg-[#E4F5F8]">
                    <DrivoVehicleHeroSvg
                      modelKey={activeMapVehicle.modelSlug || activeMapVehicle.title}
                      fuelType={activeMapVehicle.fuelType}
                      uid={`map-${activeMapVehicle.vehicleId}`}
                      className="h-40 w-full"
                    />
                    <div className="pointer-events-none absolute left-3 top-3 flex flex-wrap items-center gap-1.5">
                      <span className="rounded-full bg-[#0F2336]/90 px-2.5 py-0.5 text-[10px] font-bold text-white">
                        {activeMapVehicle.cityCode}
                      </span>
                      {activeMapVehicle.fuelType === 'EV' && (
                        <span className="rounded-full bg-[#DCFCE7] px-2.5 py-0.5 text-[10px] font-bold text-[#047857]">
                          EV
                        </span>
                      )}
                      {activeMapVehicle.hasActiveGps && activeMapVehicle.zeroDepositOptIn && (
                        <span className="rounded-full bg-[#FEF3C7] px-2.5 py-0.5 text-[10px] font-bold text-[#92400E]">
                          Zero Cọc
                        </span>
                      )}
                    </div>
                  </div>

                  <div className="space-y-3 p-5">
                    <div className="flex flex-wrap items-center gap-1.5">
                      {activeMapVehicle.hasTier2Keyless && (
                        <span className="rounded-full bg-[#E0F4F8] px-2.5 py-0.5 text-[11px] font-bold text-[#008BA3]">
                          Tier-2 Keyless
                        </span>
                      )}
                      {activeMapVehicle.instantBookEnabled && (
                        <span className="rounded-full bg-[#F2FBF7] px-2.5 py-0.5 text-[11px] font-bold text-[#059669]">
                          Instant Book
                        </span>
                      )}
                    </div>

                    <div>
                      <h3 className="text-lg font-extrabold text-[#0F2336]">
                        {activeMapVehicle.title}
                      </h3>
                      <p className="mt-0.5 text-xs text-slate-600">
                        {activeMapVehicle.districtLabel} • {activeMapVehicle.seats}{' '}
                        {isEn ? 'seats' : 'chỗ'} • {activeMapVehicle.transmission}
                      </p>
                    </div>

                    <div className="rounded-xl border border-[#00A9C6]/25 bg-[#E4F5F8]/60 p-3.5">
                      <div className="text-[11px] font-bold uppercase tracking-wide text-[#008BA3]">
                        {isEn ? '2-Layer All-in / Day' : 'Giá All-in 2 lớp / ngày'}
                      </div>
                      <div className="mt-0.5 font-mono text-2xl font-extrabold text-[#008BA3]">
                        {formatVnd(activeMapVehicle.dailyAllInVnd)}
                      </div>
                    </div>
                  </div>
                </div>

                <div className="border-t border-[#E2E8F0] bg-[#F8FAFC] p-5 pt-4">
                  <Link
                    href={`/xe/${activeMapVehicle.vehicleId}`}
                    className="drivo-cta-gradient block w-full rounded-full px-4 py-3 text-center text-sm font-bold text-white shadow-sm"
                  >
                    {isEn
                      ? 'View Details & Book on Web →'
                      : 'Xem chi tiết & Đặt trực tiếp trên Web →'}
                  </Link>
                </div>
              </div>
            ) : (
              <div className="p-6 text-sm text-slate-500">
                {isEn
                  ? 'Select a pin on the map to inspect.'
                  : 'Chọn một điểm ghim trên bản đồ để xem chi tiết.'}
              </div>
            )}
          </div>
        </section>
      )}
    </div>
  );
}
