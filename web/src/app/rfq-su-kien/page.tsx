import type { Metadata } from 'next';
import { SeoFooter, SeoHeader } from '@/components/seo/SeoHeaderFooter';
import { RfqEventsClient } from '@/components/transport/RfqEventsClient';
import { LEGAL_SLOGAN, YELLOW_PLATE_SEPARATION_NOTE } from '@/lib/legal';
import { SITE_URL } from '@/lib/seo-catalog';

export const revalidate = 300;

export const metadata: Metadata = {
  title: 'RFQ Sự kiện, Đám cưới & Hành trình Đa điểm — Đấu giá Đối tác Biển Vàng | Drivo',
  description: `${YELLOW_PLATE_SEPARATION_NOTE} ${LEGAL_SLOGAN}.`,
  alternates: {
    canonical: `${SITE_URL}/rfq-su-kien`,
  },
};

export default function RfqEventsPage() {
  return (
    <div className="min-h-screen bg-slate-50 text-slate-900">
      <SeoHeader />
      <main className="mx-auto max-w-6xl px-4 py-8 sm:px-6 lg:px-8">
        <RfqEventsClient />
      </main>
      <SeoFooter />
    </div>
  );
}
