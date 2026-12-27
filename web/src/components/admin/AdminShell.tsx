'use client';

import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import { useEffect, useState, type ReactNode } from 'react';
import {
  AlertTriangle,
  Briefcase,
  Building2,
  Car,
  ClipboardList,
  FileClock,
  Fingerprint,
  Gauge,
  Globe,
  Landmark,
  LayoutDashboard,
  Loader2,
  Lock,
  LogOut,
  Menu,
  Network,
  Radar,
  Scale,
  ShieldAlert,
  ShieldBan,
  ShieldCheck,
  SlidersHorizontal,
  TicketPercent,
  TrendingUp,
  Users,
  X,
} from 'lucide-react';
import { DrivoLogoSvg } from '@/components/brand/DrivoBrandMark';
import {
  ADMIN_ROLE_DEFINITIONS,
  canAccessSection,
  type AdminRole,
  type AdminSection,
} from '@/lib/rbac';
import { useAdminContext } from './AdminProvider';
import { PiiAuditDrawer } from './PiiAuditDrawer';

interface NavItem {
  href: string;
  label: string;
  section: AdminSection;
  icon: typeof LayoutDashboard;
  badge?: string;
}

interface NavGroup {
  id: string;
  title: string;
  items: NavItem[];
}

const NAV_GROUPS: NavGroup[] = [
  {
    id: 'ops',
    title: 'Vận hành & Kiểm duyệt',
    items: [
      {
        href: '/admin',
        label: 'Tổng quan Vận hành',
        section: 'overview',
        icon: LayoutDashboard,
      },
      {
        href: '/admin/ekyc',
        label: 'Hàng đợi eKYC & VNeID',
        section: 'ekyc',
        icon: Fingerprint,
        badge: 'BR-01',
      },
      {
        href: '/admin/vehicles',
        label: 'Hồ sơ pháp lý Xe',
        section: 'vehicles',
        icon: Car,
        badge: 'BR-12',
      },
      {
        href: '/admin/bookings',
        label: 'Đơn & Bảo hiểm Batch',
        section: 'bookings',
        icon: ClipboardList,
        badge: '12 TT',
      },
    ],
  },
  {
    id: 'growth',
    title: 'Người dùng, B2B & Tăng trưởng',
    items: [
      {
        href: '/admin/users',
        label: 'Người dùng, Fleet & Nhân sự',
        section: 'users',
        icon: Users,
        badge: 'RBAC',
      },
      {
        href: '/admin/promotions',
        label: 'Khuyến mãi & CM2 Guard',
        section: 'promotions',
        icon: TicketPercent,
        badge: 'CM2',
      },
      {
        href: '/admin/b2b-transport',
        label: 'B2B VAT & Vận tải NĐ 158',
        section: 'b2b_transport',
        icon: Briefcase,
        badge: 'NĐ 158',
      },
    ],
  },
  {
    id: 'finance',
    title: 'Tài chính, Thuế & Gian lận',
    items: [
      {
        href: '/admin/finance',
        label: 'Sổ cái T+1 & Thuế NĐ 117',
        section: 'finance',
        icon: Landmark,
        badge: 'BR-05',
      },
      {
        href: '/admin/unit-economics',
        label: 'Unit Economics (Gate 2)',
        section: 'unit_economics',
        icon: TrendingUp,
        badge: 'V1.5',
      },
      {
        href: '/admin/antifraud',
        label: 'Anti-Fraud Graph',
        section: 'antifraud',
        icon: Network,
        badge: 'Graph',
      },
      {
        href: '/admin/trust-score',
        label: 'Trust Score & Luật 91',
        section: 'trust_score',
        icon: Scale,
        badge: 'Shadow',
      },
    ],
  },
  {
    id: 'soc',
    title: 'An ninh SOC & Hệ thống',
    items: [
      {
        href: '/admin/disputes',
        label: 'Tranh chấp, Phạt & SOS',
        section: 'disputes',
        icon: AlertTriangle,
        badge: '24/7',
      },
      {
        href: '/admin/blacklist',
        label: 'Blacklist Nội bộ',
        section: 'blacklist',
        icon: ShieldBan,
        badge: 'Block',
      },
      {
        href: '/admin/security-gps',
        label: 'An ninh GPS Đội xe',
        section: 'security_gps',
        icon: Radar,
        badge: 'BR-14',
      },
      {
        href: '/admin/security-soc',
        label: 'SOC 24/7 (Dual-GPS)',
        section: 'security_soc',
        icon: ShieldAlert,
        badge: 'V2.0',
      },
      {
        href: '/admin/gate3-scale',
        label: 'Gate 3 Scale (5 TP)',
        section: 'gate3_scale',
        icon: Gauge,
        badge: 'Gate 3',
      },
      {
        href: '/admin/configs',
        label: 'Cấu hình & Cờ V2.0',
        section: 'configs',
        icon: SlidersHorizontal,
        badge: 'Động',
      },
    ],
  },
];

export function AdminShell({ children }: { children: ReactNode }) {
  const pathname = usePathname();
  const router = useRouter();
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const [signingOut, setSigningOut] = useState(false);

  const {
    role,
    roleDef,
    setRole,
    configSource,
    auditLogs,
    setAuditDrawerOpen,
    isAuthenticated,
    authReady,
    session,
    signOut,
  } = useAdminContext();

  const isLoginRoute = pathname === '/admin/login' || pathname.startsWith('/admin/login/');

  useEffect(() => {
    if (!isLoginRoute && authReady && !isAuthenticated) {
      router.replace('/admin/login');
    }
  }, [authReady, isAuthenticated, isLoginRoute, router]);

  if (isLoginRoute) {
    return <>{children}</>;
  }

  if (!authReady) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-[#F4F8FA] p-6">
        <div className="w-full max-w-sm rounded-2xl border border-[#E2E8F0] bg-white p-8 text-center shadow-sm">
          <div className="flex justify-center">
            <DrivoLogoSvg size={38} subtitle="Admin Portal · V2.0" />
          </div>
          <div className="mt-6 flex items-center justify-center gap-2.5 text-sm font-semibold text-[#0F2336]">
            <Loader2 className="h-4 w-4 animate-spin text-[#00A9C6]" />
            <span>Đang xác thực phiên quản trị DRIVO...</span>
          </div>
          <p className="mt-2 text-xs text-slate-500">
            Kiểm tra phiên 2FA, phân quyền RBAC và nhật ký tuân thủ Luật 91/2025.
          </p>
        </div>
      </div>
    );
  }

  if (!isAuthenticated) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-[#F4F8FA] p-6">
        <div className="w-full max-w-md rounded-2xl border border-[#E2E8F0] bg-white p-8 text-center shadow-sm">
          <div className="flex justify-center">
            <DrivoLogoSvg size={38} subtitle="Admin Portal · V2.0" />
          </div>
          <div className="mx-auto mt-5 flex h-11 w-11 items-center justify-center rounded-xl bg-[#E0F4F8] text-[#008BA3]">
            <ShieldCheck className="h-5 w-5" />
          </div>
          <h1 className="mt-4 text-base font-bold text-[#0F2336]">
            Yêu cầu đăng nhập Quản trị 2FA
          </h1>
          <p className="mt-1.5 text-xs leading-relaxed text-slate-600">
            Đang chuyển hướng tới trang xác thực nhân sự nội bộ DRIVO (@drivo.vn). Dữ liệu vận hành
            và PII được bảo vệ cho đến khi phiên hợp lệ.
          </p>
          <div className="mt-5">
            <Link
              href="/admin/login"
              className="inline-flex items-center justify-center rounded-full bg-[#00A9C6] px-5 py-2.5 text-xs font-semibold text-white shadow-sm transition hover:bg-[#008BA3]"
            >
              Đi tới trang Đăng nhập Quản trị
            </Link>
          </div>
        </div>
      </div>
    );
  }

  async function handleSignOut() {
    if (signingOut) return;
    setSigningOut(true);
    try {
      await signOut();
    } finally {
      setSigningOut(false);
    }
  }

  const operatorEmail = session?.email ?? roleDef.operatorEmail;

  const sidebarContent = (
    <div className="flex h-full flex-col bg-[#0F2336] text-slate-100">
      <div className="flex items-start justify-between gap-2 border-b border-white/10 px-4 py-4">
        <Link href="/admin" className="min-w-0 flex-1 space-y-2">
          <DrivoLogoSvg size={32} darkSurface subtitle="Back-Office · 5 Cities V2.0" />
          <div>
            <span className="inline-flex items-center gap-1.5 rounded-full border border-[#00A9C6]/45 bg-[#00A9C6]/20 px-2.5 py-0.5 text-[10px] font-bold tracking-wide text-[#7CE7F8]">
              <span className="h-1.5 w-1.5 rounded-full bg-[#00A9C6]" />
              <span>Admin Portal</span>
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

      <nav aria-label="Điều hướng Admin Portal" className="flex-1 space-y-4 overflow-y-auto p-3">
        {NAV_GROUPS.map((group) => (
          <div key={group.id}>
            <div className="mb-1.5 px-3 text-[10px] font-bold uppercase tracking-wider text-slate-400">
              {group.title}
            </div>
            <div className="space-y-1">
              {group.items.map((item) => {
                const Icon = item.icon;
                const active =
                  item.href === '/admin'
                    ? pathname === '/admin'
                    : pathname === item.href || pathname.startsWith(`${item.href}/`);
                const allowed = canAccessSection(role, item.section);

                return (
                  <Link
                    key={item.href}
                    href={item.href}
                    onClick={() => setMobileMenuOpen(false)}
                    className={`flex items-center justify-between rounded-full px-3.5 py-2 text-xs font-medium transition ${
                      active
                        ? 'bg-[#00A9C6] text-white shadow-sm'
                        : allowed
                          ? 'text-slate-200 hover:bg-[#1B3654] hover:text-white'
                          : 'text-slate-500 hover:bg-[#142A40]'
                    }`}
                  >
                    <span className="flex min-w-0 items-center gap-2.5">
                      <Icon className="h-4 w-4 shrink-0" />
                      <span className="truncate">{item.label}</span>
                    </span>
                    {!allowed ? (
                      <Lock className="h-3.5 w-3.5 shrink-0 text-slate-500" />
                    ) : item.badge ? (
                      <span
                        className={`rounded-full px-2 py-0.5 font-mono text-[10px] font-semibold ${
                          active ? 'bg-white/20 text-white' : 'bg-[#1B3654] text-slate-200'
                        }`}
                      >
                        {item.badge}
                      </span>
                    ) : null}
                  </Link>
                );
              })}
            </div>
          </div>
        ))}
      </nav>

      <div className="border-t border-white/10 p-4 text-xs">
        <div className="rounded-xl border border-white/10 bg-[#162D44] p-3">
          <div className="flex items-center justify-between gap-2">
            <span className="truncate font-semibold text-white">{roleDef.operatorName}</span>
            <span
              className={`h-2 w-2 shrink-0 rounded-full ${
                configSource === 'live' ? 'bg-[#10B981]' : 'bg-amber-400'
              }`}
              title={configSource === 'live' ? 'Live Backend' : 'Offline Preview'}
            />
          </div>
          <p className="mt-0.5 truncate font-mono text-[11px] text-[#7CE7F8]">{operatorEmail}</p>
          <p className="mt-0.5 font-mono text-[10px] text-slate-300">
            {roleDef.operatorId} · {role}
          </p>
          <p className="mt-1.5 text-[11px] leading-relaxed text-slate-300">
            PII che mặc định. Mọi thao tác mở xem JIT được lưu dấu vết bất biến.
          </p>
          <button
            type="button"
            onClick={() => void handleSignOut()}
            disabled={signingOut}
            className="mt-2.5 flex w-full items-center justify-center gap-1.5 rounded-lg border border-white/15 bg-[#0F2336] px-2.5 py-1.5 text-[11px] font-semibold text-slate-200 transition hover:border-red-400/50 hover:bg-red-500/15 hover:text-red-200 disabled:opacity-60"
          >
            <LogOut className="h-3.5 w-3.5" />
            <span>{signingOut ? 'Đang đăng xuất...' : 'Đăng xuất'}</span>
          </button>
        </div>

        <div className="mt-3 grid grid-cols-2 gap-2">
          <Link
            href="/"
            className="flex items-center justify-center gap-1 rounded-lg border border-white/15 bg-[#162D44] px-2 py-2 text-[11px] font-medium text-slate-200 transition hover:border-[#00A9C6] hover:text-white"
          >
            <Globe className="h-3.5 w-3.5" />
            <span>Landing (/)</span>
          </Link>
          <Link
            href="/b2b"
            className="flex items-center justify-center gap-1 rounded-lg border border-[#00A9C6]/45 bg-[#00A9C6]/15 px-2 py-2 text-[11px] font-semibold text-[#7CE7F8] transition hover:bg-[#00A9C6] hover:text-white"
          >
            <Building2 className="h-3.5 w-3.5" />
            <span>Cổng B2B</span>
          </Link>
        </div>
      </div>
    </div>
  );

  return (
    <div className="flex min-h-screen bg-[#F8FAFC]">
      {/* Desktop Sidebar */}
      <aside className="hidden w-72 shrink-0 lg:block">{sidebarContent}</aside>

      {/* Mobile Sidebar */}
      {mobileMenuOpen && (
        <div className="fixed inset-0 z-50 flex lg:hidden">
          <div className="w-72 shrink-0">{sidebarContent}</div>
          <button
            type="button"
            aria-label="Đóng thanh điều hướng"
            onClick={() => setMobileMenuOpen(false)}
            className="flex-1 bg-[#0F2336]/65"
          />
        </div>
      )}

      {/* Main Content Area */}
      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-30 flex flex-wrap items-center justify-between gap-3 border-b border-[#E2E8F0] bg-white px-4 py-3 sm:px-6">
          <div className="flex items-center gap-3">
            <button
              type="button"
              onClick={() => setMobileMenuOpen(true)}
              className="rounded-lg border border-[#E2E8F0] p-2 text-slate-600 hover:bg-[#F8FAFC] lg:hidden"
              aria-label="Mở menu"
            >
              <Menu className="h-4 w-4" />
            </button>

            <div className="flex flex-wrap items-center gap-2">
              <label
                htmlFor="rbac-role-selector"
                className="text-xs font-semibold text-slate-500"
              >
                RBAC Role:
              </label>
              <select
                id="rbac-role-selector"
                value={role}
                onChange={(e) => setRole(e.target.value as AdminRole)}
                className="rounded-lg border border-[#00A9C6]/35 bg-[#E0F4F8]/60 px-3 py-1.5 text-xs font-bold text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
              >
                {(Object.keys(ADMIN_ROLE_DEFINITIONS) as AdminRole[]).map((roleKey) => (
                  <option key={roleKey} value={roleKey}>
                    {ADMIN_ROLE_DEFINITIONS[roleKey].label}
                  </option>
                ))}
              </select>
            </div>
          </div>

          <div className="flex flex-wrap items-center gap-2">
            <span
              className={`hidden items-center gap-1.5 rounded-full border px-2.5 py-1 text-[11px] font-semibold xl:inline-flex ${
                configSource === 'live'
                  ? 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]'
                  : 'border-amber-200 bg-amber-50 text-amber-800'
              }`}
            >
              <span
                className={`h-1.5 w-1.5 rounded-full ${
                  configSource === 'live' ? 'bg-[#10B981]' : 'bg-amber-500'
                }`}
              />
              <span>{configSource === 'live' ? 'API Live' : 'Offline Preview'}</span>
            </span>

            <button
              type="button"
              onClick={() => setAuditDrawerOpen(true)}
              className="inline-flex items-center gap-1.5 rounded-lg border border-[#E2E8F0] bg-white px-3 py-1.5 text-xs font-semibold text-[#0F2336] transition hover:border-[#00A9C6] hover:bg-[#E0F4F8]/50"
            >
              <FileClock className="h-3.5 w-3.5 text-[#008BA3]" />
              <span>Audit PII (JIT)</span>
              <span className="rounded-full bg-[#0F2336] px-1.5 py-0.5 font-mono text-[10px] text-white">
                {auditLogs.length}
              </span>
            </button>

            <div className="hidden items-center gap-2 rounded-lg border border-[#E2E8F0] bg-[#F8FAFC] px-2.5 py-1 text-xs md:inline-flex">
              <span className="h-2 w-2 rounded-full bg-[#10B981]" />
              <span className="font-semibold text-[#0F2336]">{roleDef.operatorName}</span>
              <span className="font-mono text-[11px] text-slate-500">{operatorEmail}</span>
            </div>

            <button
              type="button"
              onClick={() => void handleSignOut()}
              disabled={signingOut}
              className="inline-flex items-center gap-1.5 rounded-lg border border-[#E2E8F0] bg-white px-3 py-1.5 text-xs font-semibold text-[#0F2336] transition hover:border-red-300 hover:bg-red-50 hover:text-red-700 disabled:opacity-60"
            >
              <LogOut className="h-3.5 w-3.5" />
              <span>{signingOut ? 'Đang thoát...' : 'Đăng xuất'}</span>
            </button>
          </div>
        </header>

        <main className="flex-1 p-4 sm:p-6 lg:p-8">{children}</main>
      </div>

      <PiiAuditDrawer />
    </div>
  );
}
