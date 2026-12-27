import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn, UpdateDateColumn } from 'typeorm';
import { LicenseClass } from '../../common/domain.enums';

@Entity('driver_licenses')
export class DriverLicenseEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'user_id', type: 'uuid' })
  userId!: string;

  @Column({ name: 'license_number_encrypted', type: 'text' })
  licenseNumberEncrypted!: string;

  @Column({ name: 'license_number_blind_index', type: 'varchar', length: 64, nullable: true })
  licenseNumberBlindIndex!: string | null;

  @Column({ name: 'license_number_key_version', type: 'varchar', length: 32, nullable: true })
  licenseNumberKeyVersion!: string | null;

  @Column({ name: 'license_class', type: 'enum', enum: LicenseClass })
  licenseClass!: LicenseClass;

  @Column({ name: 'is_automatic_only', type: 'boolean', default: false })
  isAutomaticOnly!: boolean;

  @Column({ name: 'issued_at', type: 'date' })
  issuedAt!: string;

  @Column({ name: 'expires_at', type: 'date' })
  expiresAt!: string;

  @Column({ name: 'holder_birth_date', type: 'date' })
  holderBirthDate!: string;

  @Column({ name: 'verification_status', type: 'varchar', length: 32, default: 'PENDING_MANUAL_REVIEW' })
  verificationStatus!: 'PENDING_MANUAL_REVIEW' | 'VERIFIED' | 'REJECTED';

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt!: Date;
}
