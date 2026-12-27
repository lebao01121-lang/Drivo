import 'reflect-metadata';
import { DataSource } from 'typeorm';
import * as Entities from './entities';
import { InitialMvpSchema1765584000001 } from './migrations/1765584000001-InitialMvpSchema';
import { BookingOverlapExclusionConstraint1765584000002 } from './migrations/1765584000002-BookingOverlapExclusionConstraint';
import { SeedDefaultSystemConfigs1765584000003 } from './migrations/1765584000003-SeedDefaultSystemConfigs';
import { V15GrowthGuaranteeFleetIotSchema1765584000004 } from './migrations/1765584000004-V15GrowthGuaranteeFleetIotSchema';
import { V20KeylessTransportB2bMlGlobalSchema1765584000005 } from './migrations/1765584000005-V20KeylessTransportB2bMlGlobalSchema';
import { P4SecurityEncryptionAuditAndObservability1765584000006 } from './migrations/1765584000006-P4SecurityEncryptionAuditAndObservability';

export const ALL_ENTITIES = Object.values(Entities);

export const AppDataSource = new DataSource({
  type: 'postgres',
  host: process.env.POSTGRES_HOST ?? 'localhost',
  port: Number(process.env.POSTGRES_PORT ?? 5432),
  username: process.env.POSTGRES_USER ?? 'drivo',
  password: process.env.POSTGRES_PASSWORD ?? 'drivo_local_dev',
  database: process.env.POSTGRES_DB ?? 'drivo',
  entities: ALL_ENTITIES,
  migrations: [
    InitialMvpSchema1765584000001,
    BookingOverlapExclusionConstraint1765584000002,
    SeedDefaultSystemConfigs1765584000003,
    V15GrowthGuaranteeFleetIotSchema1765584000004,
    V20KeylessTransportB2bMlGlobalSchema1765584000005,
    P4SecurityEncryptionAuditAndObservability1765584000006,
  ],
  synchronize: false,
});
