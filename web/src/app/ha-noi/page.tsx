import type { Metadata } from 'next';
import Link from 'next/link';
import { ArrowRight, Flag, MapPin, Search, ShieldCheck } from 'lucide-react';
import { SeoFooter, SeoHeader } from '@/components/seo/SeoHeaderFooter';
import { SeoVehicleCardItem } from '@/components/seo/SeoVehicleCardItem';
import { formatVnd } from '@/lib/format';
import { INSURANCE_DEDUCTIBLE_COPY, LEGAL_SLOGAN } from '@/lib/legal';
import { getSeoVehicles, HANOI_HOTSPOTS, SITE_URL } from '@/lib/seo-catalog';

export const revalidate = 300;

export const metadata: Metadata = {
  title: 'Thuê xe ô tô tự lái tại Hà Nội (HAN) — Hoàn Kiếm, Cầu Giấy, Tây Hồ, Sân bay Nội Bài',
  description: `Mở rộng thành phố thứ 2 tại Hà Nội (Wave 2 Gate 1). ${LEGAL_SLOGAN}. Đặt xe ô tô tự lái theo ngày, gói 12h bãi xe hoặc thuê tháng đơn giản tại Hà Nội.`,
  alternates: {
    canonical: '/ha-noi',
  },
  openGraph: {
    title: 'Thuê xe ô tô tự lái Hà Nội (HAN) | Drivo',
    description: `${LEGAL_SLOGAN}. Nguồn xe đã kiểm định tại Hoàn Kiếm, Cầu Giấy, Tây Hồ và Sân bay Nội Bài.`,
    url: `${SITE_URL}/ha-noi`,
    locale: 'vi_VN',
    type: 'website',
  },
};

export default async function HanoiHubPage() {
  const vehicles = await getSeoVehicles({ cityCode: 'HAN' });

  const jsonLd = {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'AutoRental',
        name: 'Drivo — Thuê xe ô tô tự lái tại Hà Nội (HAN)',
        url: `${SITE_URL}/ha-noi`,
        description: LEGAL_SLOGAN,
        currenciesAccepted: 'VND',
        areaServed: {
          '@type': 'City',
          name: 'Hà Nội',
          addressCountry: 'VN',
        },
        address: {
          '@type': 'PostalAddress',
          addressLocality: 'Hà Nội',
          addressRegion: 'Hà Nội',
          addressCountry: 'VN',
        },
      },
      {
        '@type': 'ItemList',
        name: 'Danh sách ô tô tự lái nổi bật tại Hà Nội',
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
        <nav aria-label="Breadcrumb" className="text-xs text-slate-500">
          <Link href="/" className="hover:text-drivo-emerald">
            Trang chủ Drivo
          </Link>
          <span className="mx-2">/</span>
          <span className="font-semibold text-slate-800">Hà Nội (HAN)</span>
        </nav>

        <section className="mt-4 rounded-2xl border border-slate-200 bg-white p-6 shadow-sm sm:p-8">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <span className="inline-flex items-center gap-1.5 rounded-full bg-drivo-blueSoft px-3 py-1 text-xs font-semibold text-drivo-blue">
              <Flag className="h-3.5 w-3.5" />
              <span>Thành phố thứ 2 · Kích hoạt sau Gate 1 (flag_gate1_hanoi_expansion)</span>
            </span>
            <Link
              href="/tim-xe?city=HAN"
              className="inline-flex items-center gap-1.5 rounded-xl bg-drivo-emerald px-4 py-2 text-xs font-semibold text-white hover:bg-drivo-emeraldDark"
            >
              <Search className="h-3.5 w-3.5" />
              <span>Tìm kiếm nâng cao tại Hà Nội</span>
              <ArrowRight className="h-3.5 w-3.5" />
            </Link>
          </div>

          <h1 className="mt-4 text-2xl font-extrabold tracking-tight text-slate-900 sm:text-4xl">
            Thuê xe ô tô tự lái tại Hà Nội — Hoàn Kiếm, Cầu Giấy, Tây Hồ &amp; Sân bay Nội Bài
          </h1>

          <div className="mt-5 rounded-xl border-l-4 border-drivo-emerald bg-drivo-emeraldSoft/50 p-4">
            <p className="text-sm font-semibold text-slate-900">{LEGAL_SLOGAN}</p>
            <p className="mt-1 text-xs text-slate-600">{INSURANCE_DEDUCTIBLE_COPY}</p>
          </div>

          {/* Hanoi Hotspots */}
          <div className="mt-6 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
            {HANOI_HOTSPOTS.map((spot) => (
              <div
                key={spot.slug}
                className="rounded-xl border border-slate-200 bg-slate-50 p-4 text-xs"
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="flex items-center gap-1 font-bold text-slate-900">
                    <MapPin className="h-3.5 w-3.5 text-drivo-blue" />
                    <span>{spot.shortName}</span>
                  </span>
                  <span className="font-mono font-bold text-drivo-emerald">
                    {spot.availableCount} xe
                  </span>
                </div>
                <p className="mt-1.5 leading-relaxed text-slate-600">{spot.highlight}</p>
                <div className="mt-2 font-mono font-semibold text-slate-800">
                  Từ {formatVnd(spot.minDailyAllInVnd)}/ngày
                </div>
              </div>
            ))}
          </div>
        </section>

        {/* Hanoi Vehicles */}
        <section className="mt-8">
          <div className="flex flex-wrap items-end justify-between gap-2">
            <div>
              <h2 className="text-xl font-bold text-slate-900">
                Xe ô tô tự lái sẵn sàng tại Hà Nội (HAN)
              </h2>
              <p className="mt-1 text-xs text-slate-500">
                Đối tác cứu hộ 24/7 khu vực Hà Nội &amp; vành đai, bảo hiểm vật chất theo chuyến và
                bàn giao 16+ điểm WORM.
              </p>
            </div>
            <span className="inline-flex items-center gap-1 text-xs font-medium text-drivo-emerald">
              <ShieldCheck className="h-4 w-4" />
              <span>Hỗ trợ đặt trực tiếp trên Web (/xe/[id])</span>
            </span>
          </div>

          <div className="mt-5 grid gap-5 md:grid-cols-2 lg:grid-cols-3">
            {vehicles.map((vehicle) => (
              <SeoVehicleCardItem key={vehicle.vehicleId} vehicle={vehicle} />
            ))}
          </div>
        </section>
      </main>

      <SeoFooter />
    </div>
  );
}
