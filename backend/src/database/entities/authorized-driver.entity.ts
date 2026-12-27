import { Column, CreateDateColumn, Entity, Index, PrimaryGeneratedColumn } from 'typeorm';
import { AuthorizedDriverRole, KycLevel } from '../../common/domain.enums';

@Entity('authorized_drivers')
@Index(['bookingId', 'userId'], { unique: true })
export class AuthorizedDriverEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'booking_id', type: 'uuid' })
  bookingId!: string;

  @Column({ name: 'user_id', type: 'uuid' })
  userId!: string;

  @Column({ name: 'driver_role', type: 'enum', enum: AuthorizedDriverRole })
  driverRole!: AuthorizedDriverRole;

  @Column({ name: 'kyc_level_snapshot', type: 'enum', enum: KycLevel })
  kycLevelSnapshot!: KycLevel;

  @Column({ name: 'driver_license_id', type: 'uuid', nullable: true })
  driverLicenseId!: string | null;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;
}
