'use client';

import { useCallback, useEffect, useState } from 'react';
import { CheckCircle2, Network, ShieldAlert, XCircle } from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { JitPiiField } from '@/components/admin/JitPiiField';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import { decideAntiFraudCluster, fetchAntiFraudClusters } from '@/lib/api-client';
import { formatVietnamDateTime, formatVnd } from '@/lib/format';
import { OFFLINE_PREVIEW_ANTIFRAUD_CLUSTERS } from '@/lib/offline-preview';
import type { AntiFraudCluster, DataSourceMode } from '@/lib/types';

const SIGNAL_LABELS: Record<AntiFraudCluster['signalType'], string> = {
  SHARED_DEVICE_FINGERPRINT: 'Trùng dấu vân tay thiết bị (Device Fingerprint)',
  SHARED_IP_SUBNET: 'Trùng dải địa chỉ IP / Subnet bất thường',
  SHARED_BANK_CARD_HASH: 'Trùng mã băm tài khoản ngân hàng / thẻ',
  CIRCULAR_RENTER_OWNER: 'Cặp tự giao dịch vòng tròn (Khách ↔ Chủ xe)',
};

export default function AdminAntiFraudPage() {
  const { role } = useAdminContext();
  const [clusters, setClusters] = useState<AntiFraudCluster[]>(
    OFFLINE_PREVIEW_ANTIFRAUD_CLUSTERS,
  );
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState<boolean>(true);
  const [notes, setNotes] = useState<Record<string, string>>({});
  const [processingId, setProcessingId] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);

  const loadClusters = useCallback(async () => {
    setLoading(true);
    const res = await fetchAntiFraudClusters(role);
    setClusters(res.data);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadClusters();
  }, [loadClusters]);

  async function handleDecision(
    clusterId: string,
    action: 'APPROVED_RELEASE' | 'CLAWED_BACK',
  ) {
    setProcessingId(clusterId);
    const note =
      notes[clusterId]?.trim() ||
      (action === 'CLAWED_BACK'
        ? 'Xác nhận cụm tự giao dịch gian lận — thu hồi thưởng Referral & khóa mã ưu đãi.'
        : 'Đã đối chiếu chứng từ thực tế — giải tỏa thưởng hợp lệ.');
    const res = await decideAntiFraudCluster(role, clusterId, action, note);
    setClusters((prev) =>
      prev.map((c) => (c.clusterId === clusterId ? { ...c, status: res.data.status } : c)),
    );
    setFeedback(
      action === 'CLAWED_BACK'
        ? `Đã thu hồi thưởng Referral (Clawback) cho cụm ${clusterId} (${res.source === 'live' ? 'Live API' : 'Offline Preview'}).`
        : `Đã xác nhận giải tỏa hợp lệ cho cụm ${clusterId}.`,
    );
    setProcessingId(null);
  }

  return (
    <RbacGuard section="antifraud">
      <div className="space-y-6">
        <div>
          <span className="inline-flex items-center gap-1.5 rounded-full bg-orange-50 px-3 py-1 text-xs font-semibold text-orange-800">
            <Network className="h-3.5 w-3.5" />
            <span>Anti-Fraud Relationship Graph • V1.5</span>
          </span>
          <h1 className="mt-2 text-2xl font-bold tracking-tight text-[#0F2336]">
            Đồ thị Quan hệ Anti-Fraud &amp; Thu hồi Thưởng Referral
          </h1>
          <p className="mt-1 text-sm text-slate-600">
            Phát hiện cụm tự giao dịch (self-dealing) dựa trên trùng dấu vân tay thiết bị, IP/subnet,
            mã băm ngân hàng/thẻ và cặp vòng tròn khách-chủ xe. Toàn bộ PII mặc định bị che, chỉ mở
            xem theo cơ chế JIT có lưu nhật ký.
          </p>
        </div>

        <DataSourceBanner
          source={source}
          endpointLabel="/admin/antifraud/clusters"
          loading={loading}
          onRefresh={() => void loadClusters()}
        />

        {feedback && (
          <div className="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-xs font-semibold text-emerald-900">
            {feedback}
          </div>
        )}

        <div className="space-y-5">
          {clusters.map((cluster) => (
            <article
              key={cluster.clusterId}
              className="overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm"
            >
              <div className="flex flex-wrap items-center justify-between gap-3 border-b border-slate-200 bg-slate-50 px-5 py-3.5">
                <div className="flex flex-wrap items-center gap-2">
                  <span className="font-mono text-xs font-extrabold text-slate-900">
                    {cluster.clusterId}
                  </span>
                  <span className="rounded-full bg-[#0F2336] px-2 py-0.5 text-[10px] font-bold text-white">
                    {cluster.cityCode}
                  </span>
                  <span className="rounded-full bg-orange-100 px-2.5 py-0.5 text-[11px] font-bold text-orange-900">
                    {SIGNAL_LABELS[cluster.signalType]}
                  </span>
                  <span
                    className={`rounded-full px-2.5 py-0.5 font-mono text-[11px] font-bold ${
                      cluster.riskScore >= 85
                        ? 'bg-red-100 text-red-900'
                        : 'bg-amber-100 text-amber-900'
                    }`}
                  >
                    Risk {cluster.riskScore}/100
                  </span>
                </div>

                <span
                  className={`rounded-full px-3 py-1 text-xs font-bold ${
                    cluster.status === 'CLAWED_BACK'
                      ? 'bg-red-100 text-red-900'
                      : cluster.status === 'APPROVED_RELEASE'
                        ? 'bg-emerald-100 text-emerald-900'
                        : 'bg-amber-100 text-amber-900'
                  }`}
                >
                  {cluster.status === 'OPEN'
                    ? 'Đang tạm giữ thưởng'
                    : cluster.status === 'CLAWED_BACK'
                      ? 'Đã thu hồi (Clawback)'
                      : 'Đã giải tỏa hợp lệ'}
                </span>
              </div>

              <div className="grid gap-6 p-5 lg:grid-cols-12">
                {/* Visual Relationship Graph SVG */}
                <div className="flex flex-col justify-between rounded-xl border border-slate-200 bg-slate-50 p-4 lg:col-span-5">
                  <div>
                    <div className="text-[11px] font-bold uppercase tracking-wider text-slate-500">
                      Sơ đồ liên kết tín hiệu chung
                    </div>
                    <svg
                      viewBox="0 0 320 140"
                      className="mt-2 h-36 w-full rounded-lg bg-white p-2 ring-1 ring-slate-200"
                      role="img"
                      aria-label={`Đồ thị liên kết cụm ${cluster.clusterId}`}
                    >
                      {/* Center Shared Signal Node */}
                      <rect x="108" y="48" width="104" height="44" rx="10" fill="#DC2626" />
                      <text
                        x="160"
                        y="67"
                        textAnchor="middle"
                        fill="#ffffff"
                        fontSize="9"
                        fontWeight="bold"
                      >
                        SHARED SIGNAL
                      </text>
                      <text
                        x="160"
                        y="81"
                        textAnchor="middle"
                        fill="#fee2e2"
                        fontSize="8"
                        fontFamily="monospace"
                      >
                        {cluster.sharedSignalHash.slice(0, 14)}
                      </text>

                      {cluster.linkedMembers.slice(0, 2).map((member, idx) => {
                        const isLeft = idx === 0;
                        const cx = isLeft ? 48 : 272;
                        const lineX1 = isLeft ? 84 : 236;
                        const lineX2 = isLeft ? 108 : 212;
                        return (
                          <g key={member.userId}>
                            <line
                              x1={lineX1}
                              y1="70"
                              x2={lineX2}
                              y2="70"
                              stroke="#f97316"
                              strokeWidth="2.5"
                              strokeDasharray="4 3"
                            />
                            <circle
                              cx={cx}
                              cy="70"
                              r="34"
                              fill={member.role === 'OWNER' ? '#008BA3' : '#059669'}
                            />
                            <text
                              x={cx}
                              y="66"
                              textAnchor="middle"
                              fill="#ffffff"
                              fontSize="9"
                              fontWeight="bold"
                            >
                              {member.role}
                            </text>
                            <text
                              x={cx}
                              y="79"
                              textAnchor="middle"
                              fill="#e2e8f0"
                              fontSize="8"
                              fontFamily="monospace"
                            >
                              {member.userId}
                            </text>
                          </g>
                        );
                      })}
                    </svg>
                  </div>

                  <div className="mt-3 space-y-1 text-xs text-slate-600">
                    <div>
                      <strong>Mã băm tín hiệu:</strong>{' '}
                      <code className="font-mono text-[11px]">{cluster.sharedSignalHash}</code>
                    </div>
                    <div>
                      <strong>Phát hiện lúc:</strong> {formatVietnamDateTime(cluster.detectedAt)}
                    </div>
                    <div className="flex flex-wrap gap-3 pt-1">
                      <span className="font-semibold text-red-700">
                        Ưu đãi bị chặn: {formatVnd(cluster.flaggedPromoVnd)}
                      </span>
                      <span className="font-semibold text-amber-800">
                        Thưởng Referral chờ duyệt: {formatVnd(cluster.pendingReferralRewardVnd)}
                      </span>
                    </div>
                  </div>
                </div>

                {/* Members (Masked PII + JIT Reveal) & Action Controls */}
                <div className="space-y-4 lg:col-span-7">
                  <div className="rounded-xl border border-amber-200 bg-amber-50/70 p-3.5 text-xs text-amber-950">
                    <div className="flex items-center gap-1.5 font-bold">
                      <ShieldAlert className="h-4 w-4 text-amber-700" />
                      <span>Phân tích tự động Anti-Fraud</span>
                    </div>
                    <p className="mt-1 leading-relaxed">{cluster.summary}</p>
                  </div>

                  <div className="grid gap-3 sm:grid-cols-2">
                    {cluster.linkedMembers.map((member) => (
                      <div
                        key={member.userId}
                        className="rounded-xl border border-slate-200 bg-slate-50/60 p-3 text-xs"
                      >
                        <div className="flex items-center justify-between">
                          <span className="font-bold text-slate-900">{member.maskedName}</span>
                          <span
                            className={`rounded px-1.5 py-0.5 text-[10px] font-bold text-white ${
                              member.role === 'OWNER' ? 'bg-[#008BA3]' : 'bg-[#059669]'
                            }`}
                          >
                            {member.role}
                          </span>
                        </div>
                        <div className="mt-2 space-y-1.5">
                          <div className="flex items-center justify-between gap-2">
                            <span className="text-slate-500">SĐT:</span>
                            <JitPiiField
                              maskedValue={member.maskedPhone}
                              entityType="USER"
                              entityId={member.userId}
                              fieldName="PHONE_NUMBER"
                              rbacScope="antifraud"
                              compact
                            />
                          </div>
                          <div className="flex items-center justify-between gap-2">
                            <span className="text-slate-500">CCCD:</span>
                            <JitPiiField
                              maskedValue={member.maskedCccd}
                              entityType="USER"
                              entityId={member.userId}
                              fieldName="CCCD_NUMBER"
                              rbacScope="antifraud"
                              compact
                            />
                          </div>
                        </div>
                      </div>
                    ))}
                  </div>

                  {cluster.status === 'OPEN' && (
                    <div className="space-y-2.5 border-t border-slate-100 pt-3">
                      <input
                        type="text"
                        value={notes[cluster.clusterId] ?? ''}
                        onChange={(e) =>
                          setNotes((prev) => ({ ...prev, [cluster.clusterId]: e.target.value }))
                        }
                        placeholder="Ghi chú thẩm định nghiệp vụ trước khi duyệt hoặc Clawback..."
                        className="w-full rounded-lg border border-slate-300 px-3 py-2 text-xs text-slate-900"
                      />
                      <div className="flex flex-wrap gap-2">
                        <button
                          type="button"
                          disabled={processingId === cluster.clusterId}
                          onClick={() => void handleDecision(cluster.clusterId, 'CLAWED_BACK')}
                          className="inline-flex items-center gap-1.5 rounded-lg bg-red-600 px-3.5 py-2 text-xs font-bold text-white hover:bg-red-700 disabled:opacity-50"
                        >
                          <XCircle className="h-3.5 w-3.5" />
                          <span>Thu hồi thưởng Referral (Clawback)</span>
                        </button>
                        <button
                          type="button"
                          disabled={processingId === cluster.clusterId}
                          onClick={() => void handleDecision(cluster.clusterId, 'APPROVED_RELEASE')}
                          className="inline-flex items-center gap-1.5 rounded-lg border border-emerald-300 bg-emerald-50 px-3.5 py-2 text-xs font-bold text-emerald-900 hover:bg-emerald-100 disabled:opacity-50"
                        >
                          <CheckCircle2 className="h-3.5 w-3.5" />
                          <span>Xác nhận hợp lệ &amp; Giải tỏa</span>
                        </button>
                      </div>
                    </div>
                  )}
                </div>
              </div>
            </article>
          ))}
        </div>
      </div>
    </RbacGuard>
  );
}
