export interface LatencyStats {
  count: number;
  minMs: number;
  avgMs: number;
  p50Ms: number;
  p95Ms: number;
  p99Ms: number;
  maxMs: number;
}

export interface ScenarioResult {
  id: string;
  name: string;
  passed: boolean;
  durationMs: number;
  throughputRps: number;
  latency: LatencyStats;
  metrics: Record<string, number | string | boolean>;
  assertions: Array<{
    name: string;
    passed: boolean;
    detail: string;
  }>;
}

export function round2(value: number): number {
  return Math.round(value * 100) / 100;
}

export function percentile(sortedValues: number[], p: number): number {
  if (sortedValues.length === 0) {
    return 0;
  }
  const idx = Math.min(
    sortedValues.length - 1,
    Math.max(0, Math.ceil((p / 100) * sortedValues.length) - 1),
  );
  return sortedValues[idx];
}

export function computeLatencyStats(samplesMs: number[]): LatencyStats {
  if (samplesMs.length === 0) {
    return {
      count: 0,
      minMs: 0,
      avgMs: 0,
      p50Ms: 0,
      p95Ms: 0,
      p99Ms: 0,
      maxMs: 0,
    };
  }
  const sorted = [...samplesMs].sort((a, b) => a - b);
  let sum = 0;
  for (const val of sorted) {
    sum += val;
  }
  return {
    count: sorted.length,
    minMs: round2(sorted[0]),
    avgMs: round2(sum / sorted.length),
    p50Ms: round2(percentile(sorted, 50)),
    p95Ms: round2(percentile(sorted, 95)),
    p99Ms: round2(percentile(sorted, 99)),
    maxMs: round2(sorted[sorted.length - 1]),
  };
}

export class AssertionCollector {
  private readonly list: Array<{ name: string; passed: boolean; detail: string }> = [];

  check(name: string, condition: boolean, detail: string): void {
    this.list.push({ name, passed: condition, detail });
  }

  get allPassed(): boolean {
    return this.list.every((item) => item.passed);
  }

  toArray(): Array<{ name: string; passed: boolean; detail: string }> {
    return [...this.list];
  }
}

export function formatScenarioReport(result: ScenarioResult): string {
  const statusTag = result.passed ? 'PASS' : 'FAIL';
  const lines: string[] = [
    `================================================================================`,
    `[${statusTag}] ${result.id}: ${result.name}`,
    `  Duration: ${round2(result.durationMs)} ms | Throughput: ${round2(result.throughputRps)} req/s`,
    `  Latency : min=${result.latency.minMs}ms | avg=${result.latency.avgMs}ms | p50=${result.latency.p50Ms}ms | p95=${result.latency.p95Ms}ms | p99=${result.latency.p99Ms}ms | max=${result.latency.maxMs}ms (n=${result.latency.count})`,
    `  Metrics : ${JSON.stringify(result.metrics)}`,
    `  Assertions:`,
  ];
  for (const assertion of result.assertions) {
    lines.push(`    - [${assertion.passed ? 'OK' : 'FAIL'}] ${assertion.name}: ${assertion.detail}`);
  }
  return lines.join('\n');
}
