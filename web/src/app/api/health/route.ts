import { NextResponse } from 'next/server';

export const dynamic = 'force-dynamic';
export const runtime = 'nodejs';

interface HealthPayload {
  status: 'ok';
  service: 'drivo-web';
  version: '2.0.0';
  timestamp: string;
}

const HEALTH_HEADERS: Record<string, string> = {
  'Cache-Control': 'no-store, no-cache, must-revalidate, proxy-revalidate',
  Pragma: 'no-cache',
  Expires: '0',
};

export function GET(): NextResponse<HealthPayload> {
  const payload: HealthPayload = {
    status: 'ok',
    service: 'drivo-web',
    version: '2.0.0',
    timestamp: new Date().toISOString(),
  };

  return NextResponse.json(payload, {
    status: 200,
    headers: HEALTH_HEADERS,
  });
}

export function HEAD(): NextResponse {
  return new NextResponse(null, {
    status: 200,
    headers: HEALTH_HEADERS,
  });
}
