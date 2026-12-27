'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import {
  AlertTriangle,
  Building2,
  CheckCircle2,
  Flag,
  Lock,
  Search,
  ShieldCheck,
  Unlock,
  UserCheck,
  Users,
  X,
} from 'lucide-react';
import { DataSourceBanner } from '@/components/admin/DataSourceBanner';
import { JitPiiField } from '@/components/admin/JitPiiField';
import { RbacGuard } from '@/components/admin/RbacGuard';
import { useAdminContext } from '@/components/admin/AdminProvider';
import {
  fetchAdminUsersDirectory,
  updateAdminUserStatus,
} from '@/lib/api-client';
import { formatVietnamDate, formatVietnamDateTime } from '@/lib/format';
import {
  ADMIN_ROLE_DEFINITIONS,
  canAccessSection,
  canRevealScope,
  type AdminRole,
  type AdminSection,
} from '@/lib/rbac';
import type {
  AdminFleetOrgRecord,
  AdminStaffRecord,
  AdminUserAccountStatus,
  AdminUserRecord,
  AdminUserRoleType,
  AdminUserStatusAction,
  AdminUsersDirectoryPayload,
  CityCode,
  DataSourceMode,
} from '@/lib/types';

type DirectoryTab = 'users' | 'fleet' | 'staff';

const CITY_OPTIONS: ReadonlyArray<{ code: CityCode; label: string }> = [
  { code: 'SGN', label: 'TP.HCM (SGN)' },
  { code: 'HAN', label: 'Hà Nội (HAN)' },
  { code: 'DAD', label: 'Đà Nẵng (DAD)' },
  { code: 'CXR', label: 'Nha Trang (CXR)' },
  { code: 'PQC', label: 'Phú Quốc (PQC)' },
];

const ROLE_ORDER: ReadonlyArray<AdminRole> = [
  'SUPER_ADMIN',
  'OPS_REVIEWER',
  'FINANCE_OPS',
  'DISPUTE_LEAD',
];

const RBAC_MATRIX_SECTIONS: ReadonlyArray<{ section: AdminSection; label: string }> = [
  { section: 'overview', label: 'Tổng quan Vận hành' },
  { section: 'ekyc', label: 'Hàng đợi eKYC & VNeID (BR-01)' },
  { section: 'vehicles', label: 'Hồ sơ pháp lý Xe (BR-12)' },
  { section: 'bookings', label: 'Đơn thuê & Bảo hiểm Batch' },
  { section: 'users', label: 'Người dùng, Đội xe & Nhân sự RBAC' },
  { section: 'promotions', label: 'Khuyến mãi & CM2 Guard' },
  { section: 'b2b_transport', label: 'B2B Doanh nghiệp VAT & Vận tải NĐ 158' },
  { section: 'finance', label: 'Sổ cái T+1 & Thuế NĐ 117' },
  { section: 'unit_economics', label: 'Unit Economics (Gate 2)' },
  { section: 'antifraud', label: 'Anti-Fraud Graph' },
  { section: 'trust_score', label: 'Trust Score & Luật 91/2025' },
  { section: 'disputes', label: 'Tranh chấp WORM, Phạt nguội & SOS' },
  { section: 'blacklist', label: 'Blacklist Nội bộ' },
  { section: 'security_gps', label: 'An ninh GPS Đội xe (BR-14)' },
  { section: 'security_soc', label: 'SOC 24/7 Dual-GPS' },
  { section: 'gate3_scale', label: 'Gate 3 Scale (5 Thành phố)' },
  { section: 'configs', label: 'Cấu hình động & Feature Flags' },
];

function userRoleBadge(roleType: AdminUserRoleType): { label: string; className: string } {
  switch (roleType) {
    case 'OWNER':
      return {
        label: 'Chủ xe',
        className: 'border-[#00A9C6]/35 bg-[#E0F4F8] text-[#008BA3]',
      };
    case 'DUAL_ROLE':
      return {
        label: 'Khách + Chủ xe',
        className: 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]',
      };
    default:
      return {
        label: 'Khách thuê',
        className: 'border-slate-200 bg-slate-100 text-slate-700',
      };
  }
}

function userStatusBadge(status: AdminUserAccountStatus): { label: string; className: string } {
  switch (status) {
    case 'ACTIVE':
      return {
        label: 'Đang hoạt động',
        className: 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]',
      };
    case 'UNDER_REVIEW':
      return {
        label: 'Hậu kiểm rủi ro',
        className: 'border-amber-300 bg-amber-50 text-amber-900',
      };
    case 'LOCKED':
      return {
        label: 'Đang bị khóa',
        className: 'border-red-300 bg-red-50 text-red-800',
      };
  }
}

function ekycStatusBadge(
  status: AdminUserRecord['ekycStatus'],
): { label: string; className: string } {
  switch (status) {
    case 'VERIFIED_NFC':
      return {
        label: 'eKYC NFC OK',
        className: 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]',
      };
    case 'PENDING_REVIEW':
      return {
        label: 'eKYC Chờ duyệt',
        className: 'border-amber-200 bg-amber-50 text-amber-800',
      };
    case 'FALLBACK_IN_PERSON':
      return {
        label: 'Dự phòng không NFC',
        className: 'border-orange-200 bg-orange-50 text-orange-800',
      };
    default:
      return {
        label: 'Chưa eKYC',
        className: 'border-slate-200 bg-slate-100 text-slate-600',
      };
  }
}

function trustTierBadgeClass(tier: AdminUserRecord['trustTier']): string {
  switch (tier) {
    case 'S':
      return 'bg-[#0F2336] text-[#7CE7F8]';
    case 'A':
      return 'bg-[#F2FBF7] text-[#059669] ring-1 ring-[#C6EFE0]';
    case 'B':
      return 'bg-[#E0F4F8] text-[#008BA3] ring-1 ring-[#00A9C6]/35';
    default:
      return 'bg-amber-50 text-amber-900 ring-1 ring-amber-200';
  }
}

function fleetStatusBadge(
  status: AdminFleetOrgRecord['status'],
): { label: string; className: string } {
  switch (status) {
    case 'ACTIVE':
      return {
        label: 'Đang hoạt động',
        className: 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]',
      };
    case 'UNDER_REVIEW':
      return {
        label: 'Chờ hậu kiểm',
        className: 'border-amber-300 bg-amber-50 text-amber-900',
      };
    default:
      return {
        label: 'Tạm đình chỉ',
        className: 'border-red-300 bg-red-50 text-red-800',
      };
  }
}

function actionLabel(action: AdminUserStatusAction): string {
  switch (action) {
    case 'LOCK':
      return 'Khóa tài khoản';
    case 'UNLOCK':
      return 'Mở khóa tài khoản';
    case 'FLAG_REVIEW':
      return 'Gắn cờ hậu kiểm';
  }
}

interface PendingStatusAction {
  user: AdminUserRecord;
  action: AdminUserStatusAction;
}

export default function AdminUsersPage() {
  const { role, roleDef } = useAdminContext();
  const canRevealUsersPii = canRevealScope(role, 'users');

  const [payload, setPayload] = useState<AdminUsersDirectoryPayload | null>(null);
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [loading, setLoading] = useState(true);

  const [activeTab, setActiveTab] = useState<DirectoryTab>('users');
  const [searchQuery, setSearchQuery] = useState('');
  const [roleFilter, setRoleFilter] = useState<string>('');
  const [statusFilter, setStatusFilter] = useState<string>('');
  const [cityFilter, setCityFilter] = useState<CityCode | ''>('');

  const [pendingAction, setPendingAction] = useState<PendingStatusAction | null>(null);
  const [actionReason, setActionReason] = useState('');
  const [actionError, setActionError] = useState<string | null>(null);
  const [submittingAction, setSubmittingAction] = useState(false);

  const [banner, setBanner] = useState<{
    tone: 'success' | 'error';
    message: string;
  } | null>(null);

  const loadDirectory = useCallback(async () => {
    setLoading(true);
    const res = await fetchAdminUsersDirectory(role);
    setPayload(res.data);
    setSource(res.source);
    setLoading(false);
  }, [role]);

  useEffect(() => {
    void loadDirectory();
  }, [loadDirectory]);

  const users = useMemo(() => payload?.users ?? [], [payload]);
  const fleetOrgs = useMemo(() => payload?.fleetOrgs ?? [], [payload]);
  const staffMembers = useMemo<AdminStaffRecord[]>(
    () => payload?.staffMembers ?? [],
    [payload],
  );

  const filteredUsers = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return users.filter((u) => {
      if (roleFilter && u.role !== roleFilter) return false;
      if (statusFilter && u.status !== statusFilter) return false;
      if (cityFilter && u.cityCode !== cityFilter) return false;
      if (q) {
        const hay = [
          u.userId,
          u.maskedFullName,
          u.maskedPhone,
          u.maskedIdNumber,
          u.cityCode,
          u.riskFlags.join(' '),
        ]
          .join(' ')
          .toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }, [users, roleFilter, statusFilter, cityFilter, searchQuery]);

  const filteredFleetOrgs = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return fleetOrgs.filter((org) => {
      if (cityFilter && org.cityCode !== cityFilter) return false;
      if (q) {
        const hay = `${org.orgId} ${org.orgName} ${org.maskedTaxCode} ${org.legalRepresentativeMasked} ${org.cityCode}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }, [fleetOrgs, cityFilter, searchQuery]);

  const summary = useMemo(() => {
    if (!payload) {
      return {
        totalUsers: 0,
        activeRenters: 0,
        verifiedOwners: 0,
        lockedAccounts: 0,
        fleetOrganizations: 0,
        adminOperators: 0,
      };
    }
    return payload.summary;
  }, [payload]);

  function openStatusModal(user: AdminUserRecord, action: AdminUserStatusAction) {
    setPendingAction({ user, action });
    setActionReason('');
    setActionError(null);
  }

  async function handleConfirmStatusUpdate(e: React.FormEvent) {
    e.preventDefault();
    if (!pendingAction) return;

    const trimmed = actionReason.trim();
    if (trimmed.length < 5) {
      setActionError('Vui lòng nhập lý do nghiệp vụ tối thiểu 5 ký tự để ghi nhật ký kiểm toán.');
      return;
    }

    setSubmittingAction(true);
    setActionError(null);

    const res = await updateAdminUserStatus(
      role,
      pendingAction.user.userId,
      pendingAction.action,
      trimmed,
      roleDef.operatorId,
    );

    if (!res.data) {
      setActionError(res.error ?? 'Không thể cập nhật trạng thái tài khoản.');
      setSubmittingAction(false);
      return;
    }

    const updated = res.data;
    setPayload((prev) => {
      if (!prev) return prev;
      const nextUsers = prev.users.map((item) =>
        item.userId === updated.userId
          ? {
              ...item,
              status: updated.status,
              lastStatusReason: updated.reason,
              lastActiveAt: updated.updatedAt,
            }
          : item,
      );
      const lockedAccounts = nextUsers.filter((u) => u.status === 'LOCKED').length;
      const activeRenters = nextUsers.filter(
        (u) => u.status === 'ACTIVE' && (u.role === 'RENTER' || u.role === 'DUAL_ROLE'),
      ).length;
      return {
        ...prev,
        users: nextUsers,
        summary: {
          ...prev.summary,
          lockedAccounts,
          activeRenters,
        },
      };
    });

    setBanner({
      tone: 'success',
      message: `Đã thực hiện "${actionLabel(pendingAction.action)}" cho ${updated.userId} (Audit ${updated.auditId} · ${res.source === 'live' ? 'Backend Live' : 'Offline Preview'}).`,
    });
    setSubmittingAction(false);
    setPendingAction(null);
    setActionReason('');
  }

  const hasActiveFilters = Boolean(searchQuery.trim() || roleFilter || statusFilter || cityFilter);

  return (
    <RbacGuard section="users">
      <div className="space-y-6">
        {/* Header */}
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
          <div>
            <h1 className="text-2xl font-bold tracking-tight text-[#0F2336]">
              Quản lý Người dùng, Đội xe &amp; Nhân sự RBAC
            </h1>
            <p className="mt-1 text-sm text-slate-600">
              Tra cứu Khách thuê, Chủ xe cá nhân, Pháp nhân Đội xe và phân quyền nội bộ theo nguyên
              tắc tối thiểu đặc quyền (Luật BVDLCN 91/2025/QH15). Mọi PII được che mặc định và chỉ
              mở xem qua JIT Audit.
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <span
              className={`inline-flex items-center gap-1.5 rounded-full border px-3 py-1 text-xs font-semibold ${
                canRevealUsersPii
                  ? 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]'
                  : 'border-slate-200 bg-slate-100 text-slate-600'
              }`}
            >
              <ShieldCheck className="h-3.5 w-3.5" />
              <span>
                {canRevealUsersPii ? 'Quyền JIT PII: Được cấp (users)' : 'Chỉ xem dữ liệu che'}
              </span>
            </span>
          </div>
        </div>

        <DataSourceBanner
          source={source}
          endpointLabel="/admin/users"
          loading={loading}
          onRefresh={loadDirectory}
        />

        {/* Top KPI Summary Strip */}
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-6">
          <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Tổng người dùng</div>
            <div className="mt-1 font-mono text-xl font-bold text-[#0F2336]">
              {summary.totalUsers}
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">5 thành phố vận hành</div>
          </div>

          <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Khách thuê hoạt động</div>
            <div className="mt-1 font-mono text-xl font-bold text-[#059669]">
              {summary.activeRenters}
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">Tài khoản ACTIVE</div>
          </div>

          <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Chủ xe đã xác thực</div>
            <div className="mt-1 font-mono text-xl font-bold text-[#008BA3]">
              {summary.verifiedOwners}
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">Đạt VNeID / eKYC</div>
          </div>

          <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Tài khoản đang khóa</div>
            <div
              className={`mt-1 font-mono text-xl font-bold ${
                summary.lockedAccounts > 0 ? 'text-red-700' : 'text-[#059669]'
              }`}
            >
              {summary.lockedAccounts}
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">Hạn chế đặt xe / chi hộ</div>
          </div>

          <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Đội xe / Tổ chức</div>
            <div className="mt-1 font-mono text-xl font-bold text-[#0F2336]">
              {summary.fleetOrganizations}
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">Pháp nhân &amp; HKD</div>
          </div>

          <div className="rounded-xl border border-[#E2E8F0] bg-white p-4 shadow-sm">
            <div className="text-xs text-slate-500">Nhân sự Quản trị</div>
            <div className="mt-1 font-mono text-xl font-bold text-[#0F2336]">
              {summary.adminOperators}
            </div>
            <div className="mt-0.5 text-[11px] text-slate-500">Bắt buộc 2FA + RBAC</div>
          </div>
        </div>

        {banner && (
          <div
            className={`flex items-start justify-between gap-3 rounded-xl border px-4 py-3 text-xs font-medium ${
              banner.tone === 'success'
                ? 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]'
                : 'border-red-200 bg-red-50 text-red-800'
            }`}
          >
            <div className="flex items-center gap-2">
              {banner.tone === 'success' ? (
                <CheckCircle2 className="h-4 w-4 shrink-0" />
              ) : (
                <AlertTriangle className="h-4 w-4 shrink-0" />
              )}
              <span>{banner.message}</span>
            </div>
            <button
              type="button"
              onClick={() => setBanner(null)}
              className="rounded p-0.5 hover:bg-black/5"
              aria-label="Đóng thông báo"
            >
              <X className="h-3.5 w-3.5" />
            </button>
          </div>
        )}

        {/* Tabs */}
        <div className="flex flex-wrap gap-2 border-b border-[#E2E8F0] pb-3">
          {(
            [
              {
                id: 'users' as const,
                label: `Khách thuê & Chủ xe (${users.length})`,
                icon: Users,
              },
              {
                id: 'fleet' as const,
                label: `Đội xe / Tổ chức (${fleetOrgs.length})`,
                icon: Building2,
              },
              {
                id: 'staff' as const,
                label: `Nhân sự Quản trị & Ma trận RBAC (${staffMembers.length})`,
                icon: ShieldCheck,
              },
            ] as const
          ).map((tab) => {
            const Icon = tab.icon;
            return (
              <button
                key={tab.id}
                type="button"
                onClick={() => setActiveTab(tab.id)}
                className={`inline-flex items-center gap-2 rounded-xl px-3.5 py-2 text-xs font-semibold transition ${
                  activeTab === tab.id
                    ? 'bg-[#00A9C6] text-white shadow-sm'
                    : 'border border-[#E2E8F0] bg-white text-slate-700 hover:bg-[#F8FAFC]'
                }`}
              >
                <Icon className="h-3.5 w-3.5" />
                <span>{tab.label}</span>
              </button>
            );
          })}
        </div>

        {/* TAB 1: USERS */}
        {activeTab === 'users' && (
          <div className="space-y-4">
            {/* Search & Filters */}
            <div className="grid gap-3 rounded-2xl border border-[#E2E8F0] bg-white p-4 shadow-sm sm:grid-cols-2 lg:grid-cols-12">
              <div className="relative sm:col-span-2 lg:col-span-4">
                <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
                <input
                  type="text"
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                  placeholder="Tìm theo mã User, tên che, SĐT, CCCD, cờ rủi ro..."
                  className="w-full rounded-lg border border-slate-300 py-2 pl-9 pr-3 text-xs text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
                />
              </div>

              <div className="lg:col-span-2">
                <select
                  aria-label="Lọc theo vai trò"
                  value={roleFilter}
                  onChange={(e) => setRoleFilter(e.target.value)}
                  className="w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-xs font-medium text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
                >
                  <option value="">Tất cả vai trò</option>
                  <option value="RENTER">Khách thuê (RENTER)</option>
                  <option value="OWNER">Chủ xe (OWNER)</option>
                  <option value="DUAL_ROLE">Kiêm nhiệm (DUAL_ROLE)</option>
                </select>
              </div>

              <div className="lg:col-span-3">
                <select
                  aria-label="Lọc theo trạng thái"
                  value={statusFilter}
                  onChange={(e) => setStatusFilter(e.target.value)}
                  className="w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-xs font-medium text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
                >
                  <option value="">Tất cả trạng thái</option>
                  <option value="ACTIVE">Đang hoạt động (ACTIVE)</option>
                  <option value="UNDER_REVIEW">Hậu kiểm (UNDER_REVIEW)</option>
                  <option value="LOCKED">Đang bị khóa (LOCKED)</option>
                </select>
              </div>

              <div className="flex items-center gap-2 lg:col-span-3">
                <select
                  aria-label="Lọc theo thành phố"
                  value={cityFilter}
                  onChange={(e) => setCityFilter(e.target.value as CityCode | '')}
                  className="w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-xs font-medium text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
                >
                  <option value="">Tất cả 5 TP</option>
                  {CITY_OPTIONS.map((city) => (
                    <option key={city.code} value={city.code}>
                      {city.label}
                    </option>
                  ))}
                </select>

                {hasActiveFilters && (
                  <button
                    type="button"
                    onClick={() => {
                      setSearchQuery('');
                      setRoleFilter('');
                      setStatusFilter('');
                      setCityFilter('');
                    }}
                    className="shrink-0 rounded-lg border border-[#E2E8F0] px-2.5 py-2 text-xs font-semibold text-slate-600 hover:bg-[#F8FAFC]"
                  >
                    Đặt lại
                  </button>
                )}
              </div>
            </div>

            {filteredUsers.length === 0 ? (
              <div className="rounded-2xl border border-dashed border-[#E2E8F0] bg-white p-10 text-center text-sm text-slate-500">
                Không tìm thấy tài khoản nào phù hợp với điều kiện lọc hiện tại.
              </div>
            ) : (
              <div className="space-y-4">
                {filteredUsers.map((user) => {
                  const rBadge = userRoleBadge(user.role);
                  const sBadge = userStatusBadge(user.status);
                  const eBadge = ekycStatusBadge(user.ekycStatus);

                  return (
                    <article
                      key={user.userId}
                      className={`rounded-2xl border bg-white p-5 shadow-sm ${
                        user.status === 'LOCKED'
                          ? 'border-red-200 ring-1 ring-red-100'
                          : user.status === 'UNDER_REVIEW'
                            ? 'border-amber-200'
                            : 'border-[#E2E8F0]'
                      }`}
                    >
                      {/* Top row */}
                      <div className="flex flex-wrap items-start justify-between gap-3 border-b border-slate-100 pb-4">
                        <div>
                          <div className="flex flex-wrap items-center gap-2">
                            <span className="font-mono text-xs font-bold text-[#0F2336]">
                              {user.userId}
                            </span>
                            <span
                              className={`rounded-full border px-2.5 py-0.5 text-[11px] font-semibold ${rBadge.className}`}
                            >
                              {rBadge.label}
                            </span>
                            <span className="rounded-md bg-[#0F2336] px-2 py-0.5 font-mono text-[10px] font-bold text-white">
                              {user.cityCode}
                            </span>
                            <span
                              className={`rounded-full border px-2.5 py-0.5 text-[11px] font-bold ${sBadge.className}`}
                            >
                              {sBadge.label}
                            </span>
                          </div>
                          <div className="mt-1.5 flex flex-wrap items-center gap-x-3 gap-y-1 text-[11px] text-slate-500">
                            <span>Tạo lúc: {formatVietnamDate(user.createdAt)}</span>
                            <span>·</span>
                            <span>Hoạt động gần nhất: {formatVietnamDateTime(user.lastActiveAt)}</span>
                            <span>·</span>
                            <span>
                              Chuyến hoàn tất: <strong className="text-[#0F2336]">{user.completedTrips}</strong>
                            </span>
                            {user.activeVehiclesCount > 0 && (
                              <>
                                <span>·</span>
                                <span>
                                  Xe đang đăng:{' '}
                                  <strong className="text-[#008BA3]">{user.activeVehiclesCount}</strong>
                                </span>
                              </>
                            )}
                            <span>·</span>
                            <span>
                              Tranh chấp:{' '}
                              <strong
                                className={
                                  user.disputeCount > 0 ? 'text-amber-700' : 'text-slate-700'
                                }
                              >
                                {user.disputeCount}
                              </strong>
                            </span>
                          </div>
                        </div>

                        {/* Compliance badges */}
                        <div className="flex flex-wrap items-center gap-1.5 text-[11px]">
                          <span
                            className={`inline-flex items-center gap-1 rounded-lg border px-2 py-1 font-semibold ${eBadge.className}`}
                          >
                            <UserCheck className="h-3 w-3" />
                            <span>{eBadge.label}</span>
                          </span>

                          <span
                            className={`inline-flex items-center gap-1 rounded-lg border px-2 py-1 font-semibold ${
                              user.vneidVerified
                                ? 'border-[#00A9C6]/35 bg-[#E0F4F8] text-[#008BA3]'
                                : 'border-slate-200 bg-slate-50 text-slate-500'
                            }`}
                          >
                            <ShieldCheck className="h-3 w-3" />
                            <span>{user.vneidVerified ? 'VNeID Đã định danh' : 'Chưa VNeID'}</span>
                          </span>

                          <span
                            className={`rounded-lg px-2 py-1 font-mono font-bold ${trustTierBadgeClass(user.trustTier)}`}
                          >
                            Trust {user.trustTier} ({user.trustScore})
                          </span>

                          <span className="rounded-lg border border-slate-200 bg-[#F8FAFC] px-2 py-1 font-mono text-[10px] font-semibold text-slate-600">
                            Luật 91/2025 · Consent v2.0
                          </span>
                        </div>
                      </div>

                      {/* Masked PII grid with JIT reveal */}
                      <div className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                        <div className="rounded-xl bg-[#F8FAFC] p-3">
                          <div className="text-[11px] font-medium text-slate-500">Họ tên pháp lý</div>
                          <div className="mt-1">
                            <JitPiiField
                              maskedValue={user.maskedFullName}
                              entityType="USER"
                              entityId={user.userId}
                              fieldName="FULL_NAME"
                              rbacScope="users"
                              compact
                            />
                          </div>
                        </div>

                        <div className="rounded-xl bg-[#F8FAFC] p-3">
                          <div className="text-[11px] font-medium text-slate-500">Số điện thoại</div>
                          <div className="mt-1">
                            <JitPiiField
                              maskedValue={user.maskedPhone}
                              entityType="USER"
                              entityId={user.userId}
                              fieldName="PHONE_NUMBER"
                              rbacScope="users"
                              compact
                            />
                          </div>
                        </div>

                        <div className="rounded-xl bg-[#F8FAFC] p-3">
                          <div className="text-[11px] font-medium text-slate-500">
                            CCCD / Định danh
                          </div>
                          <div className="mt-1">
                            <JitPiiField
                              maskedValue={user.maskedIdNumber}
                              entityType="USER"
                              entityId={user.userId}
                              fieldName="CCCD_NUMBER"
                              rbacScope="users"
                              compact
                            />
                          </div>
                        </div>

                        <div className="rounded-xl bg-[#F8FAFC] p-3">
                          <div className="text-[11px] font-medium text-slate-500">
                            {user.maskedBankAccount
                              ? 'TK Ngân hàng chi hộ T+1'
                              : user.maskedTaxCode
                                ? 'Mã số thuế cá nhân'
                                : 'Tài khoản nhận chi hộ'}
                          </div>
                          <div className="mt-1">
                            {user.maskedBankAccount ? (
                              <JitPiiField
                                maskedValue={user.maskedBankAccount}
                                entityType="USER"
                                entityId={user.userId}
                                fieldName="BANK_ACCOUNT"
                                rbacScope="users"
                                compact
                              />
                            ) : user.maskedTaxCode ? (
                              <JitPiiField
                                maskedValue={user.maskedTaxCode}
                                entityType="USER"
                                entityId={user.userId}
                                fieldName="TAX_ID"
                                rbacScope="users"
                                compact
                              />
                            ) : (
                              <span className="text-xs text-slate-400">Chưa liên kết (Khách thuê)</span>
                            )}
                          </div>
                        </div>
                      </div>

                      {/* Risk flags & status reason */}
                      {(user.riskFlags.length > 0 || user.lastStatusReason) && (
                        <div className="mt-3 rounded-xl border border-amber-200 bg-amber-50/70 p-3 text-xs text-amber-950">
                          {user.riskFlags.length > 0 && (
                            <div className="flex flex-wrap items-center gap-1.5">
                              <span className="inline-flex items-center gap-1 font-bold text-amber-900">
                                <AlertTriangle className="h-3.5 w-3.5" />
                                Cờ rủi ro:
                              </span>
                              {user.riskFlags.map((flag) => (
                                <span
                                  key={flag}
                                  className="rounded bg-amber-200/70 px-1.5 py-0.5 font-mono text-[10px] font-bold text-amber-950"
                                >
                                  {flag}
                                </span>
                              ))}
                            </div>
                          )}
                          {user.lastStatusReason && (
                            <p className={user.riskFlags.length > 0 ? 'mt-1.5' : ''}>
                              <span className="font-semibold">Ghi chú gần nhất:</span>{' '}
                              {user.lastStatusReason}
                            </p>
                          )}
                        </div>
                      )}

                      {/* Action bar */}
                      <div className="mt-4 flex flex-wrap items-center justify-between gap-2 border-t border-slate-100 pt-3">
                        <div className="text-[11px] text-slate-500">
                          {user.maskedTaxCode && user.maskedBankAccount ? (
                            <span className="inline-flex items-center gap-1.5">
                              <span>MST kê khai NĐ 117:</span>
                              <JitPiiField
                                maskedValue={user.maskedTaxCode}
                                entityType="USER"
                                entityId={user.userId}
                                fieldName="TAX_ID"
                                rbacScope="users"
                                compact
                              />
                            </span>
                          ) : (
                            <span>Mọi thay đổi trạng thái yêu cầu lý do và lưu Audit Log.</span>
                          )}
                        </div>

                        <div className="flex flex-wrap items-center gap-2">
                          {user.status !== 'UNDER_REVIEW' && (
                            <button
                              type="button"
                              onClick={() => openStatusModal(user, 'FLAG_REVIEW')}
                              className="inline-flex items-center gap-1.5 rounded-lg border border-amber-300 bg-amber-50 px-3 py-1.5 text-xs font-semibold text-amber-900 transition hover:bg-amber-600 hover:text-white"
                            >
                              <Flag className="h-3.5 w-3.5" />
                              <span>Gắn cờ hậu kiểm</span>
                            </button>
                          )}

                          {user.status !== 'LOCKED' ? (
                            <button
                              type="button"
                              onClick={() => openStatusModal(user, 'LOCK')}
                              className="inline-flex items-center gap-1.5 rounded-lg border border-red-200 bg-red-50 px-3 py-1.5 text-xs font-semibold text-red-700 transition hover:bg-red-600 hover:text-white"
                            >
                              <Lock className="h-3.5 w-3.5" />
                              <span>Khóa tài khoản</span>
                            </button>
                          ) : (
                            <button
                              type="button"
                              onClick={() => openStatusModal(user, 'UNLOCK')}
                              className="inline-flex items-center gap-1.5 rounded-lg bg-[#059669] px-3.5 py-1.5 text-xs font-semibold text-white shadow-sm transition hover:bg-[#047857]"
                            >
                              <Unlock className="h-3.5 w-3.5" />
                              <span>Mở khóa tài khoản</span>
                            </button>
                          )}

                          {user.status === 'UNDER_REVIEW' && (
                            <button
                              type="button"
                              onClick={() => openStatusModal(user, 'UNLOCK')}
                              className="inline-flex items-center gap-1.5 rounded-lg bg-[#059669] px-3.5 py-1.5 text-xs font-semibold text-white shadow-sm transition hover:bg-[#047857]"
                            >
                              <CheckCircle2 className="h-3.5 w-3.5" />
                              <span>Gỡ cờ &amp; Kích hoạt</span>
                            </button>
                          )}
                        </div>
                      </div>
                    </article>
                  );
                })}
              </div>
            )}
          </div>
        )}

        {/* TAB 2: FLEET ORGANIZATIONS */}
        {activeTab === 'fleet' && (
          <section className="overflow-hidden rounded-2xl border border-[#E2E8F0] bg-white shadow-sm">
            <div className="flex flex-wrap items-center justify-between gap-3 border-b border-[#E2E8F0] bg-[#F8FAFC] px-5 py-4">
              <div>
                <h2 className="text-sm font-bold text-[#0F2336]">
                  Danh sách Đội xe Pháp nhân &amp; Tổ chức Vận hành
                </h2>
                <p className="text-xs text-slate-500">
                  Theo dõi định danh VNeID tổ chức, số xe, nhân sự điều phối, độ tin cậy lịch xe
                  (Calendar Health) và trạng thái xuất hóa đơn GTGT (VAT Ready).
                </p>
              </div>
              <div className="flex items-center gap-2">
                <select
                  aria-label="Lọc đội xe theo thành phố"
                  value={cityFilter}
                  onChange={(e) => setCityFilter(e.target.value as CityCode | '')}
                  className="rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-xs font-medium text-[#0F2336]"
                >
                  <option value="">Tất cả 5 TP</option>
                  {CITY_OPTIONS.map((city) => (
                    <option key={city.code} value={city.code}>
                      {city.label}
                    </option>
                  ))}
                </select>
              </div>
            </div>

            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="border-b border-[#E2E8F0] bg-white text-[11px] uppercase tracking-wider text-slate-500">
                  <tr>
                    <th className="px-4 py-3 font-semibold">Đội xe / Tổ chức</th>
                    <th className="px-4 py-3 font-semibold">TP &amp; Chi nhánh</th>
                    <th className="px-4 py-3 font-semibold">Người đại diện &amp; Liên hệ</th>
                    <th className="px-4 py-3 font-semibold">MST (JIT PII)</th>
                    <th className="px-4 py-3 text-right font-semibold">Xe / Nhân sự</th>
                    <th className="px-4 py-3 font-semibold">Calendar Health</th>
                    <th className="px-4 py-3 font-semibold">VAT Ready</th>
                    <th className="px-4 py-3 font-semibold">Trạng thái</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#E2E8F0]">
                  {filteredFleetOrgs.map((org) => {
                    const st = fleetStatusBadge(org.status);
                    return (
                      <tr key={org.orgId} className="hover:bg-[#F8FAFC]">
                        <td className="px-4 py-3.5">
                          <div className="font-bold text-[#0F2336]">{org.orgName}</div>
                          <div className="mt-0.5 flex flex-wrap items-center gap-1.5 font-mono text-[11px] text-slate-500">
                            <span>{org.orgId}</span>
                            <span>·</span>
                            <span
                              className={`rounded px-1.5 py-0.5 font-sans text-[10px] font-semibold ${
                                org.vneidEntityVerified
                                  ? 'bg-[#E0F4F8] text-[#008BA3]'
                                  : 'bg-amber-50 text-amber-800'
                              }`}
                            >
                              {org.vneidEntityVerified ? 'VNeID Tổ chức OK' : 'Chờ VNeID Tổ chức'}
                            </span>
                          </div>
                        </td>
                        <td className="px-4 py-3.5">
                          <span className="rounded bg-[#0F2336] px-2 py-0.5 font-mono text-[10px] font-bold text-white">
                            {org.cityCode}
                          </span>
                          <div className="mt-1 text-[11px] text-slate-500">
                            {org.branchCount} chi nhánh bãi xe
                          </div>
                        </td>
                        <td className="px-4 py-3.5">
                          <div className="space-y-1">
                            <JitPiiField
                              maskedValue={org.legalRepresentativeMasked}
                              entityType="B2B_ACCOUNT"
                              entityId={org.orgId}
                              fieldName="FULL_NAME"
                              rbacScope="users"
                              compact
                            />
                            <div>
                              <JitPiiField
                                maskedValue={org.maskedContactPhone}
                                entityType="B2B_ACCOUNT"
                                entityId={org.orgId}
                                fieldName="PHONE_NUMBER"
                                rbacScope="users"
                                compact
                              />
                            </div>
                          </div>
                        </td>
                        <td className="px-4 py-3.5">
                          <JitPiiField
                            maskedValue={org.maskedTaxCode}
                            entityType="B2B_ACCOUNT"
                            entityId={org.orgId}
                            fieldName="TAX_ID"
                            rbacScope="users"
                            compact
                          />
                        </td>
                        <td className="px-4 py-3.5 text-right font-mono">
                          <div className="font-bold text-[#0F2336]">{org.vehicleCount} xe</div>
                          <div className="text-[11px] text-slate-500">{org.staffCount} nhân sự</div>
                        </td>
                        <td className="px-4 py-3.5">
                          <div className="flex items-center gap-2">
                            <div className="h-2 w-16 overflow-hidden rounded-full bg-slate-200">
                              <div
                                className={`h-full rounded-full ${
                                  org.calendarHealthAvg >= 90
                                    ? 'bg-[#10B981]'
                                    : org.calendarHealthAvg >= 80
                                      ? 'bg-[#00A9C6]'
                                      : 'bg-amber-500'
                                }`}
                                style={{ width: `${Math.min(100, Math.max(0, org.calendarHealthAvg))}%` }}
                              />
                            </div>
                            <span className="font-mono font-bold text-[#0F2336]">
                              {org.calendarHealthAvg}%
                            </span>
                          </div>
                        </td>
                        <td className="px-4 py-3.5">
                          {org.vatReady ? (
                            <span className="inline-flex items-center gap-1 rounded-full border border-[#C6EFE0] bg-[#F2FBF7] px-2.5 py-0.5 text-[11px] font-bold text-[#059669]">
                              <CheckCircle2 className="h-3 w-3" />
                              <span>VAT Ready</span>
                            </span>
                          ) : (
                            <span className="inline-flex rounded-full border border-slate-200 bg-slate-100 px-2.5 py-0.5 text-[11px] font-semibold text-slate-600">
                              Chưa VAT
                            </span>
                          )}
                        </td>
                        <td className="px-4 py-3.5">
                          <span
                            className={`inline-flex rounded-full border px-2.5 py-0.5 text-[11px] font-bold ${st.className}`}
                          >
                            {st.label}
                          </span>
                          <div className="mt-1 text-[10px] text-slate-400">
                            Từ {formatVietnamDate(org.createdAt)}
                          </div>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          </section>
        )}

        {/* TAB 3: INTERNAL STAFF & RBAC MATRIX */}
        {activeTab === 'staff' && (
          <div className="space-y-6">
            {/* Staff list */}
            <section className="overflow-hidden rounded-2xl border border-[#E2E8F0] bg-white shadow-sm">
              <div className="border-b border-[#E2E8F0] bg-[#F8FAFC] px-5 py-4">
                <h2 className="text-sm font-bold text-[#0F2336]">
                  1. Danh sách Nhân sự Quản trị Nội bộ (@drivo.vn)
                </h2>
                <p className="text-xs text-slate-500">
                  Mọi tài khoản vận hành bắt buộc xác thực 2FA và chịu kiểm toán truy cập PII theo
                  chu kỳ 30 ngày.
                </p>
              </div>

              <div className="overflow-x-auto">
                <table className="w-full text-left text-xs">
                  <thead className="border-b border-[#E2E8F0] bg-white text-[11px] uppercase tracking-wider text-slate-500">
                    <tr>
                      <th className="px-4 py-3 font-semibold">Nhân sự &amp; Email</th>
                      <th className="px-4 py-3 font-semibold">Phòng ban</th>
                      <th className="px-4 py-3 font-semibold">Vai trò RBAC</th>
                      <th className="px-4 py-3 font-semibold">Trạng thái MFA (2FA)</th>
                      <th className="px-4 py-3 font-semibold">Đăng nhập gần nhất</th>
                      <th className="px-4 py-3 text-right font-semibold">Mở xem PII (30 ngày)</th>
                      <th className="px-4 py-3 font-semibold">Trạng thái</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#E2E8F0]">
                    {staffMembers.map((member) => {
                      const def = ADMIN_ROLE_DEFINITIONS[member.role];
                      return (
                        <tr key={member.operatorId} className="hover:bg-[#F8FAFC]">
                          <td className="px-4 py-3.5">
                            <div className="font-bold text-[#0F2336]">{member.operatorName}</div>
                            <div className="font-mono text-[11px] text-[#008BA3]">
                              {member.email} · {member.operatorId}
                            </div>
                          </td>
                          <td className="px-4 py-3.5 text-slate-700">{member.department}</td>
                          <td className="px-4 py-3.5">
                            <span
                              className={`inline-flex rounded-full border px-2.5 py-0.5 font-mono text-[10px] font-bold ${def.badgeClass}`}
                            >
                              {member.role}
                            </span>
                          </td>
                          <td className="px-4 py-3.5">
                            {member.twoFactorEnabled ? (
                              <span className="inline-flex items-center gap-1 rounded-full border border-[#C6EFE0] bg-[#F2FBF7] px-2.5 py-0.5 text-[11px] font-semibold text-[#059669]">
                                <ShieldCheck className="h-3 w-3" />
                                <span>2FA Đã bật</span>
                              </span>
                            ) : (
                              <span className="inline-flex rounded-full border border-red-200 bg-red-50 px-2.5 py-0.5 text-[11px] font-semibold text-red-700">
                                Chưa bật 2FA
                              </span>
                            )}
                          </td>
                          <td className="px-4 py-3.5 font-mono text-[11px] text-slate-600">
                            {formatVietnamDateTime(member.lastLoginAt)}
                          </td>
                          <td className="px-4 py-3.5 text-right font-mono font-bold text-[#0F2336]">
                            {member.piiReveals30d} lượt
                          </td>
                          <td className="px-4 py-3.5">
                            <span
                              className={`inline-flex rounded-full border px-2.5 py-0.5 text-[11px] font-bold ${
                                member.status === 'ACTIVE'
                                  ? 'border-[#C6EFE0] bg-[#F2FBF7] text-[#059669]'
                                  : 'border-red-300 bg-red-50 text-red-800'
                              }`}
                            >
                              {member.status === 'ACTIVE' ? 'Hoạt động' : 'Đã khóa'}
                            </span>
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
            </section>

            {/* RBAC Matrix */}
            <section className="overflow-hidden rounded-2xl border border-[#E2E8F0] bg-white shadow-sm">
              <div className="border-b border-[#E2E8F0] bg-[#F8FAFC] px-5 py-4">
                <h2 className="text-sm font-bold text-[#0F2336]">
                  2. Ma trận Phân quyền RBAC (4 Vai trò Điều hành)
                </h2>
                <p className="text-xs text-slate-500">
                  Áp dụng đồng bộ tại Frontend Guard và Backend Middleware. Cột đang tô nền là vai
                  trò phiên làm việc hiện tại (<code className="font-mono font-bold">{role}</code>).
                </p>
              </div>

              <div className="overflow-x-auto">
                <table className="w-full text-left text-xs">
                  <thead className="border-b border-[#E2E8F0] bg-white text-[11px] uppercase tracking-wider text-slate-500">
                    <tr>
                      <th className="px-4 py-3 font-semibold">Phân hệ / Quyền đặc thù</th>
                      {ROLE_ORDER.map((r) => (
                        <th
                          key={r}
                          className={`px-4 py-3 text-center font-mono font-bold ${
                            r === role ? 'bg-[#E0F4F8]/60 text-[#0F2336]' : 'text-slate-600'
                          }`}
                        >
                          {r}
                        </th>
                      ))}
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#E2E8F0]">
                    {RBAC_MATRIX_SECTIONS.map((row) => (
                      <tr key={row.section} className="hover:bg-[#F8FAFC]">
                        <td className="px-4 py-2.5 font-medium text-[#0F2336]">
                          <span>{row.label}</span>
                          <span className="ml-2 font-mono text-[10px] text-slate-400">
                            {row.section}
                          </span>
                        </td>
                        {ROLE_ORDER.map((r) => {
                          const allowed = canAccessSection(r, row.section);
                          return (
                            <td
                              key={r}
                              className={`px-4 py-2.5 text-center ${
                                r === role ? 'bg-[#E0F4F8]/35' : ''
                              }`}
                            >
                              {allowed ? (
                                <CheckCircle2 className="mx-auto h-4 w-4 text-[#059669]" />
                              ) : (
                                <Lock className="mx-auto h-3.5 w-3.5 text-slate-300" />
                              )}
                            </td>
                          );
                        })}
                      </tr>
                    ))}

                    <tr className="bg-[#F8FAFC]/80 font-semibold">
                      <td className="px-4 py-3 text-[#0F2336]">Chỉnh sửa system_configs &amp; Flags</td>
                      {ROLE_ORDER.map((r) => (
                        <td
                          key={r}
                          className={`px-4 py-3 text-center ${
                            r === role ? 'bg-[#E0F4F8]/45' : ''
                          }`}
                        >
                          {ADMIN_ROLE_DEFINITIONS[r].canEditConfigs ? (
                            <CheckCircle2 className="mx-auto h-4 w-4 text-[#059669]" />
                          ) : (
                            <Lock className="mx-auto h-3.5 w-3.5 text-slate-300" />
                          )}
                        </td>
                      ))}
                    </tr>

                    <tr className="bg-[#F8FAFC]/80 font-semibold">
                      <td className="px-4 py-3 text-[#0F2336]">Cấp bảo hiểm chuyến Batch</td>
                      {ROLE_ORDER.map((r) => (
                        <td
                          key={r}
                          className={`px-4 py-3 text-center ${
                            r === role ? 'bg-[#E0F4F8]/45' : ''
                          }`}
                        >
                          {ADMIN_ROLE_DEFINITIONS[r].canIssueBatchInsurance ? (
                            <CheckCircle2 className="mx-auto h-4 w-4 text-[#059669]" />
                          ) : (
                            <Lock className="mx-auto h-3.5 w-3.5 text-slate-300" />
                          )}
                        </td>
                      ))}
                    </tr>

                    <tr className="bg-[#F8FAFC]/80 font-semibold">
                      <td className="px-4 py-3 text-[#0F2336]">Quản trị Blacklist nội bộ</td>
                      {ROLE_ORDER.map((r) => (
                        <td
                          key={r}
                          className={`px-4 py-3 text-center ${
                            r === role ? 'bg-[#E0F4F8]/45' : ''
                          }`}
                        >
                          {ADMIN_ROLE_DEFINITIONS[r].canManageBlacklist ? (
                            <CheckCircle2 className="mx-auto h-4 w-4 text-[#059669]" />
                          ) : (
                            <Lock className="mx-auto h-3.5 w-3.5 text-slate-300" />
                          )}
                        </td>
                      ))}
                    </tr>

                    <tr className="bg-[#F8FAFC]/80 font-semibold">
                      <td className="px-4 py-3 text-[#0F2336]">Phạm vi Mở xem PII (JIT Scopes)</td>
                      {ROLE_ORDER.map((r) => (
                        <td
                          key={r}
                          className={`px-4 py-3 text-center font-mono text-[11px] text-[#008BA3] ${
                            r === role ? 'bg-[#E0F4F8]/45' : ''
                          }`}
                        >
                          {ADMIN_ROLE_DEFINITIONS[r].canRevealPiiFor.length} phạm vi
                        </td>
                      ))}
                    </tr>
                  </tbody>
                </table>
              </div>
            </section>
          </div>
        )}

        {/* User Status Action Modal */}
        {pendingAction && (
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="user-status-modal-title"
            className="fixed inset-0 z-50 flex items-center justify-center bg-[#0F2336]/65 p-4 backdrop-blur-sm"
          >
            <div className="w-full max-w-lg rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-2xl">
              <div className="flex items-start justify-between gap-3 border-b border-[#E2E8F0] pb-4">
                <div>
                  <h3
                    id="user-status-modal-title"
                    className="text-base font-bold text-[#0F2336]"
                  >
                    {actionLabel(pendingAction.action)} — {pendingAction.user.userId}
                  </h3>
                  <p className="mt-0.5 text-xs text-slate-500">
                    Đối tượng: {pendingAction.user.maskedFullName} ({pendingAction.user.cityCode}) ·
                    Nhân sự thực hiện: {roleDef.operatorName}
                  </p>
                </div>
                <button
                  type="button"
                  onClick={() => setPendingAction(null)}
                  className="rounded-lg p-1.5 text-slate-400 hover:bg-[#F8FAFC] hover:text-[#0F2336]"
                >
                  <X className="h-4 w-4" />
                </button>
              </div>

              <form onSubmit={handleConfirmStatusUpdate} className="mt-4 space-y-4">
                <div>
                  <label
                    htmlFor="user-status-reason"
                    className="block text-xs font-semibold text-[#0F2336]"
                  >
                    Lý do nghiệp vụ (bắt buộc ≥ 5 ký tự — lưu nhật ký kiểm toán)
                  </label>
                  <textarea
                    id="user-status-reason"
                    rows={3}
                    required
                    value={actionReason}
                    onChange={(e) => setActionReason(e.target.value)}
                    placeholder="VD: Đã hoàn tất xác minh trùng tài khoản ngân hàng / Chặn tạm do rủi ro Anti-Fraud..."
                    className="mt-1.5 w-full rounded-lg border border-slate-300 px-3 py-2 text-xs text-[#0F2336] focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
                  />
                  {actionError && (
                    <p className="mt-1.5 text-xs font-medium text-red-700">{actionError}</p>
                  )}
                </div>

                <div className="rounded-xl bg-[#F8FAFC] p-3 text-[11px] text-slate-600">
                  Hệ thống gọi{' '}
                  <code className="font-mono font-semibold text-[#0F2336]">
                    POST /v1/admin/users/{pendingAction.user.userId}/status
                  </code>{' '}
                  với hành động <code className="font-mono font-bold">{pendingAction.action}</code>{' '}
                  và khóa dấu vết kiểm toán bất biến.
                </div>

                <div className="flex items-center justify-end gap-2 pt-1">
                  <button
                    type="button"
                    onClick={() => setPendingAction(null)}
                    className="rounded-lg border border-slate-300 px-4 py-2 text-xs font-semibold text-slate-700 hover:bg-[#F8FAFC]"
                  >
                    Hủy
                  </button>
                  <button
                    type="submit"
                    disabled={submittingAction}
                    className={`rounded-lg px-4 py-2 text-xs font-semibold text-white shadow-sm transition disabled:opacity-60 ${
                      pendingAction.action === 'LOCK'
                        ? 'bg-red-600 hover:bg-red-700'
                        : pendingAction.action === 'FLAG_REVIEW'
                          ? 'bg-amber-600 hover:bg-amber-700'
                          : 'bg-[#059669] hover:bg-[#047857]'
                    }`}
                  >
                    {submittingAction ? 'Đang xử lý...' : `Xác nhận ${actionLabel(pendingAction.action)}`}
                  </button>
                </div>
              </form>
            </div>
          </div>
        )}
      </div>
    </RbacGuard>
  );
}
