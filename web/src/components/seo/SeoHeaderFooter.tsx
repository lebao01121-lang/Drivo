'use client';

import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { Building2, Lock, Search } from 'lucide-react';
import { DrivoLogoSvg } from '@/components/brand/DrivoBrandMark';
import { LanguageSwitcher, useLocale } from '@/components/i18n/LocaleProvider';
import { LEGAL_SLOGAN, LEGAL_SLOGAN_EN } from '@/lib/legal';

export function MarketplaceHeader() {
  const pathname = usePathname();
  const { locale, t } = useLocale();
  const isEn = locale === 'en';

  const navLinks = [
    { href: '/tim-xe', label: t.nav.searchWeb },
    { href: '/co-tai-xe', label: t.nav.chauffeur, yellowBadge: true },
    { href: '/empty-leg', label: t.nav.emptyLeg, yellowBadge: true },
    { href: '/rfq-su-kien', label: t.nav.rfqEvents },
    { href: '/thue-xe-dien', label: t.nav.evHub },
  ];

  return (
    <header className="sticky top-0 z-40 border-b border-[#E2E8F0] bg-white/95 backdrop-blur">
      <div className="mx-auto flex max-w-6xl flex-wrap items-center justify-between gap-3 px-4 py-3 sm:px-6 lg:px-8">
        <Link href="/" className="group inline-flex items-center">
          <DrivoLogoSvg size={36} showWordmark subtitle={t.brandSubtitle} />
        </Link>

        <nav
          aria-label={isEn ? 'Primary navigation' : 'Điều hướng chính'}
          className="hidden items-center gap-1.5 text-xs font-semibold text-[#0F2336] lg:flex"
        >
          {navLinks.map((item) => {
            const active = pathname === item.href || pathname.startsWith(`${item.href}/`);
            return (
              <Link
                key={item.href}
                href={item.href}
                className={`inline-flex items-center gap-1.5 rounded-full px-3 py-1.5 transition ${
                  active
                    ? 'bg-[#E0F4F8] text-[#008BA3]'
                    : 'text-[#0F2336]/80 hover:bg-[#F8FAFC] hover:text-[#008BA3]'
                }`}
              >
                {item.yellowBadge && (
                  <span className="h-2 w-2 rounded-full bg-amber-400 ring-1 ring-amber-600" />
                )}
                <span>{item.label}</span>
              </Link>
            );
          })}
        </nav>

        <div className="flex flex-wrap items-center gap-2">
          <LanguageSwitcher variant="light" />

          <Link
            href="/tim-xe"
            className="hidden items-center gap-1.5 rounded-full bg-[#00A9C6] px-3.5 py-1.5 text-xs font-bold text-white shadow-sm transition hover:bg-[#008BA3] xl:inline-flex"
          >
            <Search className="h-3.5 w-3.5" />
            <span>{isEn ? 'Book Now' : 'Đặt xe ngay'}</span>
          </Link>

          <Link
            href="/b2b"
            className="inline-flex items-center gap-1.5 rounded-full border border-[#10B981]/30 bg-[#F2FBF7] px-3 py-1.5 text-xs font-semibold text-[#059669] transition hover:bg-[#059669] hover:text-white"
          >
            <Building2 className="h-3.5 w-3.5" />
            <span>{t.nav.b2bPortal}</span>
          </Link>

          <Link
            href="/admin"
            className="inline-flex items-center gap-1.5 rounded-full border border-[#0F2336]/15 bg-[#0F2336] px-3 py-1.5 text-xs font-semibold text-white transition hover:bg-[#1B3654]"
          >
            <Lock className="h-3.5 w-3.5 text-[#00A9C6]" />
            <span>{t.nav.adminPortal}</span>
          </Link>
        </div>
      </div>

      {/* Compact Mobile Nav Strip */}
      <div className="border-t border-[#E2E8F0] bg-[#F8FAFC] px-4 py-1.5 lg:hidden">
        <div className="mx-auto flex max-w-6xl items-center gap-2 overflow-x-auto text-[11px] font-semibold text-[#0F2336]">
          {navLinks.map((item) => {
            const active = pathname === item.href || pathname.startsWith(`${item.href}/`);
            return (
              <Link
                key={item.href}
                href={item.href}
                className={`whitespace-nowrap rounded-full border px-3 py-1 transition ${
                  active
                    ? 'border-[#00A9C6] bg-[#E0F4F8] text-[#008BA3]'
                    : 'border-[#E2E8F0] bg-white text-[#0F2336] hover:border-[#00A9C6] hover:text-[#008BA3]'
                }`}
              >
                {item.label}
              </Link>
            );
          })}
        </div>
      </div>
    </header>
  );
}

/** Backward-compatible export preserving all existing MVP + V1.5 page imports */
export function SeoHeader() {
  return <MarketplaceHeader />;
}

export function SeoFooter() {
  const { locale, t } = useLocale();
  const isEn = locale === 'en';

  return (
    <footer className="border-t border-[#0F2336] bg-[#0F2336] py-12 text-slate-300">
      <div className="mx-auto max-w-6xl px-4 sm:px-6 lg:px-8">
        <div className="grid gap-8 md:grid-cols-3">
          <div>
            <Link href="/" className="inline-flex items-center">
              <DrivoLogoSvg size={32} showWordmark darkSurface />
            </Link>
            <p className="mt-3 text-xs leading-relaxed text-slate-300">
              {isEn ? LEGAL_SLOGAN_EN : LEGAL_SLOGAN}. {t.footer.about}
            </p>
            <div className="mt-4 inline-flex items-center gap-2 rounded-full border border-[#00A9C6]/35 bg-[#00A9C6]/10 px-3 py-1 text-[11px] font-semibold text-[#7CE4F4]">
              <span className="h-2 w-2 rounded-full bg-[#10B981]" />
              <span>
                {isEn
                  ? 'Transparent All-in · SBV-Licensed TGTT Custody'
                  : 'Giá All-in Minh bạch · TGTT được NHNN cấp phép'}
              </span>
            </div>
          </div>

          <div className="text-xs text-slate-300">
            <p className="font-bold tracking-wide text-white">{t.footer.exploreTitle}</p>
            <ul className="mt-3 grid grid-cols-2 gap-2">
              <li>
                <Link href="/tim-xe" className="font-semibold text-[#38D1EB] hover:underline">
                  {isEn ? 'Self-Drive (5 Cities)' : 'Tìm xe tự lái (5 TP)'}
                </Link>
              </li>
              <li>
                <Link href="/co-tai-xe" className="font-semibold text-amber-300 hover:underline">
                  {isEn ? 'Yellow-Plate Chauffeur' : 'Xe có tài xế biển vàng'}
                </Link>
              </li>
              <li>
                <Link href="/empty-leg" className="transition hover:text-[#38D1EB]">
                  {isEn ? 'Whole-Vehicle Empty-Leg' : 'Empty-Leg nguyên chuyến'}
                </Link>
              </li>
              <li>
                <Link href="/rfq-su-kien" className="transition hover:text-[#38D1EB]">
                  {isEn ? 'Event & Wedding RFQ' : 'RFQ Sự kiện / Đám cưới'}
                </Link>
              </li>
              <li>
                <Link href="/ha-noi" className="transition hover:text-[#38D1EB]">
                  {isEn ? 'Hanoi (HAN)' : 'Thuê xe Hà Nội (HAN)'}
                </Link>
              </li>
              <li>
                <Link href="/da-nang" className="transition hover:text-[#38D1EB]">
                  {isEn ? 'Da Nang (DAD)' : 'Thuê xe Đà Nẵng (DAD)'}
                </Link>
              </li>
              <li>
                <Link href="/nha-trang" className="transition hover:text-[#38D1EB]">
                  {isEn ? 'Nha Trang (CXR)' : 'Thuê xe Nha Trang (CXR)'}
                </Link>
              </li>
              <li>
                <Link href="/phu-quoc" className="transition hover:text-[#38D1EB]">
                  {isEn ? 'Phu Quoc (PQC)' : 'Thuê xe Phú Quốc (PQC)'}
                </Link>
              </li>
              <li>
                <Link href="/thue-xe-dien" className="transition hover:text-[#10B981]">
                  {isEn ? 'EV Self-Drive Hub' : 'Thuê xe điện EV'}
                </Link>
              </li>
              <li>
                <Link href="/thue-xe-dai-han" className="transition hover:text-[#38D1EB]">
                  {isEn ? 'Long-Term Rental' : 'Thuê xe dài hạn'}
                </Link>
              </li>
            </ul>
          </div>

          <div className="text-xs text-slate-300">
            <p className="font-bold tracking-wide text-white">{t.footer.complianceTitle}</p>
            <ul className="mt-3 space-y-1.5 text-slate-300/90">
              <li>
                •{' '}
                {isEn
                  ? 'Decree 158/2024/ND-CP & Law 2024 (4h/10h Yellow-Plate Transport)'
                  : 'NĐ 158/2024/NĐ-CP & Luật TTATGTĐB 2024 (Biển vàng 4h/10h)'}
              </li>
              <li>
                •{' '}
                {isEn
                  ? 'Personal Data Protection Law 91/2025/QH15 & Decree 356/2025'
                  : 'Luật Bảo vệ Dữ liệu Cá nhân 91/2025/QH15 & NĐ 356/2025'}
              </li>
              <li>
                •{' '}
                {isEn
                  ? 'Decree 117/2025 Tax Engine & B2B VAT e-Invoice (PDF/XML)'
                  : 'NĐ 117/2025/NĐ-CP (Tax Engine) & Hóa đơn GTGT B2B (PDF/XML)'}
              </li>
              <li>
                •{' '}
                {isEn
                  ? 'Decree 52/2024 TGTT Custody, PCI DSS SAQ-A & BR-14 No Engine Cut-Off'
                  : 'NĐ 52/2024 TGTT, PCI DSS SAQ-A & BR-14 Cấm cắt máy từ xa'}
              </li>
            </ul>
          </div>
        </div>

        <div className="mt-8 flex flex-wrap items-center justify-between gap-4 border-t border-white/10 pt-6 text-xs text-slate-400">
          <span>{t.footer.copyright}</span>
          <div className="flex flex-wrap items-center gap-4">
            <Link href="/sitemap.xml" className="transition hover:text-white">
              Sitemap
            </Link>
            <Link href="/b2b" className="font-semibold text-[#10B981] hover:underline">
              {t.footer.b2bLink}
            </Link>
            <Link href="/admin" className="font-semibold text-[#38D1EB] hover:underline">
              {t.footer.adminLink}
            </Link>
          </div>
        </div>
      </div>
    </footer>
  );
}
