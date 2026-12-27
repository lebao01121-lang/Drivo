'use client';

import { useState } from 'react';
import Link from 'next/link';
import {
  ArrowRight,
  BadgeCheck,
  BatteryCharging,
  Building2,
  CalendarRange,
  Camera,
  CheckCircle2,
  ExternalLink,
  FileCheck2,
  Gavel,
  Landmark,
  Lock,
  MapPin,
  Receipt,
  Route,
  Scale,
  Search,
  ShieldCheck,
  Smartphone,
  Sparkles,
  UserCheck,
} from 'lucide-react';
import { DrivoVehicleHeroSvg } from '@/components/brand/DrivoBrandMark';
import { useLocale } from '@/components/i18n/LocaleProvider';
import { BilingualLegalPreview } from '@/components/legal/BilingualLegalPreview';
import { formatVnd } from '@/lib/format';
import {
  HANDOVER_WORM_COPY,
  HANDOVER_WORM_COPY_EN,
  INSURANCE_DEDUCTIBLE_COPY,
  INSURANCE_DEDUCTIBLE_COPY_EN,
  LEGAL_SLOGAN,
  LEGAL_SLOGAN_EN,
  TAX_ENGINE_COPY,
  TAX_ENGINE_COPY_EN,
  TGTT_CUSTODY_COPY,
  TGTT_CUSTODY_COPY_EN,
} from '@/lib/legal';
import {
  buildAppDeepLink,
  buildUniversalLink,
  FIVE_CITY_HUBS,
} from '@/lib/seo-catalog';
import type { CityCode, SeoDistrict, SeoModel } from '@/lib/types';

interface LandingClientViewProps {
  districts: SeoDistrict[];
  models: SeoModel[];
}

export function LandingClientView({ districts, models }: LandingClientViewProps) {
  const { locale, t } = useLocale();
  const isEn = locale === 'en';

  const [quickCity, setQuickCity] = useState<CityCode>('SGN');
  const [quickEvOnly, setQuickEvOnly] = useState<boolean>(false);

  const quickSearchHref = `/tim-xe?city=${quickCity}${quickEvOnly ? '&ev=1' : ''}`;

  const surchargeMatrix = isEn
    ? [
        {
          item: 'Late Return',
          rule: 'Free grace period ≤ 30 min; hourly capped fee from minute 31; > 5 hours billed as 1 full day with trip insurance extension.',
          evidence: 'Server Check-out timestamp',
        },
        {
          item: 'Excess Mileage',
          rule: 'Standard 300–500 km/day disclosed on car card; per-km overage strictly capped by platform system_configs.',
          evidence: 'Check-in & Check-out ODO WORM photos',
        },
        {
          item: 'Fuel / EV Battery (%SoC)',
          rule: 'Return fuel matching handover; EV reconciled via ΔSoC × rated kWh × dynamic electricity tariff (±3% tolerance waived).',
          evidence: 'WORM Dashboard photo / OEM %SoC',
        },
        {
          item: 'ETC Tolls & Cleaning',
          rule: 'VETC/ePass billed 1:1 from e-statement; cleaning/odor fee requires comparative WORM cabin photo within published cap.',
          evidence: 'ETC Statement / Cabin WORM photos',
        },
      ]
    : [
        {
          item: 'Trả xe trễ giờ',
          rule: 'Miễn phí ≤ 30 phút ân hạn; từ phút 31 tính theo giờ trong khung trần; trễ > 5 giờ tính tròn 1 ngày thuê (kèm gia hạn bảo hiểm chuyến).',
          evidence: 'Dấu thời gian máy chủ lúc Check-out',
        },
        {
          item: 'Vượt định mức km',
          rule: 'Định mức 300–500 km/ngày công bố sẵn trên thẻ xe; đơn giá vượt km không vượt trần cấu hình của sàn.',
          evidence: 'Ảnh đồng hồ ODO Check-in & Check-out',
        },
        {
          item: 'Nhiên liệu / Pin xe điện (EV)',
          rule: 'Xăng/dầu trả tương đương mức nhận; xe điện EV quy đổi ΔSoC × dung lượng pin chuẩn × đơn giá điện cấu hình (dung sai ±3% miễn thu).',
          evidence: 'Ảnh màn hình táp-lô WORM / OEM %SoC',
        },
        {
          item: 'Cầu đường ETC & Vệ sinh',
          rule: 'Phí VETC/ePass theo sao kê thực tế; phí vệ sinh/khử mùi chỉ thu khi có ảnh đối chiếu và nằm trong trần đã công bố.',
          evidence: 'Sao kê ETC / Ảnh khoang nội thất',
        },
      ];

  return (
    <>
      {/* 5-City Selector & App Deep Link Strip (Deep Navy Authority Bar) */}
      <div className="border-b border-[#0F2336] bg-[#0F2336] text-white">
        <div className="mx-auto flex max-w-6xl flex-wrap items-center justify-between gap-3 px-4 py-2.5 text-xs sm:px-6 lg:px-8">
          <div className="flex flex-wrap items-center gap-1.5">
            <span className="font-semibold text-slate-300">{t.cityStrip.chooseCity}</span>
            {FIVE_CITY_HUBS.map((city) => (
              <Link
                key={city.code}
                href={city.slug}
                className={`rounded-full px-3 py-1 font-semibold transition ${
                  city.code === 'SGN'
                    ? 'bg-[#00A9C6] text-white shadow-sm'
                    : 'border border-white/20 bg-white/5 text-slate-100 hover:border-[#00A9C6] hover:bg-[#00A9C6]/20'
                }`}
              >
                {isEn ? city.nameEn : city.nameVi} ({city.code})
              </Link>
            ))}
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <a
              href={buildAppDeepLink('r/explore')}
              className="inline-flex items-center gap-1 rounded-full bg-white/10 px-3 py-1 font-semibold text-white transition hover:bg-[#00A9C6]"
            >
              <Smartphone className="h-3.5 w-3.5" />
              <span>{t.cityStrip.openApp}</span>
            </a>
            <a
              href={buildUniversalLink('/r/explore')}
              className="inline-flex items-center gap-1 rounded-full border border-white/20 px-2.5 py-1 font-medium text-slate-200 transition hover:bg-white/10"
            >
              <ExternalLink className="h-3 w-3" />
              <span>{t.cityStrip.universalLink}</span>
            </a>
          </div>
        </div>
      </div>

      <main>
        {/* Ice-Wash Hero Section (#E4F5F8 -> #FFFFFF) */}
        <section className="drivo-hero-ice relative overflow-hidden border-b border-[#E2E8F0]">
          <div className="mx-auto grid max-w-6xl gap-10 px-4 py-12 sm:px-6 lg:grid-cols-12 lg:items-center lg:py-16 lg:px-8">
            <div className="lg:col-span-7">
              <div className="inline-flex items-center gap-2 rounded-full border border-[#00A9C6]/30 bg-white px-3.5 py-1.5 text-xs font-bold text-[#008BA3] shadow-sm">
                <MapPin className="h-3.5 w-3.5 text-[#00A9C6]" />
                <span>{t.hero.badge}</span>
              </div>

              <h1 className="mt-5 text-3xl font-extrabold tracking-tight text-[#0F2336] sm:text-5xl sm:leading-[1.15]">
                {t.hero.title}
              </h1>

              {/* Standardized Legal Slogan — Exact Mandatory Copy */}
              <div
                role="note"
                aria-label={t.hero.legalLabel}
                className="mt-5 rounded-2xl border-l-4 border-[#10B981] bg-white p-4 shadow-sm ring-1 ring-[#E2E8F0]"
              >
                <p className="text-xs font-bold uppercase tracking-wider text-[#059669]">
                  {t.hero.legalLabel}
                </p>
                <p className="mt-1.5 text-base font-semibold leading-relaxed text-[#0F2336] sm:text-lg">
                  {isEn ? LEGAL_SLOGAN_EN : LEGAL_SLOGAN}
                </p>
              </div>

              <p className="mt-4 text-sm leading-relaxed text-slate-600 sm:text-base">
                {t.hero.description}
              </p>

              {/* Floating White Rounded-2xl Quick Search Card */}
              <div className="mt-6 rounded-2xl border border-[#E2E8F0] bg-white p-4 shadow-lg shadow-[#0F2336]/5">
                <div className="grid gap-3 sm:grid-cols-12 sm:items-end">
                  <div className="sm:col-span-5">
                    <label
                      htmlFor="hero-quick-city"
                      className="mb-1 block text-[11px] font-bold uppercase tracking-wide text-slate-500"
                    >
                      {isEn ? 'Pickup City (5 Hubs)' : 'Thành phố nhận xe (5 Hub)'}
                    </label>
                    <select
                      id="hero-quick-city"
                      value={quickCity}
                      onChange={(e) => setQuickCity(e.target.value as CityCode)}
                      className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-3 py-2.5 text-xs font-bold text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
                    >
                      {FIVE_CITY_HUBS.map((city) => (
                        <option key={city.code} value={city.code}>
                          {isEn ? city.nameEn : city.nameVi} ({city.code})
                        </option>
                      ))}
                    </select>
                  </div>

                  <div className="sm:col-span-3">
                    <span className="mb-1 block text-[11px] font-bold uppercase tracking-wide text-slate-500">
                      {isEn ? 'Vehicle Filter' : 'Loại xe'}
                    </span>
                    <button
                      type="button"
                      onClick={() => setQuickEvOnly((prev) => !prev)}
                      className={`inline-flex w-full items-center justify-center gap-1.5 rounded-xl border px-3 py-2.5 text-xs font-bold transition ${
                        quickEvOnly
                          ? 'border-[#10B981] bg-[#F2FBF7] text-[#059669]'
                          : 'border-[#E2E8F0] bg-[#F8FAFC] text-[#0F2336] hover:border-[#00A9C6]'
                      }`}
                    >
                      <BatteryCharging className="h-3.5 w-3.5" />
                      <span>{quickEvOnly ? (isEn ? 'EV Only' : 'Chỉ xe EV') : isEn ? 'All Cars' : 'Tất cả xe'}</span>
                    </button>
                  </div>

                  <div className="sm:col-span-4">
                    <Link
                      href={quickSearchHref}
                      className="drivo-cta-gradient inline-flex w-full items-center justify-center gap-1.5 rounded-full px-5 py-2.5 text-xs font-bold text-white shadow-md"
                    >
                      <Search className="h-3.5 w-3.5" />
                      <span>{t.hero.ctaSearch}</span>
                      <ArrowRight className="h-3.5 w-3.5" />
                    </Link>
                  </div>
                </div>

                {/* Secondary Quick Service Pills */}
                <div className="mt-3 flex flex-wrap items-center gap-2 border-t border-[#E2E8F0] pt-3">
                  <Link
                    href="/co-tai-xe"
                    className="inline-flex items-center gap-1.5 rounded-full border border-amber-400 bg-[#FEF3C7] px-3.5 py-1.5 text-xs font-bold text-[#92400E] transition hover:bg-amber-200"
                  >
                    <UserCheck className="h-3.5 w-3.5" />
                    <span>{t.hero.ctaChauffeur}</span>
                  </Link>
                  <Link
                    href="/b2b"
                    className="inline-flex items-center gap-1.5 rounded-full border border-[#10B981]/30 bg-[#F2FBF7] px-3.5 py-1.5 text-xs font-bold text-[#059669] transition hover:bg-[#059669] hover:text-white"
                  >
                    <Building2 className="h-3.5 w-3.5" />
                    <span>{t.hero.ctaB2b}</span>
                  </Link>
                  <Link
                    href="/thue-xe-dien"
                    className="inline-flex items-center gap-1.5 rounded-full border border-[#00A9C6]/30 bg-[#E0F4F8] px-3.5 py-1.5 text-xs font-bold text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white"
                  >
                    <BatteryCharging className="h-3.5 w-3.5" />
                    <span>{t.hero.ctaEv}</span>
                  </Link>
                </div>
              </div>

              <dl className="mt-7 grid grid-cols-2 gap-4 border-t border-[#E2E8F0] pt-5 sm:grid-cols-4">
                <div>
                  <dt className="text-xs font-medium text-slate-500">{t.hero.statCitiesLabel}</dt>
                  <dd className="mt-1 text-base font-extrabold text-[#0F2336]">
                    {t.hero.statCitiesVal}
                  </dd>
                </div>
                <div>
                  <dt className="text-xs font-medium text-slate-500">{t.hero.statPaymentLabel}</dt>
                  <dd className="mt-1 text-base font-extrabold text-[#0F2336]">
                    {t.hero.statPaymentVal}
                  </dd>
                </div>
                <div>
                  <dt className="text-xs font-medium text-slate-500">{t.hero.statHandoverLabel}</dt>
                  <dd className="mt-1 text-base font-extrabold text-[#0F2336]">
                    {t.hero.statHandoverVal}
                  </dd>
                </div>
                <div>
                  <dt className="text-xs font-medium text-slate-500">
                    {t.hero.statTransportLabel}
                  </dt>
                  <dd className="mt-1 text-base font-extrabold text-[#0F2336]">
                    {t.hero.statTransportVal}
                  </dd>
                </div>
              </dl>
            </div>

            {/* Right Visual Card: Branded Hero Vehicle + 2-Layer All-in Pricing Example */}
            <div className="lg:col-span-5">
              <div className="overflow-hidden rounded-2xl border border-[#E2E8F0] bg-white shadow-xl shadow-[#0F2336]/10">
                <div className="relative border-b border-[#E2E8F0]">
                  <DrivoVehicleHeroSvg
                    modelKey="vf6"
                    fuelType="EV"
                    uid="hero-featured"
                    className="h-44 w-full"
                  />
                  <div className="pointer-events-none absolute left-3 top-3 flex flex-wrap gap-1.5">
                    <span className="inline-flex items-center gap-1 rounded-full bg-[#DCFCE7] px-2.5 py-0.5 text-[10px] font-bold text-[#047857] shadow-sm">
                      <BatteryCharging className="h-3 w-3" />
                      <span>{t.pricingCard.badge}</span>
                    </span>
                    <span className="inline-flex items-center gap-1 rounded-full bg-[#FEF3C7] px-2.5 py-0.5 text-[10px] font-bold text-[#92400E] shadow-sm">
                      <Sparkles className="h-3 w-3" />
                      <span>Zero Cọc Hạng S</span>
                    </span>
                  </div>
                  <span className="pointer-events-none absolute right-3 top-3 rounded-full bg-[#0F2336]/90 px-2.5 py-0.5 font-mono text-[11px] font-bold text-white">
                    {t.pricingCard.days3}
                  </span>
                </div>

                <div className="p-5">
                  <div className="flex items-start justify-between gap-2">
                    <div>
                      <h2 className="text-lg font-extrabold text-[#0F2336]">
                        Mitsubishi Xpander Cross 1.5 AT
                      </h2>
                      <p className="text-xs text-slate-500">
                        {isEn
                          ? 'District 7, HCMC · 7 seats · Auto (AT) · Tier-2 Keyless · Instant Book'
                          : 'Quận 7, TP.HCM · 7 chỗ · Số tự động (AT) · Tier-2 Keyless · Instant Book'}
                      </p>
                    </div>
                    <span className="inline-flex shrink-0 items-center gap-1 rounded-full bg-[#F2FBF7] px-2 py-0.5 text-[10px] font-bold text-[#059669] ring-1 ring-[#10B981]/25">
                      <BadgeCheck className="h-3.5 w-3.5 text-[#10B981]" />
                      <span>VNeID</span>
                    </span>
                  </div>

                  {/* Layer 1 */}
                  <div className="mt-4 rounded-xl border border-[#00A9C6]/30 bg-[#E4F5F8]/60 p-3.5">
                    <div className="flex items-baseline justify-between">
                      <span className="text-xs font-bold uppercase tracking-wide text-[#008BA3]">
                        {t.pricingCard.layer1Title}
                      </span>
                      <span className="text-xs text-slate-500">Server-side Quote</span>
                    </div>
                    <div className="mt-1.5 flex items-baseline gap-1.5">
                      <span className="font-mono text-2xl font-extrabold text-[#008BA3]">
                        1.044.000 đ
                      </span>
                      <span className="text-sm font-medium text-slate-600">
                        {t.pricingCard.perDayAllIn}
                      </span>
                    </div>
                    <p className="mt-1 text-xs text-[#0F2336]">
                      {t.pricingCard.standard3dPrefix}{' '}
                      <strong className="font-mono text-[#0F2336]">3.132.000 đ</strong>{' '}
                      {t.pricingCard.standard3dSuffix}
                    </p>
                  </div>

                  {/* Layer 2 */}
                  <div className="mt-3 space-y-2 rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-3.5 text-sm">
                    <div className="text-xs font-bold uppercase tracking-wide text-slate-500">
                      {t.pricingCard.layer2Title}
                    </div>
                    <div className="flex justify-between">
                      <span className="text-slate-600">{t.pricingCard.baseRental}</span>
                      <span className="font-mono font-semibold text-[#0F2336]">2.700.000 đ</span>
                    </div>
                    <div className="flex justify-between">
                      <span className="text-slate-600">{t.pricingCard.platformFee}</span>
                      <span className="font-mono font-semibold text-[#0F2336]">162.000 đ</span>
                    </div>
                    <div className="flex justify-between">
                      <span className="text-slate-600">{t.pricingCard.insurance}</span>
                      <span className="font-mono font-semibold text-[#0F2336]">270.000 đ</span>
                    </div>
                    <div className="flex justify-between border-t border-[#E2E8F0] pt-2 font-bold text-[#0F2336]">
                      <span>{t.pricingCard.totalTrip}</span>
                      <span className="font-mono text-[#008BA3]">3.132.000 đ</span>
                    </div>
                    <div className="flex justify-between text-xs text-slate-600">
                      <span>{t.pricingCard.guarantee}</span>
                      <span className="font-mono font-semibold text-[#0F2336]">3 – 15M VND</span>
                    </div>
                  </div>

                  <div className="mt-4 flex items-center justify-between gap-2">
                    <p className="text-[11px] leading-relaxed text-slate-500">
                      {isEn ? INSURANCE_DEDUCTIBLE_COPY_EN : INSURANCE_DEDUCTIBLE_COPY}
                    </p>
                    <Link
                      href="/xe/veh-hcm-1024"
                      className="drivo-cta-gradient shrink-0 rounded-full px-4 py-2 text-xs font-bold text-white shadow-sm"
                    >
                      {t.pricingCard.tryBook}
                    </Link>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </section>

        {/* DRIVO ZERO CỌC Authority Banner (#083A4F -> #007991) */}
        <section className="mx-auto max-w-6xl px-4 pt-10 sm:px-6 lg:px-8">
          <div className="drivo-banner-gradient overflow-hidden rounded-2xl p-6 text-white shadow-lg sm:p-8">
            <div className="flex flex-col justify-between gap-6 lg:flex-row lg:items-center">
              <div className="max-w-2xl">
                <div className="flex flex-wrap items-center gap-2">
                  <span className="inline-flex items-center gap-1.5 rounded-full bg-[#FEF3C7] px-3 py-1 text-xs font-extrabold text-[#92400E]">
                    <Sparkles className="h-3.5 w-3.5" />
                    <span>DRIVO ZERO CỌC · HẠNG TÍN NHIỆM S</span>
                  </span>
                  <span className="inline-flex items-center gap-1 rounded-full bg-white/15 px-3 py-1 text-[11px] font-semibold text-[#E4F5F8]">
                    <ShieldCheck className="h-3.5 w-3.5 text-[#10B981]" />
                    <span>
                      {isEn
                        ? 'NFC eKYC + Dual-GPS + Owner Opt-in'
                        : 'Định danh NFC + Dual-GPS + Chủ xe bật tùy chọn'}
                    </span>
                  </span>
                </div>
                <h2 className="mt-3 text-2xl font-extrabold tracking-tight text-white sm:text-3xl">
                  {isEn
                    ? 'Unlock Reduced or Zero Security Deposit on Eligible GPS Fleet'
                    : 'Trải nghiệm thuê xe Zero Cọc dành cho Khách Tín nhiệm Hạng S'}
                </h2>
                <p className="mt-2 text-xs leading-relaxed text-[#E4F5F8]/90 sm:text-sm">
                  {isEn
                    ? 'Qualifying renters with clean on-platform history and NFC eKYC can book GPS-equipped vehicles opted in by owners with reduced or zero cash deposit, backed by SBV-licensed TGTT settlement and transparent WORM handover records.'
                    : 'Khách hàng đạt chuẩn lịch sử chuyến đi tốt và hoàn tất định danh eKYC NFC có thể đặt các xe có GPS chủ xe bật tùy chọn miễn/giảm cọc tài sản, minh bạch hoàn toàn qua TGTT được NHNN cấp phép và biên bản bàn giao WORM 16+ điểm.'}
                </p>
              </div>
              <div className="flex flex-wrap items-center gap-3">
                <Link
                  href="/tim-xe"
                  className="drivo-cta-gradient inline-flex items-center gap-2 rounded-full px-6 py-3 text-xs font-bold text-white shadow-md"
                >
                  <span>{isEn ? 'Explore Zero-Deposit Cars' : 'Tìm xe hỗ trợ Zero Cọc'}</span>
                  <ArrowRight className="h-4 w-4" />
                </Link>
                <Link
                  href="/thue-xe-dien"
                  className="inline-flex items-center gap-2 rounded-full border border-white/30 bg-white/10 px-5 py-3 text-xs font-bold text-white transition hover:bg-white/20"
                >
                  <BatteryCharging className="h-4 w-4 text-[#10B981]" />
                  <span>{isEn ? 'EV Fleet Hub' : 'Xem đội xe điện EV'}</span>
                </Link>
              </div>
            </div>
          </div>
        </section>

        {/* WS 3 Showcase: Yellow-Plate Chauffeur, Whole-Vehicle Empty-Leg & Event RFQ */}
        <section className="mt-10 border-y border-[#E2E8F0] bg-[#F2FBF7]/65 py-14">
          <div className="mx-auto max-w-6xl px-4 sm:px-6 lg:px-8">
            <div className="max-w-3xl">
              <span className="inline-flex items-center gap-1.5 rounded-full border border-[#10B981]/35 bg-[#F2FBF7] px-3 py-1 text-xs font-bold text-[#059669]">
                <span className="h-2 w-2 rounded-full bg-amber-400 ring-1 ring-amber-600" />
                <span>{t.transportShowcase.eyebrow}</span>
              </span>
              <h2 className="mt-3 text-2xl font-extrabold tracking-tight text-[#0F2336] sm:text-3xl">
                {t.transportShowcase.title}
              </h2>
              <p className="mt-2 text-sm leading-relaxed text-slate-600">
                {t.transportShowcase.subtitle}
              </p>
            </div>

            <div className="mt-8 grid gap-5 md:grid-cols-3">
              <Link
                href="/co-tai-xe"
                className="group flex flex-col justify-between rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-sm transition hover:border-[#00A9C6] hover:shadow-md"
              >
                <div>
                  <div className="flex items-center justify-between">
                    <span className="flex h-10 w-10 items-center justify-center rounded-xl bg-[#FEF3C7] text-[#92400E]">
                      <UserCheck className="h-5 w-5" />
                    </span>
                    <span className="rounded border-2 border-[#0F2336] bg-amber-400 px-2 py-0.5 font-mono text-[11px] font-extrabold text-[#0F2336]">
                      51B-392.18
                    </span>
                  </div>
                  <h3 className="mt-4 text-base font-bold text-[#0F2336] group-hover:text-[#008BA3]">
                    {t.transportShowcase.chauffeurTitle}
                  </h3>
                  <p className="mt-2 text-xs leading-relaxed text-slate-600">
                    {t.transportShowcase.chauffeurDesc}
                  </p>
                </div>
                <div className="mt-5 text-xs font-bold text-[#008BA3]">
                  {t.transportShowcase.chauffeurCta}
                </div>
              </Link>

              <Link
                href="/empty-leg"
                className="group flex flex-col justify-between rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-sm transition hover:border-[#10B981] hover:shadow-md"
              >
                <div>
                  <div className="flex items-center justify-between">
                    <span className="flex h-10 w-10 items-center justify-center rounded-xl bg-[#F2FBF7] text-[#059669]">
                      <Route className="h-5 w-5" />
                    </span>
                    <span className="rounded-full bg-[#0F2336] px-2.5 py-0.5 font-mono text-[10px] font-bold text-amber-300">
                      WHOLE_VEHICLE_CHARTER
                    </span>
                  </div>
                  <h3 className="mt-4 text-base font-bold text-[#0F2336] group-hover:text-[#059669]">
                    {t.transportShowcase.emptyLegTitle}
                  </h3>
                  <p className="mt-2 text-xs leading-relaxed text-slate-600">
                    {t.transportShowcase.emptyLegDesc}
                  </p>
                </div>
                <div className="mt-5 text-xs font-bold text-[#059669]">
                  {t.transportShowcase.emptyLegCta}
                </div>
              </Link>

              <Link
                href="/rfq-su-kien"
                className="group flex flex-col justify-between rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-sm transition hover:border-[#00A9C6] hover:shadow-md"
              >
                <div>
                  <div className="flex items-center justify-between">
                    <span className="flex h-10 w-10 items-center justify-center rounded-xl bg-[#E0F4F8] text-[#008BA3]">
                      <Gavel className="h-5 w-5" />
                    </span>
                    <span className="rounded-full bg-[#E0F4F8] px-2.5 py-0.5 font-mono text-[10px] font-bold text-[#008BA3]">
                      ALL-IN RFQ + TTL
                    </span>
                  </div>
                  <h3 className="mt-4 text-base font-bold text-[#0F2336] group-hover:text-[#008BA3]">
                    {t.transportShowcase.rfqTitle}
                  </h3>
                  <p className="mt-2 text-xs leading-relaxed text-slate-600">
                    {t.transportShowcase.rfqDesc}
                  </p>
                </div>
                <div className="mt-5 text-xs font-bold text-[#008BA3]">
                  {t.transportShowcase.rfqCta}
                </div>
              </Link>
            </div>
          </div>
        </section>

        {/* 5-City National Scale Hubs */}
        <section className="mx-auto max-w-6xl px-4 py-14 sm:px-6 lg:px-8">
          <div className="max-w-3xl">
            <span className="text-xs font-bold uppercase tracking-wider text-[#008BA3]">
              {t.citiesShowcase.eyebrow}
            </span>
            <h2 className="mt-2 text-2xl font-extrabold tracking-tight text-[#0F2336] sm:text-3xl">
              {t.citiesShowcase.title}
            </h2>
            <p className="mt-2 text-sm text-slate-600">{t.citiesShowcase.subtitle}</p>
          </div>

          <div className="mt-7 grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
            {FIVE_CITY_HUBS.map((city) => (
              <Link
                key={city.code}
                href={city.slug}
                className="group flex flex-col justify-between rounded-2xl border border-[#E2E8F0] bg-white p-4 shadow-sm transition hover:border-[#00A9C6] hover:shadow-md"
              >
                <div>
                  <div className="flex items-center justify-between">
                    <span className="rounded-full bg-[#0F2336] px-2.5 py-0.5 font-mono text-[11px] font-bold text-white">
                      {city.code}
                    </span>
                    <span className="font-mono text-xs font-bold text-[#059669]">
                      {city.vehicleCount} {isEn ? 'cars' : 'xe'}
                    </span>
                  </div>
                  <h3 className="mt-3 text-base font-bold text-[#0F2336] group-hover:text-[#008BA3]">
                    {isEn ? city.nameEn : city.nameVi}
                  </h3>
                  <p className="mt-1.5 text-xs leading-relaxed text-slate-600">
                    {isEn ? city.taglineEn : city.taglineVi}
                  </p>
                </div>
                <div className="mt-4 border-t border-[#E2E8F0] pt-2.5 text-xs">
                  <div className="font-mono font-bold text-[#008BA3]">
                    {isEn ? 'From ' : 'Từ '}
                    {formatVnd(city.startingAllInVnd)}/{isEn ? 'day' : 'ngày'}
                  </div>
                  <div className="mt-1 font-semibold text-[#0F2336] group-hover:text-[#008BA3]">
                    {t.citiesShowcase.viewCity}
                  </div>
                </div>
              </Link>
            ))}
          </div>
        </section>

        {/* Section 1: 2-Layer All-in Pricing & Surcharge Caps */}
        <section id="gia-all-in" className="border-t border-[#E2E8F0] bg-[#F8FAFC] py-14">
          <div className="mx-auto max-w-6xl px-4 sm:px-6 lg:px-8">
            <div className="max-w-2xl">
              <span className="text-xs font-bold uppercase tracking-wider text-[#008BA3]">
                {isEn ? 'Transparent Pricing Architecture' : 'Minh bạch cấu trúc giá'}
              </span>
              <h2 className="mt-2 text-2xl font-extrabold tracking-tight text-[#0F2336] sm:text-3xl">
                {isEn
                  ? '2-Layer All-in Pricing & Disclosed Surcharge Caps'
                  : 'Cơ chế Giá All-in 2 lớp & Bảng phụ phí có trần công bố trước'}
              </h2>
            </div>

            <div className="mt-8 grid gap-6 md:grid-cols-3">
              <article className="rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-sm">
                <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-[#E0F4F8] text-[#008BA3]">
                  <Receipt className="h-5 w-5" />
                </div>
                <h3 className="mt-4 text-base font-bold text-[#0F2336]">
                  {isEn ? '1. Matched Price from Search Card' : '1. Khớp giá từ thẻ tìm kiếm'}
                </h3>
                <p className="mt-2 text-sm leading-relaxed text-slate-600">
                  {isEn
                    ? 'Map and listing prices already include platform service fees and basic trip insurance, calculated dynamically by server-side system_configs.'
                    : 'Giá hiển thị ngay trên bản đồ và danh sách đã cộng sẵn phí dịch vụ sàn và bảo hiểm vật chất theo chuyến — kèm tổng chi phí cho đúng số ngày bạn chọn.'}
                </p>
              </article>

              <article className="rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-sm">
                <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-[#F2FBF7] text-[#059669]">
                  <ShieldCheck className="h-5 w-5" />
                </div>
                <h3 className="mt-4 text-base font-bold text-[#0F2336]">
                  {isEn
                    ? '2. Trip Insurance & Clear Exclusions'
                    : '2. Bảo hiểm chuyến & Loại trừ rõ ràng'}
                </h3>
                <p className="mt-2 text-sm leading-relaxed text-slate-600">
                  {isEn
                    ? 'Every self-drive trip is properly declared as rental use. All exclusions (alcohol, wrong license class BR-01, unregistered driver) are shown upfront in VI & EN.'
                    : 'Mọi chuyến đi khai báo đúng mục đích cho thuê tự lái. Danh sách điều khoản loại trừ (nồng độ cồn, sai hạng GPLX BR-01...) hiển thị song ngữ rõ trước khi xác nhận.'}
                </p>
              </article>

              <article className="rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-sm">
                <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-[#FEF3C7] text-[#92400E]">
                  <Scale className="h-5 w-5" />
                </div>
                <h3 className="mt-4 text-base font-bold text-[#0F2336]">
                  {isEn
                    ? '3. Automated BR-01 & ICAO 9303 Check'
                    : '3. Kiểm tra GPLX BR-01 & ICAO 9303'}
                </h3>
                <p className="mt-2 text-sm leading-relaxed text-slate-600">
                  {isEn
                    ? 'Automatically verifies domestic AT/MT classes and international Vienna 1968 IDP; redirects Geneva 1949 IDP travelers immediately to Yellow-Plate Chauffeur.'
                    : 'Tự động đối chiếu hạng bằng trong nước (AT vs MT) và khách quốc tế (IDP Vienna 1968), chuyển ngay khách dùng IDP 1949 sang xe Có tài xế biển vàng.'}
                </p>
              </article>
            </div>

            {/* Capped Surcharges Table */}
            <div
              id="phu-phi"
              className="mt-8 overflow-hidden rounded-2xl border border-[#E2E8F0] bg-white shadow-sm"
            >
              <div className="border-b border-[#E2E8F0] bg-[#E4F5F8]/40 px-6 py-4">
                <h3 className="text-base font-bold text-[#0F2336]">
                  {isEn
                    ? 'Capped Surcharge Rules (BR-03 & BR-13)'
                    : 'Bảng nguyên tắc phụ phí phát sinh có trần (BR-03 & BR-13)'}
                </h3>
              </div>
              <div className="overflow-x-auto">
                <table className="w-full text-left text-sm">
                  <thead className="border-b border-[#E2E8F0] bg-white text-xs uppercase tracking-wider text-slate-500">
                    <tr>
                      <th className="px-6 py-3.5 font-semibold">
                        {isEn ? 'Surcharge Item' : 'Hạng mục phụ phí'}
                      </th>
                      <th className="px-6 py-3.5 font-semibold">
                        {isEn ? 'Rule & Published Cap' : 'Quy tắc áp dụng & Mức trần'}
                      </th>
                      <th className="px-6 py-3.5 font-semibold">
                        {isEn ? 'Required Evidence' : 'Bằng chứng bắt buộc'}
                      </th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#E2E8F0]">
                    {surchargeMatrix.map((row) => (
                      <tr key={row.item} className="hover:bg-[#F8FAFC]">
                        <td className="whitespace-nowrap px-6 py-4 font-semibold text-[#0F2336]">
                          {row.item}
                        </td>
                        <td className="px-6 py-4 text-slate-600">{row.rule}</td>
                        <td className="whitespace-nowrap px-6 py-4 text-xs font-bold text-[#008BA3]">
                          {row.evidence}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        </section>

        {/* Bilingual Legal Document Preview (Contract + 16+ pt Handover + Exclusions) */}
        <section className="mx-auto max-w-6xl px-4 py-14 sm:px-6 lg:px-8">
          <BilingualLegalPreview mode="SELF_DRIVE" />
        </section>

        {/* Section 2: TP.HCM District SEO Hub */}
        <section id="khu-vuc" className="border-y border-[#E2E8F0] bg-[#F8FAFC] py-14">
          <div className="mx-auto max-w-6xl px-4 sm:px-6 lg:px-8">
            <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
              <div>
                <span className="text-xs font-bold uppercase tracking-wider text-[#008BA3]">
                  {isEn
                    ? 'District & Airport SEO Hubs (HCMC)'
                    : 'Trang SEO theo Quận & Điểm nóng TP.HCM'}
                </span>
                <h2 className="mt-2 text-2xl font-extrabold tracking-tight text-[#0F2336] sm:text-3xl">
                  {isEn
                    ? 'Pick-up Districts in Ho Chi Minh City'
                    : 'Chọn khu vực nhận ô tô tự lái tại TP.HCM'}
                </h2>
              </div>
              <div className="flex flex-wrap gap-2">
                <Link
                  href="/ha-noi"
                  className="rounded-full border border-[#00A9C6]/30 bg-white px-3.5 py-1.5 text-xs font-bold text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white"
                >
                  Hà Nội →
                </Link>
                <Link
                  href="/da-nang"
                  className="rounded-full border border-[#00A9C6]/30 bg-white px-3.5 py-1.5 text-xs font-bold text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white"
                >
                  Đà Nẵng →
                </Link>
                <Link
                  href="/nha-trang"
                  className="rounded-full border border-[#00A9C6]/30 bg-white px-3.5 py-1.5 text-xs font-bold text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white"
                >
                  Nha Trang →
                </Link>
                <Link
                  href="/phu-quoc"
                  className="rounded-full border border-[#00A9C6]/30 bg-white px-3.5 py-1.5 text-xs font-bold text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white"
                >
                  Phú Quốc →
                </Link>
              </div>
            </div>

            <div className="mt-8 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
              {districts.map((item) => (
                <Link
                  key={item.slug}
                  href={`/thue-xe/${item.slug}`}
                  className="group flex flex-col justify-between rounded-2xl border border-[#E2E8F0] bg-white p-5 shadow-sm transition hover:border-[#00A9C6] hover:shadow-md"
                >
                  <div>
                    <div className="flex items-center justify-between gap-2">
                      <span className="flex items-center gap-1.5 text-sm font-bold text-[#0F2336] group-hover:text-[#008BA3]">
                        <MapPin className="h-4 w-4 text-[#00A9C6]" />
                        <span>{item.name}</span>
                      </span>
                      <span className="rounded-full bg-[#F2FBF7] px-2.5 py-0.5 font-mono text-[11px] font-bold text-[#059669]">
                        {item.availableCount} {isEn ? 'cars' : 'xe'}
                      </span>
                    </div>
                    <p className="mt-2 text-xs leading-relaxed text-slate-600">{item.highlight}</p>
                  </div>
                  <div className="mt-4 flex items-center justify-between border-t border-[#E2E8F0] pt-3 text-xs">
                    <span className="font-mono font-bold text-[#008BA3]">
                      {isEn ? 'From ' : 'Từ '}
                      {formatVnd(item.minDailyAllInVnd)}/{isEn ? 'day All-in' : 'ngày All-in'}
                    </span>
                    <span className="font-semibold text-[#0F2336] group-hover:text-[#008BA3]">
                      {isEn ? 'View cars →' : 'Xem xe →'}
                    </span>
                  </div>
                </Link>
              ))}
            </div>
          </div>
        </section>

        {/* Section 3: Popular Car Models SEO Hub */}
        <section id="dong-xe" className="mx-auto max-w-6xl px-4 py-14 sm:px-6 lg:px-8">
          <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
            <div>
              <span className="text-xs font-bold uppercase tracking-wider text-[#008BA3]">
                {isEn ? 'Popular Vehicle Models' : 'Trang SEO theo Dòng xe Phổ biến'}
              </span>
              <h2 className="mt-2 text-2xl font-extrabold tracking-tight text-[#0F2336] sm:text-3xl">
                {isEn
                  ? 'Most Booked Self-Drive Cars'
                  : 'Các dòng ô tô tự lái được đặt nhiều nhất'}
              </h2>
            </div>
            <div className="flex flex-wrap gap-3 text-xs font-bold">
              <Link href="/thue-xe-dien" className="text-[#059669] hover:underline">
                {isEn ? 'EV Self-Drive Hub →' : 'Trung tâm Xe điện EV →'}
              </Link>
              <Link href="/thue-xe-dai-han" className="text-[#008BA3] hover:underline">
                {isEn ? 'Long-Term Leasing →' : 'Tư vấn thuê dài hạn →'}
              </Link>
            </div>
          </div>

          <div className="mt-8 grid gap-5 sm:grid-cols-2 lg:grid-cols-3">
            {models.map((model) => (
              <Link
                key={model.slug}
                href={`/dong-xe/${model.slug}`}
                className="group flex flex-col justify-between overflow-hidden rounded-2xl border border-[#E2E8F0] bg-white shadow-sm transition hover:border-[#00A9C6] hover:shadow-md"
              >
                <div>
                  <div className="relative border-b border-[#E2E8F0] bg-[#E4F5F8]">
                    <DrivoVehicleHeroSvg
                      modelKey={model.slug}
                      fuelType={model.fuelType}
                      uid={`model-${model.slug}`}
                      className="h-36 w-full transition duration-300 group-hover:scale-[1.02]"
                    />
                    <span className="pointer-events-none absolute right-2.5 top-2.5 rounded-full bg-white/95 px-2.5 py-0.5 font-mono text-[10px] font-bold text-[#0F2336] shadow-sm">
                      {model.seats} {isEn ? 'seats' : 'chỗ'} · {model.fuelType}
                    </span>
                  </div>
                  <div className="p-5 pb-3">
                    <h3 className="text-sm font-extrabold text-[#0F2336] group-hover:text-[#008BA3]">
                      {model.name}
                    </h3>
                    <p className="mt-0.5 text-xs font-semibold text-[#008BA3]">{model.segment}</p>
                    <p className="mt-2 text-xs leading-relaxed text-slate-600">
                      {model.licenseRequirementNote}
                    </p>
                  </div>
                </div>

                <div className="flex items-center justify-between border-t border-[#E2E8F0] bg-[#F8FAFC]/60 px-5 py-3 text-xs">
                  <span className="font-mono font-extrabold text-[#008BA3]">
                    {isEn ? 'From ' : 'Từ '}
                    {formatVnd(model.minDailyAllInVnd)}/{isEn ? 'day' : 'ngày'}
                  </span>
                  <span className="font-bold text-[#0F2336] group-hover:text-[#008BA3]">
                    {isEn ? 'Model details →' : 'Chi tiết dòng xe →'}
                  </span>
                </div>
              </Link>
            ))}
          </div>
        </section>

        {/* Section 4: TGTT Payments & Tax Engine + 16+ Point Handover */}
        <section id="thanh-toan" className="border-y border-[#E2E8F0] bg-[#F8FAFC] py-14">
          <div className="mx-auto max-w-6xl px-4 sm:px-6 lg:px-8">
            <div className="grid gap-10 lg:grid-cols-2 lg:items-start">
              <div>
                <span className="text-xs font-bold uppercase tracking-wider text-[#008BA3]">
                  {isEn ? 'Payment Custody & PCI DSS SAQ-A' : 'An toàn dòng tiền & PCI DSS SAQ-A'}
                </span>
                <h2 className="mt-2 text-2xl font-extrabold tracking-tight text-[#0F2336] sm:text-3xl">
                  {isEn
                    ? 'SBV-Licensed TGTT Custody & Automated Reconciliation'
                    : 'Thanh toán trực tuyến qua đối tác TGTT được NHNN cấp phép'}
                </h2>
                <p className="mt-3 text-sm leading-relaxed text-slate-600">
                  {isEn ? TGTT_CUSTODY_COPY_EN : TGTT_CUSTODY_COPY}
                </p>

                <ul className="mt-6 space-y-3 text-sm text-[#0F2336]">
                  <li className="flex items-start gap-3">
                    <CheckCircle2 className="mt-0.5 h-5 w-5 shrink-0 text-[#10B981]" />
                    <span>
                      <strong>
                        {isEn
                          ? '2-Step TGTT & Hosted 3DS2 Pre-auth:'
                          : '2 nhịp trực tuyến & Hosted 3DS2 Pre-auth:'}
                      </strong>{' '}
                      {isEn
                        ? 'Choose TGTT transfer or Hosted 3DS2 card hold (≤ 7 days, zero raw card fields on Web/App).'
                        : 'Chọn chuyển khoản cọc qua TGTT hoặc phong tỏa hạn mức thẻ Hosted 3DS2 (tối đa 7 ngày, không thu số thẻ trên Web/App).'}
                    </span>
                  </li>
                  <li className="flex items-start gap-3">
                    <CheckCircle2 className="mt-0.5 h-5 w-5 shrink-0 text-[#10B981]" />
                    <span>
                      <strong>
                        {isEn
                          ? '16+ Point WORM & Basement Offline Return:'
                          : 'Bàn giao 16+ điểm WORM & Trả xe tầng hầm:'}
                      </strong>{' '}
                      {isEn ? HANDOVER_WORM_COPY_EN : HANDOVER_WORM_COPY}
                    </span>
                  </li>
                </ul>
              </div>

              <div className="space-y-4">
                <div className="rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-sm">
                  <div className="flex items-center gap-3">
                    <span className="flex h-10 w-10 items-center justify-center rounded-xl bg-[#E0F4F8] text-[#008BA3]">
                      <Landmark className="h-5 w-5" />
                    </span>
                    <div>
                      <h3 className="text-base font-bold text-[#0F2336]">
                        {isEn
                          ? 'For Owners & Fleet Partners'
                          : 'Dành cho Chủ xe & Bãi xe truyền thống'}
                      </h3>
                      <p className="text-xs text-slate-500">
                        {isEn
                          ? 'Double-Entry Ledger · T+1 Payout · Pending Earnings / Reconciliation Balance'
                          : 'Sổ cái kép · Chi trả T+1 · Thu nhập chờ thanh toán / Số dư đối soát'}
                      </p>
                    </div>
                  </div>
                  <p className="mt-3 text-sm leading-relaxed text-slate-600">
                    {isEn ? TAX_ENGINE_COPY_EN : TAX_ENGINE_COPY}
                  </p>
                </div>

                <div className="rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-sm">
                  <div className="flex items-center gap-3">
                    <span className="flex h-10 w-10 items-center justify-center rounded-xl bg-[#F2FBF7] text-[#059669]">
                      <Camera className="h-5 w-5" />
                    </span>
                    <div>
                      <h3 className="text-base font-bold text-[#0F2336]">
                        {isEn
                          ? 'Tier-2 Digital Key & Dual-GPS SOC 24/7'
                          : 'Chìa khóa số Tier-2 & Trung tâm An ninh SOC 24/7'}
                      </h3>
                      <p className="text-xs text-slate-500">
                        {isEn
                          ? 'Ed25519 Offline BLE Token · 3-Tier Fallback · BR-14 Zero Engine Cut-Off'
                          : 'Token BLE Ed25519 Offline · Dự phòng 3 lớp · BR-14 Cấm cắt máy từ xa'}
                      </p>
                    </div>
                  </div>
                  <p className="mt-3 text-xs leading-relaxed text-slate-600">
                    {isEn
                      ? 'Supports hourly 4h–8h rentals on certified Tier-2 keyless cars and cross-correlated Dual-GPS anti-theft monitoring with < 10 min SOC L4 response SLA.'
                      : 'Hỗ trợ thuê theo giờ 4h–8h trên xe đạt chuẩn Tier-2 Keyless và giám sát chống trộm Dual-GPS với SLA phản ứng SOC mức L4 dưới 10 phút.'}
                  </p>
                </div>
              </div>
            </div>
          </div>
        </section>

        {/* B2B Corporate Portal & Admin V2.0 CTA Banner (#083A4F -> #007991) */}
        <section className="drivo-banner-gradient py-14 text-white">
          <div className="mx-auto flex max-w-6xl flex-col items-start justify-between gap-6 px-4 sm:px-6 lg:flex-row lg:items-center lg:px-8">
            <div className="max-w-2xl">
              <span className="inline-flex items-center gap-1.5 rounded-full bg-white/15 px-3 py-1 text-xs font-bold text-[#7CE4F4]">
                <FileCheck2 className="h-3.5 w-3.5 text-[#10B981]" />
                <span>{t.b2bBanner.badge}</span>
              </span>
              <h2 className="mt-3 text-2xl font-extrabold tracking-tight">{t.b2bBanner.title}</h2>
              <p className="mt-2 text-sm text-[#E4F5F8]/90">{t.b2bBanner.desc}</p>
            </div>
            <div className="flex flex-wrap gap-3">
              <Link
                href="/b2b"
                className="drivo-cta-gradient inline-flex shrink-0 items-center gap-2 rounded-full px-5 py-3 text-sm font-bold text-white shadow-md"
              >
                <Building2 className="h-4 w-4" />
                <span>{t.b2bBanner.ctaPortal}</span>
                <ArrowRight className="h-4 w-4" />
              </Link>
              <Link
                href="/thue-xe-dai-han"
                className="inline-flex shrink-0 items-center gap-2 rounded-full border border-white/30 bg-white/10 px-4 py-3 text-sm font-semibold text-white transition hover:bg-white/20"
              >
                <CalendarRange className="h-4 w-4" />
                <span>{t.b2bBanner.ctaLongTerm}</span>
              </Link>
              <Link
                href="/admin"
                className="inline-flex shrink-0 items-center gap-2 rounded-full border border-white/20 bg-[#0F2336] px-5 py-3 text-sm font-semibold text-white shadow-sm transition hover:bg-[#1B3654]"
              >
                <Lock className="h-4 w-4 text-[#00A9C6]" />
                <span>{t.b2bBanner.ctaAdmin}</span>
              </Link>
            </div>
          </div>
        </section>
      </main>
    </>
  );
}
