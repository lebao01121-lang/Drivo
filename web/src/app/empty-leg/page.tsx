import type { Metadata } from 'next';
import { SeoFooter, SeoHeader } from '@/components/seo/SeoHeaderFooter';
import { EmptyLegClient } from '@/components/transport/EmptyLegClient';
import { EMPTY_LEG_WHOLE_CHARTER_NOTE, LEGAL_SLOGAN } from '@/lib/legal';
import { SITE_URL } from '@/lib/seo-catalog';

export const revalidate = 300;

export const metadata: Metadata = {
  title: 'Empty-Leg Chiều Rỗng Nguyên Xe Biển Vàng (WHOLE_VEHICLE_CHARTER_ONLY) | Drivo',
  description: `${EMPTY_LEG_WHOLE_CHARTER_NOTE} ${LEGAL_SLOGAN}.`,
  alternates: {
    canonical: `${SITE_URL}/empty-leg`,
  },
};

export default function EmptyLegPage() {
  return (
    <div className="min-h-screen bg-slate-50 text-slate-900">
      <SeoHeader />
      <main className="mx-auto max-w-6xl px-4 py-8 sm:px-6 lg:px-8">
        <EmptyLegClient />
      </main>
      <SeoFooter />
    </div>
  );
}
