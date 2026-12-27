import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn, UpdateDateColumn } from 'typeorm';
import { EscalationLevel, SosIncidentType } from '../../common/domain.enums';

@Entity('sos_alerts')
export class SosAlertEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'booking_id', type: 'uuid' })
  bookingId!: string;

  @Column({ name: 'reported_by_user_id', type: 'uuid' })
  reportedByUserId!: string;

  @Column({ name: 'incident_type', type: 'enum', enum: SosIncidentType })
  incidentType!: SosIncidentType;

  @Column({ name: 'escalation_level', type: 'enum', enum: EscalationLevel })
  escalationLevel!: EscalationLevel;

  @Column({ name: 'latitude', type: 'double precision' })
  latitude!: number;

  @Column({ name: 'longitude', type: 'double precision' })
  longitude!: number;

  @Column({ name: 'notes', type: 'text', nullable: true })
  notes!: string | null;

  @Column({ name: 'status', type: 'varchar', length: 32, default: 'OPEN' })
  status!: 'OPEN' | 'DISPATCHED' | 'RESOLVED';

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt!: Date;
}
