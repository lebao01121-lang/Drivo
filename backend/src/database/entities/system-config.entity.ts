import { Column, CreateDateColumn, Entity, PrimaryColumn, UpdateDateColumn } from 'typeorm';
import { SystemConfigCategory, SystemConfigValueType } from '../../common/domain.enums';

@Entity('system_configs')
export class SystemConfigEntity {
  @PrimaryColumn({ name: 'key', type: 'varchar', length: 128 })
  key!: string;

  @Column({ name: 'value_json', type: 'jsonb' })
  valueJson!: unknown;

  @Column({ name: 'value_type', type: 'enum', enum: SystemConfigValueType })
  valueType!: SystemConfigValueType;

  @Column({ name: 'category', type: 'enum', enum: SystemConfigCategory })
  category!: SystemConfigCategory;

  @Column({ name: 'description', type: 'text' })
  description!: string;

  @Column({ name: 'is_public', type: 'boolean', default: true })
  isPublic!: boolean;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt!: Date;
}
