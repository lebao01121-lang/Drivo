import type { Metadata } from 'next';
import { LandingClientView } from '@/components/marketplace/LandingClientView';
import { SeoFooter, SeoHeader } from '@/components/seo/SeoHeaderFooter';
import { LEGAL_SLOGAN } from '@/lib/legal';
import { getSeoDistricts, getSeoModels, SITE_URL } from '@/lib/seo-catalog';

export const revalidate = 300;

export const metadata: Metadata = {
  title: 'Thuê ô tô tự lái, Có tài xế biển vàng & Cổng B2B trên 5 thành phố | Drivo',
  description: `${LEGAL_SLOGAN}. Đặt xe ô tô tự lái 4–7 chỗ tại TP.HCM, Hà Nội, Đà Nẵng, Nha Trang, Phú Quốc, xe có tài xế biển vàng NĐ 158/2024, Empty-Leg nguyên chuyến & Cổng Doanh nghiệp B2B.`,
  alternates: {
    canonical: '/',
    languages: {
      'vi-VN': '/',
      'en-US': '/',
    },
  },
};

const AUTO_RENTAL_JSON_LD = {
  '@context': 'https://schema.org',
  '@type': 'AutoRental',
  name: 'Drivo — Nền tảng Ô tô Tự lái, Vận tải Biển vàng & B2B trên 5 Thành phố',
  url: SITE_URL,
  description: LEGAL_SLOGAN,
  currenciesAccepted: 'VND',
  paymentAccepted:
    'VietQR, VNPAY, MoMo, ZaloPay, Thẻ nội địa, Pre-auth 3DS2 & Công nợ B2B qua TGTT/Ngân hàng được NHNN cấp phép',
  priceRange: '750.000đ - 2.500.000đ / ngày',
  areaServed: [
    { '@type': 'City', name: 'Thành phố Hồ Chí Minh', addressCountry: 'VN' },
    { '@type': 'City', name: 'Hà Nội', addressCountry: 'VN' },
    { '@type': 'City', name: 'Đà Nẵng', addressCountry: 'VN' },
    { '@type': 'City', name: 'Nha Trang', addressCountry: 'VN' },
    { '@type': 'City', name: 'Phú Quốc', addressCountry: 'VN' },
  ],
  address: {
    '@type': 'PostalAddress',
    addressLocality: 'Thành phố Hồ Chí Minh',
    addressRegion: 'TP.HCM',
    addressCountry: 'VN',
  },
  serviceType:
    'Cho thuê ô tô tự lái 5 thành phố, xe có tài xế biển vàng NĐ 158/2024, Empty-Leg nguyên chuyến & Cổng B2B',
};

export default async function LandingPage() {
  const [districts, models] = await Promise.all([getSeoDistricts(), getSeoModels()]);

  return (
    <div className="min-h-screen bg-white text-[#0F2336]">
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(AUTO_RENTAL_JSON_LD) }}
      />
      <SeoHeader />
      <LandingClientView districts={districts} models={models} />
      <SeoFooter />
    </div>
  );
}
