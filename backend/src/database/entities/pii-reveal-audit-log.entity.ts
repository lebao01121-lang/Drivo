import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn } from 'typeorm';
import { AdminRole } from '../../common/domain.enums';

@Entity('pii_reveal_audit_logs')
export class PiiRevealAuditLogEntity {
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

  @Column({ name: 'reason', type: 'text' })
  reason!: string;

  @CreateDateColumn({ name: 'logged_at', type: 'timestamptz' })
  loggedAt!: Date;
}
