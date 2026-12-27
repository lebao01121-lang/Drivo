'use client';

import { useEffect, useState } from 'react';
import { Clock, Eye, EyeOff, Lock, ShieldAlert, X } from 'lucide-react';
import { requestJitPiiReveal } from '@/lib/api-client';
import { getConfigNumber } from '@/lib/offline-preview';
import {
  PII_FIELD_LABELS,
  type OpenApiPiiEntityType,
  type OpenApiPiiReasonCode,
  type PiiFieldType,
} from '@/lib/pii';
import { canRevealScope, type PiiRbacScope } from '@/lib/rbac';
import { useAdminContext } from './AdminProvider';

const REASON_OPTIONS: ReadonlyArray<{ code: OpenApiPiiReasonCode; label: string }> = [
  {
    code: 'EKYC_MANUAL_REVIEW',
    label: 'Hậu kiểm eKYC NFC / đối chiếu GPLX & giấy tờ xe (BR-01)',
  },
  {
    code: 'TAX_AUDIT',
    label: 'Đối soát tài khoản chi hộ T+1 & MST thuế NĐ 117/2025',
  },
  {
    code: 'DISPUTE_INVESTIGATION',
    label: 'Xử lý tranh chấp WORM 16+ điểm / Phạt nguội BR-08',
  },
  {
    code: 'SOS_EMERGENCY_CALL',
    label: 'Liên hệ khẩn cấp SOS / OVERDUE 24/7',
  },
  {
    code: 'POLICE_LEGAL_PACK',
    label: 'Lập hồ sơ pháp lý phối hợp Cơ quan Công an / Bảo hiểm',
  },
  {
    code: 'ANTIFRAUD_REVIEW',
    label: 'Điều tra chống gian lận / trùng tài khoản ngân hàng',
  },
];

interface JitPiiFieldProps {
  maskedValue: string;
  entityType: OpenApiPiiEntityType;
  entityId: string;
  fieldName: PiiFieldType;
  rbacScope: PiiRbacScope;
  compact?: boolean;
}

export function JitPiiField({
  maskedValue,
  entityType,
  entityId,
  fieldName,
  rbacScope,
  compact = false,
}: JitPiiFieldProps) {
  const { role, roleDef, configs, appendAuditLog } = useAdminContext();
  const piiRevealTtlSeconds = getConfigNumber(configs, ['ttl.pii_reveal_seconds'], 120);
  const [modalOpen, setModalOpen] = useState(false);
  const [reasonCode, setReasonCode] = useState<OpenApiPiiReasonCode>('EKYC_MANUAL_REVIEW');
  const [reasonDetail, setReasonDetail] = useState('');
  const [ticketRef, setTicketRef] = useState('');
  const [formError, setFormError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  const [revealedValue, setRevealedValue] = useState<string | null>(null);
  const [secondsLeft, setSecondsLeft] = useState<number>(0);
  const [lastAuditId, setLastAuditId] = useState<string | null>(null);

  const allowed = canRevealScope(role, rbacScope);

  useEffect(() => {
    if (secondsLeft <= 0) {
      setRevealedValue(null);
      return;
    }
    const timer = setInterval(() => {
      setSecondsLeft((prev) => {
        if (prev <= 1) {
          setRevealedValue(null);
          return 0;
        }
        return prev - 1;
      });
    }, 1000);
    return () => clearInterval(timer);
  }, [secondsLeft]);

  // Auto re-mask if operator switches RBAC role
  useEffect(() => {
    setRevealedValue(null);
    setSecondsLeft(0);
  }, [role]);

  async function handleConfirmReveal(e: React.FormEvent) {
    e.preventDefault();
    const trimmedTicket = ticketRef.trim();
    const trimmed = reasonDetail.trim();
    if (trimmedTicket.length < 3) {
      setFormError('Vui lòng nhập Mã Ticket / Vụ việc bắt buộc tối thiểu 3 ký tự (VD: TKT-2026-4412).');
      return;
    }
    if (trimmed.length < 10) {
      setFormError('Vui lòng nhập lý do nghiệp vụ chi tiết tối thiểu 10 ký tự.');
      return;
    }

    const selectedOption =
      REASON_OPTIONS.find((opt) => opt.code === reasonCode) ?? REASON_OPTIONS[0];
    const reasonCategoryLabel = selectedOption?.label ?? reasonCode;

    setSubmitting(true);
    setFormError(null);

    const res = await requestJitPiiReveal(
      {
        entityType,
        entityId,
        fieldName,
        reasonCode,
        reasonCategory: reasonCategoryLabel,
        reasonDetail: trimmed,
        ticketId: trimmedTicket,
        ticketRef: trimmedTicket,
        operatorRole: role,
        operatorId: roleDef.operatorId,
        operatorName: roleDef.operatorName,
      },
      piiRevealTtlSeconds,
    );

    const formattedReason = `[${reasonCode}] (${trimmedTicket}) ${trimmed}`;

    appendAuditLog({
      auditId: res.data.auditId,
      operatorId: roleDef.operatorId,
      operatorName: roleDef.operatorName,
      operatorRole: role,
      entityType,
      entityId,
      fieldName,
      reasonCode: res.data.reasonCode,
      ticketId: res.data.ticketId,
      reason: formattedReason,
      loggedAt: res.data.loggedAt,
      source: res.source,
    });

    setRevealedValue(res.data.revealedValue);
    setSecondsLeft(res.data.expiresInSeconds);
    setLastAuditId(res.data.auditId);
    setSubmitting(false);
    setModalOpen(false);
    setReasonDetail('');
    setTicketRef('');
  }

  return (
    <span className="inline-flex flex-wrap items-center gap-1.5">
      {revealedValue ? (
        <span className="inline-flex items-center gap-1.5 rounded-md border border-amber-300 bg-amber-50 px-2 py-0.5 font-mono text-xs font-semibold text-amber-950">
          <span>{revealedValue}</span>
          <span
            className="inline-flex items-center gap-0.5 rounded bg-amber-200/80 px-1 py-0.5 text-[10px] font-bold text-amber-900"
            title={`Audit ID: ${lastAuditId ?? 'N/A'}`}
          >
            <Clock className="h-2.5 w-2.5" />
            {secondsLeft}s
          </span>
          <button
            type="button"
            onClick={() => {
              setRevealedValue(null);
              setSecondsLeft(0);
            }}
            className="inline-flex items-center rounded p-0.5 text-amber-800 hover:bg-amber-200"
            title="Ẩn lại ngay"
          >
            <EyeOff className="h-3 w-3" />
          </button>
        </span>
      ) : (
        <>
          <span className="inline-flex items-center gap-1 rounded-md border border-[#E2E8F0] bg-[#F8FAFC] px-2 py-0.5 font-mono text-xs font-medium text-[#0F2336]">
            <Lock className="h-3 w-3 text-slate-400" />
            <span>{maskedValue}</span>
          </span>
          {allowed ? (
            <button
              type="button"
              onClick={() => {
                setFormError(null);
                setModalOpen(true);
              }}
              className={`inline-flex items-center gap-1 rounded-md border border-[#00A9C6]/35 bg-[#E0F4F8] font-semibold text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white ${
                compact ? 'px-1.5 py-0.5 text-[11px]' : 'px-2 py-0.5 text-xs'
              }`}
            >
              <Eye className="h-3 w-3" />
              <span>Mở xem PII (JIT)</span>
            </button>
          ) : (
            <span
              className="inline-flex items-center rounded bg-slate-100 px-1.5 py-0.5 text-[10px] font-medium text-slate-400"
              title="Vai trò RBAC hiện tại không có quyền mở xem PII trường này"
            >
              Khóa RBAC
            </span>
          )}
        </>
      )}

      {/* JIT PII Reason Dialog */}
      {modalOpen && (
        <div
          role="dialog"
          aria-modal="true"
          aria-labelledby={`jit-title-${entityId}-${fieldName}`}
          className="fixed inset-0 z-50 flex items-center justify-center bg-[#0F2336]/65 p-4 backdrop-blur-sm"
        >
          <div className="w-full max-w-lg rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-2xl">
            <div className="flex items-start justify-between gap-4">
              <div className="flex items-center gap-2.5">
                <span className="flex h-10 w-10 items-center justify-center rounded-xl bg-amber-100 text-amber-800">
                  <ShieldAlert className="h-5 w-5" />
                </span>
                <div>
                  <h3
                    id={`jit-title-${entityId}-${fieldName}`}
                    className="text-base font-bold text-[#0F2336]"
                  >
                    Yêu cầu Mở xem PII Tạm thời (JIT)
                  </h3>
                  <p className="text-xs text-slate-500">
                    Tuân thủ Luật BVDLCN 91/2025/QH15 — Ghi nhật ký bất biến
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setModalOpen(false)}
                className="rounded-lg p-1.5 text-slate-400 hover:bg-[#F8FAFC] hover:text-[#0F2336]"
              >
                <X className="h-4 w-4" />
              </button>
            </div>

            <div className="mt-4 rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-3.5 text-xs text-slate-700">
              <div className="grid grid-cols-2 gap-2">
                <div>
                  <span className="text-slate-500">Trường dữ liệu:</span>{' '}
                  <strong className="text-[#0F2336]">{PII_FIELD_LABELS[fieldName]}</strong>
                </div>
                <div>
                  <span className="text-slate-500">Đối tượng:</span>{' '}
                  <strong className="font-mono text-[#0F2336]">
                    {entityType}:{entityId}
                  </strong>
                </div>
                <div>
                  <span className="text-slate-500">Nhân sự thao tác:</span>{' '}
                  <strong>{roleDef.operatorName}</strong>
                </div>
                <div>
                  <span className="text-slate-500">Vai trò RBAC:</span>{' '}
                  <strong className="font-mono">{role}</strong>
                </div>
              </div>
            </div>

            <form onSubmit={handleConfirmReveal} className="mt-4 space-y-4">
              <div>
                <label className="block text-xs font-semibold text-slate-700">
                  Mã lý do truy cập (reasonCode — bắt buộc)
                </label>
                <select
                  value={reasonCode}
                  onChange={(e) => setReasonCode(e.target.value as OpenApiPiiReasonCode)}
                  className="mt-1.5 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
                >
                  {REASON_OPTIONS.map((opt) => (
                    <option key={opt.code} value={opt.code}>
                      [{opt.code}] {opt.label}
                    </option>
                  ))}
                </select>
              </div>

              <div>
                <label className="block text-xs font-semibold text-slate-700">
                  Mã Ticket / Vụ việc (ticketId — bắt buộc)
                </label>
                <input
                  type="text"
                  required
                  minLength={3}
                  value={ticketRef}
                  onChange={(e) => setTicketRef(e.target.value)}
                  placeholder="VD: TKT-2026-4412"
                  className="mt-1.5 w-full rounded-lg border border-slate-300 px-3 py-2 text-sm text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
                />
              </div>

              <div>
                <label className="block text-xs font-semibold text-slate-700">
                  Lý do chi tiết (bắt buộc ≥ 10 ký tự — lưu vào Audit Log)
                </label>
                <textarea
                  rows={3}
                  value={reasonDetail}
                  onChange={(e) => setReasonDetail(e.target.value)}
                  placeholder="Nêu rõ mục đích nghiệp vụ cần đối chiếu thông tin gốc..."
                  className="mt-1.5 w-full rounded-lg border border-slate-300 px-3 py-2 text-sm text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
                />
                {formError && (
                  <p className="mt-1.5 text-xs font-medium text-drivo-danger">{formError}</p>
                )}
              </div>

              <div className="rounded-lg bg-amber-50 px-3 py-2 text-[11px] text-amber-900">
                Dữ liệu sau khi mở sẽ tự động che lại sau <strong>{piiRevealTtlSeconds} giây</strong>{' '}
                (theo <code>ttl.pii_reveal_seconds</code>). Hệ thống gọi{' '}
                <code className="font-mono">POST /v1/admin/pii-reveal</code> và khóa nhật ký không
                thể chỉnh sửa.
              </div>

              <div className="flex items-center justify-end gap-2.5 pt-2">
                <button
                  type="button"
                  onClick={() => setModalOpen(false)}
                  className="rounded-lg border border-slate-300 px-4 py-2 text-xs font-semibold text-slate-700 hover:bg-slate-50"
                >
                  Hủy
                </button>
                <button
                  type="submit"
                  disabled={submitting}
                  className="inline-flex items-center gap-1.5 rounded-lg bg-[#00A9C6] px-4 py-2 text-xs font-semibold text-white shadow-sm transition hover:bg-[#008BA3] disabled:opacity-60"
                >
                  <Eye className="h-3.5 w-3.5" />
                  <span>
                    {submitting
                      ? 'Đang xác thực...'
                      : `Xác nhận mở xem (${piiRevealTtlSeconds}s)`}
                  </span>
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </span>
  );
}
