'use client';

import type { ReactNode } from 'react';
import { ShieldBan } from 'lucide-react';
import {
  ADMIN_ROLE_DEFINITIONS,
  canAccessSection,
  type AdminRole,
  type AdminSection,
} from '@/lib/rbac';
import { useAdminContext } from './AdminProvider';

interface RbacGuardProps {
  section: AdminSection;
  children: ReactNode;
}

export function RbacGuard({ section, children }: RbacGuardProps) {
  const { role, setRole } = useAdminContext();

  if (canAccessSection(role, section)) {
    return <>{children}</>;
  }

  const allowedRoles = (Object.keys(ADMIN_ROLE_DEFINITIONS) as AdminRole[]).filter((r) =>
    canAccessSection(r, section),
  );

  return (
    <div className="mx-auto my-12 max-w-xl rounded-2xl border border-red-200 bg-white p-8 text-center shadow-sm">
      <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-2xl bg-red-50 text-red-600">
        <ShieldBan className="h-6 w-6" />
      </div>
      <h2 className="mt-4 text-lg font-bold text-[#0F2336]">
        Giới hạn phân quyền RBAC — Không thể truy cập phân hệ này
      </h2>
      <p className="mt-2 text-sm text-slate-600">
        Vai trò hiện tại{' '}
        <code className="rounded bg-[#F8FAFC] px-1.5 py-0.5 font-mono text-[#0F2336] ring-1 ring-[#E2E8F0]">
          {role}
        </code>{' '}
        không nằm trong phạm vi được cấp phép. Theo nguyên tắc tối thiểu đặc quyền (Luật 91/2025),
        dữ liệu nghiệp vụ và PII của phân hệ này bị ẩn khỏi phiên làm việc.
      </p>

      <div className="mt-6 flex flex-wrap items-center justify-center gap-2">
        {allowedRoles.map((allowedRole) => (
          <button
            key={allowedRole}
            type="button"
            onClick={() => setRole(allowedRole)}
            className="rounded-lg border border-[#00A9C6]/35 bg-[#E0F4F8] px-3.5 py-2 text-xs font-semibold text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white"
          >
            Chuyển sang {allowedRole}
          </button>
        ))}
      </div>
    </div>
  );
}
