import { INestApplication } from '@nestjs/common';
import { WsAdapter } from '@nestjs/platform-ws';
import { Test } from '@nestjs/testing';
import { createHash, generateKeyPairSync, sign } from 'node:crypto';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { BookingStatus, HandoverType, PaymentStep } from '../src/common/domain.enums';
import { BookingsService } from '../src/modules/bookings/bookings.service';
import { ContractInsuranceService } from '../src/modules/bookings/contract-insurance.service';
import { FeatureFlagsService } from '../src/modules/feature-flags/feature-flags.service';
import { HandoverService } from '../src/modules/handover/handover.service';
import { LedgerService } from '../src/modules/ledger/ledger.service';
import { PaymentsService } from '../src/modules/payments/payments.service';
import { PricingService } from '../src/modules/pricing/pricing.service';
import { SystemConfigService } from '../src/modules/system-config/system-config.service';

describe('Phase 3 — V2.0 Workstreams 1–6 Comprehensive Verification', () => {
  let app: INestApplication;
  let pricingService: PricingService;
  let bookingsService: BookingsService;
  let contractInsurance: ContractInsuranceService;
  let paymentsService: PaymentsService;
  let handoverService: HandoverService;
  let ledgerService: LedgerService;
  let featureFlags: FeatureFlagsService;
  let systemConfigService: SystemConfigService;

  const sixteenPhotos = Array.from({ length: 16 }, (_, idx) => `v20-photo-${idx + 1}`);

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleRef.createNestApplication();
    app.setGlobalPrefix('v1');
    app.useWebSocketAdapter(new WsAdapter(app));
    await app.init();

    pricingService = moduleRef.get(PricingService);
    bookingsService = moduleRef.get(BookingsService);
    contractInsurance = moduleRef.get(ContractInsuranceService);
    paymentsService = moduleRef.get(PaymentsService);
    handoverService = moduleRef.get(HandoverService);
    ledgerService = moduleRef.get(LedgerService);
    featureFlags = moduleRef.get(FeatureFlagsService);
    systemConfigService = moduleRef.get(SystemConfigService);
  });

  afterAll(async () => {
    await app.close();
  });

  it('WS 1: Ed25519 OfflineAccessToken, 4G MQTT RevocationList, 3-Tier Fallback, Telemetry SLA, Hourly 4h-8h & Signed Offline Basement Sync', async () => {
    // 0. V2.0 feature flags & dynamic system_configs exposed cleanly
    const flagsRes = await request(app.getHttpServer()).get('/v1/feature-flags').expect(200);
    expect(flagsRes.body.flags.flag_v20_tier2_iot_keyless).toBe(true);
    expect(flagsRes.body.flags.flag_v20_hourly_4h_8h).toBe(true);
    expect(flagsRes.body.flags.flag_v20_trust_score_ml).toBe(true);
    expect(flagsRes.body.trustScoreMlMode).toBe('CHAMPION_CHALLENGER_SHADOW');
    expect(flagsRes.body.emptyLegMode).toBe('MANUAL_CONCIERGE_PILOT');

    // 1. Create booking on certified Tier-2 vehicle (veh-hcm-001) & non-certified vehicle (veh-hcm-003)
    const now = new Date();
    const startAt = new Date(now.getTime() + 10 * 60 * 1000); // within 30m lead window
    const endAt = new Date(now.getTime() + 48 * 3600 * 1000);

    const q1 = pricingService.createQuote({ vehicleId: 'veh-hcm-001', startAt, endAt, now });
    const b1 = await bookingsService.createBooking('user-renter-001', {
      vehicleId: 'veh-hcm-001',
      priceQuoteId: q1.priceQuoteId,
      startAt: startAt.toISOString(),
      endAt: endAt.toISOString(),
      acceptedInsuranceExclusions: true,
      now,
    });

    // Cannot issue token before READY_FOR_HANDOVER
    await request(app.getHttpServer())
      .post('/v1/key-access/tier2/tokens/issue')
      .set('x-user-id', 'user-renter-001')
      .send({
        bookingId: b1.id,
        devicePublicKeyFingerprint: 'fp-device-strongbox-001',
        iotBoxId: 'iot-box-hcm-001',
      })
      .expect(403);

    // Pay full short-notice + sign contract -> READY_FOR_HANDOVER
    const step1 = paymentsService.createPaymentIntent({
      bookingId: b1.id,
      paymentStep: PaymentStep.FULL_100_SHORT_NOTICE,
    });
    paymentsService.triggerSandboxIpn({
      intentId: step1.intentId,
      bookingId: b1.id,
      amountVnd: step1.amountVnd,
    });
    contractInsurance.signContract(b1.id, 'RENTER', '112233');
    if (bookingsService.getBookingById(b1.id).status !== BookingStatus.READY_FOR_HANDOVER) {
      bookingsService.transitionStatus(b1.id, BookingStatus.READY_FOR_HANDOVER, {
        actorType: 'SYSTEM',
        reason: 'Short-notice full payment & e-contract complete',
      });
    }

    // Issue real Ed25519 OfflineAccessToken
    const issued = await request(app.getHttpServer())
      .post('/v1/key-access/tier2/tokens/issue')
      .set('x-user-id', 'user-renter-001')
      .send({
        bookingId: b1.id,
        devicePublicKeyFingerprint: 'fp-device-strongbox-001',
        iotBoxId: 'iot-box-hcm-001',
        permissions: ['UNLOCK', 'LOCK', 'STATUS'],
      })
      .expect(201);
    expect(issued.body.tokenSerial).toContain('DRIVO-T2-');
    expect(issued.body.ed25519SignatureHex).toHaveLength(128);
    expect(issued.body.serverPublicKeyPem).toContain('BEGIN PUBLIC KEY');
    expect(issued.body.remoteEngineCutoffAllowed).toBe(false);

    // Public-key verify PASSES
    const verifyOk = await request(app.getHttpServer())
      .post('/v1/key-access/tier2/tokens/verify')
      .send({
        tokenSerial: issued.body.tokenSerial,
        payloadCanonical: issued.body.payloadCanonical,
        ed25519SignatureHex: issued.body.ed25519SignatureHex,
        devicePublicKeyFingerprint: 'fp-device-strongbox-001',
        serverPublicKeyPem: issued.body.serverPublicKeyPem,
      })
      .expect(200);
    expect(verifyOk.body.valid).toBe(true);
    expect(verifyOk.body.signatureValid).toBe(true);

    // Device mismatch FAILS
    const verifyBadDevice = await request(app.getHttpServer())
      .post('/v1/key-access/tier2/tokens/verify')
      .send({
        tokenSerial: issued.body.tokenSerial,
        payloadCanonical: issued.body.payloadCanonical,
        ed25519SignatureHex: issued.body.ed25519SignatureHex,
        devicePublicKeyFingerprint: 'fp-stolen-device-999',
      })
      .expect(200);
    expect(verifyBadDevice.body.valid).toBe(false);
    expect(verifyBadDevice.body.reason).toBe('DEVICE_FINGERPRINT_MISMATCH');

    // Revoke token -> pushed via 4G MQTT -> re-verify MUST fail as revoked!
    const revoked = await request(app.getHttpServer())
      .post(`/v1/key-access/tier2/tokens/${issued.body.tokenSerial}/revoke`)
      .send({ reason: 'DRIVER_CHANGE' })
      .expect(200);
    expect(revoked.body.mqttPushStatus).toBe('PUBLISHED_4G_MQTT');
    expect(revoked.body.remoteEngineCutoffAllowed).toBe(false);

    const revList = await request(app.getHttpServer())
      .get('/v1/key-access/tier2/revocations')
      .expect(200);
    expect(revList.body.some((r: { tokenSerial: string }) => r.tokenSerial === issued.body.tokenSerial)).toBe(true);

    const verifyAfterRevoke = await request(app.getHttpServer())
      .post('/v1/key-access/tier2/tokens/verify')
      .send({
        tokenSerial: issued.body.tokenSerial,
        payloadCanonical: issued.body.payloadCanonical,
        ed25519SignatureHex: issued.body.ed25519SignatureHex,
        devicePublicKeyFingerprint: 'fp-device-strongbox-001',
      })
      .expect(200);
    expect(verifyAfterRevoke.body.valid).toBe(false);
    expect(verifyAfterRevoke.body.revoked).toBe(true);

    // Non-certified vehicle (veh-hcm-003) strictly rejected for Tier-2 token!
    const startAt3 = new Date(now.getTime() + 72 * 3600 * 1000);
    const endAt3 = new Date(now.getTime() + 120 * 3600 * 1000);
    const q3 = pricingService.createQuote({ vehicleId: 'veh-hcm-003', startAt: startAt3, endAt: endAt3, now });
    const b3 = await bookingsService.createBooking('user-renter-001', {
      vehicleId: 'veh-hcm-003',
      priceQuoteId: q3.priceQuoteId,
      startAt: startAt3.toISOString(),
      endAt: endAt3.toISOString(),
      acceptedInsuranceExclusions: true,
      now,
    });
    const s3 = paymentsService.createPaymentIntent({
      bookingId: b3.id,
      paymentStep: PaymentStep.BOOKING_DEPOSIT_30,
    });
    paymentsService.triggerSandboxIpn({ intentId: s3.intentId, bookingId: b3.id, amountVnd: s3.amountVnd });
    if (bookingsService.getBookingById(b3.id).status === BookingStatus.PENDING_APPROVAL) {
      bookingsService.approveBooking(b3.id, 'user-owner-001');
    }
    const s3Final = paymentsService.createPaymentIntent({
      bookingId: b3.id,
      paymentStep: PaymentStep.FINAL_70_AND_DEPOSIT,
    });
    paymentsService.triggerSandboxIpn({
      intentId: s3Final.intentId,
      bookingId: b3.id,
      amountVnd: s3Final.amountVnd,
    });
    const nonCertRes = await request(app.getHttpServer())
      .post('/v1/key-access/tier2/tokens/issue')
      .set('x-user-id', 'user-renter-001')
      .send({
        bookingId: b3.id,
        devicePublicKeyFingerprint: 'fp-device-strongbox-001',
        iotBoxId: 'iot-none',
      })
      .expect(403);
    expect(nonCertRes.body.code).toBe('VEHICLE_NOT_TIER2_IOT_CERTIFIED');

    // 2. 3-Tier Fallback: L1 -> L2 Keypad OTP -> L3 Emergency Smart Key-box + <=5m tech ticket
    const fbL2 = await request(app.getHttpServer())
      .post('/v1/key-access/tier2/fallback')
      .set('x-user-id', 'user-renter-001')
      .send({
        bookingId: b1.id,
        failedTier: 'L1_BLE_4G',
        failureReason: 'BLE_GATT_TIMEOUT',
      })
      .expect(201);
    expect(fbL2.body.nextTier).toBe('L2_KEYPAD_OTP');
    expect(fbL2.body.oneTimeKeypadOtp).toMatch(/^\d{6}$/);

    const fbL3 = await request(app.getHttpServer())
      .post('/v1/key-access/tier2/fallback')
      .set('x-user-id', 'user-renter-001')
      .send({
        bookingId: b1.id,
        failedTier: 'L2_KEYPAD_OTP',
        failureReason: 'KEYPAD_BATTERY_DEAD',
      })
      .expect(201);
    expect(fbL3.body.nextTier).toBe('L3_EMERGENCY_SMART_KEYBOX');
    expect(fbL3.body.techSlaMinutes).toBeLessThanOrEqual(5);
    expect(fbL3.body.techSupportTicketId).toBeTruthy();

    // 3. Unlock Telemetry: 1 failure breaches >= 99.5% SLA + low battery (< 11.8V) alert
    await request(app.getHttpServer())
      .post('/v1/key-access/tier2/telemetry')
      .send({
        bookingId: b1.id,
        vehicleId: 'veh-hcm-001',
        iotBoxId: 'iot-box-hcm-001',
        channel: 'BLE',
        success: true,
        latencyMs: 320,
        batteryVolts: 12.6,
      })
      .expect(200);
    const telAlert = await request(app.getHttpServer())
      .post('/v1/key-access/tier2/telemetry')
      .send({
        bookingId: b1.id,
        vehicleId: 'veh-hcm-001',
        iotBoxId: 'iot-box-hcm-001',
        channel: 'BLE',
        success: false,
        latencyMs: 4100,
        batteryVolts: 11.3,
        errorCode: 'LOW_VOLTAGE_ACTUATOR',
      })
      .expect(200);
    expect(telAlert.body.slaBreached).toBe(true);
    expect(telAlert.body.lowBatteryAlerts.length).toBeGreaterThanOrEqual(1);
    await request(app.getHttpServer()).get('/v1/key-access/tier2/telemetry/summary').expect(200);

    // 4. Hourly 4h/6h/8h Precondition + Overlap Buffer Check
    // Reject non-Tier-2 vehicle (veh-hcm-003)
    await request(app.getHttpServer())
      .post('/v1/hourly/quotes')
      .send({ vehicleId: 'veh-hcm-003', durationHours: 4, startAt: '2027-09-01T08:00:00Z' })
      .expect(403);

    // Reject negative CM1 (temporarily raise hourly variable cost)
    const origVarCost = systemConfigService.getInteger('hourly.variable_cost_per_trip_vnd');
    systemConfigService.updateConfig('hourly.variable_cost_per_trip_vnd', 999999);
    await request(app.getHttpServer())
      .post('/v1/hourly/quotes')
      .send({ vehicleId: 'veh-hcm-002', durationHours: 4, startAt: '2027-09-01T08:00:00Z' })
      .expect(400);
    systemConfigService.updateConfig('hourly.variable_cost_per_trip_vnd', origVarCost);

    // Valid 6h hourly quote on stable Tier-2 EV (veh-hcm-002) with CM1 > 0
    const hQuote1 = await request(app.getHttpServer())
      .post('/v1/hourly/quotes')
      .send({ vehicleId: 'veh-hcm-002', durationHours: 6, startAt: '2027-09-01T08:00:00Z' })
      .expect(201);
    expect(hQuote1.body.estimatedCm1Vnd).toBeGreaterThan(0);
    expect(hQuote1.body.turnaroundBufferMinutes).toBe(90);

    await request(app.getHttpServer())
      .post('/v1/hourly/bookings')
      .set('x-user-id', 'user-renter-001')
      .send({ hourlyQuoteId: hQuote1.body.hourlyQuoteId, acceptedInsuranceExclusions: true })
      .expect(201);

    // Overlapping booking inside 90m cleaning/charging buffer (14:30 overlaps 08:00..15:30 buffered!) -> 409 CONFLICT!
    const hQuoteOverlap = await request(app.getHttpServer())
      .post('/v1/hourly/quotes')
      .send({ vehicleId: 'veh-hcm-002', durationHours: 4, startAt: '2027-09-01T14:30:00Z' })
      .expect(201);
    await request(app.getHttpServer())
      .post('/v1/hourly/bookings')
      .set('x-user-id', 'user-driver-002')
      .send({ hourlyQuoteId: hQuoteOverlap.body.hourlyQuoteId, acceptedInsuranceExclusions: true })
      .expect(409);

    // 5. Signed Offline Basement Return Sync (Hardware ECDSA P-256 signature + Monotonic anti-replay!)
    handoverService.submitHandover({
      bookingId: b1.id,
      handoverType: HandoverType.CHECK_IN,
      photoMediaIds: sixteenPhotos,
      odoKm: 20000,
      fuelLevelPercent: 100,
      faceCheckPassed: true,
    });

    const hwKeyPair = generateKeyPairSync('ec', { namedCurve: 'prime256v1' });
    const devicePublicKeyPem = hwKeyPair.publicKey.export({ type: 'spki', format: 'pem' }).toString();
    const payloadSha256 = createHash('sha256').update('offline-basement-bundle-v20').digest('hex');
    const monotonicMs = Date.now();
    const validHwSig = sign(
      'sha256',
      Buffer.from(`${b1.id}|${payloadSha256}|${monotonicMs}`, 'utf8'),
      hwKeyPair.privateKey,
    ).toString('base64');

    // Forged signature rejected
    await request(app.getHttpServer())
      .post('/v1/handovers/offline-basement-sync')
      .set('x-user-id', 'user-renter-001')
      .send({
        bookingId: b1.id,
        photoMediaIds: sixteenPhotos,
        odoKm: 20210,
        payloadSha256,
        monotonicTimestampMs: monotonicMs,
        hardwareSignatureBase64: Buffer.from('forged-sig').toString('base64'),
        devicePublicKeyPem,
        boxAckSignatureBase64: 'box-ack-signed-ok',
      })
      .expect(400);

    // Valid hardware-signed basement return succeeds & advances booking to SETTLEMENT_WINDOW_24H
    const syncOk = await request(app.getHttpServer())
      .post('/v1/handovers/offline-basement-sync')
      .set('x-user-id', 'user-renter-001')
      .send({
        bookingId: b1.id,
        photoMediaIds: sixteenPhotos,
        odoKm: 20210,
        payloadSha256,
        monotonicTimestampMs: monotonicMs,
        hardwareSignatureBase64: validHwSig,
        devicePublicKeyPem,
        boxAckSignatureBase64: 'box-ack-signed-ok',
        doorsLockedConfirmed: true,
      })
      .expect(200);
    expect(syncOk.body.hardwareSignatureVerified).toBe(true);
    expect(syncOk.body.monotonicTimestampAccepted).toBe(true);
    expect(syncOk.body.bookingStatus).toBe(BookingStatus.SETTLEMENT_WINDOW_24H);

    // Replay of same monotonicTimestampMs strictly rejected!
    await request(app.getHttpServer())
      .post('/v1/handovers/offline-basement-sync')
      .set('x-user-id', 'user-renter-001')
      .send({
        bookingId: b1.id,
        photoMediaIds: sixteenPhotos,
        odoKm: 20210,
        payloadSha256,
        monotonicTimestampMs: monotonicMs,
        hardwareSignatureBase64: validHwSig,
        devicePublicKeyPem,
        boxAckSignatureBase64: 'box-ack-signed-ok',
      })
      .expect(400);
  });

  it('WS 2: Dual-GPS Wire-Cut Cross-Correlation -> Instant L4 SOC < 10m SLA, Police Pack, Privacy & ZERO Remote Engine Cut-off', async () => {
    // Register primary + hidden secondary tracker on veh-dad-001
    await request(app.getHttpServer())
      .post('/v1/iot/dual-gps/devices')
      .send({
        vehicleId: 'veh-dad-001',
        deviceId: 'gps-pri-dad-001',
        deviceRole: 'PRIMARY_WIRED',
        installLocationEncryptedNote: 'ENC[OBD_UNDER_DASH]',
      })
      .expect(201);
    await request(app.getHttpServer())
      .post('/v1/iot/dual-gps/devices')
      .send({
        vehicleId: 'veh-dad-001',
        deviceId: 'gps-sec-dad-001',
        deviceRole: 'SECONDARY_HIDDEN_BATTERY',
        installLocationEncryptedNote: 'ENC[HIDDEN_REAR_PILLAR]',
      })
      .expect(201);

    // Renter MUST NEVER access hidden Dual-GPS health!
    await request(app.getHttpServer())
      .get('/v1/vehicles/veh-dad-001/dual-gps/health')
      .set('x-user-role', 'RENTER')
      .expect(403);

    // Owner sees P2P coarse privacy interval (< L3) with redacted install mount & zero remote cutoff
    const ownerNormal = await request(app.getHttpServer())
      .get('/v1/vehicles/veh-dad-001/dual-gps/health')
      .set('x-user-role', 'OWNER')
      .expect(200);
    expect(ownerNormal.body.trackingMode).toBe('COARSE_PRIVACY_INTERVAL');
    expect(ownerNormal.body.hiddenLocationRedacted).toBe(true);
    expect(ownerNormal.body.remoteEngineCutoffAllowed).toBe(false);
    expect(JSON.stringify(ownerNormal.body)).not.toContain('HIDDEN_REAR_PILLAR');

    // Simulate wire-cut: PRIMARY_WIRED loses power & stationary at (16.0544, 108.2022)
    await request(app.getHttpServer())
      .post('/v1/iot/dual-gps/correlate')
      .send({
        vehicleId: 'veh-dad-001',
        deviceId: 'gps-pri-dad-001',
        deviceRole: 'PRIMARY_WIRED',
        latitude: 16.0544,
        longitude: 108.2022,
        speedKmh: 0,
        powerConnected: false,
        batteryPercent: 5,
        timestamp: new Date().toISOString(),
      })
      .expect(200);

    // Meanwhile SECONDARY_HIDDEN_BATTERY moves at 68 km/h > 500m away + jamming + border proximity -> INSTANT L4!
    const l4Correlate = await request(app.getHttpServer())
      .post('/v1/iot/dual-gps/correlate')
      .send({
        vehicleId: 'veh-dad-001',
        deviceId: 'gps-sec-dad-001',
        deviceRole: 'SECONDARY_HIDDEN_BATTERY',
        latitude: 16.062,
        longitude: 108.21,
        speedKmh: 88,
        powerConnected: false,
        batteryPercent: 92,
        jammingSuspected: true,
        geofenceZone: 'BORDER_PROXIMITY',
        overdueHours: 3,
        localHour: 23,
        timestamp: new Date().toISOString(),
      })
      .expect(200);

    expect(l4Correlate.body.riskLevel).toBe('L4');
    expect(l4Correlate.body.detectedAnomalies).toContain('WIRE_CUT_OR_SPOOFED_PRIMARY_MOVING_SECONDARY');
    expect(l4Correlate.body.detectedAnomalies).toContain('GSM_GPS_JAMMING_SIGNATURE');
    expect(l4Correlate.body.detectedAnomalies).toContain('GEOFENCE_BORDER_PROXIMITY');
    expect(l4Correlate.body.detectedAnomalies).toContain('OVERDUE_HIGH_SPEED_NIGHT_DRIVING');
    expect(l4Correlate.body.secondaryWokenToHighFrequency).toBe(true);
    expect(l4Correlate.body.socTicketId).toBeTruthy();
    expect(l4Correlate.body.slaMinutes).toBe(10);
    expect(l4Correlate.body.remoteEngineCutoffAllowed).toBe(false);

    // Owner view switches to REALTIME_ALERT_L3_PLUS
    const ownerAlert = await request(app.getHttpServer())
      .get('/v1/vehicles/veh-dad-001/dual-gps/health')
      .set('x-user-role', 'OWNER')
      .expect(200);
    expect(ownerAlert.body.trackingMode).toBe('REALTIME_ALERT_L3_PLUS');

    // SOC Live Wall, Acknowledge (< 10m SLA) & 1-click Police Legal Pack export
    const socDash = await request(app.getHttpServer()).get('/v1/admin/soc/incidents').expect(200);
    expect(socDash.body.fleetGpsCoverageRatio).toBeGreaterThanOrEqual(0.3);
    expect(socDash.body.remoteEngineCutoffAllowed).toBe(false);

    const acked = await request(app.getHttpServer())
      .post(`/v1/admin/soc/incidents/${l4Correlate.body.socTicketId}/acknowledge`)
      .send({ operatorId: 'soc-lead-01', note: 'Dispatched local police liaison & alerted owner' })
      .expect(200);
    expect(acked.body.status).toBe('ACKNOWLEDGED');
    expect(acked.body.withinSla).toBe(true);
    expect(acked.body.remoteEngineCutoffAllowed).toBe(false);

    const pack = await request(app.getHttpServer())
      .get(`/v1/admin/soc/incidents/${l4Correlate.body.socTicketId}/police-pack`)
      .expect(200);
    expect(pack.body.legalBasis).toContain('174');
    expect(pack.body.remoteEngineCutoffAllowed).toBe(false);
    expect(pack.body.dualGpsTimeline.length).toBeGreaterThanOrEqual(2);
  });

  it('WS 3: ND 158/2024 Yellow-Plate Chauffeur, Law 2024 4h/10h Driving Hours Guard, Whole-Vehicle Empty-Leg & RFQ Bidding', async () => {
    // 1. Register Transport Enterprise & reject White Plate / 2-wheeler / expired Contract Badge
    const ent = await request(app.getHttpServer())
      .post('/v1/transport/enterprises')
      .send({
        legalName: 'Công ty TNHH Vận tải Biển Vàng Miền Trung',
        taxCodeMst: '0401998822',
        transportBusinessLicenseNo: 'GPKDVT-DAD-2026-0099',
        licenseExpiresAt: '2029-12-31',
        cityCode: 'DAD',
      })
      .expect(201);

    // Block WHITE plate!
    await request(app.getHttpServer())
      .post('/v1/transport/vehicles')
      .send({
        enterpriseId: ent.body.enterpriseId,
        title: 'White Plate Sedan',
        licensePlate: '43A-111.11',
        plateColor: 'WHITE',
        seats: 5,
        cityCode: 'DAD',
        contractBadgeNumber: 'PH-BAD',
        contractBadgeExpiresAt: '2028-12-31',
        commercialInspectionExpiresAt: '2028-12-31',
        passengerInsuranceExpiresAt: '2028-12-31',
        dailyChauffeurRateVnd: 1800000,
      })
      .expect(400);

    // Block < 4 seats!
    await request(app.getHttpServer())
      .post('/v1/transport/vehicles')
      .send({
        enterpriseId: ent.body.enterpriseId,
        title: 'Two-Wheel Rejected',
        licensePlate: '43B-000.02',
        plateColor: 'YELLOW',
        seats: 2,
        cityCode: 'DAD',
        contractBadgeNumber: 'PH-002',
        contractBadgeExpiresAt: '2028-12-31',
        commercialInspectionExpiresAt: '2028-12-31',
        passengerInsuranceExpiresAt: '2028-12-31',
        dailyChauffeurRateVnd: 500000,
      })
      .expect(400);

    // Block expired Contract Badge!
    await request(app.getHttpServer())
      .post('/v1/transport/vehicles')
      .send({
        enterpriseId: ent.body.enterpriseId,
        title: 'Expired Badge Van',
        licensePlate: '43B-333.44',
        plateColor: 'YELLOW',
        seats: 7,
        cityCode: 'DAD',
        contractBadgeNumber: 'PH-EXPIRED',
        contractBadgeExpiresAt: '2020-01-01',
        commercialInspectionExpiresAt: '2028-12-31',
        passengerInsuranceExpiresAt: '2028-12-31',
        dailyChauffeurRateVnd: 2000000,
      })
      .expect(400);

    // Register compliant Yellow-Plate vehicle
    const ypv = await request(app.getHttpServer())
      .post('/v1/transport/vehicles')
      .send({
        enterpriseId: ent.body.enterpriseId,
        title: 'Ford Transit Limousine 16 Chỗ (Biển Vàng)',
        licensePlate: '43B-999.88',
        plateColor: 'YELLOW',
        seats: 16,
        cityCode: 'DAD',
        contractBadgeNumber: 'PH-HD-DAD-2026-099',
        contractBadgeExpiresAt: '2028-12-31',
        commercialInspectionExpiresAt: '2028-12-31',
        passengerInsuranceExpiresAt: '2028-12-31',
        dailyChauffeurRateVnd: 3000000,
      })
      .expect(201);

    // 2. Law 2024 Driving Hours Guard: >4h continuous (240m) OR >10h daily (600m) BLOCKED!
    const fatiguedDriver = await request(app.getHttpServer())
      .post('/v1/transport/drivers')
      .send({
        enterpriseId: ent.body.enterpriseId,
        fullName: 'Phạm Văn Hùng',
        licenseClass: 'D2',
        licenseNumber: '430180001122',
        continuousDrivingMinutesToday: 210, // 3.5h already driven!
        totalDrivingMinutesToday: 560, // 9h20m daily!
      })
      .expect(201);

    const hoursBlocked = await request(app.getHttpServer())
      .post(`/v1/transport/drivers/${fatiguedDriver.body.driverId}/driving-hours-check`)
      .send({ proposedTripDurationMinutes: 60 }) // 270m > 240m (4h) -> BLOCKED!
      .expect(200);
    expect(hoursBlocked.body.allowed).toBe(false);

    // Booking with fatigued driver blocked (400)
    await request(app.getHttpServer())
      .post('/v1/transport/chauffeur/bookings')
      .send({
        transportVehicleId: ypv.body.vehicleId,
        driverId: fatiguedDriver.body.driverId,
        pickupLocation: 'Sân bay Đà Nẵng',
        dropoffLocation: 'Hội An',
        startAt: '2027-08-10T08:00:00Z',
        estimatedDurationMinutes: 60,
        passengerManifest: [{ fullName: 'Nguyen Khach A' }],
      })
      .expect(400);

    // Fresh driver succeeds with mandatory Passenger Manifest (blocks empty manifest!)
    const freshDriver = await request(app.getHttpServer())
      .post('/v1/transport/drivers')
      .send({
        enterpriseId: ent.body.enterpriseId,
        fullName: 'Lê Hoàng Đức',
        licenseClass: 'D2',
        licenseNumber: '430185003344',
        continuousDrivingMinutesToday: 0,
        totalDrivingMinutesToday: 60,
      })
      .expect(201);

    await request(app.getHttpServer())
      .post('/v1/transport/chauffeur/bookings')
      .send({
        transportVehicleId: ypv.body.vehicleId,
        driverId: freshDriver.body.driverId,
        pickupLocation: 'Sân bay Đà Nẵng',
        dropoffLocation: 'Hội An',
        startAt: '2027-08-10T08:00:00Z',
        estimatedDurationMinutes: 90,
        passengerManifest: [],
      })
      .expect(400);

    const chfBook = await request(app.getHttpServer())
      .post('/v1/transport/chauffeur/bookings')
      .send({
        transportVehicleId: ypv.body.vehicleId,
        driverId: freshDriver.body.driverId,
        pickupLocation: 'Sân bay Đà Nẵng',
        dropoffLocation: 'Hội An',
        startAt: '2027-08-10T08:00:00Z',
        estimatedDurationMinutes: 90,
        passengerManifest: [{ fullName: 'Nguyen Khach A' }, { fullName: 'Tran Khach B' }],
      })
      .expect(201);
    expect(chfBook.body.plateColor).toBe('YELLOW');
    expect(chfBook.body.electronicTransportContractRef).toContain('DRIVO-ND158-EC-');

    // Driver dispatch progression
    await request(app.getHttpServer())
      .post(`/v1/transport/chauffeur/bookings/${chfBook.body.chauffeurBookingId}/dispatch-status`)
      .send({ status: 'EN_ROUTE_PICKUP' })
      .expect(200);
    await request(app.getHttpServer())
      .post(`/v1/transport/chauffeur/bookings/${chfBook.body.chauffeurBookingId}/dispatch-status`)
      .send({ status: 'IN_TRIP' })
      .expect(200);
    await request(app.getHttpServer())
      .post(`/v1/transport/chauffeur/bookings/${chfBook.body.chauffeurBookingId}/dispatch-status`)
      .send({ status: 'COMPLETED' })
      .expect(200);

    await request(app.getHttpServer()).post('/v1/transport/jobs/compliance-expiry-scan').expect(200);

    // 3. Empty-Leg: STRICTLY WHOLE_VEHICLE_CHARTER_ONLY (blocks single-seat, pooling, self-drive drop-off!)
    const emptyLegs = await request(app.getHttpServer()).get('/v1/transport/empty-legs').expect(200);
    expect(emptyLegs.body.length).toBeGreaterThanOrEqual(2);
    const elId = emptyLegs.body[0].emptyLegId;

    await request(app.getHttpServer())
      .post(`/v1/transport/empty-legs/${elId}/book`)
      .send({
        bookingMode: 'SINGLE_SEAT',
        passengerManifest: [{ fullName: 'Passenger 1' }],
      })
      .expect(400);

    await request(app.getHttpServer())
      .post(`/v1/transport/empty-legs/${elId}/book`)
      .send({
        bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
        pooledWithOtherRenters: true,
        passengerManifest: [{ fullName: 'Passenger 1' }],
      })
      .expect(400);

    await request(app.getHttpServer())
      .post(`/v1/transport/empty-legs/${elId}/book`)
      .send({
        bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
        selfDriveDropOffAtDestinationLot: true,
        passengerManifest: [{ fullName: 'Passenger 1' }],
      })
      .expect(400);

    // Valid Whole-Vehicle Charter in MANUAL_CONCIERGE_PILOT -> PENDING_OPS_CONCIERGE -> Ops approve -> CONFIRMED!
    const elBook = await request(app.getHttpServer())
      .post(`/v1/transport/empty-legs/${elId}/book`)
      .send({
        bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
        passengerManifest: [{ fullName: 'Nguyen Family 1' }, { fullName: 'Nguyen Family 2' }],
      })
      .expect(201);
    expect(elBook.body.status).toBe('PENDING_OPS_CONCIERGE');

    const elApproved = await request(app.getHttpServer())
      .post(`/v1/transport/empty-legs/${elId}/ops-approve`)
      .expect(200);
    expect(elApproved.body.status).toBe('CONFIRMED');

    // Switch to AUTO_MATCH -> create & book auto-confirms immediately!
    featureFlags.setEmptyLegMode('AUTO_MATCH');
    const elAuto = await request(app.getHttpServer())
      .post('/v1/transport/empty-legs')
      .send({
        transportVehicleId: ypv.body.vehicleId,
        driverId: freshDriver.body.driverId,
        originCityCode: 'DAD',
        destinationCityCode: 'CXR',
        departureAt: '2027-08-20T09:00:00Z',
        standardOutboundFareVnd: 5000000,
        charterPriceVnd: 2750000,
      })
      .expect(201);
    const elAutoBook = await request(app.getHttpServer())
      .post(`/v1/transport/empty-legs/${elAuto.body.emptyLegId}/book`)
      .send({
        bookingMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
        passengerManifest: [{ fullName: 'Auto Charter Guest' }],
      })
      .expect(201);
    expect(elAutoBook.body.status).toBe('CONFIRMED');
    featureFlags.setEmptyLegMode('MANUAL_CONCIERGE_PILOT');

    // 4. RFQ Multi-Stop / Wedding / Event Bidding
    const rfq = await request(app.getHttpServer())
      .post('/v1/transport/rfqs')
      .send({
        eventType: 'WEDDING',
        cityCode: 'SGN',
        itineraryStops: ['Quận 1 Nhà trai', 'Quận 3 Nhà gái', 'Gem Center Tiệc cưới'],
        startAt: '2027-09-12T06:00:00Z',
        endAt: '2027-09-12T15:00:00Z',
        passengerCount: 6,
      })
      .expect(201);

    const bid1 = await request(app.getHttpServer())
      .post(`/v1/transport/rfqs/${rfq.body.rfqId}/bids`)
      .send({
        enterpriseId: 'ent-sgn-001',
        transportVehicleId: 'ypv-sgn-001',
        driverId: 'drv-sgn-001',
        allInQuoteVnd: 3200000,
        ttlMinutes: 180,
      })
      .expect(201);

    const bid2 = await request(app.getHttpServer())
      .post(`/v1/transport/rfqs/${rfq.body.rfqId}/bids`)
      .send({
        enterpriseId: ent.body.enterpriseId,
        transportVehicleId: ypv.body.vehicleId,
        driverId: freshDriver.body.driverId,
        allInQuoteVnd: 3600000,
        ttlMinutes: 180,
      })
      .expect(201);

    const award = await request(app.getHttpServer())
      .post(`/v1/transport/rfqs/${rfq.body.rfqId}/bids/${bid1.body.bidId}/select`)
      .send({ passengerManifest: [{ fullName: 'Chú Rể A' }, { fullName: 'Cô Dâu B' }] })
      .expect(200);
    expect(award.body.winningBidId).toBe(bid1.body.bidId);
    expect(award.body.closedCompetingBidIds).toContain(bid2.body.bidId);
    expect(award.body.chauffeurBooking.allInTotalVnd).toBe(3200000);

    // List endpoints smoke coverage
    await request(app.getHttpServer()).get('/v1/transport/enterprises').expect(200);
    await request(app.getHttpServer()).get('/v1/transport/vehicles?cityCode=DAD').expect(200);
    await request(app.getHttpServer()).get('/v1/transport/drivers').expect(200);
    await request(app.getHttpServer()).get('/v1/transport/chauffeur/bookings').expect(200);
    await request(app.getHttpServer()).get('/v1/transport/rfqs').expect(200);
  });

  it('WS 4: B2B Corporate Portal, CreditLimit Guard, B2B-Ready VAT Filter, Authorized Driver Invite, Statement Reconciliation & e-Invoice VAT PDF/XML', async () => {
    // Insufficient guarantee blocked (400)
    await request(app.getHttpServer())
      .post('/v1/b2b/accounts')
      .send({
        companyName: 'Low Guarantee Co',
        taxCodeMst: '0311000111',
        gpkdNumber: 'GPKD-001',
        legalRepresentative: 'A',
        frameworkContractRef: 'MSA-1',
        creditLimitVnd: 50000000,
        guaranteeDepositVnd: 1000000, // < 20% required
        billingCycle: 'MONTHLY',
      })
      .expect(400);

    // Create CorporateAccount with 20M credit limit backed by 5M guarantee
    const corp = await request(app.getHttpServer())
      .post('/v1/b2b/accounts')
      .send({
        companyName: 'Công ty Cổ phần Logistics ABC',
        taxCodeMst: '0317778899',
        gpkdNumber: 'GPKD-HCM-0317778899',
        legalRepresentative: 'Nguyễn Thị Lan',
        frameworkContractRef: 'DRIVO-B2B-2026-ABC',
        creditLimitVnd: 20000000,
        guaranteeDepositVnd: 5000000,
        billingCycle: 'MONTHLY',
      })
      .expect(201);

    const cc = await request(app.getHttpServer())
      .post(`/v1/b2b/accounts/${corp.body.corporateId}/cost-centers`)
      .send({ code: 'CC-OPS', name: 'Phòng Vận hành', monthlyBudgetVnd: 15000000 })
      .expect(201);

    // Invite & bind Authorized B2B Driver personal NFC eKYC + GPLX
    const invite = await request(app.getHttpServer())
      .post(`/v1/b2b/accounts/${corp.body.corporateId}/employees/invite`)
      .send({
        email: 'employee.driver@abc.vn',
        fullName: 'Nguyen Minh Anh',
        role: 'AUTHORIZED_EMPLOYEE',
        costCenterId: cc.body.costCenterId,
      })
      .expect(201);
    const accepted = await request(app.getHttpServer())
      .post(`/v1/b2b/invitations/${invite.body.invitationId}/accept`)
      .send({ userId: 'user-renter-001' })
      .expect(200);
    expect(accepted.body.status).toBe('ACTIVE');
    expect(accepted.body.personalEkycVerified).toBe(true);
    expect(accepted.body.personalGplxVerified).toBe(true);

    // B2B-Ready VAT vehicle filter excludes personal P2P veh-hcm-001 & veh-hcm-003!
    const vatReadyList = await request(app.getHttpServer())
      .get('/v1/b2b/vehicles/vat-ready?requireVatInvoice=true')
      .expect(200);
    expect(vatReadyList.body.every((v: { isB2bVatReady: boolean }) => v.isB2bVatReady)).toBe(true);
    expect(vatReadyList.body.some((v: { vehicleId: string }) => v.vehicleId === 'veh-hcm-001')).toBe(false);

    // Booking with VAT requested on PERSONAL_NO_VAT vehicle -> 403 BLOCKED!
    await request(app.getHttpServer())
      .post(`/v1/b2b/accounts/${corp.body.corporateId}/bookings`)
      .send({
        vehicleId: 'veh-hcm-001',
        costCenterId: cc.body.costCenterId,
        authorizedDriverUserId: 'user-renter-001',
        serviceType: 'SELF_DRIVE',
        startAt: '2027-10-01T08:00:00Z',
        endAt: '2027-10-03T08:00:00Z',
        requireVatInvoice: true,
      })
      .expect(403);

    // Over-credit-limit order (> 20M VND) -> 400 B2B_CREDIT_LIMIT_EXCEEDED!
    await request(app.getHttpServer())
      .post(`/v1/b2b/accounts/${corp.body.corporateId}/bookings`)
      .send({
        vehicleId: 'veh-hcm-004', // 2.4M/day * 10 days + 10% VAT = 26.4M > 20M!
        costCenterId: cc.body.costCenterId,
        authorizedDriverUserId: 'user-renter-001',
        serviceType: 'SELF_DRIVE',
        startAt: '2027-10-01T08:00:00Z',
        endAt: '2027-10-11T08:00:00Z',
        requireVatInvoice: true,
      })
      .expect(400);

    // Valid B2B VAT-ready booking (veh-hcm-002 HOUSEHOLD_BUSINESS_VAT, 3 days -> 3.6M + 360k VAT = 3.96M)
    const b2bBook = await request(app.getHttpServer())
      .post(`/v1/b2b/accounts/${corp.body.corporateId}/bookings`)
      .send({
        vehicleId: 'veh-hcm-002',
        costCenterId: cc.body.costCenterId,
        authorizedDriverUserId: 'user-renter-001',
        serviceType: 'SELF_DRIVE',
        startAt: '2027-10-01T08:00:00Z',
        endAt: '2027-10-04T08:00:00Z',
        requireVatInvoice: true,
      })
      .expect(201);
    expect(b2bBook.body.totalAmountVnd).toBe(3960000);
    expect(b2bBook.body.ledgerJournalId).toBeTruthy();

    // Dept approve -> generate statement -> reconcile TGTT/Bank transfer -> issue e-Invoice VAT PDF/XML!
    await request(app.getHttpServer())
      .post(`/v1/b2b/bookings/${b2bBook.body.b2bBookingId}/approve`)
      .send({ decision: 'APPROVED' })
      .expect(200);

    const stmt = await request(app.getHttpServer())
      .post(`/v1/b2b/accounts/${corp.body.corporateId}/statements/generate`)
      .send({ periodLabel: '2027-10' })
      .expect(201);
    expect(stmt.body.totalDueVnd).toBe(3960000);
    expect(stmt.body.settlementChannel).toBe('TGTT_BANK_TRANSFER');

    const reconciled = await request(app.getHttpServer())
      .post(`/v1/b2b/statements/${stmt.body.statementId}/reconcile-payment`)
      .send({ bankTransferRef: 'VCB-B2B-202710-991', paidAmountVnd: 3960000 })
      .expect(200);
    expect(reconciled.body.status).toBe('PAID_RECONCILED');

    const vatInv = await request(app.getHttpServer())
      .post('/v1/b2b/invoices/vat/issue')
      .send({ corporateId: corp.body.corporateId, b2bBookingId: b2bBook.body.b2bBookingId })
      .expect(201);
    expect(vatInv.body.vatAmountVnd).toBe(360000);
    expect(vatInv.body.pdfDownloadUrl).toContain('.pdf');
    expect(vatInv.body.xmlPayload).toContain('<HDon>');

    const dash = await request(app.getHttpServer())
      .get(`/v1/b2b/accounts/${corp.body.corporateId}`)
      .expect(200);
    expect(dash.body.account.currentPostpaidBalanceVnd).toBe(0);
    expect(dash.body.totalVatInvoicesIssued).toBe(1);
    expect(JSON.stringify(dash.body).toLowerCase()).not.toContain('wallet');

    // B2B list endpoints smoke coverage
    await request(app.getHttpServer()).get('/v1/b2b/accounts').expect(200);
    await request(app.getHttpServer()).get(`/v1/b2b/accounts/${corp.body.corporateId}/employees`).expect(200);
    await request(app.getHttpServer()).get(`/v1/b2b/accounts/${corp.body.corporateId}/bookings`).expect(200);
    await request(app.getHttpServer()).get(`/v1/b2b/accounts/${corp.body.corporateId}/statements`).expect(200);
    await request(app.getHttpServer()).get(`/v1/b2b/accounts/${corp.body.corporateId}/invoices`).expect(200);
  });

  it('WS 5 & 6: Trust Score ML v2 (>=10,000 Gate + Top 3 Reasons), Dynamic Pricing Bounds, EV OEM Fallback, ICAO 9303 Passport, Geneva 1949 Block -> Chauffeur CTA, Bilingual Docs & Gate 3 Scorecard', async () => {
    // 1. Trust Score ML v2: default CHAMPION_CHALLENGER_SHADOW (< 10,000 trips), Top 3 Reason Codes, ZERO CIC/BHXH
    const mlProfile = await request(app.getHttpServer())
      .get('/v1/trust-score/ml/me')
      .set('x-user-id', 'user-renter-001')
      .expect(200);
    expect(mlProfile.body.mode).toBe('CHAMPION_CHALLENGER_SHADOW');
    expect(mlProfile.body.topReasonCodes).toHaveLength(3);
    expect(mlProfile.body.usesExternalCreditData).toBe(false);
    expect(mlProfile.body.usesBhxhData).toBe(false);
    expect(mlProfile.body.minLabeledTripsRequired).toBe(10000);

    // HARD-BLOCK ACTIVE_DECISION when labeled completed trips < 10,000!
    await request(app.getHttpServer())
      .put('/v1/admin/trust-score/ml/mode')
      .send({ mode: 'ACTIVE_DECISION', labeledCompletedTripsCount: 9999 })
      .expect(400);

    // Succeeds once labeled trips >= 10,000
    const mlActive = await request(app.getHttpServer())
      .put('/v1/admin/trust-score/ml/mode')
      .send({ mode: 'ACTIVE_DECISION', labeledCompletedTripsCount: 10500 })
      .expect(200);
    expect(mlActive.body.mode).toBe('ACTIVE_DECISION');
    expect(mlActive.body.readyForActiveDecision).toBe(true);
    await request(app.getHttpServer()).get('/v1/admin/trust-score/ml/governance').expect(200);

    // 2. Market Dynamic Pricing Suggestions clamped strictly to [min_floor, max_ceiling], frozen on booking
    const dynSug = await request(app.getHttpServer())
      .get('/v1/pricing/dynamic-suggestions/veh-dad-001?isHoliday=true')
      .expect(200);
    expect(dynSug.body.suggestedDailyRateVnd).toBeGreaterThanOrEqual(dynSug.body.ownerMinFloorVnd);
    expect(dynSug.body.suggestedDailyRateVnd).toBeLessThanOrEqual(dynSug.body.ownerMaxCeilingVnd);
    expect(dynSug.body.frozenOnBooking).toBe(true);

    const dynApplied = await request(app.getHttpServer())
      .post('/v1/pricing/dynamic-suggestions/veh-dad-001/apply')
      .set('x-user-id', 'user-owner-001')
      .send({ applySuggestedRateVnd: 9999999 }) // automatically clamped to ownerMaxCeilingVnd!
      .expect(200);
    expect(dynApplied.body.appliedDailyRateVnd).toBe(dynSug.body.ownerMaxCeilingVnd);
    expect(dynApplied.body.frozenOnExistingBookings).toBe(true);

    // 3. EV OEM Telemetry Adapter: automatic ML Kit OCR + ΔSoC fallback -> OAuth2 live -> charging invoice sync
    const evFallback = await request(app.getHttpServer())
      .get('/v1/ev/oem/veh-hcm-002/telemetry')
      .expect(200);
    expect(evFallback.body.source).toBe('ML_KIT_OCR_DELTA_SOC_FALLBACK');
    expect(evFallback.body.freeChargingPromoBadgeAllowed).toBe(false);

    await request(app.getHttpServer())
      .post('/v1/ev/oem/connect')
      .send({
        vehicleId: 'veh-hcm-002',
        oemProvider: 'VINFAST_CONNECTED',
        oauthConsentCode: 'vf_oauth_consent_ok_001',
        ownerConsentGranted: true,
      })
      .expect(201);

    const evLive = await request(app.getHttpServer())
      .get('/v1/ev/oem/veh-hcm-002/telemetry')
      .expect(200);
    expect(evLive.body.source).toBe('OEM_OAUTH2_LIVE');
    expect(evLive.body.socPercent).toBeGreaterThan(0);

    const evInvoice = await request(app.getHttpServer())
      .post('/v1/ev/oem/veh-hcm-002/charging-invoices/sync')
      .send({
        partnerStationNetwork: 'EV_FAST_DC_PARTNER',
        kwhDelivered: 32.5,
        sessionId: 'chg-sess-001',
      })
      .expect(201);
    expect(evInvoice.body.totalVnd).toBe(Math.round(32.5 * 3858));

    // 4. ICAO 9303 e-Passport NFC Verification & International License BR-01
    // Reject failed Passive Auth
    await request(app.getHttpServer())
      .post('/v1/ekyc/passport-icao/verify')
      .send({
        mrzDocumentNumber: 'P98765432',
        nationalityIso3: 'USA',
        fullName: 'JOHN SMITH',
        dateOfBirth: '1990-05-12',
        expiryDate: '2031-05-12',
        bacPaceVerified: true,
        passiveAuthPassed: false,
        livenessScore: 0.95,
        vendorSessionToken: 'icao_tok_fail',
      })
      .expect(400);

    const icaoOk = await request(app.getHttpServer())
      .post('/v1/ekyc/passport-icao/verify')
      .set('x-user-id', 'user-driver-002')
      .send({
        mrzDocumentNumber: 'C01X00T47',
        nationalityIso3: 'DEU',
        fullName: 'ERIKA MUSTERMANN',
        dateOfBirth: '1989-08-12',
        expiryDate: '2032-08-12',
        bacPaceVerified: true,
        passiveAuthPassed: true,
        livenessScore: 0.96,
        vendorSessionToken: 'icao_tok_ok_001',
      })
      .expect(201);
    expect(icaoOk.body.icao9303Verified).toBe(true);
    expect(icaoOk.body.passportMaskedNumber).not.toBe('C01X00T47');

    // Vienna 1968 IDP + valid home license -> ALLOWED!
    const viennaOk = await request(app.getHttpServer())
      .post('/v1/ekyc/international-license/check')
      .send({
        licenseType: 'VIENNA_1968_IDP',
        homeLicenseValid: true,
        issuingCountryIso3: 'DEU',
        licenseExpiresAt: '2029-01-01',
        expectedReturnAt: '2027-06-15',
      })
      .expect(200);
    expect(viennaOk.body.selfDriveEligible).toBe(true);

    // Geneva 1949 IDP -> EXPLICITLY BLOCKED + immediate Chauffeur Service redirect CTA!
    const genevaBlocked = await request(app.getHttpServer())
      .post('/v1/ekyc/international-license/check')
      .send({
        licenseType: 'GENEVA_1949_IDP',
        homeLicenseValid: true,
        issuingCountryIso3: 'USA',
        licenseExpiresAt: '2029-01-01',
        expectedReturnAt: '2027-06-15',
      })
      .expect(200);
    expect(genevaBlocked.body.selfDriveEligible).toBe(false);
    expect(genevaBlocked.body.reasonCode).toBe('GENEVA_1949_IDP_NOT_VALID_IN_VIETNAM');
    expect(genevaBlocked.body.chauffeurRedirectCta.action).toBe('BOOK_CHAUFFEUR_SERVICE');
    expect(genevaBlocked.body.chauffeurRedirectCta.mobileRoute).toBe('/r/chauffeur');
    expect(genevaBlocked.body.chauffeurRedirectCta.webRoute).toBe('/co-tai-xe');

    // Raw foreign license -> EXPLICITLY BLOCKED + Chauffeur CTA!
    const rawForeignBlocked = await request(app.getHttpServer())
      .post('/v1/ekyc/international-license/check')
      .send({
        licenseType: 'RAW_FOREIGN_LICENSE_ONLY',
        homeLicenseValid: true,
        issuingCountryIso3: 'AUS',
        licenseExpiresAt: '2029-01-01',
        expectedReturnAt: '2027-06-15',
      })
      .expect(200);
    expect(rawForeignBlocked.body.selfDriveEligible).toBe(false);
    expect(rawForeignBlocked.body.chauffeurRedirectCta).toBeTruthy();

    // 5. Bilingual vi/en Contract, 16+ pt Handover Report & Insurance Exclusions
    const biDocs = await request(app.getHttpServer())
      .get('/v1/documents/bilingual/booking-demo-001?locale=both')
      .expect(200);
    expect(biDocs.body.electronicContract.clausesVi.length).toBeGreaterThanOrEqual(4);
    expect(biDocs.body.electronicContract.clausesEn.length).toBeGreaterThanOrEqual(4);
    expect(biDocs.body.handoverReportTemplate.checkpoints.length).toBeGreaterThanOrEqual(16);
    expect(biDocs.body.insuranceExclusions.itemsEn.length).toBeGreaterThanOrEqual(4);

    // 6. 5-City Scale Config + Regional 24/7 Rescue Directories & Gate 3 Executive Scorecard
    const cities5 = await request(app.getHttpServer()).get('/v1/cities/v2').expect(200);
    expect(cities5.body.map((c: { cityCode: string }) => c.cityCode)).toEqual([
      'SGN',
      'HAN',
      'DAD',
      'CXR',
      'PQC',
    ]);
    expect(cities5.body.every((c: { rescuePartners24x7: unknown[] }) => c.rescuePartners24x7.length >= 1)).toBe(true);

    const gate3 = await request(app.getHttpServer()).get('/v1/admin/gate3-scorecard').expect(200);
    expect(gate3.body.targetMonthlyCompletedTrips).toBe(5000);
    expect(gate3.body.targetMaxBurnMultiple).toBe(2.0);
    expect(gate3.body.targetProfitableCitiesCount).toBe(2);
    expect(gate3.body.targetTier2IotUnlockRate).toBe(0.995);
    expect(gate3.body.targetMaxSocL4Minutes).toBe(10);
    expect(gate3.body.cityBreakdown).toHaveLength(5);

    // Final Double-Entry Ledger Balance Invariant across ALL MVP + V1.5 + V2.0 postings!
    const recon = ledgerService.getReconciliationReport();
    expect(recon.balanced).toBe(true);
    expect(recon.totalDebitsVnd).toBe(recon.totalCreditsVnd);
  });
});
