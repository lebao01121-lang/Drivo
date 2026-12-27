'use client';

import { FileClock, ShieldCheck, X } from 'lucide-react';
import { formatVietnamDateTime } from '@/lib/format';
import { PII_FIELD_LABELS } from '@/lib/pii';
import { useAdminContext } from './AdminProvider';

export function PiiAuditDrawer() {
  const { auditLogs, isAuditDrawerOpen, setAuditDrawerOpen } = useAdminContext();

  if (!isAuditDrawerOpen) return null;

  return (
    <div className="fixed inset-0 z-50 flex justify-end bg-[#0F2336]/55 backdrop-blur-sm">
      <aside
        aria-label="Nhật ký kiểm toán mở xem PII bất biến"
        className="flex h-full w-full max-w-md flex-col border-l border-[#E2E8F0] bg-white shadow-2xl"
      >
        <div className="flex items-center justify-between border-b border-[#E2E8F0] px-5 py-4">
          <div className="flex items-center gap-2.5">
            <span className="flex h-9 w-9 items-center justify-center rounded-xl bg-[#0F2336] text-[#00A9C6]">
              <FileClock className="h-4 w-4" />
            </span>
            <div>
              <h2 className="text-sm font-bold text-[#0F2336]">
                Nhật ký Mở xem PII (Bất biến)
              </h2>
              <p className="text-xs text-slate-500">
                Luật 91/2025/QH15 · Chỉ ghi nối tiếp (Append-Only)
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={() => setAuditDrawerOpen(false)}
            className="rounded-lg p-1.5 text-slate-400 hover:bg-[#F8FAFC] hover:text-[#0F2336]"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <div className="border-b border-[#E2E8F0] bg-[#F8FAFC] px-5 py-2.5 text-xs text-slate-600">
          Tổng số lượt mở xem PII đã ghi nhận:{' '}
          <strong className="font-mono text-[#0F2336]">{auditLogs.length}</strong>
        </div>

        <div className="flex-1 space-y-3 overflow-y-auto p-5">
          {auditLogs.length === 0 ? (
            <div className="rounded-xl border border-dashed border-[#C6EFE0] bg-[#F2FBF7] p-6 text-center">
              <ShieldCheck className="mx-auto h-8 w-8 text-[#059669]" />
              <p className="mt-2 text-sm font-semibold text-[#0F2336]">
                Chưa có lượt mở xem PII nào
              </p>
              <p className="mt-1 text-xs text-slate-600">
                Mọi trường CCCD, SĐT, tài khoản ngân hàng và biển số đều được che mặc định. Khi nhân
                sự nhấn &ldquo;Mở xem PII (JIT)&rdquo;, bản ghi kiểm toán sẽ xuất hiện tại đây và
                không thể xóa.
              </p>
            </div>
          ) : (
            auditLogs.map((entry) => (
              <div
                key={entry.auditId}
                className="rounded-xl border border-[#E2E8F0] bg-white p-3.5 shadow-sm"
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="font-mono text-[11px] font-semibold text-slate-500">
                    {entry.auditId}
                  </span>
                  <span
                    className={`rounded-full border px-2 py-0.5 text-[10px] font-semibold ${
                      entry.source === 'live'
                        ? 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]'
                        : 'border-amber-200 bg-amber-50 text-amber-800'
                    }`}
                  >
                    {entry.source === 'live' ? 'Backend Audit' : 'Offline Audit'}
                  </span>
                </div>

                <div className="mt-2 flex flex-wrap items-center gap-1.5 text-xs">
                  <span className="font-semibold text-[#0F2336]">{entry.operatorName}</span>
                  <span className="rounded bg-[#E0F4F8] px-1.5 py-0.5 font-mono text-[10px] font-semibold text-[#008BA3]">
                    {entry.operatorRole}
                  </span>
                </div>

                <div className="mt-2 grid grid-cols-2 gap-1.5 rounded-lg bg-[#F8FAFC] p-2 text-[11px]">
                  <div>
                    <span className="text-slate-500">Đối tượng:</span>{' '}
                    <span className="font-mono font-medium text-[#0F2336]">
                      {entry.entityType}:{entry.entityId}
                    </span>
                  </div>
                  <div>
                    <span className="text-slate-500">Trường:</span>{' '}
                    <span className="font-medium text-[#0F2336]">
                      {PII_FIELD_LABELS[entry.fieldName]}
                    </span>
                  </div>
                </div>

                <p className="mt-2 text-xs leading-relaxed text-slate-700">
                  <span className="font-semibold text-slate-500">Lý do: </span>
                  {entry.reason}
                </p>

                <div className="mt-2 font-mono text-[11px] text-slate-400">
                  {formatVietnamDateTime(entry.loggedAt)} (UTC+7)
                </div>
              </div>
            ))
          )}
        </div>
      </aside>
    </div>
  );
}
