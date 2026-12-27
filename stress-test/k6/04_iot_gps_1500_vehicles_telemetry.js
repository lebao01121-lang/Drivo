import { check, group } from 'k6';
import http from 'k6/http';
import { Counter, Rate, Trend } from 'k6/metrics';
import {
  BASE_URL,
  CITY_PRESETS,
  buildHeaders,
  futureIsoWindow,
  safeJson,
  uuidv4,
} from './lib/drivo-helpers.js';

const telemetryIngestMs = new Trend('telemetry_ingest_ms', true);
const l3L4AlertDispatchMs = new Trend('l3_l4_alert_dispatch_ms', true);
const telemetryPacketsSent = new Counter('telemetry_packets_sent');
const l3AlertsEmitted = new Counter('l3_alerts_emitted');
const l4AlertsEmitted = new Counter('l4_alerts_emitted');
const remoteCutoffViolations = new Counter('remote_cutoff_violations');
const falseAlarmSuppressionRate = new Rate('false_alarm_suppression_rate');
const ownerPrivacyRuleRate = new Rate('owner_privacy_rule_rate');

const VEHICLE_COUNT = Number(__ENV.VEHICLE_COUNT || 1500);
const STREAM_VUS = Number(__ENV.STREAM_VUS || 150);

export const options = {
  scenarios: {
    iot_gps_1500_vehicles_stream: {
      executor: 'shared-iterations',
      exec: 'runTelemetryStream',
      vus: STREAM_VUS,
      iterations: VEHICLE_COUNT,
      maxDuration: '90s',
    },
    renter_false_alarm_and_privacy_check: {
      executor: 'per-vu-iterations',
      exec: 'runFalseAlarmAndPrivacyFlow',
      vus: 1,
      iterations: 1,
      startTime: '2s',
      maxDuration: '30s',
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    telemetry_ingest_ms: ['p(95)<200', 'p(99)<400'],
    l3_l4_alert_dispatch_ms: ['p(95)<250', 'p(99)<500'],
    remote_cutoff_violations: ['count==0'],
    false_alarm_suppression_rate: ['rate==1'],
    owner_privacy_rule_rate: ['rate==1'],
  },
};

export function setup() {
  // Create a live booking for privacy & false-alarm suppression verification
  const win = futureIsoWindow(900, 48);
  const quote = safeJson(
    http.post(
      `${BASE_URL}/pricing/quotes`,
      JSON.stringify({ vehicleId: 'veh-hcm-001', startAt: win.startAt, endAt: win.endAt }),
      { headers: buildHeaders() },
    ),
  );
  const booking = safeJson(
    http.post(
      `${BASE_URL}/bookings`,
      JSON.stringify({
        vehicleId: 'veh-hcm-001',
        priceQuoteId: quote.priceQuoteId,
        startAt: win.startAt,
        endAt: win.endAt,
        instantBook: true,
        acceptedInsuranceExclusions: true,
      }),
      {
        headers: buildHeaders({
          'Idempotency-Key': uuidv4(),
          'x-user-id': 'user-renter-001',
        }),
      },
    ),
  );

  return {
    bookingId: booking && booking.id ? booking.id : 'booking-iot-smoke',
    vehicleCount: VEHICLE_COUNT,
  };
}

export function runTelemetryStream(data) {
  const vehicleIndex = ((__VU - 1) * 10 + __ITER) % data.vehicleCount;
  const isHan = vehicleIndex % 3 === 0;
  const city = isHan ? CITY_PRESETS.HAN : CITY_PRESETS.SGN;
  const jitterLat = ((vehicleIndex % 50) - 25) * 0.001;
  const jitterLng = ((vehicleIndex % 40) - 20) * 0.001;

  // Inject realistic Tet anomaly mix:
  // ~4% L4 critical tamper + border geofence breach, ~6% L3 signal loss + overdue
  const isL4Anomaly = vehicleIndex % 25 === 0;
  const isL3Anomaly = !isL4Anomaly && vehicleIndex % 16 === 0;

  const packet = {
    deviceId: `gps4g-${String(vehicleIndex + 1).padStart(4, '0')}`,
    vehicleId: `veh-sim-${String(vehicleIndex + 1).padStart(4, '0')}`,
    bookingId: vehicleIndex === 0 ? data.bookingId : null,
    latitude: Number((city.lat + jitterLat).toFixed(5)),
    longitude: Number((city.lng + jitterLng).toFixed(5)),
    speedKmh: isL4Anomaly ? 78 : isL3Anomaly ? 55 : 35 + (vehicleIndex % 30),
    accOn: true,
    batteryPercent: isL4Anomaly ? 12 : isL3Anomaly ? 12 : 82,
    signalLostMinutes: isL4Anomaly ? 120 : isL3Anomaly ? 95 : 0,
    tamperDetected: isL4Anomaly,
    outsideBorderGeofence: isL4Anomaly,
    overdueHours: isL4Anomaly ? 6.5 : isL3Anomaly ? 3.5 : 0,
    timestamp: new Date().toISOString(),
  };

  group('IotGateway 4G GPS Telemetry Ingest (1500 vehicles)', () => {
    const res = http.post(`${BASE_URL}/iot/telemetry`, JSON.stringify(packet), {
      headers: buildHeaders(),
      tags: {
        endpoint: 'iot_telemetry',
        anomaly: isL4Anomaly ? 'L4' : isL3Anomaly ? 'L3' : 'NORMAL',
      },
    });
    telemetryIngestMs.add(res.timings.duration);
    telemetryPacketsSent.add(1);

    const body = safeJson(res);
    if (body && body.remoteEngineCutoffAllowed !== false) {
      remoteCutoffViolations.add(1);
    }
    if (body && (body.level === 'L3' || body.level === 'L4')) {
      l3L4AlertDispatchMs.add(res.timings.duration);
      if (body.level === 'L3') {
        l3AlertsEmitted.add(1);
      } else {
        l4AlertsEmitted.add(1);
      }
    }

    check(res, {
      'telemetry accepted (200/201)': (r) => r.status === 200 || r.status === 201,
      'zero remote engine cut-off invariant': () =>
        body !== null && body.remoteEngineCutoffAllowed === false,
      'anomaly escalated to L3/L4': () =>
        !(isL3Anomaly || isL4Anomaly) ||
        (body !== null && (body.level === 'L3' || body.level === 'L4')),
    });
  });
}

export function runFalseAlarmAndPrivacyFlow(data) {
  const bookingId = data.bookingId;

  group('Owner Coarse Privacy (<L3) vs Realtime (>=L3) & Renter 1-Tap False-Alarm Suppression', () => {
    // 1. Send normal packet -> owner tracking must enforce 15-30m coarse interval (< L3)
    http.post(
      `${BASE_URL}/iot/telemetry`,
      JSON.stringify({
        deviceId: 'gps4g-privacy-001',
        vehicleId: 'veh-hcm-001',
        bookingId,
        latitude: 10.7769,
        longitude: 106.7009,
        speedKmh: 32,
        accOn: true,
        batteryPercent: 90,
        signalLostMinutes: 0,
        tamperDetected: false,
        outsideBorderGeofence: false,
        overdueHours: 0,
        timestamp: new Date().toISOString(),
      }),
      { headers: buildHeaders() },
    );

    const coarseRes = http.get(`${BASE_URL}/bookings/${bookingId}/gps-tracking`, {
      headers: buildHeaders({ 'x-user-id': 'user-owner-001' }),
    });
    const coarseBody = safeJson(coarseRes);

    // 2. Trigger L3 basement signal-drop + sensor bump, then renter taps "Xe dang do tang ham"
    http.post(
      `${BASE_URL}/iot/telemetry`,
      JSON.stringify({
        deviceId: 'gps4g-privacy-001',
        vehicleId: 'veh-hcm-001',
        bookingId,
        latitude: 10.7769,
        longitude: 106.7009,
        speedKmh: 0,
        accOn: false,
        batteryPercent: 85,
        signalLostMinutes: 25,
        tamperDetected: true,
        outsideBorderGeofence: false,
        overdueHours: 0,
        timestamp: new Date().toISOString(),
      }),
      { headers: buildHeaders() },
    );

    const suppressRes = http.post(
      `${BASE_URL}/bookings/${bookingId}/gps-false-alarm-response`,
      JSON.stringify({
        reasonCode: 'UNDERGROUND_BASEMENT',
        note: 'Xe dang do tang ham B2 Landmark 81',
      }),
      { headers: buildHeaders({ 'x-user-id': 'user-renter-001' }) },
    );
    const suppressBody = safeJson(suppressRes);

    const privacyOk =
      coarseRes.status === 200 &&
      coarseBody !== null &&
      coarseBody.trackingMode === 'COARSE_PRIVACY_INTERVAL' &&
      coarseBody.refreshIntervalMinutes >= 15 &&
      coarseBody.refreshIntervalMinutes <= 30 &&
      coarseBody.remoteEngineCutoffAllowed === false;
    const suppressOk =
      suppressRes.status === 200 &&
      suppressBody !== null &&
      suppressBody.acknowledged === true &&
      suppressBody.downgradedToLevel === 'L1';
    ownerPrivacyRuleRate.add(privacyOk ? 1 : 0);
    falseAlarmSuppressionRate.add(suppressOk ? 1 : 0);

    check(suppressRes, {
      'renter 1-tap basement false-alarm suppression downgrades L3 -> L1 (200)': () => suppressOk,
    });
  });
}
