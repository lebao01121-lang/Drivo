import { check, group } from 'k6';
import http from 'k6/http';
import { Counter, Rate, Trend } from 'k6/metrics';
import {
  BASE_URL,
  buildHeaders,
  futureIsoWindow,
  safeJson,
  signPreauthIpnPayload,
  signPspIpnPayload,
  uuidv4,
} from './lib/drivo-helpers.js';

const tgttIpnLatencyMs = new Trend('tgtt_ipn_latency_ms', true);
const preauthIpnLatencyMs = new Trend('preauth_ipn_latency_ms', true);
const tgttFirstProcessed = new Counter('tgtt_first_processed');
const tgttDuplicateSuppressed = new Counter('tgtt_duplicate_suppressed');
const preauthFirstProcessed = new Counter('preauth_first_processed');
const preauthDuplicateSuppressed = new Counter('preauth_duplicate_suppressed');
const ledgerDuplicatePostings = new Counter('ledger_duplicate_postings');
const ledgerBalancedRate = new Rate('ledger_balanced_rate');
const securityGuardsPassed = new Rate('security_guards_passed');

const TGTT_RETRY_VUS = Number(__ENV.TGTT_RETRY_VUS || 200);
const PREAUTH_RETRY_VUS = Number(__ENV.PREAUTH_RETRY_VUS || 100);

export const options = {
  scenarios: {
    tgtt_ipn_duplicate_storm: {
      executor: 'per-vu-iterations',
      exec: 'runTgttIpnRetryStorm',
      vus: TGTT_RETRY_VUS,
      iterations: 1,
      maxDuration: '60s',
    },
    preauth_ipn_duplicate_storm: {
      executor: 'per-vu-iterations',
      exec: 'runPreauthIpnRetryStorm',
      vus: PREAUTH_RETRY_VUS,
      iterations: 1,
      maxDuration: '60s',
    },
  },
  thresholds: {
    ledger_duplicate_postings: ['count==0'],
    ledger_balanced_rate: ['rate==1'],
    security_guards_passed: ['rate==1'],
    tgtt_first_processed: ['count==1'],
    preauth_first_processed: ['count==1'],
    tgtt_ipn_latency_ms: ['p(95)<500'],
    preauth_ipn_latency_ms: ['p(95)<500'],
  },
};

export function setup() {
  // 1. Prepare Booking A + TGTT Payment Intent for 200x duplicate IPN storm
  const winA = futureIsoWindow(600, 48);
  const quoteA = safeJson(
    http.post(
      `${BASE_URL}/pricing/quotes`,
      JSON.stringify({ vehicleId: 'veh-hcm-001', startAt: winA.startAt, endAt: winA.endAt }),
      { headers: buildHeaders() },
    ),
  );
  const bookingA = safeJson(
    http.post(
      `${BASE_URL}/bookings`,
      JSON.stringify({
        vehicleId: 'veh-hcm-001',
        priceQuoteId: quoteA.priceQuoteId,
        startAt: winA.startAt,
        endAt: winA.endAt,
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
  const intentA = safeJson(
    http.post(
      `${BASE_URL}/payments/intents`,
      JSON.stringify({
        bookingId: bookingA.id,
        paymentStep: 'BOOKING_DEPOSIT_30',
        channel: 'VIETQR',
      }),
      { headers: buildHeaders({ 'Idempotency-Key': uuidv4() }) },
    ),
  );

  const tgttPayload = {
    pspTransactionId: `psp_storm_tgtt_${uuidv4().slice(0, 12)}`,
    intentId: intentA.intentId,
    bookingId: bookingA.id,
    amountVnd: intentA.amountVnd,
    status: 'SUCCEEDED',
    paidAt: new Date().toISOString(),
  };
  const tgttSignature = signPspIpnPayload(tgttPayload);

  // 2. Prepare Booking B + Hosted 3DS2 Pre-auth Session for 100x duplicate Pre-auth IPN storm
  const winB = futureIsoWindow(720, 48);
  const quoteB = safeJson(
    http.post(
      `${BASE_URL}/pricing/quotes`,
      JSON.stringify({ vehicleId: 'veh-hcm-002', startAt: winB.startAt, endAt: winB.endAt }),
      { headers: buildHeaders() },
    ),
  );
  const bookingB = safeJson(
    http.post(
      `${BASE_URL}/bookings`,
      JSON.stringify({
        vehicleId: 'veh-hcm-002',
        priceQuoteId: quoteB.priceQuoteId,
        startAt: winB.startAt,
        endAt: winB.endAt,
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
  const preauthSession = safeJson(
    http.post(
      `${BASE_URL}/guarantees/preauth/sessions`,
      JSON.stringify({
        bookingId: bookingB.id,
        holdAmountVnd: 5000000,
        purpose: 'TRIP_SECURITY_HOLD',
      }),
      {
        headers: buildHeaders({
          'Idempotency-Key': uuidv4(),
          'x-user-id': 'user-renter-001',
        }),
      },
    ),
  );

  const preauthPayload = {
    pspTransactionId: `psp_storm_preauth_${uuidv4().slice(0, 12)}`,
    preauthId: preauthSession.preauthId,
    bookingId: bookingB.id,
    amountVnd: 5000000,
    event: 'AUTHORIZED',
    cardTokenRef: 'tok_3ds2_visa_4242',
    occurredAt: new Date().toISOString(),
  };
  const preauthSignature = signPreauthIpnPayload(preauthPayload);

  const preauthCapturePayload = {
    pspTransactionId: `psp_storm_preauth_cap_${uuidv4().slice(0, 12)}`,
    preauthId: preauthSession.preauthId,
    bookingId: bookingB.id,
    amountVnd: 1500000,
    event: 'CAPTURED',
    cardTokenRef: 'tok_3ds2_visa_4242',
    occurredAt: new Date().toISOString(),
  };
  const preauthCaptureSignature = signPreauthIpnPayload(preauthCapturePayload);

  // 3. Negative security guards: invalid HMAC -> 401; PCI SAQ-A raw card PAN -> 400; 30d fine pre-auth -> 400
  const badHmacRes = http.post(`${BASE_URL}/webhooks/psp/ipn`, JSON.stringify(tgttPayload), {
    headers: buildHeaders({ 'X-Drivo-Signature': '0'.repeat(64) }),
  });
  const badPciRes = http.post(
    `${BASE_URL}/guarantees/preauth/sessions`,
    JSON.stringify({
      bookingId: bookingB.id,
      holdAmountVnd: 5000000,
      purpose: 'TRIP_SECURITY_HOLD',
      cardNumber: '4111111111111111',
      cvv: '123',
    }),
    {
      headers: buildHeaders({
        'Idempotency-Key': uuidv4(),
        'x-user-id': 'user-renter-001',
      }),
    },
  );
  const badFineHoldRes = http.post(
    `${BASE_URL}/guarantees/preauth/sessions`,
    JSON.stringify({
      bookingId: bookingB.id,
      holdAmountVnd: 5000000,
      purpose: 'TRAFFIC_FINE_30D',
    }),
    {
      headers: buildHeaders({
        'Idempotency-Key': uuidv4(),
        'x-user-id': 'user-renter-001',
      }),
    },
  );
  securityGuardsPassed.add(
    badHmacRes.status === 401 && badPciRes.status === 400 && badFineHoldRes.status === 400 ? 1 : 0,
  );

  return {
    bookingAId: bookingA.id,
    bookingBId: bookingB.id,
    tgttPayload,
    tgttSignature,
    preauthPayload,
    preauthSignature,
    preauthCapturePayload,
    preauthCaptureSignature,
  };
}

export function runTgttIpnRetryStorm(data) {
  group('TGTT PSP IPN Duplicate Retry Storm', () => {
    const res = http.post(`${BASE_URL}/webhooks/psp/ipn`, JSON.stringify(data.tgttPayload), {
      headers: buildHeaders({ 'X-Drivo-Signature': data.tgttSignature }),
      tags: { endpoint: 'psp_ipn_retry' },
    });
    tgttIpnLatencyMs.add(res.timings.duration);

    const body = safeJson(res);
    if (res.status === 200 && body && body.accepted === true) {
      if (body.duplicate === false) {
        tgttFirstProcessed.add(1);
      } else {
        tgttDuplicateSuppressed.add(1);
      }
    }

    check(res, {
      'TGTT IPN retry returns 200 accepted': (r) => r.status === 200 && body && body.accepted === true,
    });
  });
}

export function runPreauthIpnRetryStorm(data) {
  group('Pre-auth Hosted 3DS2 IPN Duplicate Retry Storm', () => {
    const res = http.post(
      `${BASE_URL}/webhooks/psp/preauth-ipn`,
      JSON.stringify(data.preauthPayload),
      {
        headers: buildHeaders({ 'X-Drivo-Signature': data.preauthSignature }),
        tags: { endpoint: 'preauth_ipn_retry' },
      },
    );
    preauthIpnLatencyMs.add(res.timings.duration);

    const body = safeJson(res);
    if (res.status === 200 && body && body.accepted === true) {
      if (body.duplicate === false) {
        preauthFirstProcessed.add(1);
      } else {
        preauthDuplicateSuppressed.add(1);
      }
    }

    check(res, {
      'Pre-auth IPN retry returns 200 accepted': (r) =>
        r.status === 200 && body && body.accepted === true,
    });

    // Also fire duplicate CAPTURED Pre-auth IPN retries (idempotent Double-Entry Ledger posting)
    const capRes = http.post(
      `${BASE_URL}/webhooks/psp/preauth-ipn`,
      JSON.stringify(data.preauthCapturePayload),
      {
        headers: buildHeaders({ 'X-Drivo-Signature': data.preauthCaptureSignature }),
        tags: { endpoint: 'preauth_capture_ipn_retry' },
      },
    );
    const capBody = safeJson(capRes);
    check(capRes, {
      'Pre-auth CAPTURED IPN retry returns 200 accepted': (r) =>
        r.status === 200 && capBody && capBody.accepted === true,
    });
  });
}

export function teardown(data) {
  const reconRes = http.get(`${BASE_URL}/admin/ledger/reconciliation`, {
    headers: buildHeaders({ 'x-admin-role': 'FINANCE_ADMIN' }),
  });
  const recon = safeJson(reconRes);
  if (!recon) {
    ledgerBalancedRate.add(0);
    return;
  }

  const isBalanced =
    recon.balanced === true && recon.totalDebitsVnd === recon.totalCreditsVnd;
  ledgerBalancedRate.add(isBalanced ? 1 : 0);

  const journals = Array.isArray(recon.journals) ? recon.journals : [];
  const tgttBookingJournals = journals.filter(
    (j) => j.referenceType === 'PSP_IPN_COLLECTION' && j.referenceId === data.bookingAId,
  );
  const preauthCapJournals = journals.filter(
    (j) => j.referenceType === 'PREAUTH_CAPTURE_IPN' && j.referenceId === data.bookingBId,
  );
  if (tgttBookingJournals.length !== 1) {
    ledgerDuplicatePostings.add(Math.abs(tgttBookingJournals.length - 1));
  }
  if (preauthCapJournals.length !== 1) {
    ledgerDuplicatePostings.add(Math.abs(preauthCapJournals.length - 1));
  }
}
