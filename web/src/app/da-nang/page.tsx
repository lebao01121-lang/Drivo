import type { Metadata } from 'next';
import { CityHubView } from '@/components/seo/CityHubView';
import { SeoFooter, SeoHeader } from '@/components/seo/SeoHeaderFooter';
import { LEGAL_SLOGAN } from '@/lib/legal';
import {
  DANANG_HOTSPOTS,
  FIVE_CITY_HUBS,
  getSeoVehicles,
  SITE_URL,
} from '@/lib/seo-catalog';

export const revalidate = 300;

export const metadata: Metadata = {
  title: 'Thuê xe ô tô tự lái Đà Nẵng (DAD) — Sân bay DAD, Hải Châu, Mỹ Khê, Hội An',
  description: `Thuê ô tô tự lái & xe có tài xế biển vàng tại Đà Nẵng (DAD). ${LEGAL_SLOGAN}. Hỗ trợ khách quốc tế ICAO 9303 Passport, Tier-2 Keyless và cứu hộ 24/7 Đà Nẵng — Hội An.`,
  alternates: {
    canonical: '/da-nang',
  },
  openGraph: {
    title: 'Thuê xe ô tô tự lái Đà Nẵng (DAD) | Drivo',
    description: `${LEGAL_SLOGAN}. Nguồn xe kiểm định tại Sân bay Đà Nẵng, Hải Châu và Biển Mỹ Khê.`,
    url: `${SITE_URL}/da-nang`,
    locale: 'vi_VN',
    type: 'website',
  },
};

export default async function DaNangHubPage() {
  const vehicles = await getSeoVehicles({ cityCode: 'DAD' });
  const city = FIVE_CITY_HUBS.find((c) => c.code === 'DAD')!;
  const otherCities = FIVE_CITY_HUBS.filter((c) => c.code !== 'DAD');

  const jsonLd = {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'AutoRental',
        name: 'Drivo — Thuê xe ô tô tự lái tại Đà Nẵng (DAD)',
        url: `${SITE_URL}/da-nang`,
        description: LEGAL_SLOGAN,
        currenciesAccepted: 'VND',
        areaServed: { '@type': 'City', name: 'Đà Nẵng', addressCountry: 'VN' },
      },
      {
        '@type': 'ItemList',
        name: 'Danh sách ô tô tự lái tại Đà Nẵng',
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
      <CityHubView
        city={city}
        hotspots={DANANG_HOTSPOTS}
        vehicles={vehicles}
        otherCities={otherCities}
      />
      <SeoFooter />
    </div>
  );
}
