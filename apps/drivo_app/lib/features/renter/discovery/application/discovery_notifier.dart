import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/feature_flags_provider.dart';
import '../../../../core/config/system_config_provider.dart';
import '../../../growth/application/growth_notifier.dart';
import '../../../growth/domain/growth_entities.dart';
import '../data/discovery_repository_impl.dart';
import '../domain/discovery_entities.dart';

@immutable
final class DiscoveryState {
  const DiscoveryState({
    required this.filter,
    required this.allVehicles,
    required this.filteredVehicles,
    this.isLoading = false,
  });

  final DiscoveryFilter filter;
  final List<DiscoveryVehicle> allVehicles;
  final List<DiscoveryVehicle> filteredVehicles;
  final bool isLoading;

  DiscoveryState copyWith({
    DiscoveryFilter? filter,
    List<DiscoveryVehicle>? allVehicles,
    List<DiscoveryVehicle>? filteredVehicles,
    bool? isLoading,
  }) {
    return DiscoveryState(
      filter: filter ?? this.filter,
      allVehicles: allVehicles ?? this.allVehicles,
      filteredVehicles: filteredVehicles ?? this.filteredVehicles,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

final class DiscoveryNotifier extends Notifier<DiscoveryState> {
  static const FilterDiscoveryVehiclesUseCase _filterUseCase =
      FilterDiscoveryVehiclesUseCase();

  @override
  DiscoveryState build() {
    final config = ref.watch(systemConfigProvider);
    final selectedCity = ref.read(selectedCityProvider);
    final standardDays = config.standardTripDays > 0
        ? config.standardTripDays
        : 3;
    final initialFilter =
        DiscoveryFilter.hcmcDefault(standardDays: standardDays).copyWith(
          cityCode: selectedCity.apiCode,
          locationQuery: selectedCity == DrivoCityCode.han
              ? 'Hà Nội'
              : 'TP.HCM',
        );

    final blurRadius = config.p2pPrivacyBlurRadiusMeters > 0
        ? config.p2pPrivacyBlurRadiusMeters
        : 500;
    final serviceRate = config.renterServiceFeeRate;
    final insuranceDaily = config.dailyInsuranceRateVnd;

    final seedVehicles = _seedSyncCatalog(
      renterServiceFeeRate: serviceRate,
      dailyInsuranceRateVnd: insuranceDaily,
      blurRadiusMeters: blurRadius,
      days: standardDays,
    );

    return DiscoveryState(
      filter: initialFilter,
      allVehicles: seedVehicles,
      filteredVehicles: _filterUseCase.execute(
        vehicles: seedVehicles,
        filter: initialFilter,
      ),
    );
  }

  List<DiscoveryVehicle> _seedSyncCatalog({
    required double renterServiceFeeRate,
    required int dailyInsuranceRateVnd,
    required int blurRadiusMeters,
    required int days,
  }) {
    int allIn(int base) {
      final raw =
          base + (base * renterServiceFeeRate).round() + dailyInsuranceRateVnd;
      return ((raw + 5000) ~/ 10000) * 10000;
    }

    final xpander = allIn(850000);
    final vf8 = allIn(1050000);
    final accentMt = allIn(680000);
    final carnival = allIn(1550000);
    final hanVeloz = allIn(900000);
    final hanVf9 = allIn(1350000);
    final dadVf6 = allIn(920000);
    final cxrXpander = allIn(860000);
    final pqcVfe34 = allIn(880000);

    return <DiscoveryVehicle>[
      DiscoveryVehicle(
        id: 'veh_hcmc_xpander_01',
        title: 'Mitsubishi Xpander AT · 7 chỗ (Mẫu)',
        district: 'Quận 7, TP.HCM',
        cityCode: 'SGN',
        latitude: 10.7340,
        longitude: 106.7218,
        isP2pBlurred: true,
        blurRadiusMeters: blurRadiusMeters,
        transmission: VehicleTransmission.at,
        fuelType: VehicleFuelType.gasoline,
        seats: 7,
        segment: VehicleSegmentType.standard,
        dailyBaseRateVnd: 850000,
        dailyAllInVnd: xpander,
        standardTripTotalVnd: xpander * days,
        standardTripDays: days,
        instantBookEnabled: true,
        calendarHealthScore: 94.0,
        deliveryAvailable: true,
        isStaffedFleet: true,
        estimated12hCm1Vnd: 115000,
        hasActiveGps: true,
        ownerZeroDepositOptIn: true,
        hasStableTier2Keyless: true,
        estimatedHourlyCm1Vnd: 92000,
        iotBoxId: 'IOT-T2-SGN-001',
      ),
      DiscoveryVehicle(
        id: 'veh_hcmc_vf8_02',
        title: 'VinFast VF 8 Eco · 5 chỗ EV',
        district: 'TP. Thủ Đức, TP.HCM',
        cityCode: 'SGN',
        latitude: 10.8045,
        longitude: 106.7336,
        isP2pBlurred: true,
        blurRadiusMeters: blurRadiusMeters,
        transmission: VehicleTransmission.at,
        fuelType: VehicleFuelType.ev,
        seats: 5,
        segment: VehicleSegmentType.standard,
        batteryCapacityKwh: 87.7,
        evRangeKm: 420,
        evChargingPort: 'CCS2_DC_AC',
        evOwnerChargingPolicyVi: 'Khách tự thanh toán chi phí sạc công cộng; đối soát ΔSoC theo đơn giá cấu hình.',
        dailyBaseRateVnd: 1050000,
        dailyAllInVnd: vf8,
        standardTripTotalVnd: vf8 * days,
        standardTripDays: days,
        instantBookEnabled: true,
        calendarHealthScore: 91.5,
        deliveryAvailable: true,
        isStaffedFleet: false,
        hasActiveGps: true,
        ownerZeroDepositOptIn: true,
        hasStableTier2Keyless: true,
        estimatedHourlyCm1Vnd: 110000,
        iotBoxId: 'IOT-T2-SGN-088',
      ),
      DiscoveryVehicle(
        id: 'veh_hcmc_accent_mt_03',
        title: 'Hyundai Accent MT · 5 chỗ Số sàn',
        district: 'Quận Tân Bình, TP.HCM',
        cityCode: 'SGN',
        latitude: 10.8015,
        longitude: 106.6526,
        isP2pBlurred: false,
        blurRadiusMeters: 0,
        transmission: VehicleTransmission.mt,
        fuelType: VehicleFuelType.gasoline,
        seats: 5,
        segment: VehicleSegmentType.standard,
        dailyBaseRateVnd: 680000,
        dailyAllInVnd: accentMt,
        standardTripTotalVnd: accentMt * days,
        standardTripDays: days,
        instantBookEnabled: false,
        calendarHealthScore: 76.0,
        deliveryAvailable: false,
        isStaffedFleet: true,
        estimated12hCm1Vnd: 88000,
        hasActiveGps: true,
      ),
      DiscoveryVehicle(
        id: 'veh_hcmc_carnival_lux_04',
        title: 'Kia Carnival Signature · 7 chỗ Cao cấp',
        district: 'Quận 1, TP.HCM',
        cityCode: 'SGN',
        latitude: 10.7757,
        longitude: 106.7004,
        isP2pBlurred: false,
        blurRadiusMeters: 0,
        transmission: VehicleTransmission.at,
        fuelType: VehicleFuelType.diesel,
        seats: 7,
        segment: VehicleSegmentType.luxury,
        dailyBaseRateVnd: 1550000,
        dailyAllInVnd: carnival,
        standardTripTotalVnd: carnival * days,
        standardTripDays: days,
        instantBookEnabled: true,
        calendarHealthScore: 96.0,
        deliveryAvailable: true,
        isStaffedFleet: true,
        estimated12hCm1Vnd: 210000,
        hasActiveGps: true,
        ownerZeroDepositOptIn: false,
      ),
      DiscoveryVehicle(
        id: 'veh_han_veloz_05',
        title: 'Toyota Veloz Cross AT · 7 chỗ Hà Nội',
        district: 'Quận Cầu Giấy, Hà Nội',
        cityCode: 'HAN',
        latitude: 21.0362,
        longitude: 105.7906,
        isP2pBlurred: false,
        blurRadiusMeters: 0,
        transmission: VehicleTransmission.at,
        fuelType: VehicleFuelType.gasoline,
        seats: 7,
        segment: VehicleSegmentType.standard,
        dailyBaseRateVnd: 900000,
        dailyAllInVnd: hanVeloz,
        standardTripTotalVnd: hanVeloz * days,
        standardTripDays: days,
        instantBookEnabled: true,
        calendarHealthScore: 93.0,
        deliveryAvailable: true,
        isStaffedFleet: true,
        estimated12hCm1Vnd: 120000,
        hasActiveGps: true,
        ownerZeroDepositOptIn: true,
      ),
      DiscoveryVehicle(
        id: 'veh_han_vf9_06',
        title: 'VinFast VF 9 Eco · 7 chỗ EV Hà Nội',
        district: 'Quận Hoàn Kiếm, Hà Nội',
        cityCode: 'HAN',
        latitude: 21.0285,
        longitude: 105.8542,
        isP2pBlurred: true,
        blurRadiusMeters: blurRadiusMeters,
        transmission: VehicleTransmission.at,
        fuelType: VehicleFuelType.ev,
        seats: 7,
        segment: VehicleSegmentType.luxury,
        batteryCapacityKwh: 92.0,
        evRangeKm: 438,
        evChargingPort: 'CCS2_DC_AC',
        evOwnerChargingPolicyVi: 'Bàn giao mức pin >= 80%; đối soát ΔSoC theo đơn giá công khai (không áp dụng nhãn sạc miễn phí).',
        dailyBaseRateVnd: 1350000,
        dailyAllInVnd: hanVf9,
        standardTripTotalVnd: hanVf9 * days,
        standardTripDays: days,
        instantBookEnabled: true,
        calendarHealthScore: 95.0,
        deliveryAvailable: true,
        isStaffedFleet: true,
        estimated12hCm1Vnd: 185000,
        hasActiveGps: true,
        ownerZeroDepositOptIn: true,
        hasStableTier2Keyless: true,
        estimatedHourlyCm1Vnd: 145000,
        iotBoxId: 'IOT-T2-HAN-006',
      ),
      DiscoveryVehicle(
        id: 'veh_dad_vf6_07',
        title: 'VinFast VF 6 Plus · 5 chỗ EV Đà Nẵng',
        district: 'Quận Hải Châu, Đà Nẵng',
        cityCode: 'DAD',
        latitude: 16.0544,
        longitude: 108.2022,
        isP2pBlurred: false,
        blurRadiusMeters: 0,
        transmission: VehicleTransmission.at,
        fuelType: VehicleFuelType.ev,
        seats: 5,
        segment: VehicleSegmentType.standard,
        batteryCapacityKwh: 59.6,
        evRangeKm: 381,
        evChargingPort: 'CCS2_DC_AC',
        evOwnerChargingPolicyVi: 'Đối soát ΔSoC theo cấu hình hoặc Telemetry OEM (không gắn nhãn sạc miễn phí).',
        dailyBaseRateVnd: 920000,
        dailyAllInVnd: dadVf6,
        standardTripTotalVnd: dadVf6 * days,
        standardTripDays: days,
        instantBookEnabled: true,
        calendarHealthScore: 94.0,
        deliveryAvailable: true,
        isStaffedFleet: true,
        estimated12hCm1Vnd: 110000,
        hasActiveGps: true,
        ownerZeroDepositOptIn: true,
        hasStableTier2Keyless: true,
        estimatedHourlyCm1Vnd: 95000,
        iotBoxId: 'IOT-T2-DAD-007',
      ),
      DiscoveryVehicle(
        id: 'veh_cxr_xpander_08',
        title: 'Mitsubishi Xpander Cross · 7 chỗ Nha Trang',
        district: 'TP. Nha Trang, Khánh Hòa',
        cityCode: 'CXR',
        latitude: 12.2388,
        longitude: 109.1967,
        isP2pBlurred: true,
        blurRadiusMeters: blurRadiusMeters,
        transmission: VehicleTransmission.at,
        fuelType: VehicleFuelType.gasoline,
        seats: 7,
        segment: VehicleSegmentType.standard,
        dailyBaseRateVnd: 860000,
        dailyAllInVnd: cxrXpander,
        standardTripTotalVnd: cxrXpander * days,
        standardTripDays: days,
        instantBookEnabled: true,
        calendarHealthScore: 92.0,
        deliveryAvailable: true,
        isStaffedFleet: true,
        estimated12hCm1Vnd: 95000,
        hasActiveGps: true,
      ),
      DiscoveryVehicle(
        id: 'veh_pqc_vfe34_09',
        title: 'VinFast VF e34 · 5 chỗ EV Phú Quốc',
        district: 'TP. Phú Quốc, Kiên Giang',
        cityCode: 'PQC',
        latitude: 10.2899,
        longitude: 103.9840,
        isP2pBlurred: false,
        blurRadiusMeters: 0,
        transmission: VehicleTransmission.at,
        fuelType: VehicleFuelType.ev,
        seats: 5,
        segment: VehicleSegmentType.standard,
        batteryCapacityKwh: 41.9,
        evRangeKm: 318,
        evChargingPort: 'CCS2_DC_AC',
        evOwnerChargingPolicyVi: 'Khách tự thanh toán phí sạc thực tế theo hóa đơn trạm sạc đối tác.',
        dailyBaseRateVnd: 880000,
        dailyAllInVnd: pqcVfe34,
        standardTripTotalVnd: pqcVfe34 * days,
        standardTripDays: days,
        instantBookEnabled: true,
        calendarHealthScore: 93.5,
        deliveryAvailable: true,
        isStaffedFleet: true,
        estimated12hCm1Vnd: 98000,
        hasActiveGps: true,
        hasStableTier2Keyless: true,
        estimatedHourlyCm1Vnd: 84000,
        iotBoxId: 'IOT-T2-PQC-009',
      ),
    ];
  }

  void updateFilter(DiscoveryFilter nextFilter) {
    state = state.copyWith(
      filter: nextFilter,
      filteredVehicles: _filterUseCase.execute(
        vehicles: state.allVehicles,
        filter: nextFilter,
      ),
    );
  }

  void switchCity(DrivoCityCode city) {
    final ok = ref.read(selectedCityProvider.notifier).selectCity(city);
    if (!ok) {
      return;
    }
    updateFilter(
      state.filter.copyWith(
        cityCode: city.apiCode,
        locationQuery: city == DrivoCityCode.han ? 'Hà Nội' : 'TP.HCM',
      ),
    );
  }

  /// V2.0 WS 6: Chuyển đổi 5 thành phố trọng điểm (`SGN`, `HAN`, `DAD`, `CXR`, `PQC`).
  void switchScaleCity(DrivoScaleCity city) {
    if (city.code == 'SGN') {
      switchCity(DrivoCityCode.sgn);
      return;
    }
    if (city.code == 'HAN') {
      switchCity(DrivoCityCode.han);
      return;
    }
    updateFilter(
      state.filter.copyWith(cityCode: city.code, locationQuery: city.nameVi),
    );
  }

  void toggleViewMode() {
    final nextMode = state.filter.viewMode == DiscoveryViewMode.list
        ? DiscoveryViewMode.map
        : DiscoveryViewMode.list;
    updateFilter(state.filter.copyWith(viewMode: nextMode));
  }

  Future<void> refreshFromBackend() async {
    state = state.copyWith(isLoading: true);
    final config = ref.read(systemConfigProvider);
    final res = await ref
        .read(discoveryRepositoryProvider)
        .searchVehicles(
          filter: state.filter,
          renterServiceFeeRate: config.renterServiceFeeRate,
          dailyInsuranceRateVnd: config.dailyInsuranceRateVnd,
          blurRadiusMeters: config.p2pPrivacyBlurRadiusMeters,
          standardTripDays: config.standardTripDays,
        );
    if (!ref.mounted) {
      return;
    }
    res.when(
      success: (vehicles) {
        state = state.copyWith(
          isLoading: false,
          allVehicles: vehicles,
          filteredVehicles: _filterUseCase.execute(
            vehicles: vehicles,
            filter: state.filter,
          ),
        );
      },
      failure: (_) {
        state = state.copyWith(isLoading: false);
      },
    );
  }
}

final discoveryNotifierProvider =
    NotifierProvider.autoDispose<DiscoveryNotifier, DiscoveryState>(
      DiscoveryNotifier.new,
    );
