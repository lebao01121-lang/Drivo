import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn, UpdateDateColumn } from 'typeorm';
import { PaymentChannel, PaymentIntentStatus, PaymentStep } from '../../common/domain.enums';

@Entity('payment_intents')
export class PaymentIntentEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'booking_id', type: 'uuid' })
  bookingId!: string;

  @Column({ name: 'payment_step', type: 'enum', enum: PaymentStep })
  paymentStep!: PaymentStep;

  @Column({ name: 'channel', type: 'enum', enum: PaymentChannel })
  channel!: PaymentChannel;

  @Column({ name: 'amount_vnd', type: 'bigint' })
  amountVnd!: string;

  @Column({
    name: 'status',
    type: 'enum',
    enum: PaymentIntentStatus,
    default: PaymentIntentStatus.PENDING_IPN,
  })
  status!: PaymentIntentStatus;

  @Column({ name: 'psp_transaction_id', type: 'varchar', length: 128, nullable: true, unique: true })
  pspTransactionId!: string | null;

  @Column({ name: 'vietqr_payload', type: 'text' })
  vietqrPayload!: string;

  @Column({ name: 'expires_at', type: 'timestamptz' })
  expiresAt!: Date;

  @Column({ name: 'paid_at', type: 'timestamptz', nullable: true })
  paidAt!: Date | null;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt!: Date;
}
