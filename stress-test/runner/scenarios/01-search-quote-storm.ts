import { StressHttpClient, runWithConcurrency } from '../http-client';
import { AssertionCollector, ScenarioResult, computeLatencyStats, round2 } from '../metrics';

interface VehicleSearchItem {
  id: string;
  isP2pBlurred?: boolean;
  locationBlurRadiusMeters?: number;
  dailyBaseRateVnd?: number;
  dailyAllInVnd?: number;
}

interface VehicleSearchResponse {
  items: VehicleSearchItem[];
  clusters: unknown[];
  total: number;
  appliedRadiusMeters: number;
}

interface PriceQuoteResponse {
  priceQuoteId: string;
  dailyAllInVnd: number;
  totalCustomerVnd: number;
  securityDepositVnd: number;
  bookingDeposit30Vnd: number;
  insuranceExclusions: string[];
}

interface FeatureFlagsResponse {
  flags: Record<string, boolean>;
  spkiPins?: Record<string, string>;
  updatedAt?: string;
}

const CITY_HOTSPOTS = [
  { cityCode: 'SGN', lat: 10.7769, lng: 106.7009, zoom: 14 },
  { cityCode: 'SGN', lat: 10.8185, lng: 106.6588, zoom: 10 },
  { cityCode: 'SGN', lat: 10.7316, lng: 106.7218, zoom: 14 },
  { cityCode: 'HAN', lat: 21.0285, lng: 105.8542, zoom: 14 },
  { cityCode: 'HAN', lat: 21.2212, lng: 105.8072, zoom: 10 },
  { cityCode: 'HAN', lat: 21.0362, lng: 105.7906, zoom: 14 },
] as const;

export async function runScenario1SearchAndQuoteStorm(
  client: StressHttpClient,
): Promise<ScenarioResult> {
  const assertions = new AssertionCollector();

  // Ensure Gate 1 Hanoi expansion is enabled so SGN + HAN dual-city search runs at full coverage
  const flagsRes = await client.get<FeatureFlagsResponse>('/feature-flags');
  if (flagsRes.status === 200 && flagsRes.body?.flags) {
    if (flagsRes.body.flags.flag_gate1_hanoi_expansion !== true) {
      await client.put(
        '/admin/feature-flags',
        {
          ...flagsRes.body,
          flags: {
            ...flagsRes.body.flags,
            flag_gate1_hanoi_expansion: true,
          },
        },
        { headers: { 'x-admin-role': 'SUPER_ADMIN' } },
      );
    }
  }

  // Verify operational cities endpoint
  const citiesRes = await client.get<Array<{ cityCode?: string }>>('/cities');
  const cityCodes = Array.isArray(citiesRes.body)
    ? citiesRes.body.map((c) => c.cityCode).filter((c): c is string => Boolean(c))
    : [];
  assertions.check(
    'Multi-city config lists SGN & HAN',
    citiesRes.status === 200 && cityCodes.includes('SGN') && cityCodes.includes('HAN'),
    `status=${citiesRes.status}, cities=[${cityCodes.join(', ')}]`,
  );

  // Discover real seeded vehicles across SGN & HAN
  const sgnSeed = await client.get<VehicleSearchResponse>(
    '/vehicles/search?cityCode=SGN&lat=10.7769&lng=106.7009&radiusMeters=20000',
  );
  const hanSeed = await client.get<VehicleSearchResponse>(
    '/vehicles/search?cityCode=HAN&lat=21.0285&lng=105.8542&radiusMeters=20000',
  );
  const sgnIds = (sgnSeed.body?.items ?? []).map((v) => v.id);
  const hanIds = (hanSeed.body?.items ?? []).map((v) => v.id);
  const allVehicleIds = [...new Set([...sgnIds, ...hanIds])];
  if (allVehicleIds.length === 0) {
    allVehicleIds.push('veh-hcm-001', 'veh-hcm-002');
  }

  const searchCount = 240;
  const quoteCount = 160;
  const totalRequests = searchCount + quoteCount;
  const searchLatencies: number[] = [];
  const quoteLatencies: number[] = [];
  let searchErrors = 0;
  let quoteErrors = 0;
  let sgnHits = 0;
  let hanHits = 0;
  let p2pBlurViolations = 0;
  let nonIntegerVndViolations = 0;
  let walletTermViolations = 0;

  const tasks = Array.from({ length: totalRequests }, (_, idx) => ({
    kind: idx < searchCount ? ('SEARCH' as const) : ('QUOTE' as const),
    idx,
  }));

  const startedAt = process.hrtime.bigint();
  await runWithConcurrency(tasks, 80, async (task) => {
    if (task.kind === 'SEARCH') {
      const spot = CITY_HOTSPOTS[task.idx % CITY_HOTSPOTS.length];
      const evQuery = task.idx % 6 === 0 ? '&fuelType=EV&minRangeKm=200&minBatteryKwh=40' : '';
      const res = await client.get<VehicleSearchResponse>(
        `/vehicles/search?cityCode=${spot.cityCode}&lat=${spot.lat}&lng=${spot.lng}&radiusMeters=15000&zoom=${spot.zoom}${evQuery}`,
      );
      searchLatencies.push(res.latencyMs);

      if (res.status !== 200 || !Array.isArray(res.body?.items)) {
        searchErrors += 1;
        return;
      }
      if (spot.cityCode === 'SGN') {
        sgnHits += 1;
      } else {
        hanHits += 1;
      }
      for (const item of res.body.items) {
        if (item.isP2pBlurred === true && !(Number(item.locationBlurRadiusMeters) > 0)) {
          p2pBlurViolations += 1;
        }
        if (
          typeof item.dailyAllInVnd !== 'number' ||
          !Number.isInteger(item.dailyAllInVnd)
        ) {
          nonIntegerVndViolations += 1;
        }
      }
      if (res.rawText.toLowerCase().includes('wallet')) {
        walletTermViolations += 1;
      }
    } else {
      const vehicleId = allVehicleIds[task.idx % allVehicleIds.length];
      const offsetHours = 72 + (task.idx % 120);
      const startAt = new Date(Date.now() + offsetHours * 3600 * 1000).toISOString();
      const endAt = new Date(Date.now() + (offsetHours + 48) * 3600 * 1000).toISOString();

      const res = await client.post<PriceQuoteResponse>('/pricing/quotes', {
        vehicleId,
        startAt,
        endAt,
        deliveryFeeVnd: task.idx % 3 === 0 ? 150000 : 0,
        isHolidayPeriod: true,
      });
      quoteLatencies.push(res.latencyMs);

      const q = res.body;
      const validQuote =
        res.status === 201 &&
        typeof q?.priceQuoteId === 'string' &&
        Number.isInteger(q?.dailyAllInVnd) &&
        Number.isInteger(q?.totalCustomerVnd) &&
        Number.isInteger(q?.securityDepositVnd) &&
        Number.isInteger(q?.bookingDeposit30Vnd) &&
        Array.isArray(q?.insuranceExclusions) &&
        q.insuranceExclusions.length > 0;

      if (!validQuote) {
        quoteErrors += 1;
      }
      if (res.rawText.toLowerCase().includes('wallet')) {
        walletTermViolations += 1;
      }
    }
  });
  const durationMs = Number(process.hrtime.bigint() - startedAt) / 1_000_000;

  const allLatencies = [...searchLatencies, ...quoteLatencies];
  const searchStats = computeLatencyStats(searchLatencies);
  const quoteStats = computeLatencyStats(quoteLatencies);
  const overallStats = computeLatencyStats(allLatencies);
  const throughputRps = totalRequests / (durationMs / 1000);

  assertions.check(
    'Zero HTTP errors across 400 concurrent SGN/HAN search & quote requests',
    searchErrors === 0 && quoteErrors === 0,
    `searchErrors=${searchErrors}, quoteErrors=${quoteErrors}`,
  );
  assertions.check(
    'Both SGN (TP.HCM) and HAN (Ha Noi) return active vehicles',
    sgnIds.length > 0 && hanIds.length > 0,
    `sgnVehicles=${sgnIds.length}, hanVehicles=${hanIds.length}`,
  );
  assertions.check(
    '100% P2P location blur compliance pre-deposit',
    p2pBlurViolations === 0,
    `p2pBlurViolations=${p2pBlurViolations}`,
  );
  assertions.check(
    '100% integer VND & zero wallet terminology leakage',
    nonIntegerVndViolations === 0 && walletTermViolations === 0,
    `nonIntegerVndViolations=${nonIntegerVndViolations}, walletTermViolations=${walletTermViolations}`,
  );
  assertions.check(
    'Search & Quote P95 latency within Tet peak budget (< 500ms)',
    searchStats.p95Ms < 500 && quoteStats.p95Ms < 500,
    `searchP95=${searchStats.p95Ms}ms, quoteP95=${quoteStats.p95Ms}ms`,
  );

  return {
    id: 'SCENARIO_1',
    name: '20x Tet PostGIS Search & 2-Layer All-In Quote Storm (SGN + HAN)',
    passed: assertions.allPassed,
    durationMs,
    throughputRps,
    latency: overallStats,
    metrics: {
      totalRequests,
      searchRequests: searchCount,
      quoteRequests: quoteCount,
      sgnSearchHits: sgnHits,
      hanSearchHits: hanHits,
      sgnSeedVehicles: sgnIds.length,
      hanSeedVehicles: hanIds.length,
      searchP95Ms: searchStats.p95Ms,
      searchP99Ms: searchStats.p99Ms,
      quoteP95Ms: quoteStats.p95Ms,
      quoteP99Ms: quoteStats.p99Ms,
      throughputRps: round2(throughputRps),
    },
    assertions: assertions.toArray(),
  };
}
