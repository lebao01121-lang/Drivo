import { MigrationInterface, QueryRunner } from 'typeorm';

export class BookingOverlapExclusionConstraint1765584000002 implements MigrationInterface {
  name = 'BookingOverlapExclusionConstraint1765584000002';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      ALTER TABLE vehicles
      ADD COLUMN IF NOT EXISTS exact_geog geography(Point, 4326)
        GENERATED ALWAYS AS (ST_SetSRID(ST_MakePoint(exact_longitude, exact_latitude), 4326)::geography) STORED,
      ADD COLUMN IF NOT EXISTS blurred_geog geography(Point, 4326)
        GENERATED ALWAYS AS (ST_SetSRID(ST_MakePoint(blurred_longitude, blurred_latitude), 4326)::geography) STORED;
    `);

    await queryRunner.query(`
      CREATE INDEX IF NOT EXISTS idx_vehicles_exact_geog_gist
      ON vehicles USING GIST (exact_geog);
    `);

    await queryRunner.query(`
      CREATE INDEX IF NOT EXISTS idx_vehicles_blurred_geog_gist
      ON vehicles USING GIST (blurred_geog);
    `);

    // Hard database-level double-booking prevention using PostgreSQL btree_gist exclusion constraint
    await queryRunner.query(`
      ALTER TABLE bookings
      ADD CONSTRAINT bookings_no_overlap_active_excl
      EXCLUDE USING gist (
        vehicle_id WITH =,
        tstzrange(buffered_start_at, buffered_end_at, '[)') WITH &&
      )
      WHERE (status IN (
        'PENDING_PAYMENT',
        'PENDING_APPROVAL',
        'CONFIRMED',
        'AWAITING_FINAL_PAYMENT',
        'READY_FOR_HANDOVER',
        'IN_PROGRESS',
        'OVERDUE',
        'ACCIDENT_IMPOUNDED'
      ));
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      ALTER TABLE bookings
      DROP CONSTRAINT IF EXISTS bookings_no_overlap_active_excl;
    `);
    await queryRunner.query(`DROP INDEX IF EXISTS idx_vehicles_blurred_geog_gist`);
    await queryRunner.query(`DROP INDEX IF EXISTS idx_vehicles_exact_geog_gist`);
    await queryRunner.query(`
      ALTER TABLE vehicles
      DROP COLUMN IF EXISTS blurred_geog,
      DROP COLUMN IF EXISTS exact_geog;
    `);
  }
}
