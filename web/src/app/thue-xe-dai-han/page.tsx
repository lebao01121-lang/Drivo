import type { Metadata } from 'next';
import Link from 'next/link';
import { CalendarRange, CheckCircle2, FileText, ShieldCheck } from 'lucide-react';
import { LongTermLeadForm } from '@/components/seo/LongTermLeadForm';
import { SeoFooter, SeoHeader } from '@/components/seo/SeoHeaderFooter';
import { LEGAL_SLOGAN } from '@/lib/legal';
import { SITE_URL } from '@/lib/seo-catalog';

export const metadata: Metadata = {
  title: 'Tư vấn Thuê xe ô tô tự lái dài hạn (theo tháng / năm) tại TP.HCM',
  description: `Đăng ký tư vấn thuê ô tô tự lái theo tháng hoặc theo năm tại TP.HCM. ${LEGAL_SLOGAN}. Hợp đồng điện tử, bảo hiểm vật chất đầy đủ và thanh toán minh bạch qua TGTT.`,
  alternates: {
    canonical: '/thue-xe-dai-han',
  },
  openGraph: {
    title: 'Thuê xe ô tô tự lái dài hạn tại TP.HCM | Drivo',
    description: LEGAL_SLOGAN,
    url: `${SITE_URL}/thue-xe-dai-han`,
    locale: 'vi_VN',
    type: 'website',
  },
};

export default function LongTermRentalPage() {
  return (
    <div className="min-h-screen bg-slate-50 text-slate-900">
      <SeoHeader />

      <main className="mx-auto max-w-6xl px-4 py-10 sm:px-6 lg:px-8">
        <nav aria-label="Breadcrumb" className="text-xs text-slate-500">
          <Link href="/" className="hover:text-drivo-emerald">
            Trang chủ Drivo TP.HCM
          </Link>
          <span className="mx-2">/</span>
          <span className="font-semibold text-slate-800">Thuê xe tự lái dài hạn</span>
        </nav>

        <div className="mt-5 grid gap-8 lg:grid-cols-12 lg:items-start">
          {/* Left Explanation */}
          <div className="space-y-5 lg:col-span-5">
            <span className="inline-flex items-center gap-1.5 rounded-full bg-drivo-emeraldSoft px-3 py-1 text-xs font-semibold text-drivo-emerald">
              <CalendarRange className="h-3.5 w-3.5" />
              <span>Form tư vấn Thuê dài hạn · TP.HCM MVP</span>
            </span>

            <h1 className="text-2xl font-extrabold tracking-tight text-slate-900 sm:text-3xl">
              Thuê ô tô tự lái dài hạn theo tháng / năm tại TP.HCM
            </h1>

            <div className="rounded-xl border-l-4 border-drivo-emerald bg-white p-4 shadow-sm ring-1 ring-slate-200/80">
              <p className="text-sm font-semibold text-slate-900">{LEGAL_SLOGAN}</p>
            </div>

            <p className="text-sm leading-relaxed text-slate-600">
              Trong giai đoạn MVP tại TP.HCM, luồng đặt tức thời trên ứng dụng tập trung vào thuê
              ô tô tự lái theo ngày. Với nhu cầu thuê từ 1 tháng đến 12+ tháng, đội ngũ nguồn cung
              Drivo tiếp nhận hồ sơ trực tiếp để ghép xe phù hợp định mức km, lịch bảo dưỡng và
              pháp lý hóa đơn.
            </p>

            <div className="space-y-3 rounded-2xl border border-slate-200 bg-white p-5 text-xs text-slate-700 shadow-sm">
              <div className="flex items-start gap-2.5">
                <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-drivo-emerald" />
                <span>
                  <strong>Bảo dưỡng &amp; Đăng kiểm minh bạch:</strong> Theo dõi hạn đăng kiểm,
                  bảo hiểm TNDS và lịch bảo dưỡng định kỳ trên hệ thống.
                </span>
              </div>
              <div className="flex items-start gap-2.5">
                <FileText className="mt-0.5 h-4 w-4 shrink-0 text-drivo-blue" />
                <span>
                  <strong>Hóa đơn VAT rõ ràng:</strong> Nếu khách hàng cần hóa đơn GTGT, hệ thống
                  chỉ ghép với nguồn xe thuộc pháp nhân / hộ kinh doanh đủ điều kiện xuất hóa đơn.
                </span>
              </div>
              <div className="flex items-start gap-2.5">
                <ShieldCheck className="mt-0.5 h-4 w-4 shrink-0 text-drivo-emerald" />
                <span>
                  <strong>Thanh toán qua TGTT &amp; Hợp đồng điện tử:</strong> Ghi nhận bàn giao
                  16+ điểm lưu WORM và bảo hiểm vật chất cho thuê tự lái theo kỳ hợp đồng.
                </span>
              </div>
            </div>
          </div>

          {/* Right Form */}
          <div className="lg:col-span-7">
            <LongTermLeadForm />
          </div>
        </div>
      </main>

      <SeoFooter />
    </div>
  );
}
