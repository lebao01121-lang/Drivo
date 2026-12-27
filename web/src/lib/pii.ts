/**
 * Canonical OpenAPI v2.0 PII field names & reason codes (`POST /v1/admin/pii-reveal`)
 * plus UI helper alias for legacy `TAX_ID`.
 */
export type OpenApiPiiEntityType = 'USER' | 'EKYC' | 'VEHICLE' | 'BOOKING' | 'B2B_ACCOUNT';

export type OpenApiPiiFieldName =
  | 'CCCD_NUMBER'
  | 'GPLX_NUMBER'
  | 'PASSPORT_NUMBER'
  | 'TAX_ID_MST'
  | 'PHONE_NUMBER'
  | 'BANK_ACCOUNT'
  | 'LICENSE_PLATE'
  | 'FULL_NAME';

export type PiiFieldType = OpenApiPiiFieldName | 'TAX_ID';

export type OpenApiPiiReasonCode =
  | 'EKYC_MANUAL_REVIEW'
  | 'DISPUTE_INVESTIGATION'
  | 'SOS_EMERGENCY_CALL'
  | 'POLICE_LEGAL_PACK'
  | 'TAX_AUDIT'
  | 'ANTIFRAUD_REVIEW';

export function toOpenApiPiiFieldName(field: PiiFieldType): OpenApiPiiFieldName {
  if (field === 'TAX_ID') {
    return 'TAX_ID_MST';
  }
  return field;
}

export function mapReasonCategoryToCode(category: string): OpenApiPiiReasonCode {
  const normalized = category.trim().toUpperCase();
  if (
    normalized === 'EKYC_MANUAL_REVIEW' ||
    normalized === 'DISPUTE_INVESTIGATION' ||
    normalized === 'SOS_EMERGENCY_CALL' ||
    normalized === 'POLICE_LEGAL_PACK' ||
    normalized === 'TAX_AUDIT' ||
    normalized === 'ANTIFRAUD_REVIEW'
  ) {
    return normalized;
  }

  const lower = category.toLowerCase();
  if (lower.includes('sos') || lower.includes('khẩn cấp') || lower.includes('overdue')) {
    return 'SOS_EMERGENCY_CALL';
  }
  if (lower.includes('công an') || lower.includes('police') || lower.includes('pháp lý')) {
    return 'POLICE_LEGAL_PACK';
  }
  if (lower.includes('thuế') || lower.includes('mst') || lower.includes('đối soát') || lower.includes('tax')) {
    return 'TAX_AUDIT';
  }
  if (lower.includes('tranh chấp') || lower.includes('phạt nguội') || lower.includes('dispute')) {
    return 'DISPUTE_INVESTIGATION';
  }
  if (lower.includes('gian lận') || lower.includes('antifraud') || lower.includes('blacklist')) {
    return 'ANTIFRAUD_REVIEW';
  }
  return 'EKYC_MANUAL_REVIEW';
}

export function maskCccd(raw: string): string {
  const digits = raw.replace(/\s+/g, '');
  if (digits.length < 7) return '***';
  return `${digits.slice(0, 3)}***${digits.slice(-4)}`;
}

export function maskPhone(raw: string): string {
  const digits = raw.replace(/\s+/g, '');
  if (digits.length < 7) return '***';
  return `${digits.slice(0, 3)}***${digits.slice(-4)}`;
}

export function maskBankAccount(raw: string): string {
  const clean = raw.replace(/\s+/g, '');
  if (clean.length < 8) return '****';
  return `${clean.slice(0, 4)}***${clean.slice(-4)}`;
}

export function maskLicensePlate(raw: string): string {
  const clean = raw.trim();
  if (clean.length < 6) return '***';
  return `${clean.slice(0, 4)}***${clean.slice(-2)}`;
}

export function maskFullName(raw: string): string {
  const parts = raw.trim().split(/\s+/);
  if (parts.length <= 1) return `${raw.slice(0, 1)}***`;
  const first = parts[0] ?? '';
  const last = parts[parts.length - 1] ?? '';
  return `${first} *** ${last}`;
}

export function maskPiiByType(type: PiiFieldType, raw: string): string {
  switch (type) {
    case 'CCCD_NUMBER':
    case 'GPLX_NUMBER':
    case 'PASSPORT_NUMBER':
    case 'TAX_ID_MST':
    case 'TAX_ID':
      return maskCccd(raw);
    case 'PHONE_NUMBER':
      return maskPhone(raw);
    case 'BANK_ACCOUNT':
      return maskBankAccount(raw);
    case 'LICENSE_PLATE':
      return maskLicensePlate(raw);
    case 'FULL_NAME':
      return maskFullName(raw);
  }
}

export const PII_FIELD_LABELS: Record<PiiFieldType, string> = {
  CCCD_NUMBER: 'Số CCCD gắn chip',
  PHONE_NUMBER: 'Số điện thoại',
  BANK_ACCOUNT: 'Tài khoản ngân hàng chính chủ',
  LICENSE_PLATE: 'Biển kiểm soát',
  FULL_NAME: 'Họ tên pháp lý',
  GPLX_NUMBER: 'Số GPLX',
  PASSPORT_NUMBER: 'Số Hộ chiếu ICAO 9303',
  TAX_ID_MST: 'Mã số thuế cá nhân (MST)',
  TAX_ID: 'Mã số thuế / Số định danh',
};
