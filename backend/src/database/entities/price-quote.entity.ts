import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn } from 'typeorm';

@Entity('price_quotes')
export class PriceQuoteEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'vehicle_id', type: 'uuid' })
  vehicleId!: string;

  @Column({ name: 'start_at', type: 'timestamptz' })
  startAt!: Date;

  @Column({ name: 'end_at', type: 'timestamptz' })
  endAt!: Date;

  @Column({ name: 'rental_days', type: 'int' })
  rentalDays!: number;

  @Column({ name: 'rental_base_vnd', type: 'bigint' })
  rentalBaseVnd!: string;

  @Column({ name: 'delivery_fee_vnd', type: 'bigint' })
  deliveryFeeVnd!: string;

  @Column({ name: 'renter_service_fee_vnd', type: 'bigint' })
  renterServiceFeeVnd!: string;

  @Column({ name: 'insurance_fee_vnd', type: 'bigint' })
  insuranceFeeVnd!: string;

  @Column({ name: 'voucher_discount_vnd', type: 'bigint', default: '0' })
  voucherDiscountVnd!: string;

  @Column({ name: 'total_customer_vnd', type: 'bigint' })
  totalCustomerVnd!: string;

  @Column({ name: 'security_deposit_vnd', type: 'bigint' })
  securityDepositVnd!: string;

  @Column({ name: 'owner_gross_vnd', type: 'bigint' })
  ownerGrossVnd!: string;

  @Column({ name: 'tax_withheld_vnd', type: 'bigint' })
  taxWithheldVnd!: string;

  @Column({ name: 'owner_commission_vnd', type: 'bigint' })
  ownerCommissionVnd!: string;

  @Column({ name: 'rolling_reserve_hold_vnd', type: 'bigint' })
  rollingReserveHoldVnd!: string;

  @Column({ name: 'expires_at', type: 'timestamptz' })
  expiresAt!: Date;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;
}
