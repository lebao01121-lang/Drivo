import { INestApplication } from '@nestjs/common';
import { WsAdapter } from '@nestjs/platform-ws';
import { Test } from '@nestjs/testing';
import { QueryRunner } from 'typeorm';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import {
  AdminRole,
  LicenseClass,
  PiiAccessReasonCode,
  SensitivePiiFieldType,
} from '../src/common/domain.enums';
import { AppCheckGuard, signAppCheckTestToken } from '../src/common/guards/app-check.guard';
import { TieredRateLimitGuard } from '../src/common/guards/tiered-rate-limit.guard';
import { AppDataSource } from '../src/database/data-source';
import { P4SecurityEncryptionAuditAndObservability1765584000006 } from '../src/database/migrations/1765584000006-P4SecurityEncryptionAuditAndObservability';
import { AuthService } from '../src/modules/auth/auth.service';
import { B2bCorporateService } from '../src/modules/b2b-corporate/b2b-corporate.service';
import { VatInvoiceOrchestratorService } from '../src/modules/b2b-corporate/vat-invoice-orchestrator.service';
import { EkycService } from '../src/modules/ekyc/ekyc.service';
import { FeatureFlagsService } from '../src/modules/feature-flags/feature-flags.service';
import { PaymentGuaranteeService } from '../src/modules/guarantee/payment-guarantee.service';
import { KeylessFallbackService } from '../src/modules/keyless-hourly/keyless-fallback.service';
import { LedgerService } from '../src/modules/ledger/ledger.service';
import { TaxEngineService } from '../src/modules/ledger/tax-engine.service';
import {
  CloudKmsAdapterProvider,
  KmsFieldEncryptionService,
  LocalVnDevKmsProvider,
} from '../src/modules/security/kms-field-encryption.service';
import { PiiAccessAuditService } from '../src/modules/security/pii-access-audit.service';
import { DualGpsCorrelationEngine } from '../src/modules/soc-security/dual-gps-correlation.service';
import { SystemConfigService } from '../src/modules/system-config/system-config.service';
import { FineSupportPilotService } from '../src/modules/v15-experience/fine-support-pilot.service';
import { PassportIcaoService } from '../src/modules/v20-global/passport-icao.service';
import { ContinuousInvariantVerifierService } from '../src/observability/continuous-invariant-verifier.service';
import { PiiRedactorUtil } from '../src/observability/pii-redactor.util';

describe('Phase 4 — Law 91/2025 Security Hardening, KMS Encryption & SRE Observability Suite', () => {
  let app: INestApplication;
  let kmsService: KmsFieldEncryptionService;
  let piiAuditService: PiiAccessAuditService;
  let rateLimitGuard: TieredRateLimitGuard;
  let appCheckGuard: AppCheckGuard;
  let systemConfigService: SystemConfigService;
  let authService: AuthService;
  let ekycService: EkycService;
  let passportService: PassportIcaoService;
  let ledgerService: LedgerService;
  let taxEngineService: TaxEngineService;
  let guaranteeService: PaymentGuaranteeService;
  let b2bService: B2bCorporateService;
  let vatOrchestrator: VatInvoiceOrchestratorService;
  let keylessFallbackService: KeylessFallbackService;
  let dualGpsEngine: DualGpsCorrelationEngine;
  let fineSupportService: FineSupportPilotService;
  let featureFlagsService: FeatureFlagsService;
  let invariantVerifier: ContinuousInvariantVerifierService;

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleRef.createNestApplication();
    app.setGlobalPrefix('v1');
    app.useWebSocketAdapter(new WsAdapter(app));
    await app.init();

    kmsService = moduleRef.get(KmsFieldEncryptionService);
    piiAuditService = moduleRef.get(PiiAccessAuditService);
    rateLimitGuard = moduleRef.get(TieredRateLimitGuard);
    appCheckGuard = moduleRef.get(AppCheckGuard);
    systemConfigService = moduleRef.get(SystemConfigService);
    authService = moduleRef.get(AuthService);
    ekycService = moduleRef.get(EkycService);
    passportService = moduleRef.get(PassportIcaoService);
    ledgerService = moduleRef.get(LedgerService);
    taxEngineService = moduleRef.get(TaxEngineService);
    guaranteeService = moduleRef.get(PaymentGuaranteeService);
    b2bService = moduleRef.get(B2bCorporateService);
    vatOrchestrator = moduleRef.get(VatInvoiceOrchestratorService);
    keylessFallbackService = moduleRef.get(KeylessFallbackService);
    dualGpsEngine = moduleRef.get(DualGpsCorrelationEngine);
    fineSupportService = moduleRef.get(FineSupportPilotService);
    featureFlagsService = moduleRef.get(FeatureFlagsService);
    invariantVerifier = moduleRef.get(ContinuousInvariantVerifierService);
  });

  afterAll(async () => {
    delete process.env.APP_CHECK_ENFORCE;
    await app.close();
  });

  afterEach(() => {
    delete process.env.APP_CHECK_ENFORCE;
    systemConfigService.updateConfig('security.app_check_enforced', false);
    rateLimitGuard.resetBuckets();
  });

  it('encrypts all 5 PII fields with KMS AES-256-GCM envelope, supports Cloud KMS adapter & key rotation, and deduplicates via HMAC-SHA256 blind_index', async () => {
    // 1. Direct KMS envelope encryption: unique 96-bit IV, 128-bit authTag, deterministic blind_index, tamper rejection
    const provider = new LocalVnDevKmsProvider({ region: 'vn-hcm-1', activeKeyVersion: 'v1' });
    const localKms = new KmsFieldEncryptionService(provider);
    expect(localKms.healthCheck().healthy).toBe(true);
    expect(localKms.healthCheck().region).toBe('vn-hcm-1');

    const enc1 = localKms.encryptField('079095001122', {
      fieldType: SensitivePiiFieldType.CCCD_NUMBER,
      tenantId: 'drivo-vn',
      recordId: 'rec-1',
    });
    const enc2 = localKms.encryptField('079095001122', {
      fieldType: SensitivePiiFieldType.CCCD_NUMBER,
      tenantId: 'drivo-vn',
      recordId: 'rec-1',
    });

    expect(enc1.algorithm).toBe('AES-256-GCM');
    expect(Buffer.from(enc1.ivBase64, 'base64')).toHaveLength(12); // 96-bit IV
    expect(Buffer.from(enc1.authTagBase64, 'base64')).toHaveLength(16); // 128-bit authTag
    expect(enc1.ivBase64).not.toBe(enc2.ivBase64);
    expect(enc1.ciphertextBase64).not.toBe(enc2.ciphertextBase64);
    expect(enc1.serialized).not.toContain('079095001122');
    // Deterministic HMAC-SHA256 blind_index (64 hex chars) enables exact-match dedup without decrypting
    expect(enc1.blindIndex).toMatch(/^[a-f0-9]{64}$/);
    expect(enc1.blindIndex).toBe(enc2.blindIndex);

    // Key rotation v1 -> v2 preserves decryption of v1 ciphertext and seals new ciphertexts under v2
    provider.rotateKeyVersion('v2');
    const encV2 = localKms.encryptField('079095001122', {
      fieldType: SensitivePiiFieldType.CCCD_NUMBER,
      tenantId: 'drivo-vn',
      recordId: 'rec-1',
    });
    expect(encV2.keyVersion).toBe('v2');
    expect(
      localKms.decryptField(enc1.serialized, {
        fieldType: SensitivePiiFieldType.CCCD_NUMBER,
        tenantId: 'drivo-vn',
        recordId: 'rec-1',
      }),
    ).toBe('079095001122');
    expect(
      localKms.decryptField(encV2.serialized, {
        fieldType: SensitivePiiFieldType.CCCD_NUMBER,
        tenantId: 'drivo-vn',
        recordId: 'rec-1',
      }),
    ).toBe('079095001122');

    // Tampered ciphertext or wrong AAD context MUST fail authentication
    const tampered = `${enc1.serialized.slice(0, -4)}AAAA`;
    expect(() =>
      localKms.decryptField(tampered, {
        fieldType: SensitivePiiFieldType.CCCD_NUMBER,
        tenantId: 'drivo-vn',
        recordId: 'rec-1',
      }),
    ).toThrow(/decrypt|authenticate|tamper/i);
    expect(() =>
      localKms.decryptField(enc1.serialized, {
        fieldType: SensitivePiiFieldType.GPLX_NUMBER,
        tenantId: 'drivo-vn',
        recordId: 'rec-1',
      }),
    ).toThrow();

    // Cloud KMS adapter hook round-trip
    const cloudAdapter = new CloudKmsAdapterProvider({
      wrapKey: (dek) => Buffer.from(dek).reverse(),
      unwrapKey: (wrapped) => Buffer.from(wrapped).reverse(),
      ping: () => true,
    });
    const cloudKms = new KmsFieldEncryptionService(cloudAdapter);
    expect(cloudKms.healthCheck().provider).toBe('CLOUD_KMS_ADAPTER');
    const cloudEnc = cloudKms.encryptField('1903777666555', {
      fieldType: SensitivePiiFieldType.BANK_ACCOUNT_NUMBER,
      recordId: 'owner-cloud-1',
    });
    expect(
      cloudKms.decryptField(cloudEnc.serialized, {
        fieldType: SensitivePiiFieldType.BANK_ACCOUNT_NUMBER,
        recordId: 'owner-cloud-1',
      }),
    ).toBe('1903777666555');

    // 2. End-to-end wiring for ALL 5 sensitive PII fields (CCCD, GPLX, Passport, Tax ID MST, Bank Account)
    // CCCD blind_index dedup + encrypted persistence
    await request(app.getHttpServer())
      .post('/v1/ekyc/verify-session')
      .set('Idempotency-Key', 'p4-cccd-1111-1111-1111-111111111111')
      .set('x-user-id', 'user-driver-002')
      .send({
        vendorSessionToken: 'drivo_sandbox_nfc_p4_001',
        attemptNumber: 1,
        hardwareHasNfc: true,
        cccdNumber: '079092004455',
      })
      .expect(201);

    // Different user attempting same CCCD -> blocked 409 via blind_index without decrypting
    await request(app.getHttpServer())
      .post('/v1/ekyc/verify-session')
      .set('Idempotency-Key', 'p4-cccd-2222-2222-2222-222222222222')
      .set('x-user-id', 'user-staff-001')
      .send({
        vendorSessionToken: 'drivo_sandbox_nfc_p4_002',
        attemptNumber: 1,
        hardwareHasNfc: true,
        cccdNumber: '079092004455',
      })
      .expect(409);

    const driverEkyc = ekycService
      .listVerifications()
      .find((v) => v.userId === 'user-driver-002');
    expect(driverEkyc).toBeDefined();
    expect(driverEkyc!.cccdEncrypted).toMatch(/^kms:v1:/);
    expect(driverEkyc!.cccdEncrypted).not.toContain('079092004455');
    expect(driverEkyc!.cccdBlindIndex).toBe(
      kmsService.computeBlindIndex('079092004455', SensitivePiiFieldType.CCCD_NUMBER),
    );

    // GPLX blind_index dedup + encrypted persistence
    await request(app.getHttpServer())
      .post('/v1/ekyc/driver-licenses')
      .set('x-user-id', 'user-staff-001')
      .send({
        licenseNumber: '790194001122', // belongs to user-renter-001
        licenseClass: LicenseClass.B,
        isAutomaticOnly: false,
        issuedAt: '2022-01-01',
        expiresAt: '2032-01-01',
        holderBirthDate: '1996-03-12',
      })
      .expect(409);

    const renterLic = ekycService.getLicenseByUserId('user-renter-001');
    expect(renterLic!.licenseNumberEncrypted).toMatch(/^kms:v1:/);
    expect(renterLic!.licenseNumberEncrypted).not.toContain('790194001122');

    // Passport blind_index dedup + encrypted persistence
    featureFlagsService.setFlag('flag_v20_passport_icao9303', true);
    await request(app.getHttpServer())
      .post('/v1/ekyc/passport-icao/verify')
      .set('x-user-id', 'user-driver-002')
      .send({
        mrzDocumentNumber: 'P77889900',
        nationalityIso3: 'SGP',
        fullName: 'LE THI HOA',
        dateOfBirth: '1992-08-22',
        expiryDate: '2032-08-22',
        bacPaceVerified: true,
        passiveAuthPassed: true,
        livenessScore: 0.96,
        vendorSessionToken: 'icao_p4_tok_001',
      })
      .expect(201);

    await request(app.getHttpServer())
      .post('/v1/ekyc/passport-icao/verify')
      .set('x-user-id', 'user-staff-001')
      .send({
        mrzDocumentNumber: 'P77889900',
        nationalityIso3: 'SGP',
        fullName: 'PHAM GIA HUY',
        dateOfBirth: '1996-03-12',
        expiryDate: '2032-08-22',
        bacPaceVerified: true,
        passiveAuthPassed: true,
        livenessScore: 0.96,
        vendorSessionToken: 'icao_p4_tok_002',
      })
      .expect(409);

    const passportRec = passportService.getVerificationByUserId('user-driver-002');
    expect(passportRec!.passportNumberEncrypted).toMatch(/^kms:v1:/);
    expect(passportRec!.passportNumberEncrypted).not.toContain('P77889900');

    // Personal Tax ID (MST) + Bank Account encrypted persistence & blind_index dedup
    const owner = authService.getUserById('user-owner-001');
    expect(owner.taxIdEncrypted).toMatch(/^kms:v1:/);
    expect(owner.taxIdEncrypted).not.toContain('079088001234');
    expect(owner.primaryBankAccountEncrypted).toMatch(/^kms:v1:/);
    expect(owner.primaryBankAccountEncrypted).not.toContain('0071001234567');

    // Duplicate MST rejected via blind_index
    await request(app.getHttpServer())
      .post('/v1/ekyc/vneid-seller')
      .set('x-user-id', 'user-driver-002')
      .send({
        vneidSessionToken: 'vneid_tok_p4_001',
        taxId: '079088001234', // already used by user-owner-001
        bankCode: 'ACB',
        bankAccountNumber: '8888999900011',
        bankAccountHolder: 'Le Thi Hoa',
      })
      .expect(409);

    // Duplicate Bank Account rejected via blind_index
    await request(app.getHttpServer())
      .put('/v1/users/me/bank-account')
      .set('Idempotency-Key', 'p4-bank-dup-1111-1111-111111111111')
      .set('x-user-id', 'user-driver-002')
      .send({
        bankCode: 'VCB',
        accountNumber: '0071001234567', // already used by user-owner-001
        accountHolderName: 'Le Thi Hoa',
        biometricReauthProof: 'bio_proof_ok_001',
      })
      .expect(409);

    // 3. Verify TypeORM Phase 4 Migration registration & DDL SQL
    const migrationList = (AppDataSource.options.migrations ?? []) as Array<{ name?: string }>;
    expect(
      migrationList.some((m) => m.name === 'P4SecurityEncryptionAuditAndObservability1765584000006'),
    ).toBe(true);

    const executedSql: string[] = [];
    const mockQueryRunner = {
      query: async (sql: string) => {
        executedSql.push(sql);
      },
    } as unknown as QueryRunner;
    const migration = new P4SecurityEncryptionAuditAndObservability1765584000006();
    await migration.up(mockQueryRunner);
    const joinedUp = executedSql.join('\n');
    expect(joinedUp).toContain('cccd_blind_index');
    expect(joinedUp).toContain('license_number_blind_index');
    expect(joinedUp).toContain('passport_number_blind_index');
    expect(joinedUp).toContain('tax_id_blind_index');
    expect(joinedUp).toContain('primary_bank_account_blind_index');
    expect(joinedUp).toContain('pii_access_audit_logs');
    expect(joinedUp).toContain('BEFORE UPDATE OR DELETE ON pii_access_audit_logs');
    expect(joinedUp).toContain('pii_access_audit_logs_no_delete');
    await migration.down(mockQueryRunner);
  });

  it('enforces mandatory JIT PII reasonCode + ticketId, emergency phone reveal, and append-only tamper rejection', async () => {
    // Create a booking for emergency phone reveal test
    const startAt = new Date(Date.now() + 96 * 3600 * 1000).toISOString();
    const endAt = new Date(Date.now() + 144 * 3600 * 1000).toISOString();
    const quote = await request(app.getHttpServer())
      .post('/v1/pricing/quotes')
      .send({ vehicleId: 'veh-hcm-001', startAt, endAt })
      .expect(201);
    const bookingRes = await request(app.getHttpServer())
      .post('/v1/bookings')
      .set('Idempotency-Key', 'p4-jit-booking-1111-1111-111111111111')
      .set('x-user-id', 'user-renter-001')
      .send({
        vehicleId: 'veh-hcm-001',
        priceQuoteId: quote.body.priceQuoteId,
        startAt,
        endAt,
        acceptedInsuranceExclusions: true,
      })
      .expect(201);
    const bookingId = bookingRes.body.id as string;

    // Missing x-admin-role -> 403
    await request(app.getHttpServer())
      .post('/v1/admin/pii-reveal')
      .send({
        entityType: 'USER',
        entityId: 'user-owner-001',
        fieldName: 'TAX_ID_MST',
        reasonCode: PiiAccessReasonCode.TAX_AUDIT,
        ticketId: 'TAX-2026-001',
        reason: 'Quarterly ND 117/2025 withholding audit',
      })
      .expect(403);

    // Invalid reasonCode -> 400
    await request(app.getHttpServer())
      .post('/v1/admin/pii-reveal')
      .set('x-admin-role', AdminRole.OPS_REVIEWER)
      .send({
        entityType: 'USER',
        entityId: 'user-owner-001',
        fieldName: 'TAX_ID_MST',
        reasonCode: 'CURIOUS_LOOK',
        ticketId: 'TAX-2026-001',
        reason: 'Quarterly ND 117/2025 withholding audit',
      })
      .expect(400);

    // Missing ticketId -> 400
    await request(app.getHttpServer())
      .post('/v1/admin/pii-reveal')
      .set('x-admin-role', AdminRole.OPS_REVIEWER)
      .send({
        entityType: 'USER',
        entityId: 'user-owner-001',
        fieldName: 'TAX_ID_MST',
        reasonCode: PiiAccessReasonCode.TAX_AUDIT,
        ticketId: '',
        reason: 'Quarterly ND 117/2025 withholding audit',
      })
      .expect(400);

    // Valid JIT reveal decrypts KMS-protected fields (CCCD, GPLX, Passport, Tax ID, Bank Account)
    const revealCccd = await request(app.getHttpServer())
      .post('/v1/admin/pii-reveal')
      .set('x-admin-role', AdminRole.OPS_REVIEWER)
      .set('x-operator-id', 'cskh-lead-01')
      .send({
        entityType: 'USER',
        entityId: 'user-driver-002',
        fieldName: 'CCCD_NUMBER',
        reasonCode: PiiAccessReasonCode.EKYC_MANUAL_REVIEW,
        ticketId: 'EKYC-2026-088',
        reason: 'Manual verification of chip CCCD mismatch report',
      })
      .expect(200);
    expect(revealCccd.body.revealedValue).toBe('079092004455');
    expect(revealCccd.body.expiresAt).toBeTruthy();
    expect(revealCccd.body.appendOnly).toBe(true);

    const revealGplx = await request(app.getHttpServer())
      .post('/v1/admin/pii-reveal')
      .set('x-admin-role', AdminRole.OPS_REVIEWER)
      .send({
        entityType: 'USER',
        entityId: 'user-renter-001',
        fieldName: 'GPLX_NUMBER',
        reasonCode: PiiAccessReasonCode.EKYC_MANUAL_REVIEW,
        ticketId: 'EKYC-2026-089',
        reason: 'Manual GPLX verification for BR-01 audit',
      })
      .expect(200);
    expect(revealGplx.body.revealedValue).toBe('790194001122');

    const revealPassport = await request(app.getHttpServer())
      .post('/v1/admin/pii-reveal')
      .set('x-admin-role', AdminRole.OPS_REVIEWER)
      .send({
        entityType: 'USER',
        entityId: 'user-driver-002',
        fieldName: 'PASSPORT_NUMBER',
        reasonCode: PiiAccessReasonCode.POLICE_LEGAL_PACK,
        ticketId: 'POL-2026-011',
        reason: 'Preparing police legal evidence package',
      })
      .expect(200);
    expect(revealPassport.body.revealedValue).toBe('P77889900');

    const revealTax = await request(app.getHttpServer())
      .post('/v1/admin/pii-reveal')
      .set('x-admin-role', AdminRole.FINANCE_OPS)
      .send({
        entityType: 'USER',
        entityId: 'user-owner-001',
        fieldName: 'TAX_ID_MST',
        reasonCode: PiiAccessReasonCode.TAX_AUDIT,
        ticketId: 'TAX-2026-002',
        reason: 'Reconciling ND 117/2025 withholding tax certificate',
      })
      .expect(200);
    expect(revealTax.body.revealedValue).toBe('079088001234');

    const revealBank = await request(app.getHttpServer())
      .post('/v1/admin/pii-reveal')
      .set('x-admin-role', AdminRole.FINANCE_OPS)
      .send({
        entityType: 'USER',
        entityId: 'user-owner-001',
        fieldName: 'BANK_ACCOUNT',
        reasonCode: PiiAccessReasonCode.ANTIFRAUD_REVIEW,
        ticketId: 'FRD-2026-009',
        reason: 'Verifying owner payout bank account ownership',
      })
      .expect(200);
    expect(revealBank.body.revealedValue).toBe('0071001234567');

    // Emergency phone reveal endpoint enforces reasonCode + ticketId
    await request(app.getHttpServer())
      .post(`/v1/admin/bookings/${bookingId}/emergency-phone-reveal`)
      .set('x-admin-role', AdminRole.OPS_REVIEWER)
      .send({
        targetParty: 'RENTER',
        reasonCode: PiiAccessReasonCode.SOS_EMERGENCY_CALL,
        ticketId: '',
        reason: 'Emergency breakdown roadside assistance call',
      })
      .expect(400);

    const sosReveal = await request(app.getHttpServer())
      .post(`/v1/admin/bookings/${bookingId}/emergency-phone-reveal`)
      .set('x-admin-role', AdminRole.OPS_REVIEWER)
      .send({
        targetParty: 'RENTER',
        reasonCode: PiiAccessReasonCode.SOS_EMERGENCY_CALL,
        ticketId: 'SOS-2026-404',
        reason: 'Emergency breakdown roadside assistance call',
      })
      .expect(200);
    expect(sosReveal.body.phoneNumber).toBe('+84901234567');
    expect(sosReveal.body.expiresAt).toBeTruthy();

    // Append-only tamper/delete rejection via HTTP & Service + hash chain verification
    await request(app.getHttpServer())
      .delete(`/v1/admin/pii-reveal/audit-logs/${revealCccd.body.auditId}`)
      .expect(403);

    expect(() => piiAuditService.updateAuditLog(revealCccd.body.auditId, { reason: 'tampered' })).toThrow(
      /append-only/i,
    );
    expect(() => piiAuditService.deleteAuditLog(revealCccd.body.auditId)).toThrow(/append-only/i);
    expect(piiAuditService.verifyHashChain().valid).toBe(true);
  });

  it('enforces short presigned WORM storage TTL (<= 900s), Tiered Rate Limiting (429 + Retry-After), and Firebase App Check (401/200)', async () => {
    // 1. Storage Presigned URL TTL ceiling <= 900s
    const validPresigned = await request(app.getHttpServer())
      .post('/v1/media/presigned-upload')
      .send({
        bookingId: 'bkg-p4-ttl-check',
        checkpointCode: 'FRONT_BUMPER',
        contentType: 'image/jpeg',
        sha256Hash: 'b'.repeat(64),
        isMockedGps: false,
      })
      .expect(201);
    expect(validPresigned.body.presignedExpiresInSeconds).toBeLessThanOrEqual(900);
    expect(validPresigned.body.presignedExpiresInSeconds).toBe(300);
    expect(validPresigned.body.uploadUrl).toContain('X-Amz-Expires=300');

    // Requesting TTL > 900s rejected with 400
    await request(app.getHttpServer())
      .post('/v1/media/presigned-upload')
      .send({
        bookingId: 'bkg-p4-ttl-check',
        checkpointCode: 'FRONT_BUMPER',
        contentType: 'image/jpeg',
        sha256Hash: 'b'.repeat(64),
        isMockedGps: false,
        expiresInSeconds: 1800,
      })
      .expect(400);

    // 2. Tiered Rate Limiting across buckets (429 Too Many Requests + Retry-After)
    const origOtpLimit = systemConfigService.getInteger('rate_limit.otp.max_requests');
    const origChatLimit = systemConfigService.getInteger('rate_limit.chat_send.max_requests');
    const origBleLimit = systemConfigService.getInteger('rate_limit.ble_unlock.max_requests');
    const origIpnLimit = systemConfigService.getInteger('rate_limit.webhook_ipn.max_requests');

    try {
      systemConfigService.updateConfig('rate_limit.otp.max_requests', 2);
      systemConfigService.updateConfig('rate_limit.chat_send.max_requests', 2);
      systemConfigService.updateConfig('rate_limit.ble_unlock.max_requests', 2);
      systemConfigService.updateConfig('rate_limit.webhook_ipn.max_requests', 2);
      rateLimitGuard.resetBuckets();

      // OTP bucket -> 3rd call returns 429 + Retry-After
      await request(app.getHttpServer())
        .post('/v1/auth/otp/request')
        .send({ phoneNumber: '+84911112222' })
        .expect(201);
      await request(app.getHttpServer())
        .post('/v1/auth/otp/request')
        .send({ phoneNumber: '+84911112222' })
        .expect(201);
      const otp429 = await request(app.getHttpServer())
        .post('/v1/auth/otp/request')
        .send({ phoneNumber: '+84911112222' })
        .expect(429);
      expect(Number(otp429.headers['retry-after'])).toBeGreaterThanOrEqual(1);
      expect(otp429.body.code).toBe('RATE_LIMIT_EXCEEDED');
      expect(otp429.body.bucket).toBe('otp');

      // chat_send bucket -> 3rd call returns 429
      await request(app.getHttpServer())
        .post('/v1/bookings/bkg-rl-chat/chat/messages')
        .set('x-user-id', 'user-rate-chat')
        .send({ content: 'Hello 1' })
        .expect(201);
      await request(app.getHttpServer())
        .post('/v1/bookings/bkg-rl-chat/chat/messages')
        .set('x-user-id', 'user-rate-chat')
        .send({ content: 'Hello 2' })
        .expect(201);
      const chat429 = await request(app.getHttpServer())
        .post('/v1/bookings/bkg-rl-chat/chat/messages')
        .set('x-user-id', 'user-rate-chat')
        .send({ content: 'Hello 3' })
        .expect(429);
      expect(chat429.body.bucket).toBe('chat_send');

      // ble_unlock bucket -> 3rd call returns 429
      for (let i = 0; i < 2; i += 1) {
        await request(app.getHttpServer())
          .post('/v1/key-access/tier2/tokens/verify')
          .set('x-user-id', 'user-rate-ble')
          .send({
            tokenSerial: 'DRIVO-T2-TEST',
            payloadCanonical: '{}',
            ed25519SignatureHex: '00',
            devicePublicKeyFingerprint: 'fp-test-1234',
          })
          .expect(200);
      }
      const ble429 = await request(app.getHttpServer())
        .post('/v1/key-access/tier2/tokens/verify')
        .set('x-user-id', 'user-rate-ble')
        .send({
          tokenSerial: 'DRIVO-T2-TEST',
          payloadCanonical: '{}',
          ed25519SignatureHex: '00',
          devicePublicKeyFingerprint: 'fp-test-1234',
        })
        .expect(429);
      expect(ble429.body.bucket).toBe('ble_unlock');

      // webhook_ipn bucket -> 3rd call returns 429
      const badIpn = {
        pspTransactionId: 'tx_rl',
        intentId: 'int_rl',
        bookingId: 'bkg_rl',
        amountVnd: 100000,
        status: 'SUCCEEDED',
        paidAt: new Date().toISOString(),
      };
      await request(app.getHttpServer())
        .post('/v1/webhooks/psp/ipn')
        .set('x-psp-source', 'psp-rl-test')
        .send(badIpn)
        .expect(401);
      await request(app.getHttpServer())
        .post('/v1/webhooks/psp/ipn')
        .set('x-psp-source', 'psp-rl-test')
        .send(badIpn)
        .expect(401);
      const ipn429 = await request(app.getHttpServer())
        .post('/v1/webhooks/psp/ipn')
        .set('x-psp-source', 'psp-rl-test')
        .send(badIpn)
        .expect(429);
      expect(ipn429.body.bucket).toBe('webhook_ipn');
    } finally {
      systemConfigService.updateConfig('rate_limit.otp.max_requests', origOtpLimit);
      systemConfigService.updateConfig('rate_limit.chat_send.max_requests', origChatLimit);
      systemConfigService.updateConfig('rate_limit.ble_unlock.max_requests', origBleLimit);
      systemConfigService.updateConfig('rate_limit.webhook_ipn.max_requests', origIpnLimit);
      rateLimitGuard.resetBuckets();
    }

    // 3. Firebase App Check Guard (Play Integrity / App Attest)
    // Dev bypass works without header, but invalid header is ALWAYS rejected (401)
    await request(app.getHttpServer())
      .get('/v1/vehicles/search')
      .set('X-Firebase-AppCheck', 'not-a-valid-token')
      .expect(401);

    process.env.APP_CHECK_ENFORCE = 'true';
    expect(appCheckGuard.isEnforced()).toBe(true);

    // Enforced mode rejects missing token (401)
    await request(app.getHttpServer()).get('/v1/vehicles/search').expect(401);

    // Enforced mode rejects expired token (401)
    const expiredToken = signAppCheckTestToken({ exp: Math.floor(Date.now() / 1000) - 60 });
    await request(app.getHttpServer())
      .get('/v1/vehicles/search')
      .set('X-Firebase-AppCheck', expiredToken)
      .expect(401);

    // Enforced mode rejects wrong audience (401)
    const wrongAudToken = signAppCheckTestToken({ aud: ['projects/wrong-project'] });
    await request(app.getHttpServer())
      .get('/v1/vehicles/search')
      .set('X-Firebase-AppCheck', wrongAudToken)
      .expect(401);

    // Valid signed Play Integrity token -> 200
    const validPlayIntegrity = signAppCheckTestToken({ attestation_provider: 'PLAY_INTEGRITY' });
    await request(app.getHttpServer())
      .get('/v1/vehicles/search')
      .set('X-Firebase-AppCheck', validPlayIntegrity)
      .expect(200);

    // Valid signed App Attest token -> 200
    const validAppAttest = signAppCheckTestToken({ attestation_provider: 'APP_ATTEST' });
    await request(app.getHttpServer())
      .get('/v1/vehicles/search')
      .set('X-Firebase-AppCheck', validAppAttest)
      .expect(200);

    // Health & metrics probes skip App Check even when enforced
    await request(app.getHttpServer()).get('/v1/health/live').expect(200);
    await request(app.getHttpServer()).get('/v1/metrics').expect(200);
  });

  it('blocks cross-user IDOR attempts across MVP, V1.5, and V2.0 endpoints', async () => {
    const startAt = new Date(Date.now() + 300 * 3600 * 1000).toISOString();
    const endAt = new Date(Date.now() + 348 * 3600 * 1000).toISOString();
    const quote = await request(app.getHttpServer())
      .post('/v1/pricing/quotes')
      .send({ vehicleId: 'veh-hcm-002', startAt, endAt })
      .expect(201);
    const booking = await request(app.getHttpServer())
      .post('/v1/bookings')
      .set('Idempotency-Key', 'p4-idor-booking-1111-1111-111111111111')
      .set('x-user-id', 'user-renter-001')
      .send({
        vehicleId: 'veh-hcm-002',
        priceQuoteId: quote.body.priceQuoteId,
        startAt,
        endAt,
        acceptedInsuranceExclusions: true,
      })
      .expect(201);
    const bookingId = booking.body.id as string;

    // MVP Anti-IDOR: outsider user-staff-001 blocked (403) on booking, chat, media, vehicle maintenance
    await request(app.getHttpServer())
      .get(`/v1/bookings/${bookingId}`)
      .set('x-user-id', 'user-staff-001')
      .expect(403);
    await request(app.getHttpServer())
      .get(`/v1/bookings/${bookingId}/chat/messages`)
      .set('x-user-id', 'user-staff-001')
      .expect(403);
    await request(app.getHttpServer())
      .post('/v1/media/presigned-upload')
      .set('x-user-id', 'user-staff-001')
      .send({
        bookingId,
        checkpointCode: 'REAR_BUMPER',
        contentType: 'image/jpeg',
        sha256Hash: 'c'.repeat(64),
        isMockedGps: false,
      })
      .expect(403);
    await request(app.getHttpServer())
      .get('/v1/owner/vehicles/veh-hcm-001/maintenance')
      .set('x-user-id', 'user-renter-001')
      .expect(403);

    // Legitimate booking participant succeeds
    await request(app.getHttpServer())
      .get(`/v1/bookings/${bookingId}`)
      .set('x-user-id', 'user-renter-001')
      .expect(200);

    // V1.5 Anti-IDOR: outsider blocked on Pre-auth, GPS tracking, Fleet SaaS audit logs
    featureFlagsService.setFlag('flag_v15_preauth_card', true);
    const preauth = await request(app.getHttpServer())
      .post('/v1/guarantees/preauth/sessions')
      .set('Idempotency-Key', 'p4-idor-preauth-1111-1111-111111111111')
      .set('x-user-id', 'user-renter-001')
      .send({
        bookingId,
        holdAmountVnd: 5000000,
        purpose: 'TRIP_SECURITY_HOLD',
      })
      .expect(201);
    await request(app.getHttpServer())
      .get(`/v1/guarantees/preauth/${preauth.body.preauthId}`)
      .set('x-user-id', 'user-staff-001')
      .expect(403);
    await request(app.getHttpServer())
      .get(`/v1/bookings/${bookingId}/gps-tracking`)
      .set('x-user-id', 'user-staff-001')
      .expect(403);
    await request(app.getHttpServer())
      .get('/v1/fleet/org-fleet-001/audit-logs')
      .set('x-user-id', 'user-renter-001')
      .expect(403);

    // V2.0 Anti-IDOR: outsider blocked on Keyless fallback, Dual-GPS health, B2B invoices, Bilingual docs
    await request(app.getHttpServer())
      .post('/v1/key-access/tier2/fallback')
      .set('x-user-id', 'user-staff-001')
      .send({
        bookingId,
        failedTier: 'L1_BLE_4G',
        failureReason: 'BLE_TIMEOUT',
      })
      .expect(403);
    await request(app.getHttpServer())
      .get('/v1/vehicles/veh-hcm-001/dual-gps/health')
      .set('x-user-id', 'user-driver-002')
      .expect(403);
    await request(app.getHttpServer())
      .get('/v1/b2b/accounts/corp-demo-001/invoices')
      .set('x-user-id', 'user-staff-001')
      .expect(403);
    await request(app.getHttpServer())
      .get(`/v1/documents/bilingual/${bookingId}`)
      .set('x-user-id', 'user-staff-001')
      .expect(403);

    // Authorized B2B corporate member succeeds
    await request(app.getHttpServer())
      .get('/v1/b2b/accounts/corp-demo-001/invoices')
      .set('x-user-id', 'user-renter-001')
      .expect(200);
  });

  it('redacts 100% of PII from logs & Prometheus metrics, serves /health/live, /health/ready, /metrics, and fires ALL 6 Continuous Invariant Verifier alerts', async () => {
    // 1. PiiRedactorUtil scrubs CCCD, VN phones, bank accounts, plates, passports, emails
    const rawLog =
      'User CCCD=079094008912 phone=+84901234567 alt=0908.889.999 stk=0071001234567 plate=51K-123.45 passport=P98765432 email=driver@drivo.vn';
    const scrubbed = PiiRedactorUtil.redactString(rawLog);
    expect(scrubbed).not.toContain('079094008912');
    expect(scrubbed).not.toContain('+84901234567');
    expect(scrubbed).not.toContain('0908.889.999');
    expect(scrubbed).not.toContain('0071001234567');
    expect(scrubbed).not.toContain('51K-123.45');
    expect(scrubbed).not.toContain('P98765432');
    expect(scrubbed).not.toContain('driver@drivo.vn');
    expect(PiiRedactorUtil.containsPii(scrubbed)).toBe(false);

    const safeJson = PiiRedactorUtil.formatSafeJsonLog('INFO', 'AUDIT_EVENT', {
      cccdNumber: '079094008912',
      phoneNumber: '+84901234567',
      bankAccount: '1903999888777',
      licensePlate: '30A-999.88',
      mrzDocumentNumber: 'C1234567',
      email: 'ops@drivo.vn',
      nested: { note: 'Contact 0901234567 or plate 51K-888.99' },
    });
    expect(PiiRedactorUtil.containsPii(safeJson)).toBe(false);

    // 2. Health probes & Prometheus /metrics (0 PII)
    const liveRes = await request(app.getHttpServer()).get('/v1/health/live').expect(200);
    expect(liveRes.body.status).toBe('alive');

    const readyRes = await request(app.getHttpServer()).get('/v1/health/ready').expect(200);
    expect(readyRes.body.status).toBe('ready');
    expect(readyRes.body.checks.kmsEncryption.healthy).toBe(true);
    expect(readyRes.body.checks.invariants.healthy).toBe(true);

    const invGet = await request(app.getHttpServer())
      .get('/v1/admin/observability/invariants')
      .expect(200);
    expect(invGet.body.overallHealthy).toBe(true);
    expect(invGet.body.invariants).toHaveLength(6);

    const metricsRes = await request(app.getHttpServer()).get('/v1/metrics').expect(200);
    expect(metricsRes.headers['content-type']).toContain('text/plain');
    expect(metricsRes.headers['content-type']).toContain('version=0.0.4');
    expect(metricsRes.text).toContain('drivo_http_requests_total');
    expect(metricsRes.text).toContain('drivo_invariant_status{invariant="LEDGER_IMBALANCE"} 1');
    expect(metricsRes.text).toContain('drivo_security_idor_denied_total');
    expect(metricsRes.text).toContain('drivo_kms_encrypt_operations_total');
    expect(PiiRedactorUtil.containsPii(metricsRes.text)).toBe(false);

    // 3. Verify ALL 6 Continuous Invariant Verifier Alerts trigger accurately!

    // Invariant #1: LEDGER_IMBALANCE (simulated corrupted journal total)
    const journals = ledgerService.listJournals();
    const firstJournal =
      journals[0] ??
      ledgerService.recordPspCustomerPayment({
        pspTransactionId: 'psp_inv1_seed',
        bookingId: 'bkg-inv1-seed',
        ownerId: 'user-owner-001',
        rentalPortionVnd: 1000000,
        renterFeePortionVnd: 60000,
        insurancePortionVnd: 90000,
        securityDepositPortionVnd: 0,
      });
    const origCredit = firstJournal.totalCreditVnd;
    (firstJournal as { totalCreditVnd: number }).totalCreditVnd = origCredit - 50000;
    const inv1Res = await request(app.getHttpServer())
      .post('/v1/admin/observability/verify-invariants')
      .send({})
      .expect(200);
    expect(inv1Res.body.alerts.some((a: { alertCode: string }) => a.alertCode === 'LEDGER_IMBALANCE')).toBe(true);
    // /health/ready degrades to 503 while critical invariant is breached
    await request(app.getHttpServer()).get('/v1/health/ready').expect(503);
    (firstJournal as { totalCreditVnd: number }).totalCreditVnd = origCredit;

    // Invariant #2: PSP_RECONCILIATION_DRIFT (T+1 ledger vs PSP mismatch + Pre-auth > 7d hold)
    ledgerService.recordExternalPspStatementTotal(999999999);
    const inv2a = invariantVerifier.verifyAllInvariants();
    expect(inv2a.alerts.some((a) => a.alertCode === 'PSP_RECONCILIATION_DRIFT')).toBe(true);
    ledgerService.recordExternalPspStatementTotal(null);

    // Also verify Pre-auth hold exceeding 7 days triggers PSP_RECONCILIATION_DRIFT
    const futureBeyond7d = new Date(Date.now() + 8 * 24 * 3600 * 1000);
    expect(guaranteeService.listPreauthSessions().length).toBeGreaterThan(0);
    const inv2b = invariantVerifier.verifyAllInvariants(futureBeyond7d);
    expect(inv2b.alerts.some((a) => a.alertCode === 'PSP_RECONCILIATION_DRIFT')).toBe(true);

    // Invariant #3: TAX_ENGINE_DRIFT (ND 117/2025 withholding mismatch AND B2B VAT invoice mismatch)
    const taxRec = taxEngineService.withholdOnOwnerGross({
      bookingId: 'bkg-inv3-tax',
      ownerId: 'user-owner-001',
      rentalBaseVnd: 2000000,
      deliveryFeeVnd: 0,
    });
    const origTaxTotal = taxRec.totalTaxVnd;
    taxRec.totalTaxVnd = origTaxTotal + 10000;
    const inv3a = invariantVerifier.verifyAllInvariants();
    expect(inv3a.alerts.some((a) => a.alertCode === 'TAX_ENGINE_DRIFT')).toBe(true);
    taxRec.totalTaxVnd = origTaxTotal;

    // B2B VAT invoice drift check
    featureFlagsService.setFlag('flag_v20_b2b_portal', true);
    const b2bBooking = b2bService.createB2bBooking('corp-demo-001', {
      vehicleId: 'veh-hcm-002',
      costCenterId: 'cc-eng-001',
      authorizedDriverUserId: 'user-renter-001',
      serviceType: 'SELF_DRIVE',
      startAt: new Date(Date.now() + 500 * 3600 * 1000).toISOString(),
      endAt: new Date(Date.now() + 548 * 3600 * 1000).toISOString(),
      requireVatInvoice: true,
    });
    const vatInv = vatOrchestrator.issueVatInvoice('corp-demo-001', b2bBooking.b2bBookingId);
    const origVatTotal = vatInv.totalVnd;
    vatInv.totalVnd = origVatTotal + 50000;
    const inv3b = invariantVerifier.verifyAllInvariants();
    expect(inv3b.alerts.some((a) => a.alertCode === 'TAX_ENGINE_DRIFT')).toBe(true);
    vatInv.totalVnd = origVatTotal;

    // Invariant #4: IOT_KEYLESS_SLA_BREACH (unlock rate < 99.5% + remote tech wait > 5 min)
    keylessFallbackService.ingestTelemetry({
      bookingId: 'bkg-iot-sla',
      vehicleId: 'veh-hcm-002',
      iotBoxId: 'iot-box-002',
      channel: 'BLE',
      success: false,
      latencyMs: 3200,
      batteryVolts: 12.4,
      errorCode: 'BLE_GATT_TIMEOUT',
    });
    const inv4a = invariantVerifier.verifyAllInvariants();
    expect(inv4a.alerts.some((a) => a.alertCode === 'IOT_KEYLESS_SLA_BREACH')).toBe(true);

    // L3 remote tech wait > 5 min check
    const startH = new Date(Date.now() + 600 * 3600 * 1000).toISOString();
    const endH = new Date(Date.now() + 624 * 3600 * 1000).toISOString();
    const qH = await request(app.getHttpServer())
      .post('/v1/pricing/quotes')
      .send({ vehicleId: 'veh-hcm-002', startAt: startH, endAt: endH })
      .expect(201);
    const bH = await request(app.getHttpServer())
      .post('/v1/bookings')
      .set('Idempotency-Key', 'p4-iot-l3-1111-1111-111111111111')
      .set('x-user-id', 'user-renter-001')
      .send({
        vehicleId: 'veh-hcm-002',
        priceQuoteId: qH.body.priceQuoteId,
        startAt: startH,
        endAt: endH,
        acceptedInsuranceExclusions: true,
      })
      .expect(201);
    keylessFallbackService.triggerFallback('user-renter-001', {
      bookingId: bH.body.id as string,
      failedTier: 'L2_KEYPAD_OTP',
      failureReason: 'KEYPAD_UNRESPONSIVE',
    });
    const plus6Min = new Date(Date.now() + 6 * 60 * 1000);
    const inv4b = invariantVerifier.verifyAllInvariants(plus6Min);
    const iotCheck = inv4b.invariants.find((i) => i.code === 'IOT_KEYLESS_SLA_BREACH');
    expect(iotCheck?.healthy).toBe(false);
    expect((iotCheck?.details.breachedTicketIds as string[]).length).toBeGreaterThanOrEqual(1);

    // Invariant #5: SOC_L4_SLA_BREACH (unacknowledged Dual-GPS L4 incident > 10 min)
    featureFlagsService.setFlag('flag_v20_dual_gps_soc', true);
    dualGpsEngine.correlateTelemetry({
      vehicleId: 'veh-hcm-001',
      deviceId: 'gps-pri-veh-hcm-001',
      deviceRole: 'PRIMARY_WIRED',
      latitude: 10.7769,
      longitude: 106.7009,
      speedKmh: 0,
      powerConnected: false,
      batteryPercent: 0,
      timestamp: new Date().toISOString(),
    });
    dualGpsEngine.correlateTelemetry({
      vehicleId: 'veh-hcm-001',
      deviceId: 'gps-sec-veh-hcm-001',
      deviceRole: 'SECONDARY_HIDDEN_BATTERY',
      latitude: 10.791,
      longitude: 106.715,
      speedKmh: 65,
      powerConnected: false,
      batteryPercent: 94,
      timestamp: new Date().toISOString(),
    });
    const plus11Min = new Date(Date.now() + 11 * 60 * 1000);
    const inv5Res = await request(app.getHttpServer())
      .post('/v1/admin/observability/verify-invariants')
      .send({ asOfIso: plus11Min.toISOString() })
      .expect(200);
    expect(
      inv5Res.body.alerts.some((a: { alertCode: string }) => a.alertCode === 'SOC_L4_SLA_BREACH'),
    ).toBe(true);

    // Invariant #6: FINE_SUPPORT_CIRCUIT_TRIP (loss_ratio > 80% trips circuit-breaker OFF)
    featureFlagsService.setFlag('flag_v15_fine_support_pilot', true);
    for (let i = 0; i < 3; i += 1) {
      fineSupportService.submitSupportClaim({
        fineId: `fine-p4-cb-${i}`,
        requestedSupportVnd: 6000000, // 3 * 6M = 18M / 20M = 90% > 80%
      });
    }
    expect(featureFlagsService.isEnabled('flag_v15_fine_support_pilot')).toBe(false);
    const inv6 = invariantVerifier.verifyAllInvariants();
    const fineCheck = inv6.invariants.find((i) => i.code === 'FINE_SUPPORT_CIRCUIT_TRIP');
    expect(fineCheck?.healthy).toBe(false);
    expect(fineCheck?.details.circuitBreakerVerifiedOff).toBe(true);
    expect(inv6.alerts.some((a) => a.alertCode === 'FINE_SUPPORT_CIRCUIT_TRIP')).toBe(true);

    // Verify ALL emitted structured SRE alert logs are 100% PII-free and reflected in /v1/metrics
    for (const logLine of invariantVerifier.getRecentStructuredAlertLogs()) {
      expect(PiiRedactorUtil.containsPii(logLine)).toBe(false);
    }
    const finalMetrics = await request(app.getHttpServer()).get('/v1/metrics').expect(200);
    expect(finalMetrics.text).toContain('drivo_invariant_breaches_total');
    expect(PiiRedactorUtil.containsPii(finalMetrics.text)).toBe(false);
  });
});
