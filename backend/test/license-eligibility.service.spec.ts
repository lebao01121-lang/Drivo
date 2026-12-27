import {
  KycLevel,
  LicenseClass,
  TransmissionType,
  VehicleSegment,
} from '../src/common/domain.enums';
import { LicenseEligibilityService } from '../src/modules/ekyc/license-eligibility.service';
import { SystemConfigService } from '../src/modules/system-config/system-config.service';

describe('LicenseEligibilityService (BR-01 Road Traffic Law 2024 & Legacy Mapping)', () => {
  let systemConfig: SystemConfigService;
  let service: LicenseEligibilityService;
  const evalDate = new Date('2026-12-13T00:00:00Z');
  const expectedReturn = new Date('2026-12-20T00:00:00Z');

  beforeEach(() => {
    systemConfig = new SystemConfigService();
    service = new LicenseEligibilityService(systemConfig);
  });

  it('blocks post-2025 Class B with isAutomaticOnly=true on MT vehicles, allows AT', () => {
    const mtResult = service.evaluate({
      kycLevel: KycLevel.NFC_VERIFIED,
      licenseClass: LicenseClass.B,
      isAutomaticOnly: true,
      licenseIssuedAt: new Date('2025-02-01'),
      licenseExpiresAt: new Date('2035-02-01'),
      holderBirthDate: new Date('1995-01-01'),
      vehicleTransmission: TransmissionType.MT,
      vehicleSeats: 5,
      vehicleSegment: VehicleSegment.STANDARD,
      expectedReturnDate: expectedReturn,
      evaluationDate: evalDate,
    });
    expect(mtResult.eligible).toBe(false);
    expect(mtResult.reasons.map((r) => r.code)).toContain('LICENSE_B_AT_ONLY_BLOCKS_MT');

    const atResult = service.evaluate({
      kycLevel: KycLevel.NFC_VERIFIED,
      licenseClass: LicenseClass.B,
      isAutomaticOnly: true,
      licenseIssuedAt: new Date('2025-02-01'),
      licenseExpiresAt: new Date('2035-02-01'),
      holderBirthDate: new Date('1995-01-01'),
      vehicleTransmission: TransmissionType.AT,
      vehicleSeats: 7,
      vehicleSegment: VehicleSegment.STANDARD,
      expectedReturnDate: expectedReturn,
      evaluationDate: evalDate,
    });
    expect(atResult.eligible).toBe(true);
  });

  it('allows post-2025 Class B (full) and C1/C/D1/D2/D on both AT and MT', () => {
    for (const cls of [
      LicenseClass.B,
      LicenseClass.C1,
      LicenseClass.C,
      LicenseClass.D1,
      LicenseClass.D2,
      LicenseClass.D,
    ]) {
      const res = service.evaluate({
        kycLevel: KycLevel.NFC_VERIFIED,
        licenseClass: cls,
        isAutomaticOnly: false,
        licenseIssuedAt: new Date('2024-01-01'),
        licenseExpiresAt: new Date('2034-01-01'),
        holderBirthDate: new Date('1992-06-01'),
        vehicleTransmission: TransmissionType.MT,
        vehicleSeats: 7,
        vehicleSegment: VehicleSegment.STANDARD,
        expectedReturnDate: expectedReturn,
        evaluationDate: evalDate,
      });
      expect(res.eligible).toBe(true);
    }
  });

  it('maps legacy B1_AT (blocks MT, allows AT) and legacy B2 (allows AT & MT)', () => {
    const b1Mt = service.evaluate({
      kycLevel: KycLevel.NFC_VERIFIED,
      licenseClass: LicenseClass.B1_AT,
      isAutomaticOnly: true,
      licenseIssuedAt: new Date('2022-01-01'),
      licenseExpiresAt: new Date('2032-01-01'),
      holderBirthDate: new Date('1990-01-01'),
      vehicleTransmission: TransmissionType.MT,
      vehicleSeats: 5,
      vehicleSegment: VehicleSegment.STANDARD,
      expectedReturnDate: expectedReturn,
      evaluationDate: evalDate,
    });
    expect(b1Mt.eligible).toBe(false);
    expect(b1Mt.reasons.map((r) => r.code)).toContain('LICENSE_LEGACY_B1_AT_BLOCKS_MT');

    const b2Mt = service.evaluate({
      kycLevel: KycLevel.NFC_VERIFIED,
      licenseClass: LicenseClass.B2,
      isAutomaticOnly: false,
      licenseIssuedAt: new Date('2022-01-01'),
      licenseExpiresAt: new Date('2032-01-01'),
      holderBirthDate: new Date('1990-01-01'),
      vehicleTransmission: TransmissionType.MT,
      vehicleSeats: 7,
      vehicleSegment: VehicleSegment.STANDARD,
      expectedReturnDate: expectedReturn,
      evaluationDate: evalDate,
    });
    expect(b2Mt.eligible).toBe(true);
  });

  it('blocks when license expires on/before expectedReturnDate or fails LUXURY age/tenure rules', () => {
    const expired = service.evaluate({
      kycLevel: KycLevel.NFC_VERIFIED,
      licenseClass: LicenseClass.B2,
      isAutomaticOnly: false,
      licenseIssuedAt: new Date('2020-01-01'),
      licenseExpiresAt: new Date('2026-12-20T00:00:00Z'), // equal to expectedReturn -> blocked!
      holderBirthDate: new Date('1990-01-01'),
      vehicleTransmission: TransmissionType.AT,
      vehicleSeats: 5,
      vehicleSegment: VehicleSegment.STANDARD,
      expectedReturnDate: expectedReturn,
      evaluationDate: evalDate,
    });
    expect(expired.eligible).toBe(false);
    expect(expired.reasons.map((r) => r.code)).toContain('LICENSE_EXPIRED_BEFORE_RETURN');

    const youngForLuxury = service.evaluate({
      kycLevel: KycLevel.NFC_VERIFIED,
      licenseClass: LicenseClass.B,
      isAutomaticOnly: false,
      licenseIssuedAt: new Date('2025-06-01'), // only 18 months (< 24m luxury)
      licenseExpiresAt: new Date('2035-06-01'),
      holderBirthDate: new Date('2003-01-01'), // 23 years (< 25y luxury)
      vehicleTransmission: TransmissionType.AT,
      vehicleSeats: 5,
      vehicleSegment: VehicleSegment.LUXURY,
      expectedReturnDate: expectedReturn,
      evaluationDate: evalDate,
    });
    expect(youngForLuxury.eligible).toBe(false);
    expect(youngForLuxury.reasons.map((r) => r.code)).toEqual(
      expect.arrayContaining(['DRIVER_MIN_AGE_NOT_MET', 'DRIVER_MIN_TENURE_NOT_MET']),
    );
  });
});
