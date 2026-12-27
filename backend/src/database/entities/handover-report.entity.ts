import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn } from 'typeorm';
import { HandoverType } from '../../common/domain.enums';

@Entity('handover_reports')
export class HandoverReportEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'booking_id', type: 'uuid' })
  bookingId!: string;

  @Column({ name: 'handover_type', type: 'enum', enum: HandoverType })
  handoverType!: HandoverType;

  @Column({ name: 'photo_media_ids', type: 'jsonb' })
  photoMediaIds!: string[];

  @Column({ name: 'odo_km', type: 'int' })
  odoKm!: number;

  @Column({ name: 'fuel_level_percent', type: 'int', nullable: true })
  fuelLevelPercent!: number | null;

  @Column({ name: 'ev_soc_percent', type: 'double precision', nullable: true })
  evSocPercent!: number | null;

  @Column({ name: 'face_check_passed', type: 'boolean', default: false })
  faceCheckPassed!: boolean;

  @Column({ name: 'over_km_fee_vnd', type: 'bigint', default: '0' })
  overKmFeeVnd!: string;

  @Column({ name: 'late_fee_vnd', type: 'bigint', default: '0' })
  lateFeeVnd!: string;

  @Column({ name: 'ev_battery_fee_vnd', type: 'bigint', default: '0' })
  evBatteryFeeVnd!: string;

  @Column({ name: 'total_surcharge_vnd', type: 'bigint', default: '0' })
  totalSurchargeVnd!: string;

  @Column({ name: 'server_timestamp', type: 'timestamptz' })
  serverTimestamp!: Date;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;
}
