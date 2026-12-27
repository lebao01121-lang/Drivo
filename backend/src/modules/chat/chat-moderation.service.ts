import { Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';

export interface ModerationResult {
  blocked: boolean;
  reason: string | null;
  sanitizedContent: string;
}

export interface ChatMessageRecord {
  id: string;
  bookingId: string;
  senderId: string;
  messageType: string;
  content: string;
  blocked: boolean;
  moderationReason: string | null;
  createdAt: string;
}

const VIETNAMESE_DIGIT_WORDS = new Set([
  'khong',
  'ko',
  'o',
  'mot',
  'hai',
  'ba',
  'bon',
  'tu',
  'nam',
  'lam',
  'sau',
  'bay',
  'tam',
  'chin',
]);

@Injectable()
export class ChatModerationService {
  private readonly messagesByBooking = new Map<string, ChatMessageRecord[]>();

  moderate(rawContent: string): ModerationResult {
    const normalized = this.stripVietnameseDiacritics(rawContent).toLowerCase();

    // 1. Numeric phone numbers (VN 10-11 digits or +84 with separators)
    const numericPhoneRegex = /(?:\+?84|0)[\s._-]*[35789](?:[\s._-]*\d){7,9}/i;
    const digitsOnly = rawContent.replace(/\D/g, '');
    const obfuscatedVnPhone = /(?:^|[^\d])(?:84|0)[35789]\d{8}(?:[^\d]|$)/.test(digitsOnly);

    if (numericPhoneRegex.test(rawContent) || obfuscatedVnPhone) {
      return {
        blocked: true,
        reason: 'PHONE_NUMBER_BLOCKED_BR09',
        sanitizedContent:
          '[Tin nhắn bị chặn bởi hệ thống kiểm duyệt Drivo: không chia sẻ số điện thoại ngoài ứng dụng — vui lòng dùng Chat hoặc Gọi qua số ảo]',
      };
    }

    // 2. Spoken/Vietnamese word-based phone numbers (>= 7 consecutive/clustered digit words)
    const tokens = normalized
      .replace(/[^a-z0-9\s]/g, ' ')
      .split(/\s+/)
      .filter(Boolean);
    let maxRun = 0;
    let currentRun = 0;
    for (const token of tokens) {
      if (VIETNAMESE_DIGIT_WORDS.has(token) || /^\d+$/.test(token)) {
        currentRun += /^\d+$/.test(token) ? token.length : 1;
        if (currentRun > maxRun) {
          maxRun = currentRun;
        }
      } else {
        currentRun = 0;
      }
    }
    if (maxRun >= 7) {
      return {
        blocked: true,
        reason: 'VIETNAMESE_WORD_PHONE_BLOCKED_BR09',
        sanitizedContent:
          '[Tin nhắn bị chặn bởi hệ thống kiểm duyệt Drivo: phát hiện số điện thoại dạng chữ]',
      };
    }

    // 3. Social / off-platform links & circumvention triggers
    const socialLinkRegex =
      /\b(?:zalo(?:\.me)?|zl\.me|facebook\.com|fb\.com|fb\.me|m\.me|t\.me|telegram|whatsapp|viber|instagram\.com|tiktok\.com|ket\s*ban\s*zl|nhan\s*zalo)\b/i;
    if (socialLinkRegex.test(normalized)) {
      return {
        blocked: true,
        reason: 'SOCIAL_LINK_OR_OFF_PLATFORM_BLOCKED_BR09',
        sanitizedContent:
          '[Tin nhắn bị chặn bởi hệ thống kiểm duyệt Drivo: không chia sẻ liên kết mạng xã hội hoặc kênh liên hệ ngoài sàn]',
      };
    }

    return {
      blocked: false,
      reason: null,
      sanitizedContent: rawContent.trim(),
    };
  }

  moderateAttachment(input: {
    extractedOcrText: string;
    containsQrCode: boolean;
    qrPayloadSample?: string;
  }): ModerationResult {
    if (input.containsQrCode) {
      const sample = (input.qrPayloadSample ?? '').toLowerCase();
      if (
        sample.includes('zalo') ||
        sample.includes('000201') ||
        sample.includes('vietqr') ||
        sample.includes('fb.com') ||
        sample.length === 0
      ) {
        return {
          blocked: true,
          reason: 'IMAGE_QR_OFF_PLATFORM_BLOCKED_V15',
          sanitizedContent:
            '[Ảnh bị chặn bởi bộ lọc AI/OCR Drivo: phát hiện mã QR liên hệ / chuyển khoản ngoài sàn]',
        };
      }
    }

    const ocrCheck = this.moderate(input.extractedOcrText);
    if (ocrCheck.blocked) {
      return {
        blocked: true,
        reason: `IMAGE_OCR_${ocrCheck.reason}`,
        sanitizedContent:
          '[Ảnh bị chặn bởi bộ lọc AI/OCR Drivo: phát hiện số điện thoại hoặc liên kết ngoài sàn trong hình ảnh]',
      };
    }

    return {
      blocked: false,
      reason: null,
      sanitizedContent: 'ATTACHMENT_APPROVED',
    };
  }

  sendMessage(
    bookingId: string,
    senderId: string,
    content: string,
    messageType = 'TEXT',
  ): ChatMessageRecord {
    const moderation = this.moderate(content);
    const record: ChatMessageRecord = {
      id: randomUUID(),
      bookingId,
      senderId,
      messageType,
      content: moderation.sanitizedContent,
      blocked: moderation.blocked,
      moderationReason: moderation.reason,
      createdAt: new Date().toISOString(),
    };
    const list = this.messagesByBooking.get(bookingId) ?? [];
    list.push(record);
    this.messagesByBooking.set(bookingId, list);
    return record;
  }

  listMessages(bookingId: string): ChatMessageRecord[] {
    return this.messagesByBooking.get(bookingId) ?? [];
  }

  private stripVietnameseDiacritics(input: string): string {
    return input
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/đ/g, 'd')
      .replace(/Đ/g, 'D');
  }
}
