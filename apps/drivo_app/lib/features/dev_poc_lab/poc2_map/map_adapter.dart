import 'dart:math' as math;

import 'package:drivo_core/drivo_core.dart';
import 'package:flutter/foundation.dart';

/// Tọa độ địa lý WGS84.
@immutable
final class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;
}

/// Khung giới hạn tọa độ khung nhìn bản đồ.
@immutable
final class GeoBounds {
  const GeoBounds({
    required this.minLat,
    required this.maxLat,
    required this.minLng,
    required this.maxLng,
  });

  final double minLat;
  final double maxLat;
  final double minLng;
  final double maxLng;

  bool contains(double lat, double lng) {
    return lat >= minLat && lat <= maxLat && lng >= minLng && lng <= maxLng;
  }
}

/// Trạng thái camera bản đồ (tâm, mức zoom 10..17, khung tọa độ).
@immutable
final class MapCameraViewport {
  const MapCameraViewport({
    required this.center,
    required this.zoom,
    required this.bounds,
  });

  factory MapCameraViewport.hcmcDefault({double zoom = 12.2}) {
    const center = GeoPoint(10.7769, 106.7009);
    return MapCameraViewport(
      center: center,
      zoom: zoom,
      bounds: boundsFromCenter(center, zoom),
    );
  }

  final GeoPoint center;
  final double zoom;
  final GeoBounds bounds;

  static GeoBounds boundsFromCenter(GeoPoint center, double zoom) {
    final latSpan = 360.0 / math.pow(2.0, zoom) * 0.55;
    final lngSpan = latSpan * 1.15;
    return GeoBounds(
      minLat: center.latitude - latSpan / 2,
      maxLat: center.latitude + latSpan / 2,
      minLng: center.longitude - lngSpan / 2,
      maxLng: center.longitude + lngSpan / 2,
    );
  }

  MapCameraViewport copyWith({GeoPoint? center, double? zoom}) {
    final nextCenter = center ?? this.center;
    final nextZoom = (zoom ?? this.zoom).clamp(10.2, 16.8);
    return MapCameraViewport(
      center: nextCenter,
      zoom: nextZoom,
      bounds: boundsFromCenter(nextCenter, nextZoom),
    );
  }
}

/// Dữ liệu 1 pin xe trên bản đồ TP.HCM (giá All-in 2 lớp + trạng thái làm mờ P2P).
@immutable
final class MapVehiclePin {
  const MapVehiclePin({
    required this.id,
    required this.title,
    required this.district,
    required this.latitude,
    required this.longitude,
    required this.dailyAllInVnd,
    required this.isP2p,
    required this.transmission,
    required this.fuelType,
    required this.instantBook,
  });

  final String id;
  final String title;
  final String district;
  final double latitude;
  final double longitude;
  final int dailyAllInVnd;
  final bool isP2p;
  final String transmission;
  final String fuelType;
  final bool instantBook;

  String get compactPriceLabel => Money.vnd(dailyAllInVnd).formatCompact();
}

/// Cụm xe gom theo lưới không gian GeoJSON khi zoom ở mức thấp.
@immutable
final class MapClusterNode {
  const MapClusterNode({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.count,
    required this.minPriceVnd,
    this.singleVehicle,
  });

  final String id;
  final double latitude;
  final double longitude;
  final int count;
  final int minPriceVnd;
  final MapVehiclePin? singleVehicle;

  bool get isCluster => count > 1;
}

/// Giao diện trừu tượng `MapAdapter` để đổi giữa Vietmap/MapLibre GL và tầng Canvas GPU
/// mà không phụ thuộc chặt vào SDK bản đồ cụ thể.
abstract interface class DrivoMapAdapter {
  String get adapterName;
  String get styleUrl;
  bool get hasVendorTokenConfigured;

  List<MapClusterNode> clusterForViewport({
    required List<MapVehiclePin> vehicles,
    required MapCameraViewport viewport,
  });
}

@immutable
final class DistrictSeed {
  const DistrictSeed(this.name, this.lat, this.lng, this.spread);

  final String name;
  final double lat;
  final double lng;
  final double spread;
}

/// Bộ sinh 2.000 xe TP.HCM thực tế + thuật toán gom cụm không gian O(N) tương thích GeoJSON.
final class VietmapSpatialClusterEngine implements DrivoMapAdapter {
  const VietmapSpatialClusterEngine({
    required this.styleUrl,
    this.vendorToken = '',
  });

  @override
  final String styleUrl;

  final String vendorToken;

  @override
  String get adapterName => hasVendorTokenConfigured
      ? 'Vietmap GL Ready · GPU Symbol Layer'
      : 'MapAdapter Canvas GPU · Vietmap Style Ready';

  @override
  bool get hasVendorTokenConfigured => vendorToken.trim().isNotEmpty;

  static const List<DistrictSeed> districts = <DistrictSeed>[
    DistrictSeed('Quận 1', 10.7757, 106.7004, 0.015),
    DistrictSeed('Quận 3', 10.7844, 106.6844, 0.014),
    DistrictSeed('Quận 7', 10.7340, 106.7218, 0.025),
    DistrictSeed('Bình Thạnh', 10.8038, 106.7091, 0.020),
    DistrictSeed('TP. Thủ Đức', 10.8494, 106.7537, 0.038),
    DistrictSeed('Tân Bình', 10.8015, 106.6526, 0.022),
    DistrictSeed('Phú Nhuận', 10.7992, 106.6803, 0.013),
    DistrictSeed('Gò Vấp', 10.8387, 106.6653, 0.024),
    DistrictSeed('Quận 10', 10.7746, 106.6675, 0.014),
    DistrictSeed('Thảo Điền (TP. Thủ Đức)', 10.8045, 106.7336, 0.016),
  ];

  static const List<String> _vehicleModels = <String>[
    'Mitsubishi Xpander AT',
    'Toyota Veloz Cross AT',
    'VinFast VF 5 Plus EV',
    'VinFast VF 8 Eco EV',
    'Honda City RS AT',
    'Mazda CX-5 AT',
    'Hyundai Accent AT',
    'Kia Carnival 7 chỗ',
    'Ford Everest Titanium',
    'Suzuki XL7 Hybrid',
  ];

  /// Tạo đúng `count` (mặc định 2.000) xe TP.HCM có tọa độ phân bố thực tế theo 10 khu vực.
  /// Đơn giá All-in sử dụng hệ số dịch vụ động đọc từ `SystemConfigState`.
  static List<MapVehiclePin> generateHcmcVehicles({
    int count = 2000,
    double renterServiceFeeRate = 0.06,
    int seed = 20261213,
  }) {
    final rng = math.Random(seed);
    // Các bậc giá thuê gốc phổ biến tại TP.HCM (mô phỏng payload từ Backend catalog).
    const baseTiers = <int>[
      650000,
      750000,
      850000,
      900000,
      1050000,
      1200000,
      1450000,
      1800000,
    ];
    final items = List<MapVehiclePin>.generate(count, (index) {
      final district = districts[index % districts.length];
      final angle = rng.nextDouble() * math.pi * 2;
      final distance = math.sqrt(rng.nextDouble()) * district.spread;
      final lat = district.lat + math.sin(angle) * distance;
      final lng = district.lng + math.cos(angle) * distance;

      final model = _vehicleModels[index % _vehicleModels.length];
      final isEv = model.contains('EV');
      final baseDaily = baseTiers[index % baseTiers.length];
      final allInDaily = (baseDaily * (1 + renterServiceFeeRate)).round();
      // Làm tròn về bội số 10.000đ để cache bitmap theo mức giá đạt tỷ lệ trúng cao.
      final roundedAllIn = ((allInDaily + 5000) ~/ 10000) * 10000;

      return MapVehiclePin(
        id: 'veh_hcmc_${(index + 1).toString().padLeft(4, '0')}',
        title: model,
        district: district.name,
        latitude: lat,
        longitude: lng,
        dailyAllInVnd: roundedAllIn,
        isP2p: index % 3 != 0,
        transmission: index % 9 == 0 ? 'MT' : 'AT',
        fuelType: isEv ? 'EV' : 'GASOLINE',
        instantBook: index % 4 != 0,
      );
    }, growable: false);

    return List<MapVehiclePin>.unmodifiable(items);
  }

  @override
  List<MapClusterNode> clusterForViewport({
    required List<MapVehiclePin> vehicles,
    required MapCameraViewport viewport,
  }) {
    final bounds = viewport.bounds;
    final latPad = (bounds.maxLat - bounds.minLat) * 0.15;
    final lngPad = (bounds.maxLng - bounds.minLng) * 0.15;
    final minLat = bounds.minLat - latPad;
    final maxLat = bounds.maxLat + latPad;
    final minLng = bounds.minLng - lngPad;
    final maxLng = bounds.maxLng + lngPad;

    // Khi zoom >= 14.3, hiển thị từng pin giá All-in riêng lẻ trong khung nhìn.
    if (viewport.zoom >= 14.3) {
      final visible = <MapClusterNode>[];
      for (final vehicle in vehicles) {
        if (vehicle.latitude < minLat ||
            vehicle.latitude > maxLat ||
            vehicle.longitude < minLng ||
            vehicle.longitude > maxLng) {
          continue;
        }
        visible.add(
          MapClusterNode(
            id: vehicle.id,
            latitude: vehicle.latitude,
            longitude: vehicle.longitude,
            count: 1,
            minPriceVnd: vehicle.dailyAllInVnd,
            singleVehicle: vehicle,
          ),
        );
      }
      return visible;
    }

    // Gom cụm theo lưới không gian O(N) tỷ lệ theo mức zoom (tương đương supercluster/GeoJSON).
    final cellSize = 0.24 / math.pow(2.0, viewport.zoom - 10.0);
    final buckets = <String, _ClusterAccumulator>{};

    for (final vehicle in vehicles) {
      if (vehicle.latitude < minLat ||
          vehicle.latitude > maxLat ||
          vehicle.longitude < minLng ||
          vehicle.longitude > maxLng) {
        continue;
      }
      final gx = (vehicle.longitude / cellSize).floor();
      final gy = (vehicle.latitude / cellSize).floor();
      final key = '$gx:$gy';
      final bucket = buckets.putIfAbsent(key, () => _ClusterAccumulator(key));
      bucket.add(vehicle);
    }

    return buckets.values
        .map((bucket) => bucket.toNode())
        .toList(growable: false);
  }
}

final class _ClusterAccumulator {
  _ClusterAccumulator(this.key);

  final String key;
  double sumLat = 0;
  double sumLng = 0;
  int count = 0;
  int minPrice = 1 << 60;
  MapVehiclePin? firstVehicle;

  void add(MapVehiclePin vehicle) {
    sumLat += vehicle.latitude;
    sumLng += vehicle.longitude;
    count++;
    if (vehicle.dailyAllInVnd < minPrice) {
      minPrice = vehicle.dailyAllInVnd;
    }
    firstVehicle ??= vehicle;
  }

  MapClusterNode toNode() {
    if (count == 1 && firstVehicle != null) {
      final vehicle = firstVehicle!;
      return MapClusterNode(
        id: vehicle.id,
        latitude: vehicle.latitude,
        longitude: vehicle.longitude,
        count: 1,
        minPriceVnd: vehicle.dailyAllInVnd,
        singleVehicle: vehicle,
      );
    }
    return MapClusterNode(
      id: 'cluster_$key',
      latitude: sumLat / count,
      longitude: sumLng / count,
      count: count,
      minPriceVnd: minPrice,
    );
  }
}
