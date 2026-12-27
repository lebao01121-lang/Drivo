import { ForbiddenException, Injectable } from '@nestjs/common';
import { createHash, randomUUID } from 'node:crypto';
import { AdminRole, PiiAccessReasonCode } from '../../common/domain.enums';

export type PiiAccessEntityType = 'USER' | 'EKYC' | 'VEHICLE' | 'BOOKING' | 'B2B_ACCOUNT';

export type PiiAccessFieldName =
  | 'CCCD_NUMBER'
  | 'GPLX_NUMBER'
  | 'PASSPORT_NUMBER'
  | 'TAX_ID_MST'
  | 'PHONE_NUMBER'
  | 'BANK_ACCOUNT'
  | 'LICENSE_PLATE'
  | 'FULL_NAME';

export interface PiiAccessAuditRecord {
  auditId: string;
  operatorId: string;
  operatorRole: AdminRole;
  entityType: PiiAccessEntityType;
  entityId: string;
  fieldName: PiiAccessFieldName;
  reasonCode: PiiAccessReasonCode;
  ticketId: string;
  reason: string;
  expiresAt: string;
  loggedAt: string;
  previousRecordHash: string;
  recordHash: string;
}

/**
 * Append-only, tamper-evident audit store backing `pii_access_audit_logs`
 * (Law 91/2025 personal data protection compliance).
 */
@Injectable()
export class PiiAccessAuditService {
  private readonly records: Readonly<PiiAccessAuditRecord>[] = [];

  append(input: {
    operatorId: string;
    operatorRole: AdminRole;
    entityType: PiiAccessEntityType;
    entityId: string;
    fieldName: PiiAccessFieldName;
    reasonCode: PiiAccessReasonCode;
    ticketId: string;
    reason: string;
    expiresAt: string;
  }): Readonly<PiiAccessAuditRecord> {
    const auditId = randomUUID();
    const loggedAt = new Date().toISOString();
    const previousRecordHash =
      this.records.length > 0 ? this.records[this.records.length - 1].recordHash : 'GENESIS';

    const canonical = [
      auditId,
      input.operatorId,
      input.operatorRole,
      input.entityType,
      input.entityId,
      input.fieldName,
      input.reasonCode,
      input.ticketId,
      input.reason,
      input.expiresAt,
      loggedAt,
      previousRecordHash,
    ].join('|');

    const recordHash = createHash('sha256').update(canonical).digest('hex');

    const entry: Readonly<PiiAccessAuditRecord> = Object.freeze({
      auditId,
      operatorId: input.operatorId,
      operatorRole: input.operatorRole,
      entityType: input.entityType,
      entityId: input.entityId,
      fieldName: input.fieldName,
      reasonCode: input.reasonCode,
      ticketId: input.ticketId,
      reason: input.reason,
      expiresAt: input.expiresAt,
      loggedAt,
      previousRecordHash,
      recordHash,
    });

    this.records.push(entry);
    return entry;
  }

  listAll(): readonly Readonly<PiiAccessAuditRecord>[] {
    return Object.freeze([...this.records]);
  }

  verifyHashChain(): { valid: boolean; totalRecords: number; brokenAtIndex: number | null } {
    let expectedPrev = 'GENESIS';
    for (let i = 0; i < this.records.length; i += 1) {
      const rec = this.records[i];
      if (rec.previousRecordHash !== expectedPrev) {
        return { valid: false, totalRecords: this.records.length, brokenAtIndex: i };
      }
      const canonical = [
        rec.auditId,
        rec.operatorId,
        rec.operatorRole,
        rec.entityType,
        rec.entityId,
        rec.fieldName,
        rec.reasonCode,
        rec.ticketId,
        rec.reason,
        rec.expiresAt,
        rec.loggedAt,
        rec.previousRecordHash,
      ].join('|');
      const recomputed = createHash('sha256').update(canonical).digest('hex');
      if (recomputed !== rec.recordHash) {
        return { valid: false, totalRecords: this.records.length, brokenAtIndex: i };
      }
      expectedPrev = rec.recordHash;
    }
    return { valid: true, totalRecords: this.records.length, brokenAtIndex: null };
  }

  updateAuditLog(_auditId: string, _patch: Record<string, unknown>): never {
    throw new ForbiddenException({
      code: 'PII_AUDIT_LOG_IMMUTABLE_APPEND_ONLY',
      message:
        'pii_access_audit_logs is strictly append-only under Law 91/2025; UPDATE operations are forbidden.',
    });
  }

  deleteAuditLog(_auditId: string): never {
    throw new ForbiddenException({
      code: 'PII_AUDIT_LOG_IMMUTABLE_APPEND_ONLY',
      message:
        'pii_access_audit_logs is strictly append-only under Law 91/2025; DELETE operations are forbidden.',
    });
  }
}
