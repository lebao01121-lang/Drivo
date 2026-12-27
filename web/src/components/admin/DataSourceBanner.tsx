'use client';

import { RefreshCw, Server, WifiOff } from 'lucide-react';
import { API_BASE_URL } from '@/lib/api-client';
import type { DataSourceMode } from '@/lib/types';

interface DataSourceBannerProps {
  source: DataSourceMode;
  endpointLabel: string;
  loading?: boolean;
  onRefresh?: () => void;
}

export function DataSourceBanner({
  source,
  endpointLabel,
  loading = false,
  onRefresh,
}: DataSourceBannerProps) {
  return (
    <div
      className={`flex flex-wrap items-center justify-between gap-3 rounded-xl border px-4 py-2.5 text-xs ${
        source === 'live'
          ? 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]'
          : 'border-amber-200 bg-amber-50/90 text-amber-950'
      }`}
    >
      <div className="flex items-center gap-2">
        {source === 'live' ? (
          <Server className="h-4 w-4 shrink-0 text-[#059669]" />
        ) : (
          <WifiOff className="h-4 w-4 shrink-0 text-amber-700" />
        )}
        <div>
          <span className="font-semibold">
            {source === 'live'
              ? 'Đang kết nối Backend Live'
              : 'Chế độ Xem trước Cục bộ (Offline Preview Fallback)'}
          </span>
          <span className="mx-1.5 text-slate-400">·</span>
          <code className="font-mono text-[11px] text-[#0F2336]">
            {API_BASE_URL}
            {endpointLabel}
          </code>
        </div>
      </div>

      {onRefresh && (
        <button
          type="button"
          onClick={onRefresh}
          disabled={loading}
          className="inline-flex items-center gap-1.5 rounded-lg border border-current/25 bg-white px-2.5 py-1 text-xs font-semibold transition hover:bg-[#F8FAFC] disabled:opacity-60"
        >
          <RefreshCw className={`h-3.5 w-3.5 ${loading ? 'animate-spin' : ''}`} />
          <span>{loading ? 'Đang tải...' : 'Đồng bộ lại'}</span>
        </button>
      )}
    </div>
  );
}
