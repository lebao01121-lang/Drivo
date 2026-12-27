import type { Metadata } from 'next';
import Link from 'next/link';
import { notFound } from 'next/navigation';
import {
  ArrowRight,
  BatteryCharging,
  Car,
  CheckCircle2,
  Scale,
  Smartphone,
} from 'lucide-react';
import { SeoFooter, SeoHeader } from '@/components/seo/SeoHeaderFooter';
import { SeoVehicleCardItem } from '@/components/seo/SeoVehicleCardItem';
import { formatVnd } from '@/lib/format';
import {
  EV_VGREEN_COMPLIANCE_NOTE,
  INSURANCE_DEDUCTIBLE_COPY,
  LEGAL_SLOGAN,
} from '@/lib/legal';
import {
  buildAppDeepLink,
  FALLBACK_SEO_MODELS,
  getSeoDistricts,
  getSeoModelBySlug,
  getSeoModels,
  getSeoVehicles,
  SITE_URL,
} from '@/lib/seo-catalog';

export const revalidate = 300;

export function generateStaticParams() {
  return FALLBACK_SEO_MODELS.map((m) => ({ model: m.slug }));
}

export async function generateMetadata({
  params,
}: {
  params: Promise<{ model: string }>;
}): Promise<Metadata> {
  const { model: slug } = await params;
  const model = await getSeoModelBySlug(slug);
  if (!model) {
    return { title: 'Dòng xe ô tô tự lái TP.HCM' };
  }
  return {
    title: `Thuê xe ${model.name} tự lái theo ngày tại TP.HCM — Từ ${formatVnd(model.minDailyAllInVnd)}/ngày`,
    description: `${model.seoDescription} ${LEGAL_SLOGAN}.`,
    alternates: {
      canonical: `/dong-xe/${model.slug}`,
    },
    openGraph: {
      title: `Thuê ${model.name} tự lái TP.HCM | Drivo`,
      description: `${LEGAL_SLOGAN}. ${model.segment}, ${model.seats} chỗ.`,
      url: `${SITE_URL}/dong-xe/${model.slug}`,
      locale: 'vi_VN',
      type: 'website',
    },
  };
}

export default async function ModelSeoPage({
  params,
}: {
  params: Promise<{ model: string }>;
}) {
  const { model: slug } = await params;
  const [model, allModels, districts, vehicles] = await Promise.all([
    getSeoModelBySlug(slug),
    getSeoModels(),
    getSeoDistricts(),
    getSeoVehicles({ modelSlug: slug }),
  ]);

  if (!model) {
    notFound();
  }

  const jsonLd = {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'Product',
        name: `Dịch vụ cho thuê ${model.name} tự lái theo ngày tại TP.HCM`,
        brand: {
          '@type': 'Brand',
          name: model.brand,
        },
        category: model.segment,
        description: `${model.seoDescription} ${LEGAL_SLOGAN}`,
        offers: {
          '@type': 'AggregateOffer',
          priceCurrency: 'VND',
          lowPrice: model.minDailyAllInVnd,
          offerCount: vehicles.length,
          availability: 'https://schema.org/InStock',
        },
      },
      {
        '@type': 'AutoRental',
        name: `Drivo — Thuê ${model.name} tự lái TP.HCM`,
        url: `${SITE_URL}/dong-xe/${model.slug}`,
        currenciesAccepted: 'VND',
        areaServed: 'Thành phố Hồ Chí Minh',
      },
    ],
  };

  return (
    <div className="min-h-screen bg-slate-50 text-slate-900">
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }}
      />

      <SeoHeader />

      <main className="mx-auto max-w-6xl px-4 py-10 sm:px-6 lg:px-8">
        <nav aria-label="Breadcrumb" className="text-xs text-slate-500">
          <Link href="/" className="hover:text-drivo-emerald">
            Trang chủ Drivo TP.HCM
          </Link>
          <span className="mx-2">/</span>
          <span className="font-semibold text-slate-800">{model.name}</span>
        </nav>

        <section className="mt-4 rounded-2xl border border-slate-200 bg-white p-6 shadow-sm sm:p-8">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <span className="inline-flex items-center gap-1.5 rounded-full bg-drivo-blueSoft px-3 py-1 text-xs font-semibold text-drivo-blue">
              <Car className="h-3.5 w-3.5" />
              <span>
                {model.segment} · {model.seats} chỗ · {model.transmission} · {model.fuelType}
              </span>
            </span>
            <span className="font-mono text-sm font-extrabold text-drivo-emerald">
              Từ {formatVnd(model.minDailyAllInVnd)}/ngày All-in
            </span>
          </div>

          <h1 className="mt-4 text-2xl font-extrabold tracking-tight text-slate-900 sm:text-4xl">
            Thuê xe {model.name} tự lái theo ngày tại TP.HCM
          </h1>

          {/* Exact Standardized Legal Slogan */}
          <div className="mt-5 rounded-xl border-l-4 border-drivo-emerald bg-drivo-emeraldSoft/50 p-4">
            <p className="text-sm font-semibold text-slate-900">{LEGAL_SLOGAN}</p>
            <p className="mt-1 text-xs text-slate-600">{INSURANCE_DEDUCTIBLE_COPY}</p>
          </div>

          <div className="mt-6 grid gap-6 lg:grid-cols-12">
            <div className="space-y-3 lg:col-span-7">
              <h2 className="text-sm font-bold text-slate-900">Ưu điểm &amp; Minh bạch bàn giao</h2>
              <ul className="space-y-2 text-sm text-slate-700">
                {model.highlights.map((hl) => (
                  <li key={hl} className="flex items-start gap-2">
                    <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-drivo-emerald" />
                    <span>{hl}</span>
                  </li>
                ))}
              </ul>

              <div className="rounded-xl border border-slate-200 bg-slate-50 p-3.5 text-xs text-slate-700">
                <div className="flex items-center gap-1.5 font-bold text-slate-900">
                  <Scale className="h-4 w-4 text-drivo-blue" />
                  <span>Điều kiện GPLX tự động (Rule Engine BR-01)</span>
                </div>
                <p className="mt-1">{model.licenseRequirementNote}</p>
              </div>

              {/* Mandatory EV V-Green Compliance Notice (BR-13 — ZERO free-charging badge) */}
              {model.fuelType === 'EV' && (
                <div className="rounded-xl border border-emerald-200 bg-emerald-50 p-4 text-xs text-emerald-950">
                  <div className="flex items-center gap-1.5 font-bold text-emerald-900">
                    <BatteryCharging className="h-4 w-4" />
                    <span>
                      Thông báo tuân thủ Xe điện EV ({model.batteryCapacityKwh ?? 87.7} kWh — BR-13)
                    </span>
                  </div>
                  <p className="mt-1.5 leading-relaxed">{EV_VGREEN_COMPLIANCE_NOTE}</p>
                </div>
              )}
            </div>

            <div className="flex flex-col justify-between rounded-2xl border border-slate-200 bg-slate-50 p-5 lg:col-span-5">
              <div>
                <h2 className="text-sm font-bold text-slate-900">
                  Mở danh sách {model.name} trực tiếp trên App Drivo
                </h2>
                <p className="mt-1.5 text-xs leading-relaxed text-slate-600">
                  Kiểm tra lịch trống thời gian thực, đối chiếu hạng GPLX tự động theo BR-01 và
                  thanh toán 2 nhịp an toàn qua đối tác TGTT.
                </p>
              </div>

              <div className="mt-5 space-y-2.5">
                <a
                  href={buildAppDeepLink(`r/explore?model=${model.slug}`)}
                  className="inline-flex w-full items-center justify-center gap-2 rounded-xl bg-drivo-emerald px-4 py-3 text-xs font-semibold text-white shadow-sm hover:bg-drivo-emeraldDark"
                >
                  <Smartphone className="h-4 w-4" />
                  <span>Đặt {model.name} trên App Drivo</span>
                  <ArrowRight className="h-3.5 w-3.5" />
                </a>
                <Link
                  href="/thue-xe-dai-han"
                  className="inline-flex w-full items-center justify-center rounded-xl border border-slate-300 bg-white px-4 py-2.5 text-xs font-semibold text-slate-800 hover:bg-slate-100"
                >
                  Cần thuê {model.name} theo tháng / năm?
                </Link>
              </div>
            </div>
          </div>
        </section>

        {/* Available Vehicles for This Model */}
        <section className="mt-8">
          <h2 className="text-xl font-bold text-slate-900">
            Xe {model.name} sẵn sàng cho thuê tại TP.HCM
          </h2>
          <div className="mt-5 grid gap-5 md:grid-cols-2 lg:grid-cols-3">
            {vehicles.map((vehicle) => (
              <SeoVehicleCardItem key={vehicle.vehicleId} vehicle={vehicle} />
            ))}
          </div>
        </section>

        {/* Cross-links */}
        <section className="mt-12 grid gap-6 lg:grid-cols-2">
          <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <h3 className="text-sm font-bold text-slate-900">Các dòng xe tự lái khác</h3>
            <div className="mt-3 flex flex-wrap gap-2">
              {allModels.map((m) => (
                <Link
                  key={m.slug}
                  href={`/dong-xe/${m.slug}`}
                  className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                    m.slug === model.slug
                      ? 'bg-drivo-blue text-white'
                      : 'border border-slate-200 bg-slate-50 text-slate-700 hover:border-drivo-blue hover:text-drivo-blue'
                  }`}
                >
                  {m.name}
                </Link>
              ))}
            </div>
          </div>

          <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <h3 className="text-sm font-bold text-slate-900">Thuê xe theo Quận TP.HCM</h3>
            <div className="mt-3 flex flex-wrap gap-2">
              {districts.slice(0, 6).map((d) => (
                <Link
                  key={d.slug}
                  href={`/thue-xe/${d.slug}`}
                  className="rounded-lg border border-slate-200 bg-slate-50 px-3 py-1.5 text-xs font-semibold text-slate-700 transition hover:border-drivo-emerald hover:text-drivo-emerald"
                >
                  {d.shortName}
                </Link>
              ))}
            </div>
          </div>
        </section>
      </main>

      <SeoFooter />
    </div>
  );
}
