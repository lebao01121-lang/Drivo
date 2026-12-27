import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

import 'renter_home_entities.dart';
import 'vehicle_search_list_entities.dart';

export 'renter_home_entities.dart';
export 'vehicle_search_list_entities.dart';

enum VehicleTransmission { at, mt }

enum VehicleFuelType { gasoline, diesel, hybrid, ev }

enum VehicleSegmentType { standard, luxury }

enum DiscoveryViewMode { list, map }

@immutable
final class DiscoveryVehicle {
  const DiscoveryVehicle({
    required this.id,
    required this.title,
    required this.district,
    required this.latitude,
    required this.longitude,
    required this.isP2pBlurred,
    required this.blurRadiusMeters,
    required this.transmission,
    required this.fuelType,
    required this.seats,
    required this.segment,
    required this.dailyBaseRateVnd,
    required this.dailyAllInVnd,
    required this.standardTripTotalVnd,
    required this.standardTripDays,
    required this.instantBookEnabled,
    required this.calendarHealthScore,
    required this.deliveryAvailable,
    this.cityCode = 'SGN',
    this.batteryCapacityKwh,
    this.evRangeKm,
    this.evChargingPort,
    this.evOwnerChargingPolicyVi,
    this.isStaffedFleet = false,
    this.estimated12hCm1Vnd = 0,
    this.hasActiveGps = true,
    this.ownerZeroDepositOptIn = false,
    this.hasStableTier2Keyless = false,
    this.estimatedHourlyCm1Vnd = 0,
    this.iotBoxId,
  });

  final String id;
  final String title;
  final String district;
  final String cityCode;
  final double latitude;
  final double longitude;
  final bool isP2pBlurred;
  final int blurRadiusMeters;
  final VehicleTransmission transmission;
  final VehicleFuelType fuelType;
  final int seats;
  final VehicleSegmentType segment;
  final double? batteryCapacityKwh;
  final int? evRangeKm;
  final String? evChargingPort;
  final String? evOwnerChargingPolicyVi;
  final int dailyBaseRateVnd;
  final int dailyAllInVnd;
  final int standardTripTotalVnd;
  final int standardTripDays;
  final bool instantBookEnabled;
  final double calendarHealthScore;
  final bool deliveryAvailable;
  final bool isStaffedFleet;
  final int estimated12hCm1Vnd;
  final bool hasActiveGps;
  final bool ownerZeroDepositOptIn;
  final bool hasStableTier2Keyless;
  final int estimatedHourlyCm1Vnd;
  final String? iotBoxId;

  bool get isEv => fuelType == VehicleFuelType.ev;
  bool get is12hPackageEligible => isStaffedFleet && estimated12hCm1Vnd > 0;
  bool get isHourly4h8hEligible =>
      hasStableTier2Keyless && estimatedHourlyCm1Vnd > 0;
}

/// Bộ lọc tìm kiếm MVP + V1.5 (Multi-city SGN/HAN, bộ lọc xe điện EV nâng cao: tầm hoạt động, cổng sạc, dung lượng pin).
@immutable
final class DiscoveryFilter {
  const DiscoveryFilter({
    required this.locationQuery,
    required this.pickupAtUtc,
    required this.returnAtUtc,
    this.cityCode = 'SGN',
    this.transmission,
    this.fuelType,
    this.minSeats,
    this.maxDailyAllInVnd,
    this.minEvRangeKm,
    this.chargingPort,
    this.minBatteryKwh,
    this.instantBookOnly = false,
    this.viewMode = DiscoveryViewMode.list,
  });

  factory DiscoveryFilter.hcmcDefault({int standardDays = 3}) {
    final basePickup = DateTime.utc(2026, 12, 20, 2, 0);
    return DiscoveryFilter(
      locationQuery: 'TP.HCM',
      cityCode: 'SGN',
      pickupAtUtc: basePickup,
      returnAtUtc: basePickup.add(Duration(days: standardDays)),
    );
  }

  final String locationQuery;
  final String cityCode;
  final DateTime pickupAtUtc;
  final DateTime returnAtUtc;
  final VehicleTransmission? transmission;
  final VehicleFuelType? fuelType;
  final int? minSeats;
  final int? maxDailyAllInVnd;
  final int? minEvRangeKm;
  final String? chargingPort;
  final double? minBatteryKwh;
  final bool instantBookOnly;
  final DiscoveryViewMode viewMode;

  /// Số ngày thuê tính tròn theo khối 24h (tối thiểu 1 ngày).
  int get rentalDays24hBlock {
    final hours = returnAtUtc.difference(pickupAtUtc).inHours;
    if (hours <= 0) {
      return 1;
    }
    return ((hours + 23) ~/ 24).clamp(1, 30);
  }

  DiscoveryFilter copyWith({
    String? locationQuery,
    String? cityCode,
    DateTime? pickupAtUtc,
    DateTime? returnAtUtc,
    VehicleTransmission? transmission,
    bool clearTransmission = false,
    VehicleFuelType? fuelType,
    bool clearFuelType = false,
    int? minSeats,
    bool clearMinSeats = false,
    int? maxDailyAllInVnd,
    bool clearMaxPrice = false,
    int? minEvRangeKm,
    bool clearMinEvRange = false,
    String? chargingPort,
    bool clearChargingPort = false,
    double? minBatteryKwh,
    bool clearMinBattery = false,
    bool? instantBookOnly,
    DiscoveryViewMode? viewMode,
  }) {
    return DiscoveryFilter(
      locationQuery: locationQuery ?? this.locationQuery,
      cityCode: cityCode ?? this.cityCode,
      pickupAtUtc: pickupAtUtc ?? this.pickupAtUtc,
      returnAtUtc: returnAtUtc ?? this.returnAtUtc,
      transmission: clearTransmission
          ? null
          : (transmission ?? this.transmission),
      fuelType: clearFuelType ? null : (fuelType ?? this.fuelType),
      minSeats: clearMinSeats ? null : (minSeats ?? this.minSeats),
      maxDailyAllInVnd: clearMaxPrice
          ? null
          : (maxDailyAllInVnd ?? this.maxDailyAllInVnd),
      minEvRangeKm: clearMinEvRange
          ? null
          : (minEvRangeKm ?? this.minEvRangeKm),
      chargingPort: clearChargingPort
          ? null
          : (chargingPort ?? this.chargingPort),
      minBatteryKwh: clearMinBattery
          ? null
          : (minBatteryKwh ?? this.minBatteryKwh),
      instantBookOnly: instantBookOnly ?? this.instantBookOnly,
      viewMode: viewMode ?? this.viewMode,
    );
  }
}

/// Nghiệp vụ lọc danh sách xe thuần Dart (MVP + V1.5 Multi-city & EV nâng cao).
final class FilterDiscoveryVehiclesUseCase {
  const FilterDiscoveryVehiclesUseCase();

  List<DiscoveryVehicle> execute({
    required List<DiscoveryVehicle> vehicles,
    required DiscoveryFilter filter,
  }) {
    final query = filter.locationQuery.trim().toLowerCase();
    final targetCity = filter.cityCode.trim().toUpperCase();
    return vehicles
        .where((vehicle) {
          if (targetCity.isNotEmpty &&
              vehicle.cityCode.toUpperCase() != targetCity) {
            return false;
          }
          if (filter.transmission != null &&
              vehicle.transmission != filter.transmission) {
            return false;
          }
          if (filter.fuelType != null && vehicle.fuelType != filter.fuelType) {
            return false;
          }
          if (filter.minSeats != null && vehicle.seats < filter.minSeats!) {
            return false;
          }
          if (filter.maxDailyAllInVnd != null &&
              vehicle.dailyAllInVnd > filter.maxDailyAllInVnd!) {
            return false;
          }
          if (filter.instantBookOnly && !vehicle.instantBookEnabled) {
            return false;
          }
          if (filter.minEvRangeKm != null) {
            if (!vehicle.isEv ||
                (vehicle.evRangeKm ?? 0) < filter.minEvRangeKm!) {
              return false;
            }
          }
          if (filter.chargingPort != null && filter.chargingPort!.isNotEmpty) {
            if (!vehicle.isEv ||
                (vehicle.evChargingPort ?? '').toUpperCase() !=
                    filter.chargingPort!.toUpperCase()) {
              return false;
            }
          }
          if (filter.minBatteryKwh != null) {
            if (!vehicle.isEv ||
                (vehicle.batteryCapacityKwh ?? 0) < filter.minBatteryKwh!) {
              return false;
            }
          }
          if (query.isNotEmpty &&
              query != 'tp.hcm' &&
              query != 'tp. hồ chí minh' &&
              query != 'ho chi minh city' &&
              query != 'hà nội' &&
              query != 'hanoi' &&
              query != 'đà nẵng' &&
              query != 'da nang' &&
              query != 'nha trang' &&
              query != 'phú quốc' &&
              query != 'phu quoc' &&
              !vehicle.district.toLowerCase().contains(query) &&
              !vehicle.title.toLowerCase().contains(query)) {
            return false;
          }
          return true;
        })
        .toList(growable: false);
  }
}

abstract interface class DiscoveryRepository {
  Future<Result<List<DiscoveryVehicle>>> searchVehicles({
    required DiscoveryFilter filter,
    required double renterServiceFeeRate,
    required int dailyInsuranceRateVnd,
    required int blurRadiusMeters,
    required int standardTripDays,
  });

  DiscoveryVehicle? findCachedById(String vehicleId);

  UserTrustSummary getUserTrustSummary();

  List<DiscoveryAreaOption> getSupportedAreas();

  List<String> getPickupAddressPresets(String cityCode);

  List<VehicleSummaryCard> getHomeVehicleCatalog();

  List<VehicleSearchCardItem> getSearchVehicleCatalog({
    required int rentalDays24h,
    required bool userZeroDepositUnlocked,
    required bool serverZeroDepositEnabled,
    required double instantBookMinCalendarHealth,
    required int standardDepositVnd,
    required int luxuryDepositVnd,
    required int p2pBlurRadiusMeters,
  });
}
