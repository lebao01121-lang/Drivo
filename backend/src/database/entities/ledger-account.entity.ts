import { Column, CreateDateColumn, Entity, Index, PrimaryGeneratedColumn } from 'typeorm';
import { LedgerAccountCode, LedgerAccountType } from '../../common/domain.enums';

@Entity('ledger_accounts')
@Index(['accountCode', 'ownerId'], { unique: true })
export class LedgerAccountEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'account_code', type: 'enum', enum: LedgerAccountCode })
  accountCode!: LedgerAccountCode;

  @Column({ name: 'account_type', type: 'enum', enum: LedgerAccountType })
  accountType!: LedgerAccountType;

  @Column({ name: 'owner_id', type: 'uuid', nullable: true })
  ownerId!: string | null;

  @Column({ name: 'display_label', type: 'varchar', length: 160 })
  displayLabel!: string;

  @Column({ name: 'currency', type: 'varchar', length: 8, default: 'VND' })
  currency!: string;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;
}
