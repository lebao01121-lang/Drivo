import { MigrationInterface, QueryRunner } from 'typeorm';

export class P4SecurityEncryptionAuditAndObservability1765584000006 implements MigrationInterface {
  name = 'P4SecurityEncryptionAuditAndObservability1765584000006';

  public async up(queryRunner: QueryRunner): Promise<void> {
    // 1. KMS AES-256-GCM encrypted columns + HMAC-SHA256 blind_index indexes for ALL 5 sensitive PII fields:
    //    CCCD number, GPLX number, Passport number, Personal Tax ID (MST), and Bank Account number.
    await queryRunner.query(`
      ALTER TABLE users
        ALTER COLUMN tax_id_encrypted TYPE text,
        ALTER COLUMN primary_bank_account_encrypted TYPE text,
        ADD COLUMN IF NOT EXISTS tax_id_blind_index varchar(64),
        ADD COLUMN IF NOT EXISTS tax_id_key_version varchar(32),
        ADD COLUMN IF NOT EXISTS primary_bank_account_blind_index varchar(64),
        ADD COLUMN IF NOT EXISTS primary_bank_account_key_version varchar(32);
    `);

    await queryRunner.query(`
      CREATE INDEX IF NOT EXISTS idx_users_tax_id_blind_index
        ON users (tax_id_blind_index)
        WHERE tax_id_blind_index IS NOT NULL;
    `);

    await queryRunner.query(`
      CREATE UNIQUE INDEX IF NOT EXISTS uq_users_primary_bank_account_blind_index
        ON users (primary_bank_account_blind_index)
        WHERE primary_bank_account_blind_index IS NOT NULL AND is_anonymized = false;
    `);

    await queryRunner.query(`
      ALTER TABLE ekyc_verifications
        ALTER COLUMN cccd_encrypted TYPE text,
        ADD COLUMN IF NOT EXISTS cccd_blind_index varchar(64),
        ADD COLUMN IF NOT EXISTS cccd_key_version varchar(32);
    `);

    await queryRunner.query(`
      CREATE INDEX IF NOT EXISTS idx_ekyc_verifications_cccd_blind_index
        ON ekyc_verifications (cccd_blind_index)
        WHERE cccd_blind_index IS NOT NULL;
    `);

    await queryRunner.query(`
      ALTER TABLE driver_licenses
        ALTER COLUMN license_number_encrypted TYPE text,
        ADD COLUMN IF NOT EXISTS license_number_blind_index varchar(64),
        ADD COLUMN IF NOT EXISTS license_number_key_version varchar(32);
    `);

    await queryRunner.query(`
      CREATE UNIQUE INDEX IF NOT EXISTS uq_driver_licenses_number_blind_index
        ON driver_licenses (license_number_blind_index)
        WHERE license_number_blind_index IS NOT NULL;
    `);

    await queryRunner.query(`
      ALTER TABLE passport_icao_verifications
        ADD COLUMN IF NOT EXISTS passport_number_encrypted text,
        ADD COLUMN IF NOT EXISTS passport_number_blind_index varchar(64),
        ADD COLUMN IF NOT EXISTS passport_key_version varchar(32);
    `);

    await queryRunner.query(`
      CREATE INDEX IF NOT EXISTS idx_passport_icao_blind_index
        ON passport_icao_verifications (passport_number_blind_index)
        WHERE passport_number_blind_index IS NOT NULL;
    `);

    // 2. Append-only pii_access_audit_logs (Law 91/2025) with PostgreSQL immutable trigger + rules
    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS pii_access_audit_logs (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        operator_id varchar(128) NOT NULL,
        operator_role varchar(32) NOT NULL,
        entity_type varchar(32) NOT NULL,
        entity_id varchar(128) NOT NULL,
        field_name varchar(64) NOT NULL,
        reason_code varchar(64) NOT NULL CHECK (
          reason_code IN (
            'EKYC_MANUAL_REVIEW',
            'DISPUTE_INVESTIGATION',
            'SOS_EMERGENCY_CALL',
            'POLICE_LEGAL_PACK',
            'TAX_AUDIT',
            'ANTIFRAUD_REVIEW'
          )
        ),
        ticket_id varchar(128) NOT NULL CHECK (length(trim(ticket_id)) > 0),
        reason text NOT NULL CHECK (length(trim(reason)) >= 10),
        expires_at timestamptz NOT NULL,
        previous_record_hash varchar(64) NOT NULL,
        record_hash varchar(64) NOT NULL UNIQUE,
        logged_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE INDEX IF NOT EXISTS idx_pii_access_audit_entity
        ON pii_access_audit_logs (entity_type, entity_id);
    `);

    await queryRunner.query(`
      CREATE INDEX IF NOT EXISTS idx_pii_access_audit_ticket
        ON pii_access_audit_logs (ticket_id);
    `);

    await queryRunner.query(`
      CREATE OR REPLACE FUNCTION prevent_pii_access_audit_log_mutation()
      RETURNS trigger AS $$
      BEGIN
        RAISE EXCEPTION 'pii_access_audit_logs is strictly append-only under Law 91/2025 (% forbidden)', TG_OP;
      END;
      $$ LANGUAGE plpgsql;
    `);

    await queryRunner.query(`
      DROP TRIGGER IF EXISTS trg_pii_access_audit_logs_immutable ON pii_access_audit_logs;
      CREATE TRIGGER trg_pii_access_audit_logs_immutable
        BEFORE UPDATE OR DELETE ON pii_access_audit_logs
        FOR EACH ROW
        EXECUTE FUNCTION prevent_pii_access_audit_log_mutation();
    `);

    await queryRunner.query(`
      CREATE OR REPLACE RULE pii_access_audit_logs_no_update AS
        ON UPDATE TO pii_access_audit_logs DO INSTEAD NOTHING;
      CREATE OR REPLACE RULE pii_access_audit_logs_no_delete AS
        ON DELETE TO pii_access_audit_logs DO INSTEAD NOTHING;
    `);

    // 3. Continuous Invariant Verifier audit snapshot history table
    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS sre_invariant_audit_snapshots (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        overall_healthy boolean NOT NULL,
        breach_count int NOT NULL DEFAULT 0,
        alerts_json jsonb NOT NULL,
        checked_at timestamptz NOT NULL DEFAULT now()
      );
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP TABLE IF EXISTS sre_invariant_audit_snapshots CASCADE;`);
    await queryRunner.query(
      `DROP RULE IF EXISTS pii_access_audit_logs_no_delete ON pii_access_audit_logs;`,
    );
    await queryRunner.query(
      `DROP RULE IF EXISTS pii_access_audit_logs_no_update ON pii_access_audit_logs;`,
    );
    await queryRunner.query(
      `DROP TRIGGER IF EXISTS trg_pii_access_audit_logs_immutable ON pii_access_audit_logs;`,
    );
    await queryRunner.query(`DROP FUNCTION IF EXISTS prevent_pii_access_audit_log_mutation();`);
    await queryRunner.query(`DROP TABLE IF EXISTS pii_access_audit_logs CASCADE;`);
    await queryRunner.query(`DROP INDEX IF EXISTS idx_passport_icao_blind_index;`);
    await queryRunner.query(`DROP INDEX IF EXISTS uq_driver_licenses_number_blind_index;`);
    await queryRunner.query(`DROP INDEX IF EXISTS idx_ekyc_verifications_cccd_blind_index;`);
    await queryRunner.query(`DROP INDEX IF EXISTS uq_users_primary_bank_account_blind_index;`);
    await queryRunner.query(`DROP INDEX IF EXISTS idx_users_tax_id_blind_index;`);
  }
}
