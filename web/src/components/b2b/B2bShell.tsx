'use client';

import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useState, type ReactNode } from 'react';
import {
  CalendarPlus,
  FileSpreadsheet,
  Globe,
  LayoutDashboard,
  Lock,
  Menu,
  ShieldCheck,
  Users,
  X,
} from 'lucide-react';
import { DrivoLogoSvg } from '@/components/brand/DrivoBrandMark';
import { LanguageSwitcher, useLocale } from '@/components/i18n/LocaleProvider';
import { formatVnd } from '@/lib/format';
import type { CorporateRole } from '@/lib/types';
import { useB2bContext } from './B2bProvider';

export function B2bShell({ children }: { children: ReactNode }) {
  const pathname = usePathname();
  const { locale, t } = useLocale();
  const isEn = locale === 'en';
  const { role, setRole, source, account, availableCreditVnd } = useB2bContext();
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);

  const navItems = [
    { href: '/b2b', label: t.b2b.navOverview, icon: LayoutDashboard, exact: true },
    { href: '/b2b/employees', label: t.b2b.navEmployees, icon: Users, exact: false },
    { href: '/b2b/bookings', label: t.b2b.navBookings, icon: CalendarPlus, exact: false },
    { href: '/b2b/billing', label: t.b2b.navBilling, icon: FileSpreadsheet, exact: false },
  ];

  const sidebar = (
    <div className="flex h-full flex-col bg-[#0F2336] text-slate-100">
      <div className="flex items-start justify-between gap-2 border-b border-white/10 px-4 py-4">
        <Link href="/b2b" className="min-w-0 flex-1 space-y-2">
          <DrivoLogoSvg
            size={32}
            darkSurface
            subtitle={isEn ? 'Corporate Mobility & VAT Vault' : 'Quản trị Đội xe DN & VAT'}
          />
          <div className="flex flex-wrap items-center gap-1.5">
            <span className="inline-flex items-center gap-1 rounded-full bg-[#10B981] px-2.5 py-0.5 text-[10px] font-extrabold tracking-wide text-white shadow-sm">
              <ShieldCheck className="h-3 w-3" />
              <span>VAT-Ready</span>
            </span>
            <span className="inline-flex items-center rounded-full border border-[#00A9C6]/45 bg-[#00A9C6]/20 px-2 py-0.5 text-[10px] font-bold text-[#7CE7F8]">
              B2B Portal
            </span>
          </div>
        </Link>
        <button
          type="button"
          onClick={() => setMobileMenuOpen(false)}
          className="rounded-lg p-1 text-slate-400 hover:bg-[#1B3654] hover:text-white lg:hidden"
        >
          <X className="h-5 w-5" />
        </button>
      </div>

      {/* Corporate Identity Card */}
      <div className="mx-3 mt-3 rounded-xl border border-white/10 bg-[#162D44] p-3 text-xs">
        <div className="font-bold text-white">{account.companyName}</div>
        <div className="mt-1 font-mono text-[11px] text-slate-300">
          MST: {account.taxIdMst} · {account.billingCycle}
        </div>
        <div className="mt-2 border-t border-white/10 pt-2">
          <div className="text-[10px] text-slate-300">{t.b2b.availableHeadroom}</div>
          <div className="font-mono text-sm font-extrabold text-[#10B981]">
            {formatVnd(availableCreditVnd)}
          </div>
        </div>
      </div>

      <nav aria-label="B2B Navigation" className="flex-1 space-y-1 p-3">
        {navItems.map((item) => {
          const Icon = item.icon;
          const active = item.exact
            ? pathname === item.href
            : pathname.startsWith(item.href);
          return (
            <Link
              key={item.href}
              href={item.href}
              onClick={() => setMobileMenuOpen(false)}
              className={`flex items-center gap-2.5 rounded-full px-3.5 py-2.5 text-xs font-semibold transition ${
                active
                  ? 'bg-[#00A9C6] text-white shadow-sm'
                  : 'text-slate-200 hover:bg-[#1B3654] hover:text-white'
              }`}
            >
              <Icon className="h-4 w-4 shrink-0" />
              <span>{item.label}</span>
            </Link>
          );
        })}
      </nav>

      <div className="border-t border-white/10 p-4 text-xs">
        <div className="rounded-xl border border-white/10 bg-[#162D44] p-3 text-[11px] leading-relaxed text-slate-300">
          {isEn
            ? 'All postpaid settlements route strictly via SBV-licensed TGTT / Bank reconciliation. Zero stored-value balance.'
            : 'Mọi thanh toán công nợ trả sau đối soát trực tiếp qua TGTT / Ngân hàng được NHNN cấp phép.'}
        </div>
        <div className="mt-3 grid grid-cols-2 gap-2">
          <Link
            href="/"
            className="flex items-center justify-center gap-1 rounded-lg border border-white/15 bg-[#162D44] px-2 py-2 text-[11px] font-medium text-slate-200 transition hover:border-[#00A9C6] hover:text-white"
          >
            <Globe className="h-3.5 w-3.5" />
            <span>{t.b2b.backMarketplace}</span>
          </Link>
          <Link
            href="/admin"
            className="flex items-center justify-center gap-1 rounded-lg border border-[#00A9C6]/45 bg-[#00A9C6]/15 px-2 py-2 text-[11px] font-semibold text-[#7CE7F8] transition hover:bg-[#00A9C6] hover:text-white"
          >
            <Lock className="h-3.5 w-3.5" />
            <span>{t.b2b.openAdmin}</span>
          </Link>
        </div>
      </div>
    </div>
  );

  return (
    <div className="flex min-h-screen bg-[#F8FAFC]">
      <aside className="hidden w-[272px] shrink-0 lg:block">{sidebar}</aside>

      {mobileMenuOpen && (
        <div className="fixed inset-0 z-50 flex lg:hidden">
          <div className="w-72 shrink-0">{sidebar}</div>
          <button
            type="button"
            aria-label="Close B2B navigation"
            onClick={() => setMobileMenuOpen(false)}
            className="flex-1 bg-[#0F2336]/65"
          />
        </div>
      )}

      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-30 flex flex-wrap items-center justify-between gap-3 border-b border-[#E2E8F0] bg-white px-4 py-3 sm:px-6">
          <div className="flex flex-wrap items-center gap-3">
            <button
              type="button"
              onClick={() => setMobileMenuOpen(true)}
              className="rounded-lg border border-[#E2E8F0] p-2 text-slate-600 hover:bg-[#F8FAFC] lg:hidden"
              aria-label="Open B2B menu"
            >
              <Menu className="h-4 w-4" />
            </button>

            <div className="flex items-center gap-2">
              <label htmlFor="b2b-role-select" className="text-xs font-semibold text-slate-500">
                {t.b2b.roleLabel}
              </label>
              <select
                id="b2b-role-select"
                value={role}
                onChange={(e) => setRole(e.target.value as CorporateRole)}
                className="rounded-lg border border-[#00A9C6]/35 bg-[#E0F4F8]/60 px-3 py-1.5 text-xs font-bold text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
              >
                <option value="COMPANY_ADMIN">COMPANY_ADMIN</option>
                <option value="DEPT_APPROVER">DEPT_APPROVER</option>
                <option value="AUTHORIZED_EMPLOYEE">AUTHORIZED_EMPLOYEE</option>
              </select>
            </div>

            <span className="hidden rounded-full border border-[#E2E8F0] bg-[#F8FAFC] px-2.5 py-1 font-mono text-[11px] font-semibold text-slate-600 md:inline-block">
              {account.frameworkContractCode}
            </span>
          </div>

          <div className="flex items-center gap-2.5">
            <span
              className={`hidden items-center gap-1.5 rounded-full border px-2.5 py-1 text-[11px] font-semibold sm:inline-flex ${
                source === 'live'
                  ? 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]'
                  : 'border-amber-200 bg-amber-50 text-amber-800'
              }`}
            >
              <span
                className={`h-1.5 w-1.5 rounded-full ${
                  source === 'live' ? 'bg-[#10B981]' : 'bg-amber-500'
                }`}
              />
              <span>{source === 'live' ? 'API Live' : 'Offline Preview'}</span>
            </span>

            <LanguageSwitcher variant="light" />
          </div>
        </header>

        <main className="flex-1 p-4 sm:p-6 lg:p-8">{children}</main>
      </div>
    </div>
  );
}
