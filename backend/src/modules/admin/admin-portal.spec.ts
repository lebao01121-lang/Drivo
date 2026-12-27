import { INestApplication } from '@nestjs/common';
import { WsAdapter } from '@nestjs/platform-ws';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../../app.module';
import { AdminRole, PiiAccessReasonCode } from '../../common/domain.enums';
import { signAppCheckTestToken } from '../../common/guards/app-check.guard';
import { AuthService } from '../auth/auth.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { AdminService } from './admin.service';

describe('Admin Portal Completion API (Auth 2FA, Users Directory, Promotions CM2, B2B & ND 158/2024)', () => {
  let app: INestApplication;
  let adminService: AdminService;
  let authService: AuthService;
  let systemConfigService: SystemConfigService;

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleRef.createNestApplication();
    app.setGlobalPrefix('v1');
    app.useWebSocketAdapter(new WsAdapter(app));
    await app.init();

    adminService = moduleRef.get(AdminService);
    authService = moduleRef.get(AuthService);
    systemConfigService = moduleRef.get(SystemConfigService);
  });

  afterAll(async () => {
    await app.close();
  });

  describe('1. Admin Auth 2FA (/v1/admin/auth/*)', () => {
    it('authenticates all 4 RBAC operator profiles, enforces password rules, and completes 2FA login & logout', async () => {
      // Reject unknown email & short/empty password with 401
      await request(app.getHttpServer())
        .post('/v1/admin/auth/login')
        .send({ email: 'intruder@external.vn', password: 'DrivoAdmin#2026' })
        .expect(401);

      await request(app.getHttpServer())
        .post('/v1/admin/auth/login')
        .send({ email: 'superadmin@drivo.vn', password: 'short' })
        .expect(401);

      await request(app.getHttpServer())
        .post('/v1/admin/auth/login')
        .send({ email: 'ops@drivo.vn', password: '' })
        .expect(401);

      const expectedOperators: Array<{ email: string; role: AdminRole; operatorId: string }> = [
        { email: 'superadmin@drivo.vn', role: AdminRole.SUPER_ADMIN, operatorId: 'super-admin-001' },
        { email: 'ops@drivo.vn', role: AdminRole.OPS_REVIEWER, operatorId: 'ops-review-014' },
        { email: 'finance@drivo.vn', role: AdminRole.FINANCE_OPS, operatorId: 'fin-ops-007' },
        { email: 'dispute@drivo.vn', role: AdminRole.DISPUTE_LEAD, operatorId: 'disp-lead-003' },
      ];

      const expectedOtpTtl = systemConfigService.getInteger('ttl.otp_challenge_seconds');

      for (const op of expectedOperators) {
        const loginRes = await request(app.getHttpServer())
          .post('/v1/admin/auth/login')
          .send({ email: op.email, password: 'DrivoAdmin#2026' })
          .expect(200);

        expect(loginRes.body.challengeId).toBeTruthy();
        expect(loginRes.body.email).toBe(op.email);
        expect(loginRes.body.operatorId).toBe(op.operatorId);
        expect(loginRes.body.operatorName).toBeTruthy();
        expect(loginRes.body.role).toBe(op.role);
        expect(loginRes.body.maskedDelivery).toContain('***');
        expect(loginRes.body.expiresInSeconds).toBe(expectedOtpTtl);
        expect(loginRes.body.devOtpPreview).toBe('123456');

        // Reject invalid OTP
        await request(app.getHttpServer())
          .post('/v1/admin/auth/verify-2fa')
          .send({ challengeId: loginRes.body.challengeId, otpCode: '000000' })
          .expect(401);

        // Verify valid 6-digit OTP
        const verifyRes = await request(app.getHttpServer())
          .post('/v1/admin/auth/verify-2fa')
          .send({ challengeId: loginRes.body.challengeId, otpCode: loginRes.body.devOtpPreview })
          .expect(200);

        expect(verifyRes.body.sessionToken).toMatch(/^drivo_adm\./);
        expect(verifyRes.body.expiresAt).toBeTruthy();
        expect(verifyRes.body.operatorId).toBe(op.operatorId);
        expect(verifyRes.body.role).toBe(op.role);
        expect(verifyRes.body.auditId).toBeTruthy();
        expect(adminService.isAdminSessionActive(verifyRes.body.sessionToken)).toBe(true);

        // Challenge cannot be replayed after consumption
        await request(app.getHttpServer())
          .post('/v1/admin/auth/verify-2fa')
          .send({ challengeId: loginRes.body.challengeId, otpCode: '123456' })
          .expect(401);

        // Logout revokes token and logs audit record
        const logoutRes = await request(app.getHttpServer())
          .post('/v1/admin/auth/logout')
          .set('x-operator-id', op.operatorId)
          .set('x-admin-role', op.role)
          .send({ sessionToken: verifyRes.body.sessionToken })
          .expect(200);

        expect(logoutRes.body.loggedOut).toBe(true);
        expect(logoutRes.body.auditId).toBeTruthy();
        expect(logoutRes.body.loggedAt).toBeTruthy();
        expect(adminService.isAdminSessionActive(verifyRes.body.sessionToken)).toBe(false);
      }
    });

    it('omits devOtpPreview when NODE_ENV === production', async () => {
      const prevNodeEnv = process.env.NODE_ENV;
      try {
        process.env.NODE_ENV = 'production';
        const appCheckToken = signAppCheckTestToken({ attestation_provider: 'PLAY_INTEGRITY' });
        const prodLogin = await request(app.getHttpServer())
          .post('/v1/admin/auth/login')
          .set('X-Firebase-AppCheck', appCheckToken)
          .send({ email: 'superadmin@drivo.vn', password: 'DrivoAdmin#2026' })
          .expect(200);

        expect(prodLogin.body.challengeId).toBeTruthy();
        expect('devOtpPreview' in prodLogin.body).toBe(false);
      } finally {
        if (prevNodeEnv === undefined) {
          delete process.env.NODE_ENV;
        } else {
          process.env.NODE_ENV = prevNodeEnv;
        }
      }
    });
  });

  describe('2. Users, Fleet Organizations & Staff Directory (/v1/admin/users)', () => {
    it('lists Law 91/2025 masked directory with summary and supports role/status/city/q filters', async () => {
      const res = await request(app.getHttpServer()).get('/v1/admin/users').expect(200);

      expect(res.body.summary).toEqual(
        expect.objectContaining({
          totalUsers: expect.any(Number),
          activeRenters: expect.any(Number),
          verifiedOwners: expect.any(Number),
          lockedAccounts: expect.any(Number),
          fleetOrganizations: expect.any(Number),
          adminOperators: 4,
        }),
      );
      expect(res.body.users.length).toBeGreaterThanOrEqual(4);
      expect(res.body.fleetOrgs.length).toBeGreaterThanOrEqual(2);
      expect(res.body.staffMembers).toHaveLength(4);

      // Strict Law 91/2025 PII default masking verification: zero raw phone/CCCD/bank/tax leaked
      const serialized = JSON.stringify(res.body);
      expect(serialized).not.toContain('+84901234567');
      expect(serialized).not.toContain('+84908889999');
      expect(serialized).not.toContain('079094008912');
      expect(serialized).not.toContain('0071001234567');
      expect(serialized).not.toContain('079088001234');

      for (const user of res.body.users as Array<{
        maskedPhone: string;
        maskedIdNumber: string;
        maskedBankAccount: string | null;
        maskedTaxCode: string | null;
      }>) {
        expect(user.maskedPhone).toContain('***');
        expect(user.maskedIdNumber).toContain('***');
        if (user.maskedBankAccount) {
          expect(user.maskedBankAccount).toContain('***');
        }
        if (user.maskedTaxCode) {
          expect(user.maskedTaxCode).toContain('***');
        }
      }

      // Filter by role, city, status, and search query
      const hanOwners = await request(app.getHttpServer())
        .get('/v1/admin/users?role=OWNER&city=HAN')
        .expect(200);
      expect(hanOwners.body.users.length).toBeGreaterThanOrEqual(1);
      expect(
        hanOwners.body.users.every(
          (u: { role: string; cityCode: string }) => u.role === 'OWNER' && u.cityCode === 'HAN',
        ),
      ).toBe(true);

      const lockedSearch = await request(app.getHttpServer())
        .get('/v1/admin/users?status=LOCKED&q=lock-004')
        .expect(200);
      expect(lockedSearch.body.users).toHaveLength(1);
      expect(lockedSearch.body.users[0].userId).toBe('user-renter-lock-004');
    });

    it('updates user status (FLAG_REVIEW, LOCK, UNLOCK) with mandatory reason and audit log', async () => {
      // Missing reason -> 400
      await request(app.getHttpServer())
        .post('/v1/admin/users/user-renter-001/status')
        .set('x-operator-id', 'ops-review-014')
        .set('x-admin-role', AdminRole.OPS_REVIEWER)
        .send({ action: 'LOCK', reason: ' ' })
        .expect(400);

      // Unknown user -> 404
      await request(app.getHttpServer())
        .post('/v1/admin/users/user-does-not-exist/status')
        .set('x-operator-id', 'ops-review-014')
        .set('x-admin-role', AdminRole.OPS_REVIEWER)
        .send({ action: 'LOCK', reason: 'Kiểm tra tài khoản không tồn tại' })
        .expect(404);

      // FLAG_REVIEW -> UNDER_REVIEW
      const flagRes = await request(app.getHttpServer())
        .post('/v1/admin/users/user-renter-001/status')
        .set('x-operator-id', 'ops-review-014')
        .set('x-admin-role', AdminRole.OPS_REVIEWER)
        .send({
          action: 'FLAG_REVIEW',
          reason: 'Rà soát dấu hiệu thiết bị trùng lặp theo cảnh báo Anti-Fraud',
        })
        .expect(200);
      expect(flagRes.body.status).toBe('UNDER_REVIEW');
      expect(flagRes.body.auditId).toBeTruthy();

      // LOCK -> LOCKED (syncs AuthService.isLockedForSop)
      const lockRes = await request(app.getHttpServer())
        .post('/v1/admin/users/user-renter-001/status')
        .set('x-operator-id', 'disp-lead-003')
        .set('x-admin-role', AdminRole.DISPUTE_LEAD)
        .send({
          action: 'LOCK',
          reason: 'Tạm khóa tài khoản để đối soát hồ sơ tranh chấp quá hạn',
        })
        .expect(200);
      expect(lockRes.body.status).toBe('LOCKED');
      expect(authService.getUserById('user-renter-001').isLockedForSop).toBe(true);

      // UNLOCK -> ACTIVE (restores state cleanly)
      const unlockRes = await request(app.getHttpServer())
        .post('/v1/admin/users/user-renter-001/status')
        .set('x-operator-id', 'super-admin-001')
        .set('x-admin-role', AdminRole.SUPER_ADMIN)
        .send({
          action: 'UNLOCK',
          reason: 'Hoàn tất đối soát nghĩa vụ tài chính, mở khóa tài khoản hợp lệ',
        })
        .expect(200);
      expect(unlockRes.body.status).toBe('ACTIVE');
      expect(authService.getUserById('user-renter-001').isLockedForSop).toBe(false);
    });
  });

  describe('3. Promotions & Referral CM2 Guardrails (/v1/admin/promotions)', () => {
    it('derives maxPromoSpendRatioPct dynamically from system_configs and enforces integer VND validation', async () => {
      const initialRes = await request(app.getHttpServer()).get('/v1/admin/promotions').expect(200);
      expect(initialRes.body.cm2Guardrail).toEqual(
        expect.objectContaining({
          currentPromoSpendRatioPct: expect.any(Number),
          maxPromoSpendRatioPct: expect.any(Number),
          activeCampaigns: expect.any(Number),
          totalRedeemedVnd: expect.any(Number),
          totalBudgetCapVnd: expect.any(Number),
          referralClawbackCount: expect.any(Number),
        }),
      );
      expect(Number.isInteger(initialRes.body.cm2Guardrail.totalRedeemedVnd)).toBe(true);
      expect(Number.isInteger(initialRes.body.cm2Guardrail.totalBudgetCapVnd)).toBe(true);

      // Prove maxPromoSpendRatioPct reacts dynamically to system_configs updates (ZERO hard-coded ratio)
      const origRenterRate = systemConfigService.getNumber('pricing.commission.renter_rate');
      try {
        systemConfigService.updateConfig('pricing.commission.renter_rate', 0.09);
        const updatedRes = await request(app.getHttpServer())
          .get('/v1/admin/promotions')
          .expect(200);
        expect(updatedRes.body.cm2Guardrail.maxPromoSpendRatioPct).toBeGreaterThan(
          initialRes.body.cm2Guardrail.maxPromoSpendRatioPct,
        );
      } finally {
        systemConfigService.updateConfig('pricing.commission.renter_rate', origRenterRate);
      }

      // Non-integer VND rejected with 400
      await request(app.getHttpServer())
        .post('/v1/admin/promotions')
        .send({
          code: 'BADFLOAT100',
          title: 'Chiến dịch lỗi số thập phân',
          discountType: 'FIXED_VND',
          discountValue: 100000.5,
          maxDiscountVnd: 100000,
          budgetCapVnd: 50000000,
          minRentalDays: 2,
          maxRedemptions: 200,
        })
        .expect(400);

      // Create valid integer-VND promotion -> 201
      const createRes = await request(app.getHttpServer())
        .post('/v1/admin/promotions')
        .send({
          code: 'DANANG120K',
          title: 'Ưu đãi mở rộng Đà Nẵng — Giảm 120.000đ chuyến từ 2 ngày',
          channel: 'CITY_EXPANSION',
          discountType: 'FIXED_VND',
          discountValue: 120000,
          maxDiscountVnd: 120000,
          budgetCapVnd: 36000000,
          minRentalDays: 2,
          minOrderValueVnd: 1400000,
          maxRedemptions: 300,
          applicableCities: ['DAD'],
          validUntil: '2027-06-30T23:59:59.000Z',
        })
        .expect(201);

      expect(createRes.body.code).toBe('DANANG120K');
      expect(createRes.body.status).toBe('ACTIVE');
      expect(createRes.body.discountValue).toBe(120000);
      expect(createRes.body.budgetCapVnd).toBe(36000000);

      // Duplicate code -> 409
      await request(app.getHttpServer())
        .post('/v1/admin/promotions')
        .send({
          code: 'DANANG120K',
          title: 'Trùng mã ưu đãi',
          discountValue: 120000,
          maxDiscountVnd: 120000,
          budgetCapVnd: 36000000,
          minRentalDays: 2,
          maxRedemptions: 300,
        })
        .expect(409);

      // Toggle without reason -> 400
      await request(app.getHttpServer())
        .post('/v1/admin/promotions/DANANG120K/toggle')
        .send({ status: 'PAUSED', reason: '' })
        .expect(400);

      // Toggle PAUSED -> 200
      const pauseRes = await request(app.getHttpServer())
        .post('/v1/admin/promotions/DANANG120K/toggle')
        .set('x-operator-id', 'fin-ops-007')
        .set('x-admin-role', AdminRole.FINANCE_OPS)
        .send({
          status: 'PAUSED',
          reason: 'Tạm dừng kiểm tra hiệu suất chuyển đổi khu vực Đà Nẵng',
        })
        .expect(200);
      expect(pauseRes.body.code).toBe('DANANG120K');
      expect(pauseRes.body.status).toBe('PAUSED');
      expect(pauseRes.body.updatedAt).toBeTruthy();

      // Toggle back to ACTIVE -> 200
      const resumeRes = await request(app.getHttpServer())
        .post('/v1/admin/promotions/DANANG120K/toggle')
        .set('x-operator-id', 'fin-ops-007')
        .set('x-admin-role', AdminRole.FINANCE_OPS)
        .send({
          status: 'ACTIVE',
          reason: 'Chỉ số CM2 ổn định, kích hoạt lại chiến dịch Đà Nẵng',
        })
        .expect(200);
      expect(resumeRes.body.status).toBe('ACTIVE');
    });
  });

  describe('4. B2B VAT & ND 158/2024 Yellow-Plate Transport Partners (/v1/admin/b2b-transport/*)', () => {
    it('returns B2B/Transport summary with WHOLE_VEHICLE_CHARTER_ONLY empty-leg mode and enforces ND 158/2024 guards', async () => {
      const summaryRes = await request(app.getHttpServer())
        .get('/v1/admin/b2b-transport/summary')
        .expect(200);

      expect(summaryRes.body.summary).toEqual(
        expect.objectContaining({
          activeCorporateAccounts: expect.any(Number),
          vatReadyVehicles: expect.any(Number),
          approvedYellowPlatePartners: expect.any(Number),
          pendingTransportReviews: expect.any(Number),
          openRfqCount: expect.any(Number),
          emptyLegMode: 'WHOLE_VEHICLE_CHARTER_ONLY',
        }),
      );
      expect(summaryRes.body.summary.vatReadyVehicles).toBeGreaterThanOrEqual(1);
      expect(summaryRes.body.corporateAccounts.length).toBeGreaterThanOrEqual(2);
      expect(summaryRes.body.transportPartners.length).toBeGreaterThanOrEqual(4);
      expect(summaryRes.body.rfqRequests.length).toBeGreaterThanOrEqual(2);

      // Verify JIT PII reveal works for USER (user-owner-001) across all 5 sensitive fields
      const ownerPiiCases: Array<{ fieldName: string; expected: string }> = [
        { fieldName: 'FULL_NAME', expected: 'Tran Quoc Bao' },
        { fieldName: 'PHONE_NUMBER', expected: '+84908889999' },
        { fieldName: 'CCCD_NUMBER', expected: '079088001234' },
        { fieldName: 'BANK_ACCOUNT', expected: '0071001234567' },
        { fieldName: 'TAX_ID_MST', expected: '079088001234' },
      ];
      for (const item of ownerPiiCases) {
        const res = await request(app.getHttpServer())
          .post('/v1/admin/pii-reveal')
          .set('x-operator-id', 'ops-review-014')
          .set('x-admin-role', AdminRole.OPS_REVIEWER)
          .send({
            entityType: 'USER',
            entityId: 'user-owner-001',
            fieldName: item.fieldName,
            reasonCode: PiiAccessReasonCode.EKYC_MANUAL_REVIEW,
            ticketId: `USR-PII-${item.fieldName}`,
            reason: 'Hậu kiểm hồ sơ chủ xe định danh Law 91/2025',
          })
          .expect(200);
        expect(res.body.revealedValue).toBe(item.expected);
      }

      // Verify JIT PII reveal works for B2B_ACCOUNT across Corporate Accounts, Transport Partners & Fleet Orgs
      const b2bPiiCases: Array<{ entityId: string; fieldName: string; expected: string }> = [
        { entityId: 'corp-demo-001', fieldName: 'TAX_ID_MST', expected: '0316998877' },
        { entityId: 'corp-demo-001', fieldName: 'FULL_NAME', expected: 'Lê Minh Tuấn' },
        { entityId: 'corp-demo-001', fieldName: 'PHONE_NUMBER', expected: '+84903111222' },
        { entityId: 'ent-sgn-001', fieldName: 'TAX_ID_MST', expected: '0316889901' },
        {
          entityId: 'ent-sgn-001',
          fieldName: 'FULL_NAME',
          expected: 'Công ty TNHH Vận tải Hợp đồng Sài Gòn Premium',
        },
        { entityId: 'org-fleet-001', fieldName: 'TAX_ID_MST', expected: '0316554433' },
        { entityId: 'org-fleet-001', fieldName: 'FULL_NAME', expected: 'Trần Quốc Bảo' },
        { entityId: 'org-fleet-001', fieldName: 'PHONE_NUMBER', expected: '+84908889999' },
      ];
      for (const item of b2bPiiCases) {
        const b2bReveal = await request(app.getHttpServer())
          .post('/v1/admin/pii-reveal')
          .set('x-operator-id', 'fin-ops-007')
          .set('x-admin-role', AdminRole.FINANCE_OPS)
          .send({
            entityType: 'B2B_ACCOUNT',
            entityId: item.entityId,
            fieldName: item.fieldName,
            reasonCode: PiiAccessReasonCode.TAX_AUDIT,
            ticketId: `B2B-VAT-${item.entityId}`,
            reason: 'Đối soát mã số thuế & đại diện pháp lý doanh nghiệp / đội xe / đối tác vận tải',
          })
          .expect(200);
        expect(b2bReveal.body.revealedValue).toBe(item.expected);
      }

      // ND 158/2024 Guard 1: cannot APPROVE when yellowPlateCount <= 0
      const noYellowRes = await request(app.getHttpServer())
        .post('/v1/admin/b2b-transport/partners/ent-sgn-003/decision')
        .set('x-operator-id', 'ops-review-014')
        .set('x-admin-role', AdminRole.OPS_REVIEWER)
        .send({
          decision: 'APPROVED',
          note: 'Thử phê duyệt khi chưa có xe biển số vàng',
        })
        .expect(400);
      expect(noYellowRes.body.code).toBe('ND158_YELLOW_PLATE_REQUIRED');

      // ND 158/2024 Guard 2: cannot APPROVE when contractBadgeValidCount <= 0
      const noBadgeRes = await request(app.getHttpServer())
        .post('/v1/admin/b2b-transport/partners/ent-han-005/decision')
        .set('x-operator-id', 'ops-review-014')
        .set('x-admin-role', AdminRole.OPS_REVIEWER)
        .send({
          decision: 'APPROVED',
          note: 'Thử phê duyệt khi chưa có phù hiệu xe hợp đồng còn hạn',
        })
        .expect(400);
      expect(noBadgeRes.body.code).toBe('ND158_CONTRACT_BADGE_REQUIRED');

      // ND 158/2024 Guard 3: cannot APPROVE when transport business license is expired
      const expiredLicenseRes = await request(app.getHttpServer())
        .post('/v1/admin/b2b-transport/partners/ent-cxr-004/decision')
        .set('x-operator-id', 'ops-review-014')
        .set('x-admin-role', AdminRole.OPS_REVIEWER)
        .send({
          decision: 'APPROVED',
          note: 'Thử phê duyệt khi GPKD Vận tải đã hết hạn',
        })
        .expect(400);
      expect(expiredLicenseRes.body.code).toBe('ND158_TRANSPORT_LICENSE_EXPIRED');

      // Empty note -> 400
      await request(app.getHttpServer())
        .post('/v1/admin/b2b-transport/partners/ent-dad-002/decision')
        .send({ decision: 'APPROVED', note: '' })
        .expect(400);

      // Compliant partner can be APPROVED -> 200
      const approveRes = await request(app.getHttpServer())
        .post('/v1/admin/b2b-transport/partners/ent-dad-002/decision')
        .set('x-operator-id', 'ops-review-014')
        .set('x-admin-role', AdminRole.OPS_REVIEWER)
        .send({
          decision: 'APPROVED',
          note: 'Đã thẩm định đủ GPKD Vận tải, 6 xe biển vàng và 6 phù hiệu hợp đồng NĐ 158/2024',
        })
        .expect(200);

      expect(approveRes.body).toEqual(
        expect.objectContaining({
          partnerId: 'ent-dad-002',
          status: 'APPROVED',
          updatedAt: expect.any(String),
          note: expect.stringContaining('NĐ 158/2024'),
        }),
      );

      // Non-compliant partner can still be REJECTED -> 200
      const rejectRes = await request(app.getHttpServer())
        .post('/v1/admin/b2b-transport/partners/ent-sgn-003/decision')
        .set('x-operator-id', 'ops-review-014')
        .set('x-admin-role', AdminRole.OPS_REVIEWER)
        .send({
          decision: 'REJECTED',
          note: 'Từ chối hồ sơ do chưa cung cấp danh sách xe biển số vàng và phù hiệu hợp đồng',
        })
        .expect(200);
      expect(rejectRes.body.status).toBe('REJECTED');
    });
  });
});
