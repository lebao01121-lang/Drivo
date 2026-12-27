import { StressHttpClient } from '../http-client';
import { AssertionCollector, ScenarioResult, computeLatencyStats, round2 } from '../metrics';

interface QuoteResponse {
  priceQuoteId: string;
}

interface BookingResponse {
  id: string;
}

interface PaymentIntentResponse {
  intentId: string;
  bookingId: string;
  amountVnd: number;
}

interface IpnResponse {
  accepted: boolean;
  duplicate: boolean;
  bookingId: string;
  bookingStatus: string;
  ledgerJournalId: string | null;
}

interface PreauthSessionResponse {
  preauthId: string;
  bookingId: string;
  holdAmountVnd: number;
  status: string;
  maxHoldDays: number;
}

interface PreauthIpnResponse {
  accepted: boolean;
  duplicate: boolean;
  preauthId: string;
  status: string;
  ledgerJournalId: string | null;
}

interface LedgerReconciliationResponse {
  totalDebitsVnd: number;
  totalCreditsVnd: number;
  balanced: boolean;
  varianceVnd: number;
  journals: Array<{
    journalId: string;
    referenceType: string;
    referenceId: string;
    debitTotalVnd: number;
    creditTotalVnd: number;
  }>;
}

export async function runScenario3IpnPreauthRetryStorm(
  client: StressHttpClient,
): Promise<ScenarioResult> {
  const assertions = new AssertionCollector();

  // ============================================================================
  // PART A: 200 concurrent duplicate HMAC-signed TGTT PSP IPN webhook retries
  // ============================================================================
  const startA = new Date(Date.now() + 620 * 3600 * 1000).toISOString();
  const endA = new Date(Date.now() + 668 * 3600 * 1000).toISOString();

  const quoteA = await client.post<QuoteResponse>('/pricing/quotes', {
    vehicleId: 'veh-hcm-001',
    startAt: startA,
    endAt: endA,
  });
  const bookingA = await client.post<BookingResponse>(
    '/bookings',
    {
      vehicleId: 'veh-hcm-001',
      priceQuoteId: quoteA.body.priceQuoteId,
      startAt: startA,
      endAt: endA,
      instantBook: true,
      acceptedInsuranceExclusions: true,
    },
    {
      idempotencyKey: client.newIdempotencyKey(),
      headers: { 'x-user-id': 'user-renter-001' },
    },
  );
  const intentA = await client.post<PaymentIntentResponse>(
    '/payments/intents',
    {
      bookingId: bookingA.body.id,
      paymentStep: 'BOOKING_DEPOSIT_30',
      channel: 'VIETQR',
    },
    { idempotencyKey: client.newIdempotencyKey() },
  );

  const tgttPayload = {
    pspTransactionId: `psp_retry_storm_${bookingA.body.id.slice(0, 8)}`,
    intentId: intentA.body.intentId,
    bookingId: bookingA.body.id,
    amountVnd: intentA.body.amountVnd,
    status: 'SUCCEEDED' as const,
    paidAt: new Date().toISOString(),
  };
  const validTgttSig = client.signPspIpn(tgttPayload);

  // Negative HMAC guard: tampered signature MUST be rejected with 401
  const badHmacRes = await client.post('/webhooks/psp/ipn', tgttPayload, {
    headers: { 'X-Drivo-Signature': 'a'.repeat(64) },
  });
  assertions.check(
    'Invalid HMAC-SHA256 X-Drivo-Signature rejected with 401',
    badHmacRes.status === 401,
    `status=${badHmacRes.status}`,
  );

  const tgttStormCount = 200;
  const startedAt = process.hrtime.bigint();
  const tgttResponses = await Promise.all(
    Array.from({ length: tgttStormCount }, () =>
      client.post<IpnResponse>('/webhooks/psp/ipn', tgttPayload, {
        headers: { 'X-Drivo-Signature': validTgttSig },
      }),
    ),
  );

  let tgttFirstCount = 0;
  let tgttDuplicateCount = 0;
  let tgttErrors = 0;
  const tgttJournalIds = new Set<string>();
  const allLatencies: number[] = [];

  for (const res of tgttResponses) {
    allLatencies.push(res.latencyMs);
    if (res.status === 200 && res.body?.accepted === true) {
      if (res.body.duplicate) {
        tgttDuplicateCount += 1;
      } else {
        tgttFirstCount += 1;
      }
      if (res.body.ledgerJournalId) {
        tgttJournalIds.add(res.body.ledgerJournalId);
      }
    } else {
      tgttErrors += 1;
    }
  }

  assertions.check(
    '200 concurrent duplicate TGTT IPN retries processed with exact 1 fresh + 199 duplicates',
    tgttErrors === 0 && tgttFirstCount === 1 && tgttDuplicateCount === 199 && tgttJournalIds.size === 1,
    `first=${tgttFirstCount}, duplicates=${tgttDuplicateCount}, errors=${tgttErrors}, distinctJournalIds=${tgttJournalIds.size}`,
  );

  // ============================================================================
  // PART B: Hosted 3DS2 Pre-auth PCI SAQ-A guards + 100 duplicate Pre-auth IPN retries
  // ============================================================================
  const startB = new Date(Date.now() + 720 * 3600 * 1000).toISOString();
  const endB = new Date(Date.now() + 768 * 3600 * 1000).toISOString();

  const quoteB = await client.post<QuoteResponse>('/pricing/quotes', {
    vehicleId: 'veh-hcm-002',
    startAt: startB,
    endAt: endB,
  });
  const bookingB = await client.post<BookingResponse>(
    '/bookings',
    {
      vehicleId: 'veh-hcm-002',
      priceQuoteId: quoteB.body.priceQuoteId,
      startAt: startB,
      endAt: endB,
      instantBook: true,
      acceptedInsuranceExclusions: true,
    },
    {
      idempotencyKey: client.newIdempotencyKey(),
      headers: { 'x-user-id': 'user-renter-001' },
    },
  );

  // PCI DSS SAQ-A guard: raw PAN/CVV rejected (400)
  const rawPanRes = await client.post(
    '/guarantees/preauth/sessions',
    {
      bookingId: bookingB.body.id,
      holdAmountVnd: 5000000,
      purpose: 'TRIP_SECURITY_HOLD',
      cardNumber: '4111111111111111',
      cvv: '123',
    },
    {
      idempotencyKey: client.newIdempotencyKey(),
      headers: { 'x-user-id': 'user-renter-001' },
    },
  );
  // BR-11 guard: 30-day traffic fine hold strictly forbidden on Pre-auth (400)
  const fineHoldRes = await client.post(
    '/guarantees/preauth/sessions',
    {
      bookingId: bookingB.body.id,
      holdAmountVnd: 5000000,
      purpose: 'TRAFFIC_FINE_30D',
    },
    {
      idempotencyKey: client.newIdempotencyKey(),
      headers: { 'x-user-id': 'user-renter-001' },
    },
  );
  assertions.check(
    'PCI DSS SAQ-A (raw PAN/CVV) and 30d fine pre-auth strictly rejected (400)',
    rawPanRes.status === 400 && fineHoldRes.status === 400,
    `rawPanStatus=${rawPanRes.status}, fineHold30dStatus=${fineHoldRes.status}`,
  );

  // Create valid Hosted 3DS2 Pre-auth session
  const preauthSession = await client.post<PreauthSessionResponse>(
    '/guarantees/preauth/sessions',
    {
      bookingId: bookingB.body.id,
      holdAmountVnd: 5000000,
      purpose: 'TRIP_SECURITY_HOLD',
    },
    {
      idempotencyKey: client.newIdempotencyKey(),
      headers: { 'x-user-id': 'user-renter-001' },
    },
  );

  const preauthAuthPayload = {
    pspTransactionId: `psp_preauth_auth_${bookingB.body.id.slice(0, 8)}`,
    preauthId: preauthSession.body.preauthId,
    bookingId: bookingB.body.id,
    amountVnd: 5000000,
    event: 'AUTHORIZED' as const,
    cardTokenRef: 'tok_3ds2_visa_4242',
    occurredAt: new Date().toISOString(),
  };
  const validPreauthAuthSig = client.signPreauthIpn(preauthAuthPayload);

  const preauthStormCount = 100;
  const preauthAuthResponses = await Promise.all(
    Array.from({ length: preauthStormCount }, () =>
      client.post<PreauthIpnResponse>('/webhooks/psp/preauth-ipn', preauthAuthPayload, {
        headers: { 'X-Drivo-Signature': validPreauthAuthSig },
      }),
    ),
  );

  // Also test 50 concurrent duplicate CAPTURED Pre-auth IPN retries (posts to Double-Entry Ledger!)
  const preauthCapturePayload = {
    pspTransactionId: `psp_preauth_cap_${bookingB.body.id.slice(0, 8)}`,
    preauthId: preauthSession.body.preauthId,
    bookingId: bookingB.body.id,
    amountVnd: 1500000,
    event: 'CAPTURED' as const,
    cardTokenRef: 'tok_3ds2_visa_4242',
    occurredAt: new Date().toISOString(),
  };
  const validPreauthCapSig = client.signPreauthIpn(preauthCapturePayload);
  const preauthCapStormCount = 50;
  const preauthCapResponses = await Promise.all(
    Array.from({ length: preauthCapStormCount }, () =>
      client.post<PreauthIpnResponse>('/webhooks/psp/preauth-ipn', preauthCapturePayload, {
        headers: { 'X-Drivo-Signature': validPreauthCapSig },
      }),
    ),
  );
  const durationMs = Number(process.hrtime.bigint() - startedAt) / 1_000_000;

  let preauthAuthFirst = 0;
  let preauthAuthDup = 0;
  let preauthErrors = 0;
  for (const res of preauthAuthResponses) {
    allLatencies.push(res.latencyMs);
    if (res.status === 200 && res.body?.accepted === true) {
      if (res.body.duplicate) preauthAuthDup += 1;
      else preauthAuthFirst += 1;
    } else {
      preauthErrors += 1;
    }
  }

  let preauthCapFirst = 0;
  let preauthCapDup = 0;
  const preauthCapJournalIds = new Set<string>();
  for (const res of preauthCapResponses) {
    allLatencies.push(res.latencyMs);
    if (res.status === 200 && res.body?.accepted === true) {
      if (res.body.duplicate) preauthCapDup += 1;
      else preauthCapFirst += 1;
      if (res.body.ledgerJournalId) {
        preauthCapJournalIds.add(res.body.ledgerJournalId);
      }
    } else {
      preauthErrors += 1;
    }
  }

  assertions.check(
    '100 AUTHORIZED + 50 CAPTURED duplicate Pre-auth IPN retries idempotent (1 fresh each)',
    preauthErrors === 0 &&
      preauthAuthFirst === 1 &&
      preauthAuthDup === 99 &&
      preauthCapFirst === 1 &&
      preauthCapDup === 49,
    `authFirst=${preauthAuthFirst}, authDup=${preauthAuthDup}, capFirst=${preauthCapFirst}, capDup=${preauthCapDup}, errors=${preauthErrors}`,
  );

  // ============================================================================
  // PART C: Authoritative Double-Entry Ledger Reconciliation Audit
  // ============================================================================
  const reconRes = await client.get<LedgerReconciliationResponse>('/admin/ledger/reconciliation', {
    headers: { 'x-admin-role': 'FINANCE_ADMIN' },
  });
  const recon = reconRes.body;
  const tgttBookingJournals = (recon?.journals ?? []).filter(
    (j) => j.referenceType === 'PSP_IPN_COLLECTION' && j.referenceId === bookingA.body.id,
  );
  const preauthCapBookingJournals = (recon?.journals ?? []).filter(
    (j) => j.referenceId === bookingB.body.id,
  );

  const tgttDuplicatePostings = Math.max(0, tgttBookingJournals.length - 1);
  const preauthDuplicatePostings = Math.max(0, preauthCapBookingJournals.length - 1);
  const ledgerDuplicatePostings = tgttDuplicatePostings + preauthDuplicatePostings;

  assertions.check(
    'Double-Entry Ledger balanced (SUM(debit) === SUM(credit)) with zero variance',
    reconRes.status === 200 &&
      recon?.balanced === true &&
      recon?.totalDebitsVnd === recon?.totalCreditsVnd &&
      recon?.totalDebitsVnd > 0 &&
      recon?.varianceVnd === 0,
    `totalDebit=${recon?.totalDebitsVnd}, totalCredit=${recon?.totalCreditsVnd}, balanced=${recon?.balanced}, variance=${recon?.varianceVnd}`,
  );
  assertions.check(
    'Zero duplicate Double-Entry Ledger postings across 350 concurrent IPN retries',
    tgttBookingJournals.length === 1 && ledgerDuplicatePostings === 0,
    `tgttBookingJournals=${tgttBookingJournals.length}, preauthBookingJournals=${preauthCapBookingJournals.length}, ledgerDuplicatePostings=${ledgerDuplicatePostings}`,
  );

  const totalIpnSent = tgttStormCount + preauthStormCount + preauthCapStormCount;
  const throughputRps = totalIpnSent / (durationMs / 1000);
  const latencyStats = computeLatencyStats(allLatencies);

  return {
    id: 'SCENARIO_3',
    name: 'TGTT (200x) & Pre-auth (150x) Duplicate HMAC IPN Retry Storm -> Ledger Idempotency',
    passed: assertions.allPassed,
    durationMs,
    throughputRps,
    latency: latencyStats,
    metrics: {
      tgttConcurrentRetries: tgttStormCount,
      preauthAuthRetries: preauthStormCount,
      preauthCaptureRetries: preauthCapStormCount,
      ledgerDuplicatePostings,
      totalDebitVnd: recon?.totalDebitsVnd ?? 0,
      totalCreditVnd: recon?.totalCreditsVnd ?? 0,
      ledgerBalanced: recon?.balanced ?? false,
      throughputRps: round2(throughputRps),
    },
    assertions: assertions.toArray(),
  };
}
