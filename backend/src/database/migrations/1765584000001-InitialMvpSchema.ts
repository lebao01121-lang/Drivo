import { MigrationInterface, QueryRunner } from 'typeorm';

export class InitialMvpSchema1765584000001 implements MigrationInterface {
  name = 'InitialMvpSchema1765584000001';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`CREATE EXTENSION IF NOT EXISTS postgis`);
    await queryRunner.query(`CREATE EXTENSION IF NOT EXISTS btree_gist`);
    await queryRunner.query(`CREATE EXTENSION IF NOT EXISTS pgcrypto`);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS users (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        phone_number varchar(32) NOT NULL UNIQUE,
        full_name varchar(160),
        date_of_birth date,
        roles text NOT NULL DEFAULT 'RENTER',
        kyc_level varchar(32) NOT NULL DEFAULT 'NONE',
        owner_status varchar(32) NOT NULL DEFAULT 'NOT_REGISTERED',
        tax_id_encrypted varchar(255),
        primary_bank_code varchar(32),
        primary_bank_account_encrypted varchar(255),
        primary_bank_holder_name varchar(160),
        payout_locked_until timestamptz,
        is_trusted_owner boolean NOT NULL DEFAULT false,
        is_anonymized boolean NOT NULL DEFAULT false,
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS user_consents (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        user_id uuid NOT NULL REFERENCES users(id),
        category varchar(32) NOT NULL,
        granted boolean NOT NULL DEFAULT false,
        policy_version varchar(32) NOT NULL,
        granted_at timestamptz,
        withdrawn_at timestamptz,
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now(),
        UNIQUE (user_id, category)
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS ekyc_verifications (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        user_id uuid NOT NULL REFERENCES users(id),
        vendor_session_token varchar(255) NOT NULL,
        cccd_encrypted varchar(255),
        nfc_chip_verified boolean NOT NULL DEFAULT false,
        hardware_has_nfc boolean NOT NULL DEFAULT true,
        attempt_number int NOT NULL DEFAULT 1,
        first_attempt_success boolean NOT NULL DEFAULT false,
        liveness_score double precision NOT NULL DEFAULT 0,
        vneid_seller_verified boolean NOT NULL DEFAULT false,
        vneid_reference_id varchar(128),
        kyc_level varchar(32) NOT NULL DEFAULT 'NONE',
        review_status varchar(32) NOT NULL DEFAULT 'PENDING_REVIEW',
        review_note text,
        device_model varchar(128),
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS driver_licenses (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        user_id uuid NOT NULL REFERENCES users(id),
        license_number_encrypted varchar(255) NOT NULL,
        license_class varchar(32) NOT NULL,
        is_automatic_only boolean NOT NULL DEFAULT false,
        issued_at date NOT NULL,
        expires_at date NOT NULL,
        holder_birth_date date NOT NULL,
        verification_status varchar(32) NOT NULL DEFAULT 'PENDING_MANUAL_REVIEW',
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS organizations (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        name varchar(160) NOT NULL,
        owner_user_id uuid NOT NULL REFERENCES users(id),
        business_registration_number varchar(64),
        tax_id varchar(64),
        is_b2b_vat_capable boolean NOT NULL DEFAULT false,
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS organization_members (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organization_id uuid NOT NULL REFERENCES organizations(id),
        user_id uuid NOT NULL REFERENCES users(id),
        role varchar(32) NOT NULL,
        can_manage_payouts boolean NOT NULL DEFAULT false,
        created_at timestamptz NOT NULL DEFAULT now(),
        UNIQUE (organization_id, user_id)
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS vehicles (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_id uuid NOT NULL REFERENCES users(id),
        organization_id uuid REFERENCES organizations(id),
        title varchar(160) NOT NULL,
        license_plate varchar(32) NOT NULL UNIQUE,
        transmission varchar(8) NOT NULL,
        fuel_type varchar(16) NOT NULL,
        seats int NOT NULL,
        segment varchar(16) NOT NULL DEFAULT 'STANDARD',
        ownership_type varchar(32) NOT NULL DEFAULT 'PERSONAL',
        battery_capacity_kwh double precision,
        daily_base_rate_vnd bigint NOT NULL,
        km_limit_per_day int NOT NULL DEFAULT 350,
        over_km_rate_vnd bigint NOT NULL DEFAULT 4000,
        hourly_late_rate_vnd bigint NOT NULL DEFAULT 120000,
        exact_latitude double precision NOT NULL,
        exact_longitude double precision NOT NULL,
        blurred_latitude double precision NOT NULL,
        blurred_longitude double precision NOT NULL,
        is_p2p boolean NOT NULL DEFAULT true,
        delivery_available boolean NOT NULL DEFAULT true,
        calendar_health_score double precision NOT NULL DEFAULT 100,
        instant_book_requested boolean NOT NULL DEFAULT false,
        approval_status varchar(32) NOT NULL DEFAULT 'PENDING_REVIEW',
        is_listed boolean NOT NULL DEFAULT true,
        auto_hidden_reason varchar(255),
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS vehicle_documents (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        ownership_type varchar(32) NOT NULL,
        registration_doc_ref varchar(255) NOT NULL,
        bank_mortgage_receipt_ref varchar(255),
        bank_mortgage_expires_at date,
        notarized_authorization_ref varchar(255),
        corporate_license_ref varchar(255),
        inspection_expires_at date NOT NULL,
        tnds_insurance_expires_at date NOT NULL,
        first_physical_inspection_passed boolean NOT NULL DEFAULT false,
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS vehicle_calendar_blocks (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        created_by_user_id uuid NOT NULL REFERENCES users(id),
        start_at timestamptz NOT NULL,
        end_at timestamptz NOT NULL,
        reason varchar(64) NOT NULL,
        note text,
        created_at timestamptz NOT NULL DEFAULT now(),
        CHECK (end_at > start_at)
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS system_configs (
        key varchar(128) PRIMARY KEY,
        value_json jsonb NOT NULL,
        value_type varchar(16) NOT NULL,
        category varchar(32) NOT NULL,
        description text NOT NULL,
        is_public boolean NOT NULL DEFAULT true,
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS price_quotes (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        start_at timestamptz NOT NULL,
        end_at timestamptz NOT NULL,
        rental_days int NOT NULL,
        rental_base_vnd bigint NOT NULL,
        delivery_fee_vnd bigint NOT NULL DEFAULT 0,
        renter_service_fee_vnd bigint NOT NULL,
        insurance_fee_vnd bigint NOT NULL,
        voucher_discount_vnd bigint NOT NULL DEFAULT 0,
        total_customer_vnd bigint NOT NULL,
        security_deposit_vnd bigint NOT NULL,
        owner_gross_vnd bigint NOT NULL,
        tax_withheld_vnd bigint NOT NULL,
        owner_commission_vnd bigint NOT NULL,
        rolling_reserve_hold_vnd bigint NOT NULL,
        expires_at timestamptz NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS bookings (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        renter_id uuid NOT NULL REFERENCES users(id),
        owner_id uuid NOT NULL REFERENCES users(id),
        price_quote_id uuid NOT NULL REFERENCES price_quotes(id),
        status varchar(32) NOT NULL DEFAULT 'PENDING_PAYMENT',
        instant_book boolean NOT NULL DEFAULT true,
        start_at timestamptz NOT NULL,
        end_at timestamptz NOT NULL,
        buffered_start_at timestamptz NOT NULL,
        buffered_end_at timestamptz NOT NULL,
        hold_expires_at timestamptz NOT NULL,
        rental_base_vnd bigint NOT NULL,
        delivery_fee_vnd bigint NOT NULL DEFAULT 0,
        total_customer_vnd bigint NOT NULL,
        security_deposit_vnd bigint NOT NULL,
        paid_rental_vnd bigint NOT NULL DEFAULT 0,
        paid_deposit_vnd bigint NOT NULL DEFAULT 0,
        accepted_insurance_exclusions boolean NOT NULL DEFAULT false,
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now(),
        CHECK (end_at > start_at),
        CHECK (buffered_end_at > buffered_start_at)
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS authorized_drivers (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        user_id uuid NOT NULL REFERENCES users(id),
        driver_role varchar(32) NOT NULL,
        kyc_level_snapshot varchar(32) NOT NULL,
        driver_license_id uuid REFERENCES driver_licenses(id),
        created_at timestamptz NOT NULL DEFAULT now(),
        UNIQUE (booking_id, user_id)
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS booking_audit_logs (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        from_status varchar(32),
        to_status varchar(32) NOT NULL,
        actor_type varchar(64) NOT NULL,
        actor_id varchar(128),
        reason text NOT NULL,
        metadata_json jsonb,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS payment_intents (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        payment_step varchar(32) NOT NULL,
        channel varchar(32) NOT NULL,
        amount_vnd bigint NOT NULL,
        status varchar(32) NOT NULL DEFAULT 'PENDING_IPN',
        psp_transaction_id varchar(128) UNIQUE,
        vietqr_payload text NOT NULL,
        expires_at timestamptz NOT NULL,
        paid_at timestamptz,
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS ledger_accounts (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        account_code varchar(64) NOT NULL,
        account_type varchar(32) NOT NULL,
        owner_id uuid REFERENCES users(id),
        display_label varchar(160) NOT NULL,
        currency varchar(8) NOT NULL DEFAULT 'VND',
        created_at timestamptz NOT NULL DEFAULT now(),
        UNIQUE (account_code, owner_id)
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS ledger_journals (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        reference_type varchar(64) NOT NULL,
        reference_id varchar(128) NOT NULL,
        idempotency_key varchar(128) NOT NULL UNIQUE,
        description text NOT NULL,
        total_debit_vnd bigint NOT NULL,
        total_credit_vnd bigint NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now(),
        CHECK (total_debit_vnd = total_credit_vnd AND total_debit_vnd > 0)
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS ledger_entries (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        journal_id uuid NOT NULL REFERENCES ledger_journals(id),
        account_code varchar(64) NOT NULL,
        owner_id uuid REFERENCES users(id),
        debit_vnd bigint NOT NULL DEFAULT 0,
        credit_vnd bigint NOT NULL DEFAULT 0,
        memo varchar(255),
        created_at timestamptz NOT NULL DEFAULT now(),
        CHECK (debit_vnd >= 0 AND credit_vnd >= 0),
        CHECK (NOT (debit_vnd > 0 AND credit_vnd > 0))
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS rolling_reserves (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_id uuid NOT NULL REFERENCES users(id),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        amount_vnd bigint NOT NULL,
        rate_applied double precision NOT NULL,
        release_at timestamptz NOT NULL,
        status varchar(32) NOT NULL DEFAULT 'HELD',
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS holiday_deposits (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_id uuid NOT NULL REFERENCES users(id),
        holiday_period_code varchar(64) NOT NULL,
        deposited_at_psp_vnd bigint NOT NULL,
        remaining_vnd bigint NOT NULL,
        status varchar(32) NOT NULL DEFAULT 'ACTIVE',
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS tax_records (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        owner_id uuid NOT NULL REFERENCES users(id),
        period_ym varchar(7) NOT NULL,
        record_type varchar(32) NOT NULL,
        owner_gross_vnd bigint NOT NULL,
        vat_rate double precision NOT NULL,
        pit_rate double precision NOT NULL,
        vat_amount_vnd bigint NOT NULL,
        pit_amount_vnd bigint NOT NULL,
        total_tax_vnd bigint NOT NULL,
        ledger_journal_id uuid NOT NULL REFERENCES ledger_journals(id),
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS media_evidence (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        checkpoint_code varchar(64) NOT NULL,
        bucket varchar(128) NOT NULL,
        object_key varchar(512) NOT NULL,
        content_type varchar(64) NOT NULL,
        sha256_hash varchar(64) NOT NULL,
        is_mocked_gps boolean NOT NULL DEFAULT false,
        latitude double precision,
        longitude double precision,
        worm_retention_enabled boolean NOT NULL DEFAULT true,
        server_timestamp timestamptz NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS cumulative_damage_logs (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        booking_id uuid REFERENCES bookings(id),
        zone_code varchar(64) NOT NULL,
        description text NOT NULL,
        evidence_media_id uuid REFERENCES media_evidence(id),
        repaired boolean NOT NULL DEFAULT false,
        recorded_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS handover_reports (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        handover_type varchar(16) NOT NULL,
        photo_media_ids jsonb NOT NULL,
        odo_km int NOT NULL,
        fuel_level_percent int,
        ev_soc_percent double precision,
        face_check_passed boolean NOT NULL DEFAULT false,
        over_km_fee_vnd bigint NOT NULL DEFAULT 0,
        late_fee_vnd bigint NOT NULL DEFAULT 0,
        ev_battery_fee_vnd bigint NOT NULL DEFAULT 0,
        total_surcharge_vnd bigint NOT NULL DEFAULT 0,
        server_timestamp timestamptz NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS chat_messages (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        sender_id uuid NOT NULL REFERENCES users(id),
        message_type varchar(32) NOT NULL DEFAULT 'TEXT',
        content text NOT NULL,
        blocked boolean NOT NULL DEFAULT false,
        moderation_reason varchar(255),
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS traffic_fines (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_id uuid NOT NULL REFERENCES users(id),
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        matched_booking_id uuid REFERENCES bookings(id),
        license_plate varchar(32) NOT NULL,
        violation_at timestamptz NOT NULL,
        authority_notice_code varchar(128) NOT NULL,
        fine_amount_vnd bigint NOT NULL,
        notice_image_media_id varchar(128) NOT NULL,
        status varchar(32) NOT NULL DEFAULT 'UNMATCHED',
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS booking_reviews (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        reviewer_id uuid NOT NULL REFERENCES users(id),
        reviewer_role varchar(16) NOT NULL,
        rating int NOT NULL CHECK (rating BETWEEN 1 AND 5),
        comment text,
        reveal_deadline_at timestamptz NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now(),
        UNIQUE (booking_id, reviewer_role)
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS disputes (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        raised_by_user_id uuid NOT NULL REFERENCES users(id),
        reason text NOT NULL,
        claimed_amount_vnd bigint NOT NULL DEFAULT 0,
        frozen_deposit_vnd bigint NOT NULL DEFAULT 0,
        awarded_owner_vnd bigint NOT NULL DEFAULT 0,
        status varchar(32) NOT NULL DEFAULT 'OPEN',
        resolution_note text,
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS sos_alerts (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        reported_by_user_id uuid NOT NULL REFERENCES users(id),
        incident_type varchar(32) NOT NULL,
        escalation_level varchar(8) NOT NULL,
        latitude double precision NOT NULL,
        longitude double precision NOT NULL,
        notes text,
        status varchar(32) NOT NULL DEFAULT 'OPEN',
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS pii_reveal_audit_logs (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        operator_id varchar(128) NOT NULL,
        operator_role varchar(32) NOT NULL,
        entity_type varchar(32) NOT NULL,
        entity_id varchar(128) NOT NULL,
        field_name varchar(64) NOT NULL,
        reason text NOT NULL,
        logged_at timestamptz NOT NULL DEFAULT now()
      );
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    const tables = [
      'pii_reveal_audit_logs',
      'sos_alerts',
      'disputes',
      'booking_reviews',
      'traffic_fines',
      'chat_messages',
      'handover_reports',
      'cumulative_damage_logs',
      'media_evidence',
      'tax_records',
      'holiday_deposits',
      'rolling_reserves',
      'ledger_entries',
      'ledger_journals',
      'ledger_accounts',
      'payment_intents',
      'booking_audit_logs',
      'authorized_drivers',
      'bookings',
      'price_quotes',
      'system_configs',
      'vehicle_calendar_blocks',
      'vehicle_documents',
      'vehicles',
      'organization_members',
      'organizations',
      'driver_licenses',
      'ekyc_verifications',
      'user_consents',
      'users',
    ];
    for (const table of tables) {
      await queryRunner.query(`DROP TABLE IF EXISTS ${table} CASCADE`);
    }
  }
}
