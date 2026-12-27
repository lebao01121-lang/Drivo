import type { Metadata } from 'next';
import Link from 'next/link';
import { ArrowRight, BatteryCharging, Gauge, PlugZap, Search, ShieldCheck } from 'lucide-react';
import { SeoFooter, SeoHeader } from '@/components/seo/SeoHeaderFooter';
import { SeoVehicleCardItem } from '@/components/seo/SeoVehicleCardItem';
import { EV_VGREEN_COMPLIANCE_NOTE, LEGAL_SLOGAN } from '@/lib/legal';
import { getSeoVehicles, SITE_URL } from '@/lib/seo-catalog';

export const revalidate = 300;

export const metadata: Metadata = {
  title: 'Thuê xe điện EV tự lái tại TP.HCM & Hà Nội — Đối soát %SoC ±3% minh bạch',
  description: `Thuê ô tô điện EV tự lái theo ngày tại TP.HCM & Hà Nội (VinFast VF 8, VF 7...) với bộ lọc quãng đường, cổng sạc AC/DC, dung lượng pin kWh và đối soát ΔSoC ±3%. ${LEGAL_SLOGAN}.`,
  alternates: {
    canonical: '/thue-xe-dien',
  },
  openGraph: {
    title: 'Thuê xe điện EV tự lái TP.HCM & Hà Nội | Drivo',
    description: LEGAL_SLOGAN,
    url: `${SITE_URL}/thue-xe-dien`,
    locale: 'vi_VN',
    type: 'website',
  },
};

export default async function EvHubPage() {
  const evVehicles = await getSeoVehicles({ fuelType: 'EV' });

  const jsonLd = {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'AutoRental',
        name: 'Drivo — Trung tâm Thuê xe điện EV tự lái TP.HCM & Hà Nội',
        url: `${SITE_URL}/thue-xe-dien`,
        description: `${LEGAL_SLOGAN}. ${EV_VGREEN_COMPLIANCE_NOTE}`,
        currenciesAccepted: 'VND',
      },
      {
        '@type': 'ItemList',
        name: 'Danh mục ô tô điện EV tự lái nổi bật',
        numberOfItems: evVehicles.length,
        itemListElement: evVehicles.map((v, idx) => ({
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
          <span className="font-semibold text-slate-800">Thuê xe điện EV</span>
        </nav>

        <section className="mt-4 rounded-2xl border border-slate-200 bg-white p-6 shadow-sm sm:p-8">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <span className="inline-flex items-center gap-1.5 rounded-full bg-emerald-50 px-3 py-1 text-xs font-semibold text-emerald-800">
              <BatteryCharging className="h-3.5 w-3.5" />
              <span>Quy chuẩn Xe điện EV (BR-13) · OCR ảnh táp-lô %SoC / Range / ODO</span>
            </span>
            <Link
              href="/tim-xe?ev=1"
              className="inline-flex items-center gap-1.5 rounded-xl bg-drivo-emerald px-4 py-2 text-xs font-semibold text-white hover:bg-drivo-emeraldDark"
            >
              <Search className="h-3.5 w-3.5" />
              <span>Lọc EV theo Range / kWh / Cổng sạc</span>
              <ArrowRight className="h-3.5 w-3.5" />
            </Link>
          </div>

          <h1 className="mt-4 text-2xl font-extrabold tracking-tight text-slate-900 sm:text-4xl">
            Thuê xe ô tô điện EV tự lái tại TP.HCM &amp; Hà Nội
          </h1>

          <div className="mt-5 rounded-xl border-l-4 border-drivo-emerald bg-drivo-emeraldSoft/50 p-4">
            <p className="text-sm font-semibold text-slate-900">{LEGAL_SLOGAN}</p>
          </div>

          <div className="mt-5 rounded-xl border border-amber-200 bg-amber-50/80 p-4 text-xs text-amber-950">
            <strong className="block font-bold">Thông báo tuân thủ EV (BR-13):</strong>
            <p className="mt-1 leading-relaxed">{EV_VGREEN_COMPLIANCE_NOTE}</p>
          </div>

          <div className="mt-6 grid gap-4 sm:grid-cols-3 text-xs">
            <div className="rounded-xl border border-slate-200 bg-slate-50 p-4">
              <Gauge className="h-5 w-5 text-drivo-emerald" />
              <h2 className="mt-2 text-sm font-bold text-slate-900">Tầm hoạt động (Range km)</h2>
              <p className="mt-1 text-slate-600">
                Công bố rõ tầm hoạt động thực tế 300–450+ km theo dung lượng pin tiêu chuẩn kWh và
                ảnh táp-lô nhận xe.
              </p>
            </div>
            <div className="rounded-xl border border-slate-200 bg-slate-50 p-4">
              <PlugZap className="h-5 w-5 text-drivo-blue" />
              <h2 className="mt-2 text-sm font-bold text-slate-900">Chuẩn cổng sạc AC / DC</h2>
              <p className="mt-1 text-slate-600">
                Hiển thị rõ cổng sạc nhanh DC CCS2 / AC Type 2 và chính sách sạc do từng chủ xe khai
                báo minh bạch.
              </p>
            </div>
            <div className="rounded-xl border border-slate-200 bg-slate-50 p-4">
              <ShieldCheck className="h-5 w-5 text-drivo-emerald" />
              <h2 className="mt-2 text-sm font-bold text-slate-900">Công thức đối soát ΔSoC ±3%</h2>
              <p className="mt-1 text-slate-600">
                Chênh lệch pin trong biên độ ±3% không tính phí; vượt ngưỡng quy đổi theo công thức
                động <code>ΔSoC × kWh × đơn giá điện</code> từ <code>system_configs</code>.
              </p>
            </div>
          </div>
        </section>

        <section className="mt-8">
          <h2 className="text-xl font-bold text-slate-900">
            Xe điện EV sẵn sàng đặt tại TP.HCM &amp; Hà Nội ({evVehicles.length} mẫu tiêu biểu)
          </h2>
          <div className="mt-5 grid gap-5 md:grid-cols-2 lg:grid-cols-3">
            {evVehicles.map((vehicle) => (
              <SeoVehicleCardItem key={vehicle.vehicleId} vehicle={vehicle} />
            ))}
          </div>
        </section>
      </main>

      <SeoFooter />
    </div>
  );
}
