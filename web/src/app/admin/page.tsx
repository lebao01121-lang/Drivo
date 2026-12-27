'use client';

import Link from 'next/link';
import {
  AlertTriangle,
  ArrowRight,
  Car,
  ClipboardList,
  Fingerprint,
  Gauge,
  Landmark,
  Lock,
  Network,
  Radar,
  Scale,
  ShieldAlert,
  ShieldBan,
  ShieldCheck,
  SlidersHorizontal,
  TrendingUp,
} from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import { formatPercent, formatVnd } from '@/lib/format';
import { getConfigNumber } from '@/lib/offline-preview';
import { canAccessSection, type AdminSection } from '@/lib/rbac';

const MODULE_CARDS: Array<{
  href: string;
  section: AdminSection;
  title: string;
  subtitle: string;
  tag: string;
  icon: typeof Fingerprint;
  accentClass: string;
}> = [
  {
    href: '/admin/ekyc',
    section: 'ekyc',
    title: 'Hàng đợi hậu kiểm eKYC & GPLX',
    subtitle:
      'Kiểm tra chip NFC CCCD, điểm Liveness, định danh người bán VNeID (Luật 122/2025) và cờ hạng bằng BR-01 (AT vs MT).',
    tag: 'eKYC / BR-01',
    icon: Fingerprint,
    accentClass: 'bg-[#F2FBF7] text-[#059669]',
  },
  {
    href: '/admin/vehicles',
    section: 'vehicles',
    title: 'Duyệt hồ sơ pháp lý Xe & Sức khỏe lịch',
    subtitle:
      'Hỗ trợ xe trả góp, ủy quyền công chứng, xe công ty; nhật ký nhắc hết hạn 30/15/7 ngày, tự động ẩn đăng kiểm/TNDS & Instant Book.',
    tag: 'Fleet / BR-12',
    icon: Car,
    accentClass: 'bg-[#E0F4F8] text-[#008BA3]',
  },
  {
    href: '/admin/bookings',
    section: 'bookings',
    title: 'Đơn đặt xe (12 trạng thái) & Bảo hiểm Batch',
    subtitle:
      'Theo dõi vòng đời 12 trạng thái, hợp đồng điện tử CA và bảng cấp Bảo hiểm chuyến batch/thủ công (bảo đảm Gate 0 không chạy đơn thiếu BH).',
    tag: 'Booking / Gate 0',
    icon: ClipboardList,
    accentClass: 'bg-[#E0F4F8] text-[#008BA3]',
  },
  {
    href: '/admin/finance',
    section: 'finance',
    title: 'Sổ cái kép T+1, Đối soát TGTT & Tax Engine',
    subtitle:
      'Đối chiếu Nợ = Có kèm xuất CSV/JSON, Thu nhập chờ thanh toán / Số dư đối soát, Ký quỹ Lễ Tết, Rolling Reserve & Chứng từ NĐ 117/2025.',
    tag: 'Ledger / NĐ 117',
    icon: Landmark,
    accentClass: 'bg-[#0F2336]/10 text-[#0F2336]',
  },
  {
    href: '/admin/disputes',
    section: 'disputes',
    title: 'Dispute WORM, Phạt nguội BR-08 & SOS 24/7',
    subtitle:
      'So sánh song song Check-in/Check-out 16+ điểm, Loss of Use có trần, kháng nghị 1 lần, Trung tâm Phạt nguội & SOP OVERDUE L1–L4.',
    tag: 'WORM / SOS',
    icon: AlertTriangle,
    accentClass: 'bg-red-50 text-red-700',
  },
  {
    href: '/admin/blacklist',
    section: 'blacklist',
    title: 'Danh sách đen Nội bộ (Blacklist)',
    subtitle:
      'Cảnh báo trùng tài khoản ngân hàng nhận chi hộ, khóa tài khoản/thiết bị gian lận kèm nhật ký kiểm toán bất biến.',
    tag: 'Blacklist',
    icon: ShieldBan,
    accentClass: 'bg-rose-50 text-rose-700',
  },
  {
    href: '/admin/unit-economics',
    section: 'unit_economics',
    title: 'Unit Economics & Gate 2 Realtime',
    subtitle:
      'Theo dõi GMV, CM1 %, CM2, fine_support_loss_ratio (cảnh báo 70%, tự ngắt 80%), promo_fraud_rate & gps_l3_false_alarm_rate theo SGN & HAN.',
    tag: 'Gate 2 / V1.5',
    icon: TrendingUp,
    accentClass: 'bg-emerald-50 text-emerald-700',
  },
  {
    href: '/admin/antifraud',
    section: 'antifraud',
    title: 'Anti-Fraud Relationship Graph',
    subtitle:
      'Phát hiện cụm tự giao dịch trùng thiết bị, IP/subnet, thẻ/ngân hàng & cặp vòng tròn khách-chủ xe; duyệt hoặc thu hồi thưởng Referral.',
    tag: 'Anti-Fraud V1.5',
    icon: Network,
    accentClass: 'bg-orange-50 text-orange-700',
  },
  {
    href: '/admin/trust-score',
    section: 'trust_score',
    title: 'Quản trị Trust Score & Kháng nghị Luật 91',
    subtitle:
      'Điều phối SHADOW_MODE vs LIVE_MODE (>= 90 ngày dữ liệu), phân bố hạng S/A/B/C và hàng đợi rà soát con người theo Luật 91/2025.',
    tag: 'Luật 91 / V1.5',
    icon: Scale,
    accentClass: 'bg-[#E0F4F8] text-[#008BA3]',
  },
  {
    href: '/admin/security-gps',
    section: 'security_gps',
    title: 'Bàn An ninh GPS Đội xe (IotGateway)',
    subtitle:
      'Giám sát telemetry GPS thời gian thực, chế độ thô 15–30p vs realtime L3+, xác nhận cảnh báo giả tầng hầm/rửa xe & cấm cắt máy từ xa (BR-14).',
    tag: 'GPS / BR-14',
    icon: Radar,
    accentClass: 'bg-red-50 text-red-700',
  },
  {
    href: '/admin/security-soc',
    section: 'security_soc',
    title: 'Trung tâm An ninh SOC 24/7 (Dual-GPS)',
    subtitle:
      'Đối chiếu song song thiết bị có dây chính vs pin ẩn thứ cấp, vé sự cố L2–L4 có đếm ngược SLA < 10 phút, Acknowledge ghi ms & xuất Police Legal Pack (BR-14 cấm cắt máy).',
    tag: 'SOC 24/7 V2.0',
    icon: ShieldAlert,
    accentClass: 'bg-rose-100 text-rose-800',
  },
  {
    href: '/admin/gate3-scale',
    section: 'gate3_scale',
    title: 'Gate 3 Executive Scorecard (5 Thành phố)',
    subtitle:
      'Theo dõi KPI Gate 3 (>= 5.000 chuyến/tháng, Burn <= 2.0, >= 2 TP CM1 > 0, IoT Tier-2 >= 99,5%, SOC L4 < 10p, ML v2 >= 10.000 chuyến & Cứu hộ 24/7 5 TP).',
    tag: 'Gate 3 V2.0',
    icon: Gauge,
    accentClass: 'bg-[#0F2336]/10 text-[#0F2336]',
  },
  {
    href: '/admin/configs',
    section: 'configs',
    title: 'Tham số động system_configs & Cờ V2.0',
    subtitle:
      'Quản trị thuế suất NĐ 117, hoa hồng, Rolling Reserve, BR-02/BR-03, EV ΔSoC, Cờ Precondition V2.0 (flag_v20_*), 3 Nhịp V1.5 & SPKI Pin Rotation.',
    tag: 'V2.0 Config',
    icon: SlidersHorizontal,
    accentClass: 'bg-slate-100 text-slate-800',
  },
];

export default function AdminOverviewPage() {
  const { role, roleDef, configs, configSource, configLoading, refreshConfigs, auditLogs } =
    useAdminContext();

  const vatRate = getConfigNumber(configs, ['tax.self_drive.vat_rate', 'tax_vat_rate']);
  const pitRate = getConfigNumber(configs, ['tax.self_drive.pit_rate', 'tax_pit_rate']);
  const newReserveRate = getConfigNumber(configs, ['reserve.new_owner_rate', 'rolling_reserve_new_rate']);
  const newReserveDays = getConfigNumber(configs, ['reserve.new_owner_hold_days', 'rolling_reserve_new_days']);
  const trustedReserveRate = getConfigNumber(configs, ['reserve.trusted_owner_rate', 'rolling_reserve_trusted_rate']);
  const fineHoldVnd = getConfigNumber(configs, ['fines.deposit_hold_amount_vnd', 'fine_hold_amount_vnd']);
  const quoteTtl = getConfigNumber(configs, ['ttl.price_quote_minutes', 'quote_hold_ttl_minutes']);

  return (
    <RbacGuard section="overview">
      <div className="space-y-6">
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <span className="inline-flex items-center gap-1.5 rounded-full border border-[#00A9C6]/30 bg-[#E0F4F8] px-3 py-1 text-xs font-semibold text-[#008BA3]">
              <ShieldCheck className="h-3.5 w-3.5" />
              <span>Cổng Quản trị Vận hành Drivo — 5 Thành phố V2.0</span>
            </span>
            <h1 className="mt-2 text-2xl font-bold tracking-tight text-[#0F2336]">
              Tổng quan Vận hành &amp; Kiểm soát Tuân thủ
            </h1>
            <p className="mt-1 text-sm text-slate-600">{roleDef.description}</p>
          </div>
          <div className="rounded-xl border border-[#E2E8F0] bg-white px-4 py-2.5 text-xs shadow-sm">
            <span className="text-slate-500">Phiên làm việc hiện tại:</span>{' '}
            <strong className="text-[#0F2336]">{roleDef.operatorName}</strong>{' '}
            <span className="ml-1 rounded bg-[#E0F4F8] px-1.5 py-0.5 font-mono text-[11px] font-semibold text-[#008BA3]">
              {role}
            </span>
          </div>
        </div>

        <DataSourceBanner
          source={configSource}
          endpointLabel="/admin/system-configs"
          loading={configLoading}
          onRefresh={refreshConfigs}
        />

        {/* Dynamic system_configs snapshot */}
        <section className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div>
              <h2 className="text-sm font-bold text-slate-900">
                Ảnh chụp tham số động đang áp dụng (từ /v1/admin/system-configs)
              </h2>
              <p className="text-xs text-slate-500">
                Mọi phép tính tài chính trong Admin đọc trực tiếp từ bộ cấu hình này, không ghi cứng
                hằng số trong mã nguồn.
              </p>
            </div>
            <Link
              href="/admin/configs"
              className="text-xs font-semibold text-[#008BA3] hover:underline"
            >
              Chỉnh sửa tham số →
            </Link>
          </div>

          <dl className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <div className="rounded-xl border border-slate-200 bg-slate-50 p-3.5">
              <dt className="text-xs text-slate-500">Thuế khấu trừ NĐ 117 (GTGT + TNCN)</dt>
              <dd className="mt-1 font-mono text-lg font-bold text-slate-900">
                {formatPercent(vatRate + pitRate, 1)}
              </dd>
              <dd className="text-[11px] text-slate-500">
                GTGT {formatPercent(vatRate)} + TNCN {formatPercent(pitRate)}
              </dd>
            </div>

            <div className="rounded-xl border border-slate-200 bg-slate-50 p-3.5">
              <dt className="text-xs text-slate-500">Rolling Reserve (Mới / Uy tín)</dt>
              <dd className="mt-1 font-mono text-lg font-bold text-slate-900">
                {formatPercent(newReserveRate, 0)}/{newReserveDays}d ·{' '}
                {formatPercent(trustedReserveRate, 0)}
              </dd>
              <dd className="text-[11px] text-slate-500">
                Giải phóng định kỳ về Số dư đối soát
              </dd>
            </div>

            <div className="rounded-xl border border-slate-200 bg-slate-50 p-3.5">
              <dt className="text-xs text-slate-500">Giữ cọc phạt nguội MVP / TTL báo giá</dt>
              <dd className="mt-1 font-mono text-lg font-bold text-slate-900">
                {formatVnd(fineHoldVnd)} · {quoteTtl}p
              </dd>
              <dd className="text-[11px] text-slate-500">
                Cọc giữ tại TGTT ≤ 30 ngày (BR-08)
              </dd>
            </div>

            <div className="rounded-xl border border-slate-200 bg-slate-50 p-3.5">
              <dt className="text-xs text-slate-500">Lượt Mở xem PII (JIT) trong phiên</dt>
              <dd className="mt-1 font-mono text-lg font-bold text-slate-900">
                {auditLogs.length} bản ghi
              </dd>
              <dd className="text-[11px] text-slate-500">
                Che PII mặc định theo Luật 91/2025
              </dd>
            </div>
          </dl>
        </section>

        {/* 5 Core Operational Modules */}
        <section className="grid gap-4 md:grid-cols-2 xl:grid-cols-3">
          {MODULE_CARDS.map((card) => {
            const Icon = card.icon;
            const allowed = canAccessSection(role, card.section);
            return (
              <Link
                key={card.href}
                href={card.href}
                className={`group flex flex-col justify-between rounded-2xl border bg-white p-5 shadow-sm transition ${
                  allowed
                    ? 'border-[#E2E8F0] hover:border-[#00A9C6]/60 hover:shadow-md'
                    : 'border-slate-200/70 opacity-70'
                }`}
              >
                <div>
                  <div className="flex items-center justify-between gap-2">
                    <span
                      className={`flex h-10 w-10 items-center justify-center rounded-xl ${card.accentClass}`}
                    >
                      <Icon className="h-5 w-5" />
                    </span>
                    <span className="inline-flex items-center gap-1 rounded-full bg-[#F8FAFC] px-2.5 py-1 font-mono text-[11px] font-semibold text-slate-600 ring-1 ring-[#E2E8F0]">
                      {!allowed && <Lock className="h-3 w-3 text-slate-400" />}
                      {card.tag}
                    </span>
                  </div>
                  <h3 className="mt-4 text-base font-bold text-[#0F2336] group-hover:text-[#008BA3]">
                    {card.title}
                  </h3>
                  <p className="mt-2 text-xs leading-relaxed text-slate-600">{card.subtitle}</p>
                </div>

                <div className="mt-5 flex items-center justify-between border-t border-slate-100 pt-3 text-xs font-semibold">
                  <span className={allowed ? 'text-[#008BA3]' : 'text-slate-400'}>
                    {allowed ? 'Mở phân hệ xử lý' : 'Ngoài phạm vi RBAC hiện tại'}
                  </span>
                  <ArrowRight className="h-4 w-4 text-slate-400 transition group-hover:translate-x-0.5 group-hover:text-[#00A9C6]" />
                </div>
              </Link>
            );
          })}
        </section>
      </div>
    </RbacGuard>
  );
}
