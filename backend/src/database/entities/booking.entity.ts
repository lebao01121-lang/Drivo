import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn, UpdateDateColumn } from 'typeorm';
import { BookingStatus } from '../../common/domain.enums';

@Entity('bookings')
export class BookingEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'vehicle_id', type: 'uuid' })
  vehicleId!: string;

  @Column({ name: 'renter_id', type: 'uuid' })
  renterId!: string;

  @Column({ name: 'owner_id', type: 'uuid' })
  ownerId!: string;

  @Column({ name: 'price_quote_id', type: 'uuid' })
  priceQuoteId!: string;

  @Column({
    name: 'status',
    type: 'enum',
    enum: BookingStatus,
    default: BookingStatus.PENDING_PAYMENT,
  })
  status!: BookingStatus;

  @Column({ name: 'instant_book', type: 'boolean', default: true })
  instantBook!: boolean;

  @Column({ name: 'start_at', type: 'timestamptz' })
  startAt!: Date;

  @Column({ name: 'end_at', type: 'timestamptz' })
  endAt!: Date;

  @Column({ name: 'buffered_start_at', type: 'timestamptz' })
  bufferedStartAt!: Date;

  @Column({ name: 'buffered_end_at', type: 'timestamptz' })
  bufferedEndAt!: Date;

  @Column({ name: 'hold_expires_at', type: 'timestamptz' })
  holdExpiresAt!: Date;

  @Column({ name: 'rental_base_vnd', type: 'bigint' })
  rentalBaseVnd!: string;

  @Column({ name: 'delivery_fee_vnd', type: 'bigint', default: '0' })
  deliveryFeeVnd!: string;

  @Column({ name: 'total_customer_vnd', type: 'bigint' })
  totalCustomerVnd!: string;

  @Column({ name: 'security_deposit_vnd', type: 'bigint' })
  securityDepositVnd!: string;

  @Column({ name: 'paid_rental_vnd', type: 'bigint', default: '0' })
  paidRentalVnd!: string;

  @Column({ name: 'paid_deposit_vnd', type: 'bigint', default: '0' })
  paidDepositVnd!: string;

  @Column({ name: 'accepted_insurance_exclusions', type: 'boolean', default: false })
  acceptedInsuranceExclusions!: boolean;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt!: Date;
}
