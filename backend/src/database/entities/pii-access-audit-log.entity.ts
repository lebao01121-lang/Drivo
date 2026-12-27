import { Column, CreateDateColumn, Entity, Index, PrimaryGeneratedColumn } from 'typeorm';
import { AdminRole, PiiAccessReasonCode } from '../../common/domain.enums';

@Entity('pii_access_audit_logs')
@Index('idx_pii_access_audit_entity', ['entityType', 'entityId'])
@Index('idx_pii_access_audit_ticket', ['ticketId'])
export class PiiAccessAuditLogEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'operator_id', type: 'varchar', length: 128 })
  operatorId!: string;

  @Column({ name: 'operator_role', type: 'enum', enum: AdminRole })
  operatorRole!: AdminRole;

  @Column({ name: 'entity_type', type: 'varchar', length: 32 })
  entityType!: string;

  @Column({ name: 'entity_id', type: 'varchar', length: 128 })
  entityId!: string;

  @Column({ name: 'field_name', type: 'varchar', length: 64 })
  fieldName!: string;

  @Column({ name: 'reason_code', type: 'enum', enum: PiiAccessReasonCode })
  reasonCode!: PiiAccessReasonCode;

  @Column({ name: 'ticket_id', type: 'varchar', length: 128 })
  ticketId!: string;

  @Column({ name: 'reason', type: 'text' })
  reason!: string;

  @Column({ name: 'expires_at', type: 'timestamptz' })
  expiresAt!: Date;

  @Column({ name: 'previous_record_hash', type: 'varchar', length: 64 })
  previousRecordHash!: string;

  @Column({ name: 'record_hash', type: 'varchar', length: 64, unique: true })
  recordHash!: string;

  @CreateDateColumn({ name: 'logged_at', type: 'timestamptz' })
  loggedAt!: Date;
}
