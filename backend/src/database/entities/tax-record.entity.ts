import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn } from 'typeorm';

@Entity('tax_records')
export class TaxRecordEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'booking_id', type: 'uuid' })
  bookingId!: string;

  @Column({ name: 'owner_id', type: 'uuid' })
  ownerId!: string;

  @Column({ name: 'period_ym', type: 'varchar', length: 7 })
  periodYm!: string;

  @Column({ name: 'record_type', type: 'varchar', length: 32 })
  recordType!: 'WITHHOLDING' | 'REFUND_ADJUSTMENT';

  @Column({ name: 'owner_gross_vnd', type: 'bigint' })
  ownerGrossVnd!: string;

  @Column({ name: 'vat_rate', type: 'double precision' })
  vatRate!: number;

  @Column({ name: 'pit_rate', type: 'double precision' })
  pitRate!: number;

  @Column({ name: 'vat_amount_vnd', type: 'bigint' })
  vatAmountVnd!: string;

  @Column({ name: 'pit_amount_vnd', type: 'bigint' })
  pitAmountVnd!: string;

  @Column({ name: 'total_tax_vnd', type: 'bigint' })
  totalTaxVnd!: string;

  @Column({ name: 'ledger_journal_id', type: 'uuid' })
  ledgerJournalId!: string;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;
}
