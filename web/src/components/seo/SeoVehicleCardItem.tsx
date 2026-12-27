import Link from 'next/link';
import {
  ArrowRight,
  BadgeCheck,
  BatteryCharging,
  MapPin,
  ShieldCheck,
  Smartphone,
  Sparkles,
  Zap,
} from 'lucide-react';
import { DrivoVehicleHeroSvg } from '@/components/brand/DrivoBrandMark';
import { formatVnd } from '@/lib/format';
import { buildAppDeepLink } from '@/lib/seo-catalog';
import type { SeoVehicleCard } from '@/lib/types';

export function SeoVehicleCardItem({ vehicle }: { vehicle: SeoVehicleCard }) {
  const appDeepLink = buildAppDeepLink(`vehicle/${vehicle.vehicleId}`);
  const zeroDepositEligible = Boolean(vehicle.hasActiveGps && vehicle.zeroDepositOptIn);

  return (
    <article className="group/card flex flex-col justify-between overflow-hidden rounded-2xl border border-[#E2E8F0] bg-white shadow-sm transition hover:border-[#00A9C6]/60 hover:shadow-md">
      <div>
        {/* Top Hero Vector Artwork Band */}
        <Link
          href={`/xe/${vehicle.vehicleId}`}
          className="relative block overflow-hidden border-b border-[#E2E8F0] bg-[#E4F5F8]"
        >
          <DrivoVehicleHeroSvg
            modelKey={vehicle.modelSlug || vehicle.title}
            fuelType={vehicle.fuelType}
            uid={vehicle.vehicleId}
            className="h-44 w-full transition duration-300 group-hover/card:scale-[1.02]"
          />

          {/* Top-left EV & Zero Cọc badges */}
          <div className="pointer-events-none absolute left-3 top-3 flex flex-wrap items-center gap-1.5">
            {vehicle.fuelType === 'EV' && (
              <span className="inline-flex items-center gap-1 rounded-full bg-[#DCFCE7] px-2.5 py-0.5 text-[10px] font-bold text-[#047857] shadow-sm ring-1 ring-[#047857]/15">
                <BatteryCharging className="h-3 w-3" />
                <span>
                  EV {vehicle.batteryCapacityKwh ?? 87.7} kWh · {vehicle.evRangeKm ?? 420} km
                </span>
              </span>
            )}
            {zeroDepositEligible && (
              <span className="inline-flex items-center gap-1 rounded-full bg-[#FEF3C7] px-2.5 py-0.5 text-[10px] font-bold text-[#92400E] shadow-sm ring-1 ring-[#92400E]/15">
                <Sparkles className="h-3 w-3" />
                <span>Zero Cọc</span>
              </span>
            )}
          </div>

          {/* Top-right Instant Book badge */}
          {vehicle.instantBookEnabled && (
            <div className="pointer-events-none absolute right-3 top-3">
              <span className="inline-flex items-center gap-1 rounded-full bg-[#0F2336]/90 px-2.5 py-0.5 text-[10px] font-bold text-white shadow-sm backdrop-blur-sm">
                <Zap className="h-3 w-3 text-[#00A9C6]" />
                <span>Instant Book · {vehicle.calendarHealthScore}/100</span>
              </span>
            </div>
          )}

          {/* Bottom-left District location pill */}
          <div className="pointer-events-none absolute bottom-2.5 left-3">
            <span className="inline-flex items-center gap-1 rounded-full bg-white/95 px-2.5 py-0.5 text-[11px] font-semibold text-[#0F2336] shadow-sm ring-1 ring-[#E2E8F0]">
              <MapPin className="h-3 w-3 text-[#00A9C6]" />
              <span>{vehicle.districtLabel}</span>
            </span>
          </div>
        </Link>

        {/* Card Content Body */}
        <div className="p-5 pb-4">
          <div className="flex items-start justify-between gap-2">
            <Link href={`/xe/${vehicle.vehicleId}`} className="group block flex-1">
              <h3 className="text-base font-bold leading-snug text-[#0F2336] transition group-hover:text-[#008BA3]">
                {vehicle.title}
              </h3>
            </Link>
            <span
              title="Chủ xe đã định danh VNeID"
              className="inline-flex shrink-0 items-center gap-1 rounded-full bg-[#F2FBF7] px-2 py-0.5 text-[10px] font-bold text-[#059669] ring-1 ring-[#10B981]/25"
            >
              <BadgeCheck className="h-3.5 w-3.5 text-[#10B981]" />
              <span>VNeID</span>
            </span>
          </div>

          <p className="mt-1.5 text-xs text-slate-600">
            {vehicle.seats} chỗ · Hộp số {vehicle.transmission} · {vehicle.fuelType}
            {vehicle.package12hAllInVnd ? ' · Có gói 12h bãi xe' : ''}
            {vehicle.deliveryAvailable ? ' · Giao tận nơi' : ''}
          </p>

          {/* 2-Layer All-in Pricing Box */}
          <div className="mt-4 rounded-xl border border-[#00A9C6]/25 bg-[#E4F5F8]/55 p-3.5">
            <div className="flex items-baseline justify-between gap-2">
              <span className="text-[11px] font-bold uppercase tracking-wide text-[#008BA3]">
                Giá/ngày All-in
              </span>
              <span className="font-mono text-lg font-extrabold text-[#008BA3]">
                {formatVnd(vehicle.dailyAllInVnd)}
              </span>
            </div>
            <div className="mt-1.5 flex items-center justify-between text-xs text-[#0F2336]">
              <span>Tổng chuyến {vehicle.standardDays} ngày (gồm phí sàn &amp; BH)</span>
              <strong className="font-mono font-bold text-[#0F2336]">
                {formatVnd(vehicle.standardTripTotalVnd)}
              </strong>
            </div>
            <div className="mt-1 flex items-center justify-between text-[11px] text-slate-600">
              <span>Cọc TGTT / Pre-auth thẻ ≤ 7 ngày</span>
              <span className="font-mono font-semibold text-[#0F2336]">
                {formatVnd(vehicle.preAuthHoldMinVnd)} – {formatVnd(vehicle.securityDepositVnd)}
              </span>
            </div>
          </div>

          {vehicle.isP2pBlurred && (
            <p className="mt-2.5 flex items-center gap-1.5 text-[11px] text-slate-600">
              <ShieldCheck className="h-3.5 w-3.5 shrink-0 text-[#10B981]" />
              <span>
                Vị trí xe cá nhân P2P được làm mờ vùng ~{vehicle.blurRadiusMeters}m trước khi đặt
                cọc.
              </span>
            </p>
          )}
        </div>
      </div>

      {/* Direct Web Checkout + App Deep Link */}
      <div className="mt-auto flex flex-col gap-2.5 border-t border-[#E2E8F0] bg-[#F8FAFC]/60 px-5 py-3.5">
        <Link
          href={`/xe/${vehicle.vehicleId}`}
          className="drivo-cta-gradient inline-flex w-full items-center justify-center gap-1.5 rounded-full px-4 py-2.5 text-xs font-bold text-white shadow-sm"
        >
          <span>Xem chi tiết &amp; Đặt trên Web</span>
          <ArrowRight className="h-3.5 w-3.5" />
        </Link>
        <div className="flex items-center justify-between text-[11px] text-slate-600">
          <a
            href={appDeepLink}
            className="inline-flex items-center gap-1 font-semibold text-[#008BA3] hover:underline"
          >
            <Smartphone className="h-3 w-3" />
            <span>Mở trên App (drivo://)</span>
          </a>
          <Link
            href={`/dong-xe/${vehicle.modelSlug}`}
            className="font-semibold text-[#0F2336] transition hover:text-[#008BA3]"
          >
            Xem dòng xe →
          </Link>
        </div>
      </div>
    </article>
  );
}
