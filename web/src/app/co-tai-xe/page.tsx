import type { Metadata } from 'next';
import { SeoFooter, SeoHeader } from '@/components/seo/SeoHeaderFooter';
import { ChauffeurBookingClient } from '@/components/transport/ChauffeurBookingClient';
import { LEGAL_SLOGAN, YELLOW_PLATE_SEPARATION_NOTE } from '@/lib/legal';
import { SITE_URL } from '@/lib/seo-catalog';

export const revalidate = 300;

export const metadata: Metadata = {
  title: 'Thuê xe Có tài xế Biển Vàng Hợp đồng (NĐ 158/2024) trên 5 Thành phố | Drivo',
  description: `${YELLOW_PLATE_SEPARATION_NOTE} ${LEGAL_SLOGAN}.`,
  alternates: {
    canonical: `${SITE_URL}/co-tai-xe`,
  },
};

export default function ChauffeurPage() {
  return (
    <div className="min-h-screen bg-slate-50 text-slate-900">
      <SeoHeader />
      <main className="mx-auto max-w-6xl px-4 py-8 sm:px-6 lg:px-8">
        <ChauffeurBookingClient />
      </main>
      <SeoFooter />
    </div>
  );
}
