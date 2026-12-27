import { MigrationInterface, QueryRunner } from 'typeorm';

export class V20KeylessTransportB2bMlGlobalSchema1765584000005 implements MigrationInterface {
  name = 'V20KeylessTransportB2bMlGlobalSchema1765584000005';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`CREATE EXTENSION IF NOT EXISTS btree_gist;`);

    // WS 1: Tier-2 IoT Keyless Ed25519 Offline Tokens, RevocationList, Unlock Telemetry, Hourly 4h-8h Bookings
    await queryRunner.query(`
      ALTER TABLE vehicles
        ADD COLUMN IF NOT EXISTS is_iot_tier2_certified boolean NOT NULL DEFAULT false,
        ADD COLUMN IF NOT EXISTS has_stable_tier2_keyless boolean NOT NULL DEFAULT false,
        ADD COLUMN IF NOT EXISTS iot_box_id varchar(64),
        ADD COLUMN IF NOT EXISTS is_b2b_vat_ready boolean NOT NULL DEFAULT false,
        ADD COLUMN IF NOT EXISTS vat_eligibility_model varchar(40) NOT NULL DEFAULT 'PERSONAL_NO_VAT',
        ADD COLUMN IF NOT EXISTS owner_min_floor_vnd bigint,
        ADD COLUMN IF NOT EXISTS owner_max_ceiling_vnd bigint;
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS ble_offline_access_tokens (
        token_serial varchar(64) PRIMARY KEY,
        booking_id uuid NOT NULL REFERENCES bookings(id),
        user_id uuid NOT NULL REFERENCES users(id),
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        iot_box_id varchar(64) NOT NULL,
        device_public_key_fingerprint varchar(128) NOT NULL,
        permissions_json jsonb NOT NULL,
        payload_canonical text NOT NULL,
        ed25519_signature_hex text NOT NULL,
        valid_from timestamptz NOT NULL,
        valid_until timestamptz NOT NULL,
        revoked boolean NOT NULL DEFAULT false,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS ble_token_revocations (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        token_serial varchar(64) NOT NULL UNIQUE REFERENCES ble_offline_access_tokens(token_serial),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        iot_box_id varchar(64) NOT NULL,
        reason varchar(64) NOT NULL,
        mqtt_topic varchar(160) NOT NULL,
        mqtt_push_status varchar(32) NOT NULL DEFAULT 'PUBLISHED_4G_MQTT',
        revoked_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS keyless_unlock_telemetry (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        iot_box_id varchar(64) NOT NULL,
        channel varchar(32) NOT NULL,
        success boolean NOT NULL,
        latency_ms int NOT NULL,
        battery_volts double precision NOT NULL,
        error_code varchar(64),
        recorded_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS hourly_bookings (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        renter_id uuid NOT NULL REFERENCES users(id),
        duration_hours int NOT NULL CHECK (duration_hours IN (4, 6, 8)),
        start_at timestamptz NOT NULL,
        end_at timestamptz NOT NULL,
        buffered_end_at timestamptz NOT NULL,
        buffered_range tstzrange GENERATED ALWAYS AS (tstzrange(start_at, buffered_end_at, '[)')) STORED,
        total_customer_vnd bigint NOT NULL,
        estimated_cm1_vnd bigint NOT NULL CHECK (estimated_cm1_vnd > 0),
        status varchar(32) NOT NULL DEFAULT 'CONFIRMED',
        created_at timestamptz NOT NULL DEFAULT now(),
        EXCLUDE USING gist (vehicle_id WITH =, buffered_range WITH &&) WHERE (status <> 'CANCELLED')
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS offline_basement_handover_syncs (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        booking_id uuid NOT NULL REFERENCES bookings(id),
        payload_sha256 varchar(64) NOT NULL,
        monotonic_timestamp_ms bigint NOT NULL,
        hardware_signature_base64 text NOT NULL,
        box_ack_signature_base64 text NOT NULL,
        odo_km int NOT NULL,
        ev_soc_percent double precision,
        synced_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    // WS 2: Dual-GPS Anti-Theft & 24/7 SOC (ZERO remote engine cut-off column!)
    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS dual_gps_devices (
        device_id varchar(64) PRIMARY KEY,
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        device_role varchar(32) NOT NULL CHECK (device_role IN ('PRIMARY_WIRED', 'SECONDARY_HIDDEN_BATTERY')),
        install_location_encrypted text,
        tracking_mode varchar(32) NOT NULL DEFAULT 'NORMAL_SLEEP',
        battery_percent double precision NOT NULL DEFAULT 100,
        power_connected boolean NOT NULL DEFAULT true,
        updated_at timestamptz NOT NULL DEFAULT now(),
        UNIQUE (vehicle_id, device_role)
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS security_incident_tickets (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        booking_id uuid REFERENCES bookings(id),
        level varchar(8) NOT NULL CHECK (level IN ('L2', 'L3', 'L4')),
        anomalies_json jsonb NOT NULL,
        status varchar(32) NOT NULL DEFAULT 'OPEN',
        sla_minutes int NOT NULL DEFAULT 10,
        sla_deadline_at timestamptz NOT NULL,
        acknowledged_at timestamptz,
        response_latency_ms int,
        operator_note text,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    // WS 3: ND 158/2024 Yellow-Plate Transport, Professional Drivers, Empty-Leg Charter & RFQ Bidding
    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS transport_enterprises (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        legal_name varchar(200) NOT NULL,
        tax_code_mst varchar(32) NOT NULL UNIQUE,
        transport_business_license_no varchar(64) NOT NULL,
        license_expires_at date NOT NULL,
        city_code varchar(8) NOT NULL,
        status varchar(32) NOT NULL DEFAULT 'ACTIVE',
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS yellow_plate_vehicles (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        enterprise_id uuid NOT NULL REFERENCES transport_enterprises(id),
        title varchar(160) NOT NULL,
        license_plate varchar(24) NOT NULL UNIQUE,
        plate_color varchar(16) NOT NULL CHECK (plate_color = 'YELLOW'),
        seats int NOT NULL CHECK (seats >= 4),
        city_code varchar(8) NOT NULL,
        contract_badge_number varchar(64) NOT NULL,
        contract_badge_expires_at date NOT NULL,
        commercial_inspection_expires_at date NOT NULL,
        passenger_insurance_expires_at date NOT NULL,
        daily_chauffeur_rate_vnd bigint NOT NULL,
        status varchar(32) NOT NULL DEFAULT 'ACTIVE',
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS transport_drivers (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        enterprise_id uuid NOT NULL REFERENCES transport_enterprises(id),
        full_name varchar(160) NOT NULL,
        license_class varchar(16) NOT NULL,
        license_number varchar(64) NOT NULL UNIQUE,
        continuous_driving_minutes_today int NOT NULL DEFAULT 0 CHECK (continuous_driving_minutes_today <= 240),
        total_driving_minutes_today int NOT NULL DEFAULT 0 CHECK (total_driving_minutes_today <= 600),
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS chauffeur_bookings (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        transport_vehicle_id uuid NOT NULL REFERENCES yellow_plate_vehicles(id),
        enterprise_id uuid NOT NULL REFERENCES transport_enterprises(id),
        driver_id uuid NOT NULL REFERENCES transport_drivers(id),
        customer_user_id uuid NOT NULL REFERENCES users(id),
        pickup_location text NOT NULL,
        dropoff_location text NOT NULL,
        start_at timestamptz NOT NULL,
        estimated_duration_minutes int NOT NULL,
        passenger_manifest_json jsonb NOT NULL,
        electronic_transport_contract_ref varchar(128) NOT NULL,
        all_in_total_vnd bigint NOT NULL,
        dispatch_status varchar(32) NOT NULL DEFAULT 'ASSIGNED',
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS empty_leg_listings (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        transport_vehicle_id uuid NOT NULL REFERENCES yellow_plate_vehicles(id),
        driver_id uuid NOT NULL REFERENCES transport_drivers(id),
        origin_city_code varchar(8) NOT NULL,
        destination_city_code varchar(8) NOT NULL,
        departure_at timestamptz NOT NULL,
        booking_mode varchar(32) NOT NULL DEFAULT 'WHOLE_VEHICLE_CHARTER_ONLY' CHECK (booking_mode = 'WHOLE_VEHICLE_CHARTER_ONLY'),
        matching_mode varchar(32) NOT NULL DEFAULT 'MANUAL_CONCIERGE_PILOT',
        standard_outbound_fare_vnd bigint NOT NULL,
        charter_price_vnd bigint NOT NULL,
        status varchar(32) NOT NULL DEFAULT 'AVAILABLE',
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS transport_rfqs (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        customer_user_id uuid NOT NULL REFERENCES users(id),
        event_type varchar(32) NOT NULL,
        city_code varchar(8) NOT NULL,
        itinerary_stops_json jsonb NOT NULL,
        start_at timestamptz NOT NULL,
        end_at timestamptz NOT NULL,
        passenger_count int NOT NULL,
        status varchar(32) NOT NULL DEFAULT 'OPEN_FOR_BIDS',
        winning_bid_id uuid,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS transport_rfq_bids (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        rfq_id uuid NOT NULL REFERENCES transport_rfqs(id),
        enterprise_id uuid NOT NULL REFERENCES transport_enterprises(id),
        transport_vehicle_id uuid NOT NULL REFERENCES yellow_plate_vehicles(id),
        driver_id uuid NOT NULL REFERENCES transport_drivers(id),
        all_in_quote_vnd bigint NOT NULL,
        expires_at timestamptz NOT NULL,
        status varchar(32) NOT NULL DEFAULT 'OPEN',
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    // WS 4: B2B Corporate Portal & e-Invoice VAT Orchestrator
    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS corporate_accounts (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        company_name varchar(200) NOT NULL,
        tax_code_mst varchar(32) NOT NULL UNIQUE,
        gpkd_number varchar(64) NOT NULL,
        legal_representative varchar(160) NOT NULL,
        framework_contract_ref varchar(128) NOT NULL,
        credit_limit_vnd bigint NOT NULL CHECK (credit_limit_vnd >= 0),
        guarantee_deposit_vnd bigint NOT NULL CHECK (guarantee_deposit_vnd >= 0),
        current_postpaid_balance_vnd bigint NOT NULL DEFAULT 0,
        billing_cycle varchar(16) NOT NULL CHECK (billing_cycle IN ('MONTHLY', 'QUARTERLY')),
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS corporate_cost_centers (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        corporate_id uuid NOT NULL REFERENCES corporate_accounts(id),
        code varchar(32) NOT NULL,
        name varchar(160) NOT NULL,
        monthly_budget_vnd bigint NOT NULL,
        spent_vnd bigint NOT NULL DEFAULT 0,
        approver_user_id uuid REFERENCES users(id),
        UNIQUE (corporate_id, code)
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS corporate_employees (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        corporate_id uuid NOT NULL REFERENCES corporate_accounts(id),
        cost_center_id uuid NOT NULL REFERENCES corporate_cost_centers(id),
        user_id uuid REFERENCES users(id),
        email varchar(160) NOT NULL,
        full_name varchar(160) NOT NULL,
        role varchar(32) NOT NULL CHECK (role IN ('COMPANY_ADMIN', 'DEPT_APPROVER', 'AUTHORIZED_EMPLOYEE')),
        status varchar(24) NOT NULL DEFAULT 'INVITED',
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS b2b_bookings (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        corporate_id uuid NOT NULL REFERENCES corporate_accounts(id),
        cost_center_id uuid NOT NULL REFERENCES corporate_cost_centers(id),
        vehicle_id uuid NOT NULL REFERENCES vehicles(id),
        authorized_driver_user_id uuid NOT NULL REFERENCES users(id),
        service_type varchar(32) NOT NULL,
        require_vat_invoice boolean NOT NULL DEFAULT true,
        vat_eligibility_model varchar(40) NOT NULL,
        total_amount_vnd bigint NOT NULL,
        approval_status varchar(32) NOT NULL DEFAULT 'PENDING_DEPT_APPROVAL',
        ledger_journal_id uuid,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS b2b_billing_statements (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        corporate_id uuid NOT NULL REFERENCES corporate_accounts(id),
        period_label varchar(32) NOT NULL,
        total_due_vnd bigint NOT NULL,
        paid_vnd bigint NOT NULL DEFAULT 0,
        status varchar(32) NOT NULL DEFAULT 'ISSUED',
        ledger_journal_id uuid,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS b2b_vat_invoices (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        corporate_id uuid NOT NULL REFERENCES corporate_accounts(id),
        b2b_booking_id uuid NOT NULL REFERENCES b2b_bookings(id),
        invoice_serial varchar(32) NOT NULL,
        invoice_number varchar(32) NOT NULL UNIQUE,
        buyer_tax_code_mst varchar(32) NOT NULL,
        seller_tax_code_mst varchar(32) NOT NULL,
        subtotal_vnd bigint NOT NULL,
        vat_rate double precision NOT NULL,
        vat_amount_vnd bigint NOT NULL,
        total_vnd bigint NOT NULL,
        pdf_download_url text NOT NULL,
        xml_payload text NOT NULL,
        issued_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    // WS 5 & 6: Trust Score ML v2 Logs, EV OEM Connections, ICAO 9303 Passports & 5-City Rescue Directories
    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS trust_score_ml_evaluations (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        user_id uuid NOT NULL REFERENCES users(id),
        mode varchar(32) NOT NULL,
        risk_probability double precision NOT NULL,
        ml_normalized_score int NOT NULL,
        rule_v1_score int NOT NULL,
        top_reason_codes_json jsonb NOT NULL,
        evaluated_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS ev_oem_connections (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        vehicle_id uuid NOT NULL UNIQUE REFERENCES vehicles(id),
        oem_provider varchar(40) NOT NULL,
        owner_consent_granted boolean NOT NULL CHECK (owner_consent_granted = true),
        status varchar(24) NOT NULL DEFAULT 'CONNECTED',
        connected_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS passport_icao_verifications (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        user_id uuid NOT NULL REFERENCES users(id),
        passport_masked_number varchar(32) NOT NULL,
        nationality_iso3 varchar(8) NOT NULL,
        bac_pace_verified boolean NOT NULL,
        passive_auth_passed boolean NOT NULL,
        liveness_score double precision NOT NULL,
        verified_at timestamptz NOT NULL DEFAULT now()
      );
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS regional_rescue_partners (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        city_code varchar(8) NOT NULL,
        partner_name varchar(160) NOT NULL,
        service_type varchar(40) NOT NULL,
        hotline_24x7 varchar(32) NOT NULL,
        location geography(Point, 4326) NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now()
      );
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    const tables = [
      'regional_rescue_partners',
      'passport_icao_verifications',
      'ev_oem_connections',
      'trust_score_ml_evaluations',
      'b2b_vat_invoices',
      'b2b_billing_statements',
      'b2b_bookings',
      'corporate_employees',
      'corporate_cost_centers',
      'corporate_accounts',
      'transport_rfq_bids',
      'transport_rfqs',
      'empty_leg_listings',
      'chauffeur_bookings',
      'transport_drivers',
      'yellow_plate_vehicles',
      'transport_enterprises',
      'security_incident_tickets',
      'dual_gps_devices',
      'offline_basement_handover_syncs',
      'hourly_bookings',
      'keyless_unlock_telemetry',
      'ble_token_revocations',
      'ble_offline_access_tokens',
    ];
    for (const table of tables) {
      await queryRunner.query(`DROP TABLE IF EXISTS ${table} CASCADE`);
    }
  }
}
