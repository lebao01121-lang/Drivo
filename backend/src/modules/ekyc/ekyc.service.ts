import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
  Optional,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import {
  KycLevel,
  LicenseClass,
  OwnerStatus,
  SensitivePiiFieldType,
} from '../../common/domain.enums';
import { maskCccd, maskIdentifier } from '../../common/pii-masker.util';
import { AuthService } from '../auth/auth.service';
import { KmsFieldEncryptionService } from '../security/kms-field-encryption.service';
import { SystemConfigService } from '../system-config/system-config.service';

export interface EkycSessionRecord {
  id: string;
  userId: string;
  vendorSessionToken: string;
  cccdEncrypted: string;
  cccdBlindIndex: string;
  maskedCccd: string;
  nfcChipVerified: boolean;
  hardwareHasNfc: boolean;
  enhancedReviewRequired: boolean;
  vehicleValueCapVnd: number | null;
  duplicateBankFlagged: boolean;
  slaDeadlineAt: string;
  attemptNumber: number;
  firstAttemptSuccess: boolean;
  livenessScore: number;
  vneidSellerVerified: boolean;
  kycLevel: KycLevel;
  reviewStatus: 'PENDING_REVIEW' | 'APPROVED' | 'REJECTED';
  reviewNote: string | null;
  deviceModel: string | null;
  createdAt: string;
}

export interface DriverLicenseState {
  id: string;
  userId: string;
  licenseNumberEncrypted: string;
  licenseNumberBlindIndex: string;
  maskedLicenseNumber: string;
  licenseClass: LicenseClass;
  isAutomaticOnly: boolean;
  issuedAt: string;
  expiresAt: string;
  holderBirthDate: string;
  status: 'PENDING_MANUAL_REVIEW' | 'VERIFIED' | 'REJECTED';
  reviewSlaDeadlineAt: string;
}

export interface WebEkycHandoffRecord {
  sessionId: string;
  userId: string;
  deepLink: string;
  status: 'PENDING_MOBILE_NFC' | 'VERIFIED' | 'EXPIRED';
  expiresAt: string;
}

@Injectable()
export class EkycService {
  private readonly verifications = new Map<string, EkycSessionRecord>();
  private readonly licenses = new Map<string, DriverLicenseState>();
  private readonly webHandoffs = new Map<string, WebEkycHandoffRecord>();

  private readonly kmsEncryption: KmsFieldEncryptionService;

  constructor(
    private readonly authService: AuthService,
    private readonly systemConfigService: SystemConfigService,
    @Optional() kmsEncryption?: KmsFieldEncryptionService,
  ) {
    this.kmsEncryption = kmsEncryption ?? new KmsFieldEncryptionService();
    this.seedDemoRecords();
  }

  private seedDemoRecords(): void {
    const nowMs = Date.now();
    const now = new Date(nowMs).toISOString();
    const slaHours = this.systemConfigService.getInteger('ekyc.gplx_review_sla_hours');
    const slaDeadlineAt = new Date(nowMs + slaHours * 3600 * 1000).toISOString();

    const seedCccd = '079094008912';
    const cccdEnv = this.kmsEncryption.encryptField(seedCccd, {
      fieldType: SensitivePiiFieldType.CCCD_NUMBER,
      recordId: 'ekyc-demo-001',
    });

    this.verifications.set('ekyc-demo-001', {
      id: 'ekyc-demo-001',
      userId: 'user-renter-001',
      vendorSessionToken: 'drivo_sandbox_nfc_ok_seed_001',
      cccdEncrypted: cccdEnv.serialized,
      cccdBlindIndex: cccdEnv.blindIndex,
      maskedCccd: maskCccd(seedCccd),
      nfcChipVerified: true,
      hardwareHasNfc: true,
      enhancedReviewRequired: false,
      vehicleValueCapVnd: null,
      duplicateBankFlagged: false,
      slaDeadlineAt,
      attemptNumber: 1,
      firstAttemptSuccess: true,
      livenessScore: 0.96,
      vneidSellerVerified: false,
      kycLevel: KycLevel.NFC_VERIFIED,
      reviewStatus: 'PENDING_REVIEW',
      reviewNote: null,
      deviceModel: 'Samsung Galaxy A55',
      createdAt: now,
    });

    const renterLicenseNo = '790194001122';
    const renterLicenseEnv = this.kmsEncryption.encryptField(renterLicenseNo, {
      fieldType: SensitivePiiFieldType.GPLX_NUMBER,
      recordId: 'dl-demo-001',
    });
    this.licenses.set('user-renter-001', {
      id: 'dl-demo-001',
      userId: 'user-renter-001',
      licenseNumberEncrypted: renterLicenseEnv.serialized,
      licenseNumberBlindIndex: renterLicenseEnv.blindIndex,
      maskedLicenseNumber: maskIdentifier(renterLicenseNo, 3, 4),
      licenseClass: LicenseClass.B,
      isAutomaticOnly: false,
      issuedAt: '2022-03-10',
      expiresAt: '2032-03-10',
      holderBirthDate: '1994-05-15',
      status: 'VERIFIED',
      reviewSlaDeadlineAt: slaDeadlineAt,
    });

    const driverLicenseNo = '790192008899';
    const driverLicenseEnv = this.kmsEncryption.encryptField(driverLicenseNo, {
      fieldType: SensitivePiiFieldType.GPLX_NUMBER,
      recordId: 'dl-demo-002',
    });
    this.licenses.set('user-driver-002', {
      id: 'dl-demo-002',
      userId: 'user-driver-002',
      licenseNumberEncrypted: driverLicenseEnv.serialized,
      licenseNumberBlindIndex: driverLicenseEnv.blindIndex,
      maskedLicenseNumber: maskIdentifier(driverLicenseNo, 3, 4),
      licenseClass: LicenseClass.B2,
      isAutomaticOnly: false,
      issuedAt: '2020-01-15',
      expiresAt: '2030-01-15',
      holderBirthDate: '1992-08-22',
      status: 'VERIFIED',
      reviewSlaDeadlineAt: slaDeadlineAt,
    });
  }

  hasDuplicateCccd(userId: string, cccdNumber: string): boolean {
    const candidateIndex = this.kmsEncryption.computeBlindIndex(
      cccdNumber,
      SensitivePiiFieldType.CCCD_NUMBER,
    );
    for (const item of this.verifications.values()) {
      if (item.userId !== userId && item.cccdBlindIndex === candidateIndex) {
        return true;
      }
    }
    return false;
  }

  hasDuplicateLicenseNumber(userId: string, licenseNumber: string): boolean {
    const candidateIndex = this.kmsEncryption.computeBlindIndex(
      licenseNumber,
      SensitivePiiFieldType.GPLX_NUMBER,
    );
    for (const lic of this.licenses.values()) {
      if (lic.userId !== userId && lic.licenseNumberBlindIndex === candidateIndex) {
        return true;
      }
    }
    return false;
  }

  decryptCccdForJit(verificationIdOrUserId: string): string | null {
    const rec =
      this.verifications.get(verificationIdOrUserId) ??
      Array.from(this.verifications.values()).find((v) => v.userId === verificationIdOrUserId);
    if (!rec) {
      return null;
    }
    return this.kmsEncryption.decryptField(rec.cccdEncrypted, {
      fieldType: SensitivePiiFieldType.CCCD_NUMBER,
      recordId: rec.id,
    });
  }

  decryptLicenseNumberForJit(userId: string): string | null {
    const lic = this.licenses.get(userId);
    if (!lic) {
      return null;
    }
    return this.kmsEncryption.decryptField(lic.licenseNumberEncrypted, {
      fieldType: SensitivePiiFieldType.GPLX_NUMBER,
      recordId: lic.id,
    });
  }

  verifySession(
    userId: string,
    input: {
      vendorSessionToken: string;
      attemptNumber: number;
      hardwareHasNfc: boolean;
      deviceModel?: string;
      livenessScore?: number;
      chipMaskedId?: string;
      cccdNumber?: string;
    },
  ) {
    if (!input.vendorSessionToken || input.vendorSessionToken.trim().length < 8) {
      throw new BadRequestException({
        code: 'INVALID_VENDOR_SESSION_TOKEN',
        message: 'vendorSessionToken is required and must be issued by eKYC vendor SDK.',
      });
    }

    const minLiveness = this.systemConfigService.getNumber('ekyc.min_liveness_score');
    const slaHours = this.systemConfigService.getInteger('ekyc.gplx_review_sla_hours');
    const nonNfcCapVnd = this.systemConfigService.getInteger('ekyc.non_nfc_vehicle_value_cap_vnd');

    const livenessScore = input.livenessScore ?? 0.94;
    const token = input.vendorSessionToken.trim();
    const tokenRejected =
      token.toLowerCase().includes('fail') || token.toLowerCase().includes('invalid');
    const livenessPassed = livenessScore >= minLiveness && !tokenRejected;

    const fallbackRequired = !input.hardwareHasNfc;
    const enhancedReviewRequired = fallbackRequired;
    const vehicleValueCapVnd = fallbackRequired ? nonNfcCapVnd : null;
    const verified = !fallbackRequired && livenessPassed && !tokenRejected;
    const firstAttemptSuccess = verified && input.attemptNumber === 1;
    const kycLevel = verified ? KycLevel.NFC_VERIFIED : KycLevel.OCR;

    const rawCccd =
      input.cccdNumber?.trim() ||
      (userId === 'user-renter-001'
        ? '079094008912'
        : `07909${String(Math.abs(this.hashStringToInt(userId)) % 10_000_000).padStart(7, '0')}`);

    if (input.cccdNumber && this.hasDuplicateCccd(userId, rawCccd)) {
      throw new ConflictException({
        code: 'DUPLICATE_CCCD_DETECTED',
        message: 'This CCCD identity is already verified on another Drivo account.',
      });
    }

    const nowMs = Date.now();
    const verificationId = randomUUID();
    const cccdEnv = this.kmsEncryption.encryptField(rawCccd, {
      fieldType: SensitivePiiFieldType.CCCD_NUMBER,
      recordId: verificationId,
    });
    const record: EkycSessionRecord = {
      id: verificationId,
      userId,
      vendorSessionToken: token,
      cccdEncrypted: cccdEnv.serialized,
      cccdBlindIndex: cccdEnv.blindIndex,
      maskedCccd: input.chipMaskedId ?? maskCccd(rawCccd),
      nfcChipVerified: verified,
      hardwareHasNfc: input.hardwareHasNfc,
      enhancedReviewRequired,
      vehicleValueCapVnd,
      duplicateBankFlagged: false,
      slaDeadlineAt: new Date(nowMs + slaHours * 3600 * 1000).toISOString(),
      attemptNumber: Math.max(1, Math.round(input.attemptNumber)),
      firstAttemptSuccess,
      livenessScore,
      vneidSellerVerified: false,
      kycLevel,
      reviewStatus: verified || fallbackRequired ? 'PENDING_REVIEW' : 'REJECTED',
      reviewNote: fallbackRequired
        ? 'Thiết bị không có NFC — hậu kiểm tăng cường & áp dụng trần giá trị xe.'
        : null,
      deviceModel: input.deviceModel ?? null,
      createdAt: new Date(nowMs).toISOString(),
    };
    this.verifications.set(record.id, record);

    const user = this.authService.getUserById(userId);
    if (verified) {
      user.kycLevel = KycLevel.NFC_VERIFIED;
    } else if (fallbackRequired && user.kycLevel === KycLevel.NONE) {
      user.kycLevel = KycLevel.OCR;
    }

    return {
      verificationId: record.id,
      verified,
      kycLevel,
      firstAttemptSuccess,
      fallbackRequired,
      enhancedReviewRequired,
      vehicleValueCapVnd,
      fallbackInstruction: fallbackRequired
        ? `Thiết bị không hỗ trợ NFC. Yêu cầu hậu kiểm tăng cường & xác minh trực tiếp tại điểm giao nhận (trần giá trị xe ${nonNfcCapVnd.toLocaleString('vi-VN')}đ).`
        : null,
      livenessPassed,
      maskedCccd: record.maskedCccd,
      serverTimestamp: record.createdAt,
    };
  }

  getMetrics() {
    const sessions = Array.from(this.verifications.values()).filter((item) => item.hardwareHasNfc);
    const totalSessions = sessions.length;
    const firstAttemptSuccessCount = sessions.filter((item) => item.firstAttemptSuccess).length;
    const firstAttemptSuccessRate =
      totalSessions > 0 ? Number((firstAttemptSuccessCount / totalSessions).toFixed(4)) : 0;
    const targetRate = this.systemConfigService.getNumber('ekyc.poc_first_attempt_target_rate');

    return {
      totalSessions,
      firstAttemptSuccessCount,
      firstAttemptSuccessRate,
      targetRate,
      meetsPocTarget: totalSessions > 0 && firstAttemptSuccessRate >= targetRate,
    };
  }

  submitDriverLicense(
    userId: string,
    input: {
      licenseNumber: string;
      licenseClass: LicenseClass;
      isAutomaticOnly: boolean;
      issuedAt: string;
      expiresAt: string;
      holderBirthDate: string;
    },
  ) {
    this.authService.getUserById(userId);
    const cleanLicense = input.licenseNumber.trim();
    if (this.hasDuplicateLicenseNumber(userId, cleanLicense)) {
      throw new ConflictException({
        code: 'DUPLICATE_GPLX_DETECTED',
        message: 'This driver license number is already registered to another Drivo account.',
      });
    }

    const slaHours = this.systemConfigService.getInteger('ekyc.gplx_review_sla_hours');
    const reviewSlaDeadlineAt = new Date(Date.now() + slaHours * 3600 * 1000).toISOString();
    const recordId = randomUUID();
    const licenseEnv = this.kmsEncryption.encryptField(cleanLicense, {
      fieldType: SensitivePiiFieldType.GPLX_NUMBER,
      recordId,
    });

    const record: DriverLicenseState = {
      id: recordId,
      userId,
      licenseNumberEncrypted: licenseEnv.serialized,
      licenseNumberBlindIndex: licenseEnv.blindIndex,
      maskedLicenseNumber: maskIdentifier(cleanLicense, 3, 4),
      licenseClass: input.licenseClass,
      isAutomaticOnly: input.isAutomaticOnly,
      issuedAt: input.issuedAt,
      expiresAt: input.expiresAt,
      holderBirthDate: input.holderBirthDate,
      status: 'PENDING_MANUAL_REVIEW',
      reviewSlaDeadlineAt,
    };
    this.licenses.set(userId, record);

    return {
      id: record.id,
      maskedLicenseNumber: record.maskedLicenseNumber,
      licenseClass: record.licenseClass,
      isAutomaticOnly: record.isAutomaticOnly,
      issuedAt: record.issuedAt,
      expiresAt: record.expiresAt,
      status: record.status,
      reviewSlaDeadlineAt,
    };
  }

  getLicenseByUserId(userId: string): DriverLicenseState | undefined {
    return this.licenses.get(userId);
  }

  verifyVneidSeller(
    userId: string,
    input: {
      vneidSessionToken: string;
      taxId: string;
      bankCode: string;
      bankAccountNumber: string;
      bankAccountHolder: string;
    },
  ) {
    const user = this.authService.getUserById(userId);
    if (!input.vneidSessionToken || input.vneidSessionToken.trim().length < 6) {
      throw new BadRequestException({
        code: 'VNEID_VERIFICATION_REQUIRED',
        message: 'Seller verification via VNeID is mandatory under Law on E-Commerce 122/2025.',
      });
    }
    if (!input.taxId || input.taxId.trim().length < 9) {
      throw new BadRequestException({
        code: 'TAX_ID_REQUIRED',
        message: 'Valid Tax ID / Personal ID is mandatory for ND 117/2025 withholding tax.',
      });
    }

    if (input.bankAccountHolder.trim().toUpperCase() !== user.fullName.trim().toUpperCase()) {
      throw new BadRequestException({
        code: 'BANK_HOLDER_NAME_MISMATCH',
        message: 'Primary bank account holder must match verified eKYC full name.',
      });
    }

    const duplicateBankFlagged = this.authService.hasDuplicateBankAccount(
      userId,
      input.bankAccountNumber,
    );
    const latest = Array.from(this.verifications.values()).find((v) => v.userId === userId);
    if (duplicateBankFlagged) {
      if (latest) {
        latest.duplicateBankFlagged = true;
      }
      throw new ConflictException({
        code: 'DUPLICATE_BANK_ACCOUNT_FRAUD',
        message: 'Duplicate payout bank account detected across owners; onboarding blocked.',
      });
    }

    if (this.authService.hasDuplicateTaxId(userId, input.taxId)) {
      throw new ConflictException({
        code: 'DUPLICATE_TAX_ID_DETECTED',
        message: 'This personal tax ID (MST) is already registered to another Drivo owner.',
      });
    }

    this.authService.setUserTaxId(user, input.taxId);
    user.primaryBankCode = input.bankCode.trim().toUpperCase();
    this.authService.setUserBankAccount(user, input.bankAccountNumber);
    user.primaryBankHolderName = input.bankAccountHolder.trim().toUpperCase();
    user.ownerStatus = OwnerStatus.PENDING_REVIEW;

    if (latest) {
      latest.vneidSellerVerified = true;
    }

    return {
      ownerStatus: user.ownerStatus,
      vneidVerified: true,
      duplicateBankFlagged: false,
    };
  }

  listVerifications(): EkycSessionRecord[] {
    return Array.from(this.verifications.values());
  }

  decideVerification(
    verificationId: string,
    decision: 'APPROVED' | 'REJECTED',
    note?: string,
  ): EkycSessionRecord {
    const rec = this.verifications.get(verificationId);
    if (!rec) {
      throw new NotFoundException({
        code: 'EKYC_NOT_FOUND',
        message: `eKYC verification ${verificationId} not found.`,
      });
    }
    rec.reviewStatus = decision;
    rec.reviewNote = note ?? null;
    const license = this.licenses.get(rec.userId);
    if (license) {
      license.status = decision === 'APPROVED' ? 'VERIFIED' : 'REJECTED';
    }
    return rec;
  }

  createWebHandoffSession(userId: string): WebEkycHandoffRecord {
    const user = this.authService.getUserById(userId);
    const sessionId = randomUUID();
    const handoffMinutes = this.systemConfigService.getInteger('ttl.web_ekyc_handoff_minutes');
    const record: WebEkycHandoffRecord = {
      sessionId,
      userId,
      deepLink: `drivo://ekyc?webSession=${sessionId}`,
      status: user.kycLevel === KycLevel.NFC_VERIFIED ? 'VERIFIED' : 'PENDING_MOBILE_NFC',
      expiresAt: new Date(Date.now() + handoffMinutes * 60 * 1000).toISOString(),
    };
    this.webHandoffs.set(sessionId, record);
    return record;
  }

  private hashStringToInt(value: string): number {
    let hash = 0;
    for (let i = 0; i < value.length; i += 1) {
      hash = (hash * 31 + value.charCodeAt(i)) | 0;
    }
    return hash;
  }

  getWebHandoffSession(sessionId: string): WebEkycHandoffRecord {
    const rec = this.webHandoffs.get(sessionId);
    if (!rec) {
      throw new NotFoundException({
        code: 'WEB_EKYC_HANDOFF_NOT_FOUND',
        message: `Web eKYC handoff session ${sessionId} not found.`,
      });
    }
    const user = this.authService.getUserById(rec.userId);
    if (user.kycLevel === KycLevel.NFC_VERIFIED) {
      rec.status = 'VERIFIED';
    } else if (new Date(rec.expiresAt).getTime() <= Date.now()) {
      rec.status = 'EXPIRED';
    }
    return rec;
  }
}
