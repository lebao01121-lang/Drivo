import type { Metadata } from 'next';
import type { ReactNode } from 'react';
import { LocaleProvider } from '@/components/i18n/LocaleProvider';
import { LEGAL_SLOGAN } from '@/lib/legal';
import './globals.css';

const SITE_URL = process.env.NEXT_PUBLIC_SITE_URL || 'https://drivo.vn';

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: {
    default: 'Drivo — Thuê xe ô tô tự lái, Có tài xế biển vàng & Cổng B2B trên 5 thành phố',
    template: '%s | Drivo Vietnam',
  },
  description: `Nền tảng kết nối thuê ô tô tự lái 5 thành phố (TP.HCM, Hà Nội, Đà Nẵng, Nha Trang, Phú Quốc), xe có tài xế biển vàng NĐ 158/2024 & Cổng Doanh nghiệp B2B. ${LEGAL_SLOGAN}.`,
  keywords: [
    'thuê xe tự lái TP.HCM',
    'thuê xe tự lái Hà Nội',
    'thuê xe tự lái Đà Nẵng',
    'thuê xe tự lái Nha Trang',
    'thuê xe tự lái Phú Quốc',
    'xe có tài xế biển vàng',
    'empty leg nguyên chuyến',
    'thuê xe doanh nghiệp B2B xuất hóa đơn VAT',
    'Drivo',
  ],
  alternates: {
    canonical: '/',
    languages: {
      'vi-VN': '/',
      'en-US': '/',
    },
  },
  openGraph: {
    type: 'website',
    locale: 'vi_VN',
    alternateLocale: ['en_US'],
    url: SITE_URL,
    siteName: 'Drivo',
    title: 'Drivo — 5-City Self-Drive, Yellow-Plate Chauffeur & B2B Corporate Mobility',
    description: `${LEGAL_SLOGAN}. Định danh eKYC NFC / ICAO 9303 Passport, bảo hiểm chuyến và thanh toán qua TGTT được cấp phép.`,
  },
  twitter: {
    card: 'summary_large_image',
    title: 'Drivo — 5-City Car Rental, Yellow-Plate Chauffeur & B2B Portal',
    description: LEGAL_SLOGAN,
  },
  robots: {
    index: true,
    follow: true,
  },
};

export default function RootLayout({
  children,
}: Readonly<{
  children: ReactNode;
}>) {
  return (
    <html lang="vi">
      <body className="min-h-screen font-sans text-slate-900">
        <LocaleProvider>{children}</LocaleProvider>
      </body>
    </html>
  );
}
