import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn, UpdateDateColumn } from 'typeorm';
import { KycLevel, OwnerStatus, UserRole } from '../../common/domain.enums';

@Entity('users')
export class UserEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'phone_number', type: 'varchar', length: 32, unique: true })
  phoneNumber!: string;

  @Column({ name: 'full_name', type: 'varchar', length: 160, nullable: true })
  fullName!: string | null;

  @Column({ name: 'date_of_birth', type: 'date', nullable: true })
  dateOfBirth!: string | null;

  @Column({ name: 'roles', type: 'simple-array' })
  roles!: UserRole[];

  @Column({ name: 'kyc_level', type: 'enum', enum: KycLevel, default: KycLevel.NONE })
  kycLevel!: KycLevel;

  @Column({
    name: 'owner_status',
    type: 'enum',
    enum: OwnerStatus,
    default: OwnerStatus.NOT_REGISTERED,
  })
  ownerStatus!: OwnerStatus;

  @Column({ name: 'tax_id_encrypted', type: 'text', nullable: true })
  taxIdEncrypted!: string | null;

  @Column({ name: 'tax_id_blind_index', type: 'varchar', length: 64, nullable: true })
  taxIdBlindIndex!: string | null;

  @Column({ name: 'tax_id_key_version', type: 'varchar', length: 32, nullable: true })
  taxIdKeyVersion!: string | null;

  @Column({ name: 'primary_bank_code', type: 'varchar', length: 32, nullable: true })
  primaryBankCode!: string | null;

  @Column({ name: 'primary_bank_account_encrypted', type: 'text', nullable: true })
  primaryBankAccountEncrypted!: string | null;

  @Column({ name: 'primary_bank_account_blind_index', type: 'varchar', length: 64, nullable: true })
  primaryBankAccountBlindIndex!: string | null;

  @Column({ name: 'primary_bank_account_key_version', type: 'varchar', length: 32, nullable: true })
  primaryBankAccountKeyVersion!: string | null;

  @Column({ name: 'primary_bank_holder_name', type: 'varchar', length: 160, nullable: true })
  primaryBankHolderName!: string | null;

  @Column({ name: 'payout_locked_until', type: 'timestamptz', nullable: true })
  payoutLockedUntil!: Date | null;

  @Column({ name: 'is_trusted_owner', type: 'boolean', default: false })
  isTrustedOwner!: boolean;

  @Column({ name: 'is_anonymized', type: 'boolean', default: false })
  isAnonymized!: boolean;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt!: Date;
}
