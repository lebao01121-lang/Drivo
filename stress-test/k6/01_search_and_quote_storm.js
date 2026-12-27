import { check, group, sleep } from 'k6';
import http from 'k6/http';
import { Counter, Rate, Trend } from 'k6/metrics';
import {
  BASE_URL,
  CITY_PRESETS,
  TET_MULTIPLIER,
  buildHeaders,
  futureIsoWindow,
  isIntegerVnd,
  safeJson,
} from './lib/drivo-helpers.js';

const searchLatencyMs = new Trend('search_latency_ms', true);
const quoteLatencyMs = new Trend('quote_latency_ms', true);
const sgnSearchHits = new Counter('sgn_search_hits');
const hanSearchHits = new Counter('han_search_hits');
const p2pBlurCompliance = new Rate('p2p_blur_compliance');
const quoteAllInValid = new Rate('quote_all_in_valid');

const PEAK_SEARCH_VUS = Number(__ENV.PEAK_SEARCH_VUS || 10 * TET_MULTIPLIER); // 200 VUs at 20x Tet peak
const PEAK_QUOTE_VUS = Number(__ENV.PEAK_QUOTE_VUS || 5 * TET_MULTIPLIER); // 100 VUs at 20x Tet peak
const HOLD_DURATION = __ENV.DURATION || '60s';

export const options = {
  scenarios: {
    postgis_map_search_sgn_han: {
      executor: 'ramping-vus',
      exec: 'runSearchStorm',
      startVUs: Math.max(5, Math.floor(PEAK_SEARCH_VUS / 10)),
      stages: [
        { duration: '15s', target: Math.floor(PEAK_SEARCH_VUS / 2) },
        { duration: HOLD_DURATION, target: PEAK_SEARCH_VUS },
        { duration: '15s', target: 0 },
      ],
      gracefulRampDown: '10s',
    },
    all_in_two_layer_quote_storm: {
      executor: 'ramping-vus',
      exec: 'runQuoteStorm',
      startVUs: Math.max(2, Math.floor(PEAK_QUOTE_VUS / 10)),
      stages: [
        { duration: '15s', target: Math.floor(PEAK_QUOTE_VUS / 2) },
        { duration: HOLD_DURATION, target: PEAK_QUOTE_VUS },
        { duration: '15s', target: 0 },
      ],
      gracefulRampDown: '10s',
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    search_latency_ms: ['p(95)<250', 'p(99)<500'],
    quote_latency_ms: ['p(95)<300', 'p(99)<600'],
    p2p_blur_compliance: ['rate==1'],
    quote_all_in_valid: ['rate==1'],
  },
};

export function setup() {
  // Ensure Hanoi Gate 1 expansion flag is active for SGN + HAN dual-city Tet load test
  const flagsRes = http.get(`${BASE_URL}/feature-flags`, { headers: buildHeaders() });
  const flagsBody = safeJson(flagsRes);
  if (flagsBody && flagsBody.flags && flagsBody.flags.flag_gate1_hanoi_expansion === false) {
    http.put(
      `${BASE_URL}/admin/feature-flags`,
      JSON.stringify({
        ...flagsBody,
        flags: {
          ...flagsBody.flags,
          flag_gate1_hanoi_expansion: true,
        },
      }),
      { headers: buildHeaders({ 'x-admin-role': 'SUPER_ADMIN' }) },
    );
  }

  const sgnRes = http.get(`${BASE_URL}/vehicles/search?cityCode=SGN&lat=10.7769&lng=106.7009&radiusMeters=20000`, {
    headers: buildHeaders(),
  });
  const hanRes = http.get(`${BASE_URL}/vehicles/search?cityCode=HAN&lat=21.0285&lng=105.8542&radiusMeters=20000`, {
    headers: buildHeaders(),
  });

  const sgnItems = (safeJson(sgnRes) || {}).items || [];
  const hanItems = (safeJson(hanRes) || {}).items || [];
  const vehicleIds = [...sgnItems, ...hanItems].map((v) => v.id);

  return {
    vehicleIds: vehicleIds.length > 0 ? vehicleIds : ['veh-hcm-001', 'veh-hcm-002'],
    sgnCount: sgnItems.length,
    hanCount: hanItems.length,
  };
}

export function runSearchStorm() {
  const cityKey = __ITER % 2 === 0 ? 'SGN' : 'HAN';
  const city = CITY_PRESETS[cityKey];
  const hotspot = city.hotspots[(__VU + __ITER) % city.hotspots.length];
  const zoom = __ITER % 3 === 0 ? 10 : 14;
  const evFilter = __ITER % 5 === 0 ? '&fuelType=EV&minRangeKm=250&minBatteryKwh=40' : '';

  group(`PostGIS Map Search (${city.cityCode})`, () => {
    const url =
      `${BASE_URL}/vehicles/search?cityCode=${city.cityCode}` +
      `&lat=${hotspot.lat}&lng=${hotspot.lng}&radiusMeters=10000&zoom=${zoom}${evFilter}`;

    const res = http.get(url, {
      headers: buildHeaders(),
      tags: { endpoint: 'vehicles_search', city: city.cityCode },
    });
    searchLatencyMs.add(res.timings.duration);

    const body = safeJson(res);
    const items = (body && Array.isArray(body.items) ? body.items : []);
    if (cityKey === 'SGN') {
      sgnSearchHits.add(1);
    } else {
      hanSearchHits.add(1);
    }

    let blurCompliant = true;
    for (let i = 0; i < items.length; i += 1) {
      const item = items[i];
      if (item.isP2pBlurred === true && !(item.locationBlurRadiusMeters > 0)) {
        blurCompliant = false;
      }
    }
    p2pBlurCompliance.add(blurCompliant ? 1 : 0);

    check(res, {
      'search status 200': (r) => r.status === 200,
      'search has items array and appliedRadiusMeters': () =>
        body !== null && Array.isArray(body.items) && typeof body.appliedRadiusMeters === 'number',
      'low zoom includes clusters array': () => body !== null && Array.isArray(body.clusters),
    });
  });

  sleep(0.05);
}

export function runQuoteStorm(data) {
  const vehicleIds = (data && data.vehicleIds) || ['veh-hcm-001'];
  const vehicleId = vehicleIds[(__VU + __ITER) % vehicleIds.length];
  const { startAt, endAt } = futureIsoWindow(72 + ((__VU + __ITER) % 120), 48);

  group('All-in 2-Layer Quote Storm', () => {
    const res = http.post(
      `${BASE_URL}/pricing/quotes`,
      JSON.stringify({
        vehicleId,
        startAt,
        endAt,
        deliveryFeeVnd: __ITER % 3 === 0 ? 150000 : 0,
        isHolidayPeriod: true,
      }),
      {
        headers: buildHeaders(),
        tags: { endpoint: 'pricing_quotes' },
      },
    );
    quoteLatencyMs.add(res.timings.duration);

    const body = safeJson(res);
    const allInOk =
      res.status === 201 &&
      body !== null &&
      typeof body.priceQuoteId === 'string' &&
      isIntegerVnd(body.dailyAllInVnd) &&
      isIntegerVnd(body.totalCustomerVnd) &&
      isIntegerVnd(body.securityDepositVnd) &&
      isIntegerVnd(body.bookingDeposit30Vnd) &&
      Array.isArray(body.insuranceExclusions) &&
      body.insuranceExclusions.length > 0;

    quoteAllInValid.add(allInOk ? 1 : 0);

    check(res, {
      'quote status 201': (r) => r.status === 201,
      'quote 2-layer All-in integer VND valid': () => allInOk,
      'quote contains zero prohibited custodial terminology': () =>
        !String(res.body || '').toLowerCase().includes('wallet'),
    });
  });

  sleep(0.05);
}
