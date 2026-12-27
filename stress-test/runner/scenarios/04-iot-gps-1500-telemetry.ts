import { StressHttpClient, runWithConcurrency } from '../http-client';
import { AssertionCollector, ScenarioResult, computeLatencyStats, round2 } from '../metrics';

interface QuoteResponse {
  priceQuoteId: string;
}

interface BookingResponse {
  id: string;
}

interface TheftRiskEvaluation {
  alertId?: string;
  vehicleId: string;
  riskScore: number;
  level: 'L0' | 'L1' | 'L2' | 'L3' | 'L4';
  remoteEngineCutoffAllowed: boolean;
  smsFallbackTriggered: boolean;
  suppressedByRenter?: boolean;
  suppressionReason?: string | null;
  processedAt: string;
}

interface OwnerGpsTrackingResponse {
  bookingId: string;
  vehicleId: string;
  trackingMode: 'COARSE_PRIVACY_INTERVAL' | 'REALTIME_ALERT_L3_PLUS';
  refreshIntervalMinutes: number;
  latitude: number;
  longitude: number;
  riskScore: number;
  level: 'L0' | 'L1' | 'L2' | 'L3' | 'L4';
  suppressedByRenter: boolean;
  remoteEngineCutoffAllowed: boolean;
}

interface FalseAlarmResponse {
  bookingId: string;
  reasonCode: string;
  acknowledged: boolean;
  downgradedToLevel: string;
  remoteEngineCutoffAllowed: boolean;
}

interface SecurityAlertsOverview {
  totalDevicesTracked: number;
  totalL3PlusAlerts: number;
  suppressedL3PlusAlerts: number;
  gpsL3FalseAlarmRate: number;
  remoteEngineCutoffAllowed: boolean;
  recentAlerts: TheftRiskEvaluation[];
}

export async function runScenario4IotGps1500Telemetry(
  client: StressHttpClient,
): Promise<ScenarioResult> {
  const assertions = new AssertionCollector();

  // Create a live booking for owner GPS privacy + renter 1-tap false-alarm suppression verification
  const startAt = new Date(Date.now() + 900 * 3600 * 1000).toISOString();
  const endAt = new Date(Date.now() + 948 * 3600 * 1000).toISOString();
  const quote = await client.post<QuoteResponse>('/pricing/quotes', {
    vehicleId: 'veh-hcm-001',
    startAt,
    endAt,
  });
  const booking = await client.post<BookingResponse>(
    '/bookings',
    {
      vehicleId: 'veh-hcm-001',
      priceQuoteId: quote.body.priceQuoteId,
      startAt,
      endAt,
      instantBook: true,
      acceptedInsuranceExclusions: true,
    },
    {
      idempotencyKey: client.newIdempotencyKey(),
      headers: { 'x-user-id': 'user-renter-001' },
    },
  );
  const liveBookingId = booking.body.id;

  // ============================================================================
  // PART A: 1,500 simulated 4G GPS vehicles streaming telemetry into IotGateway
  // ============================================================================
  const vehicleCount = 1500;
  const packets = Array.from({ length: vehicleCount }, (_, idx) => {
    const isHan = idx % 3 === 0;
    const baseLat = isHan ? 21.0285 : 10.7769;
    const baseLng = isHan ? 105.8542 : 106.7009;
    const jitterLat = ((idx % 50) - 25) * 0.001;
    const jitterLng = ((idx % 40) - 20) * 0.001;

    // 60 critical L4 tamper + border anomalies (score = 100 >= 90)
    // ~90 high-risk L3 signal-loss + overdue + low-battery anomalies (35+25+20 = 80 >= 75)
    const isL4 = idx % 25 === 0;
    const isL3 = !isL4 && idx % 16 === 0;

    return {
      expectedSeverity: isL4 ? ('L4' as const) : isL3 ? ('L3' as const) : ('NORMAL' as const),
      payload: {
        deviceId: `gps4g-${String(idx + 1).padStart(4, '0')}`,
        vehicleId: `veh-sim-${String(idx + 1).padStart(4, '0')}`,
        bookingId: null as string | null,
        latitude: Number((baseLat + jitterLat).toFixed(5)),
        longitude: Number((baseLng + jitterLng).toFixed(5)),
        speedKmh: isL4 ? 78 : isL3 ? 52 : 35 + (idx % 30),
        accOn: true,
        batteryPercent: isL4 ? 12 : isL3 ? 12 : 84,
        signalLostMinutes: isL4 ? 120 : isL3 ? 95 : 0,
        tamperDetected: isL4,
        outsideBorderGeofence: isL4,
        overdueHours: isL4 ? 6.5 : isL3 ? 3.5 : 0,
        timestamp: new Date().toISOString(),
      },
    };
  });

  const allLatencies: number[] = [];
  const l3L4AlertLatencies: number[] = [];
  let ingestErrors = 0;
  let l3Emitted = 0;
  let l4Emitted = 0;
  let smsFallbackTriggered = 0;
  let remoteCutoffViolations = 0;

  const startedAt = process.hrtime.bigint();
  await runWithConcurrency(packets, 100, async (item) => {
    const res = await client.post<TheftRiskEvaluation>('/iot/telemetry', item.payload);
    allLatencies.push(res.latencyMs);

    if (res.status !== 200 && res.status !== 201) {
      ingestErrors += 1;
      return;
    }

    const ev = res.body;
    if (ev?.remoteEngineCutoffAllowed !== false) {
      remoteCutoffViolations += 1;
    }
    if (ev?.smsFallbackTriggered === true) {
      smsFallbackTriggered += 1;
    }
    if (ev?.level === 'L3') {
      l3Emitted += 1;
      l3L4AlertLatencies.push(res.latencyMs);
    } else if (ev?.level === 'L4') {
      l4Emitted += 1;
      l3L4AlertLatencies.push(res.latencyMs);
    }
  });
  const durationMs = Number(process.hrtime.bigint() - startedAt) / 1_000_000;

  const overallStats = computeLatencyStats(allLatencies);
  const alertStats = computeLatencyStats(l3L4AlertLatencies);
  const throughputRps = vehicleCount / (durationMs / 1000);

  assertions.check(
    'All 1,500 simulated 4G GPS devices ingested with zero HTTP errors',
    ingestErrors === 0 && allLatencies.length === 1500,
    `ingested=${allLatencies.length}, errors=${ingestErrors}`,
  );
  assertions.check(
    'L3 & L4 theft risk alerts emitted for injected tamper/border/overdue anomalies',
    l3Emitted > 0 && l4Emitted > 0 && l3L4AlertLatencies.length >= 140,
    `l3Emitted=${l3Emitted}, l4Emitted=${l4Emitted}, smsFallbackTriggered=${smsFallbackTriggered}`,
  );
  assertions.check(
    'L3/L4 alert dispatch P95 < 250ms and P99 < 500ms',
    alertStats.p95Ms < 250 && alertStats.p99Ms < 500,
    `l3L4P95=${alertStats.p95Ms}ms, l3L4P99=${alertStats.p99Ms}ms`,
  );
  assertions.check(
    'ZERO remote engine cut-off invariant across all 1,500 vehicles',
    remoteCutoffViolations === 0,
    `remoteCutoffViolations=${remoteCutoffViolations}`,
  );

  // ============================================================================
  // PART B: Owner Privacy (<L3 15-30m coarse vs >=L3 realtime) & False-Alarm Suppression
  // ============================================================================
  // 1. Normal telemetry on live booking -> owner tracking must be 15-30m coarse (< L3)
  await client.post<TheftRiskEvaluation>('/iot/telemetry', {
    deviceId: 'gps4g-live-001',
    vehicleId: 'veh-hcm-001',
    bookingId: liveBookingId,
    latitude: 10.7769,
    longitude: 106.7009,
    speedKmh: 30,
    accOn: true,
    batteryPercent: 92,
    signalLostMinutes: 0,
    tamperDetected: false,
    outsideBorderGeofence: false,
    overdueHours: 0,
    timestamp: new Date().toISOString(),
  });
  const coarseTrackRes = await client.get<OwnerGpsTrackingResponse>(
    `/bookings/${liveBookingId}/gps-tracking`,
    { headers: { 'x-user-id': 'user-owner-001' } },
  );
  const coarseIntervalOk =
    coarseTrackRes.status === 200 &&
    coarseTrackRes.body?.trackingMode === 'COARSE_PRIVACY_INTERVAL' &&
    coarseTrackRes.body?.refreshIntervalMinutes >= 15 &&
    coarseTrackRes.body?.refreshIntervalMinutes <= 30 &&
    coarseTrackRes.body?.remoteEngineCutoffAllowed === false;

  assertions.check(
    'P2P Owner GPS tracking enforces 15-30m coarse refresh when alert < L3',
    coarseIntervalOk,
    `status=${coarseTrackRes.status}, trackingMode=${String(coarseTrackRes.body?.trackingMode)}, refreshIntervalMinutes=${String(coarseTrackRes.body?.refreshIntervalMinutes)}`,
  );

  // 2. Trigger L3 basement false-alarm (tamper + 25m signal loss = score 80 -> L3), then 1-tap suppress
  const preSuppressRes = await client.post<TheftRiskEvaluation>('/iot/telemetry', {
    deviceId: 'gps4g-live-001',
    vehicleId: 'veh-hcm-001',
    bookingId: liveBookingId,
    latitude: 10.7769,
    longitude: 106.7009,
    speedKmh: 0,
    accOn: false,
    batteryPercent: 88,
    signalLostMinutes: 25,
    tamperDetected: true,
    outsideBorderGeofence: false,
    overdueHours: 0,
    timestamp: new Date().toISOString(),
  });
  const suppressRes = await client.post<FalseAlarmResponse>(
    `/bookings/${liveBookingId}/gps-false-alarm-response`,
    {
      reasonCode: 'UNDERGROUND_BASEMENT',
      note: 'Xe dang do tang ham B2',
    },
    { headers: { 'x-user-id': 'user-renter-001' } },
  );
  // Follow-up basement signal-drop packet must remain suppressed (< L3)
  const postSuppressPacket = await client.post<TheftRiskEvaluation>('/iot/telemetry', {
    deviceId: 'gps4g-live-001',
    vehicleId: 'veh-hcm-001',
    bookingId: liveBookingId,
    latitude: 10.7769,
    longitude: 106.7009,
    speedKmh: 0,
    accOn: false,
    batteryPercent: 86,
    signalLostMinutes: 60,
    tamperDetected: true,
    outsideBorderGeofence: false,
    overdueHours: 0,
    timestamp: new Date().toISOString(),
  });
  const suppressedOk =
    preSuppressRes.body?.level === 'L3' &&
    suppressRes.status === 200 &&
    suppressRes.body?.acknowledged === true &&
    suppressRes.body?.downgradedToLevel === 'L1' &&
    postSuppressPacket.body?.suppressedByRenter === true &&
    postSuppressPacket.body?.level === 'L1';

  assertions.check(
    'Renter 1-tap basement false-alarm suppression downgrades L3 -> L1 and suppresses follow-up drops',
    suppressedOk,
    `preLevel=${String(preSuppressRes.body?.level)}, downgradedTo=${String(suppressRes.body?.downgradedToLevel)}, postLevel=${String(postSuppressPacket.body?.level)}, suppressedByRenter=${String(postSuppressPacket.body?.suppressedByRenter)}`,
  );

  // 3. Genuine L4 border + overdue + tamper on live booking -> NOT suppressed, unlocks realtime tracking (>= L3)
  await client.post<TheftRiskEvaluation>('/iot/telemetry', {
    deviceId: 'gps4g-live-001',
    vehicleId: 'veh-hcm-001',
    bookingId: liveBookingId,
    latitude: 11.08,
    longitude: 106.16,
    speedKmh: 85,
    accOn: true,
    batteryPercent: 10,
    signalLostMinutes: 130,
    tamperDetected: true,
    outsideBorderGeofence: true,
    overdueHours: 6.5,
    timestamp: new Date().toISOString(),
  });
  const realtimeTrackRes = await client.get<OwnerGpsTrackingResponse>(
    `/bookings/${liveBookingId}/gps-tracking`,
    { headers: { 'x-user-id': 'user-owner-001' } },
  );
  assertions.check(
    'Owner GPS tracking upgrades to REALTIME_ALERT_L3_PLUS ONLY when alert >= L3 (zero remote engine cut-off)',
    realtimeTrackRes.status === 200 &&
      realtimeTrackRes.body?.trackingMode === 'REALTIME_ALERT_L3_PLUS' &&
      realtimeTrackRes.body?.refreshIntervalMinutes === 0 &&
      realtimeTrackRes.body?.remoteEngineCutoffAllowed === false,
    `status=${realtimeTrackRes.status}, trackingMode=${String(realtimeTrackRes.body?.trackingMode)}, refreshIntervalMinutes=${String(realtimeTrackRes.body?.refreshIntervalMinutes)}, remoteEngineCutoffAllowed=${String(realtimeTrackRes.body?.remoteEngineCutoffAllowed)}`,
  );

  // 4. Verify Admin Security GPS Desk reflects 1,500+ devices, L3/L4 alerts & false-alarm metrics
  const deskRes = await client.get<SecurityAlertsOverview>('/admin/security-gps/alerts', {
    headers: { 'x-admin-role': 'OPS_REVIEWER' },
  });
  assertions.check(
    'Admin GPS Security Desk tracks >= 1,500 devices, L3+ alerts & suppressed false alarms',
    deskRes.status === 200 &&
      (deskRes.body?.totalDevicesTracked ?? 0) >= 1500 &&
      (deskRes.body?.suppressedL3PlusAlerts ?? 0) >= 1 &&
      deskRes.body?.remoteEngineCutoffAllowed === false,
    `devicesTracked=${deskRes.body?.totalDevicesTracked}, totalL3Plus=${deskRes.body?.totalL3PlusAlerts}, suppressed=${deskRes.body?.suppressedL3PlusAlerts}, falseAlarmRate=${deskRes.body?.gpsL3FalseAlarmRate}`,
  );

  return {
    id: 'SCENARIO_4',
    name: '1,500 Simulated 4G GPS Devices -> IotGateway Telemetry, L3/L4 Latency & False-Alarm Suppression',
    passed: assertions.allPassed,
    durationMs,
    throughputRps,
    latency: overallStats,
    metrics: {
      simulatedVehicles: vehicleCount,
      telemetryPacketsIngested: allLatencies.length - ingestErrors,
      l3AlertsEmitted: l3Emitted,
      l4AlertsEmitted: l4Emitted,
      smsFallbackTriggered,
      l3L4AlertP50Ms: alertStats.p50Ms,
      l3L4AlertP95Ms: alertStats.p95Ms,
      l3L4AlertP99Ms: alertStats.p99Ms,
      remoteCutoffViolations,
      falseAlarmSuppressed: suppressedOk,
      adminDevicesTracked: deskRes.body?.totalDevicesTracked ?? 0,
      throughputPacketsPerSec: round2(throughputRps),
    },
    assertions: assertions.toArray(),
  };
}
