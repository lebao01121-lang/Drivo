import { StressHttpClient, runWithConcurrency } from '../http-client';
import { AssertionCollector, ScenarioResult, computeLatencyStats, round2 } from '../metrics';

interface BookingResponse {
  id: string;
  vehicleId: string;
  ownerId: string;
  status: string;
  startAt: string;
  endAt: string;
}

interface QuoteResponse {
  priceQuoteId: string;
}

interface PaymentIntentResponse {
  intentId: string;
  bookingId: string;
  amountVnd: number;
}

interface MultiRtbCreateResponse {
  groupId?: string;
  id?: string;
  bookings?: Array<{ id?: string; bookingId?: string; vehicleId?: string; ownerId?: string; status?: string }>;
  bookingIds?: string[];
}

interface MultiRtbApproveResponse {
  groupId?: string;
  winnerBookingId?: string;
  winningBookingId?: string;
  cancelledBookingIds?: string[];
  status?: string;
}

interface VehicleSearchResponse {
  items: Array<{ id: string }>;
}

async function registerDistinctRenters(
  client: StressHttpClient,
  count: number,
): Promise<string[]> {
  const indices = Array.from({ length: count }, (_, i) => i);
  const userIds = await runWithConcurrency(indices, 50, async (idx) => {
    const phone = `+8497${String(1000000 + idx).slice(-7)}`;
    const reqRes = await client.post<{ challengeId: string }>('/auth/otp/request', {
      phoneNumber: phone,
      channel: 'SMS',
    });
    if (reqRes.status !== 201 || !reqRes.body?.challengeId) {
      return 'user-renter-001';
    }
    const verRes = await client.post<{ user?: { id?: string } }>('/auth/otp/verify', {
      challengeId: reqRes.body.challengeId,
      otpCode: '123456',
    });
    return verRes.body?.user?.id ?? 'user-renter-001';
  });
  return userIds;
}

export async function runScenario2HotVehicleAndMultiRtb(
  client: StressHttpClient,
): Promise<ScenarioResult> {
  const assertions = new AssertionCollector();

  const searchRes = await client.get<VehicleSearchResponse>('/vehicles/search');
  const availableVehicleIds = (searchRes.body?.items ?? []).map((v) => v.id);
  const hotVehicleId = availableVehicleIds[0] ?? 'veh-hcm-001';

  // ============================================================================
  // PART A: Exact 500 concurrent customers attempting to book 1 hot vehicle
  // ============================================================================
  const concurrentCustomers = 500;
  const hotStartAt = new Date(Date.now() + 240 * 3600 * 1000).toISOString();
  const hotEndAt = new Date(Date.now() + 288 * 3600 * 1000).toISOString();

  // Pre-register 500 distinct customers and pre-issue 500 valid All-in price quotes
  const renterIds = await registerDistinctRenters(client, concurrentCustomers);
  const uniqueRentersCount = new Set(renterIds).size;

  const quoteIds = await runWithConcurrency(renterIds, 64, async () => {
    const qRes = await client.post<QuoteResponse>('/pricing/quotes', {
      vehicleId: hotVehicleId,
      startAt: hotStartAt,
      endAt: hotEndAt,
      isHolidayPeriod: true,
    });
    if (qRes.status !== 201 || !qRes.body?.priceQuoteId) {
      throw new Error(`Quote setup failed for hot vehicle (${qRes.status})`);
    }
    return qRes.body.priceQuoteId;
  });

  // Fire ALL 500 concurrent POST /v1/bookings in the exact same millisecond tick!
  const raceStartNs = process.hrtime.bigint();
  const raceResponses = await Promise.all(
    quoteIds.map((priceQuoteId, idx) =>
      client.post<BookingResponse>(
        '/bookings',
        {
          vehicleId: hotVehicleId,
          priceQuoteId,
          startAt: hotStartAt,
          endAt: hotEndAt,
          instantBook: true,
          acceptedInsuranceExclusions: true,
        },
        {
          idempotencyKey: client.newIdempotencyKey(),
          headers: { 'x-user-id': renterIds[idx] },
        },
      ),
    ),
  );
  const raceDurationMs = Number(process.hrtime.bigint() - raceStartNs) / 1_000_000;

  const createdBookings: BookingResponse[] = [];
  let conflicts409 = 0;
  let unexpectedErrors = 0;
  const raceLatencies: number[] = [];

  for (const res of raceResponses) {
    raceLatencies.push(res.latencyMs);
    if (res.status === 201 && res.body?.id) {
      createdBookings.push(res.body);
    } else if (res.status === 409) {
      conflicts409 += 1;
    } else {
      unexpectedErrors += 1;
    }
  }

  // Confirm the 1 winning booking via HMAC-signed PSP IPN webhook
  let confirmedCount = 0;
  if (createdBookings.length === 1) {
    const winner = createdBookings[0];
    const intentRes = await client.post<PaymentIntentResponse>(
      '/payments/intents',
      {
        bookingId: winner.id,
        paymentStep: 'BOOKING_DEPOSIT_30',
        channel: 'VIETQR',
      },
      { idempotencyKey: client.newIdempotencyKey() },
    );
    if (intentRes.status === 201 && intentRes.body?.intentId) {
      const ipnPayload = {
        pspTransactionId: `psp_hot_winner_${winner.id.slice(0, 8)}`,
        intentId: intentRes.body.intentId,
        bookingId: winner.id,
        amountVnd: intentRes.body.amountVnd,
        status: 'SUCCEEDED' as const,
        paidAt: new Date().toISOString(),
      };
      const ipnRes = await client.post<{ bookingStatus?: string }>(
        '/webhooks/psp/ipn',
        ipnPayload,
        { headers: { 'X-Drivo-Signature': client.signPspIpn(ipnPayload) } },
      );
      if (ipnRes.status === 200 && ipnRes.body?.bookingStatus === 'CONFIRMED') {
        confirmedCount = 1;
      }
    }
  }

  // Cross-check authoritative backend admin bookings table for double bookings
  const adminBookingsRes = await client.get<BookingResponse[]>('/admin/bookings', {
    headers: { 'x-admin-role': 'OPS_REVIEWER' },
  });
  const activeHotSlotBookings = Array.isArray(adminBookingsRes.body)
    ? adminBookingsRes.body.filter(
        (b) =>
          b.vehicleId === hotVehicleId &&
          b.startAt === hotStartAt &&
          b.status !== 'CANCELLED' &&
          b.status !== 'EXPIRED',
      )
    : [];
  const doubleBookings = Math.max(0, activeHotSlotBookings.length - 1);

  assertions.check(
    '500 concurrent customers fired with distinct identities',
    raceResponses.length === 500 && uniqueRentersCount === 500,
    `sent=${raceResponses.length}, distinctRenters=${uniqueRentersCount}`,
  );
  assertions.check(
    'Exact 1 booking created, 499 blocked with 409 Conflict, 0 unexpected errors',
    createdBookings.length === 1 && conflicts409 === 499 && unexpectedErrors === 0,
    `created=${createdBookings.length}, conflicts409=${conflicts409}, unexpectedErrors=${unexpectedErrors}`,
  );
  assertions.check(
    'Confirmed === 1 & Double-Bookings === 0 in authoritative ledger/booking store',
    confirmedCount === 1 && doubleBookings === 0 && activeHotSlotBookings.length === 1,
    `confirmed=${confirmedCount}, activeHotSlotBookings=${activeHotSlotBookings.length}, doubleBookings=${doubleBookings}`,
  );

  // ============================================================================
  // PART B: Multi-Car Request-to-Book (<= 3 cars) Atomic Approve & Cancel
  // ============================================================================
  const rtbVehicleIds = availableVehicleIds.slice(0, 3);
  if (rtbVehicleIds.length < 3) {
    for (const fallback of ['veh-hcm-001', 'veh-hcm-002', 'veh-hcm-003']) {
      if (!rtbVehicleIds.includes(fallback) && rtbVehicleIds.length < 3) {
        rtbVehicleIds.push(fallback);
      }
    }
  }

  const rtbStartAt = new Date(Date.now() + 420 * 3600 * 1000).toISOString();
  const rtbEndAt = new Date(Date.now() + 468 * 3600 * 1000).toISOString();

  const multiRtbRes = await client.post<MultiRtbCreateResponse>(
    '/bookings/multi-rtb',
    {
      vehicleIds: rtbVehicleIds,
      startAt: rtbStartAt,
      endAt: rtbEndAt,
      acceptedInsuranceExclusions: true,
    },
    {
      idempotencyKey: client.newIdempotencyKey(),
      headers: { 'x-user-id': 'user-renter-001' },
    },
  );

  const groupId = multiRtbRes.body?.groupId ?? multiRtbRes.body?.id ?? '';
  const rtbBookings: Array<{ id: string; ownerId: string }> = Array.isArray(
    multiRtbRes.body?.bookings,
  )
    ? multiRtbRes.body.bookings.map((b) => ({
        id: b.id ?? b.bookingId ?? '',
        ownerId: b.ownerId ?? 'user-owner-001',
      }))
    : (multiRtbRes.body?.bookingIds ?? []).map((id) => ({
        id,
        ownerId: 'user-owner-001',
      }));

  // Fire ALL 3 owner approvals simultaneously in the exact same millisecond!
  const rtbApproveResponses =
    multiRtbRes.status === 201 && groupId && rtbBookings.length === 3
      ? await Promise.all(
          rtbBookings.map((b) =>
            client.post<MultiRtbApproveResponse>(
              `/bookings/multi-rtb/${groupId}/approve/${b.id}`,
              {},
              {
                idempotencyKey: client.newIdempotencyKey(),
                headers: { 'x-user-id': b.ownerId },
              },
            ),
          ),
        )
      : [];

  const rtbApproveWinners = rtbApproveResponses.filter((r) => r.status === 200);
  const rtbApproveLosers = rtbApproveResponses.filter(
    (r) => r.status === 409 || r.status === 400,
  );

  // Inspect actual final states of all 3 bookings via GET /bookings/:bookingId
  let multiRtbConfirmed = 0;
  let multiRtbCancelled = 0;
  for (const b of rtbBookings) {
    const bRes = await client.get<BookingResponse>(`/bookings/${b.id}`, {
      headers: { 'x-admin-role': 'OPS_REVIEWER' },
    });
    if (bRes.body?.status === 'CONFIRMED') {
      multiRtbConfirmed += 1;
    } else if (bRes.body?.status === 'CANCELLED') {
      multiRtbCancelled += 1;
    }
  }

  assertions.check(
    'Multi-car RtB batch (3 vehicles) created successfully',
    multiRtbRes.status === 201 && Boolean(groupId) && rtbBookings.length === 3,
    `status=${multiRtbRes.status}, groupId=${groupId}, batchSize=${rtbBookings.length}`,
  );
  assertions.check(
    'Simultaneous Multi-car RtB approvals yield exact 1 CONFIRMED winner & 2 atomic CANCELLED losers',
    rtbApproveWinners.length === 1 &&
      rtbApproveLosers.length === 2 &&
      multiRtbConfirmed === 1 &&
      multiRtbCancelled === 2,
    `approve200=${rtbApproveWinners.length}, approveRejected=${rtbApproveLosers.length}, finalConfirmed=${multiRtbConfirmed}, finalCancelled=${multiRtbCancelled}`,
  );

  const latencyStats = computeLatencyStats(raceLatencies);
  const throughputRps = concurrentCustomers / (raceDurationMs / 1000);

  return {
    id: 'SCENARIO_2',
    name: '500 Concurrent Hot-Vehicle Rush & Multi-Car RtB (<=3) Atomic Cancel',
    passed: assertions.allPassed,
    durationMs: raceDurationMs,
    throughputRps,
    latency: latencyStats,
    metrics: {
      concurrentCustomers,
      distinctRenters: uniqueRentersCount,
      createdBookings: createdBookings.length,
      confirmed: confirmedCount,
      conflicts409,
      doubleBookings,
      multiRtbBatchSize: rtbBookings.length,
      multiRtbConfirmed,
      multiRtbCancelled,
      throughputRps: round2(throughputRps),
    },
    assertions: assertions.toArray(),
  };
}
