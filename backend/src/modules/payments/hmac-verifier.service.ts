import { Injectable } from '@nestjs/common';
import { createHmac, timingSafeEqual } from 'node:crypto';

export interface PspIpnSignablePayload {
  pspTransactionId: string;
  intentId: string;
  bookingId: string;
  amountVnd: number;
  status: 'SUCCEEDED' | 'FAILED';
  paidAt: string;
}

@Injectable()
export class HmacVerifierService {
  private getSigningKey(): string {
    return (
      process.env.PSP_WEBHOOK_HMAC_KEY ??
      'local_dev_psp_hmac_placeholder_change_me'
    );
  }

  buildCanonicalString(payload: PspIpnSignablePayload): string {
    return [
      payload.pspTransactionId,
      payload.intentId,
      payload.bookingId,
      String(payload.amountVnd),
      payload.status,
      payload.paidAt,
    ].join('|');
  }

  sign(payload: PspIpnSignablePayload): string {
    return createHmac('sha256', this.getSigningKey())
      .update(this.buildCanonicalString(payload))
      .digest('hex');
  }

  verify(payload: PspIpnSignablePayload, providedSignature: string | undefined): boolean {
    if (!providedSignature || !/^[a-f0-9]{64}$/i.test(providedSignature.trim())) {
      return false;
    }
    const expected = Buffer.from(this.sign(payload), 'hex');
    const actual = Buffer.from(providedSignature.trim().toLowerCase(), 'hex');
    if (expected.length !== actual.length) {
      return false;
    }
    return timingSafeEqual(expected, actual);
  }
}
