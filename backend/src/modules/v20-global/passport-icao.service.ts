import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  Optional,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { SensitivePiiFieldType } from '../../common/domain.enums';
import { maskIdentifier } from '../../common/pii-masker.util';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import { KmsFieldEncryptionService } from '../security/kms-field-encryption.service';
import { SystemConfigService } from '../system-config/system-config.service';

export type InternationalLicenseType =
  | 'VN_CONVERTED_LICENSE'
  | 'VIENNA_1968_IDP'
  | 'GENEVA_1949_IDP'
  | 'RAW_FOREIGN_LICENSE_ONLY';

export interface PassportIcaoVerificationRecord {
  verificationId: string;
  userId: string;
  passportMaskedNumber: string;
  passportNumberEncrypted: string;
  passportNumberBlindIndex: string;
  nationalityIso3: string;
  fullName: string;
  icao9303Verified: boolean;
  passiveAuthPassed: boolean;
  livenessScore: number;
  verifiedAt: string;
}

const CHAUFFEUR_REDIRECT_CTA = {
  action: 'BOOK_CHAUFFEUR_SERVICE' as const,
  mobileRoute: '/r/chauffeur',
  webRoute: '/co-tai-xe',
  labelEn: 'Book Chauffeur Service (Yellow-Plate Licensed)',
  labelVi: 'Đặt xe có tài xế (Biển vàng NĐ 158/2024)',
};

@Injectable()
export class PassportIcaoService {
  private readonly verifications = new Map<string, PassportIcaoVerificationRecord>();

  private readonly kmsEncryption: KmsFieldEncryptionService;

  constructor(
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly systemConfigService: SystemConfigService,
    @Optional() kmsEncryption?: KmsFieldEncryptionService,
  ) {
    this.kmsEncryption = kmsEncryption ?? new KmsFieldEncryptionService();
  }

  hasDuplicatePassportNumber(userId: string, passportNumber: string): boolean {
    const candidateIndex = this.kmsEncryption.computeBlindIndex(
      passportNumber,
      SensitivePiiFieldType.PASSPORT_NUMBER,
    );
    for (const rec of this.verifications.values()) {
      if (rec.userId !== userId && rec.passportNumberBlindIndex === candidateIndex) {
        return true;
      }
    }
    return false;
  }

  decryptPassportNumberForJit(userId: string): string | null {
    const rec = this.verifications.get(userId);
    if (!rec) {
      return null;
    }
    return this.kmsEncryption.decryptField(rec.passportNumberEncrypted, {
      fieldType: SensitivePiiFieldType.PASSPORT_NUMBER,
      recordId: rec.verificationId,
    });
  }

  getVerificationByUserId(userId: string): PassportIcaoVerificationRecord | undefined {
    return this.verifications.get(userId);
  }

  verifyPassportIcao9303(
    userId: string,
    input: {
      mrzDocumentNumber: string;
      nationalityIso3: string;
      fullName: string;
      dateOfBirth: string;
      expiryDate: string;
      bacPaceVerified: boolean;
      passiveAuthPassed: boolean;
      livenessScore: number;
      vendorSessionToken: string;
    },
  ): PassportIcaoVerificationRecord {
    if (!this.featureFlagsService.isEnabled('flag_v20_passport_icao9303')) {
      throw new ForbiddenException({
        code: 'PASSPORT_ICAO9303_FLAG_DISABLED',
        message: 'Feature flag flag_v20_passport_icao9303 is currently disabled.',
      });
    }

    if (!input.mrzDocumentNumber || input.mrzDocumentNumber.trim().length < 6) {
      throw new BadRequestException({
        code: 'INVALID_PASSPORT_MRZ',
        message: 'Valid ICAO 9303 MRZ passport document number is required.',
      });
    }
    if (!input.bacPaceVerified || !input.passiveAuthPassed) {
      throw new BadRequestException({
        code: 'ICAO9303_CHIP_AUTH_FAILED',
        message:
          'ICAO 9303 e-Passport NFC chip verification requires both BAC/PACE and Passive Authentication to pass.',
      });
    }
    const minLiveness = this.systemConfigService.getNumber('ekyc.passport_min_liveness_score');
    if (input.livenessScore < minLiveness) {
      throw new BadRequestException({
        code: 'PASSPORT_LIVENESS_TOO_LOW',
        message: `Liveness score (${input.livenessScore}) is below required minimum (${minLiveness}).`,
      });
    }
    if (new Date(input.expiryDate).getTime() <= Date.now()) {
      throw new BadRequestException({
        code: 'PASSPORT_EXPIRED',
        message: 'Passport has expired and cannot be verified.',
      });
    }

    const cleanPassport = input.mrzDocumentNumber.trim().toUpperCase();
    if (this.hasDuplicatePassportNumber(userId, cleanPassport)) {
      throw new ConflictException({
        code: 'DUPLICATE_PASSPORT_NUMBER',
        message: 'This passport document number is already verified on another Drivo account.',
      });
    }

    const verificationId = `icao-${randomUUID().slice(0, 8)}`;
    const passportEnv = this.kmsEncryption.encryptField(cleanPassport, {
      fieldType: SensitivePiiFieldType.PASSPORT_NUMBER,
      recordId: verificationId,
    });

    const record: PassportIcaoVerificationRecord = {
      verificationId,
      userId,
      passportMaskedNumber: maskIdentifier(cleanPassport),
      passportNumberEncrypted: passportEnv.serialized,
      passportNumberBlindIndex: passportEnv.blindIndex,
      nationalityIso3: input.nationalityIso3.trim().toUpperCase(),
      fullName: input.fullName.trim(),
      icao9303Verified: true,
      passiveAuthPassed: true,
      livenessScore: Number(input.livenessScore.toFixed(3)),
      verifiedAt: new Date().toISOString(),
    };
    this.verifications.set(userId, record);
    return record;
  }

  checkInternationalLicense(input: {
    licenseType: InternationalLicenseType;
    homeLicenseValid: boolean;
    issuingCountryIso3?: string;
    licenseExpiresAt: string;
    expectedReturnAt: string;
  }) {
    const expiresMs = new Date(input.licenseExpiresAt).getTime();
    const returnMs = new Date(input.expectedReturnAt).getTime();

    if (expiresMs <= returnMs) {
      return {
        selfDriveEligible: false,
        licenseType: input.licenseType,
        reasonCode: 'INTERNATIONAL_LICENSE_EXPIRED_BEFORE_RETURN',
        explanationEn:
          'Your driving license or International Driving Permit expires on or before the planned vehicle return date. You may book our licensed Yellow-Plate Chauffeur Service instead.',
        explanationVi:
          'Bằng lái xe quốc tế/chuyển đổi hết hạn trước hoặc trùng ngày trả xe dự kiến. Bạn có thể chuyển sang đặt xe có tài xế biển vàng.',
        chauffeurRedirectCta: CHAUFFEUR_REDIRECT_CTA,
      };
    }

    if (input.licenseType === 'VN_CONVERTED_LICENSE') {
      return {
        selfDriveEligible: true,
        licenseType: input.licenseType,
        reasonCode: 'VN_CONVERTED_LICENSE_ELIGIBLE',
        explanationEn:
          'Valid Vietnam-converted driving license verified for self-drive car rental under BR-01.',
        explanationVi:
          'GPLX chuyển đổi hợp lệ tại Việt Nam đủ điều kiện thuê xe tự lái theo quy định BR-01.',
        chauffeurRedirectCta: null,
      };
    }

    if (input.licenseType === 'VIENNA_1968_IDP') {
      if (!input.homeLicenseValid) {
        return {
          selfDriveEligible: false,
          licenseType: input.licenseType,
          reasonCode: 'HOME_LICENSE_REQUIRED_WITH_VIENNA_IDP',
          explanationEn:
            'Under Vietnam law, a 1968 Vienna Convention IDP is ONLY valid when presented together with a valid original national home driving license. Book our Yellow-Plate Chauffeur Service instead.',
          explanationVi:
            'Theo pháp luật Việt Nam, IDP Công ước Viên 1968 CHỈ hợp lệ khi xuất trình kèm GPLX quốc gia gốc còn hiệu lực. Bạn có thể đặt xe có tài xế biển vàng.',
          chauffeurRedirectCta: CHAUFFEUR_REDIRECT_CTA,
        };
      }
      return {
        selfDriveEligible: true,
        licenseType: input.licenseType,
        reasonCode: 'VIENNA_1968_IDP_ELIGIBLE',
        explanationEn:
          '1968 Vienna Convention IDP paired with a valid national home license is legally accepted for self-drive car rental in Vietnam.',
        explanationVi:
          'IDP Công ước Viên 1968 kèm GPLX quốc gia gốc còn hạn hợp lệ để thuê xe ô tô tự lái tại Việt Nam.',
        chauffeurRedirectCta: null,
      };
    }

    if (input.licenseType === 'GENEVA_1949_IDP') {
      return {
        selfDriveEligible: false,
        licenseType: input.licenseType,
        reasonCode: 'GENEVA_1949_IDP_NOT_VALID_IN_VIETNAM',
        explanationEn:
          'Self-drive blocked: Vietnam is a contracting party to the 1968 Vienna Convention ONLY and does NOT recognize 1949 Geneva Convention IDPs (e.g., AAA/Japan/Australia 1949 booklets) for self-drive. Book a licensed Yellow-Plate Chauffeur car immediately instead.',
        explanationVi:
          'Không đủ điều kiện tự lái: Việt Nam chỉ công nhận IDP theo Công ước Viên 1968 và KHÔNG công nhận IDP theo Công ước Geneva 1949. Vui lòng chuyển sang dịch vụ Xe có tài xế biển vàng.',
        chauffeurRedirectCta: CHAUFFEUR_REDIRECT_CTA,
      };
    }

    // RAW_FOREIGN_LICENSE_ONLY
    return {
      selfDriveEligible: false,
      licenseType: input.licenseType,
      reasonCode: 'RAW_FOREIGN_LICENSE_NOT_VALID_IN_VIETNAM',
      explanationEn:
        'Self-drive blocked: A standalone foreign national driving license without a 1968 Vienna Convention IDP or Vietnam-converted license is not legally valid to drive in Vietnam under the 2024 Road Traffic Order & Safety Law. Book a licensed Yellow-Plate Chauffeur car instead.',
      explanationVi:
        'Không đủ điều kiện tự lái: GPLX nước ngoài không có IDP Công ước Viên 1968 hoặc chưa chuyển đổi sang GPLX Việt Nam không được phép điều khiển xe tự lái. Vui lòng đặt Xe có tài xế biển vàng.',
      chauffeurRedirectCta: CHAUFFEUR_REDIRECT_CTA,
    };
  }
}
