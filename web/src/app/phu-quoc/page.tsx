import type { Metadata } from 'next';
import { CityHubView } from '@/components/seo/CityHubView';
import { SeoFooter, SeoHeader } from '@/components/seo/SeoHeaderFooter';
import { LEGAL_SLOGAN } from '@/lib/legal';
import {
  FIVE_CITY_HUBS,
  getSeoVehicles,
  PHUQUOC_HOTSPOTS,
  SITE_URL,
} from '@/lib/seo-catalog';

export const revalidate = 300;

export const metadata: Metadata = {
  title: 'Thuê xe ô tô tự lái Phú Quốc (PQC) — Sân bay PQC, Dương Đông, An Thới',
  description: `Thuê ô tô tự lái, xe điện EV & xe có tài xế biển vàng tại Phú Quốc (PQC). ${LEGAL_SLOGAN}. Hỗ trợ khách quốc tế ICAO 9303 e-Passport + IDP Vienna 1968 và cứu hộ Đảo Ngọc 24/7.`,
  alternates: {
    canonical: '/phu-quoc',
  },
  openGraph: {
    title: 'Thuê xe ô tô tự lái Phú Quốc (PQC) | Drivo',
    description: `${LEGAL_SLOGAN}. Giao xe tại Sân bay Phú Quốc, Dương Đông và An Thới.`,
    url: `${SITE_URL}/phu-quoc`,
    locale: 'vi_VN',
    type: 'website',
  },
};

export default async function PhuQuocHubPage() {
  const vehicles = await getSeoVehicles({ cityCode: 'PQC' });
  const city = FIVE_CITY_HUBS.find((c) => c.code === 'PQC')!;
  const otherCities = FIVE_CITY_HUBS.filter((c) => c.code !== 'PQC');

  const jsonLd = {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'AutoRental',
        name: 'Drivo — Thuê xe ô tô tự lái tại Phú Quốc (PQC)',
        url: `${SITE_URL}/phu-quoc`,
        description: LEGAL_SLOGAN,
        currenciesAccepted: 'VND',
        areaServed: { '@type': 'City', name: 'Phú Quốc', addressCountry: 'VN' },
      },
      {
        '@type': 'ItemList',
        name: 'Danh sách ô tô tự lái tại Phú Quốc',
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
        hotspots={PHUQUOC_HOTSPOTS}
        vehicles={vehicles}
        otherCities={otherCities}
      />
      <SeoFooter />
    </div>
  );
}
