import { createHmac, randomUUID } from 'node:crypto';
import http from 'node:http';
import https from 'node:https';
import { URL } from 'node:url';

export interface HttpResponse<T = unknown> {
  status: number;
  body: T;
  rawText: string;
  headers: http.IncomingHttpHeaders;
  latencyMs: number;
}

export interface RequestOptions {
  headers?: Record<string, string>;
  body?: unknown;
  idempotencyKey?: string;
  timeoutMs?: number;
}

export class StressHttpClient {
  private readonly baseUrl: string;
  private readonly httpAgent: http.Agent;
  private readonly httpsAgent: https.Agent;
  private readonly defaultHmacSecret: string;

  constructor(options: {
    baseUrl: string;
    maxSockets?: number;
    hmacSecret?: string;
  }) {
    this.baseUrl = options.baseUrl.replace(/\/+$/, '');
    const maxSockets = options.maxSockets ?? 512;
    this.httpAgent = new http.Agent({
      keepAlive: true,
      maxSockets,
      maxFreeSockets: Math.min(256, maxSockets),
      keepAliveMsecs: 15_000,
    });
    this.httpsAgent = new https.Agent({
      keepAlive: true,
      maxSockets,
      maxFreeSockets: Math.min(256, maxSockets),
      keepAliveMsecs: 15_000,
    });
    this.defaultHmacSecret =
      options.hmacSecret ??
      process.env.PSP_WEBHOOK_HMAC_KEY ??
      'local_dev_psp_hmac_placeholder_change_me';
  }

  getBaseUrl(): string {
    return this.baseUrl;
  }

  newIdempotencyKey(): string {
    return randomUUID();
  }

  signCanonical(canonicalString: string, secret?: string): string {
    return createHmac('sha256', secret ?? this.defaultHmacSecret)
      .update(canonicalString)
      .digest('hex');
  }

  signPspIpn(
    payload: {
      pspTransactionId: string;
      intentId: string;
      bookingId: string;
      amountVnd: number;
      status: 'SUCCEEDED' | 'FAILED';
      paidAt: string;
    },
    secret?: string,
  ): string {
    const canonical = [
      payload.pspTransactionId,
      payload.intentId,
      payload.bookingId,
      String(payload.amountVnd),
      payload.status,
      payload.paidAt,
    ].join('|');
    return this.signCanonical(canonical, secret);
  }

  signPreauthIpn(
    payload: {
      pspTransactionId: string;
      preauthId: string;
      bookingId: string;
      amountVnd: number;
      event: 'AUTHORIZED' | 'CAPTURED' | 'VOIDED' | 'FAILED';
      occurredAt: string;
    },
    secret?: string,
  ): string {
    const canonical = [
      payload.pspTransactionId,
      payload.preauthId,
      payload.bookingId,
      String(payload.amountVnd),
      payload.event,
      payload.occurredAt,
    ].join('|');
    return this.signCanonical(canonical, secret);
  }

  async request<T = Record<string, unknown>>(
    method: 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE',
    path: string,
    options: RequestOptions = {},
  ): Promise<HttpResponse<T>> {
    const normalizedPath = path.startsWith('/') ? path : `/${path}`;
    const targetUrl = new URL(`${this.baseUrl}${normalizedPath}`);
    const isHttps = targetUrl.protocol === 'https:';
    const transport = isHttps ? https : http;

    const payloadText =
      options.body !== undefined ? JSON.stringify(options.body) : undefined;

    const headers: Record<string, string> = {
      Accept: 'application/json',
      ...(options.headers ?? {}),
    };
    if (options.idempotencyKey) {
      headers['Idempotency-Key'] = options.idempotencyKey;
    }
    if (payloadText !== undefined) {
      headers['Content-Type'] = 'application/json';
      headers['Content-Length'] = String(Buffer.byteLength(payloadText, 'utf8'));
    }

    const startNs = process.hrtime.bigint();
    return new Promise<HttpResponse<T>>((resolve, reject) => {
      const req = transport.request(
        {
          protocol: targetUrl.protocol,
          hostname: targetUrl.hostname,
          port: targetUrl.port || (isHttps ? 443 : 80),
          path: `${targetUrl.pathname}${targetUrl.search}`,
          method,
          headers,
          agent: isHttps ? this.httpsAgent : this.httpAgent,
          timeout: options.timeoutMs ?? 30_000,
        },
        (res) => {
          const chunks: Buffer[] = [];
          res.on('data', (chunk: Buffer) => chunks.push(chunk));
          res.on('end', () => {
            const latencyMs = Number(process.hrtime.bigint() - startNs) / 1_000_000;
            const rawText = Buffer.concat(chunks).toString('utf8');
            let parsed: unknown = rawText;
            if (rawText.length > 0) {
              try {
                parsed = JSON.parse(rawText);
              } catch {
                parsed = rawText;
              }
            } else {
              parsed = {};
            }
            resolve({
              status: res.statusCode ?? 0,
              body: parsed as T,
              rawText,
              headers: res.headers,
              latencyMs,
            });
          });
        },
      );

      req.on('timeout', () => {
        req.destroy(new Error(`HTTP timeout after ${options.timeoutMs ?? 30_000}ms on ${method} ${path}`));
      });
      req.on('error', (err) => {
        reject(err);
      });

      if (payloadText !== undefined) {
        req.write(payloadText);
      }
      req.end();
    });
  }

  get<T = Record<string, unknown>>(path: string, options?: RequestOptions): Promise<HttpResponse<T>> {
    return this.request<T>('GET', path, options);
  }

  post<T = Record<string, unknown>>(
    path: string,
    body?: unknown,
    options?: Omit<RequestOptions, 'body'>,
  ): Promise<HttpResponse<T>> {
    return this.request<T>('POST', path, { ...(options ?? {}), body });
  }

  put<T = Record<string, unknown>>(
    path: string,
    body?: unknown,
    options?: Omit<RequestOptions, 'body'>,
  ): Promise<HttpResponse<T>> {
    return this.request<T>('PUT', path, { ...(options ?? {}), body });
  }

  destroy(): void {
    this.httpAgent.destroy();
    this.httpsAgent.destroy();
  }
}

export async function runWithConcurrency<T, R>(
  items: readonly T[],
  concurrency: number,
  worker: (item: T, index: number) => Promise<R>,
): Promise<R[]> {
  const results = new Array<R>(items.length);
  let cursor = 0;
  const workerCount = Math.max(1, Math.min(concurrency, items.length));

  const runners = Array.from({ length: workerCount }, async () => {
    while (true) {
      const idx = cursor++;
      if (idx >= items.length) {
        return;
      }
      results[idx] = await worker(items[idx], idx);
    }
  });

  await Promise.all(runners);
  return results;
}
