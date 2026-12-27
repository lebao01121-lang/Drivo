import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn, UpdateDateColumn } from 'typeorm';

@Entity('rolling_reserves')
export class RollingReserveEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'owner_id', type: 'uuid' })
  ownerId!: string;

  @Column({ name: 'booking_id', type: 'uuid' })
  bookingId!: string;

  @Column({ name: 'amount_vnd', type: 'bigint' })
  amountVnd!: string;

  @Column({ name: 'rate_applied', type: 'double precision' })
  rateApplied!: number;

  @Column({ name: 'release_at', type: 'timestamptz' })
  releaseAt!: Date;

  @Column({ name: 'status', type: 'varchar', length: 32, default: 'HELD' })
  status!: 'HELD' | 'RELEASED' | 'CONSUMED_OFFSET';

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt!: Date;
}
