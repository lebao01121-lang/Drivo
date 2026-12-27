'use client';

import Link from 'next/link';
import {
  ArrowRight,
  Compass,
  Flag,
  Globe,
  LifeBuoy,
  MapPin,
  Search,
  ShieldCheck,
  Sparkles,
} from 'lucide-react';
import { useLocale } from '@/components/i18n/LocaleProvider';
import { SeoVehicleCardItem } from '@/components/seo/SeoVehicleCardItem';
import { formatVnd } from '@/lib/format';
import {
  INSURANCE_DEDUCTIBLE_COPY,
  INSURANCE_DEDUCTIBLE_COPY_EN,
  INTERNATIONAL_IDP_RULE_EN,
  INTERNATIONAL_IDP_RULE_VI,
  LEGAL_SLOGAN,
  LEGAL_SLOGAN_EN,
} from '@/lib/legal';
import type { CityHubMeta } from '@/lib/seo-catalog';
import type { SeoDistrict, SeoVehicleCard } from '@/lib/types';

interface CityHubViewProps {
  city: CityHubMeta;
  hotspots: SeoDistrict[];
  vehicles: SeoVehicleCard[];
  otherCities: CityHubMeta[];
}

export function CityHubView({ city, hotspots, vehicles, otherCities }: CityHubViewProps) {
  const { locale } = useLocale();
  const isEn = locale === 'en';
  const cityTitle = isEn ? city.nameEn : city.nameVi;

  return (
    <main className="mx-auto max-w-6xl px-4 py-10 sm:px-6 lg:px-8">
      <nav aria-label="Breadcrumb" className="text-xs text-slate-500">
        <Link href="/" className="hover:text-[#008BA3]">
          {isEn ? 'Drivo Home' : 'Trang chủ Drivo'}
        </Link>
        <span className="mx-2">/</span>
        <span className="font-semibold text-[#0F2336]">
          {cityTitle} ({city.code})
        </span>
      </nav>

      {/* Ice-Wash Hero Hub Section */}
      <section className="drivo-hero-ice mt-4 rounded-2xl border border-[#E2E8F0] p-6 shadow-sm sm:p-8">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <span className="inline-flex items-center gap-1.5 rounded-full border border-[#00A9C6]/30 bg-white px-3.5 py-1 text-xs font-bold text-[#008BA3] shadow-sm">
            <Flag className="h-3.5 w-3.5 text-[#00A9C6]" />
            <span>
              {isEn
                ? `5-City National Network · Hub ${city.code} (${city.vehicleCount} inspected cars)`
                : `Mạng lưới 5 Thành phố V2.0 · Trung tâm ${city.code} (${city.vehicleCount} xe đã kiểm định)`}
            </span>
          </span>
          <div className="flex flex-wrap items-center gap-2">
            <Link
              href={`/tim-xe?city=${city.code}`}
              className="drivo-cta-gradient inline-flex items-center gap-1.5 rounded-full px-5 py-2 text-xs font-bold text-white shadow-sm"
            >
              <Search className="h-3.5 w-3.5" />
              <span>
                {isEn ? `Search Self-Drive in ${city.nameEn}` : `Tìm xe tự lái tại ${city.nameVi}`}
              </span>
              <ArrowRight className="h-3.5 w-3.5" />
            </Link>
            <Link
              href="/co-tai-xe"
              className="inline-flex items-center gap-1.5 rounded-full border border-amber-400 bg-[#FEF3C7] px-4 py-2 text-xs font-bold text-[#92400E] transition hover:bg-amber-200"
            >
              <span>{isEn ? 'Yellow-Plate Chauffeur' : 'Xe có tài xế biển vàng'}</span>
            </Link>
          </div>
        </div>

        <h1 className="mt-4 text-2xl font-extrabold tracking-tight text-[#0F2336] sm:text-4xl">
          {isEn
            ? `Self-Drive & Chauffeur Car Rental in ${city.nameEn} (${city.code})`
            : `Thuê xe ô tô tự lái & Có tài xế biển vàng tại ${city.nameVi} (${city.code})`}
        </h1>
        <p className="mt-2 text-sm text-slate-600">{isEn ? city.taglineEn : city.taglineVi}</p>

        <div className="mt-5 rounded-xl border-l-4 border-[#10B981] bg-white p-4 shadow-sm ring-1 ring-[#E2E8F0]">
          <p className="text-sm font-semibold text-[#0F2336]">
            {isEn ? LEGAL_SLOGAN_EN : LEGAL_SLOGAN}
          </p>
          <p className="mt-1 text-xs text-slate-600">
            {isEn ? INSURANCE_DEDUCTIBLE_COPY_EN : INSURANCE_DEDUCTIBLE_COPY}
          </p>
        </div>

        {/* 24/7 Rescue Hub + International ICAO 9303 Notice */}
        <div className="mt-5 grid gap-4 md:grid-cols-2">
          <div className="rounded-xl border border-[#10B981]/30 bg-[#F2FBF7] p-4 text-xs">
            <div className="flex items-center gap-2 font-bold text-[#0F2336]">
              <LifeBuoy className="h-4 w-4 text-[#059669]" />
              <span>
                {isEn ? '24/7 Regional Rescue Partner' : 'Đối tác Cứu hộ 24/7 Khu vực'} ({city.code})
              </span>
            </div>
            <p className="mt-1 text-slate-700">
              <strong>{city.rescuePartner}</strong> · Hotline:{' '}
              <span className="font-mono font-bold text-[#059669]">{city.rescueHotline}</span>
            </p>
            <p className="mt-1 text-[11px] text-slate-500">
              {isEn
                ? 'Flatbed towing, EV mobile assistance, and Dual-GPS SOC 24/7 emergency coordination.'
                : 'Cẩu kéo sàn trượt, hỗ trợ sạc EV lưu động và phối hợp SOC 24/7 Dual-GPS.'}
            </p>
          </div>

          <div className="rounded-xl border border-[#00A9C6]/30 bg-[#E0F4F8]/60 p-4 text-xs">
            <div className="flex items-center gap-2 font-bold text-[#0F2336]">
              <Globe className="h-4 w-4 text-[#008BA3]" />
              <span>
                {isEn
                  ? 'International Travelers: ICAO 9303 e-Passport & IDP'
                  : 'Khách quốc tế: Hộ chiếu NFC ICAO 9303 & IDP 1968'}
              </span>
            </div>
            <p className="mt-1 leading-relaxed text-slate-700">
              {isEn ? INTERNATIONAL_IDP_RULE_EN : INTERNATIONAL_IDP_RULE_VI}
            </p>
          </div>
        </div>

        {/* Hotspots */}
        <div className="mt-6 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {hotspots.map((spot) => (
            <div
              key={spot.slug}
              className="rounded-2xl border border-[#E2E8F0] bg-white p-4 text-xs shadow-sm"
            >
              <div className="flex items-center justify-between gap-2">
                <span className="flex items-center gap-1 font-bold text-[#0F2336]">
                  <MapPin className="h-3.5 w-3.5 text-[#00A9C6]" />
                  <span>{spot.shortName}</span>
                </span>
                <span className="rounded-full bg-[#F2FBF7] px-2 py-0.5 font-mono font-bold text-[#059669]">
                  {spot.availableCount} {isEn ? 'cars' : 'xe'}
                </span>
              </div>
              <p className="mt-1.5 leading-relaxed text-slate-600">{spot.highlight}</p>
              <div className="mt-2 flex flex-wrap gap-1">
                {spot.pickupHotspots.slice(0, 3).map((hp) => (
                  <span
                    key={hp}
                    className="rounded-full bg-[#F8FAFC] px-2 py-0.5 text-[10px] font-medium text-slate-600 ring-1 ring-[#E2E8F0]"
                  >
                    {hp}
                  </span>
                ))}
              </div>
              <div className="mt-2.5 font-mono font-bold text-[#008BA3]">
                {isEn ? 'From ' : 'Từ '}
                {formatVnd(spot.minDailyAllInVnd)}/{isEn ? 'day' : 'ngày'}
              </div>
            </div>
          ))}
        </div>
      </section>

      {/* DRIVO ZERO CỌC Banner Strip */}
      <section className="drivo-banner-gradient mt-6 rounded-2xl p-5 text-white shadow-sm">
        <div className="flex flex-wrap items-center justify-between gap-4">
          <div className="flex items-center gap-3">
            <span className="inline-flex items-center gap-1 rounded-full bg-[#FEF3C7] px-3 py-1 text-[11px] font-extrabold text-[#92400E]">
              <Sparkles className="h-3.5 w-3.5" />
              <span>DRIVO ZERO CỌC</span>
            </span>
            <p className="text-xs font-medium text-[#E4F5F8] sm:text-sm">
              {isEn
                ? `Tier-S renters enjoy reduced or zero security deposit on eligible GPS vehicles in ${city.nameEn}.`
                : `Khách Tín nhiệm Hạng S được áp dụng ưu đãi miễn/giảm cọc tài sản trên các xe GPS đạt chuẩn tại ${city.nameVi}.`}
            </p>
          </div>
          <Link
            href={`/tim-xe?city=${city.code}`}
            className="drivo-cta-gradient inline-flex items-center gap-1.5 rounded-full px-4 py-2 text-xs font-bold text-white shadow-sm"
          >
            <span>{isEn ? 'Filter Zero-Deposit Cars' : 'Lọc xe Zero Cọc'}</span>
            <ArrowRight className="h-3.5 w-3.5" />
          </Link>
        </div>
      </section>

      {/* City Vehicles */}
      <section className="mt-8">
        <div className="flex flex-wrap items-end justify-between gap-2">
          <div>
            <h2 className="text-xl font-extrabold text-[#0F2336]">
              {isEn
                ? `Inspected Self-Drive Fleet in ${city.nameEn} (${city.code})`
                : `Xe ô tô tự lái sẵn sàng tại ${city.nameVi} (${city.code})`}
            </h2>
            <p className="mt-1 text-xs text-slate-500">
              {isEn
                ? 'Includes Tier-2 Keyless 4h–8h eligible cars, Dual-GPS fleet, and B2B VAT-ready corporate vehicles.'
                : 'Gồm xe hỗ trợ Chìa khóa số Tier-2 4h–8h, xe gắn Dual-GPS và xe đội chuẩn xuất hóa đơn GTGT B2B.'}
            </p>
          </div>
          <span className="inline-flex items-center gap-1 text-xs font-bold text-[#008BA3]">
            <ShieldCheck className="h-4 w-4 text-[#10B981]" />
            <span>
              {isEn ? 'Direct Web Checkout (/xe/[id])' : 'Đặt trực tiếp trên Web (/xe/[id])'}
            </span>
          </span>
        </div>

        <div className="mt-5 grid gap-5 md:grid-cols-2 lg:grid-cols-3">
          {vehicles.map((vehicle) => (
            <SeoVehicleCardItem key={vehicle.vehicleId} vehicle={vehicle} />
          ))}
        </div>
      </section>

      {/* Cross-links to other cities & Empty-Leg */}
      <section className="mt-10 rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-sm">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-2">
            <Compass className="h-4 w-4 text-[#00A9C6]" />
            <h3 className="text-sm font-bold text-[#0F2336]">
              {isEn
                ? 'Explore Other Drivo Cities & Intercity Transport'
                : 'Khám phá Thành phố khác & Vận tải Liên tỉnh'}
            </h3>
          </div>
          <div className="flex flex-wrap gap-3 text-xs font-bold">
            <Link href="/empty-leg" className="text-[#059669] hover:underline">
              {isEn ? 'Empty-Leg Corridors →' : 'Tuyến Empty-Leg nguyên chuyến →'}
            </Link>
            <Link href="/rfq-su-kien" className="text-[#008BA3] hover:underline">
              {isEn ? 'Event RFQ →' : 'Đấu giá Sự kiện RFQ →'}
            </Link>
          </div>
        </div>
        <div className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          {otherCities.map((c) => (
            <Link
              key={c.code}
              href={c.slug}
              className="rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-3.5 text-xs transition hover:border-[#00A9C6] hover:bg-white"
            >
              <div className="flex items-center justify-between font-bold text-[#0F2336]">
                <span>
                  {isEn ? c.nameEn : c.nameVi} ({c.code})
                </span>
                <span className="font-mono text-[#059669]">{c.vehicleCount}</span>
              </div>
              <p className="mt-1 font-mono text-[11px] font-semibold text-[#008BA3]">
                {isEn ? 'From ' : 'Từ '}
                {formatVnd(c.startingAllInVnd)}/{isEn ? 'day' : 'ngày'}
              </p>
            </Link>
          ))}
        </div>
      </section>
    </main>
  );
}
