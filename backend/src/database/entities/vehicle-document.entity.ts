import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn, UpdateDateColumn } from 'typeorm';
import { VehicleOwnershipType } from '../../common/domain.enums';

@Entity('vehicle_documents')
export class VehicleDocumentEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'vehicle_id', type: 'uuid' })
  vehicleId!: string;

  @Column({ name: 'ownership_type', type: 'enum', enum: VehicleOwnershipType })
  ownershipType!: VehicleOwnershipType;

  @Column({ name: 'registration_doc_ref', type: 'varchar', length: 255 })
  registrationDocRef!: string;

  @Column({ name: 'bank_mortgage_receipt_ref', type: 'varchar', length: 255, nullable: true })
  bankMortgageReceiptRef!: string | null;

  @Column({ name: 'bank_mortgage_expires_at', type: 'date', nullable: true })
  bankMortgageExpiresAt!: string | null;

  @Column({ name: 'notarized_authorization_ref', type: 'varchar', length: 255, nullable: true })
  notarizedAuthorizationRef!: string | null;

  @Column({ name: 'corporate_license_ref', type: 'varchar', length: 255, nullable: true })
  corporateLicenseRef!: string | null;

  @Column({ name: 'inspection_expires_at', type: 'date' })
  inspectionExpiresAt!: string;

  @Column({ name: 'tnds_insurance_expires_at', type: 'date' })
  tndsInsuranceExpiresAt!: string;

  @Column({ name: 'first_physical_inspection_passed', type: 'boolean', default: false })
  firstPhysicalInspectionPassed!: boolean;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt!: Date;
}
