import { check, group } from 'k6';
import http from 'k6/http';
import { Counter, Rate, Trend } from 'k6/metrics';
import {
  BASE_URL,
  buildHeaders,
  futureIsoWindow,
  safeJson,
  uuidv4,
} from './lib/drivo-helpers.js';

const hotBookingLatencyMs = new Trend('hot_booking_latency_ms', true);
const hotVehicleCreated201 = new Counter('hot_vehicle_created_201');
const hotVehicleConflict409 = new Counter('hot_vehicle_conflict_409');
const hotVehicleUnexpectedErrors = new Counter('hot_vehicle_unexpected_errors');
const doubleBookingViolations = new Counter('double_booking_violations');
const multiRtbAtomicCancelOk = new Rate('multi_rtb_atomic_cancel_ok');

const HOT_VEHICLE_VUS = Number(__ENV.HOT_VEHICLE_VUS || 500);
const MULTI_RTB_ITERATIONS = Number(__ENV.MULTI_RTB_ITERATIONS || 10);

export const options = {
  scenarios: {
    hot_vehicle_500_rush: {
      executor: 'per-vu-iterations',
      exec: 'runHotVehicleRush',
      vus: HOT_VEHICLE_VUS,
      iterations: 1,
      maxDuration: '60s',
    },
    multi_car_rtb_atomic_cancel: {
      executor: 'shared-iterations',
      exec: 'runMultiCarRtbAtomicCancel',
      vus: 1,
      iterations: MULTI_RTB_ITERATIONS,
      startTime: '5s',
      maxDuration: '60s',
    },
  },
  thresholds: {
    double_booking_violations: ['count==0'],
    hot_vehicle_created_201: ['count==1'],
    hot_vehicle_unexpected_errors: ['count==0'],
    multi_rtb_atomic_cancel_ok: ['rate==1'],
    hot_booking_latency_ms: ['p(95)<1500'],
  },
};

export function setup() {
  const searchRes = http.get(`${BASE_URL}/vehicles/search`, { headers: buildHeaders() });
  const items = (safeJson(searchRes) || {}).items || [];
  const vehicleIds = items.map((v) => v.id);
  const hotVehicleId = __ENV.HOT_VEHICLE_ID || vehicleIds[0] || 'veh-hcm-001';
  const rtbVehicleIds = vehicleIds.slice(0, 3);
  while (rtbVehicleIds.length < 3) {
    rtbVehicleIds.push(`veh-hcm-00${rtbVehicleIds.length + 1}`);
  }

  // Dedicated Tet peak slot for the 500-customer rush
  const hotWindow = futureIsoWindow(240, 48);

  return {
    hotVehicleId,
    hotWindow,
    rtbVehicleIds,
  };
}

export function runHotVehicleRush(data) {
  const hotVehicleId = data.hotVehicleId;
  const { startAt, endAt } = data.hotWindow;

  // Step 1: Each concurrent customer obtains an authoritative All-in quote
  const quoteRes = http.post(
    `${BASE_URL}/pricing/quotes`,
    JSON.stringify({
      vehicleId: hotVehicleId,
      startAt,
      endAt,
      isHolidayPeriod: true,
    }),
    { headers: buildHeaders(), tags: { endpoint: 'hot_quote' } },
  );
  const quoteBody = safeJson(quoteRes);
  if (quoteRes.status !== 201 || !quoteBody || !quoteBody.priceQuoteId) {
    hotVehicleUnexpectedErrors.add(1);
    return;
  }

  // Step 2: All 500 VUs race to book the same hot vehicle & window simultaneously
  const bookingRes = http.post(
    `${BASE_URL}/bookings`,
    JSON.stringify({
      vehicleId: hotVehicleId,
      priceQuoteId: quoteBody.priceQuoteId,
      startAt,
      endAt,
      instantBook: true,
      acceptedInsuranceExclusions: true,
    }),
    {
      headers: buildHeaders({
        'Idempotency-Key': uuidv4(),
        'x-user-id': 'user-renter-001',
      }),
      tags: { endpoint: 'hot_booking_race' },
    },
  );
  hotBookingLatencyMs.add(bookingRes.timings.duration);

  if (bookingRes.status === 201) {
    hotVehicleCreated201.add(1);
  } else if (bookingRes.status === 409) {
    hotVehicleConflict409.add(1);
  } else {
    hotVehicleUnexpectedErrors.add(1);
  }

  check(bookingRes, {
    'hot vehicle race returns 201 (winner) or 409 (lock/overlap guard)': (r) =>
      r.status === 201 || r.status === 409,
  });
}

export function runMultiCarRtbAtomicCancel(data) {
  const offsetHours = 400 + __ITER * 96;
  const { startAt, endAt } = futureIsoWindow(offsetHours, 24);

  group('Multi-Car RtB (<= 3 cars) Atomic Approve & Cancel', () => {
    const createRes = http.post(
      `${BASE_URL}/bookings/multi-rtb`,
      JSON.stringify({
        vehicleIds: data.rtbVehicleIds.slice(0, 3),
        startAt,
        endAt,
        acceptedInsuranceExclusions: true,
      }),
      {
        headers: buildHeaders({
          'Idempotency-Key': uuidv4(),
          'x-user-id': 'user-renter-001',
        }),
        tags: { endpoint: 'multi_rtb_create' },
      },
    );

    const created = safeJson(createRes);
    const groupId = created && (created.groupId || created.id);
    const bookings =
      created && Array.isArray(created.bookings)
        ? created.bookings
        : created && Array.isArray(created.bookingIds)
          ? created.bookingIds.map((id) => ({ id }))
          : [];

    if (createRes.status !== 201 || !groupId || bookings.length < 2) {
      multiRtbAtomicCancelOk.add(0);
      return;
    }

    // Fire simultaneous owner approvals for ALL vehicles in the RtB batch in the same millisecond
    const approveBatch = bookings.map((b) => [
      'POST',
      `${BASE_URL}/bookings/multi-rtb/${groupId}/approve/${b.id || b.bookingId}`,
      null,
      {
        headers: buildHeaders({
          'Idempotency-Key': uuidv4(),
          'x-user-id': b.ownerId || 'user-owner-001',
        }),
        tags: { endpoint: 'multi_rtb_approve_race' },
      },
    ]);

    const approveResponses = http.batch(approveBatch);
    let winners = 0;
    let losersRejected = 0;
    let winnerPayload = null;
    for (let i = 0; i < approveResponses.length; i += 1) {
      if (approveResponses[i].status === 200) {
        winners += 1;
        winnerPayload = safeJson(approveResponses[i]);
      } else if (approveResponses[i].status === 409 || approveResponses[i].status === 400) {
        losersRejected += 1;
      }
    }

    const cancelledList =
      winnerPayload && Array.isArray(winnerPayload.cancelledBookingIds)
        ? winnerPayload.cancelledBookingIds
        : [];
    const expectedLosers = bookings.length - 1;
    const atomicOk =
      winners === 1 &&
      losersRejected === expectedLosers &&
      (cancelledList.length === expectedLosers || cancelledList.length === 0);

    if (winners > 1) {
      doubleBookingViolations.add(winners - 1);
    }
    multiRtbAtomicCancelOk.add(atomicOk ? 1 : 0);

    check(winnerPayload, {
      'multi-car RtB has exactly 1 CONFIRMED winner': () => winners === 1,
      'multi-car RtB atomically cancels all losing requests': () => atomicOk,
    });
  });
}

export function teardown(data) {
  const adminRes = http.get(`${BASE_URL}/admin/bookings`, {
    headers: buildHeaders({ 'x-admin-role': 'OPS_REVIEWER' }),
  });
  const bookings = safeJson(adminRes);
  if (Array.isArray(bookings)) {
    const matching = bookings.filter(
      (b) =>
        b.vehicleId === data.hotVehicleId &&
        b.startAt === data.hotWindow.startAt &&
        b.status !== 'CANCELLED' &&
        b.status !== 'EXPIRED',
    );
    if (matching.length > 1) {
      doubleBookingViolations.add(matching.length - 1);
    }
  }
}
