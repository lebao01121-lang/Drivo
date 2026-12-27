import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn, UpdateDateColumn } from 'typeorm';

@Entity('traffic_fines')
export class TrafficFineEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'owner_id', type: 'uuid' })
  ownerId!: string;

  @Column({ name: 'vehicle_id', type: 'uuid' })
  vehicleId!: string;

  @Column({ name: 'matched_booking_id', type: 'uuid', nullable: true })
  matchedBookingId!: string | null;

  @Column({ name: 'license_plate', type: 'varchar', length: 32 })
  licensePlate!: string;

  @Column({ name: 'violation_at', type: 'timestamptz' })
  violationAt!: Date;

  @Column({ name: 'authority_notice_code', type: 'varchar', length: 128 })
  authorityNoticeCode!: string;

  @Column({ name: 'fine_amount_vnd', type: 'bigint' })
  fineAmountVnd!: string;

  @Column({ name: 'notice_image_media_id', type: 'varchar', length: 128 })
  noticeImageMediaId!: string;

  @Column({ name: 'status', type: 'varchar', length: 32, default: 'UNMATCHED' })
  status!: 'MATCHED' | 'UNMATCHED' | 'EXPLANATION_GENERATED' | 'SETTLED';

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt!: Date;
}
