import type { Metadata } from 'next';
import Link from 'next/link';
import { notFound } from 'next/navigation';
import { SeoFooter, SeoHeader } from '@/components/seo/SeoHeaderFooter';
import { BilingualLegalPreview } from '@/components/legal/BilingualLegalPreview';
import { WebCheckoutClient } from '@/components/marketplace/WebCheckoutClient';
import { formatVnd } from '@/lib/format';
import { LEGAL_SLOGAN } from '@/lib/legal';
import { FALLBACK_SEO_VEHICLES, getSeoVehicleById, SITE_URL } from '@/lib/seo-catalog';
import type { CityCode } from '@/lib/types';

const CITY_DISPLAY_NAMES: Record<CityCode, string> = {
  SGN: 'TP. Hồ Chí Minh',
  HAN: 'Hà Nội',
  DAD: 'Đà Nẵng',
  CXR: 'Nha Trang',
  PQC: 'Phú Quốc',
};

export const revalidate = 300;

export function generateStaticParams() {
  return FALLBACK_SEO_VEHICLES.map((v) => ({ id: v.vehicleId }));
}

interface VehicleDetailPageProps {
  params: Promise<{ id: string }>;
}

export async function generateMetadata({ params }: VehicleDetailPageProps): Promise<Metadata> {
  const { id } = await params;
  const vehicle = await getSeoVehicleById(id);
  if (!vehicle) {
    return {
      title: 'Không tìm thấy phương tiện | Drivo',
    };
  }
  const cityLabel = CITY_DISPLAY_NAMES[vehicle.cityCode] ?? 'TP.HCM';
  return {
    title: `Thuê ${vehicle.title} tại ${vehicle.districtLabel} — ${formatVnd(vehicle.dailyAllInVnd)}/ngày | Drivo`,
    description: `Đặt trực tiếp ${vehicle.title} tại ${cityLabel} (${vehicle.districtLabel}). ${LEGAL_SLOGAN}`,
    alternates: {
      canonical: `${SITE_URL}/xe/${vehicle.vehicleId}`,
    },
    openGraph: {
      title: `${vehicle.title} — Giá All-in ${formatVnd(vehicle.dailyAllInVnd)}/ngày`,
      description: LEGAL_SLOGAN,
      url: `${SITE_URL}/xe/${vehicle.vehicleId}`,
      type: 'website',
      locale: 'vi_VN',
    },
  };
}

export default async function VehicleDetailPage({ params }: VehicleDetailPageProps) {
  const { id } = await params;
  const vehicle = await getSeoVehicleById(id);
  if (!vehicle) {
    notFound();
  }

  const cityName = CITY_DISPLAY_NAMES[vehicle.cityCode] ?? 'TP. Hồ Chí Minh';
  const layer2PerDay = Math.max(0, vehicle.dailyAllInVnd - vehicle.dailyBaseRateVnd);

  const jsonLd = {
    '@context': 'https://schema.org',
    '@type': 'Product',
    name: vehicle.title,
    category: 'AutoRental',
    description: `${vehicle.title} cho thuê tự lái tại ${vehicle.districtLabel}. ${LEGAL_SLOGAN}`,
    offers: {
      '@type': 'Offer',
      priceCurrency: 'VND',
      price: vehicle.dailyAllInVnd,
      availability: 'https://schema.org/InStock',
      url: `${SITE_URL}/xe/${vehicle.vehicleId}`,
    },
    areaServed: {
      '@type': 'City',
      name: cityName,
    },
  };

  return (
    <div className="min-h-screen bg-slate-50 text-slate-900">
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }}
      />
      <SeoHeader />

      <main className="mx-auto max-w-6xl px-4 py-8 sm:px-6 lg:px-8">
        {/* Breadcrumb */}
        <nav aria-label="Breadcrumb" className="mb-4 flex flex-wrap items-center gap-2 text-xs text-slate-500">
          <Link href="/" className="hover:text-drivo-emerald">
            Trang chủ
          </Link>
          <span>/</span>
          <Link href={`/tim-xe?city=${vehicle.cityCode}`} className="hover:text-drivo-emerald">
            Tìm xe {cityName}
          </Link>
          <span>/</span>
          <span className="font-semibold text-slate-800">{vehicle.title}</span>
        </nav>

        <div className="grid gap-8 lg:grid-cols-12">
          {/* Left 7 Columns: Vehicle Details, All-in Waterfall, BR-03, BR-04, BR-13 */}
          <div className="space-y-6 lg:col-span-7">
            <section className="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
              <div className="flex flex-wrap items-center gap-2">
                <span className="rounded-full bg-slate-900 px-3 py-1 text-xs font-bold text-white">
                  {vehicle.cityCode} • {cityName}
                </span>
                <span className="rounded-full bg-slate-100 px-3 py-1 text-xs font-semibold text-slate-700">
                  {vehicle.segment === 'LUXURY' ? 'Phân khúc Cao cấp' : 'Phân khúc Phổ thông'}
                </span>
                {vehicle.instantBookEnabled && (
                  <span className="rounded-full bg-emerald-100 px-3 py-1 text-xs font-bold text-emerald-900">
                    Instant Book • Sức khỏe lịch {vehicle.calendarHealthScore}/100
                  </span>
                )}
                {vehicle.fuelType === 'EV' && (
                  <span className="rounded-full bg-teal-100 px-3 py-1 text-xs font-bold text-teal-900">
                    Xe điện EV • {vehicle.batteryCapacityKwh} kWh
                  </span>
                )}
                {vehicle.hasTier2Keyless && (
                  <span className="rounded-full bg-indigo-100 px-3 py-1 text-xs font-bold text-indigo-900">
                    Tier-2 Keyless (4h–8h)
                  </span>
                )}
                {vehicle.isB2bVatReady && (
                  <span className="rounded-full bg-blue-100 px-3 py-1 text-xs font-bold text-blue-900">
                    B2B VAT-Ready ({vehicle.b2bSupplierType})
                  </span>
                )}
              </div>

              <h1 className="mt-3 text-2xl font-extrabold tracking-tight text-slate-950 sm:text-3xl">
                {vehicle.title}
              </h1>
              <p className="mt-1.5 text-sm text-slate-600">
                Khu vực nhận xe: <strong>{vehicle.districtLabel}</strong>
                {vehicle.isP2pBlurred &&
                  ` (làm mờ vị trí P2P ±${vehicle.blurRadiusMeters}m đến khi xác nhận đặt cọc)`}
              </p>

              {/* Spec Grid */}
              <div className="mt-5 grid grid-cols-2 gap-3 sm:grid-cols-4">
                <div className="rounded-xl bg-slate-50 p-3">
                  <div className="text-[11px] text-slate-500">Số chỗ ngồi</div>
                  <div className="mt-0.5 text-sm font-bold text-slate-900">{vehicle.seats} chỗ</div>
                </div>
                <div className="rounded-xl bg-slate-50 p-3">
                  <div className="text-[11px] text-slate-500">Hộp số (BR-01)</div>
                  <div className="mt-0.5 text-sm font-bold text-slate-900">
                    {vehicle.transmission === 'AT' ? 'Số tự động (AT)' : 'Số sàn (MT)'}
                  </div>
                </div>
                <div className="rounded-xl bg-slate-50 p-3">
                  <div className="text-[11px] text-slate-500">Nhiên liệu</div>
                  <div className="mt-0.5 text-sm font-bold text-slate-900">
                    {vehicle.fuelType === 'EV'
                      ? 'Thuần điện (EV)'
                      : vehicle.fuelType === 'DIESEL'
                        ? 'Dầu Diesel'
                        : 'Xăng'}
                  </div>
                </div>
                <div className="rounded-xl bg-slate-50 p-3">
                  <div className="text-[11px] text-slate-500">Đời xe / GPS</div>
                  <div className="mt-0.5 text-sm font-bold text-slate-900">
                    {vehicle.year} • {vehicle.hasActiveGps ? 'Có GPS' : 'Tiêu chuẩn'}
                  </div>
                </div>
              </div>

              <div className="mt-5 rounded-xl border border-emerald-200 bg-emerald-50 p-3.5 text-xs font-semibold text-emerald-950">
                {LEGAL_SLOGAN}
              </div>
            </section>

            {/* 2-Layer All-in Price Waterfall */}
            <section className="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
              <h2 className="text-base font-bold text-slate-900">
                Cấu trúc giá All-in 2 lớp minh bạch (Theo ngày)
              </h2>
              <div className="mt-4 space-y-2.5 text-sm">
                <div className="flex items-center justify-between rounded-xl bg-slate-50 px-4 py-3">
                  <div>
                    <div className="font-semibold text-slate-900">Lớp 1 — Đơn giá thuê chủ xe</div>
                    <div className="text-xs text-slate-500">
                      Giá gốc chủ xe niêm yết cho 24 giờ sử dụng tiêu chuẩn
                    </div>
                  </div>
                  <span className="font-bold text-slate-900">
                    {formatVnd(vehicle.dailyBaseRateVnd)}
                  </span>
                </div>
                <div className="flex items-center justify-between rounded-xl bg-slate-50 px-4 py-3">
                  <div>
                    <div className="font-semibold text-slate-900">
                      Lớp 2 — Phí dịch vụ nền tảng &amp; Bảo hiểm vật chất cơ bản
                    </div>
                    <div className="text-xs text-slate-500">
                      Gồm hợp đồng điện tử, định danh eKYC NFC, đối soát WORM 16+ điểm và bảo hiểm
                      theo chuyến
                    </div>
                  </div>
                  <span className="font-bold text-slate-900">{formatVnd(layer2PerDay)}</span>
                </div>
                <div className="flex items-center justify-between rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-3.5">
                  <span className="font-extrabold text-emerald-950">Giá hiển thị All-in / ngày</span>
                  <span className="text-lg font-extrabold text-drivo-emerald">
                    {formatVnd(vehicle.dailyAllInVnd)}
                  </span>
                </div>
              </div>
            </section>

            {/* EV BR-13 Compliance Section (when EV) */}
            {vehicle.fuelType === 'EV' && (
              <section className="rounded-2xl border border-teal-200 bg-teal-50/70 p-6 shadow-sm">
                <h2 className="text-base font-bold text-teal-950">
                  Quy chuẩn Xe điện EV (BR-13 — Đối soát pin ΔSoC ±3%)
                </h2>
                <div className="mt-3 grid gap-3 sm:grid-cols-3 text-xs">
                  <div className="rounded-xl bg-white p-3">
                    <div className="text-slate-500">Dung lượng pin</div>
                    <div className="mt-0.5 font-bold text-slate-900">
                      {vehicle.batteryCapacityKwh} kWh
                    </div>
                  </div>
                  <div className="rounded-xl bg-white p-3">
                    <div className="text-slate-500">Tầm hoạt động ước tính</div>
                    <div className="mt-0.5 font-bold text-slate-900">~{vehicle.evRangeKm} km</div>
                  </div>
                  <div className="rounded-xl bg-white p-3">
                    <div className="text-slate-500">Chuẩn cổng sạc</div>
                    <div className="mt-0.5 font-bold text-slate-900">
                      {vehicle.evChargingPort === 'CCS2_DC_AC'
                        ? 'CCS2 (Sạc nhanh DC + AC)'
                        : 'Type 2 AC'}
                    </div>
                  </div>
                </div>
                <p className="mt-3 text-xs leading-relaxed text-teal-950">
                  <strong>Chính sách sạc minh bạch:</strong>{' '}
                  {vehicle.ownerChargingPolicy ||
                    'Khách trả pin tương đương mức nhận (dung sai ±3% SoC theo ảnh chụp táp-lô lưu WORM); chênh lệch kWh tính theo đơn giá cấu hình động từ máy chủ.'}{' '}
                  Hệ thống không gắn nhãn khuyến mãi sạc từ bên thứ ba khi chính sách hãng có thể
                  thay đổi theo từng thời điểm.
                </p>
              </section>
            )}

            {/* BR-03 Capped Surcharges */}
            <section className="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
              <h2 className="text-base font-bold text-slate-900">
                Bảng trần phụ phí minh bạch (BR-03 — Công bố trước khi đặt)
              </h2>
              <div className="mt-3 overflow-x-auto">
                <table className="w-full text-left text-xs">
                  <thead className="border-b border-slate-200 text-slate-500">
                    <tr>
                      <th className="py-2 pr-3 font-semibold">Hạng mục phụ phí</th>
                      <th className="py-2 pr-3 font-semibold">Định mức tiêu chuẩn</th>
                      <th className="py-2 font-semibold">Trần thu tối đa</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-slate-100 text-slate-700">
                    <tr>
                      <td className="py-2.5 pr-3 font-semibold text-slate-900">Vượt giới hạn quãng đường</td>
                      <td className="py-2.5 pr-3">300 km / ngày</td>
                      <td className="py-2.5 font-semibold">3.000đ – 5.000đ / km vượt</td>
                    </tr>
                    <tr>
                      <td className="py-2.5 pr-3 font-semibold text-slate-900">Trả xe quá giờ</td>
                      <td className="py-2.5 pr-3">Ân hạn 30 phút đầu</td>
                      <td className="py-2.5 font-semibold">100.000đ / giờ (quá 4 giờ tính 1 ngày)</td>
                    </tr>
                    <tr>
                      <td className="py-2.5 pr-3 font-semibold text-slate-900">Vệ sinh / Khử mùi</td>
                      <td className="py-2.5 pr-3">Khi xe bùn đất / mùi thuốc lá</td>
                      <td className="py-2.5 font-semibold">Trần 150.000đ – 400.000đ (kèm ảnh WORM)</td>
                    </tr>
                    <tr>
                      <td className="py-2.5 pr-3 font-semibold text-slate-900">Phí cầu đường VETC / ePass</td>
                      <td className="py-2.5 pr-3">Theo thực tế sử dụng</td>
                      <td className="py-2.5 font-semibold">1:1 theo sao kê điện tử</td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </section>

            {/* BR-04 Insurance Exclusions & Deductible */}
            <section className="rounded-2xl border border-amber-200 bg-amber-50/70 p-6 shadow-sm">
              <h2 className="text-base font-bold text-amber-950">
                Bảo hiểm vật chất theo chuyến &amp; Điểm loại trừ (BR-04)
              </h2>
              <p className="mt-2 text-xs leading-relaxed text-amber-950">
                • <strong>Mức miễn thường cố định 2.000.000đ/vụ thuộc trách nhiệm khách thuê</strong>{' '}
                đối với các tổn thất vật chất thuộc phạm vi bảo hiểm theo hợp đồng điện tử.
              </p>
              <ul className="mt-2 space-y-1 text-xs text-amber-900">
                <li>
                  • Không thuộc phạm vi chi trả khi lái xe vi phạm nồng độ cồn / chất kích thích,
                  không có GPLX phù hợp hạng xe (BR-01), hoặc tự ý giao xe cho người không đăng ký
                  Người lái phụ trên hợp đồng.
                </li>
                <li>
                  • Tổn thất do ngập nước cố tình khởi động lại (thủy kích), đua xe, chở hàng cấm
                  hoặc cố ý gây hư hại không thuộc phạm vi bồi thường bảo hiểm cơ bản.
                </li>
                <li>
                  • Toàn bộ hiện trạng nhận và trả xe được đối chiếu bằng bộ ảnh 16+ điểm có băm
                  SHA-256, dấu thời gian máy chủ và lưu trữ bất biến WORM.
                </li>
              </ul>
            </section>

            {/* Bilingual Contract / 16+ pt Handover / Insurance Exclusions Preview (V2.0) */}
            <BilingualLegalPreview
              mode="SELF_DRIVE"
              vehicleTitle={vehicle.title}
              cityLabel={`${cityName} (${vehicle.cityCode})`}
            />
          </div>

          {/* Right 5 Columns: Direct Web Checkout Client */}
          <div className="lg:col-span-5">
            <div className="lg:sticky lg:top-20">
              <WebCheckoutClient vehicle={vehicle} />
            </div>
          </div>
        </div>
      </main>

      <SeoFooter />
    </div>
  );
}
