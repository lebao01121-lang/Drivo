import { INestApplication } from '@nestjs/common';
import { WsAdapter } from '@nestjs/platform-ws';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { HmacVerifierService } from '../src/modules/payments/hmac-verifier.service';

describe('Drivo Backend HTTP Integration & Compliance Suite', () => {
  let app: INestApplication;
  let hmacVerifier: HmacVerifierService;

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleRef.createNestApplication();
    app.setGlobalPrefix('v1');
    app.useWebSocketAdapter(new WsAdapter(app));
    await app.init();
    hmacVerifier = moduleRef.get(HmacVerifierService);
  });

  afterAll(async () => {
    await app.close();
  });

  it('serves /v1/health, /v1/system-configs, and blurred P2P /v1/vehicles/search', async () => {
    const health = await request(app.getHttpServer()).get('/v1/health').expect(200);
    expect(health.body.status).toBe('ok');
    expect(health.body.serverTimestamp).toBeTruthy();

    const configs = await request(app.getHttpServer()).get('/v1/system-configs').expect(200);
    expect(configs.body.configs['tax.self_drive.vat_rate']).toBe(0.05);
    expect(configs.body.configs['tax.self_drive.pit_rate']).toBe(0.05);
    expect(configs.body.configs['ev.soc_tolerance_percent']).toBe(3);

    const search = await request(app.getHttpServer()).get('/v1/vehicles/search').expect(200);
    const p2pCar = search.body.items.find((v: { id: string }) => v.id === 'veh-hcm-001');
    expect(p2pCar).toBeDefined();
    expect(p2pCar.isP2pBlurred).toBe(true);
    expect(p2pCar.locationBlurRadiusMeters).toBe(750);
    // Exact lat/lng (10.7769, 106.7009) must NOT be exposed pre-deposit
    expect(p2pCar.displayLatitude).not.toBe(10.7769);
    expect(p2pCar.displayLongitude).not.toBe(106.7009);
  });

  it('enforces Idempotency-Key on bookings, HMAC-SHA256 on PSP IPN, and non-wallet earnings API', async () => {
    const startAt = new Date(Date.now() + 72 * 3600 * 1000).toISOString();
    const endAt = new Date(Date.now() + 120 * 3600 * 1000).toISOString();

    const quoteRes = await request(app.getHttpServer())
      .post('/v1/pricing/quotes')
      .send({ vehicleId: 'veh-hcm-001', startAt, endAt })
      .expect(201);

    // Missing Idempotency-Key -> 400
    await request(app.getHttpServer())
      .post('/v1/bookings')
      .send({
        vehicleId: 'veh-hcm-001',
        priceQuoteId: quoteRes.body.priceQuoteId,
        startAt,
        endAt,
        acceptedInsuranceExclusions: true,
      })
      .expect(400);

    // With Idempotency-Key -> 201 and identical replay returns same booking id
    const idemKey = '11111111-2222-4333-8444-555555555555';
    const b1 = await request(app.getHttpServer())
      .post('/v1/bookings')
      .set('Idempotency-Key', idemKey)
      .send({
        vehicleId: 'veh-hcm-001',
        priceQuoteId: quoteRes.body.priceQuoteId,
        startAt,
        endAt,
        acceptedInsuranceExclusions: true,
      })
      .expect(201);

    const b2 = await request(app.getHttpServer())
      .post('/v1/bookings')
      .set('Idempotency-Key', idemKey)
      .send({
        vehicleId: 'veh-hcm-001',
        priceQuoteId: quoteRes.body.priceQuoteId,
        startAt,
        endAt,
        acceptedInsuranceExclusions: true,
      })
      .expect(201);

    expect(b2.body.id).toBe(b1.body.id);

    // Create payment intent & test IPN rejection on bad HMAC + acceptance on valid HMAC
    const intentRes = await request(app.getHttpServer())
      .post('/v1/payments/intents')
      .set('Idempotency-Key', '22222222-3333-4444-8555-666666666666')
      .send({
        bookingId: b1.body.id,
        paymentStep: 'BOOKING_DEPOSIT_30',
        channel: 'VIETQR',
      })
      .expect(201);

    const ipnPayload = {
      pspTransactionId: 'psp_http_tx_001',
      intentId: intentRes.body.intentId,
      bookingId: b1.body.id,
      amountVnd: intentRes.body.amountVnd,
      status: 'SUCCEEDED' as const,
      paidAt: new Date().toISOString(),
    };

    await request(app.getHttpServer())
      .post('/v1/webhooks/psp/ipn')
      .set('X-Drivo-Signature', 'f'.repeat(64))
      .send(ipnPayload)
      .expect(401);

    const validSig = hmacVerifier.sign(ipnPayload);
    const ipnOk = await request(app.getHttpServer())
      .post('/v1/webhooks/psp/ipn')
      .set('X-Drivo-Signature', validSig)
      .send(ipnPayload)
      .expect(200);
    expect(ipnOk.body.bookingStatus).toBe('CONFIRMED');

    // Earnings response uses pendingEarningsVnd / reconciliationBalanceVnd (NEVER wallet)
    const earnings = await request(app.getHttpServer()).get('/v1/owner/earnings').expect(200);
    expect(earnings.body.pendingEarningsVnd).toBeGreaterThan(0);
    expect(earnings.body).toHaveProperty('reconciliationBalanceVnd');
    expect(JSON.stringify(earnings.body).toLowerCase()).not.toContain('wallet');

    // Presigned WORM upload
    const presigned = await request(app.getHttpServer())
      .post('/v1/media/presigned-upload')
      .send({
        bookingId: b1.body.id,
        checkpointCode: 'FRONT_LEFT_CORNER',
        contentType: 'image/jpeg',
        sha256Hash: 'a'.repeat(64),
        isMockedGps: false,
      })
      .expect(201);
    expect(presigned.body.bucket).toBe('drivo-evidence-worm');
    expect(presigned.body.wormRetentionEnabled).toBe(true);
    expect(presigned.body.uploadUrl).toContain('drivo-evidence-worm');

    // Bank account change triggers 72h payout lock
    const bankRes = await request(app.getHttpServer())
      .put('/v1/users/me/bank-account')
      .set('Idempotency-Key', '33333333-4444-4555-8666-777777777777')
      .set('x-user-id', 'user-owner-001')
      .send({
        bankCode: 'TCB',
        accountNumber: '1903999888777',
        accountHolderName: 'Tran Quoc Bao',
        biometricReauthProof: 'faceid_proof_ok_001',
      })
      .expect(200);
    expect(bankRes.body.accountHolderMatchedEkyc).toBe(true);
    expect(bankRes.body.payoutLockedUntil).toBeTruthy();
  });
});
