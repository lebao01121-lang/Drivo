import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn } from 'typeorm';

@Entity('ledger_journals')
export class LedgerJournalEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'reference_type', type: 'varchar', length: 64 })
  referenceType!: string;

  @Column({ name: 'reference_id', type: 'varchar', length: 128 })
  referenceId!: string;

  @Column({ name: 'idempotency_key', type: 'varchar', length: 128, unique: true })
  idempotencyKey!: string;

  @Column({ name: 'description', type: 'text' })
  description!: string;

  @Column({ name: 'total_debit_vnd', type: 'bigint' })
  totalDebitVnd!: string;

  @Column({ name: 'total_credit_vnd', type: 'bigint' })
  totalCreditVnd!: string;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;
}
