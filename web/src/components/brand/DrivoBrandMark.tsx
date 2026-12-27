import Image from 'next/image';
import type { CSSProperties } from 'react';

export interface DrivoLogoSvgProps {
  /** Icon width & height in pixels (defaults to 36). */
  size?: number;
  /** Whether to display the DRIVO wordmark beside the vector emblem. */
  showWordmark?: boolean;
  /** Invert wordmark and steering-wheel D from Deep Navy (#0F2336) to crisp white (#FFFFFF) for dark surfaces. */
  darkSurface?: boolean;
  /** Optional secondary caption shown under the wordmark. */
  subtitle?: string;
  /** Additional classes for the outer wrapper. */
  className?: string;
}

/**
 * Canonical DRIVO brand mark:
 * Left half = Electric Teal (#00A9C6) lightning bolt;
 * Right half = Deep Navy (#0F2336, or #FFFFFF on darkSurface) steering-wheel D
 * with exact transparent center hub & diagonal separation gap (matches Flutter DrivoLogoMark 1:1).
 * Pure inline SVG — zero hooks, zero external assets, SSR & Client Component safe.
 */
export function DrivoLogoSvg({
  size = 36,
  showWordmark = true,
  darkSurface = false,
  subtitle,
  className = '',
}: DrivoLogoSvgProps) {
  const wheelColor = darkSurface ? '#FFFFFF' : '#0F2336';
  const boltColor = '#00A9C6';
  const wordmarkColor = darkSurface ? 'text-white' : 'text-[#0F2336]';
  const subtitleColor = darkSurface ? 'text-slate-300' : 'text-slate-500';
  const wordmarkFontSize = Math.max(15, Math.round(size * 0.52));

  return (
    <span className={`inline-flex items-center gap-2.5 ${className}`.trim()}>
      <svg
        width={size}
        height={size}
        viewBox="0 0 100 100"
        fill="none"
        xmlns="http://www.w3.org/2000/svg"
        role="img"
        aria-label="DRIVO logo"
        className="shrink-0"
      >
        {/* 1. Left half: sharp Electric Teal (#00A9C6) lightning bolt forming left spine of D */}
        <path
          d="M 39 12 L 9 55 L 24 55 L 16 86 L 44.5 43 L 29.5 43 Z"
          fill={boltColor}
        />

        {/* 2. Right half: steering-wheel D rim + flat bottom foot trimmed along diagonal gap */}
        <path
          d="M 43.64 13.39 A 39 39 0 1 1 54 90 L 19.6 90 L 26.47 79.5 L 54 79.5 A 28.5 28.5 0 1 0 39.67 26.36 Z"
          fill={wheelColor}
        />

        {/* 3. Steering-wheel hub trimmed cleanly on the left with true transparent center cutout */}
        <path
          fillRule="evenodd"
          clipRule="evenodd"
          d="M 50.6 40.22 A 12.6 12.6 0 1 1 41.53 56.48 L 50.6 42.6 Z M 59.7 52.5 A 6.2 6.2 0 1 0 47.3 52.5 A 6.2 6.2 0 1 0 59.7 52.5 Z"
          fill={wheelColor}
        />

        {/* 4. Gently curved right steering-wheel spoke (starts outside center hole) */}
        <path
          d="M 60.2 42.4 Q 71 42.8 85 45.2 L 85 56.2 Q 70 55.4 60.4 63.6 L 60.2 58.6 A 11.8 11.8 0 0 0 60.2 42.4 Z"
          fill={wheelColor}
        />

        {/* 5. Tapered bottom vertical steering-wheel spoke (starts below center hole) */}
        <path
          d="M 47.2 59.5 Q 48.2 73.5 41 81.5 L 66 81.5 Q 58.8 73.5 59.8 59.5 Z"
          fill={wheelColor}
        />
      </svg>

      {showWordmark && (
        <span className="flex flex-col leading-none">
          <span
            className={`font-extrabold tracking-tight ${wordmarkColor}`}
            style={{ fontSize: `${wordmarkFontSize}px`, letterSpacing: '-0.02em' } as CSSProperties}
          >
            DRIVO
          </span>
          {subtitle && (
            <span className={`mt-0.5 text-[11px] font-medium leading-tight ${subtitleColor}`}>
              {subtitle}
            </span>
          )}
        </span>
      )}
    </span>
  );
}

export type DrivoHeroArtworkVariant = 'vf6' | 'vf3' | 'cx5';

export interface DrivoVehicleHeroSvgProps {
  /** Model slug, vehicle title, or explicit key ('vf6' | 'vf3' | 'cx5' | 'vf8' | 'vf9' | 'xpander' | 'carnival' | 'accent'). */
  modelKey?: string;
  /** Optional fuel type hint ('EV' routes to VinFast electric SUV photo). */
  fuelType?: string;
  /** Optional stable unique suffix (preserved for API compatibility). */
  uid?: string;
  /** Additional classes for sizing & aspect ratio. */
  className?: string;
}

export function resolveDrivoVehicleArtworkVariant(
  modelKey?: string,
  fuelType?: string,
): DrivoHeroArtworkVariant {
  const key = (modelKey ?? '').toLowerCase();
  if (
    key.includes('vf3') ||
    key.includes('vf-3') ||
    key.includes('vf 3') ||
    key.includes('mini') ||
    key.includes('yellow')
  ) {
    return 'vf3';
  }
  if (
    key.includes('vf6') ||
    key.includes('vf-6') ||
    key.includes('vf 6') ||
    key.includes('vf8') ||
    key.includes('vf-8') ||
    key.includes('vf 8') ||
    key.includes('vf9') ||
    key.includes('vf-9') ||
    key.includes('vf 9') ||
    key.includes('vf7') ||
    key.includes('vf-7') ||
    key.includes('vinfast') ||
    key.includes('electric') ||
    key === 'ev' ||
    fuelType === 'EV'
  ) {
    return 'vf6';
  }
  return 'cx5';
}

interface RealVehiclePhotoAsset {
  src: string;
  alt: string;
}

export function resolveRealVehiclePhoto(
  modelKey?: string,
  fuelType?: string,
): RealVehiclePhotoAsset {
  const key = (modelKey ?? '').toLowerCase();

  if (key.includes('vf3') || key.includes('vf-3') || key.includes('vf 3')) {
    return {
      src: '/images/vehicles/vf3_front.jpg',
      alt: 'Ảnh thực tế xe điện VinFast VF 3 Base',
    };
  }
  if (key.includes('vf9') || key.includes('vf-9') || key.includes('vf 9')) {
    return {
      src: '/images/vehicles/vf9_front.jpg',
      alt: 'Ảnh thực tế xe điện 7 chỗ VinFast VF 9 Eco',
    };
  }
  if (key.includes('vf8') || key.includes('vf-8') || key.includes('vf 8')) {
    return {
      src: '/images/vehicles/vf8_front.jpg',
      alt: 'Ảnh thực tế xe điện SUV VinFast VF 8 Eco',
    };
  }
  if (key.includes('xpander')) {
    return {
      src: '/images/vehicles/xpander_front.jpg',
      alt: 'Ảnh thực tế xe 7 chỗ Mitsubishi Xpander AT',
    };
  }
  if (key.includes('carnival')) {
    return {
      src: '/images/vehicles/carnival_front.jpg',
      alt: 'Ảnh thực tế xe 7 chỗ thương gia Kia Carnival Signature',
    };
  }
  if (key.includes('accent')) {
    return {
      src: '/images/vehicles/accent_front.jpg',
      alt: 'Ảnh thực tế xe sedan Hyundai Accent',
    };
  }
  if (
    key.includes('vf6') ||
    key.includes('vf-6') ||
    key.includes('vf 6') ||
    key.includes('vinfast') ||
    key.includes('electric') ||
    key === 'ev' ||
    fuelType === 'EV'
  ) {
    return {
      src: '/images/vehicles/vf6_front.jpg',
      alt: 'Ảnh thực tế xe điện SUV VinFast VF 6 Plus',
    };
  }
  return {
    src: '/images/vehicles/cx5_front.jpg',
    alt: 'Ảnh thực tế xe SUV Mazda CX-5 Premium',
  };
}

/**
 * Real photographic vehicle product hero component matching Flutter
 * `DrivoVehicleIllustration` / `DrivoVehicleGalleryArtwork` 1:1.
 * Serves authentic, bundled product photographs from `/public/images/vehicles/`.
 */
export function DrivoVehicleHeroSvg({
  modelKey,
  fuelType,
  className = 'h-44 w-full',
}: DrivoVehicleHeroSvgProps) {
  const photo = resolveRealVehiclePhoto(modelKey, fuelType);

  return (
    <Image
      src={photo.src}
      alt={photo.alt}
      width={960}
      height={600}
      sizes="(max-width: 768px) 100vw, (max-width: 1200px) 50vw, 33vw"
      className={`block select-none object-cover ${className}`.trim()}
    />
  );
}
