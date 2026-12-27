'use client';

import { useState } from 'react';
import {
  CheckCircle2,
  Clock,
  Fingerprint,
  Mail,
  ShieldCheck,
  Smartphone,
  UserPlus,
  Users,
} from 'lucide-react';
import { useLocale } from '@/components/i18n/LocaleProvider';
import { useB2bContext } from '@/components/b2b/B2bProvider';
import type { CorporateRole } from '@/lib/types';

export default function B2bEmployeesPage() {
  const { locale } = useLocale();
  const isEn = locale === 'en';
  const { account, employees, role: currentRole, inviteDriver } = useB2bContext();

  const [fullName, setFullName] = useState('');
  const [email, setEmail] = useState('');
  const [inviteRole, setInviteRole] = useState<CorporateRole>('AUTHORIZED_EMPLOYEE');
  const [costCenterId, setCostCenterId] = useState<string>(
    account.costCenters[0]?.costCenterId ?? 'cc-sales',
  );
  const [filterCc, setFilterCc] = useState<string>('ALL');
  const [submitting, setSubmitting] = useState(false);
  const [inviteSuccess, setInviteSuccess] = useState<{
    name: string;
    deepLink: string;
  } | null>(null);

  const canInvite = currentRole === 'COMPANY_ADMIN' || currentRole === 'DEPT_APPROVER';

  const visibleEmployees =
    filterCc === 'ALL'
      ? employees
      : employees.filter((e) => e.costCenterCode === filterCc);

  const handleInvite = async () => {
    if (!canInvite || !fullName.trim() || !email.trim()) return;
    setSubmitting(true);
    const created = await inviteDriver({
      fullName: fullName.trim(),
      email: email.trim(),
      role: inviteRole,
      costCenterId,
    });
    setInviteSuccess({
      name: created.fullName,
      deepLink: created.inviteDeepLink ?? `drivo://b2b/invite?token=${created.employeeId}`,
    });
    setFullName('');
    setEmail('');
    setSubmitting(false);
  };

  return (
    <div className="space-y-6">
      <div>
        <span className="inline-flex items-center gap-1.5 rounded-full border border-[#00A9C6]/30 bg-[#E0F4F8] px-3 py-1 text-xs font-bold text-[#008BA3]">
          <Users className="h-3.5 w-3.5" />
          <span>{isEn ? 'Authorized Corporate Drivers & Cost Centers' : 'Nhân sự, Cost Center & Tài xế Ủy quyền'}</span>
        </span>
        <h1 className="mt-2 text-2xl font-extrabold tracking-tight text-[#0F2336]">
          {isEn
            ? 'Employee Directory & Authorized Driver NFC eKYC Readiness'
            : 'Danh bạ Nhân sự & Trạng thái eKYC NFC + GPLX Tài xế B2B'}
        </h1>
        <p className="mt-1 text-sm text-slate-600">
          {isEn
            ? 'Every Authorized Corporate Driver completes personal NFC CCCD + Liveness + GPLX (BR-01) verification on the Drivo mobile app before receiving self-drive keys.'
            : 'Mỗi nhân viên được ủy quyền lái xe doanh nghiệp bắt buộc hoàn tất định danh cá nhân CCCD NFC + Liveness + GPLX (BR-01) trên App Drivo trước khi nhận xe.'}
        </p>
      </div>

      {/* Invite Form */}
      <section className="rounded-2xl border border-[#00A9C6]/30 bg-white p-5 shadow-sm">
        <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[#E2E8F0] pb-3">
          <div className="flex items-center gap-2">
            <UserPlus className="h-4 w-4 text-[#008BA3]" />
            <h2 className="text-sm font-bold text-[#0F2336]">
              {isEn ? 'Invite Authorized Corporate Driver (Mobile NFC App Link)' : 'Mời Tài xế Nhân viên mới (Gửi liên kết định danh App)'}
            </h2>
          </div>
          {!canInvite && (
            <span className="rounded-full bg-amber-100 px-2.5 py-0.5 text-[11px] font-bold text-amber-900">
              {isEn ? 'Switch to COMPANY_ADMIN or DEPT_APPROVER to invite' : 'Chuyển vai trò COMPANY_ADMIN hoặc DEPT_APPROVER để gửi lời mời'}
            </span>
          )}
        </div>

        <div className="mt-4 grid gap-3 md:grid-cols-12 text-xs">
          <div className="md:col-span-3">
            <label className="mb-1 block font-semibold text-slate-700">
              {isEn ? 'Full Legal Name' : 'Họ tên pháp lý'}
            </label>
            <input
              type="text"
              disabled={!canInvite}
              value={fullName}
              onChange={(e) => setFullName(e.target.value)}
              placeholder={isEn ? 'e.g. Le Minh Anh' : 'VD: Lê Minh Anh'}
              className="w-full rounded-lg border border-slate-300 px-3 py-2 disabled:bg-slate-100"
            />
          </div>
          <div className="md:col-span-3">
            <label className="mb-1 block font-semibold text-slate-700">
              {isEn ? 'Corporate Email' : 'Email công ty'}
            </label>
            <input
              type="email"
              disabled={!canInvite}
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="name@anhduongtech.vn"
              className="w-full rounded-lg border border-slate-300 px-3 py-2 disabled:bg-slate-100"
            />
          </div>
          <div className="md:col-span-2">
            <label className="mb-1 block font-semibold text-slate-700">
              {isEn ? 'B2B Role' : 'Vai trò B2B'}
            </label>
            <select
              disabled={!canInvite}
              value={inviteRole}
              onChange={(e) => setInviteRole(e.target.value as CorporateRole)}
              className="w-full rounded-lg border border-slate-300 bg-white px-2.5 py-2 font-semibold disabled:bg-slate-100"
            >
              <option value="AUTHORIZED_EMPLOYEE">AUTHORIZED_EMPLOYEE</option>
              <option value="DEPT_APPROVER">DEPT_APPROVER</option>
              <option value="COMPANY_ADMIN">COMPANY_ADMIN</option>
            </select>
          </div>
          <div className="md:col-span-2">
            <label className="mb-1 block font-semibold text-slate-700">Cost Center</label>
            <select
              disabled={!canInvite}
              value={costCenterId}
              onChange={(e) => setCostCenterId(e.target.value)}
              className="w-full rounded-lg border border-slate-300 bg-white px-2.5 py-2 font-semibold disabled:bg-slate-100"
            >
              {account.costCenters.map((cc) => (
                <option key={cc.costCenterId} value={cc.costCenterId}>
                  {cc.code}
                </option>
              ))}
            </select>
          </div>
          <div className="flex items-end md:col-span-2">
            <button
              type="button"
              disabled={!canInvite || submitting || !fullName.trim() || !email.trim()}
              onClick={() => void handleInvite()}
              className="flex w-full items-center justify-center gap-1.5 rounded-lg bg-[#00A9C6] px-3 py-2 text-xs font-bold text-white shadow-sm transition hover:bg-[#008BA3] disabled:cursor-not-allowed disabled:opacity-50"
            >
              <Mail className="h-3.5 w-3.5" />
              <span>{submitting ? '...' : isEn ? 'Send Invite' : 'Gửi lời mời'}</span>
            </button>
          </div>
        </div>

        {inviteSuccess && (
          <div className="mt-4 flex flex-wrap items-center justify-between gap-2 rounded-xl border border-[#C6EFE0] bg-[#F2FBF7] px-4 py-3 text-xs text-[#0F2336]">
            <div className="flex items-center gap-2 font-semibold">
              <CheckCircle2 className="h-4 w-4 text-[#059669]" />
              <span>
                {isEn
                  ? `Invited ${inviteSuccess.name}! Mobile NFC eKYC + GPLX deep link generated:`
                  : `Đã mời ${inviteSuccess.name}! Liên kết định danh NFC + GPLX trên App:`}
              </span>
            </div>
            <code className="rounded bg-white px-2 py-1 font-mono text-[11px] font-bold text-[#008BA3] ring-1 ring-[#C6EFE0]">
              {inviteSuccess.deepLink}
            </code>
          </div>
        )}
      </section>

      {/* Filter by Cost Center */}
      <div className="flex flex-wrap items-center gap-2">
        <button
          type="button"
          onClick={() => setFilterCc('ALL')}
          className={`rounded-full px-3.5 py-1.5 text-xs font-bold transition ${
            filterCc === 'ALL'
              ? 'bg-[#00A9C6] text-white shadow-sm'
              : 'border border-[#E2E8F0] bg-white text-slate-700 hover:bg-[#F8FAFC]'
          }`}
        >
          {isEn ? `All Departments (${employees.length})` : `Tất cả phòng ban (${employees.length})`}
        </button>
        {account.costCenters.map((cc) => (
          <button
            key={cc.costCenterId}
            type="button"
            onClick={() => setFilterCc(cc.code)}
            className={`rounded-full px-3.5 py-1.5 text-xs font-bold transition ${
              filterCc === cc.code
                ? 'bg-[#00A9C6] text-white shadow-sm'
                : 'border border-[#E2E8F0] bg-white text-slate-700 hover:bg-[#F8FAFC]'
            }`}
          >
            {cc.code}
          </button>
        ))}
      </div>

      {/* Employee Directory Table */}
      <section className="overflow-hidden rounded-2xl border border-[#E2E8F0] bg-white shadow-sm">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-[#E2E8F0] bg-[#F8FAFC] text-slate-600">
              <tr>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Employee' : 'Nhân sự'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Role & Cost Center' : 'Vai trò & Cost Center'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Mobile NFC eKYC' : 'Định danh NFC App'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'GPLX (BR-01)' : 'GPLX (BR-01)'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Corporate Trips' : 'Chuyến công tác'}</th>
                <th className="px-4 py-3 font-semibold">{isEn ? 'Status' : 'Trạng thái'}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {visibleEmployees.map((emp) => (
                <tr key={emp.employeeId} className="hover:bg-[#F8FAFC]">
                  <td className="px-4 py-3">
                    <div className="font-bold text-[#0F2336]">{emp.fullName}</div>
                    <div className="text-[11px] text-slate-500">
                      {emp.email} · {emp.phoneMasked}
                    </div>
                  </td>
                  <td className="px-4 py-3">
                    <span className="rounded bg-[#E0F4F8] px-2 py-0.5 font-mono text-[10px] font-bold text-[#008BA3]">
                      {emp.role}
                    </span>
                    <div className="mt-1 font-mono text-[11px] text-slate-600">
                      {emp.costCenterCode}
                    </div>
                  </td>
                  <td className="px-4 py-3">
                    {emp.ekycNfcStatus === 'VERIFIED_NFC' ? (
                      <span className="inline-flex items-center gap-1 rounded-full border border-[#C6EFE0] bg-[#F2FBF7] px-2.5 py-0.5 text-[10px] font-bold text-[#059669]">
                        <Fingerprint className="h-3 w-3" />
                        <span>VERIFIED_NFC</span>
                      </span>
                    ) : (
                      <span className="inline-flex items-center gap-1 rounded-full bg-amber-100 px-2.5 py-0.5 text-[10px] font-bold text-amber-900">
                        <Clock className="h-3 w-3" />
                        <span>{emp.ekycNfcStatus}</span>
                      </span>
                    )}
                  </td>
                  <td className="px-4 py-3">
                    <div className="font-semibold text-[#0F2336]">{emp.licenseClass}</div>
                    <div className="font-mono text-[10px] text-slate-500">{emp.gplxStatus}</div>
                  </td>
                  <td className="px-4 py-3 font-mono font-bold text-[#0F2336]">
                    {emp.totalCorporateTrips}
                  </td>
                  <td className="px-4 py-3">
                    {emp.inviteStatus === 'ACTIVE' ? (
                      <span className="inline-flex items-center gap-1 font-semibold text-[#059669]">
                        <ShieldCheck className="h-3.5 w-3.5" />
                        <span>{isEn ? 'Ready for Keys' : 'Sẵn sàng nhận xe'}</span>
                      </span>
                    ) : (
                      <span className="inline-flex items-center gap-1 font-semibold text-[#008BA3]">
                        <Smartphone className="h-3.5 w-3.5" />
                        <span>{isEn ? 'Awaiting App NFC' : 'Chờ NFC trên App'}</span>
                      </span>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
    </div>
  );
}
