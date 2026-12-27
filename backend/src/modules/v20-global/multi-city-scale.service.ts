import { Injectable } from '@nestjs/common';
import { CityCodeV2 } from '../../common/domain.enums';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';

export interface RescuePartnerRecord {
  partnerName: string;
  serviceType: 'TOWING_FLATBED' | 'EV_MOBILE_CHARGING' | 'LEGAL_POLICE_LIAISON';
  hotline24x7: string;
  latitude: number;
  longitude: number;
}

export interface CityV2ScaleConfigRecord {
  cityCode: CityCodeV2;
  nameVi: string;
  nameEn: string;
  active: boolean;
  centerLat: number;
  centerLng: number;
  dynamicPricingEnabled: boolean;
  rescuePartners24x7: RescuePartnerRecord[];
}

const CITY_CATALOG: Array<Omit<CityV2ScaleConfigRecord, 'active' | 'dynamicPricingEnabled'>> = [
  {
    cityCode: 'SGN',
    nameVi: 'TP. Hồ Chí Minh',
    nameEn: 'Ho Chi Minh City',
    centerLat: 10.7769,
    centerLng: 106.7009,
    rescuePartners24x7: [
      {
        partnerName: 'Cứu hộ 116 Sài Gòn 24/7',
        serviceType: 'TOWING_FLATBED',
        hotline24x7: '1900-6868-01',
        latitude: 10.7812,
        longitude: 106.7051,
      },
      {
        partnerName: 'EV Rescue South Mobile DC',
        serviceType: 'EV_MOBILE_CHARGING',
        hotline24x7: '1900-6868-11',
        latitude: 10.7321,
        longitude: 106.7219,
      },
    ],
  },
  {
    cityCode: 'HAN',
    nameVi: 'Hà Nội',
    nameEn: 'Hanoi',
    centerLat: 21.0285,
    centerLng: 105.8542,
    rescuePartners24x7: [
      {
        partnerName: 'Cứu hộ Giao thông Thủ Đô 24/7',
        serviceType: 'TOWING_FLATBED',
        hotline24x7: '1900-6868-02',
        latitude: 21.0315,
        longitude: 105.8492,
      },
      {
        partnerName: 'EV Rescue North Mobile DC',
        serviceType: 'EV_MOBILE_CHARGING',
        hotline24x7: '1900-6868-12',
        latitude: 21.0245,
        longitude: 105.7952,
      },
    ],
  },
  {
    cityCode: 'DAD',
    nameVi: 'Đà Nẵng',
    nameEn: 'Da Nang',
    centerLat: 16.0544,
    centerLng: 108.2022,
    rescuePartners24x7: [
      {
        partnerName: 'Cứu hộ Miền Trung Đà Nẵng 24/7',
        serviceType: 'TOWING_FLATBED',
        hotline24x7: '1900-6868-03',
        latitude: 16.0598,
        longitude: 108.2089,
      },
      {
        partnerName: 'Hỗ trợ Pháp lý & Cảnh sát Đà Nẵng',
        serviceType: 'LEGAL_POLICE_LIAISON',
        hotline24x7: '1900-6868-13',
        latitude: 16.0678,
        longitude: 108.2208,
      },
    ],
  },
  {
    cityCode: 'CXR',
    nameVi: 'Nha Trang (Khánh Hòa)',
    nameEn: 'Nha Trang',
    centerLat: 12.2388,
    centerLng: 109.1967,
    rescuePartners24x7: [
      {
        partnerName: 'Cứu hộ Khánh Hòa - Cam Ranh 24/7',
        serviceType: 'TOWING_FLATBED',
        hotline24x7: '1900-6868-04',
        latitude: 12.2441,
        longitude: 109.1922,
      },
    ],
  },
  {
    cityCode: 'PQC',
    nameVi: 'Phú Quốc (Kiên Giang)',
    nameEn: 'Phu Quoc',
    centerLat: 10.2194,
    centerLng: 103.9597,
    rescuePartners24x7: [
      {
        partnerName: 'Cứu hộ Đảo Ngọc Phú Quốc 24/7',
        serviceType: 'TOWING_FLATBED',
        hotline24x7: '1900-6868-05',
        latitude: 10.2232,
        longitude: 103.9631,
      },
      {
        partnerName: 'EV Mobile Rescue Phú Quốc',
        serviceType: 'EV_MOBILE_CHARGING',
        hotline24x7: '1900-6868-15',
        latitude: 10.2145,
        longitude: 103.9688,
      },
    ],
  },
];

@Injectable()
export class MultiCityScaleService {
  constructor(private readonly featureFlagsService: FeatureFlagsService) {}

  listFiveCities(): CityV2ScaleConfigRecord[] {
    const hanoiEnabled = this.featureFlagsService.isEnabled('flag_gate1_hanoi_expansion');
    return CITY_CATALOG.map((city) => ({
      ...city,
      active: city.cityCode === 'HAN' ? hanoiEnabled : true,
      dynamicPricingEnabled: this.featureFlagsService.isDynamicPricingEnabledForCity(city.cityCode),
    }));
  }
}
