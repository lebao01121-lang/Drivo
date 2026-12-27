import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import {
  CityCodeV2,
  FuelType,
  OrganizationRole,
  TransmissionType,
  VatEligibilityModel,
  VehicleOwnershipType,
  VehicleSegment,
} from '../../common/domain.enums';
import { maskLicensePlate } from '../../common/pii-masker.util';
import { SystemConfigService } from '../system-config/system-config.service';

export interface VehicleDocumentState {
  ownershipType: VehicleOwnershipType;
  registrationDocRef: string;
  bankMortgageReceiptRef: string | null;
  bankMortgageExpiresAt: string | null;
  notarizedAuthorizationRef: string | null;
  corporateLicenseRef: string | null;
  inspectionExpiresAt: string;
  tndsInsuranceExpiresAt: string;
  firstPhysicalInspectionPassed: boolean;
}

export interface VehicleMaintenanceState {
  lastServiceOdoKm: number;
  currentOdoKm: number;
  lastServicedAt: string;
}

export interface VehicleState {
  id: string;
  ownerId: string;
  organizationId: string | null;
  cityCode: CityCodeV2;
  title: string;
  districtSlug: string;
  modelSlug: string;
  licensePlate: string;
  transmission: TransmissionType;
  fuelType: FuelType;
  seats: number;
  segment: VehicleSegment;
  batteryCapacityKwh: number | null;
  evRangeKm: number | null;
  evChargingPort: 'CCS2' | 'TYPE2' | 'CHADEMO' | null;
  hasActiveGps: boolean;
  isIotTier2Certified: boolean;
  hasStableTier2Keyless: boolean;
  iotBoxId: string | null;
  isB2bVatReady: boolean;
  vatEligibilityModel: VatEligibilityModel;
  ownerMinFloorVnd: number;
  ownerMaxCeilingVnd: number;
  dynamicPricingAutoAdjust: boolean;
  allowZeroDepositOptIn: boolean;
  customMinDepositVnd: number | null;
  isStaffedFleet: boolean;
  hiddenMinOfferRateVnd: number;
  hiddenAutoAcceptOfferRateVnd: number;
  dailyBaseRateVnd: number;
  weekendDailyRateVnd: number;
  holidayDailyRateVnd: number;
  kmLimitPerDay: number;
  overKmRateVnd: number;
  hourlyLateRateVnd: number;
  exactLatitude: number;
  exactLongitude: number;
  blurredLatitude: number;
  blurredLongitude: number;
  isP2p: boolean;
  deliveryAvailable: boolean;
  calendarHealthScore: number;
  instantBookRequested: boolean;
  approvalStatus: 'PENDING_REVIEW' | 'APPROVED' | 'REJECTED';
  isListed: boolean;
  autoHiddenReason: string | null;
  document: VehicleDocumentState;
  maintenance: VehicleMaintenanceState;
}

export interface CalendarBlockState {
  id: string;
  vehicleId: string;
  createdByUserId: string;
  startAt: string;
  endAt: string;
  reason: 'OFF_PLATFORM_BOOKING' | 'MAINTENANCE' | 'OWNER_USE';
  note: string | null;
}

export interface DamageLogState {
  id: string;
  vehicleId: string;
  bookingId: string | null;
  zoneCode: string;
  description: string;
  evidenceMediaId: string | null;
  repaired: boolean;
  recordedAt: string;
}

export interface OrganizationState {
  id: string;
  name: string;
  ownerUserId: string;
  members: Array<{ userId: string; role: OrganizationRole; canManagePayouts: boolean }>;
}

@Injectable()
export class VehiclesService {
  private readonly vehicles = new Map<string, VehicleState>();
  private readonly calendarBlocks = new Map<string, CalendarBlockState[]>();
  private readonly damageLogs = new Map<string, DamageLogState[]>();
  private readonly organizations = new Map<string, OrganizationState>();

  constructor(private readonly systemConfigService: SystemConfigService) {
    this.seedDemoVehicles();
  }

  private seedDemoVehicles(): void {
    const defaultOrg: OrganizationState = {
      id: 'org-fleet-001',
      name: 'Bãi xe Minh Anh TP.HCM',
      ownerUserId: 'user-owner-001',
      members: [
        { userId: 'user-owner-001', role: OrganizationRole.FLEET_OWNER, canManagePayouts: true },
        { userId: 'user-staff-001', role: OrganizationRole.FLEET_STAFF, canManagePayouts: false },
      ],
    };
    this.organizations.set(defaultOrg.id, defaultOrg);

    const seeded: VehicleState[] = [
      {
        id: 'veh-hcm-001',
        ownerId: 'user-owner-001',
        organizationId: defaultOrg.id,
        cityCode: 'SGN',
        title: 'Mitsubishi Xpander Cross 2024 AT',
        districtSlug: 'quan-1',
        modelSlug: 'mitsubishi-xpander',
        licensePlate: '51K-123.45',
        transmission: TransmissionType.AT,
        fuelType: FuelType.GASOLINE,
        seats: 7,
        segment: VehicleSegment.STANDARD,
        batteryCapacityKwh: null,
        evRangeKm: null,
        evChargingPort: null,
        hasActiveGps: true,
        isIotTier2Certified: true,
        hasStableTier2Keyless: true,
        iotBoxId: 'iot-box-hcm-001',
        isB2bVatReady: false,
        vatEligibilityModel: VatEligibilityModel.PERSONAL_NO_VAT,
        ownerMinFloorVnd: 750000,
        ownerMaxCeilingVnd: 1350000,
        dynamicPricingAutoAdjust: false,
        allowZeroDepositOptIn: true,
        customMinDepositVnd: null,
        isStaffedFleet: true,
        hiddenMinOfferRateVnd: 760000,
        hiddenAutoAcceptOfferRateVnd: 830000,
        dailyBaseRateVnd: 900000,
        weekendDailyRateVnd: 1050000,
        holidayDailyRateVnd: 1350000,
        kmLimitPerDay: 350,
        overKmRateVnd: 4000,
        hourlyLateRateVnd: 120000,
        exactLatitude: 10.7769,
        exactLongitude: 106.7009,
        blurredLatitude: 10.774,
        blurredLongitude: 106.704,
        isP2p: true,
        deliveryAvailable: true,
        calendarHealthScore: 95,
        instantBookRequested: true,
        approvalStatus: 'APPROVED',
        isListed: true,
        autoHiddenReason: null,
        document: {
          ownershipType: VehicleOwnershipType.PERSONAL,
          registrationDocRef: 's3://drivo-docs/veh-hcm-001-reg.pdf',
          bankMortgageReceiptRef: null,
          bankMortgageExpiresAt: null,
          notarizedAuthorizationRef: null,
          corporateLicenseRef: null,
          inspectionExpiresAt: '2027-06-30',
          tndsInsuranceExpiresAt: '2027-06-30',
          firstPhysicalInspectionPassed: true,
        },
        maintenance: {
          lastServiceOdoKm: 15000,
          currentOdoKm: 18200,
          lastServicedAt: '2026-09-15',
        },
      },
      {
        id: 'veh-hcm-002',
        ownerId: 'user-owner-001',
        organizationId: defaultOrg.id,
        cityCode: 'SGN',
        title: 'VinFast VF 8 Eco 2025 EV',
        districtSlug: 'quan-7',
        modelSlug: 'vinfast-vf-8',
        licensePlate: '51K-888.99',
        transmission: TransmissionType.AT,
        fuelType: FuelType.EV,
        seats: 5,
        segment: VehicleSegment.STANDARD,
        batteryCapacityKwh: 87.7,
        evRangeKm: 471,
        evChargingPort: 'CCS2',
        hasActiveGps: true,
        isIotTier2Certified: true,
        hasStableTier2Keyless: true,
        iotBoxId: 'iot-box-hcm-002',
        isB2bVatReady: true,
        vatEligibilityModel: VatEligibilityModel.HOUSEHOLD_BUSINESS_VAT,
        ownerMinFloorVnd: 960000,
        ownerMaxCeilingVnd: 1800000,
        dynamicPricingAutoAdjust: true,
        allowZeroDepositOptIn: false,
        customMinDepositVnd: null,
        isStaffedFleet: true,
        hiddenMinOfferRateVnd: 1000000,
        hiddenAutoAcceptOfferRateVnd: 1120000,
        dailyBaseRateVnd: 1200000,
        weekendDailyRateVnd: 1350000,
        holidayDailyRateVnd: 1700000,
        kmLimitPerDay: 400,
        overKmRateVnd: 4000,
        hourlyLateRateVnd: 150000,
        exactLatitude: 10.7316,
        exactLongitude: 106.7218,
        blurredLatitude: 10.735,
        blurredLongitude: 106.718,
        isP2p: true,
        deliveryAvailable: true,
        calendarHealthScore: 92,
        instantBookRequested: true,
        approvalStatus: 'APPROVED',
        isListed: true,
        autoHiddenReason: null,
        document: {
          ownershipType: VehicleOwnershipType.MORTGAGED,
          registrationDocRef: 's3://drivo-docs/veh-hcm-002-reg.pdf',
          bankMortgageReceiptRef: 's3://drivo-docs/veh-hcm-002-mortgage.pdf',
          bankMortgageExpiresAt: '2027-03-31',
          notarizedAuthorizationRef: null,
          corporateLicenseRef: null,
          inspectionExpiresAt: '2027-08-15',
          tndsInsuranceExpiresAt: '2027-08-15',
          firstPhysicalInspectionPassed: true,
        },
        maintenance: {
          lastServiceOdoKm: 10000,
          currentOdoKm: 10500,
          lastServicedAt: '2026-10-01',
        },
      },
      {
        id: 'veh-hcm-003',
        ownerId: 'user-owner-001',
        organizationId: null,
        cityCode: 'SGN',
        title: 'Toyota Vios E 2023 MT',
        districtSlug: 'binh-thanh',
        modelSlug: 'toyota-veloz',
        licensePlate: '51G-456.78',
        transmission: TransmissionType.MT,
        fuelType: FuelType.GASOLINE,
        seats: 5,
        segment: VehicleSegment.STANDARD,
        batteryCapacityKwh: null,
        evRangeKm: null,
        evChargingPort: null,
        hasActiveGps: false,
        isIotTier2Certified: false,
        hasStableTier2Keyless: false,
        iotBoxId: null,
        isB2bVatReady: false,
        vatEligibilityModel: VatEligibilityModel.PERSONAL_NO_VAT,
        ownerMinFloorVnd: 580000,
        ownerMaxCeilingVnd: 1050000,
        dynamicPricingAutoAdjust: false,
        allowZeroDepositOptIn: false,
        customMinDepositVnd: null,
        isStaffedFleet: false,
        hiddenMinOfferRateVnd: 600000,
        hiddenAutoAcceptOfferRateVnd: 650000,
        dailyBaseRateVnd: 700000,
        weekendDailyRateVnd: 800000,
        holidayDailyRateVnd: 1000000,
        kmLimitPerDay: 350,
        overKmRateVnd: 3000,
        hourlyLateRateVnd: 100000,
        exactLatitude: 10.8038,
        exactLongitude: 106.7147,
        blurredLatitude: 10.801,
        blurredLongitude: 106.711,
        isP2p: true,
        deliveryAvailable: false,
        calendarHealthScore: 78,
        instantBookRequested: true,
        approvalStatus: 'APPROVED',
        isListed: true,
        autoHiddenReason: null,
        document: {
          ownershipType: VehicleOwnershipType.AUTHORIZED,
          registrationDocRef: 's3://drivo-docs/veh-hcm-003-reg.pdf',
          bankMortgageReceiptRef: null,
          bankMortgageExpiresAt: null,
          notarizedAuthorizationRef: 's3://drivo-docs/veh-hcm-003-auth.pdf',
          corporateLicenseRef: null,
          inspectionExpiresAt: '2027-05-01',
          tndsInsuranceExpiresAt: '2027-05-01',
          firstPhysicalInspectionPassed: true,
        },
        maintenance: {
          lastServiceOdoKm: 20000,
          currentOdoKm: 25500,
          lastServicedAt: '2026-04-01',
        },
      },
      {
        id: 'veh-hcm-004',
        ownerId: 'user-owner-001',
        organizationId: defaultOrg.id,
        cityCode: 'SGN',
        title: 'Mercedes-Benz C200 Avantgarde 2024',
        districtSlug: 'thu-duc',
        modelSlug: 'mazda-cx-5',
        licensePlate: '51K-999.01',
        transmission: TransmissionType.AT,
        fuelType: FuelType.GASOLINE,
        seats: 5,
        segment: VehicleSegment.LUXURY,
        batteryCapacityKwh: null,
        evRangeKm: null,
        evChargingPort: null,
        hasActiveGps: true,
        isIotTier2Certified: true,
        hasStableTier2Keyless: true,
        iotBoxId: 'iot-box-hcm-004',
        isB2bVatReady: true,
        vatEligibilityModel: VatEligibilityModel.LEGAL_ENTITY_FLEET,
        ownerMinFloorVnd: 1950000,
        ownerMaxCeilingVnd: 3600000,
        dynamicPricingAutoAdjust: false,
        allowZeroDepositOptIn: false,
        customMinDepositVnd: null,
        isStaffedFleet: true,
        hiddenMinOfferRateVnd: 2000000,
        hiddenAutoAcceptOfferRateVnd: 2250000,
        dailyBaseRateVnd: 2400000,
        weekendDailyRateVnd: 2700000,
        holidayDailyRateVnd: 3500000,
        kmLimitPerDay: 300,
        overKmRateVnd: 5000,
        hourlyLateRateVnd: 150000,
        exactLatitude: 10.7872,
        exactLongitude: 106.7498,
        blurredLatitude: 10.785,
        blurredLongitude: 106.746,
        isP2p: false,
        deliveryAvailable: true,
        calendarHealthScore: 96,
        instantBookRequested: true,
        approvalStatus: 'PENDING_REVIEW',
        isListed: true,
        autoHiddenReason: null,
        document: {
          ownershipType: VehicleOwnershipType.CORPORATE,
          registrationDocRef: 's3://drivo-docs/veh-hcm-004-reg.pdf',
          bankMortgageReceiptRef: null,
          bankMortgageExpiresAt: null,
          notarizedAuthorizationRef: null,
          corporateLicenseRef: 's3://drivo-docs/veh-hcm-004-corp.pdf',
          inspectionExpiresAt: '2027-09-01',
          tndsInsuranceExpiresAt: '2027-09-01',
          firstPhysicalInspectionPassed: false,
        },
        maintenance: {
          lastServiceOdoKm: 5000,
          currentOdoKm: 6200,
          lastServicedAt: '2026-10-15',
        },
      },
      {
        id: 'veh-han-001',
        ownerId: 'user-owner-001',
        organizationId: defaultOrg.id,
        cityCode: 'HAN',
        title: 'VinFast VF 7 Plus 2025 EV (Hà Nội)',
        districtSlug: 'cau-giay',
        modelSlug: 'vinfast-vf-8',
        licensePlate: '30K-668.88',
        transmission: TransmissionType.AT,
        fuelType: FuelType.EV,
        seats: 5,
        segment: VehicleSegment.STANDARD,
        batteryCapacityKwh: 75.3,
        evRangeKm: 431,
        evChargingPort: 'CCS2',
        hasActiveGps: true,
        isIotTier2Certified: true,
        hasStableTier2Keyless: true,
        iotBoxId: 'iot-box-han-001',
        isB2bVatReady: true,
        vatEligibilityModel: VatEligibilityModel.APPROVED_RESELLER_MODEL,
        ownerMinFloorVnd: 900000,
        ownerMaxCeilingVnd: 1650000,
        dynamicPricingAutoAdjust: true,
        allowZeroDepositOptIn: true,
        customMinDepositVnd: null,
        isStaffedFleet: true,
        hiddenMinOfferRateVnd: 920000,
        hiddenAutoAcceptOfferRateVnd: 1020000,
        dailyBaseRateVnd: 1100000,
        weekendDailyRateVnd: 1250000,
        holidayDailyRateVnd: 1600000,
        kmLimitPerDay: 350,
        overKmRateVnd: 4000,
        hourlyLateRateVnd: 140000,
        exactLatitude: 21.0285,
        exactLongitude: 105.8542,
        blurredLatitude: 21.031,
        blurredLongitude: 105.851,
        isP2p: true,
        deliveryAvailable: true,
        calendarHealthScore: 94,
        instantBookRequested: true,
        approvalStatus: 'APPROVED',
        isListed: true,
        autoHiddenReason: null,
        document: {
          ownershipType: VehicleOwnershipType.PERSONAL,
          registrationDocRef: 's3://drivo-docs/veh-han-001-reg.pdf',
          bankMortgageReceiptRef: null,
          bankMortgageExpiresAt: null,
          notarizedAuthorizationRef: null,
          corporateLicenseRef: null,
          inspectionExpiresAt: '2027-10-01',
          tndsInsuranceExpiresAt: '2027-10-01',
          firstPhysicalInspectionPassed: true,
        },
        maintenance: {
          lastServiceOdoKm: 8000,
          currentOdoKm: 9100,
          lastServicedAt: '2026-11-01',
        },
      },
      {
        id: 'veh-dad-001',
        ownerId: 'user-owner-001',
        organizationId: defaultOrg.id,
        cityCode: 'DAD',
        title: 'Hyundai Tucson 2025 AT (Đà Nẵng)',
        districtSlug: 'hai-chau',
        modelSlug: 'mazda-cx-5',
        licensePlate: '43A-556.78',
        transmission: TransmissionType.AT,
        fuelType: FuelType.GASOLINE,
        seats: 5,
        segment: VehicleSegment.STANDARD,
        batteryCapacityKwh: null,
        evRangeKm: null,
        evChargingPort: null,
        hasActiveGps: true,
        isIotTier2Certified: true,
        hasStableTier2Keyless: true,
        iotBoxId: 'iot-box-dad-001',
        isB2bVatReady: true,
        vatEligibilityModel: VatEligibilityModel.LEGAL_ENTITY_FLEET,
        ownerMinFloorVnd: 800000,
        ownerMaxCeilingVnd: 1500000,
        dynamicPricingAutoAdjust: true,
        allowZeroDepositOptIn: true,
        customMinDepositVnd: null,
        isStaffedFleet: true,
        hiddenMinOfferRateVnd: 820000,
        hiddenAutoAcceptOfferRateVnd: 920000,
        dailyBaseRateVnd: 1000000,
        weekendDailyRateVnd: 1150000,
        holidayDailyRateVnd: 1450000,
        kmLimitPerDay: 350,
        overKmRateVnd: 4000,
        hourlyLateRateVnd: 120000,
        exactLatitude: 16.0544,
        exactLongitude: 108.2022,
        blurredLatitude: 16.057,
        blurredLongitude: 108.199,
        isP2p: false,
        deliveryAvailable: true,
        calendarHealthScore: 95,
        instantBookRequested: true,
        approvalStatus: 'APPROVED',
        isListed: true,
        autoHiddenReason: null,
        document: {
          ownershipType: VehicleOwnershipType.CORPORATE,
          registrationDocRef: 's3://drivo-docs/veh-dad-001-reg.pdf',
          bankMortgageReceiptRef: null,
          bankMortgageExpiresAt: null,
          notarizedAuthorizationRef: null,
          corporateLicenseRef: 's3://drivo-docs/veh-dad-001-corp.pdf',
          inspectionExpiresAt: '2027-11-01',
          tndsInsuranceExpiresAt: '2027-11-01',
          firstPhysicalInspectionPassed: true,
        },
        maintenance: {
          lastServiceOdoKm: 6000,
          currentOdoKm: 7200,
          lastServicedAt: '2026-10-20',
        },
      },
      {
        id: 'veh-cxr-001',
        ownerId: 'user-owner-001',
        organizationId: defaultOrg.id,
        cityCode: 'CXR',
        title: 'Toyota Veloz Cross 2024 AT (Nha Trang)',
        districtSlug: 'loc-tho',
        modelSlug: 'toyota-veloz',
        licensePlate: '79A-882.19',
        transmission: TransmissionType.AT,
        fuelType: FuelType.GASOLINE,
        seats: 7,
        segment: VehicleSegment.STANDARD,
        batteryCapacityKwh: null,
        evRangeKm: null,
        evChargingPort: null,
        hasActiveGps: true,
        isIotTier2Certified: true,
        hasStableTier2Keyless: false,
        iotBoxId: 'iot-box-cxr-001',
        isB2bVatReady: true,
        vatEligibilityModel: VatEligibilityModel.HOUSEHOLD_BUSINESS_VAT,
        ownerMinFloorVnd: 720000,
        ownerMaxCeilingVnd: 1350000,
        dynamicPricingAutoAdjust: false,
        allowZeroDepositOptIn: false,
        customMinDepositVnd: null,
        isStaffedFleet: true,
        hiddenMinOfferRateVnd: 750000,
        hiddenAutoAcceptOfferRateVnd: 840000,
        dailyBaseRateVnd: 900000,
        weekendDailyRateVnd: 1050000,
        holidayDailyRateVnd: 1350000,
        kmLimitPerDay: 350,
        overKmRateVnd: 4000,
        hourlyLateRateVnd: 120000,
        exactLatitude: 12.2388,
        exactLongitude: 109.1967,
        blurredLatitude: 12.241,
        blurredLongitude: 109.193,
        isP2p: true,
        deliveryAvailable: true,
        calendarHealthScore: 91,
        instantBookRequested: true,
        approvalStatus: 'APPROVED',
        isListed: true,
        autoHiddenReason: null,
        document: {
          ownershipType: VehicleOwnershipType.PERSONAL,
          registrationDocRef: 's3://drivo-docs/veh-cxr-001-reg.pdf',
          bankMortgageReceiptRef: null,
          bankMortgageExpiresAt: null,
          notarizedAuthorizationRef: null,
          corporateLicenseRef: null,
          inspectionExpiresAt: '2027-09-15',
          tndsInsuranceExpiresAt: '2027-09-15',
          firstPhysicalInspectionPassed: true,
        },
        maintenance: {
          lastServiceOdoKm: 12000,
          currentOdoKm: 13100,
          lastServicedAt: '2026-10-05',
        },
      },
      {
        id: 'veh-pqc-001',
        ownerId: 'user-owner-001',
        organizationId: defaultOrg.id,
        cityCode: 'PQC',
        title: 'VinFast VF 6 Plus 2025 EV (Phú Quốc)',
        districtSlug: 'duong-dong',
        modelSlug: 'vinfast-vf-8',
        licensePlate: '68A-779.05',
        transmission: TransmissionType.AT,
        fuelType: FuelType.EV,
        seats: 5,
        segment: VehicleSegment.STANDARD,
        batteryCapacityKwh: 59.6,
        evRangeKm: 381,
        evChargingPort: 'CCS2',
        hasActiveGps: true,
        isIotTier2Certified: true,
        hasStableTier2Keyless: true,
        iotBoxId: 'iot-box-pqc-001',
        isB2bVatReady: true,
        vatEligibilityModel: VatEligibilityModel.APPROVED_RESELLER_MODEL,
        ownerMinFloorVnd: 880000,
        ownerMaxCeilingVnd: 1650000,
        dynamicPricingAutoAdjust: true,
        allowZeroDepositOptIn: true,
        customMinDepositVnd: null,
        isStaffedFleet: true,
        hiddenMinOfferRateVnd: 920000,
        hiddenAutoAcceptOfferRateVnd: 1020000,
        dailyBaseRateVnd: 1100000,
        weekendDailyRateVnd: 1250000,
        holidayDailyRateVnd: 1600000,
        kmLimitPerDay: 350,
        overKmRateVnd: 4000,
        hourlyLateRateVnd: 140000,
        exactLatitude: 10.2194,
        exactLongitude: 103.9597,
        blurredLatitude: 10.222,
        blurredLongitude: 103.956,
        isP2p: false,
        deliveryAvailable: true,
        calendarHealthScore: 93,
        instantBookRequested: true,
        approvalStatus: 'APPROVED',
        isListed: true,
        autoHiddenReason: null,
        document: {
          ownershipType: VehicleOwnershipType.CORPORATE,
          registrationDocRef: 's3://drivo-docs/veh-pqc-001-reg.pdf',
          bankMortgageReceiptRef: null,
          bankMortgageExpiresAt: null,
          notarizedAuthorizationRef: null,
          corporateLicenseRef: 's3://drivo-docs/veh-pqc-001-corp.pdf',
          inspectionExpiresAt: '2027-11-30',
          tndsInsuranceExpiresAt: '2027-11-30',
          firstPhysicalInspectionPassed: true,
        },
        maintenance: {
          lastServiceOdoKm: 4000,
          currentOdoKm: 4800,
          lastServicedAt: '2026-11-10',
        },
      },
    ];

    for (const vehicle of seeded) {
      this.vehicles.set(vehicle.id, vehicle);
    }
  }

  getVehicleById(vehicleId: string): VehicleState {
    const vehicle = this.vehicles.get(vehicleId);
    if (!vehicle) {
      throw new NotFoundException({
        code: 'VEHICLE_NOT_FOUND',
        message: `Vehicle ${vehicleId} not found.`,
      });
    }
    return vehicle;
  }

  listAllVehicles(): VehicleState[] {
    return Array.from(this.vehicles.values());
  }

  createVehicle(
    ownerId: string,
    input: {
      title: string;
      licensePlate: string;
      transmission: TransmissionType;
      fuelType: FuelType;
      seats: number;
      segment: VehicleSegment;
      batteryCapacityKwh?: number | null;
      dailyBaseRateVnd: number;
      exactLatitude: number;
      exactLongitude: number;
      ownershipType: VehicleOwnershipType;
      registrationDocRef: string;
      bankMortgageReceiptRef?: string | null;
      bankMortgageExpiresAt?: string | null;
      notarizedAuthorizationRef?: string | null;
      corporateLicenseRef?: string | null;
      inspectionExpiresAt: string;
      tndsInsuranceExpiresAt: string;
      districtSlug?: string;
      modelSlug?: string;
    },
  ): VehicleState {
    if (
      input.ownershipType === VehicleOwnershipType.MORTGAGED &&
      (!input.bankMortgageReceiptRef || !input.bankMortgageExpiresAt)
    ) {
      throw new BadRequestException({
        code: 'MORTGAGE_RECEIPT_REQUIRED',
        message: 'Mortgaged vehicles require a valid bank mortgage receipt and expiry date.',
      });
    }
    if (
      input.ownershipType === VehicleOwnershipType.AUTHORIZED &&
      !input.notarizedAuthorizationRef
    ) {
      throw new BadRequestException({
        code: 'NOTARIZED_AUTHORIZATION_REQUIRED',
        message: 'Authorized non-owner vehicles require a notarized authorization contract.',
      });
    }
    if (input.ownershipType === VehicleOwnershipType.CORPORATE && !input.corporateLicenseRef) {
      throw new BadRequestException({
        code: 'CORPORATE_LICENSE_REQUIRED',
        message: 'Corporate vehicles require company registration/authorization documentation.',
      });
    }

    const baseRate = Math.round(input.dailyBaseRateVnd);
    const holidayCapMult = this.systemConfigService.getNumber(
      'pricing.holiday_surge_cap_multiplier',
    );
    const vehicle: VehicleState = {
      id: randomUUID(),
      ownerId,
      organizationId: null,
      cityCode: 'SGN',
      title: input.title.trim(),
      districtSlug: input.districtSlug ?? 'quan-1',
      modelSlug: input.modelSlug ?? 'mitsubishi-xpander',
      licensePlate: input.licensePlate.trim().toUpperCase(),
      transmission: input.transmission,
      fuelType: input.fuelType,
      seats: input.seats,
      segment: input.segment,
      batteryCapacityKwh: input.batteryCapacityKwh ?? null,
      evRangeKm: input.fuelType === FuelType.EV ? 400 : null,
      evChargingPort: input.fuelType === FuelType.EV ? 'CCS2' : null,
      hasActiveGps: false,
      isIotTier2Certified: false,
      hasStableTier2Keyless: false,
      iotBoxId: null,
      isB2bVatReady: input.ownershipType === VehicleOwnershipType.CORPORATE,
      vatEligibilityModel:
        input.ownershipType === VehicleOwnershipType.CORPORATE
          ? VatEligibilityModel.LEGAL_ENTITY_FLEET
          : VatEligibilityModel.PERSONAL_NO_VAT,
      ownerMinFloorVnd: Math.round(
        baseRate * this.systemConfigService.getNumber('dynamic_pricing.min_floor_ratio_default'),
      ),
      ownerMaxCeilingVnd: Math.round(
        baseRate * this.systemConfigService.getNumber('dynamic_pricing.max_ceiling_ratio_default'),
      ),
      dynamicPricingAutoAdjust: false,
      allowZeroDepositOptIn: false,
      customMinDepositVnd: null,
      isStaffedFleet: false,
      hiddenMinOfferRateVnd: Math.round(
        baseRate * this.systemConfigService.getNumber('offer.default_min_rate_ratio'),
      ),
      hiddenAutoAcceptOfferRateVnd: Math.round(
        baseRate * this.systemConfigService.getNumber('offer.default_auto_accept_ratio'),
      ),
      dailyBaseRateVnd: baseRate,
      weekendDailyRateVnd: Math.round(
        baseRate * this.systemConfigService.getNumber('pricing.weekend_default_multiplier'),
      ),
      holidayDailyRateVnd: Math.round(baseRate * holidayCapMult),
      kmLimitPerDay: this.systemConfigService.getInteger('surcharge.km_limit_per_day_default'),
      overKmRateVnd: this.systemConfigService.getInteger('surcharge.over_km_rate_cap_vnd'),
      hourlyLateRateVnd: this.systemConfigService.getInteger('surcharge.late_hourly_cap_vnd'),
      exactLatitude: input.exactLatitude,
      exactLongitude: input.exactLongitude,
      blurredLatitude: Number((input.exactLatitude + 0.003).toFixed(4)),
      blurredLongitude: Number((input.exactLongitude - 0.003).toFixed(4)),
      isP2p: input.ownershipType !== VehicleOwnershipType.CORPORATE,
      deliveryAvailable: true,
      calendarHealthScore: 100,
      instantBookRequested: false,
      approvalStatus: 'PENDING_REVIEW',
      isListed: false,
      autoHiddenReason: null,
      document: {
        ownershipType: input.ownershipType,
        registrationDocRef: input.registrationDocRef,
        bankMortgageReceiptRef: input.bankMortgageReceiptRef ?? null,
        bankMortgageExpiresAt: input.bankMortgageExpiresAt ?? null,
        notarizedAuthorizationRef: input.notarizedAuthorizationRef ?? null,
        corporateLicenseRef: input.corporateLicenseRef ?? null,
        inspectionExpiresAt: input.inspectionExpiresAt,
        tndsInsuranceExpiresAt: input.tndsInsuranceExpiresAt,
        firstPhysicalInspectionPassed: false,
      },
      maintenance: {
        lastServiceOdoKm: 0,
        currentOdoKm: 0,
        lastServicedAt: new Date().toISOString().slice(0, 10),
      },
    };
    this.vehicles.set(vehicle.id, vehicle);
    return vehicle;
  }

  isInstantBookEligible(vehicle: VehicleState): boolean {
    const minScore = this.systemConfigService.getNumber('calendar.instant_book_min_health_score');
    return vehicle.instantBookRequested && vehicle.calendarHealthScore >= minScore;
  }

  assertFleetPermission(
    actorUserId: string,
    vehicleId: string,
    permission: 'CALENDAR' | 'HANDOVER' | 'PRICING' | 'FINANCE',
  ): void {
    const vehicle = this.getVehicleById(vehicleId);
    if (vehicle.ownerId === actorUserId) {
      return;
    }
    if (vehicle.organizationId) {
      const org = this.organizations.get(vehicle.organizationId);
      const member = org?.members.find((m) => m.userId === actorUserId);
      if (member) {
        if (member.role === OrganizationRole.FLEET_OWNER) {
          return;
        }
        if (
          member.role === OrganizationRole.FLEET_STAFF &&
          (permission === 'CALENDAR' || permission === 'HANDOVER')
        ) {
          return;
        }
        throw new ForbiddenException({
          code: 'FLEET_STAFF_FORBIDDEN',
          message: `FLEET_STAFF cannot access ${permission}; restricted to calendar and handover only.`,
        });
      }
    }
    throw new ForbiddenException({
      code: 'VEHICLE_ACCESS_FORBIDDEN',
      message: 'User does not have permission for this vehicle.',
    });
  }

  updatePricingPresets(
    vehicleId: string,
    actorUserId: string,
    input: {
      weekdayDailyRateVnd: number;
      weekendDailyRateVnd: number;
      holidayDailyRateVnd: number;
    },
  ) {
    this.assertFleetPermission(actorUserId, vehicleId, 'PRICING');
    const vehicle = this.getVehicleById(vehicleId);
    const capMult = this.systemConfigService.getNumber('pricing.holiday_surge_cap_multiplier');
    const weekday = Math.round(input.weekdayDailyRateVnd);
    const holidayCapVnd = Math.round(weekday * capMult);

    if (Math.round(input.holidayDailyRateVnd) > holidayCapVnd) {
      throw new BadRequestException({
        code: 'HOLIDAY_RATE_EXCEEDS_CAP',
        message: `Holiday rate cannot exceed ${capMult}x weekday rate (${holidayCapVnd} VND).`,
      });
    }

    vehicle.dailyBaseRateVnd = weekday;
    vehicle.weekendDailyRateVnd = Math.round(input.weekendDailyRateVnd);
    vehicle.holidayDailyRateVnd = Math.round(input.holidayDailyRateVnd);

    return {
      vehicleId: vehicle.id,
      weekdayDailyRateVnd: vehicle.dailyBaseRateVnd,
      weekendDailyRateVnd: vehicle.weekendDailyRateVnd,
      holidayDailyRateVnd: vehicle.holidayDailyRateVnd,
      holidayCapVnd,
    };
  }

  evaluateDocumentCompliance(vehicleId: string, asOfDate: Date = new Date()): VehicleState {
    const vehicle = this.getVehicleById(vehicleId);
    const reasons: string[] = [];

    if (new Date(vehicle.document.inspectionExpiresAt).getTime() <= asOfDate.getTime()) {
      reasons.push('Đăng kiểm phương tiện đã hết hạn');
    }
    if (new Date(vehicle.document.tndsInsuranceExpiresAt).getTime() <= asOfDate.getTime()) {
      reasons.push('Bảo hiểm TNDS bắt buộc đã hết hạn');
    }
    if (
      vehicle.document.ownershipType === VehicleOwnershipType.MORTGAGED &&
      vehicle.document.bankMortgageExpiresAt &&
      new Date(vehicle.document.bankMortgageExpiresAt).getTime() <= asOfDate.getTime()
    ) {
      reasons.push('Giấy biên nhận thế chấp ngân hàng đã hết hạn');
    }

    if (reasons.length > 0) {
      vehicle.isListed = false;
      vehicle.autoHiddenReason = reasons.join('; ');
    } else {
      vehicle.autoHiddenReason = null;
    }

    return vehicle;
  }

  runDocumentExpiryScan(asOfDate: Date = new Date()) {
    const reminderBuckets = [30, 15, 7];
    const autoHiddenVehicleIds: string[] = [];
    const remindersEmitted: Array<{
      vehicleId: string;
      documentType: 'INSPECTION' | 'TNDS_INSURANCE' | 'BANK_MORTGAGE';
      daysRemaining: number;
    }> = [];

    for (const vehicle of this.vehicles.values()) {
      this.evaluateDocumentCompliance(vehicle.id, asOfDate);
      if (vehicle.autoHiddenReason) {
        autoHiddenVehicleIds.push(vehicle.id);
      }

      const docs: Array<{
        type: 'INSPECTION' | 'TNDS_INSURANCE' | 'BANK_MORTGAGE';
        dateStr: string | null;
      }> = [
        { type: 'INSPECTION', dateStr: vehicle.document.inspectionExpiresAt },
        { type: 'TNDS_INSURANCE', dateStr: vehicle.document.tndsInsuranceExpiresAt },
        { type: 'BANK_MORTGAGE', dateStr: vehicle.document.bankMortgageExpiresAt },
      ];

      for (const doc of docs) {
        if (!doc.dateStr) continue;
        const diffDays = Math.ceil(
          (new Date(doc.dateStr).getTime() - asOfDate.getTime()) / (24 * 3600 * 1000),
        );
        if (diffDays > 0 && reminderBuckets.some((bucket) => diffDays <= bucket)) {
          remindersEmitted.push({
            vehicleId: vehicle.id,
            documentType: doc.type,
            daysRemaining: diffDays,
          });
        }
      }
    }

    return {
      scannedCount: this.vehicles.size,
      autoHiddenVehicleIds,
      remindersEmitted,
    };
  }

  updateDepositPolicy(
    vehicleId: string,
    actorUserId: string,
    input: { allowZeroDepositOptIn: boolean; customMinDepositVnd?: number | null },
  ) {
    this.assertFleetPermission(actorUserId, vehicleId, 'PRICING');
    const vehicle = this.getVehicleById(vehicleId);
    if (input.allowZeroDepositOptIn && !vehicle.hasActiveGps) {
      throw new BadRequestException({
        code: 'GPS_REQUIRED_FOR_ZERO_DEPOSIT_OPT_IN',
        message: 'Vehicle must have an active GPS anti-theft device before enabling zero-deposit opt-in (BR-11).',
      });
    }
    const platformFloor =
      vehicle.segment === VehicleSegment.LUXURY
        ? this.systemConfigService.getInteger('pricing.deposit.luxury_vnd')
        : this.systemConfigService.getInteger('pricing.deposit.standard_vnd');
    const tierSDepositFactor = this.systemConfigService.getNumber(
      'trust_score.tier_s_deposit_factor',
    );
    if (
      input.customMinDepositVnd !== undefined &&
      input.customMinDepositVnd !== null &&
      Math.round(input.customMinDepositVnd) < Math.round(platformFloor * tierSDepositFactor)
    ) {
      throw new BadRequestException({
        code: 'OWNER_CANNOT_LOOSEN_DEPOSIT_FLOOR',
        message: 'Owner deposit policy can only tighten above platform minimum floor, never loosen below it.',
      });
    }
    vehicle.allowZeroDepositOptIn = input.allowZeroDepositOptIn;
    vehicle.customMinDepositVnd =
      input.customMinDepositVnd === undefined || input.customMinDepositVnd === null
        ? null
        : Math.round(input.customMinDepositVnd);
    return {
      vehicleId: vehicle.id,
      hasActiveGps: vehicle.hasActiveGps,
      allowZeroDepositOptIn: vehicle.allowZeroDepositOptIn,
      customMinDepositVnd: vehicle.customMinDepositVnd,
    };
  }

  searchVehicles(filters: {
    lat?: number;
    lng?: number;
    radiusMeters?: number;
    zoom?: number;
    cityCode?: CityCodeV2;
    transmission?: TransmissionType;
    fuelType?: FuelType;
    seats?: number;
    maxDailyPriceVnd?: number;
    instantBookOnly?: boolean;
    districtSlug?: string;
    modelSlug?: string;
    minRangeKm?: number;
    chargingPort?: 'CCS2' | 'TYPE2' | 'CHADEMO';
    minBatteryKwh?: number;
  }) {
    const blurRadius = this.systemConfigService.getInteger('location.p2p_blur_radius_meters');
    const cR = this.systemConfigService.getNumber('pricing.commission.renter_rate');
    const dailyInsurance = this.systemConfigService.getInteger('pricing.insurance.daily_rate_vnd');
    const stdDays = this.systemConfigService.getInteger('pricing.standard_trip_days');

    const now = new Date();
    const baseCandidates = Array.from(this.vehicles.values())
      .map((v) => this.evaluateDocumentCompliance(v.id, now))
      .filter((v) => v.approvalStatus === 'APPROVED' && v.isListed)
      .filter((v) => (!filters.cityCode ? true : v.cityCode === filters.cityCode))
      .filter((v) => (!filters.transmission ? true : v.transmission === filters.transmission))
      .filter((v) => (!filters.fuelType ? true : v.fuelType === filters.fuelType))
      .filter((v) => (!filters.seats ? true : v.seats >= filters.seats))
      .filter((v) => (!filters.districtSlug ? true : v.districtSlug === filters.districtSlug))
      .filter((v) => (!filters.modelSlug ? true : v.modelSlug === filters.modelSlug))
      .filter((v) => (!filters.instantBookOnly ? true : this.isInstantBookEligible(v)))
      .filter((v) =>
        filters.minRangeKm === undefined
          ? true
          : (v.evRangeKm ?? 0) >= filters.minRangeKm,
      )
      .filter((v) =>
        !filters.chargingPort ? true : v.evChargingPort === filters.chargingPort,
      )
      .filter((v) =>
        filters.minBatteryKwh === undefined
          ? true
          : (v.batteryCapacityKwh ?? 0) >= filters.minBatteryKwh,
      );

    // Adaptive radius expansion: requested -> 10km -> 20km if sparse
    let appliedRadiusMeters = filters.radiusMeters ?? 5000;
    let filtered = baseCandidates;
    if (filters.lat !== undefined && filters.lng !== undefined) {
      const radii = [appliedRadiusMeters, 10000, 20000];
      for (const r of radii) {
        appliedRadiusMeters = r;
        const inRange = baseCandidates.filter(
          (v) =>
            this.haversineMeters(filters.lat!, filters.lng!, v.exactLatitude, v.exactLongitude) <=
            r,
        );
        filtered = inRange;
        if (inRange.length > 0) {
          break;
        }
      }
    }

    const items = filtered
      .map((v) => {
        const dailyAllInVnd =
          v.dailyBaseRateVnd + Math.round(v.dailyBaseRateVnd * cR) + dailyInsurance;
        return {
          id: v.id,
          title: v.title,
          districtSlug: v.districtSlug,
          modelSlug: v.modelSlug,
          transmission: v.transmission,
          fuelType: v.fuelType,
          seats: v.seats,
          segment: v.segment,
          batteryCapacityKwh: v.batteryCapacityKwh,
          displayLatitude: v.isP2p ? v.blurredLatitude : v.exactLatitude,
          displayLongitude: v.isP2p ? v.blurredLongitude : v.exactLongitude,
          locationBlurRadiusMeters: v.isP2p ? blurRadius : 0,
          isP2pBlurred: v.isP2p,
          dailyBaseRateVnd: v.dailyBaseRateVnd,
          dailyAllInVnd,
          standardTripTotalVnd: dailyAllInVnd * stdDays,
          instantBookEnabled: this.isInstantBookEligible(v),
          calendarHealthScore: v.calendarHealthScore,
          deliveryAvailable: v.deliveryAvailable,
        };
      })
      .filter((v) =>
        filters.maxDailyPriceVnd === undefined ? true : v.dailyAllInVnd <= filters.maxDailyPriceVnd,
      );

    // Server-side spatial clustering at low zoom (< 12)
    const clusters =
      filters.zoom !== undefined && filters.zoom < 12
        ? this.buildSpatialClusters(items)
        : [];

    return {
      items,
      clusters,
      total: items.length,
      appliedRadiusMeters,
    };
  }

  private buildSpatialClusters(
    items: Array<{
      displayLatitude: number;
      displayLongitude: number;
      dailyAllInVnd: number;
    }>,
  ) {
    const grid = new Map<
      string,
      { latSum: number; lngSum: number; count: number; minPrice: number }
    >();
    for (const item of items) {
      const cellKey = `${Math.round(item.displayLatitude * 20)}:${Math.round(item.displayLongitude * 20)}`;
      const cell = grid.get(cellKey) ?? {
        latSum: 0,
        lngSum: 0,
        count: 0,
        minPrice: item.dailyAllInVnd,
      };
      cell.latSum += item.displayLatitude;
      cell.lngSum += item.displayLongitude;
      cell.count += 1;
      cell.minPrice = Math.min(cell.minPrice, item.dailyAllInVnd);
      grid.set(cellKey, cell);
    }

    return Array.from(grid.entries()).map(([clusterId, cell]) => ({
      clusterId,
      latitude: Number((cell.latSum / cell.count).toFixed(4)),
      longitude: Number((cell.lngSum / cell.count).toFixed(4)),
      vehicleCount: cell.count,
      minDailyAllInVnd: cell.minPrice,
    }));
  }

  getVehicleDetail(vehicleId: string) {
    const v = this.getVehicleById(vehicleId);
    const blurRadius = this.systemConfigService.getInteger('location.p2p_blur_radius_meters');
    const cR = this.systemConfigService.getNumber('pricing.commission.renter_rate');
    const dailyInsurance = this.systemConfigService.getInteger('pricing.insurance.daily_rate_vnd');
    const stdDays = this.systemConfigService.getInteger('pricing.standard_trip_days');
    const deductibleVnd = this.systemConfigService.getInteger('pricing.insurance.deductible_vnd');
    const dailyAllInVnd =
      v.dailyBaseRateVnd + Math.round(v.dailyBaseRateVnd * cR) + dailyInsurance;

    return {
      id: v.id,
      title: v.title,
      districtSlug: v.districtSlug,
      modelSlug: v.modelSlug,
      transmission: v.transmission,
      fuelType: v.fuelType,
      seats: v.seats,
      segment: v.segment,
      batteryCapacityKwh: v.batteryCapacityKwh,
      displayLatitude: v.isP2p ? v.blurredLatitude : v.exactLatitude,
      displayLongitude: v.isP2p ? v.blurredLongitude : v.exactLongitude,
      locationBlurRadiusMeters: v.isP2p ? blurRadius : 0,
      isP2pBlurred: v.isP2p,
      dailyBaseRateVnd: v.dailyBaseRateVnd,
      weekendDailyRateVnd: v.weekendDailyRateVnd,
      holidayDailyRateVnd: v.holidayDailyRateVnd,
      dailyAllInVnd,
      standardTripTotalVnd: dailyAllInVnd * stdDays,
      instantBookEnabled: this.isInstantBookEligible(v),
      calendarHealthScore: v.calendarHealthScore,
      deliveryAvailable: v.deliveryAvailable,
      kmLimitPerDay: v.kmLimitPerDay,
      overKmRateVnd: v.overKmRateVnd,
      hourlyLateRateVnd: v.hourlyLateRateVnd,
      surchargeCaps: {
        lateHourlyCapVnd: this.systemConfigService.getInteger('surcharge.late_hourly_cap_vnd'),
        overKmRateCapVnd: this.systemConfigService.getInteger('surcharge.over_km_rate_cap_vnd'),
        cleaningFeeCapVnd: this.systemConfigService.getInteger('surcharge.cleaning_fee_cap_vnd'),
        evKwhUnitPriceVnd: this.systemConfigService.getInteger('ev.kwh_unit_price_vnd'),
      },
      insuranceExclusions: [
        'Người điều khiển có nồng độ cồn hoặc chất kích thích trái phép',
        'Người điều khiển không có GPLX hợp lệ theo hạng xe hoặc chưa eKYC trên hợp đồng',
        'Hành vi cố ý gây thiệt hại, đua xe, chở quá tải hoặc lạm dụng tín nhiệm chiếm đoạt tài sản',
        `Khách chịu tối đa ${deductibleVnd.toLocaleString('vi-VN')}đ/vụ đối với sự kiện được DNBH chấp nhận bồi thường; trường hợp thuộc điểm loại trừ, khách bồi thường theo hợp đồng`,
      ],
    };
  }

  calculateDeliveryFee(vehicleId: string, targetLat: number, targetLng: number) {
    const vehicle = this.getVehicleById(vehicleId);
    const maxRadiusKm = this.systemConfigService.getInteger('pricing.delivery_max_radius_km');
    const baseFee = this.systemConfigService.getInteger('pricing.delivery_base_fee_vnd');
    const perKm = this.systemConfigService.getInteger('pricing.delivery_per_km_vnd');

    const distanceKm = Number(
      (
        this.haversineMeters(
          vehicle.exactLatitude,
          vehicle.exactLongitude,
          targetLat,
          targetLng,
        ) / 1000
      ).toFixed(2),
    );

    if (!vehicle.deliveryAvailable || distanceKm > maxRadiusKm) {
      return {
        deliverable: false,
        distanceKm,
        maxRadiusKm,
        deliveryFeeVnd: 0,
      };
    }

    return {
      deliverable: true,
      distanceKm,
      maxRadiusKm,
      deliveryFeeVnd: Math.round(baseFee + Math.ceil(distanceKm) * perKm),
    };
  }

  getMaintenanceStatus(vehicleId: string, asOfDate: Date = new Date()) {
    const vehicle = this.getVehicleById(vehicleId);
    const intervalKm = this.systemConfigService.getInteger('vehicle.maintenance_interval_km');
    const intervalDays = this.systemConfigService.getInteger('vehicle.maintenance_interval_days');

    const nextServiceOdoKm = vehicle.maintenance.lastServiceOdoKm + intervalKm;
    const nextDate = new Date(
      new Date(vehicle.maintenance.lastServicedAt).getTime() + intervalDays * 24 * 3600 * 1000,
    );
    const maintenanceDue =
      vehicle.maintenance.currentOdoKm >= nextServiceOdoKm ||
      asOfDate.getTime() >= nextDate.getTime();

    return {
      vehicleId: vehicle.id,
      lastServiceOdoKm: vehicle.maintenance.lastServiceOdoKm,
      nextServiceOdoKm,
      lastServicedAt: vehicle.maintenance.lastServicedAt,
      nextServiceDueDate: nextDate.toISOString().slice(0, 10),
      maintenanceDue,
    };
  }

  recordMaintenance(
    vehicleId: string,
    input: { currentOdoKm: number; servicedAt: string },
  ) {
    const vehicle = this.getVehicleById(vehicleId);
    vehicle.maintenance = {
      lastServiceOdoKm: Math.round(input.currentOdoKm),
      currentOdoKm: Math.round(input.currentOdoKm),
      lastServicedAt: input.servicedAt,
    };
    return this.getMaintenanceStatus(vehicleId);
  }

  createCalendarBlock(
    vehicleId: string,
    userId: string,
    input: {
      startAt: string;
      endAt: string;
      reason: 'OFF_PLATFORM_BOOKING' | 'MAINTENANCE' | 'OWNER_USE';
      note?: string;
    },
  ): CalendarBlockState {
    this.getVehicleById(vehicleId);
    const block: CalendarBlockState = {
      id: randomUUID(),
      vehicleId,
      createdByUserId: userId,
      startAt: input.startAt,
      endAt: input.endAt,
      reason: input.reason,
      note: input.note ?? null,
    };
    const list = this.calendarBlocks.get(vehicleId) ?? [];
    list.push(block);
    this.calendarBlocks.set(vehicleId, list);
    return block;
  }

  listCalendarBlocks(vehicleId: string): CalendarBlockState[] {
    return this.calendarBlocks.get(vehicleId) ?? [];
  }

  addDamageLog(
    vehicleId: string,
    input: {
      bookingId?: string;
      zoneCode: string;
      description: string;
      evidenceMediaId?: string;
    },
  ): DamageLogState {
    this.getVehicleById(vehicleId);
    const entry: DamageLogState = {
      id: randomUUID(),
      vehicleId,
      bookingId: input.bookingId ?? null,
      zoneCode: input.zoneCode,
      description: input.description,
      evidenceMediaId: input.evidenceMediaId ?? null,
      repaired: false,
      recordedAt: new Date().toISOString(),
    };
    const list = this.damageLogs.get(vehicleId) ?? [];
    list.push(entry);
    this.damageLogs.set(vehicleId, list);
    return entry;
  }

  listDamageLogs(vehicleId: string): DamageLogState[] {
    return this.damageLogs.get(vehicleId) ?? [];
  }

  createOrganization(ownerUserId: string, name: string): OrganizationState {
    const org: OrganizationState = {
      id: randomUUID(),
      name,
      ownerUserId,
      members: [
        { userId: ownerUserId, role: OrganizationRole.FLEET_OWNER, canManagePayouts: true },
      ],
    };
    this.organizations.set(org.id, org);
    return org;
  }

  addOrganizationMember(
    orgId: string,
    actorUserId: string,
    memberUserId: string,
    role: OrganizationRole,
  ): OrganizationState {
    const org = this.organizations.get(orgId);
    if (!org) {
      throw new NotFoundException({
        code: 'ORGANIZATION_NOT_FOUND',
        message: `Organization ${orgId} not found.`,
      });
    }
    if (org.ownerUserId !== actorUserId) {
      throw new ForbiddenException({
        code: 'FLEET_OWNER_REQUIRED',
        message: 'Only FLEET_OWNER can manage organization staff.',
      });
    }
    const existing = org.members.find((m) => m.userId === memberUserId);
    if (!existing) {
      org.members.push({
        userId: memberUserId,
        role,
        canManagePayouts: role === OrganizationRole.FLEET_OWNER,
      });
    }
    return org;
  }

  decideVehicleApproval(vehicleId: string, decision: 'APPROVED' | 'REJECTED'): VehicleState {
    const vehicle = this.getVehicleById(vehicleId);
    vehicle.approvalStatus = decision;
    if (decision === 'APPROVED') {
      vehicle.document.firstPhysicalInspectionPassed = true;
      vehicle.isListed = true;
      this.evaluateDocumentCompliance(vehicle.id);
    } else {
      vehicle.isListed = false;
    }
    return vehicle;
  }

  toAdminQueueItem(vehicle: VehicleState) {
    this.evaluateDocumentCompliance(vehicle.id);
    return {
      vehicleId: vehicle.id,
      title: vehicle.title,
      maskedLicensePlate: maskLicensePlate(vehicle.licensePlate),
      ownershipType: vehicle.document.ownershipType,
      inspectionExpiresAt: vehicle.document.inspectionExpiresAt,
      tndsExpiresAt: vehicle.document.tndsInsuranceExpiresAt,
      autoHidden: !vehicle.isListed && Boolean(vehicle.autoHiddenReason),
      autoHiddenReason: vehicle.autoHiddenReason,
      calendarHealthScore: vehicle.calendarHealthScore,
      instantBookEligible: this.isInstantBookEligible(vehicle),
      status: vehicle.approvalStatus,
    };
  }

  private haversineMeters(lat1: number, lon1: number, lat2: number, lon2: number): number {
    const R = 6371000;
    const toRad = (deg: number) => (deg * Math.PI) / 180;
    const dLat = toRad(lat2 - lat1);
    const dLon = toRad(lon2 - lon1);
    const a =
      Math.sin(dLat / 2) ** 2 +
      Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
    return 2 * R * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  }
}
