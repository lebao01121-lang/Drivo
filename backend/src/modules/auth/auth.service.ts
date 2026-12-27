import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  Optional,
  UnauthorizedException,
} from '@nestjs/common';
import { createHmac, randomUUID } from 'node:crypto';
import {
  AdminRole,
  ConsentCategory,
  KycLevel,
  OwnerStatus,
  SensitivePiiFieldType,
  UserRole,
} from '../../common/domain.enums';
import { maskBankAccount, maskIdentifier } from '../../common/pii-masker.util';
import { KmsFieldEncryptionService } from '../security/kms-field-encryption.service';
import { SystemConfigService } from '../system-config/system-config.service';

export interface UserRecord {
  id: string;
  phoneNumber: string;
  fullName: string;
  dateOfBirth: string;
  roles: UserRole[];
  kycLevel: KycLevel;
  ownerStatus: OwnerStatus;
  taxIdEncrypted: string | null;
  taxIdBlindIndex: string | null;
  maskedTaxId: string | null;
  primaryBankCode: string | null;
  primaryBankAccountEncrypted: string | null;
  primaryBankAccountBlindIndex: string | null;
  maskedBankAccount: string | null;
  primaryBankHolderName: string | null;
  payoutLockedUntil: string | null;
  isTrustedOwner: boolean;
  isAnonymized: boolean;
  isLockedForSop: boolean;
  hasActiveBookingOrDebt: boolean;
}

export interface UserConsentRecord {
  id: string;
  userId: string;
  category: ConsentCategory;
  granted: boolean;
  policyVersion: string;
  updatedAt: string;
}

export interface ConsentAuditRecord {
  auditId: string;
  userId: string;
  category: ConsentCategory;
  previousGranted: boolean | null;
  newGranted: boolean;
  policyVersion: string;
  changedAt: string;
}

interface OtpChallenge {
  challengeId: string;
  phoneNumber: string;
  otpCode: string;
  expiresAtMs: number;
}

interface RefreshTokenRecord {
  token: string;
  familyId: string;
  userId: string;
  consumed: boolean;
  revoked: boolean;
  expiresAtMs: number;
}

@Injectable()
export class AuthService {
  private readonly users = new Map<string, UserRecord>();
  private readonly consents = new Map<string, Map<ConsentCategory, UserConsentRecord>>();
  private readonly consentAudits: ConsentAuditRecord[] = [];
  private readonly otpChallenges = new Map<string, OtpChallenge>();
  private readonly refreshTokens = new Map<string, RefreshTokenRecord>();

  private readonly kmsEncryption: KmsFieldEncryptionService;
  private idorDeniedCounter = 0;

  constructor(
    private readonly systemConfigService: SystemConfigService,
    @Optional() kmsEncryption?: KmsFieldEncryptionService,
  ) {
    this.kmsEncryption = kmsEncryption ?? new KmsFieldEncryptionService();
    this.seedDemoUsers();
  }

  getIdorDeniedCount(): number {
    return this.idorDeniedCounter;
  }

  private seedDemoUsers(): void {
    const renter: UserRecord = {
      id: 'user-renter-001',
      phoneNumber: '+84901234567',
      fullName: 'Nguyen Van Minh',
      dateOfBirth: '1994-05-15',
      roles: [UserRole.RENTER],
      kycLevel: KycLevel.NFC_VERIFIED,
      ownerStatus: OwnerStatus.NOT_REGISTERED,
      taxIdEncrypted: null,
      taxIdBlindIndex: null,
      maskedTaxId: null,
      primaryBankCode: null,
      primaryBankAccountEncrypted: null,
      primaryBankAccountBlindIndex: null,
      maskedBankAccount: null,
      primaryBankHolderName: null,
      payoutLockedUntil: null,
      isTrustedOwner: false,
      isAnonymized: false,
      isLockedForSop: false,
      hasActiveBookingOrDebt: false,
    };

    const secondaryDriver: UserRecord = {
      id: 'user-driver-002',
      phoneNumber: '+84902223344',
      fullName: 'Le Thi Hoa',
      dateOfBirth: '1992-08-22',
      roles: [UserRole.RENTER],
      kycLevel: KycLevel.NFC_VERIFIED,
      ownerStatus: OwnerStatus.NOT_REGISTERED,
      taxIdEncrypted: null,
      taxIdBlindIndex: null,
      maskedTaxId: null,
      primaryBankCode: null,
      primaryBankAccountEncrypted: null,
      primaryBankAccountBlindIndex: null,
      maskedBankAccount: null,
      primaryBankHolderName: null,
      payoutLockedUntil: null,
      isTrustedOwner: false,
      isAnonymized: false,
      isLockedForSop: false,
      hasActiveBookingOrDebt: false,
    };

    const owner: UserRecord = {
      id: 'user-owner-001',
      phoneNumber: '+84908889999',
      fullName: 'Tran Quoc Bao',
      dateOfBirth: '1988-09-20',
      roles: [UserRole.RENTER, UserRole.OWNER],
      kycLevel: KycLevel.NFC_VERIFIED,
      ownerStatus: OwnerStatus.APPROVED,
      taxIdEncrypted: null,
      taxIdBlindIndex: null,
      maskedTaxId: null,
      primaryBankCode: 'VCB',
      primaryBankAccountEncrypted: null,
      primaryBankAccountBlindIndex: null,
      maskedBankAccount: null,
      primaryBankHolderName: 'TRAN QUOC BAO',
      payoutLockedUntil: null,
      isTrustedOwner: false,
      isAnonymized: false,
      isLockedForSop: false,
      hasActiveBookingOrDebt: false,
    };
    this.setUserTaxId(owner, '079088001234');
    this.setUserBankAccount(owner, '0071001234567');

    const fleetStaff: UserRecord = {
      id: 'user-staff-001',
      phoneNumber: '+84907776655',
      fullName: 'Pham Gia Huy',
      dateOfBirth: '1996-03-12',
      roles: [UserRole.RENTER, UserRole.FLEET_STAFF],
      kycLevel: KycLevel.NFC_VERIFIED,
      ownerStatus: OwnerStatus.NOT_REGISTERED,
      taxIdEncrypted: null,
      taxIdBlindIndex: null,
      maskedTaxId: null,
      primaryBankCode: null,
      primaryBankAccountEncrypted: null,
      primaryBankAccountBlindIndex: null,
      maskedBankAccount: null,
      primaryBankHolderName: null,
      payoutLockedUntil: null,
      isTrustedOwner: false,
      isAnonymized: false,
      isLockedForSop: false,
      hasActiveBookingOrDebt: false,
    };

    for (const user of [renter, secondaryDriver, owner, fleetStaff]) {
      this.users.set(user.id, user);
    }

    const now = new Date().toISOString();
    const mvpCategories: ConsentCategory[] = [
      ConsentCategory.BASIC,
      ConsentCategory.BIOMETRIC,
      ConsentCategory.LOCATION,
      ConsentCategory.MARKETING,
    ];
    for (const user of [renter, secondaryDriver, owner, fleetStaff]) {
      const map = new Map<ConsentCategory, UserConsentRecord>();
      for (const cat of mvpCategories) {
        // Optional marketing is strictly OFF by default per Law 91/2025
        const granted = cat === ConsentCategory.BASIC || cat === ConsentCategory.BIOMETRIC;
        map.set(cat, {
          id: randomUUID(),
          userId: user.id,
          category: cat,
          granted,
          policyVersion: '2026-01',
          updatedAt: now,
        });
      }
      this.consents.set(user.id, map);
    }
  }

  getUserById(userId: string): UserRecord {
    const user = this.users.get(userId);
    if (!user) {
      throw new NotFoundException({ code: 'USER_NOT_FOUND', message: `User ${userId} not found.` });
    }
    return user;
  }

  listUsers(): UserRecord[] {
    return Array.from(this.users.values());
  }

  upsertUser(user: UserRecord): UserRecord {
    this.users.set(user.id, user);
    return user;
  }

  assertResourceAccess(
    actorUserId: string | undefined,
    allowedUserIds: string[],
    adminRole?: AdminRole | string,
  ): void {
    if (adminRole && Object.values(AdminRole).includes(adminRole as AdminRole)) {
      return;
    }
    if (!actorUserId || !allowedUserIds.includes(actorUserId)) {
      this.idorDeniedCounter += 1;
      throw new ForbiddenException({
        code: 'IDOR_FORBIDDEN_RESOURCE_ACCESS',
        message: 'Caller is not authorized to access or mutate this resource.',
      });
    }
  }

  setUserTaxId(user: UserRecord, rawTaxId: string): void {
    const clean = rawTaxId.trim();
    const env = this.kmsEncryption.encryptField(clean, {
      fieldType: SensitivePiiFieldType.TAX_ID_MST,
      recordId: user.id,
    });
    user.taxIdEncrypted = env.serialized;
    user.taxIdBlindIndex = env.blindIndex;
    user.maskedTaxId = maskIdentifier(clean, 3, 3);
  }

  setUserBankAccount(user: UserRecord, rawAccountNumber: string): void {
    const clean = rawAccountNumber.trim();
    const env = this.kmsEncryption.encryptField(clean, {
      fieldType: SensitivePiiFieldType.BANK_ACCOUNT_NUMBER,
      recordId: user.id,
    });
    user.primaryBankAccountEncrypted = env.serialized;
    user.primaryBankAccountBlindIndex = env.blindIndex;
    user.maskedBankAccount = maskBankAccount(clean);
  }

  decryptTaxIdForJit(userId: string): string | null {
    const user = this.getUserById(userId);
    if (!user.taxIdEncrypted) {
      return null;
    }
    return this.kmsEncryption.decryptField(user.taxIdEncrypted, {
      fieldType: SensitivePiiFieldType.TAX_ID_MST,
      recordId: user.id,
    });
  }

  decryptBankAccountForJit(userId: string): string | null {
    const user = this.getUserById(userId);
    if (!user.primaryBankAccountEncrypted) {
      return null;
    }
    return this.kmsEncryption.decryptField(user.primaryBankAccountEncrypted, {
      fieldType: SensitivePiiFieldType.BANK_ACCOUNT_NUMBER,
      recordId: user.id,
    });
  }

  hasDuplicateBankAccount(userId: string, accountNumber: string): boolean {
    const candidateIndex = this.kmsEncryption.computeBlindIndex(
      accountNumber,
      SensitivePiiFieldType.BANK_ACCOUNT_NUMBER,
    );
    for (const user of this.users.values()) {
      if (user.id !== userId && user.primaryBankAccountBlindIndex === candidateIndex) {
        return true;
      }
    }
    return false;
  }

  hasDuplicateTaxId(userId: string, taxId: string): boolean {
    const candidateIndex = this.kmsEncryption.computeBlindIndex(
      taxId,
      SensitivePiiFieldType.TAX_ID_MST,
    );
    for (const user of this.users.values()) {
      if (user.id !== userId && user.taxIdBlindIndex === candidateIndex) {
        return true;
      }
    }
    return false;
  }

  requestOtp(phoneNumber: string): { challengeId: string; expiresInSeconds: number } {
    const challengeId = randomUUID();
    const expiresInSeconds = this.systemConfigService.getInteger('ttl.otp_challenge_seconds');
    this.otpChallenges.set(challengeId, {
      challengeId,
      phoneNumber: phoneNumber.trim(),
      otpCode: '123456',
      expiresAtMs: Date.now() + expiresInSeconds * 1000,
    });
    return { challengeId, expiresInSeconds };
  }

  verifyOtp(challengeId: string, otpCode: string) {
    const challenge = this.otpChallenges.get(challengeId);
    if (!challenge || challenge.expiresAtMs < Date.now() || challenge.otpCode !== otpCode.trim()) {
      throw new UnauthorizedException({
        code: 'INVALID_OTP',
        message: 'OTP challenge is invalid or expired.',
      });
    }
    this.otpChallenges.delete(challengeId);

    let user = Array.from(this.users.values()).find(
      (item) => item.phoneNumber === challenge.phoneNumber,
    );
    if (!user) {
      user = this.createFreshUser(challenge.phoneNumber, 'Drivo User');
    }

    if (user.isLockedForSop) {
      throw new ForbiddenException({
        code: 'ACCOUNT_LOCKED_SOP',
        message: 'Account is locked under active operational safety SOP.',
      });
    }

    return this.issueSessionTokens(user);
  }

  authenticateOauth(input: {
    provider: 'GOOGLE' | 'APPLE';
    idToken: string;
    email?: string | null;
    fullName?: string | null;
  }) {
    if (!input.idToken || input.idToken.trim().length < 8) {
      throw new UnauthorizedException({
        code: 'INVALID_OAUTH_TOKEN',
        message: `${input.provider} OAuth identity token is invalid.`,
      });
    }
    const syntheticPhone = `+8499${input.provider === 'APPLE' ? '1' : '2'}${createHmac('sha256', 'oauth')
      .update(input.idToken.trim())
      .digest('hex')
      .slice(0, 7)}`;

    let user = Array.from(this.users.values()).find((u) => u.phoneNumber === syntheticPhone);
    if (!user) {
      user = this.createFreshUser(syntheticPhone, input.fullName?.trim() || `${input.provider} User`);
    }
    return this.issueSessionTokens(user);
  }

  private createFreshUser(phoneNumber: string, fullName: string): UserRecord {
    const user: UserRecord = {
      id: randomUUID(),
      phoneNumber,
      fullName,
      dateOfBirth: '1995-01-01',
      roles: [UserRole.RENTER],
      kycLevel: KycLevel.NONE,
      ownerStatus: OwnerStatus.NOT_REGISTERED,
      taxIdEncrypted: null,
      taxIdBlindIndex: null,
      maskedTaxId: null,
      primaryBankCode: null,
      primaryBankAccountEncrypted: null,
      primaryBankAccountBlindIndex: null,
      maskedBankAccount: null,
      primaryBankHolderName: null,
      payoutLockedUntil: null,
      isTrustedOwner: false,
      isAnonymized: false,
      isLockedForSop: false,
      hasActiveBookingOrDebt: false,
    };
    this.users.set(user.id, user);
    const now = new Date().toISOString();
    const map = new Map<ConsentCategory, UserConsentRecord>();
    for (const cat of [
      ConsentCategory.BASIC,
      ConsentCategory.BIOMETRIC,
      ConsentCategory.LOCATION,
      ConsentCategory.MARKETING,
    ]) {
      map.set(cat, {
        id: randomUUID(),
        userId: user.id,
        category: cat,
        granted: false,
        policyVersion: '2026-01',
        updatedAt: now,
      });
    }
    this.consents.set(user.id, map);
    return user;
  }

  refreshSession(refreshToken: string) {
    const record = this.refreshTokens.get(refreshToken);
    if (!record || record.revoked || record.expiresAtMs < Date.now()) {
      throw new UnauthorizedException({
        code: 'INVALID_REFRESH_TOKEN',
        message: 'Refresh token is invalid, expired, or revoked.',
      });
    }

    // Race-safe reuse detection: if an already-rotated token is replayed, revoke entire family!
    if (record.consumed) {
      this.revokeTokenFamily(record.familyId);
      throw new UnauthorizedException({
        code: 'REFRESH_TOKEN_REUSE_DETECTED',
        message: 'Rotated refresh token reuse detected. Session family revoked for security.',
      });
    }

    record.consumed = true;
    const user = this.getUserById(record.userId);
    return this.issueSessionTokens(user, record.familyId);
  }

  logoutSession(refreshToken: string): { revoked: boolean } {
    const record = this.refreshTokens.get(refreshToken);
    if (record) {
      this.revokeTokenFamily(record.familyId);
      return { revoked: true };
    }
    return { revoked: false };
  }

  private revokeTokenFamily(familyId: string): void {
    for (const tokenRec of this.refreshTokens.values()) {
      if (tokenRec.familyId === familyId) {
        tokenRec.revoked = true;
      }
    }
  }

  private issueSessionTokens(user: UserRecord, existingFamilyId?: string) {
    const signingKey = process.env.JWT_SIGNING_KEY ?? 'local_dev_jwt_signing_placeholder_change_me';
    const payload = Buffer.from(
      JSON.stringify({
        sub: user.id,
        roles: user.roles,
        kycLevel: user.kycLevel,
        ownerStatus: user.ownerStatus,
        jti: randomUUID(),
        iat: Math.floor(Date.now() / 1000),
      }),
    ).toString('base64url');
    const sig = createHmac('sha256', signingKey).update(payload).digest('base64url');
    const accessToken = `drivo.${payload}.${sig}`;
    const refreshToken = `rt_${randomUUID()}`;
    const familyId = existingFamilyId ?? randomUUID();

    const refreshDays = this.systemConfigService.getInteger('ttl.refresh_token_days');
    const accessTokenTtlSeconds = this.systemConfigService.getInteger('ttl.access_token_seconds');

    this.refreshTokens.set(refreshToken, {
      token: refreshToken,
      familyId,
      userId: user.id,
      consumed: false,
      revoked: false,
      expiresAtMs: Date.now() + refreshDays * 24 * 3600 * 1000,
    });

    return {
      accessToken,
      refreshToken,
      expiresInSeconds: accessTokenTtlSeconds,
      user: {
        id: user.id,
        roles: user.roles,
        kycLevel: user.kycLevel,
        ownerStatus: user.ownerStatus,
      },
    };
  }

  getConsents(userId: string): UserConsentRecord[] {
    this.getUserById(userId);
    const map = this.consents.get(userId);
    return map ? Array.from(map.values()) : [];
  }

  updateConsents(
    userId: string,
    updates: Array<{ category: ConsentCategory; granted: boolean; policyVersion: string }>,
  ): UserConsentRecord[] {
    this.getUserById(userId);
    let map = this.consents.get(userId);
    if (!map) {
      map = new Map<ConsentCategory, UserConsentRecord>();
      this.consents.set(userId, map);
    }
    const now = new Date().toISOString();
    for (const item of updates) {
      const existing = map.get(item.category);
      const previousGranted = existing ? existing.granted : null;
      map.set(item.category, {
        id: existing?.id ?? randomUUID(),
        userId,
        category: item.category,
        granted: item.granted,
        policyVersion: item.policyVersion,
        updatedAt: now,
      });
      this.consentAudits.push(
        Object.freeze({
          auditId: randomUUID(),
          userId,
          category: item.category,
          previousGranted,
          newGranted: item.granted,
          policyVersion: item.policyVersion,
          changedAt: now,
        }),
      );
    }
    return Array.from(map.values());
  }

  getConsentAuditLogs(userId: string): readonly ConsentAuditRecord[] {
    this.getUserById(userId);
    return this.consentAudits.filter((entry) => entry.userId === userId);
  }

  updatePrimaryBankAccount(
    userId: string,
    input: {
      bankCode: string;
      accountNumber: string;
      accountHolderName: string;
      biometricReauthProof: string;
    },
  ) {
    const user = this.getUserById(userId);
    if (!input.biometricReauthProof || input.biometricReauthProof.trim().length < 4) {
      throw new BadRequestException({
        code: 'BIOMETRIC_REAUTH_REQUIRED',
        message: 'Biometric re-authentication proof is required to change bank account.',
      });
    }

    const normalizedHolder = input.accountHolderName.trim().toUpperCase();
    const normalizedEkycName = user.fullName.trim().toUpperCase();
    const holderMatches = normalizedHolder === normalizedEkycName;
    if (!holderMatches) {
      throw new BadRequestException({
        code: 'BANK_HOLDER_NAME_MISMATCH',
        message: 'Primary bank account holder name must match verified eKYC full name.',
      });
    }

    if (this.hasDuplicateBankAccount(userId, input.accountNumber)) {
      throw new ConflictException({
        code: 'DUPLICATE_BANK_ACCOUNT_FRAUD',
        message: 'This bank account is already linked to another Drivo owner account.',
      });
    }

    const newBlindIndex = this.kmsEncryption.computeBlindIndex(
      input.accountNumber,
      SensitivePiiFieldType.BANK_ACCOUNT_NUMBER,
    );
    const isChange = Boolean(
      user.primaryBankAccountBlindIndex && user.primaryBankAccountBlindIndex !== newBlindIndex,
    );
    const lockHours = this.systemConfigService.getInteger('ttl.bank_change_payout_lock_hours');
    const payoutLockedUntil = isChange
      ? new Date(Date.now() + lockHours * 3600 * 1000).toISOString()
      : user.payoutLockedUntil;

    user.primaryBankCode = input.bankCode.trim().toUpperCase();
    this.setUserBankAccount(user, input.accountNumber);
    user.primaryBankHolderName = normalizedHolder;
    user.payoutLockedUntil = payoutLockedUntil;

    return {
      maskedAccountNumber: user.maskedBankAccount ?? maskBankAccount(input.accountNumber),
      accountHolderMatchedEkyc: holderMatches,
      payoutLockedUntil,
    };
  }

  deleteAccount(userId: string, externalBlockingReason?: string | null) {
    const user = this.getUserById(userId);
    if (user.hasActiveBookingOrDebt || externalBlockingReason) {
      return {
        status: 'BLOCKED_ACTIVE_OBLIGATIONS' as const,
        archivedStatutoryRecords: false,
        blockingReason:
          externalBlockingReason ??
          'Account has active trip, open dispute, or negative reconciliation balance.',
      };
    }

    user.isAnonymized = true;
    user.fullName = 'ANONYMIZED_USER';
    user.phoneNumber = `deleted_${user.id.slice(0, 8)}`;
    return {
      status: 'ANONYMIZED' as const,
      archivedStatutoryRecords: true,
      blockingReason: null,
    };
  }
}
