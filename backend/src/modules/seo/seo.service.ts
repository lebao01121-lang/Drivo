import { BadRequestException, Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { FuelType } from '../../common/domain.enums';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from '../vehicles/vehicles.service';

export interface LongTermLeadRecord {
  leadId: string;
  fullName: string;
  phoneNumber: string;
  preferredDurationMonths: number;
  preferredModel: string | null;
  district: string | null;
  note: string | null;
  status: 'RECEIVED';
  receivedAt: string;
}

const HCM_DISTRICTS = [
  { slug: 'quan-1', nameVi: 'Quận 1' },
  { slug: 'quan-3', nameVi: 'Quận 3' },
  { slug: 'quan-7', nameVi: 'Quận 7' },
  { slug: 'binh-thanh', nameVi: 'Quận Bình Thạnh' },
  { slug: 'thu-duc', nameVi: 'TP. Thủ Đức' },
  { slug: 'tan-binh', nameVi: 'Quận Tân Bình' },
  { slug: 'phu-nhuan', nameVi: 'Quận Phú Nhuận' },
  { slug: 'go-vap', nameVi: 'Quận Gò Vấp' },
  { slug: 'san-bay-tan-son-nhat', nameVi: 'Sân bay Tân Sơn Nhất' },
];

const POPULAR_MODELS = [
  {
    slug: 'vinfast-vf-8',
    displayName: 'VinFast VF 8 EV',
    fuelType: FuelType.EV,
    seats: 5,
    baseRateVnd: 1200000,
    evComplianceNote:
      'Chi phí sạc pin đối soát minh bạch theo %SoC (dung sai 3%) và đơn giá điện cấu hình. Xe điện biển trắng tuân thủ quy định cam kết sử dụng của hãng.',
  },
  {
    slug: 'toyota-veloz',
    displayName: 'Toyota Veloz Cross',
    fuelType: FuelType.GASOLINE,
    seats: 7,
    baseRateVnd: 850000,
    evComplianceNote: null,
  },
  {
    slug: 'mitsubishi-xpander',
    displayName: 'Mitsubishi Xpander Cross',
    fuelType: FuelType.GASOLINE,
    seats: 7,
    baseRateVnd: 900000,
    evComplianceNote: null,
  },
  {
    slug: 'mazda-cx-5',
    displayName: 'Mazda CX-5',
    fuelType: FuelType.GASOLINE,
    seats: 5,
    baseRateVnd: 1100000,
    evComplianceNote: null,
  },
  {
    slug: 'hyundai-accent',
    displayName: 'Hyundai Accent',
    fuelType: FuelType.GASOLINE,
    seats: 5,
    baseRateVnd: 650000,
    evComplianceNote: null,
  },
  {
    slug: 'kia-carnival',
    displayName: 'Kia Carnival',
    fuelType: FuelType.DIESEL,
    seats: 7,
    baseRateVnd: 1900000,
    evComplianceNote: null,
  },
];

@Injectable()
export class SeoService {
  private readonly leads: LongTermLeadRecord[] = [];

  constructor(
    private readonly vehiclesService: VehiclesService,
    private readonly systemConfigService: SystemConfigService,
  ) {}

  private computeAllInDaily(baseVnd: number): number {
    const cR = this.systemConfigService.getNumber('pricing.commission.renter_rate');
    const dailyInsurance = this.systemConfigService.getInteger('pricing.insurance.daily_rate_vnd');
    return baseVnd + Math.round(baseVnd * cR) + dailyInsurance;
  }

  listDistricts() {
    const allVehicles = this.vehiclesService.searchVehicles({}).items;
    const minAllInFallback = this.computeAllInDaily(700000);

    return HCM_DISTRICTS.map((district) => {
      const matched = allVehicles.filter((v) => v.districtSlug === district.slug);
      const startingDailyAllInVnd =
        matched.length > 0
          ? Math.min(...matched.map((v) => v.dailyAllInVnd))
          : minAllInFallback;
      return {
        slug: district.slug,
        nameVi: district.nameVi,
        vehicleCount: matched.length,
        startingDailyAllInVnd,
      };
    });
  }

  listModels() {
    return POPULAR_MODELS.map((model) => ({
      slug: model.slug,
      displayName: model.displayName,
      fuelType: model.fuelType,
      seats: model.seats,
      startingDailyAllInVnd: this.computeAllInDaily(model.baseRateVnd),
      evComplianceNote: model.evComplianceNote,
    }));
  }

  listVehicles(filters: { district?: string; model?: string }) {
    return this.vehiclesService.searchVehicles({
      districtSlug: filters.district,
      modelSlug: filters.model,
    }).items;
  }

  submitLongTermLead(input: {
    fullName: string;
    phoneNumber: string;
    preferredDurationMonths: number;
    preferredModel?: string;
    district?: string;
    note?: string;
  }): LongTermLeadRecord {
    if (!input.fullName?.trim() || !input.phoneNumber?.trim() || input.preferredDurationMonths < 1) {
      throw new BadRequestException({
        code: 'INVALID_LEAD_PAYLOAD',
        message: 'fullName, phoneNumber, and preferredDurationMonths (>= 1) are required.',
      });
    }

    const record: LongTermLeadRecord = {
      leadId: randomUUID(),
      fullName: input.fullName.trim(),
      phoneNumber: input.phoneNumber.trim(),
      preferredDurationMonths: Math.round(input.preferredDurationMonths),
      preferredModel: input.preferredModel?.trim() ?? null,
      district: input.district?.trim() ?? null,
      note: input.note?.trim() ?? null,
      status: 'RECEIVED',
      receivedAt: new Date().toISOString(),
    };
    this.leads.push(record);
    return record;
  }

  listLeads(): readonly LongTermLeadRecord[] {
    return [...this.leads];
  }
}
