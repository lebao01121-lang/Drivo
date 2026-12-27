import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn, UpdateDateColumn } from 'typeorm';

@Entity('holiday_deposits')
export class HolidayDepositEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'owner_id', type: 'uuid' })
  ownerId!: string;

  @Column({ name: 'holiday_period_code', type: 'varchar', length: 64 })
  holidayPeriodCode!: string;

  @Column({ name: 'deposited_at_psp_vnd', type: 'bigint' })
  depositedAtPspVnd!: string;

  @Column({ name: 'remaining_vnd', type: 'bigint' })
  remainingVnd!: string;

  @Column({ name: 'status', type: 'varchar', length: 32, default: 'ACTIVE' })
  status!: 'ACTIVE' | 'PARTIALLY_DEDUCTED' | 'REFUNDED';

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt!: Date;
}
