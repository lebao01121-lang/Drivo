import type { Metadata } from 'next';
import { SeoFooter, SeoHeader } from '@/components/seo/SeoHeaderFooter';
import { MarketplaceSearchClient } from '@/components/marketplace/MarketplaceSearchClient';
import { getSeoVehicles, SITE_URL } from '@/lib/seo-catalog';
import { LEGAL_SLOGAN } from '@/lib/legal';
import type { CityCode } from '@/lib/types';

export const revalidate = 180;

export const metadata: Metadata = {
  title: 'Tìm xe tự lái 5 Thành phố (SGN, HAN, DAD, CXR, PQC) — Giá All-in 2 lớp | Drivo',
  description:
    'Tìm kiếm và đặt xe ô tô tự lái theo ngày, theo giờ 4h–8h (Tier-2 Keyless), gói 12h đội xe có nhân sự hoặc thuê tháng tại TP.HCM, Hà Nội, Đà Nẵng, Nha Trang và Phú Quốc.',
  alternates: {
    canonical: `${SITE_URL}/tim-xe`,
  },
  openGraph: {
    title: 'Tìm xe tự lái 5 Thành phố — Drivo Marketplace',
    description: LEGAL_SLOGAN,
    url: `${SITE_URL}/tim-xe`,
    type: 'website',
    locale: 'vi_VN',
  },
};

const VALID_CITIES: CityCode[] = ['SGN', 'HAN', 'DAD', 'CXR', 'PQC'];

interface SearchPageProps {
  searchParams: Promise<{ city?: string; ev?: string }>;
}

export default async function MarketplaceSearchPage({ searchParams }: SearchPageProps) {
  const params = await searchParams;
  const rawCity = params.city?.toUpperCase() as CityCode | undefined;
  const initialCity: CityCode | 'ALL' =
    rawCity && VALID_CITIES.includes(rawCity) ? rawCity : 'ALL';
  const initialEvOnly = params.ev === '1' || params.ev === 'true';

  const vehicles = await getSeoVehicles();

  return (
    <div className="min-h-screen bg-slate-50 text-slate-900">
      <SeoHeader />
      <main className="mx-auto max-w-6xl px-4 py-8 sm:px-6 lg:px-8">
        <MarketplaceSearchClient
          vehicles={vehicles}
          initialCity={initialCity}
          initialEvOnly={initialEvOnly}
          hanoiGateEnabled
        />
      </main>
      <SeoFooter />
    </div>
  );
}
