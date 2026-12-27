export function formatVnd(amount: number): string {
  const rounded = Math.round(amount);
  const formatted = new Intl.NumberFormat('vi-VN').format(rounded);
  return `${formatted} đ`;
}

export function formatPercent(rate: number, fractionDigits = 1): string {
  const pct = rate * 100;
  const fixed = Number.isInteger(pct) ? pct.toString() : pct.toFixed(fractionDigits);
  return `${fixed.replace('.', ',')}%`;
}

export function formatVietnamDateTime(isoString: string): string {
  try {
    const date = new Date(isoString);
    return new Intl.DateTimeFormat('vi-VN', {
      timeZone: 'Asia/Ho_Chi_Minh',
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit',
      hour12: false,
    }).format(date);
  } catch {
    return isoString;
  }
}

export function formatVietnamDate(isoString: string): string {
  try {
    const date = new Date(isoString);
    return new Intl.DateTimeFormat('vi-VN', {
      timeZone: 'Asia/Ho_Chi_Minh',
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
    }).format(date);
  } catch {
    return isoString;
  }
}

export function daysUntil(isoDate: string): number {
  const now = Date.now();
  const target = new Date(isoDate).getTime();
  return Math.ceil((target - now) / (1000 * 60 * 60 * 24));
}
