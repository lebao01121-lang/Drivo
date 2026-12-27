import crypto from 'k6/crypto';

export const BASE_URL = (__ENV.BASE_URL || 'http://localhost:3001/v1').replace(/\/+$/, '');
export const HMAC_SECRET =
  __ENV.PSP_WEBHOOK_HMAC_KEY || 'local_dev_psp_hmac_placeholder_change_me';
export const TET_MULTIPLIER = Number(__ENV.TET_MULTIPLIER || 20);

export const CITY_PRESETS = {
  SGN: {
    cityCode: 'SGN',
    label: 'TP.HCM',
    lat: 10.7769,
    lng: 106.7009,
    hotspots: [
      { name: 'Quan 1', lat: 10.7769, lng: 106.7009 },
      { name: 'San bay Tan Son Nhat', lat: 10.8185, lng: 106.6588 },
      { name: 'Quan 7', lat: 10.7316, lng: 106.7218 },
      { name: 'Thu Duc', lat: 10.7872, lng: 106.7498 },
    ],
  },
  HAN: {
    cityCode: 'HAN',
    label: 'Ha Noi',
    lat: 21.0285,
    lng: 105.8542,
    hotspots: [
      { name: 'Hoan Kiem', lat: 21.0285, lng: 105.8542 },
      { name: 'San bay Noi Bai', lat: 21.2212, lng: 105.8072 },
      { name: 'Cau Giay', lat: 21.0362, lng: 105.7906 },
      { name: 'Long Bien', lat: 21.0455, lng: 105.8937 },
    ],
  },
};

export function uuidv4() {
  const bytes = new Uint8Array(crypto.randomBytes(16));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  const hex = [];
  for (let i = 0; i < bytes.length; i += 1) {
    hex.push(bytes[i].toString(16).padStart(2, '0'));
  }
  return (
    hex.slice(0, 4).join('') +
    '-' +
    hex.slice(4, 6).join('') +
    '-' +
    hex.slice(6, 8).join('') +
    '-' +
    hex.slice(8, 10).join('') +
    '-' +
    hex.slice(10, 16).join('')
  );
}

export function buildHeaders(extra) {
  const headers = {
    Accept: 'application/json',
    'Content-Type': 'application/json',
  };
  if (extra) {
    const keys = Object.keys(extra);
    for (let i = 0; i < keys.length; i += 1) {
      headers[keys[i]] = extra[keys[i]];
    }
  }
  return headers;
}

export function signCanonical(canonicalString, secret) {
  return crypto.hmac('sha256', secret || HMAC_SECRET, canonicalString, 'hex');
}

export function signPspIpnPayload(payload, secret) {
  const canonical = [
    payload.pspTransactionId,
    payload.intentId,
    payload.bookingId,
    String(payload.amountVnd),
    payload.status,
    payload.paidAt,
  ].join('|');
  return signCanonical(canonical, secret);
}

export function signPreauthIpnPayload(payload, secret) {
  const canonical = [
    payload.pspTransactionId,
    payload.preauthId,
    payload.bookingId,
    String(payload.amountVnd),
    payload.event,
    payload.occurredAt,
  ].join('|');
  return signCanonical(canonical, secret);
}

export function futureIsoWindow(startOffsetHours, durationHours) {
  const now = Date.now();
  const startAt = new Date(now + startOffsetHours * 3600 * 1000).toISOString();
  const endAt = new Date(now + (startOffsetHours + durationHours) * 3600 * 1000).toISOString();
  return { startAt, endAt };
}

export function safeJson(res) {
  try {
    return res.json();
  } catch (_) {
    return null;
  }
}

export function isIntegerVnd(value) {
  return typeof value === 'number' && Number.isInteger(value) && value >= 0;
}
