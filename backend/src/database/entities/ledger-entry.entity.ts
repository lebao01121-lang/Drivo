import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn } from 'typeorm';
import { LedgerAccountCode } from '../../common/domain.enums';

@Entity('ledger_entries')
export class LedgerEntryEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'journal_id', type: 'uuid' })
  journalId!: string;

  @Column({ name: 'account_code', type: 'enum', enum: LedgerAccountCode })
  accountCode!: LedgerAccountCode;

  @Column({ name: 'owner_id', type: 'uuid', nullable: true })
  ownerId!: string | null;

  @Column({ name: 'debit_vnd', type: 'bigint', default: '0' })
  debitVnd!: string;

  @Column({ name: 'credit_vnd', type: 'bigint', default: '0' })
  creditVnd!: string;

  @Column({ name: 'memo', type: 'varchar', length: 255, nullable: true })
  memo!: string | null;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;
}
