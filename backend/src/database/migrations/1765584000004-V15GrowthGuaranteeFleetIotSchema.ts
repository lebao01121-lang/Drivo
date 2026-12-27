import { MigrationInterface, QueryRunner } from 'typeorm';

export class V15GrowthGuaranteeFleetIotSchema1765584000004 implements MigrationInterface {
  name = 'V15GrowthGuaranteeFleetIotSchema1765584000004';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS preauth_holds (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        user_id uuid NOT NULL REFERENCES users(id),
        hold_amount_vnd bigint NOT NULL,
        captured_amount_vnd bigint NOT NULL DEFAULT 0,
        status varchar(32) NOT NULL DEFAULT 'HOSTED_PENDING',
        card_token_ref varchar(128),
        psp_transaction_id varchar(128) UNIQUE,
        max_hold_days int NOT NULL DEFAULT 7,
        expires_at timestamptz NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now(),
        CHECK (max_hold_days <= 7)
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS mit_consents (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        user_id uuid NOT NULL REFERENCES users(id),
        card_token_ref varchar(128) NOT NULL,
        scope varchar(128) NOT NULL,
        signature_proof text NOT NULL,
        consented_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS trust_scores (
        user_id uuid PRIMARY KEY REFERENCES users(id),
        score int NOT NULL,
        tier varchar(4) NOT NULL,
        mode varchar(16) NOT NULL DEFAULT 'SHADOW_MODE',
        updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS trust_score_appeals (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        user_id uuid NOT NULL REFERENCES users(id),
        reason text NOT NULL,
        status varchar(32) NOT NULL DEFAULT 'PENDING_HUMAN_REVIEW',
        reviewer_note text,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS city_configs (
        city_code varchar(8) PRIMARY KEY,
        name_vi varchar(128) NOT NULL,
        active boolean NOT NULL DEFAULT true,
        center_lat double precision NOT NULL,
        center_lng double precision NOT NULL,
        rescue_hotline varchar(32) NOT NULL,
        promo_budget_vnd bigint NOT NULL DEFAULT 0
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS vouchers (
        code varchar(64) PRIMARY KEY,
        title_vi varchar(160) NOT NULL,
        city_codes jsonb NOT NULL,
        min_rental_days int NOT NULL DEFAULT 1,
        discount_vnd bigint NOT NULL,
        max_discount_vnd bigint NOT NULL,
        usage_cap int NOT NULL DEFAULT 1000,
        used_count int NOT NULL DEFAULT 0,
        active boolean NOT NULL DEFAULT true
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS referrals (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        referrer_user_id uuid NOT NULL REFERENCES users(id),
        referee_user_id uuid NOT NULL REFERENCES users(id),
        status varchar(32) NOT NULL DEFAULT 'PENDING_FIRST_TRIP',
        reward_vnd bigint NOT NULL,
        unlock_at timestamptz,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS antifraud_clusters (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        signal_type varchar(64) NOT NULL,
        signal_hash varchar(128) NOT NULL,
        involved_user_ids jsonb NOT NULL,
        severity varchar(16) NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS fleet_branches (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organization_id uuid NOT NULL REFERENCES organizations(id),
        name varchar(160) NOT NULL,
        city_code varchar(8) NOT NULL,
        address text NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS fleet_audit_logs (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organization_id uuid NOT NULL REFERENCES organizations(id),
        actor_user_id uuid NOT NULL REFERENCES users(id),
        action varchar(128) NOT NULL,
        target_id varchar(128),
        metadata_json jsonb,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS staff_assignments (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organization_id uuid NOT NULL REFERENCES organizations(id),
        staff_user_id uuid NOT NULL REFERENCES users(id),
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        booking_id uuid REFERENCES bookings(id),
        task_type varchar(32) NOT NULL,
        status varchar(32) NOT NULL DEFAULT 'ASSIGNED',
        accept_gps_json jsonb,
        complete_gps_json jsonb,
        scheduled_at timestamptz NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS fleet_dpa_agreements (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organization_id uuid NOT NULL UNIQUE REFERENCES organizations(id),
        dpa_version varchar(32) NOT NULL,
        signer_full_name varchar(160) NOT NULL,
        signed_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS fleet_private_orders (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organization_id uuid NOT NULL REFERENCES organizations(id),
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        customer_name_masked varchar(128) NOT NULL,
        customer_data_consent_granted boolean NOT NULL,
        start_at timestamptz NOT NULL,
        end_at timestamptz NOT NULL,
        total_revenue_vnd bigint NOT NULL,
        saas_fee_vnd bigint NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now(),
        CHECK (customer_data_consent_granted = true)
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS booking_offers (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        renter_id uuid NOT NULL REFERENCES users(id),
        status varchar(32) NOT NULL,
        proposed_daily_rate_vnd bigint NOT NULL,
        counter_daily_rate_vnd bigint,
        rental_days int NOT NULL,
        price_quote_id uuid,
        expires_at timestamptz NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS micro_claims (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        damage_zone varchar(128) NOT NULL,
        claimed_amount_vnd bigint NOT NULL,
        held_amount_vnd bigint NOT NULL DEFAULT 0,
        settled_amount_vnd bigint NOT NULL DEFAULT 0,
        status varchar(32) NOT NULL,
        hold_expires_at timestamptz,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS gps_telemetry_events (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        device_id varchar(64) NOT NULL,
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        booking_id uuid REFERENCES bookings(id),
        latitude double precision NOT NULL,
        longitude double precision NOT NULL,
        speed_kmh double precision NOT NULL DEFAULT 0,
        battery_percent double precision NOT NULL DEFAULT 100,
        risk_score int NOT NULL DEFAULT 0,
        risk_level varchar(8) NOT NULL DEFAULT 'L0',
        received_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS keybox_pins (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        pin_hash varchar(128) NOT NULL,
        expires_at timestamptz NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    const tables = [
      'keybox_pins',
      'gps_telemetry_events',
      'micro_claims',
      'booking_offers',
      'fleet_private_orders',
      'fleet_dpa_agreements',
      'staff_assignments',
      'fleet_audit_logs',
      'fleet_branches',
      'antifraud_clusters',
      'referrals',
      'vouchers',
      'city_configs',
      'trust_score_appeals',
      'trust_scores',
      'mit_consents',
      'preauth_holds',
    ];
    for (const table of tables) {
      await queryRunner.query(`DROP TABLE IF EXISTS ${table} CASCADE`);
    }
  }
}
