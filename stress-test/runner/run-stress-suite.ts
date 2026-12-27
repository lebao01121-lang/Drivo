import { bootstrapBackend } from './backend-bootstrap';
import { StressHttpClient } from './http-client';
import { ScenarioResult, formatScenarioReport, round2 } from './metrics';
import { runScenario1SearchAndQuoteStorm } from './scenarios/01-search-quote-storm';
import { runScenario2HotVehicleAndMultiRtb } from './scenarios/02-hot-vehicle-booking-rtb';
import { runScenario3IpnPreauthRetryStorm } from './scenarios/03-ipn-preauth-retry-storm';
import { runScenario4IotGps1500Telemetry } from './scenarios/04-iot-gps-1500-telemetry';

async function main(): Promise<void> {
  console.log('================================================================================');
  console.log('DRIVO V1.5 — 20x TET PEAK STRESS & VERIFICATION SUITE');
  console.log('================================================================================');

  const backend = await bootstrapBackend();
  const client = new StressHttpClient({
    baseUrl: backend.baseUrl,
    maxSockets: Number(process.env.STRESS_MAX_SOCKETS ?? 128),
    hmacSecret: backend.hmacSecret,
  });

  console.log(
    `Target Backend: ${backend.baseUrl} (${backend.managed ? 'managed loopback NestJS' : 'external TARGET_BASE_URL'})`,
  );

  const suiteStartNs = process.hrtime.bigint();
  const results: ScenarioResult[] = [];

  try {
    console.log('-> Running Scenario 1: PostGIS Search & 2-Layer All-In Quote Storm (SGN + HAN)...');
    results.push(await runScenario1SearchAndQuoteStorm(client));
    console.log('-> Running Scenario 2: 500 Concurrent Hot-Vehicle Rush & Multi-Car RtB Atomic Cancel...');
    results.push(await runScenario2HotVehicleAndMultiRtb(client));
    console.log('-> Running Scenario 3: TGTT (200x) & Pre-auth (150x) Duplicate HMAC IPN Retry Storm...');
    results.push(await runScenario3IpnPreauthRetryStorm(client));
    console.log('-> Running Scenario 4: 1,500 Simulated 4G GPS Devices Telemetry & L3/L4 Latency...');
    results.push(await runScenario4IotGps1500Telemetry(client));
  } finally {
    client.destroy();
    await backend.stop();
  }

  const totalDurationMs = Number(process.hrtime.bigint() - suiteStartNs) / 1_000_000;

  for (const res of results) {
    console.log(formatScenarioReport(res));
  }

  const allPassed = results.every((r) => r.passed);
  const passedCount = results.filter((r) => r.passed).length;

  console.log('================================================================================');
  console.log(
    `SUMMARY: ${passedCount}/${results.length} scenarios PASSED in ${round2(totalDurationMs)} ms -> ${allPassed ? 'GREEN' : 'RED'}`,
  );
  console.log('================================================================================');

  if (!allPassed) {
    process.exit(1);
  }
}

main().catch((err) => {
  console.error('[stress:verify] Fatal error:', err);
  process.exit(1);
});
