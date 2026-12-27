import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn } from 'typeorm';

@Entity('media_evidence')
export class MediaEvidenceEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'booking_id', type: 'uuid' })
  bookingId!: string;

  @Column({ name: 'checkpoint_code', type: 'varchar', length: 64 })
  checkpointCode!: string;

  @Column({ name: 'bucket', type: 'varchar', length: 128 })
  bucket!: string;

  @Column({ name: 'object_key', type: 'varchar', length: 512 })
  objectKey!: string;

  @Column({ name: 'content_type', type: 'varchar', length: 64 })
  contentType!: string;

  @Column({ name: 'sha256_hash', type: 'varchar', length: 64 })
  sha256Hash!: string;

  @Column({ name: 'is_mocked_gps', type: 'boolean', default: false })
  isMockedGps!: boolean;

  @Column({ name: 'latitude', type: 'double precision', nullable: true })
  latitude!: number | null;

  @Column({ name: 'longitude', type: 'double precision', nullable: true })
  longitude!: number | null;

  @Column({ name: 'worm_retention_enabled', type: 'boolean', default: true })
  wormRetentionEnabled!: boolean;

  @Column({ name: 'server_timestamp', type: 'timestamptz' })
  serverTimestamp!: Date;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;
}
