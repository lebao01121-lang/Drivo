import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn, UpdateDateColumn } from 'typeorm';

@Entity('disputes')
export class DisputeEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'booking_id', type: 'uuid' })
  bookingId!: string;

  @Column({ name: 'raised_by_user_id', type: 'uuid' })
  raisedByUserId!: string;

  @Column({ name: 'reason', type: 'text' })
  reason!: string;

  @Column({ name: 'claimed_amount_vnd', type: 'bigint', default: '0' })
  claimedAmountVnd!: string;

  @Column({ name: 'frozen_deposit_vnd', type: 'bigint', default: '0' })
  frozenDepositVnd!: string;

  @Column({ name: 'awarded_owner_vnd', type: 'bigint', default: '0' })
  awardedOwnerVnd!: string;

  @Column({ name: 'status', type: 'varchar', length: 32, default: 'OPEN' })
  status!: 'OPEN' | 'UNDER_REVIEW' | 'RESOLVED';

  @Column({ name: 'resolution_note', type: 'text', nullable: true })
  resolutionNote!: string | null;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt!: Date;
}
