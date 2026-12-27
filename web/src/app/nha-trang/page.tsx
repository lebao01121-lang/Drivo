import type { Metadata } from 'next';
import { CityHubView } from '@/components/seo/CityHubView';
import { SeoFooter, SeoHeader } from '@/components/seo/SeoHeaderFooter';
import { LEGAL_SLOGAN } from '@/lib/legal';
import {
  FIVE_CITY_HUBS,
  getSeoVehicles,
  NHATRANG_HOTSPOTS,
  SITE_URL,
} from '@/lib/seo-catalog';

export const revalidate = 300;

export const metadata: Metadata = {
  title: 'Thuê xe ô tô tự lái Nha Trang (CXR) — Sân bay Cam Ranh, Bãi Dài, Trần Phú',
  description: `Thuê ô tô tự lái & xe có tài xế biển vàng tại Nha Trang — Sân bay Cam Ranh (CXR). ${LEGAL_SLOGAN}. Hỗ trợ Empty-Leg đi Đà Lạt, Dual-GPS và cứu hộ Khánh Hòa 24/7.`,
  alternates: {
    canonical: '/nha-trang',
  },
  openGraph: {
    title: 'Thuê xe ô tô tự lái Nha Trang — Cam Ranh (CXR) | Drivo',
    description: `${LEGAL_SLOGAN}. Nguồn xe kiểm định tại Sân bay Cam Ranh, Bãi Dài và Trần Phú.`,
    url: `${SITE_URL}/nha-trang`,
    locale: 'vi_VN',
    type: 'website',
  },
};

export default async function NhaTrangHubPage() {
  const vehicles = await getSeoVehicles({ cityCode: 'CXR' });
  const city = FIVE_CITY_HUBS.find((c) => c.code === 'CXR')!;
  const otherCities = FIVE_CITY_HUBS.filter((c) => c.code !== 'CXR');

  const jsonLd = {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'AutoRental',
        name: 'Drivo — Thuê xe ô tô tự lái tại Nha Trang / Cam Ranh (CXR)',
        url: `${SITE_URL}/nha-trang`,
        description: LEGAL_SLOGAN,
        currenciesAccepted: 'VND',
        areaServed: { '@type': 'City', name: 'Nha Trang', addressCountry: 'VN' },
      },
      {
        '@type': 'ItemList',
        name: 'Danh sách ô tô tự lái tại Nha Trang',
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
        hotspots={NHATRANG_HOTSPOTS}
        vehicles={vehicles}
        otherCities={otherCities}
      />
      <SeoFooter />
    </div>
  );
}
