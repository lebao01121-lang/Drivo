#!/usr/bin/env node
/**
 * Drivo Automated Staged Rollout Rollback Guard
 *
 * Evaluates Crashlytics / Mobile Release Telemetry against the production
 * stability SLO (`crash_free_sessions >= 99.5%` with minimum statistical sample).
 *
 * Exit codes:
 *   0 -> CONTINUE (or HOLD_INSUFFICIENT_SAMPLE when canary sample < min_samples)
 *   1 -> Configuration / usage / self-test assertion error
 *   2 -> HALT_ROLLOUT (Crash-Free Sessions breached < threshold; halt command emitted)
 *
 * Usage:
 *   node scripts/release_rollback_guard.mjs --self-test
 *   node scripts/release_rollback_guard.mjs --input telemetry.json
 *   node scripts/release_rollback_guard.mjs --platform android --stage 20 --crash-free-pct 99.2 --sessions 4200
 */

import fs from 'node:fs';
import path from 'node:path';
import process from 'node:process';
import { fileURLToPath } from 'node:url';

export const DEFAULT_CRASH_FREE_THRESHOLD_PCT = 99.5;
export const DEFAULT_MIN_SAMPLE_SESSIONS = 500;
export const VALID_ROLLOUT_STAGES = [5, 20, 50, 100];

/**
 * Extracts a numeric field from multiple candidate property names.
 * @param {Record<string, unknown>} obj
 * @param {string[]} keys
 * @returns {number | undefined}
 */
function pickNumber(obj, keys) {
  for (const key of keys) {
    if (obj[key] !== undefined && obj[key] !== null && obj[key] !== '') {
      const value = Number(obj[key]);
      if (Number.isFinite(value)) {
        return value;
      }
    }
  }
  return undefined;
}

/**
 * Normalizes telemetry JSON into a canonical structure and evaluates rollout health.
 * @param {Record<string, unknown>} telemetry
 * @param {{ thresholdPct?: number; minSampleSessions?: number }} [options]
 */
export function evaluateRolloutHealth(telemetry, options = {}) {
  const thresholdPct = Number(
    options.thresholdPct ??
      telemetry.threshold_pct ??
      DEFAULT_CRASH_FREE_THRESHOLD_PCT,
  );
  const minSampleSessions = Number(
    options.minSampleSessions ??
      telemetry.min_sample_sessions ??
      DEFAULT_MIN_SAMPLE_SESSIONS,
  );

  if (!Number.isFinite(thresholdPct) || thresholdPct <= 0 || thresholdPct > 100) {
    throw new Error(`Invalid crash-free threshold: ${thresholdPct}`);
  }
  if (!Number.isFinite(minSampleSessions) || minSampleSessions < 1) {
    throw new Error(`Invalid minSampleSessions: ${minSampleSessions}`);
  }

  const platform = String(telemetry.platform ?? 'android').toLowerCase();
  if (platform !== 'android' && platform !== 'ios') {
    throw new Error(`Unsupported platform "${platform}". Expected "android" or "ios".`);
  }

  const stagePct = pickNumber(telemetry, ['stage_pct', 'stage', 'rollout_pct']) ?? 5;
  const releaseVersion = String(
    telemetry.release_version ?? telemetry.version ?? '2.0.0',
  );
  const totalSessions = pickNumber(telemetry, [
    'total_sessions',
    'sessions',
    'sample_size',
  ]);
  const crashedSessions = pickNumber(telemetry, [
    'crashed_sessions',
    'fatal_sessions',
  ]);
  let crashFreePct = pickNumber(telemetry, [
    'crash_free_sessions_pct',
    'crash_free_sessions',
    'crashFreeSessionsPct',
  ]);

  if (crashFreePct === undefined && totalSessions !== undefined && crashedSessions !== undefined) {
    if (totalSessions <= 0) {
      crashFreePct = 100;
    } else {
      crashFreePct = Number(
        (((totalSessions - crashedSessions) / totalSessions) * 100).toFixed(4),
      );
    }
  }

  if (crashFreePct === undefined || crashFreePct < 0 || crashFreePct > 100) {
    throw new Error(
      'Telemetry must provide crash_free_sessions (0..100) or total_sessions + crashed_sessions.',
    );
  }

  const effectiveSamples = totalSessions ?? minSampleSessions;
  const evaluatedAt = new Date().toISOString();

  if (effectiveSamples < minSampleSessions) {
    return {
      decision: 'HOLD_INSUFFICIENT_SAMPLE',
      exitCode: 0,
      healthy: true,
      shouldPromote: false,
      shouldHalt: false,
      platform,
      releaseVersion,
      stagePct,
      crashFreeSessionsPct: Number(crashFreePct.toFixed(4)),
      thresholdPct,
      totalSessions: effectiveSamples,
      minSampleSessions,
      reason: `Sample size ${effectiveSamples} is below minimum statistical threshold (${minSampleSessions} sessions). Holding at ${stagePct}% before promotion.`,
      haltCommand: null,
      evaluatedAt,
    };
  }

  if (crashFreePct < thresholdPct) {
    const haltCommand =
      platform === 'ios'
        ? 'bundle exec fastlane ios pause_phased_release'
        : 'bundle exec fastlane android halt_rollout';

    return {
      decision: 'HALT_ROLLOUT',
      exitCode: 2,
      healthy: false,
      shouldPromote: false,
      shouldHalt: true,
      platform,
      releaseVersion,
      stagePct,
      crashFreeSessionsPct: Number(crashFreePct.toFixed(4)),
      thresholdPct,
      totalSessions: effectiveSamples,
      minSampleSessions,
      reason: `Crash-Free Sessions ${crashFreePct.toFixed(2)}% fell below required SLO ${thresholdPct.toFixed(2)}% (${effectiveSamples} sessions at ${stagePct}% rollout). Immediate rollout halt required.`,
      haltCommand,
      evaluatedAt,
    };
  }

  const nextStagePct =
    VALID_ROLLOUT_STAGES.find((stage) => stage > stagePct) ?? 100;

  return {
    decision: 'CONTINUE',
    exitCode: 0,
    healthy: true,
    shouldPromote: true,
    shouldHalt: false,
    platform,
    releaseVersion,
    stagePct,
    nextStagePct,
    crashFreeSessionsPct: Number(crashFreePct.toFixed(4)),
    thresholdPct,
    totalSessions: effectiveSamples,
    minSampleSessions,
    reason: `Crash-Free Sessions ${crashFreePct.toFixed(2)}% meets SLO >= ${thresholdPct.toFixed(2)}% (${effectiveSamples} sessions). Cleared to continue/promote rollout to ${nextStagePct}%.`,
    haltCommand: null,
    evaluatedAt,
  };
}

/**
 * Built-in self-test verifying healthy, boundary, degraded Android/iOS,
 * low-sample hold, and count-derived telemetry scenarios.
 */
export function runSelfTest() {
  const cases = [
    {
      name: 'Healthy Android 5% rollout (99.7% >= 99.5%) -> CONTINUE',
      input: {
        platform: 'android',
        release_version: '2.0.0+200',
        stage_pct: 5,
        crash_free_sessions: 99.7,
        total_sessions: 5000,
      },
      expectedDecision: 'CONTINUE',
      expectedExitCode: 0,
      expectHaltCmdSubstring: null,
    },
    {
      name: 'Boundary exact SLO pass (99.5% == 99.5%) -> CONTINUE',
      input: {
        platform: 'android',
        release_version: '2.0.0+200',
        stage_pct: 20,
        crash_free_sessions: 99.5,
        total_sessions: 1200,
      },
      expectedDecision: 'CONTINUE',
      expectedExitCode: 0,
      expectHaltCmdSubstring: null,
    },
    {
      name: 'Degraded Android 20% rollout (99.2% < 99.5%) -> HALT_ROLLOUT (exit 2)',
      input: {
        platform: 'android',
        release_version: '2.0.0+201',
        stage_pct: 20,
        crash_free_sessions: 99.2,
        total_sessions: 4200,
      },
      expectedDecision: 'HALT_ROLLOUT',
      expectedExitCode: 2,
      expectHaltCmdSubstring: 'fastlane android halt_rollout',
    },
    {
      name: 'Degraded iOS Phased Release (99.1% < 99.5%) -> HALT_ROLLOUT (exit 2)',
      input: {
        platform: 'ios',
        release_version: '2.0.0+201',
        stage_pct: 10,
        crash_free_sessions: 99.1,
        total_sessions: 3000,
      },
      expectedDecision: 'HALT_ROLLOUT',
      expectedExitCode: 2,
      expectHaltCmdSubstring: 'fastlane ios pause_phased_release',
    },
    {
      name: 'Low-sample canary hold (50 < 500 sessions) -> HOLD_INSUFFICIENT_SAMPLE',
      input: {
        platform: 'android',
        release_version: '2.0.0+202',
        stage_pct: 5,
        crash_free_sessions: 98.0,
        total_sessions: 50,
      },
      expectedDecision: 'HOLD_INSUFFICIENT_SAMPLE',
      expectedExitCode: 0,
      expectHaltCmdSubstring: null,
    },
    {
      name: 'Derived counts (60 crashes / 10000 sessions = 99.4%) -> HALT_ROLLOUT (exit 2)',
      input: {
        platform: 'android',
        release_version: '2.0.0+203',
        stage_pct: 50,
        total_sessions: 10000,
        crashed_sessions: 60,
      },
      expectedDecision: 'HALT_ROLLOUT',
      expectedExitCode: 2,
      expectHaltCmdSubstring: 'fastlane android halt_rollout',
    },
  ];

  const results = [];
  let passed = 0;

  for (const testCase of cases) {
    const verdict = evaluateRolloutHealth(testCase.input);
    const errors = [];

    if (verdict.decision !== testCase.expectedDecision) {
      errors.push(
        `expected decision=${testCase.expectedDecision}, got ${verdict.decision}`,
      );
    }
    if (verdict.exitCode !== testCase.expectedExitCode) {
      errors.push(
        `expected exitCode=${testCase.expectedExitCode}, got ${verdict.exitCode}`,
      );
    }
    if (testCase.expectHaltCmdSubstring === null) {
      if (verdict.haltCommand !== null) {
        errors.push(`expected haltCommand=null, got ${verdict.haltCommand}`);
      }
    } else if (
      typeof verdict.haltCommand !== 'string' ||
      !verdict.haltCommand.includes(testCase.expectHaltCmdSubstring)
    ) {
      errors.push(
        `expected haltCommand containing "${testCase.expectHaltCmdSubstring}", got "${verdict.haltCommand}"`,
      );
    }

    const ok = errors.length === 0;
    if (ok) passed += 1;
    results.push({
      name: testCase.name,
      status: ok ? 'PASS' : 'FAIL',
      decision: verdict.decision,
      crashFreeSessionsPct: verdict.crashFreeSessionsPct,
      exitCode: verdict.exitCode,
      haltCommand: verdict.haltCommand,
      errors,
    });
  }

  return {
    passed,
    total: cases.length,
    ok: passed === cases.length,
    results,
  };
}

/**
 * Parses CLI arguments.
 * @param {string[]} argv
 */
function parseArgs(argv) {
  const args = {
    selfTest: false,
    input: process.env.TELEMETRY_FILE || null,
    json: process.env.TELEMETRY_JSON || null,
    platform: null,
    stage: null,
    releaseVersion: null,
    crashFreePct: null,
    sessions: null,
    crashedSessions: null,
    thresholdPct: process.env.CRASH_FREE_MIN_PCT
      ? Number(process.env.CRASH_FREE_MIN_PCT)
      : DEFAULT_CRASH_FREE_THRESHOLD_PCT,
    minSamples: process.env.CRASH_FREE_MIN_SAMPLES
      ? Number(process.env.CRASH_FREE_MIN_SAMPLES)
      : DEFAULT_MIN_SAMPLE_SESSIONS,
  };

  for (let i = 0; i < argv.length; i += 1) {
    const token = argv[i];
    switch (token) {
      case '--self-test':
        args.selfTest = true;
        break;
      case '--input':
        args.input = argv[++i];
        break;
      case '--json':
        args.json = argv[++i];
        break;
      case '--platform':
        args.platform = argv[++i];
        break;
      case '--stage':
        args.stage = Number(argv[++i]);
        break;
      case '--release-version':
        args.releaseVersion = argv[++i];
        break;
      case '--crash-free-pct':
        args.crashFreePct = Number(argv[++i]);
        break;
      case '--sessions':
        args.sessions = Number(argv[++i]);
        break;
      case '--crashed-sessions':
        args.crashedSessions = Number(argv[++i]);
        break;
      case '--threshold':
        args.thresholdPct = Number(argv[++i]);
        break;
      case '--min-samples':
        args.minSamples = Number(argv[++i]);
        break;
      case '--help':
      case '-h':
        args.help = true;
        break;
      default:
        throw new Error(`Unknown CLI argument: ${token}`);
    }
  }
  return args;
}

function printUsage() {
  console.log(`Drivo Release Rollback Guard (Crash-Free SLO >= ${DEFAULT_CRASH_FREE_THRESHOLD_PCT}%)

Usage:
  node scripts/release_rollback_guard.mjs --self-test
  node scripts/release_rollback_guard.mjs --input <telemetry.json>
  node scripts/release_rollback_guard.mjs --json '{"platform":"android","stage_pct":20,"crash_free_sessions":99.7,"total_sessions":4000}'
  node scripts/release_rollback_guard.mjs --platform android --stage 20 --crash-free-pct 99.2 --sessions 4200

Options:
  --self-test                 Run built-in verification suite (healthy 99.7% vs degraded 99.2%)
  --input <file>              Path to Crashlytics/telemetry JSON file
  --json <string>             Inline telemetry JSON payload
  --platform <android|ios>    Target mobile store platform
  --stage <5|20|50|100>       Current staged rollout percentage
  --release-version <ver>     Release version string (e.g. 2.0.0+200)
  --crash-free-pct <num>      Crash-free sessions percentage (0..100)
  --sessions <num>            Total observed sessions in window
  --crashed-sessions <num>    Crashed sessions count (alternative to --crash-free-pct)
  --threshold <num>           Minimum crash-free SLO percentage (default: 99.5)
  --min-samples <num>         Minimum session sample size (default: 500)
`);
}

function main() {
  try {
    const args = parseArgs(process.argv.slice(2));
    if (args.help) {
      printUsage();
      process.exit(0);
    }

    if (args.selfTest) {
      const report = runSelfTest();
      console.log(JSON.stringify({ mode: 'self-test', ...report }, null, 2));
      if (!report.ok) {
        console.error(
          `FAIL: release_rollback_guard self-test failed (${report.passed}/${report.total} passed).`,
        );
        process.exit(1);
      }
      console.log(
        `PASS: release_rollback_guard self-test (${report.passed}/${report.total} scenarios verified).`,
      );
      process.exit(0);
    }

    let telemetry = {};
    if (args.input) {
      const resolved = path.resolve(args.input);
      telemetry = JSON.parse(fs.readFileSync(resolved, 'utf8'));
    } else if (args.json) {
      telemetry = JSON.parse(args.json);
    } else if (
      args.crashFreePct !== null ||
      (args.sessions !== null && args.crashedSessions !== null)
    ) {
      telemetry = {
        platform: args.platform ?? 'android',
        stage_pct: args.stage ?? 5,
        release_version: args.releaseVersion ?? '2.0.0',
        crash_free_sessions: args.crashFreePct ?? undefined,
        total_sessions: args.sessions ?? undefined,
        crashed_sessions: args.crashedSessions ?? undefined,
      };
    } else {
      printUsage();
      process.exit(1);
    }

    const verdict = evaluateRolloutHealth(telemetry, {
      thresholdPct: args.thresholdPct,
      minSampleSessions: args.minSamples,
    });

    console.log(JSON.stringify(verdict, null, 2));

    if (verdict.shouldHalt) {
      console.error(`[ROLLBACK GUARD] ${verdict.reason}`);
      console.error(`[ROLLBACK GUARD] Execute immediately: ${verdict.haltCommand}`);
    }

    process.exit(verdict.exitCode);
  } catch (err) {
    console.error(`[ROLLBACK GUARD ERROR] ${err instanceof Error ? err.message : String(err)}`);
    process.exit(1);
  }
}

const isEntrypoint =
  process.argv[1] &&
  path.resolve(process.argv[1]) === path.resolve(fileURLToPath(import.meta.url));

if (isEntrypoint) {
  main();
}
