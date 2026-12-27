const SENSITIVE_KEY_PATTERN =
  /^(?:cccd|cccdNumber|phone|phoneNumber|mobile|bankAccount|primaryBankAccount|accountNumber|bankAccountNumber|licensePlate|passport|passportNumber|mrzDocumentNumber|email|taxId|taxCodeMst|licenseNumber|gplxNumber|password|secret|authorization|x-firebase-appcheck|accessToken|refreshToken|apiKey)$/i;

const EMAIL_REGEX = /[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/gi;
const VN_PLATE_REGEX = /\b\d{2}[A-Z]{1,2}\d?-\d{3}\.?\d{2}\b/gi;
const VN_PHONE_REGEX = /(?:\+?84|0)(?:[\s._-]*[35789])(?:[\s._-]*\d){8}\b/g;
const CONTEXTUAL_BANK_REGEX =
  /\b(bank(?:[_\s-]*account)?|account(?:[_\s-]*(?:no|num|number))?|stk|so[_\s-]*tai[_\s-]*khoan)\s*([:=#])\s*\d[\d\s-]{7,18}\d\b/gi;
const STANDALONE_BANK_REGEX = /(?<!\d)(?!1[6-8]\d{11}(?!\d))\d{13,19}(?!\d)/g;
const CCCD_12_DIGIT_REGEX = /(?<!\d)\d{3}[\s-]?\d{3}[\s-]?\d{3}[\s-]?\d{3}(?!\d)/g;
const CONTEXTUAL_PASSPORT_REGEX =
  /\b(passport(?:[_\s-]*(?:no|num|number))?|ho[_\s-]*chieu|mrz)\s*([:=#])\s*[A-Z0-9]{7,10}\b/gi;
const STANDALONE_PASSPORT_REGEX = /\b(?:[A-Z]\d{7,8}|[A-Z]{2}\d{6,7})\b/g;

export class PiiRedactorUtil {
  static redactString(input: string): string {
    if (!input) {
      return input;
    }
    return input
      .replace(EMAIL_REGEX, '[REDACTED_EMAIL]')
      .replace(VN_PLATE_REGEX, '[REDACTED_PLATE]')
      .replace(VN_PHONE_REGEX, '[REDACTED_PHONE]')
      .replace(CONTEXTUAL_BANK_REGEX, '$1$2[REDACTED_BANK_ACCOUNT]')
      .replace(STANDALONE_BANK_REGEX, '[REDACTED_BANK_ACCOUNT]')
      .replace(CCCD_12_DIGIT_REGEX, '[REDACTED_CCCD]')
      .replace(CONTEXTUAL_PASSPORT_REGEX, '$1$2[REDACTED_PASSPORT]')
      .replace(STANDALONE_PASSPORT_REGEX, '[REDACTED_PASSPORT]');
  }

  static redactObject<T>(value: T, depth = 0): T {
    if (depth > 12 || value === null || value === undefined) {
      return value;
    }
    if (typeof value === 'string') {
      return this.redactString(value) as unknown as T;
    }
    if (Array.isArray(value)) {
      return value.map((item) => this.redactObject(item, depth + 1)) as unknown as T;
    }
    if (typeof value === 'object') {
      const result: Record<string, unknown> = {};
      for (const [key, val] of Object.entries(value as Record<string, unknown>)) {
        if (SENSITIVE_KEY_PATTERN.test(key)) {
          result[key] = '[REDACTED]';
        } else {
          result[key] = this.redactObject(val, depth + 1);
        }
      }
      return result as T;
    }
    return value;
  }

  static containsPii(text: string): boolean {
    if (!text) {
      return false;
    }
    return this.redactString(text) !== text;
  }

  static formatSafeJsonLog(
    level: 'INFO' | 'WARN' | 'ERROR' | 'ALERT',
    event: string,
    payload?: Record<string, unknown>,
  ): string {
    const safePayload = payload ? this.redactObject(payload) : {};
    return JSON.stringify({
      timestamp: new Date().toISOString(),
      level,
      event: this.redactString(event),
      ...safePayload,
    });
  }
}
