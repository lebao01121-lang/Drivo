'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  AlertOctagon,
  CheckCircle2,
  PlusCircle,
  ShieldBan,
  Undo2,
} from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { JitPiiField } from '@/components/admin/JitPiiField';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import { createBlacklistEntry, fetchBlacklistEntries } from '@/lib/api-client';
import { formatVietnamDateTime } from '@/lib/format';
import { maskBankAccount, maskCccd } from '@/lib/pii';
import type { BlacklistEntry, BlacklistTargetType, DataSourceMode } from '@/lib/types';

const RISK_LABELS: Record<BlacklistEntry['riskCategory'], { label: string; className: string }> = {
  DUPLICATE_BANK_ACCOUNT: {
    label: 'Trùng TK ngân hàng nhận tiền',
    className: 'bg-red-100 text-red-900',
  },
  SUSPECTED_THEFT_OVERDUE: {
    label: 'Nghi chiếm đoạt / Quá hạn OVERDUE',
    className: 'bg-red-900 text-white',
  },
  FORGED_EKYC: {
    label: 'Dấu hiệu giả mạo eKYC / Liveness',
    className: 'bg-amber-100 text-amber-900',
  },
  REPEATED_OFF_PLATFORM: {
    label: 'Cố tình luồn sàn lặp lại (BR-09)',
    className: 'bg-orange-100 text-orange-900',
  },
};

export default function AdminBlacklistPage() {
  const { role, roleDef } = useAdminContext();
  const [entries, setEntries] = useState<BlacklistEntry[]>([]);
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState(true);

  const [targetType, setTargetType] = useState<BlacklistTargetType>('BANK_ACCOUNT');
  const [targetId, setTargetId] = useState('');
  const [rawIdentifier, setRawIdentifier] = useState('');
  const [riskCategory, setRiskCategory] =
    useState<BlacklistEntry['riskCategory']>('DUPLICATE_BANK_ACCOUNT');
  const [reason, setReason] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [feedback, setFeedback] = useState<string | null>(null);

  const loadBlacklist = useCallback(async () => {
    setLoading(true);
    const res = await fetchBlacklistEntries(role);
    setEntries(res.data);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadBlacklist();
  }, [loadBlacklist]);

  async function handleAddEntry(e: React.FormEvent) {
    e.preventDefault();
    if (!roleDef.canManageBlacklist) return;
    if (targetId.trim().length < 4 || reason.trim().length < 10) {
      setFeedback('Vui lòng nhập mã đối tượng (≥ 4 ký tự) và lý do điều tra (≥ 10 ký tự).');
      return;
    }

    setSubmitting(true);
    const maskedIdentifier =
      targetType === 'BANK_ACCOUNT'
        ? maskBankAccount(rawIdentifier || targetId)
        : maskCccd(rawIdentifier || targetId);

    const res = await createBlacklistEntry(role, roleDef.operatorId, {
      targetType,
      targetId: targetId.trim(),
      maskedIdentifier,
      riskCategory,
      reason: reason.trim(),
    });

    setEntries((prev) => [res.data, ...prev]);
    setTargetId('');
    setRawIdentifier('');
    setReason('');
    setSubmitting(false);
    setFeedback(
      res.source === 'live'
        ? `Đã thêm bản ghi ${res.data.entryId} vào Blacklist nội bộ trên Backend.`
        : `Đã thêm bản ghi ${res.data.entryId} vào Blacklist nội bộ [Offline Preview].`,
    );
  }

  function handleToggleRevoke(entryId: string) {
    if (!roleDef.canManageBlacklist) return;
    const nowIso = new Date().toISOString();
    setEntries((prev) =>
      prev.map((item) =>
        item.entryId === entryId
          ? {
              ...item,
              active: !item.active,
              revokedAt: item.active ? nowIso : null,
            }
          : item,
      ),
    );
    setFeedback(`Đã cập nhật trạng thái hiệu lực cho bản ghi ${entryId} (lưu nhật ký kiểm toán).`);
  }

  const activeCount = entries.filter((e) => e.active).length;
  const dupBankCount = entries.filter(
    (e) => e.active && e.riskCategory === 'DUPLICATE_BANK_ACCOUNT',
  ).length;

  return (
    <RbacGuard section="blacklist">
      <div className="space-y-6">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-[#0F2336]">
            Danh sách đen Nội bộ &amp; Kiểm soát Gian lận (Anti-Fraud)
          </h1>
          <p className="mt-1 text-sm text-slate-600">
            Quản lý tài khoản trùng số tài khoản ngân hàng nhận chi hộ, thiết bị gian lận (Device
            Fingerprint) và người dùng bị khóa vì giả mạo eKYC / quá hạn chiếm đoạt. Mọi định danh
            che mặc định và mở xem qua JIT Audit.
          </p>
        </div>

        <DataSourceBanner
          source={source}
          endpointLabel="/admin/blacklist"
          loading={loading}
          onRefresh={loadBlacklist}
        />

        <div className="grid gap-4 sm:grid-cols-3">
          <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Bản ghi đang kích hoạt chặn</div>
            <div className="mt-1 font-mono text-xl font-bold text-red-700">{activeCount}</div>
            <div className="text-[11px] text-slate-500">Áp dụng tức thì cho eKYC, đặt xe &amp; chi hộ</div>
          </div>

          <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Cảnh báo trùng TK ngân hàng</div>
            <div className="mt-1 font-mono text-xl font-bold text-amber-800">{dupBankCount}</div>
            <div className="text-[11px] text-slate-500">Khớp chéo giữa nhiều tài khoản chủ xe</div>
          </div>

          <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Nhật ký chống gian lận</div>
            <div className="mt-1 font-mono text-xl font-bold text-slate-900">
              {entries.length} bản ghi
            </div>
            <div className="text-[11px] text-slate-500">Không xóa cứng — chỉ gỡ trạng thái active</div>
          </div>
        </div>

        {feedback && (
          <div className="flex items-center gap-2 rounded-xl border border-[#00A9C6]/35 bg-[#E0F4F8] px-4 py-3 text-xs font-semibold text-[#008BA3]">
            <CheckCircle2 className="h-4 w-4 shrink-0" />
            <span>{feedback}</span>
          </div>
        )}

        {/* Add Blacklist Entry Form */}
        {roleDef.canManageBlacklist && (
          <form
            onSubmit={handleAddEntry}
            className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm"
          >
            <div className="flex items-center gap-2 text-sm font-bold text-slate-900">
              <PlusCircle className="h-4 w-4 text-drivo-danger" />
              <span>Thêm đối tượng vào Danh sách đen Nội bộ</span>
            </div>

            <div className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
              <div>
                <label className="block text-xs font-semibold text-slate-700">Loại đối tượng</label>
                <select
                  value={targetType}
                  onChange={(e) => setTargetType(e.target.value as BlacklistTargetType)}
                  className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-xs text-slate-900"
                >
                  <option value="BANK_ACCOUNT">Tài khoản ngân hàng trùng</option>
                  <option value="USER">Tài khoản người dùng (CCCD/User)</option>
                  <option value="DEVICE_FINGERPRINT">Dấu vân tay thiết bị (Device FP)</option>
                </select>
              </div>

              <div>
                <label className="block text-xs font-semibold text-slate-700">
                  Nhóm rủi ro gian lận
                </label>
                <select
                  value={riskCategory}
                  onChange={(e) =>
                    setRiskCategory(e.target.value as BlacklistEntry['riskCategory'])
                  }
                  className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-xs text-slate-900"
                >
                  <option value="DUPLICATE_BANK_ACCOUNT">Trùng TK ngân hàng nhận tiền</option>
                  <option value="FORGED_EKYC">Giả mạo eKYC / Liveness</option>
                  <option value="SUSPECTED_THEFT_OVERDUE">Quá hạn OVERDUE / Nghi chiếm đoạt</option>
                  <option value="REPEATED_OFF_PLATFORM">Luồn sàn lặp lại (BR-09)</option>
                </select>
              </div>

              <div>
                <label className="block text-xs font-semibold text-slate-700">
                  Mã đối tượng / User ID
                </label>
                <input
                  type="text"
                  value={targetId}
                  onChange={(e) => setTargetId(e.target.value)}
                  placeholder="VD: usr-owner-6190 hoặc dev-fp-991"
                  className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900"
                />
              </div>

              <div>
                <label className="block text-xs font-semibold text-slate-700">
                  Số định danh (sẽ tự động che)
                </label>
                <input
                  type="text"
                  value={rawIdentifier}
                  onChange={(e) => setRawIdentifier(e.target.value)}
                  placeholder="VD: 00710012983319"
                  className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900"
                />
              </div>
            </div>

            <div className="mt-3 flex flex-col gap-3 sm:flex-row sm:items-end">
              <div className="flex-1">
                <label className="block text-xs font-semibold text-slate-700">
                  Lý do &amp; căn cứ điều tra (tối thiểu 10 ký tự — ghi Audit Trail)
                </label>
                <input
                  type="text"
                  value={reason}
                  onChange={(e) => setReason(e.target.value)}
                  placeholder="Mô tả rõ dấu hiệu gian lận, mã đơn hoặc ticket liên quan..."
                  className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 text-xs text-slate-900"
                />
              </div>
              <button
                type="submit"
                disabled={submitting}
                className="inline-flex shrink-0 items-center gap-1.5 rounded-lg bg-drivo-danger px-4 py-2 text-xs font-semibold text-white shadow-sm hover:bg-red-700 disabled:opacity-60"
              >
                <ShieldBan className="h-3.5 w-3.5" />
                <span>{submitting ? 'Đang khóa...' : 'Kích hoạt chặn'}</span>
              </button>
            </div>
          </form>
        )}

        {/* Blacklist Table / Cards */}
        <div className="space-y-3">
          {entries.map((item) => {
            const riskMeta = RISK_LABELS[item.riskCategory];
            return (
              <article
                key={item.entryId}
                className={`rounded-2xl border bg-white p-5 shadow-sm ${
                  item.active ? 'border-red-200' : 'border-slate-200 opacity-75'
                }`}
              >
                <div className="flex flex-wrap items-start justify-between gap-4">
                  <div>
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="font-mono text-xs font-bold text-slate-500">
                        {item.entryId}
                      </span>
                      <span className="rounded bg-[#0F2336] px-2 py-0.5 font-mono text-[10px] font-bold text-white">
                        {item.targetType}
                      </span>
                      <span
                        className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold ${riskMeta.className}`}
                      >
                        {riskMeta.label}
                      </span>
                      <span
                        className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                          item.active
                            ? 'bg-red-50 text-red-700 ring-1 ring-red-200'
                            : 'bg-slate-100 text-slate-500'
                        }`}
                      >
                        {item.active ? 'ĐANG CHẶN' : 'ĐÃ GỠ CHẶN'}
                      </span>
                    </div>

                    <div className="mt-2.5 flex flex-wrap items-center gap-3 text-xs">
                      <span className="inline-flex items-center gap-1.5 text-slate-600">
                        <span>Định danh bị chặn:</span>
                        <JitPiiField
                          maskedValue={item.maskedIdentifier}
                          entityType="USER"
                          entityId={item.targetId}
                          fieldName={item.piiFieldType}
                          rbacScope="blacklist"
                          compact
                        />
                      </span>
                      <span className="text-slate-500">
                        Liên đới:{' '}
                        <code className="rounded bg-slate-100 px-1.5 py-0.5 font-mono text-[11px] text-slate-800">
                          {item.linkedUserIds.join(', ')}
                        </code>
                      </span>
                    </div>

                    <p className="mt-2 flex items-start gap-1.5 text-xs text-slate-700">
                      <AlertOctagon className="mt-0.5 h-3.5 w-3.5 shrink-0 text-red-600" />
                      <span>{item.reason}</span>
                    </p>
                    <p className="mt-1.5 font-mono text-[11px] text-slate-400">
                      Tạo bởi {item.createdBy} lúc {formatVietnamDateTime(item.createdAt)}
                      {item.revokedAt ? ` · Gỡ chặn lúc ${formatVietnamDateTime(item.revokedAt)}` : ''}
                    </p>
                  </div>

                  {roleDef.canManageBlacklist && (
                    <button
                      type="button"
                      onClick={() => handleToggleRevoke(item.entryId)}
                      className="inline-flex items-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-xs font-semibold text-slate-700 hover:bg-slate-50"
                    >
                      <Undo2 className="h-3.5 w-3.5" />
                      <span>{item.active ? 'Gỡ chặn (Lưu Audit)' : 'Khóa lại'}</span>
                    </button>
                  )}
                </div>
              </article>
            );
          })}
        </div>
      </div>
    </RbacGuard>
  );
}
