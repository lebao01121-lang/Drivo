import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { CityCodeV2, LedgerAccountCode } from '../../common/domain.enums';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import { LedgerService } from '../ledger/ledger.service';
import { SystemConfigService } from '../system-config/system-config.service';

export interface TransportEnterpriseRecord {
  enterpriseId: string;
  legalName: string;
  taxCodeMst: string;
  transportBusinessLicenseNo: string;
  licenseExpiresAt: string;
  cityCode: CityCodeV2;
  status: 'ACTIVE' | 'LOCKED_EXPIRED';
}

export interface YellowPlateVehicleRecord {
  vehicleId: string;
  enterpriseId: string;
  title: string;
  licensePlate: string;
  plateColor: 'YELLOW';
  seats: number;
  cityCode: CityCodeV2;
  contractBadgeNumber: string;
  contractBadgeExpiresAt: string;
  commercialInspectionExpiresAt: string;
  passengerInsuranceExpiresAt: string;
  dailyChauffeurRateVnd: number;
  status: 'ACTIVE' | 'LOCKED_COMPLIANCE_EXPIRED';
}

export interface TransportDriverProfileRecord {
  driverId: string;
  enterpriseId: string;
  fullName: string;
  licenseClass: 'B' | 'B2' | 'C1' | 'C' | 'D1' | 'D2' | 'D';
  licenseNumber: string;
  continuousDrivingMinutesToday: number;
  totalDrivingMinutesToday: number;
  compliantLaw2024: boolean;
}

export interface PassengerManifestEntry {
  fullName: string;
  idLast4?: string;
  phoneMasked?: string;
}

export interface ChauffeurBookingRecord {
  chauffeurBookingId: string;
  transportVehicleId: string;
  enterpriseId: string;
  driverId: string;
  customerUserId: string;
  plateColor: 'YELLOW';
  pickupLocation: string;
  dropoffLocation: string;
  startAt: string;
  estimatedDurationMinutes: number;
  passengerManifest: PassengerManifestEntry[];
  electronicTransportContractRef: string;
  allInTotalVnd: number;
  dispatchStatus: 'ASSIGNED' | 'EN_ROUTE_PICKUP' | 'IN_TRIP' | 'COMPLETED';
  createdAt: string;
}

@Injectable()
export class YellowPlateTransportService {
  private readonly enterprises = new Map<string, TransportEnterpriseRecord>();
  private readonly vehicles = new Map<string, YellowPlateVehicleRecord>();
  private readonly drivers = new Map<string, TransportDriverProfileRecord>();
  private readonly bookings = new Map<string, ChauffeurBookingRecord>();

  constructor(
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly systemConfigService: SystemConfigService,
    private readonly ledgerService: LedgerService,
  ) {
    this.seedDemoTransportNetwork();
  }

  private seedDemoTransportNetwork(): void {
    const entSgn: TransportEnterpriseRecord = {
      enterpriseId: 'ent-sgn-001',
      legalName: 'Công ty TNHH Vận tải Hợp đồng Sài Gòn Premium',
      taxCodeMst: '0316889901',
      transportBusinessLicenseNo: 'GPKDVT-HCM-2025-0881',
      licenseExpiresAt: '2028-12-31',
      cityCode: 'SGN',
      status: 'ACTIVE',
    };
    const entHan: TransportEnterpriseRecord = {
      enterpriseId: 'ent-han-001',
      legalName: 'HTX Vận tải Du lịch Thăng Long Hà Nội',
      taxCodeMst: '0109556677',
      transportBusinessLicenseNo: 'GPKDVT-HAN-2025-0412',
      licenseExpiresAt: '2028-12-31',
      cityCode: 'HAN',
      status: 'ACTIVE',
    };
    this.enterprises.set(entSgn.enterpriseId, entSgn);
    this.enterprises.set(entHan.enterpriseId, entHan);

    const vehSgn: YellowPlateVehicleRecord = {
      vehicleId: 'ypv-sgn-001',
      enterpriseId: entSgn.enterpriseId,
      title: 'Kia Carnival Signature 7 Chỗ (Biển Vàng)',
      licensePlate: '51B-889.68',
      plateColor: 'YELLOW',
      seats: 7,
      cityCode: 'SGN',
      contractBadgeNumber: 'PH-HD-HCM-2026-1199',
      contractBadgeExpiresAt: '2028-06-30',
      commercialInspectionExpiresAt: '2027-12-31',
      passengerInsuranceExpiresAt: '2027-12-31',
      dailyChauffeurRateVnd: 2200000,
      status: 'ACTIVE',
    };
    const vehHan: YellowPlateVehicleRecord = {
      vehicleId: 'ypv-han-001',
      enterpriseId: entHan.enterpriseId,
      title: 'Toyota Fortuner Legender 7 Chỗ (Biển Vàng)',
      licensePlate: '29B-662.15',
      plateColor: 'YELLOW',
      seats: 7,
      cityCode: 'HAN',
      contractBadgeNumber: 'PH-HD-HAN-2026-0820',
      contractBadgeExpiresAt: '2028-06-30',
      commercialInspectionExpiresAt: '2027-12-31',
      passengerInsuranceExpiresAt: '2027-12-31',
      dailyChauffeurRateVnd: 2100000,
      status: 'ACTIVE',
    };
    this.vehicles.set(vehSgn.vehicleId, vehSgn);
    this.vehicles.set(vehHan.vehicleId, vehHan);

    const drvSgn: TransportDriverProfileRecord = {
      driverId: 'drv-sgn-001',
      enterpriseId: entSgn.enterpriseId,
      fullName: 'Nguyễn Hữu Phước',
      licenseClass: 'D2',
      licenseNumber: '790188005544',
      continuousDrivingMinutesToday: 60,
      totalDrivingMinutesToday: 180,
      compliantLaw2024: true,
    };
    const drvHan: TransportDriverProfileRecord = {
      driverId: 'drv-han-001',
      enterpriseId: entHan.enterpriseId,
      fullName: 'Trần Văn Nam',
      licenseClass: 'D1',
      licenseNumber: '010185009911',
      continuousDrivingMinutesToday: 30,
      totalDrivingMinutesToday: 120,
      compliantLaw2024: true,
    };
    this.drivers.set(drvSgn.driverId, drvSgn);
    this.drivers.set(drvHan.driverId, drvHan);
  }

  listEnterprises(): TransportEnterpriseRecord[] {
    return Array.from(this.enterprises.values());
  }

  registerEnterprise(input: {
    legalName: string;
    taxCodeMst: string;
    transportBusinessLicenseNo: string;
    licenseExpiresAt: string;
    cityCode: CityCodeV2;
  }): TransportEnterpriseRecord {
    const expired = new Date(input.licenseExpiresAt).getTime() <= Date.now();
    if (expired) {
      throw new BadRequestException({
        code: 'TRANSPORT_BUSINESS_LICENSE_EXPIRED',
        message: 'Transport Business License (GPKD Vận tải) must be valid and unexpired (ND 158/2024).',
      });
    }
    const record: TransportEnterpriseRecord = {
      enterpriseId: `ent-${randomUUID().slice(0, 8)}`,
      legalName: input.legalName.trim(),
      taxCodeMst: input.taxCodeMst.trim(),
      transportBusinessLicenseNo: input.transportBusinessLicenseNo.trim(),
      licenseExpiresAt: input.licenseExpiresAt,
      cityCode: input.cityCode,
      status: 'ACTIVE',
    };
    this.enterprises.set(record.enterpriseId, record);
    return record;
  }

  getEnterpriseById(enterpriseId: string): TransportEnterpriseRecord {
    const ent = this.enterprises.get(enterpriseId);
    if (!ent) {
      throw new NotFoundException({
        code: 'TRANSPORT_ENTERPRISE_NOT_FOUND',
        message: `TransportEnterprise ${enterpriseId} not found.`,
      });
    }
    return ent;
  }

  listVehicles(cityCode?: CityCodeV2): YellowPlateVehicleRecord[] {
    const all = Array.from(this.vehicles.values());
    return cityCode ? all.filter((v) => v.cityCode === cityCode) : all;
  }

  registerYellowPlateVehicle(input: {
    enterpriseId: string;
    title: string;
    licensePlate: string;
    plateColor: 'YELLOW' | 'WHITE';
    seats: number;
    cityCode: CityCodeV2;
    contractBadgeNumber: string;
    contractBadgeExpiresAt: string;
    commercialInspectionExpiresAt: string;
    passengerInsuranceExpiresAt: string;
    dailyChauffeurRateVnd: number;
  }): YellowPlateVehicleRecord {
    // STRICT ND 158/2024 LEGAL GUARD: YELLOW plate ONLY, 100% cars (>= 4 seats), valid GPKD + Contract Badge + Inspection + Passenger Insurance!
    if (input.plateColor !== 'YELLOW') {
      throw new BadRequestException({
        code: 'YELLOW_PLATE_REQUIRED_ND158',
        message:
          'Commercial chauffeur, Empty-Leg, and RFQ services strictly require plate_color == YELLOW (Biển số vàng ND 158/2024). White-plate vehicles are forbidden.',
      });
    }
    if (!Number.isInteger(input.seats) || input.seats < 4) {
      throw new BadRequestException({
        code: 'CAR_ONLY_MIN_4_SEATS',
        message: 'Drivo exclusively supports passenger cars (>= 4 seats).',
      });
    }

    const enterprise = this.getEnterpriseById(input.enterpriseId);
    const nowMs = Date.now();
    if (
      enterprise.status !== 'ACTIVE' ||
      new Date(enterprise.licenseExpiresAt).getTime() <= nowMs
    ) {
      throw new ForbiddenException({
        code: 'TRANSPORT_ENTERPRISE_LICENSE_INVALID',
        message: `Enterprise ${enterprise.enterpriseId} does not hold an active unexpired Transport Business License.`,
      });
    }
    if (!input.contractBadgeNumber?.trim() || new Date(input.contractBadgeExpiresAt).getTime() <= nowMs) {
      throw new BadRequestException({
        code: 'CONTRACT_BADGE_EXPIRED_OR_MISSING',
        message: 'Valid unexpired Contract Badge (Phù hiệu xe hợp đồng) is mandatory (ND 158/2024).',
      });
    }
    if (new Date(input.commercialInspectionExpiresAt).getTime() <= nowMs) {
      throw new BadRequestException({
        code: 'COMMERCIAL_INSPECTION_EXPIRED',
        message: 'Commercial technical inspection (Đăng kiểm kinh doanh) must be valid and unexpired.',
      });
    }
    if (new Date(input.passengerInsuranceExpiresAt).getTime() <= nowMs) {
      throw new BadRequestException({
        code: 'PASSENGER_INSURANCE_EXPIRED',
        message: 'Commercial passenger accident insurance must be valid and unexpired.',
      });
    }

    const record: YellowPlateVehicleRecord = {
      vehicleId: `ypv-${randomUUID().slice(0, 8)}`,
      enterpriseId: enterprise.enterpriseId,
      title: input.title.trim(),
      licensePlate: input.licensePlate.trim(),
      plateColor: 'YELLOW',
      seats: input.seats,
      cityCode: input.cityCode,
      contractBadgeNumber: input.contractBadgeNumber.trim(),
      contractBadgeExpiresAt: input.contractBadgeExpiresAt,
      commercialInspectionExpiresAt: input.commercialInspectionExpiresAt,
      passengerInsuranceExpiresAt: input.passengerInsuranceExpiresAt,
      dailyChauffeurRateVnd: Math.round(input.dailyChauffeurRateVnd),
      status: 'ACTIVE',
    };
    this.vehicles.set(record.vehicleId, record);
    return record;
  }

  getVehicleById(vehicleId: string): YellowPlateVehicleRecord {
    const v = this.vehicles.get(vehicleId);
    if (!v) {
      throw new NotFoundException({
        code: 'YELLOW_PLATE_VEHICLE_NOT_FOUND',
        message: `Yellow-plate transport vehicle ${vehicleId} not found.`,
      });
    }
    return v;
  }

  assertVehicleCompliant(vehicleId: string, asOf: Date = new Date()): YellowPlateVehicleRecord {
    const vehicle = this.getVehicleById(vehicleId);
    const enterprise = this.getEnterpriseById(vehicle.enterpriseId);
    const asOfMs = asOf.getTime();

    if (vehicle.plateColor !== 'YELLOW') {
      throw new ForbiddenException({
        code: 'YELLOW_PLATE_REQUIRED_ND158',
        message: 'Only plate_color == YELLOW vehicles are permitted.',
      });
    }
    if (
      enterprise.status !== 'ACTIVE' ||
      new Date(enterprise.licenseExpiresAt).getTime() <= asOfMs
    ) {
      enterprise.status = 'LOCKED_EXPIRED';
      throw new ForbiddenException({
        code: 'TRANSPORT_ENTERPRISE_LICENSE_EXPIRED',
        message: `Transport Enterprise ${enterprise.enterpriseId} license expired and is auto-locked.`,
      });
    }
    if (
      vehicle.status !== 'ACTIVE' ||
      new Date(vehicle.contractBadgeExpiresAt).getTime() <= asOfMs ||
      new Date(vehicle.commercialInspectionExpiresAt).getTime() <= asOfMs ||
      new Date(vehicle.passengerInsuranceExpiresAt).getTime() <= asOfMs
    ) {
      vehicle.status = 'LOCKED_COMPLIANCE_EXPIRED';
      throw new ForbiddenException({
        code: 'YELLOW_PLATE_COMPLIANCE_EXPIRED',
        message: `Vehicle ${vehicle.vehicleId} failed ND 158/2024 compliance check (expired Contract Badge, Commercial Inspection, or Passenger Insurance).`,
      });
    }
    return vehicle;
  }

  listDrivers(): TransportDriverProfileRecord[] {
    return Array.from(this.drivers.values());
  }

  registerDriver(input: {
    enterpriseId: string;
    fullName: string;
    licenseClass: 'B' | 'B2' | 'C1' | 'C' | 'D1' | 'D2' | 'D';
    licenseNumber: string;
    continuousDrivingMinutesToday?: number;
    totalDrivingMinutesToday?: number;
  }): TransportDriverProfileRecord {
    this.getEnterpriseById(input.enterpriseId);
    const maxCont = this.systemConfigService.getInteger('transport.max_continuous_driving_minutes');
    const maxDaily = this.systemConfigService.getInteger('transport.max_daily_driving_minutes');
    const cont = Math.max(0, Math.round(input.continuousDrivingMinutesToday ?? 0));
    const daily = Math.max(0, Math.round(input.totalDrivingMinutesToday ?? 0));

    const record: TransportDriverProfileRecord = {
      driverId: `drv-${randomUUID().slice(0, 8)}`,
      enterpriseId: input.enterpriseId,
      fullName: input.fullName.trim(),
      licenseClass: input.licenseClass,
      licenseNumber: input.licenseNumber.trim(),
      continuousDrivingMinutesToday: cont,
      totalDrivingMinutesToday: daily,
      compliantLaw2024: cont <= maxCont && daily <= maxDaily,
    };
    this.drivers.set(record.driverId, record);
    return record;
  }

  getDriverById(driverId: string): TransportDriverProfileRecord {
    const drv = this.drivers.get(driverId);
    if (!drv) {
      throw new NotFoundException({
        code: 'TRANSPORT_DRIVER_NOT_FOUND',
        message: `Transport driver ${driverId} not found.`,
      });
    }
    return drv;
  }

  checkDrivingHours(driverId: string, proposedTripDurationMinutes: number) {
    const driver = this.getDriverById(driverId);
    const maxContinuousMinutes = this.systemConfigService.getInteger(
      'transport.max_continuous_driving_minutes',
    );
    const maxDailyMinutes = this.systemConfigService.getInteger(
      'transport.max_daily_driving_minutes',
    );
    const duration = Math.max(0, Math.round(proposedTripDurationMinutes));
    const projectedContinuousMinutes = driver.continuousDrivingMinutesToday + duration;
    const projectedDailyMinutes = driver.totalDrivingMinutesToday + duration;

    let reason: string | null = null;
    if (projectedContinuousMinutes > maxContinuousMinutes) {
      reason = `Blocked by Road Traffic Order & Safety Law 2024: continuous driving ${projectedContinuousMinutes}m exceeds ${maxContinuousMinutes}m (4h) limit.`;
    } else if (projectedDailyMinutes > maxDailyMinutes) {
      reason = `Blocked by Road Traffic Order & Safety Law 2024: daily driving ${projectedDailyMinutes}m exceeds ${maxDailyMinutes}m (10h) limit.`;
    }

    return {
      driverId: driver.driverId,
      allowed: reason === null,
      projectedContinuousMinutes,
      maxContinuousMinutes,
      projectedDailyMinutes,
      maxDailyMinutes,
      reason,
    };
  }

  createChauffeurBooking(
    customerUserId: string,
    input: {
      transportVehicleId: string;
      driverId: string;
      pickupLocation: string;
      dropoffLocation: string;
      startAt: string;
      estimatedDurationMinutes: number;
      passengerManifest: PassengerManifestEntry[];
      overrideAllInQuoteVnd?: number;
    },
  ): ChauffeurBookingRecord {
    if (!this.featureFlagsService.isEnabled('flag_v20_chauffeur_yellow_plate')) {
      throw new ForbiddenException({
        code: 'CHAUFFEUR_YELLOW_PLATE_FLAG_DISABLED',
        message: 'Feature flag flag_v20_chauffeur_yellow_plate is disabled.',
      });
    }

    const vehicle = this.assertVehicleCompliant(input.transportVehicleId);
    const driver = this.getDriverById(input.driverId);

    // Road Traffic Order & Safety Law 2024 Driving Hours Guard
    const hoursCheck = this.checkDrivingHours(driver.driverId, input.estimatedDurationMinutes);
    if (!hoursCheck.allowed) {
      throw new BadRequestException({
        code: 'LAW_2024_DRIVING_HOURS_EXCEEDED',
        message: hoursCheck.reason,
      });
    }

    // Mandatory Passenger Manifest (ND 158/2024)
    if (!Array.isArray(input.passengerManifest) || input.passengerManifest.length === 0) {
      throw new BadRequestException({
        code: 'PASSENGER_MANIFEST_REQUIRED',
        message: 'Electronic Passenger Manifest (Danh sách hành khách) is mandatory per ND 158/2024.',
      });
    }
    if (input.passengerManifest.length > vehicle.seats - 1) {
      throw new BadRequestException({
        code: 'PASSENGER_MANIFEST_EXCEEDS_SEATS',
        message: `Passenger count (${input.passengerManifest.length}) exceeds legal passenger capacity (${vehicle.seats - 1}).`,
      });
    }

    const platformFeeRate = this.systemConfigService.getNumber(
      'transport.chauffeur_platform_fee_rate',
    );
    const passengerInsuranceVnd = this.systemConfigService.getInteger(
      'transport.chauffeur_passenger_insurance_vnd',
    );
    const daysFactor = Math.max(1, Math.ceil(input.estimatedDurationMinutes / (8 * 60)));
    const baseFareVnd =
      input.overrideAllInQuoteVnd !== undefined
        ? Math.round(input.overrideAllInQuoteVnd)
        : Math.round(vehicle.dailyChauffeurRateVnd * daysFactor);
    const platformFeeVnd = Math.round(baseFareVnd * platformFeeRate);
    const allInTotalVnd =
      input.overrideAllInQuoteVnd !== undefined
        ? baseFareVnd
        : baseFareVnd + platformFeeVnd + passengerInsuranceVnd;
    const partnerPayableVnd = Math.max(0, allInTotalVnd - platformFeeVnd - passengerInsuranceVnd);

    const bookingId = `chf-${randomUUID().slice(0, 8)}`;
    const contractRef = `DRIVO-ND158-EC-${bookingId.toUpperCase()}`;

    // Double-Entry Ledger settlement via licensed TGTT/Bank only
    this.ledgerService.postJournal({
      referenceType: 'CHAUFFEUR_BOOKING_TGTT',
      referenceId: bookingId,
      idempotencyKey: `chauffeur_booking_${bookingId}`,
      description: `ND 158/2024 Yellow-Plate Chauffeur all-in booking ${bookingId}`,
      entries: [
        {
          accountCode: LedgerAccountCode.PSP_CLEARING_ACCOUNT,
          debitVnd: allInTotalVnd,
          creditVnd: 0,
          memo: 'TGTT customer collection for Yellow-Plate chauffeur',
        },
        {
          accountCode: LedgerAccountCode.CHAUFFEUR_PARTNER_PAYABLE,
          ownerId: vehicle.enterpriseId,
          debitVnd: 0,
          creditVnd: partnerPayableVnd,
          memo: 'Transport Enterprise payable (ND 158/2024)',
        },
        {
          accountCode: LedgerAccountCode.PLATFORM_COMMISSION_REVENUE,
          debitVnd: 0,
          creditVnd: platformFeeVnd,
          memo: 'Drivo platform chauffeur fee',
        },
        {
          accountCode: LedgerAccountCode.INSURANCE_PAYABLE_DNBH,
          debitVnd: 0,
          creditVnd: passengerInsuranceVnd,
          memo: 'Passenger accident insurance payable',
        },
      ],
    });

    driver.continuousDrivingMinutesToday += Math.round(input.estimatedDurationMinutes);
    driver.totalDrivingMinutesToday += Math.round(input.estimatedDurationMinutes);

    const record: ChauffeurBookingRecord = {
      chauffeurBookingId: bookingId,
      transportVehicleId: vehicle.vehicleId,
      enterpriseId: vehicle.enterpriseId,
      driverId: driver.driverId,
      customerUserId,
      plateColor: 'YELLOW',
      pickupLocation: input.pickupLocation,
      dropoffLocation: input.dropoffLocation,
      startAt: input.startAt,
      estimatedDurationMinutes: Math.round(input.estimatedDurationMinutes),
      passengerManifest: input.passengerManifest,
      electronicTransportContractRef: contractRef,
      allInTotalVnd,
      dispatchStatus: 'ASSIGNED',
      createdAt: new Date().toISOString(),
    };
    this.bookings.set(record.chauffeurBookingId, record);
    return record;
  }

  listChauffeurBookings(): ChauffeurBookingRecord[] {
    return Array.from(this.bookings.values());
  }

  updateDispatchStatus(
    bookingId: string,
    status: 'EN_ROUTE_PICKUP' | 'IN_TRIP' | 'COMPLETED',
  ): ChauffeurBookingRecord {
    const booking = this.bookings.get(bookingId);
    if (!booking) {
      throw new NotFoundException({
        code: 'CHAUFFEUR_BOOKING_NOT_FOUND',
        message: `Chauffeur booking ${bookingId} not found.`,
      });
    }
    const allowedNext: Record<string, string[]> = {
      ASSIGNED: ['EN_ROUTE_PICKUP'],
      EN_ROUTE_PICKUP: ['IN_TRIP'],
      IN_TRIP: ['COMPLETED'],
      COMPLETED: [],
    };
    if (!allowedNext[booking.dispatchStatus]?.includes(status)) {
      throw new BadRequestException({
        code: 'INVALID_CHAUFFEUR_DISPATCH_TRANSITION',
        message: `Cannot transition chauffeur booking from ${booking.dispatchStatus} to ${status}.`,
      });
    }
    booking.dispatchStatus = status;
    return booking;
  }

  runComplianceExpiryScan(asOf: Date = new Date()) {
    const asOfMs = asOf.getTime();
    const lockedEnterpriseIds: string[] = [];
    const lockedVehicleIds: string[] = [];

    for (const ent of this.enterprises.values()) {
      if (new Date(ent.licenseExpiresAt).getTime() <= asOfMs) {
        ent.status = 'LOCKED_EXPIRED';
        lockedEnterpriseIds.push(ent.enterpriseId);
      }
    }

    for (const veh of this.vehicles.values()) {
      const parentEnt = this.enterprises.get(veh.enterpriseId);
      const expired =
        !parentEnt ||
        parentEnt.status !== 'ACTIVE' ||
        new Date(veh.contractBadgeExpiresAt).getTime() <= asOfMs ||
        new Date(veh.commercialInspectionExpiresAt).getTime() <= asOfMs ||
        new Date(veh.passengerInsuranceExpiresAt).getTime() <= asOfMs;
      if (expired) {
        veh.status = 'LOCKED_COMPLIANCE_EXPIRED';
        lockedVehicleIds.push(veh.vehicleId);
      }
    }

    return {
      scannedEnterprises: this.enterprises.size,
      scannedVehicles: this.vehicles.size,
      lockedEnterpriseIds,
      lockedVehicleIds,
      scannedAt: asOf.toISOString(),
    };
  }
}
