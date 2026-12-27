import { Injectable, Optional } from '@nestjs/common';
import { AppCheckGuard } from '../common/guards/app-check.guard';
import { TieredRateLimitGuard } from '../common/guards/tiered-rate-limit.guard';
import { AdminService } from '../modules/admin/admin.service';
import { AuthService } from '../modules/auth/auth.service';
import { KmsFieldEncryptionService } from '../modules/security/kms-field-encryption.service';
import { ContinuousInvariantVerifierService } from './continuous-invariant-verifier.service';
import { PiiRedactorUtil } from './pii-redactor.util';

const LATENCY_BUCKETS_SECONDS = [0.01, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5];

@Injectable()
export class MetricsService {
  private readonly httpRequestsTotal = new Map<string, number>();
  private readonly httpDurationBuckets = new Map<number, number>(
    LATENCY_BUCKETS_SECONDS.map((b) => [b, 0]),
  );
  private httpDurationSum = 0;
  private httpDurationCount = 0;

  constructor(
    private readonly invariantVerifier: ContinuousInvariantVerifierService,
    private readonly kmsEncryption: KmsFieldEncryptionService,
    private readonly authService: AuthService,
    private readonly adminService: AdminService,
    @Optional() private readonly rateLimitGuard?: TieredRateLimitGuard,
    @Optional() private readonly appCheckGuard?: AppCheckGuard,
  ) {}

  observeHttpRequest(
    method: string,
    rawRoute: string,
    statusCode: number,
    durationSeconds: number,
  ): void {
    const safeMethod = this.escapeLabel(method.toUpperCase());
    const safeRoute = this.escapeLabel(this.normalizeRoute(rawRoute));
    const safeStatus = String(statusCode);
    const key = `${safeMethod}|${safeRoute}|${safeStatus}`;
    this.httpRequestsTotal.set(key, (this.httpRequestsTotal.get(key) ?? 0) + 1);

    const clamped = Math.max(0, Number.isFinite(durationSeconds) ? durationSeconds : 0);
    this.httpDurationSum += clamped;
    this.httpDurationCount += 1;
    for (const bound of LATENCY_BUCKETS_SECONDS) {
      if (clamped <= bound) {
        this.httpDurationBuckets.set(bound, (this.httpDurationBuckets.get(bound) ?? 0) + 1);
      }
    }
  }

  renderPrometheusMetrics(): string {
    const lines: string[] = [];

    lines.push('# HELP drivo_process_uptime_seconds Process uptime in seconds.');
    lines.push('# TYPE drivo_process_uptime_seconds gauge');
    lines.push(`drivo_process_uptime_seconds ${process.uptime().toFixed(3)}`);

    lines.push('# HELP drivo_process_resident_memory_bytes Resident set size in bytes.');
    lines.push('# TYPE drivo_process_resident_memory_bytes gauge');
    lines.push(`drivo_process_resident_memory_bytes ${process.memoryUsage().rss}`);

    lines.push('# HELP drivo_http_requests_total Total HTTP requests handled by Drivo backend.');
    lines.push('# TYPE drivo_http_requests_total counter');
    if (this.httpRequestsTotal.size === 0) {
      lines.push('drivo_http_requests_total{method="GET",route="/v1/metrics",status="200"} 0');
    } else {
      for (const [key, count] of this.httpRequestsTotal.entries()) {
        const [method, route, status] = key.split('|');
        lines.push(
          `drivo_http_requests_total{method="${method}",route="${route}",status="${status}"} ${count}`,
        );
      }
    }

    lines.push('# HELP drivo_http_request_duration_seconds HTTP request latency histogram.');
    lines.push('# TYPE drivo_http_request_duration_seconds histogram');
    for (const bound of LATENCY_BUCKETS_SECONDS) {
      lines.push(
        `drivo_http_request_duration_seconds_bucket{le="${bound}"} ${this.httpDurationBuckets.get(bound) ?? 0}`,
      );
    }
    lines.push(`drivo_http_request_duration_seconds_bucket{le="+Inf"} ${this.httpDurationCount}`);
    lines.push(`drivo_http_request_duration_seconds_sum ${this.httpDurationSum.toFixed(6)}`);
    lines.push(`drivo_http_request_duration_seconds_count ${this.httpDurationCount}`);

    // Continuous Invariant Verifier metrics (1 = healthy, 0 = alert/breach)
    const report = this.invariantVerifier.getLatestReport();
    lines.push(
      '# HELP drivo_invariant_status Current health of Drivo financial & security invariants (1=OK, 0=BREACH).',
    );
    lines.push('# TYPE drivo_invariant_status gauge');
    for (const inv of report.invariants) {
      lines.push(
        `drivo_invariant_status{invariant="${this.escapeLabel(inv.code)}"} ${inv.healthy ? 1 : 0}`,
      );
    }

    lines.push('# HELP drivo_invariant_breaches_total Cumulative SRE invariant breach alerts.');
    lines.push('# TYPE drivo_invariant_breaches_total counter');
    const breaches = this.invariantVerifier.getBreachCounts();
    if (Object.keys(breaches).length === 0) {
      lines.push('drivo_invariant_breaches_total{invariant="NONE",severity="OK"} 0');
    } else {
      for (const [key, count] of Object.entries(breaches)) {
        const [invariant, severity] = key.split('|');
        lines.push(
          `drivo_invariant_breaches_total{invariant="${this.escapeLabel(invariant)}",severity="${this.escapeLabel(severity)}"} ${count}`,
        );
      }
    }

    // Security & Law 91/2025 metrics
    lines.push('# HELP drivo_security_idor_denied_total Anti-IDOR forbidden resource access denials.');
    lines.push('# TYPE drivo_security_idor_denied_total counter');
    lines.push(`drivo_security_idor_denied_total ${this.authService.getIdorDeniedCount()}`);

    lines.push('# HELP drivo_security_pii_reveals_total JIT audited PII reveals by reason code.');
    lines.push('# TYPE drivo_security_pii_reveals_total counter');
    const piiCounts = this.adminService.getPiiRevealCountsByReason();
    if (Object.keys(piiCounts).length === 0) {
      lines.push('drivo_security_pii_reveals_total{reason_code="NONE"} 0');
    } else {
      for (const [reasonCode, count] of Object.entries(piiCounts)) {
        lines.push(
          `drivo_security_pii_reveals_total{reason_code="${this.escapeLabel(reasonCode)}"} ${count}`,
        );
      }
    }

    lines.push('# HELP drivo_kms_encrypt_operations_total KMS AES-256-GCM field encryption count.');
    lines.push('# TYPE drivo_kms_encrypt_operations_total counter');
    const kmsCounts = this.kmsEncryption.getEncryptOperationCounts();
    for (const [fieldType, count] of Object.entries(kmsCounts)) {
      lines.push(
        `drivo_kms_encrypt_operations_total{field_type="${this.escapeLabel(fieldType)}"} ${count}`,
      );
    }

    lines.push('# HELP drivo_rate_limit_rejected_total HTTP 429 tiered rate limit rejections.');
    lines.push('# TYPE drivo_rate_limit_rejected_total counter');
    const rateRejects = this.rateLimitGuard?.getRejectionCounts() ?? {};
    if (Object.keys(rateRejects).length === 0) {
      lines.push('drivo_rate_limit_rejected_total{bucket="NONE"} 0');
    } else {
      for (const [bucket, count] of Object.entries(rateRejects)) {
        lines.push(
          `drivo_rate_limit_rejected_total{bucket="${this.escapeLabel(bucket)}"} ${count}`,
        );
      }
    }

    lines.push('# HELP drivo_app_check_rejected_total Firebase App Check 401 rejections by reason.');
    lines.push('# TYPE drivo_app_check_rejected_total counter');
    const appCheckRejects = this.appCheckGuard?.getRejectionCounts() ?? {};
    if (Object.keys(appCheckRejects).length === 0) {
      lines.push('drivo_app_check_rejected_total{reason="NONE"} 0');
    } else {
      for (const [reason, count] of Object.entries(appCheckRejects)) {
        lines.push(
          `drivo_app_check_rejected_total{reason="${this.escapeLabel(reason)}"} ${count}`,
        );
      }
    }

    // Final defense-in-depth PII redaction pass ensuring 0 PII ever leaks in Prometheus exposition
    return `${PiiRedactorUtil.redactString(lines.join('\n'))}\n`;
  }

  private normalizeRoute(rawRoute: string): string {
    const pathOnly = rawRoute.split('?')[0] ?? '/';
    const parameterized = pathOnly
      .replace(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/gi, ':uuid')
      .replace(/\/\d{4,}(?=\/|$)/g, '/:id');
    return PiiRedactorUtil.redactString(parameterized);
  }

  private escapeLabel(raw: string): string {
    return PiiRedactorUtil.redactString(raw)
      .replace(/\\/g, '\\\\')
      .replace(/\n/g, '\\n')
      .replace(/"/g, '\\"');
  }
}
