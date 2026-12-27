'use client';

import { useRouter } from 'next/navigation';
import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from 'react';
import {
  adminLogoutRequest,
  fetchPiiAuditLogs,
  fetchSystemConfigs,
  saveSystemConfig,
} from '@/lib/api-client';
import { OFFLINE_PREVIEW_SYSTEM_CONFIGS } from '@/lib/offline-preview';
import {
  ADMIN_ROLE_DEFINITIONS,
  type AdminRole,
  type RoleDefinition,
} from '@/lib/rbac';
import type {
  AdminAuthSession,
  DataSourceMode,
  PiiAuditLogEntry,
  SystemConfigItem,
} from '@/lib/types';

export const ADMIN_SESSION_STORAGE_KEY = 'drivo_admin_session_v1';

export interface AdminContextValue {
  role: AdminRole;
  roleDef: RoleDefinition;
  setRole: (role: AdminRole) => void;
  configs: SystemConfigItem[];
  configSource: DataSourceMode;
  configLoading: boolean;
  refreshConfigs: () => Promise<void>;
  updateConfigValue: (
    key: string,
    value: number,
    description?: string,
  ) => Promise<{ ok: boolean; source: DataSourceMode; message: string }>;
  auditLogs: PiiAuditLogEntry[];
  appendAuditLog: (entry: PiiAuditLogEntry) => void;
  isAuditDrawerOpen: boolean;
  setAuditDrawerOpen: (open: boolean) => void;
  isAuthenticated: boolean;
  authReady: boolean;
  session: AdminAuthSession | null;
  loginWithSession: (session: AdminAuthSession) => void;
  quickDevLogin: (role: AdminRole) => void;
  signOut: () => Promise<void>;
}

const VALID_ROLES = new Set<AdminRole>([
  'OPS_REVIEWER',
  'FINANCE_OPS',
  'DISPUTE_LEAD',
  'SUPER_ADMIN',
]);

function isValidAdminSession(raw: unknown): raw is AdminAuthSession {
  if (!raw || typeof raw !== 'object') return false;
  const candidate = raw as Partial<AdminAuthSession>;
  if (
    typeof candidate.sessionToken !== 'string' ||
    candidate.sessionToken.trim().length === 0 ||
    typeof candidate.expiresAt !== 'string' ||
    typeof candidate.operatorId !== 'string' ||
    typeof candidate.operatorName !== 'string' ||
    typeof candidate.email !== 'string' ||
    typeof candidate.auditId !== 'string' ||
    typeof candidate.role !== 'string' ||
    !VALID_ROLES.has(candidate.role as AdminRole)
  ) {
    return false;
  }
  const expiresMs = new Date(candidate.expiresAt).getTime();
  return Number.isFinite(expiresMs) && expiresMs > Date.now();
}

function readStoredSession(): AdminAuthSession | null {
  if (typeof window === 'undefined') return null;
  try {
    const raw = window.sessionStorage.getItem(ADMIN_SESSION_STORAGE_KEY);
    if (!raw) return null;
    const parsed: unknown = JSON.parse(raw);
    if (isValidAdminSession(parsed)) {
      return parsed;
    }
    window.sessionStorage.removeItem(ADMIN_SESSION_STORAGE_KEY);
    return null;
  } catch {
    return null;
  }
}

function persistSession(session: AdminAuthSession): void {
  if (typeof window === 'undefined') return;
  try {
    window.sessionStorage.setItem(ADMIN_SESSION_STORAGE_KEY, JSON.stringify(session));
  } catch {
    // Ignore storage quota or private-mode restrictions cleanly
  }
}

function clearStoredSession(): void {
  if (typeof window === 'undefined') return;
  try {
    window.sessionStorage.removeItem(ADMIN_SESSION_STORAGE_KEY);
  } catch {
    // Ignore storage errors cleanly
  }
}

const AdminContext = createContext<AdminContextValue | null>(null);

export function AdminProvider({ children }: { children: ReactNode }) {
  const router = useRouter();
  const [role, setRoleState] = useState<AdminRole>('SUPER_ADMIN');
  const [session, setSession] = useState<AdminAuthSession | null>(null);
  const [authReady, setAuthReady] = useState<boolean>(false);
  const [configs, setConfigs] = useState<SystemConfigItem[]>(
    OFFLINE_PREVIEW_SYSTEM_CONFIGS,
  );
  const [configSource, setConfigSource] = useState<DataSourceMode>('offline_preview');
  const [configLoading, setConfigLoading] = useState<boolean>(false);
  const [auditLogs, setAuditLogs] = useState<PiiAuditLogEntry[]>([]);
  const [isAuditDrawerOpen, setAuditDrawerOpen] = useState<boolean>(false);

  const isAuthenticated = session !== null;

  useEffect(() => {
    const restored = readStoredSession();
    if (restored) {
      setSession(restored);
      setRoleState(restored.role);
    } else {
      setSession(null);
    }
    setAuthReady(true);
  }, []);

  const roleDef = useMemo<RoleDefinition>(() => {
    const base = ADMIN_ROLE_DEFINITIONS[role];
    if (session && session.role === role) {
      return {
        ...base,
        operatorId: session.operatorId,
        operatorName: session.operatorName,
        operatorEmail: session.email,
      };
    }
    return base;
  }, [role, session]);

  const loginWithSession = useCallback((nextSession: AdminAuthSession) => {
    persistSession(nextSession);
    setSession(nextSession);
    setRoleState(nextSession.role);
    setAuthReady(true);
  }, []);

  const quickDevLogin = useCallback(
    (targetRole: AdminRole) => {
      const def = ADMIN_ROLE_DEFINITIONS[targetRole];
      const devSession: AdminAuthSession = {
        sessionToken: `drivo-dev-sess-${targetRole.toLowerCase()}-${Date.now().toString(36)}`,
        expiresAt: new Date(Date.now() + 8 * 60 * 60 * 1000).toISOString(),
        operatorId: def.operatorId,
        operatorName: def.operatorName,
        email: def.operatorEmail,
        role: targetRole,
        auditId: `AUTH-DEV-${Date.now().toString(36).toUpperCase()}`,
      };
      loginWithSession(devSession);
    },
    [loginWithSession],
  );

  const setRole = useCallback(
    (nextRole: AdminRole) => {
      const previousRole = role;
      setRoleState(nextRole);
      if (session && nextRole !== previousRole) {
        const nextDef = ADMIN_ROLE_DEFINITIONS[nextRole];
        const updatedSession: AdminAuthSession = {
          ...session,
          role: nextRole,
          operatorId: nextDef.operatorId,
          operatorName: nextDef.operatorName,
          email: nextDef.operatorEmail,
        };
        setSession(updatedSession);
        persistSession(updatedSession);
        setAuditLogs((prev) => [
          {
            auditId: `ROLE-SW-${Date.now().toString(36).toUpperCase()}`,
            operatorId: nextDef.operatorId,
            operatorName: nextDef.operatorName,
            operatorRole: nextRole,
            entityType: 'USER',
            entityId: nextDef.operatorId,
            fieldName: 'FULL_NAME',
            reason: `Chuyển ngữ cảnh RBAC từ ${previousRole} sang ${nextRole} (${nextDef.operatorEmail}).`,
            loggedAt: new Date().toISOString(),
            source: configSource,
          },
          ...prev,
        ]);
      }
    },
    [configSource, role, session],
  );

  const signOut = useCallback(async () => {
    const activeOperatorId = session?.operatorId ?? ADMIN_ROLE_DEFINITIONS[role].operatorId;
    const activeToken = session?.sessionToken;
    try {
      await adminLogoutRequest(role, activeOperatorId, activeToken);
    } finally {
      clearStoredSession();
      setSession(null);
      setAuditDrawerOpen(false);
      router.replace('/admin/login');
    }
  }, [role, router, session]);

  const refreshConfigs = useCallback(async () => {
    setConfigLoading(true);
    const result = await fetchSystemConfigs(role);
    setConfigs(result.data);
    setConfigSource(result.source);
    setConfigLoading(false);
  }, [role]);

  useEffect(() => {
    if (!authReady || !isAuthenticated) {
      setConfigLoading(false);
      return;
    }

    let active = true;
    void (async () => {
      setConfigLoading(true);
      const [cfgRes, auditRes] = await Promise.all([
        fetchSystemConfigs(role),
        fetchPiiAuditLogs(role),
      ]);
      if (!active) return;
      setConfigs(cfgRes.data);
      setConfigSource(cfgRes.source);
      setConfigLoading(false);

      if (auditRes.source === 'live' && auditRes.data.length > 0) {
        setAuditLogs((prev) => {
          const existingIds = new Set(prev.map((item) => item.auditId));
          const merged = [
            ...prev,
            ...auditRes.data.filter((item) => !existingIds.has(item.auditId)),
          ];
          return merged.sort((a, b) => b.loggedAt.localeCompare(a.loggedAt));
        });
      }
    })();

    return () => {
      active = false;
    };
  }, [authReady, isAuthenticated, role]);

  const updateConfigValue = useCallback(
    async (key: string, value: number, description?: string) => {
      const target = configs.find((item) => item.key === key);
      if (!target) {
        return {
          ok: false,
          source: configSource,
          message: `Không tìm thấy khóa cấu hình ${key}.`,
        };
      }
      if (!Number.isFinite(value) || value < target.min || value > target.max) {
        return {
          ok: false,
          source: configSource,
          message: `Giá trị phải nằm trong khoảng [${target.min}, ${target.max}].`,
        };
      }

      const res = await saveSystemConfig(role, key, value, description ?? target.description);

      setConfigs((prev) =>
        prev.map((item) =>
          item.key === key
            ? {
                ...item,
                value: res.data.value,
                updatedAt: res.data.updatedAt,
                updatedBy: roleDef.operatorId,
              }
            : item,
        ),
      );
      setConfigSource(res.source);

      return {
        ok: true,
        source: res.source,
        message:
          res.source === 'live'
            ? `Đã lưu tham số ${key} lên Backend thành công.`
            : `Backend cục bộ đang tắt — đã cập nhật ${key} trên phiên xem trước cục bộ (áp dụng ngay cho màn Tài chính).`,
      };
    },
    [configs, configSource, role, roleDef.operatorId],
  );

  const appendAuditLog = useCallback((entry: PiiAuditLogEntry) => {
    setAuditLogs((prev) => [entry, ...prev]);
  }, []);

  const value = useMemo<AdminContextValue>(
    () => ({
      role,
      roleDef,
      setRole,
      configs,
      configSource,
      configLoading,
      refreshConfigs,
      updateConfigValue,
      auditLogs,
      appendAuditLog,
      isAuditDrawerOpen,
      setAuditDrawerOpen,
      isAuthenticated,
      authReady,
      session,
      loginWithSession,
      quickDevLogin,
      signOut,
    }),
    [
      role,
      roleDef,
      setRole,
      configs,
      configSource,
      configLoading,
      refreshConfigs,
      updateConfigValue,
      auditLogs,
      appendAuditLog,
      isAuditDrawerOpen,
      isAuthenticated,
      authReady,
      session,
      loginWithSession,
      quickDevLogin,
      signOut,
    ],
  );

  return <AdminContext.Provider value={value}>{children}</AdminContext.Provider>;
}

export function useAdminContext(): AdminContextValue {
  const ctx = useContext(AdminContext);
  if (!ctx) {
    throw new Error('useAdminContext must be used inside AdminProvider');
  }
  return ctx;
}
