import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn } from 'typeorm';

@Entity('cumulative_damage_logs')
export class CumulativeDamageLogEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'vehicle_id', type: 'uuid' })
  vehicleId!: string;

  @Column({ name: 'booking_id', type: 'uuid', nullable: true })
  bookingId!: string | null;

  @Column({ name: 'zone_code', type: 'varchar', length: 64 })
  zoneCode!: string;

  @Column({ name: 'description', type: 'text' })
  description!: string;

  @Column({ name: 'evidence_media_id', type: 'uuid', nullable: true })
  evidenceMediaId!: string | null;

  @Column({ name: 'repaired', type: 'boolean', default: false })
  repaired!: boolean;

  @CreateDateColumn({ name: 'recorded_at', type: 'timestamptz' })
  recordedAt!: Date;
}
