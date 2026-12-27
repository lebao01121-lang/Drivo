import { Injectable } from '@nestjs/common';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';

export interface CityConfigRecord {
  cityCode: 'SGN' | 'HAN';
  nameVi: string;
  active: boolean;
  centerLat: number;
  centerLng: number;
  rescueHotline: string;
  promoBudgetVnd: number;
}

@Injectable()
export class MultiCityService {
  constructor(private readonly featureFlagsService: FeatureFlagsService) {}

  listCities(): CityConfigRecord[] {
    const hanoiEnabled = this.featureFlagsService.isEnabled('flag_gate1_hanoi_expansion');
    return [
      {
        cityCode: 'SGN',
        nameVi: 'TP. Hồ Chí Minh',
        active: true,
        centerLat: 10.7769,
        centerLng: 106.7009,
        rescueHotline: '1900-6868-01',
        promoBudgetVnd: 150000000,
      },
      {
        cityCode: 'HAN',
        nameVi: 'Hà Nội',
        active: hanoiEnabled,
        centerLat: 21.0285,
        centerLng: 105.8542,
        rescueHotline: '1900-6868-02',
        promoBudgetVnd: 100000000,
      },
    ];
  }

  isCityActive(cityCode: 'SGN' | 'HAN'): boolean {
    const city = this.listCities().find((c) => c.cityCode === cityCode);
    return Boolean(city?.active);
  }
}
