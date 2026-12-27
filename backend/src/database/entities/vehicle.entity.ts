import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn, UpdateDateColumn } from 'typeorm';
import {
  FuelType,
  TransmissionType,
  VehicleOwnershipType,
  VehicleSegment,
} from '../../common/domain.enums';

@Entity('vehicles')
export class VehicleEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'owner_id', type: 'uuid' })
  ownerId!: string;

  @Column({ name: 'organization_id', type: 'uuid', nullable: true })
  organizationId!: string | null;

  @Column({ name: 'title', type: 'varchar', length: 160 })
  title!: string;

  @Column({ name: 'license_plate', type: 'varchar', length: 32, unique: true })
  licensePlate!: string;

  @Column({ name: 'transmission', type: 'enum', enum: TransmissionType })
  transmission!: TransmissionType;

  @Column({ name: 'fuel_type', type: 'enum', enum: FuelType })
  fuelType!: FuelType;

  @Column({ name: 'seats', type: 'int' })
  seats!: number;

  @Column({ name: 'segment', type: 'enum', enum: VehicleSegment, default: VehicleSegment.STANDARD })
  segment!: VehicleSegment;

  @Column({
    name: 'ownership_type',
    type: 'enum',
    enum: VehicleOwnershipType,
    default: VehicleOwnershipType.PERSONAL,
  })
  ownershipType!: VehicleOwnershipType;

  @Column({ name: 'battery_capacity_kwh', type: 'double precision', nullable: true })
  batteryCapacityKwh!: number | null;

  @Column({ name: 'daily_base_rate_vnd', type: 'bigint' })
  dailyBaseRateVnd!: string;

  @Column({ name: 'km_limit_per_day', type: 'int', default: 350 })
  kmLimitPerDay!: number;

  @Column({ name: 'over_km_rate_vnd', type: 'bigint', default: '4000' })
  overKmRateVnd!: string;

  @Column({ name: 'hourly_late_rate_vnd', type: 'bigint', default: '120000' })
  hourlyLateRateVnd!: string;

  @Column({ name: 'exact_latitude', type: 'double precision' })
  exactLatitude!: number;

  @Column({ name: 'exact_longitude', type: 'double precision' })
  exactLongitude!: number;

  @Column({ name: 'blurred_latitude', type: 'double precision' })
  blurredLatitude!: number;

  @Column({ name: 'blurred_longitude', type: 'double precision' })
  blurredLongitude!: number;

  @Column({ name: 'is_p2p', type: 'boolean', default: true })
  isP2p!: boolean;

  @Column({ name: 'delivery_available', type: 'boolean', default: true })
  deliveryAvailable!: boolean;

  @Column({ name: 'calendar_health_score', type: 'double precision', default: 100 })
  calendarHealthScore!: number;

  @Column({ name: 'instant_book_requested', type: 'boolean', default: false })
  instantBookRequested!: boolean;

  @Column({ name: 'approval_status', type: 'varchar', length: 32, default: 'PENDING_REVIEW' })
  approvalStatus!: 'PENDING_REVIEW' | 'APPROVED' | 'REJECTED';

  @Column({ name: 'is_listed', type: 'boolean', default: true })
  isListed!: boolean;

  @Column({ name: 'auto_hidden_reason', type: 'varchar', length: 255, nullable: true })
  autoHiddenReason!: string | null;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt!: Date;
}
