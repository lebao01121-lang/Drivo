import { Injectable } from '@nestjs/common';
import {
  KycLevel,
  LicenseClass,
  TransmissionType,
  VehicleSegment,
} from '../../common/domain.enums';
import { SystemConfigService } from '../system-config/system-config.service';

export interface LicenseCheckInput {
  kycLevel: KycLevel;
  licenseClass: LicenseClass | null;
  isAutomaticOnly: boolean;
  licenseIssuedAt: Date | null;
  licenseExpiresAt: Date | null;
  holderBirthDate: Date | null;
  vehicleTransmission: TransmissionType;
  vehicleSeats: number;
  vehicleSegment: VehicleSegment;
  expectedReturnDate: Date;
  evaluationDate?: Date;
}

export interface EligibilityReason {
  code: string;
  message: string;
}

export interface LicenseEligibilityResult {
  eligible: boolean;
  reasons: EligibilityReason[];
}

const MAX_SEATS_BY_CLASS: Record<LicenseClass, number> = {
  // Post-01/01/2025 classes (Law on Road Traffic Order & Safety 2024):
  // B / C1 / C permit passenger cars up to 8 seats excluding driver (9 total)
  [LicenseClass.B]: 9,
  [LicenseClass.C1]: 9,
  [LicenseClass.C]: 9,
  [LicenseClass.D1]: 16,
  [LicenseClass.D2]: 30,
  [LicenseClass.D]: 60,
  // Legacy valid classes mapped in parallel
  [LicenseClass.B1_AT]: 9,
  [LicenseClass.B2]: 9,
  [LicenseClass.LEGACY_C]: 9,
  [LicenseClass.LEGACY_D]: 30,
  [LicenseClass.LEGACY_E]: 60,
};

@Injectable()
export class LicenseEligibilityService {
  constructor(private readonly systemConfigService: SystemConfigService) {}

  evaluate(input: LicenseCheckInput): LicenseEligibilityResult {
    const reasons: EligibilityReason[] = [];
    const evalDate = input.evaluationDate ?? new Date();

    if (input.kycLevel !== KycLevel.NFC_VERIFIED) {
      reasons.push({
        code: 'EKYC_NFC_REQUIRED',
        message: 'Cần hoàn tất eKYC đọc chip NFC CCCD + Liveness trước khi đặt xe.',
      });
    }

    if (
      !input.licenseClass ||
      !input.licenseIssuedAt ||
      !input.licenseExpiresAt ||
      !input.holderBirthDate
    ) {
      reasons.push({
        code: 'DRIVER_LICENSE_MISSING',
        message: 'Chưa có hồ sơ GPLX hợp lệ để kiểm tra điều kiện lái xe.',
      });
      return { eligible: false, reasons };
    }

    // 1. Expiry strictly greater than expected_return_date
    if (input.licenseExpiresAt.getTime() <= input.expectedReturnDate.getTime()) {
      reasons.push({
        code: 'LICENSE_EXPIRED_BEFORE_RETURN',
        message: 'GPLX hết hạn trước hoặc trùng ngày trả xe dự kiến.',
      });
    }

    // 2. Transmission eligibility (Post-2025 B AT-only and Legacy B1_AT block MT)
    if (input.vehicleTransmission === TransmissionType.MT) {
      if (input.licenseClass === LicenseClass.B && input.isAutomaticOnly) {
        reasons.push({
          code: 'LICENSE_B_AT_ONLY_BLOCKS_MT',
          message:
            'GPLX hạng B (hạn chế số tự động) không được điều khiển xe số sàn (MT).',
        });
      } else if (input.licenseClass === LicenseClass.B1_AT) {
        reasons.push({
          code: 'LICENSE_LEGACY_B1_AT_BLOCKS_MT',
          message: 'GPLX hạng B1 (số tự động cũ) không được điều khiển xe số sàn (MT).',
        });
      }
    }

    // 3. Seat capacity check
    const maxSeats = MAX_SEATS_BY_CLASS[input.licenseClass];
    if (input.vehicleSeats > maxSeats) {
      reasons.push({
        code: 'LICENSE_SEAT_LIMIT_EXCEEDED',
        message: `GPLX hạng ${input.licenseClass} chỉ được điều khiển xe tối đa ${maxSeats} chỗ.`,
      });
    }

    // 4. Minimum age & driving tenure by vehicle segment from system_configs
    const segmentKey = input.vehicleSegment === VehicleSegment.LUXURY ? 'luxury' : 'standard';
    const minAgeYears = this.systemConfigService.getInteger(
      `eligibility.${segmentKey}.min_age_years`,
    );
    const minTenureMonths = this.systemConfigService.getInteger(
      `eligibility.${segmentKey}.min_tenure_months`,
    );

    const ageYears = this.calculateFullYears(input.holderBirthDate, evalDate);
    if (ageYears < minAgeYears) {
      reasons.push({
        code: 'DRIVER_MIN_AGE_NOT_MET',
        message: `Phân khúc xe ${input.vehicleSegment} yêu cầu người lái từ ${minAgeYears} tuổi trở lên.`,
      });
    }

    const tenureMonths = this.calculateFullMonths(input.licenseIssuedAt, evalDate);
    if (tenureMonths < minTenureMonths) {
      reasons.push({
        code: 'DRIVER_MIN_TENURE_NOT_MET',
        message: `Phân khúc xe ${input.vehicleSegment} yêu cầu thâm niên GPLX tối thiểu ${minTenureMonths} tháng.`,
      });
    }

    return {
      eligible: reasons.length === 0,
      reasons,
    };
  }

  private calculateFullYears(from: Date, to: Date): number {
    let years = to.getUTCFullYear() - from.getUTCFullYear();
    const monthDiff = to.getUTCMonth() - from.getUTCMonth();
    if (monthDiff < 0 || (monthDiff === 0 && to.getUTCDate() < from.getUTCDate())) {
      years -= 1;
    }
    return years;
  }

  private calculateFullMonths(from: Date, to: Date): number {
    let months =
      (to.getUTCFullYear() - from.getUTCFullYear()) * 12 +
      (to.getUTCMonth() - from.getUTCMonth());
    if (to.getUTCDate() < from.getUTCDate()) {
      months -= 1;
    }
    return months;
  }
}
