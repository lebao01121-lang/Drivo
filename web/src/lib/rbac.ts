export type AdminRole =
  | 'OPS_REVIEWER'
  | 'FINANCE_OPS'
  | 'DISPUTE_LEAD'
  | 'SUPER_ADMIN';

export type AdminSection =
  | 'overview'
  | 'ekyc'
  | 'vehicles'
  | 'bookings'
  | 'users'
  | 'promotions'
  | 'b2b_transport'
  | 'finance'
  | 'unit_economics'
  | 'antifraud'
  | 'trust_score'
  | 'security_gps'
  | 'security_soc'
  | 'gate3_scale'
  | 'disputes'
  | 'blacklist'
  | 'configs';

export type PiiRbacScope =
  | 'ekyc'
  | 'vehicle'
  | 'booking'
  | 'users'
  | 'b2b_transport'
  | 'finance'
  | 'dispute'
  | 'sos'
  | 'blacklist'
  | 'antifraud'
  | 'trust_score'
  | 'security_gps'
  | 'security_soc';

export interface RoleDefinition {
  role: AdminRole;
  label: string;
  operatorId: string;
  operatorName: string;
  operatorEmail: string;
  description: string;
  allowedSections: AdminSection[];
  canEditConfigs: boolean;
  canIssueBatchInsurance: boolean;
  canManageBlacklist: boolean;
  canRevealPiiFor: PiiRbacScope[];
  badgeClass: string;
}

export const ADMIN_ROLE_DEFINITIONS: Record<AdminRole, RoleDefinition> = {
  OPS_REVIEWER: {
    role: 'OPS_REVIEWER',
    label: 'OPS_REVIEWER (Hậu kiểm KYC, Xe & Trust)',
    operatorId: 'ops-review-014',
    operatorName: 'Trần Minh Quân',
    operatorEmail: 'ops@drivo.vn',
    description:
      'Hậu kiểm eKYC NFC/GPLX (BR-01), VNeID chủ xe, duyệt hồ sơ xe, bảo hiểm batch, danh bạ người dùng/đội xe, đối tác vận tải NĐ 158, Trust Score appeals và Blacklist.',
    allowedSections: [
      'overview',
      'ekyc',
      'vehicles',
      'bookings',
      'users',
      'b2b_transport',
      'trust_score',
      'gate3_scale',
      'blacklist',
    ],
    canEditConfigs: false,
    canIssueBatchInsurance: true,
    canManageBlacklist: true,
    canRevealPiiFor: [
      'ekyc',
      'vehicle',
      'booking',
      'users',
      'b2b_transport',
      'trust_score',
      'blacklist',
    ],
    badgeClass: 'bg-[#F2FBF7] text-[#059669] border-[#C6EFE0]',
  },
  FINANCE_OPS: {
    role: 'FINANCE_OPS',
    label: 'FINANCE_OPS (Kế toán, Thuế & Unit Econ)',
    operatorId: 'fin-ops-007',
    operatorName: 'Lê Thị Hồng Nhung',
    operatorEmail: 'finance@drivo.vn',
    description:
      'Đối soát Sổ cái kép T+1 ↔ TGTT, Unit Economics Gate 1/2 (CM1/CM2, Circuit Breaker), khuyến mãi CM2 Guard, đối soát B2B VAT, Anti-Fraud và Tax Engine NĐ 117.',
    allowedSections: [
      'overview',
      'bookings',
      'promotions',
      'b2b_transport',
      'finance',
      'unit_economics',
      'gate3_scale',
      'antifraud',
      'configs',
    ],
    canEditConfigs: false,
    canIssueBatchInsurance: false,
    canManageBlacklist: false,
    canRevealPiiFor: ['finance', 'booking', 'b2b_transport', 'antifraud'],
    badgeClass: 'bg-[#E0F4F8] text-[#008BA3] border-[#00A9C6]/35',
  },
  DISPUTE_LEAD: {
    role: 'DISPUTE_LEAD',
    label: 'DISPUTE_LEAD (Tranh chấp, GPS & SOS 24/7)',
    operatorId: 'disp-lead-003',
    operatorName: 'Phạm Quốc Bảo',
    operatorEmail: 'dispute@drivo.vn',
    description:
      'Phân xử WORM 16+ điểm, Loss of Use, Phạt nguội BR-08, giám sát đội xe GPS Anti-Theft (L1–L4), rà soát tài khoản rủi ro và Anti-Fraud.',
    allowedSections: [
      'overview',
      'bookings',
      'users',
      'disputes',
      'security_gps',
      'security_soc',
      'antifraud',
      'trust_score',
      'blacklist',
    ],
    canEditConfigs: false,
    canIssueBatchInsurance: false,
    canManageBlacklist: true,
    canRevealPiiFor: [
      'booking',
      'users',
      'dispute',
      'sos',
      'security_gps',
      'security_soc',
      'antifraud',
      'trust_score',
      'blacklist',
    ],
    badgeClass: 'bg-amber-50 text-amber-800 border-amber-200',
  },
  SUPER_ADMIN: {
    role: 'SUPER_ADMIN',
    label: 'SUPER_ADMIN (Quản trị hệ thống V2.0)',
    operatorId: 'super-admin-001',
    operatorName: 'Nguyễn Hoàng Nam',
    operatorEmail: 'superadmin@drivo.vn',
    description:
      'Toàn quyền điều hành V2.0: Người dùng/Fleet RBAC, Khuyến mãi CM2 Guard, B2B VAT & NĐ 158, Feature Flags Precondition, SOC 24/7 Dual-GPS, Gate 3 Scorecard & kiểm toán JIT PII.',
    allowedSections: [
      'overview',
      'ekyc',
      'vehicles',
      'bookings',
      'users',
      'promotions',
      'b2b_transport',
      'finance',
      'unit_economics',
      'gate3_scale',
      'antifraud',
      'trust_score',
      'security_gps',
      'security_soc',
      'disputes',
      'blacklist',
      'configs',
    ],
    canEditConfigs: true,
    canIssueBatchInsurance: true,
    canManageBlacklist: true,
    canRevealPiiFor: [
      'ekyc',
      'vehicle',
      'booking',
      'users',
      'b2b_transport',
      'finance',
      'dispute',
      'sos',
      'blacklist',
      'antifraud',
      'trust_score',
      'security_gps',
      'security_soc',
    ],
    badgeClass: 'bg-[#0F2336] text-white border-[#1B3654]',
  },
};

export function canAccessSection(role: AdminRole, section: AdminSection): boolean {
  return ADMIN_ROLE_DEFINITIONS[role].allowedSections.includes(section);
}

export function canRevealScope(role: AdminRole, scope: PiiRbacScope): boolean {
  return ADMIN_ROLE_DEFINITIONS[role].canRevealPiiFor.includes(scope);
}

export function findRoleByEmail(email: string): AdminRole | null {
  const normalized = email.trim().toLowerCase();
  const roles = Object.keys(ADMIN_ROLE_DEFINITIONS) as AdminRole[];
  for (const r of roles) {
    if (ADMIN_ROLE_DEFINITIONS[r].operatorEmail.toLowerCase() === normalized) {
      return r;
    }
  }
  return null;
}
