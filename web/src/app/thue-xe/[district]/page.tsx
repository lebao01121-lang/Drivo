import type { Metadata } from 'next';
import Link from 'next/link';
import { notFound } from 'next/navigation';
import { ArrowRight, MapPin, ShieldCheck, Smartphone } from 'lucide-react';
import { SeoFooter, SeoHeader } from '@/components/seo/SeoHeaderFooter';
import { SeoVehicleCardItem } from '@/components/seo/SeoVehicleCardItem';
import { formatVnd } from '@/lib/format';
import { INSURANCE_DEDUCTIBLE_COPY, LEGAL_SLOGAN } from '@/lib/legal';
import {
  buildAppDeepLink,
  FALLBACK_SEO_DISTRICTS,
  getSeoDistrictBySlug,
  getSeoDistricts,
  getSeoModels,
  getSeoVehicles,
  SITE_URL,
} from '@/lib/seo-catalog';

export const revalidate = 300;

export function generateStaticParams() {
  return FALLBACK_SEO_DISTRICTS.map((d) => ({ district: d.slug }));
}

export async function generateMetadata({
  params,
}: {
  params: Promise<{ district: string }>;
}): Promise<Metadata> {
  const { district: slug } = await params;
  const district = await getSeoDistrictBySlug(slug);
  if (!district) {
    return { title: 'Khu vực cho thuê xe tự lái TP.HCM' };
  }
  return {
    title: `Thuê xe ô tô tự lái theo ngày tại ${district.name} — Từ ${formatVnd(district.minDailyAllInVnd)}/ngày`,
    description: `${district.seoDescription} ${LEGAL_SLOGAN}.`,
    alternates: {
      canonical: `/thue-xe/${district.slug}`,
    },
    openGraph: {
      title: `Thuê xe ô tô tự lái ${district.name} | Drivo`,
      description: `${LEGAL_SLOGAN}. ${district.highlight}.`,
      url: `${SITE_URL}/thue-xe/${district.slug}`,
      locale: 'vi_VN',
      type: 'website',
    },
  };
}

export default async function DistrictSeoPage({
  params,
}: {
  params: Promise<{ district: string }>;
}) {
  const { district: slug } = await params;
  const [district, allDistricts, models, vehicles] = await Promise.all([
    getSeoDistrictBySlug(slug),
    getSeoDistricts(),
    getSeoModels(),
    getSeoVehicles({ districtSlug: slug }),
  ]);

  if (!district) {
    notFound();
  }

  const jsonLd = {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'AutoRental',
        name: `Drivo — Thuê ô tô tự lái theo ngày tại ${district.name}`,
        url: `${SITE_URL}/thue-xe/${district.slug}`,
        description: `${district.seoDescription} ${LEGAL_SLOGAN}`,
        currenciesAccepted: 'VND',
        areaServed: {
          '@type': 'Place',
          name: district.name,
        },
        address: {
          '@type': 'PostalAddress',
          addressLocality: district.shortName,
          addressRegion: 'TP.HCM',
          addressCountry: 'VN',
        },
      },
      {
        '@type': 'ItemList',
        name: `Danh sách ô tô tự lái nổi bật tại ${district.name}`,
        numberOfItems: vehicles.length,
        itemListElement: vehicles.map((v, idx) => ({
          '@type': 'ListItem',
          position: idx + 1,
          name: v.title,
          url: `${SITE_URL}/xe/${v.vehicleId}`,
        })),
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
        {/* Breadcrumb */}
        <nav aria-label="Breadcrumb" className="text-xs text-slate-500">
          <Link href="/" className="hover:text-drivo-emerald">
            Trang chủ Drivo TP.HCM
          </Link>
          <span className="mx-2">/</span>
          <span className="font-semibold text-slate-800">{district.name}</span>
        </nav>

        {/* District Hero */}
        <section className="mt-4 rounded-2xl border border-slate-200 bg-white p-6 shadow-sm sm:p-8">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <span className="inline-flex items-center gap-1.5 rounded-full bg-drivo-emeraldSoft px-3 py-1 text-xs font-semibold text-drivo-emerald">
              <MapPin className="h-3.5 w-3.5" />
              <span>{district.name} · Ô tô tự lái theo ngày</span>
            </span>
            <span className="font-mono text-xs font-bold text-slate-600">
              {district.availableCount} xe đã kiểm định · Từ {formatVnd(district.minDailyAllInVnd)}
              /ngày All-in
            </span>
          </div>

          <h1 className="mt-4 text-2xl font-extrabold tracking-tight text-slate-900 sm:text-4xl">
            Thuê xe ô tô tự lái theo ngày tại {district.name}
          </h1>
          <p className="mt-2 text-sm text-slate-600 sm:text-base">{district.highlight}</p>

          {/* Exact Standardized Legal Slogan */}
          <div className="mt-5 rounded-xl border-l-4 border-drivo-emerald bg-drivo-emeraldSoft/50 p-4">
            <p className="text-sm font-semibold text-slate-900">{LEGAL_SLOGAN}</p>
            <p className="mt-1 text-xs text-slate-600">{INSURANCE_DEDUCTIBLE_COPY}</p>
          </div>

          <div className="mt-5 flex flex-wrap items-center justify-between gap-4">
            <div className="flex flex-wrap items-center gap-2 text-xs">
              <span className="font-semibold text-slate-700">Điểm nhận xe phổ biến:</span>
              {district.pickupHotspots.map((spot) => (
                <span
                  key={spot}
                  className="rounded-lg border border-slate-200 bg-slate-50 px-2.5 py-1 text-slate-700"
                >
                  {spot}
                </span>
              ))}
            </div>

            <a
              href={buildAppDeepLink(`r/explore?district=${district.slug}`)}
              className="inline-flex items-center gap-1.5 rounded-xl bg-drivo-emerald px-4 py-2.5 text-xs font-semibold text-white shadow-sm hover:bg-drivo-emeraldDark"
            >
              <Smartphone className="h-4 w-4" />
              <span>Mở bản đồ {district.shortName} trên App</span>
              <ArrowRight className="h-3.5 w-3.5" />
            </a>
          </div>
        </section>

        {/* Vehicle Cards */}
        <section className="mt-8">
          <div className="flex flex-wrap items-end justify-between gap-2">
            <div>
              <h2 className="text-xl font-bold text-slate-900">
                Xe tự lái nổi bật tại {district.shortName} &amp; lân cận
              </h2>
              <p className="mt-1 text-xs text-slate-500">
                Giá hiển thị 2 lớp tính từ máy chủ; vị trí xe P2P được làm mờ vùng trước đặt cọc.
              </p>
            </div>
            <span className="inline-flex items-center gap-1 text-xs font-medium text-drivo-emerald">
              <ShieldCheck className="h-4 w-4" />
              <span>Thanh toán TGTT · Bàn giao 16+ điểm WORM</span>
            </span>
          </div>

          <div className="mt-5 grid gap-5 md:grid-cols-2 lg:grid-cols-3">
            {vehicles.map((vehicle) => (
              <SeoVehicleCardItem key={vehicle.vehicleId} vehicle={vehicle} />
            ))}
          </div>
        </section>

        {/* Sibling Districts & Models Cross-Links */}
        <section className="mt-12 grid gap-6 lg:grid-cols-2">
          <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <h3 className="text-sm font-bold text-slate-900">Khu vực khác tại TP.HCM</h3>
            <div className="mt-3 flex flex-wrap gap-2">
              {allDistricts.map((d) => (
                <Link
                  key={d.slug}
                  href={`/thue-xe/${d.slug}`}
                  className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                    d.slug === district.slug
                      ? 'bg-drivo-emerald text-white'
                      : 'border border-slate-200 bg-slate-50 text-slate-700 hover:border-drivo-emerald hover:text-drivo-emerald'
                  }`}
                >
                  {d.shortName}
                </Link>
              ))}
            </div>
          </div>

          <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
            <h3 className="text-sm font-bold text-slate-900">Tìm nhanh theo dòng xe phổ biến</h3>
            <div className="mt-3 flex flex-wrap gap-2">
              {models.map((m) => (
                <Link
                  key={m.slug}
                  href={`/dong-xe/${m.slug}`}
                  className="rounded-lg border border-slate-200 bg-slate-50 px-3 py-1.5 text-xs font-semibold text-slate-700 transition hover:border-drivo-blue hover:text-drivo-blue"
                >
                  {m.name}
                </Link>
              ))}
              <Link
                href="/thue-xe-dai-han"
                className="rounded-lg border border-drivo-emerald/30 bg-drivo-emeraldSoft px-3 py-1.5 text-xs font-semibold text-drivo-emerald"
              >
                Thuê dài hạn →
              </Link>
            </div>
          </div>
        </section>
      </main>

      <SeoFooter />
    </div>
  );
}
