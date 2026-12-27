import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn, UpdateDateColumn } from 'typeorm';
import { KycLevel } from '../../common/domain.enums';

@Entity('ekyc_verifications')
export class EkycVerificationEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'user_id', type: 'uuid' })
  userId!: string;

  @Column({ name: 'vendor_session_token', type: 'varchar', length: 255 })
  vendorSessionToken!: string;

  @Column({ name: 'cccd_encrypted', type: 'text', nullable: true })
  cccdEncrypted!: string | null;

  @Column({ name: 'cccd_blind_index', type: 'varchar', length: 64, nullable: true })
  cccdBlindIndex!: string | null;

  @Column({ name: 'cccd_key_version', type: 'varchar', length: 32, nullable: true })
  cccdKeyVersion!: string | null;

  @Column({ name: 'nfc_chip_verified', type: 'boolean', default: false })
  nfcChipVerified!: boolean;

  @Column({ name: 'hardware_has_nfc', type: 'boolean', default: true })
  hardwareHasNfc!: boolean;

  @Column({ name: 'attempt_number', type: 'int', default: 1 })
  attemptNumber!: number;

  @Column({ name: 'first_attempt_success', type: 'boolean', default: false })
  firstAttemptSuccess!: boolean;

  @Column({ name: 'liveness_score', type: 'double precision', default: 0 })
  livenessScore!: number;

  @Column({ name: 'vneid_seller_verified', type: 'boolean', default: false })
  vneidSellerVerified!: boolean;

  @Column({ name: 'vneid_reference_id', type: 'varchar', length: 128, nullable: true })
  vneidReferenceId!: string | null;

  @Column({ name: 'kyc_level', type: 'enum', enum: KycLevel, default: KycLevel.NONE })
  kycLevel!: KycLevel;

  @Column({ name: 'review_status', type: 'varchar', length: 32, default: 'PENDING_REVIEW' })
  reviewStatus!: 'PENDING_REVIEW' | 'APPROVED' | 'REJECTED';

  @Column({ name: 'review_note', type: 'text', nullable: true })
  reviewNote!: string | null;

  @Column({ name: 'device_model', type: 'varchar', length: 128, nullable: true })
  deviceModel!: string | null;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt!: Date;
}
