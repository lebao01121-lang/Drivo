export function maskIdentifier(value: string, prefixLen = 3, suffixLen = 4): string {
  const clean = value.trim();
  if (clean.length <= prefixLen + suffixLen) {
    return '*'.repeat(Math.max(clean.length, 4));
  }
  return `${clean.slice(0, prefixLen)}***${clean.slice(clean.length - suffixLen)}`;
}

export function maskPhoneNumber(phone: string): string {
  return maskIdentifier(phone, 4, 3);
}

export function maskCccd(cccd: string): string {
  return maskIdentifier(cccd, 3, 4);
}

export function maskBankAccount(accountNumber: string): string {
  return maskIdentifier(accountNumber, 2, 4);
}

export function maskLicensePlate(plate: string): string {
  return maskIdentifier(plate, 3, 2);
}

export function maskFullName(fullName: string): string {
  const parts = fullName.trim().split(/\s+/).filter(Boolean);
  if (parts.length <= 1) {
    return parts[0] ? `${parts[0][0]}***` : '***';
  }
  const first = parts[0];
  const last = parts[parts.length - 1];
  return `${first} *** ${last[0]}***`;
}
