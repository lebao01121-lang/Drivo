import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client_provider.dart';
import '../domain/discovery_entities.dart';
import 'vehicle_search_dto.dart';

/// DTO nội bộ tầng data/ cho thẻ xe Trang chủ trước khi ánh xạ sang entity domain.
final class VehicleSummaryDto {
  const VehicleSummaryDto({
    required this.id,
    required this.name,
    required this.modelYear,
    required this.dailyPriceVnd,
    required this.rating,
    required this.tripCount,
    required this.distanceKm,
    required this.locationBadge,
    required this.cityCode,
    required this.district,
    required this.seats,
    required this.isEv,
    required this.isZeroDepositEligible,
    required this.isInstantBook,
    required this.supportsDelivery,
    required this.badges,
    required this.illustrationKey,
    this.imageUrl,
  });

  final String id;
  final String name;
  final int modelYear;
  final int dailyPriceVnd;
  final double rating;
  final int tripCount;
  final double distanceKm;
  final String locationBadge;
  final String cityCode;
  final String district;
  final int seats;
  final bool isEv;
  final bool isZeroDepositEligible;
  final bool isInstantBook;
  final bool supportsDelivery;
  final List<VehicleBadgeKind> badges;
  final VehicleIllustrationKey illustrationKey;
  final String? imageUrl;

  VehicleSummaryCard toDomain() {
    return VehicleSummaryCard(
      id: id,
      name: name,
      modelYear: modelYear,
      dailyPrice: Money.vnd(dailyPriceVnd),
      rating: rating,
      tripCount: tripCount,
      distanceKm: distanceKm,
      locationBadge: locationBadge,
      cityCode: cityCode,
      district: district,
      seats: seats,
      isEv: isEv,
      isZeroDepositEligible: isZeroDepositEligible,
      isInstantBook: isInstantBook,
      supportsDelivery: supportsDelivery,
      badges: badges,
      illustrationKey: illustrationKey,
      imageUrl: imageUrl,
    );
  }
}

final class DiscoveryRepositoryImpl implements DiscoveryRepository {
  DiscoveryRepositoryImpl({required this.apiClient});

  final DrivoApiClient apiClient;
  List<DiscoveryVehicle> _lastCatalog = const <DiscoveryVehicle>[];
  CancelToken? _activeSearchToken;

  static const List<DiscoveryAreaOption> _supportedAreas =
      <DiscoveryAreaOption>[
        DiscoveryAreaOption(
          cityCode: 'SGN',
          displayName: 'TP. Hồ Chí Minh',
          defaultPickupAddress: 'Quận 2, TP. Thủ Đức, TP.HCM',
          statusNoteVi: 'Đang hoạt động • Giao xe tận nơi 24/7',
        ),
        DiscoveryAreaOption(
          cityCode: 'HAN',
          displayName: 'Hà Nội',
          defaultPickupAddress: 'Quận Hoàn Kiếm, Hà Nội',
          isRoadmapV15: true,
          statusNoteVi: 'Lộ trình mở rộng V1.5 (Gate 1)',
        ),
        DiscoveryAreaOption(
          cityCode: 'DAD',
          displayName: 'Đà Nẵng',
          defaultPickupAddress: 'Quận Hải Châu, Đà Nẵng',
          isRoadmapV15: true,
          statusNoteVi: 'Lộ trình mở rộng V2.0',
        ),
        DiscoveryAreaOption(
          cityCode: 'CXR',
          displayName: 'Nha Trang',
          defaultPickupAddress: 'Đường Trần Phú, Nha Trang',
          isRoadmapV15: true,
          statusNoteVi: 'Lộ trình mở rộng V2.0',
        ),
        DiscoveryAreaOption(
          cityCode: 'PQC',
          displayName: 'Phú Quốc',
          defaultPickupAddress: 'Dương Đông, Phú Quốc',
          isRoadmapV15: true,
          statusNoteVi: 'Lộ trình mở rộng V2.0',
        ),
      ];

  static const Map<String, List<String>> _pickupPresetsByCity =
      <String, List<String>>{
        'SGN': <String>[
          'Quận 2, TP. Thủ Đức, TP.HCM',
          'Quận 1, Trung tâm TP.HCM',
          'Quận 7, Phú Mỹ Hưng, TP.HCM',
          'Sân bay Tân Sơn Nhất, Quận Tân Bình',
          'Quận Bình Thạnh, Landmark 81',
          'Thảo Điền, TP. Thủ Đức, TP.HCM',
          'Quận 3, Hồ Con Rùa, TP.HCM',
          'Quận Phú Nhuận, Phan Xích Long, TP.HCM',
          'Quận 10, Vạn Hạnh Mall, TP.HCM',
          'Quận Gò Vấp, CityLand Park Hills, TP.HCM',
          'Quận Tân Phú, Aeon Mall, TP.HCM',
          'Quận 4, Bến Vân Đồn, TP.HCM',
          'Khu đô thị Sala, TP. Thủ Đức, TP.HCM',
        ],
        'HAN': <String>[
          'Quận Hoàn Kiếm, Hà Nội',
          'Quận Cầu Giấy, Hà Nội',
          'Sân bay Nội Bài, Hà Nội',
          'Quận Tây Hồ, Hồ Tây, Hà Nội',
          'Quận Đống Đa, Vincom Nguyễn Chí Thanh, Hà Nội',
          'Quận Nam Từ Liêm, Mỹ Đình, Hà Nội',
          'Quận Hai Bà Trưng, Times City, Hà Nội',
        ],
        'DAD': <String>[
          'Quận Hải Châu, Đà Nẵng',
          'Sân bay Quốc tế Đà Nẵng',
          'Quận Sơn Trà, Bãi biển Mỹ Khê, Đà Nẵng',
          'Quận Ngũ Hành Sơn, Non Nước, Đà Nẵng',
          'Quận Thanh Khê, Ga Đà Nẵng',
        ],
        'CXR': <String>[
          'Đường Trần Phú, Nha Trang',
          'Sân bay Quốc tế Cam Ranh',
          'Phường Lộc Thọ, Nha Trang',
        ],
        'PQC': <String>[
          'Dương Đông, Phú Quốc',
          'Sân bay Quốc tế Phú Quốc',
          'An Thới, Phú Quốc',
        ],
      };

  static const List<VehicleSummaryDto> _homeSeedDtos = <VehicleSummaryDto>[
    VehicleSummaryDto(
      id: 'veh_hcmc_vf6_01',
      name: 'VinFast VF 6 Plus',
      modelYear: 2024,
      dailyPriceVnd: 650000,
      rating: 4.9,
      tripCount: 182,
      distanceKm: 0.8,
      locationBadge: 'Giao tận nơi • 0.8 km',
      cityCode: 'SGN',
      district: 'Quận 2, TP. Thủ Đức, TP.HCM',
      seats: 5,
      isEv: true,
      isZeroDepositEligible: true,
      isInstantBook: true,
      supportsDelivery: true,
      badges: <VehicleBadgeKind>[
        VehicleBadgeKind.ev,
        VehicleBadgeKind.zeroDeposit,
      ],
      illustrationKey: VehicleIllustrationKey.vf6BlueSuv,
      imageUrl: 'asset:assets/images/vehicles/vf6_front.jpg',
    ),
    VehicleSummaryDto(
      id: 'veh_hcmc_vf3_02',
      name: 'VinFast VF 3 Base',
      modelYear: 2024,
      dailyPriceVnd: 450000,
      rating: 4.8,
      tripCount: 84,
      distanceKm: 1.2,
      locationBadge: 'Gần đây • 1.2 km',
      cityCode: 'SGN',
      district: 'Quận 2, TP. Thủ Đức, TP.HCM',
      seats: 4,
      isEv: true,
      isZeroDepositEligible: true,
      isInstantBook: true,
      supportsDelivery: false,
      badges: <VehicleBadgeKind>[VehicleBadgeKind.ev],
      illustrationKey: VehicleIllustrationKey.vf3YellowMiniSuv,
      imageUrl: 'asset:assets/images/vehicles/vf3_front.jpg',
    ),
    VehicleSummaryDto(
      id: 'veh_hcmc_cx5_03',
      name: 'Mazda CX-5 Premium',
      modelYear: 2023,
      dailyPriceVnd: 850000,
      rating: 4.8,
      tripCount: 92,
      distanceKm: 1.5,
      locationBadge: 'Giao tận nơi • 1.5 km',
      cityCode: 'SGN',
      district: 'Quận Bình Thạnh, TP.HCM',
      seats: 5,
      isEv: false,
      isZeroDepositEligible: true,
      isInstantBook: true,
      supportsDelivery: true,
      badges: <VehicleBadgeKind>[
        VehicleBadgeKind.gasoline,
        VehicleBadgeKind.instantBook,
      ],
      illustrationKey: VehicleIllustrationKey.cx5WhiteCrossover,
      imageUrl: 'asset:assets/images/vehicles/cx5_front.jpg',
    ),
    VehicleSummaryDto(
      id: 'veh_hcmc_xpander_01',
      name: 'Mitsubishi Xpander AT',
      modelYear: 2024,
      dailyPriceVnd: 990000,
      rating: 4.9,
      tripCount: 146,
      distanceKm: 2.6,
      locationBadge: 'Giao tận nơi • 2.6 km',
      cityCode: 'SGN',
      district: 'Quận 7, TP.HCM',
      seats: 7,
      isEv: false,
      isZeroDepositEligible: true,
      isInstantBook: true,
      supportsDelivery: true,
      badges: <VehicleBadgeKind>[
        VehicleBadgeKind.gasoline,
        VehicleBadgeKind.instantBook,
      ],
      illustrationKey: VehicleIllustrationKey.cx5WhiteCrossover,
      imageUrl: 'asset:assets/images/vehicles/xpander_front.jpg',
    ),
    VehicleSummaryDto(
      id: 'veh_hcmc_carnival_lux_04',
      name: 'Kia Carnival Signature',
      modelYear: 2024,
      dailyPriceVnd: 1730000,
      rating: 4.9,
      tripCount: 64,
      distanceKm: 3.1,
      locationBadge: 'Quận 1 • 3.1 km',
      cityCode: 'SGN',
      district: 'Quận 1, TP.HCM',
      seats: 7,
      isEv: false,
      isZeroDepositEligible: false,
      isInstantBook: true,
      supportsDelivery: true,
      badges: <VehicleBadgeKind>[
        VehicleBadgeKind.gasoline,
        VehicleBadgeKind.instantBook,
      ],
      illustrationKey: VehicleIllustrationKey.cx5WhiteCrossover,
      imageUrl: 'asset:assets/images/vehicles/carnival_front.jpg',
    ),
    VehicleSummaryDto(
      id: 'veh_han_vf9_06',
      name: 'VinFast VF 9 Eco',
      modelYear: 2024,
      dailyPriceVnd: 1350000,
      rating: 4.9,
      tripCount: 52,
      distanceKm: 1.1,
      locationBadge: 'Giao tận nơi • 1.1 km',
      cityCode: 'HAN',
      district: 'Quận Hoàn Kiếm, Hà Nội',
      seats: 7,
      isEv: true,
      isZeroDepositEligible: true,
      isInstantBook: true,
      supportsDelivery: true,
      badges: <VehicleBadgeKind>[
        VehicleBadgeKind.ev,
        VehicleBadgeKind.zeroDeposit,
      ],
      illustrationKey: VehicleIllustrationKey.vf6BlueSuv,
      imageUrl: 'asset:assets/images/vehicles/vf9_front.jpg',
    ),
    VehicleSummaryDto(
      id: 'veh_dad_vf6_07',
      name: 'VinFast VF 6 Plus',
      modelYear: 2024,
      dailyPriceVnd: 690000,
      rating: 4.9,
      tripCount: 47,
      distanceKm: 1.4,
      locationBadge: 'Giao tận nơi • 1.4 km',
      cityCode: 'DAD',
      district: 'Quận Hải Châu, Đà Nẵng',
      seats: 5,
      isEv: true,
      isZeroDepositEligible: true,
      isInstantBook: true,
      supportsDelivery: true,
      badges: <VehicleBadgeKind>[
        VehicleBadgeKind.ev,
        VehicleBadgeKind.zeroDeposit,
      ],
      illustrationKey: VehicleIllustrationKey.vf6BlueSuv,
      imageUrl: 'asset:assets/images/vehicles/vf6_showroom.jpg',
    ),
    VehicleSummaryDto(
      id: 'veh_cxr_vf6_08',
      name: 'VinFast VF 6 Plus',
      modelYear: 2024,
      dailyPriceVnd: 680000,
      rating: 4.9,
      tripCount: 38,
      distanceKm: 1.2,
      locationBadge: 'Giao tận nơi • 1.2 km',
      cityCode: 'CXR',
      district: 'Đường Trần Phú, Nha Trang',
      seats: 5,
      isEv: true,
      isZeroDepositEligible: true,
      isInstantBook: true,
      supportsDelivery: true,
      badges: <VehicleBadgeKind>[
        VehicleBadgeKind.ev,
        VehicleBadgeKind.zeroDeposit,
      ],
      illustrationKey: VehicleIllustrationKey.vf6BlueSuv,
      imageUrl: 'asset:assets/images/vehicles/vf6_front.jpg',
    ),
    VehicleSummaryDto(
      id: 'veh_pqc_vf3_09',
      name: 'VinFast VF 3 Base',
      modelYear: 2024,
      dailyPriceVnd: 490000,
      rating: 4.8,
      tripCount: 41,
      distanceKm: 1.0,
      locationBadge: 'Giao tận nơi • 1.0 km',
      cityCode: 'PQC',
      district: 'Dương Đông, Phú Quốc',
      seats: 4,
      isEv: true,
      isZeroDepositEligible: true,
      isInstantBook: true,
      supportsDelivery: true,
      badges: <VehicleBadgeKind>[
        VehicleBadgeKind.ev,
        VehicleBadgeKind.zeroDeposit,
      ],
      illustrationKey: VehicleIllustrationKey.vf3YellowMiniSuv,
      imageUrl: 'asset:assets/images/vehicles/vf3_front.jpg',
    ),
  ];

  @override
  UserTrustSummary getUserTrustSummary() {
    return const UserTrustSummary(
      firstName: 'Duy',
      ekycTrustScore: 98,
      maxTrustScore: 100,
      isZeroDepositUnlocked: true,
      isEkycVerified: true,
      unreadNotificationCount: 1,
    );
  }

  @override
  List<DiscoveryAreaOption> getSupportedAreas() => _supportedAreas;

  @override
  List<String> getPickupAddressPresets(String cityCode) {
    return _pickupPresetsByCity[cityCode.toUpperCase()] ??
        _pickupPresetsByCity['SGN']!;
  }

  static const List<VehicleSearchCardSeedDto> _searchSeedDtos =
      <VehicleSearchCardSeedDto>[
        VehicleSearchCardSeedDto(
          id: 'veh_hcmc_vf6_01',
          name: 'VinFast VF 6 Plus',
          modelYear: 2024,
          cityCode: 'SGN',
          district: 'Quận 2, TP. Thủ Đức, TP.HCM',
          latitude: 10.7872,
          longitude: 106.7498,
          isP2pBlurred: true,
          transmission: VehicleTransmission.at,
          fuelType: VehicleFuelType.ev,
          segment: VehicleSegmentType.standard,
          seats: 5,
          specHighlightVi: '399 km',
          rating: 4.9,
          tripCount: 182,
          ownerName: 'Nam Anh',
          isOwnerVneidVerified: true,
          distanceKm: 0.8,
          supportsDelivery: true,
          locationPillLabel: 'Giao tận nơi • 0.8 km',
          dailyAllInVnd: 650000,
          calendarHealthScore: 96.0,
          isInstantBook: true,
          isZeroDepositEligible: true,
          showZeroDepositTopBadge: true,
          emphasizeZeroDepositLine: true,
          featureTags: <String>['Bảo hiểm MIC', 'Camera 360'],
          illustrationKey: VehicleIllustrationKey.vf6BlueSuv,
          relevanceRank: 0,
          evRangeKm: 399,
          imageUrl: 'asset:assets/images/vehicles/vf6_front.jpg',
        ),
        VehicleSearchCardSeedDto(
          id: 'veh_hcmc_vf3_02',
          name: 'VinFast VF 3 Base',
          modelYear: 2024,
          cityCode: 'SGN',
          district: 'Quận 2, TP. Thủ Đức, TP.HCM',
          latitude: 10.7915,
          longitude: 106.7380,
          isP2pBlurred: true,
          transmission: VehicleTransmission.at,
          fuelType: VehicleFuelType.ev,
          segment: VehicleSegmentType.standard,
          seats: 4,
          specHighlightVi: '210 km',
          rating: 4.8,
          tripCount: 84,
          ownerName: 'Minh Đức',
          isOwnerVneidVerified: true,
          distanceKm: 1.2,
          supportsDelivery: false,
          locationPillLabel: 'Cách bạn • 1.2 km',
          dailyAllInVnd: 450000,
          calendarHealthScore: 93.0,
          isInstantBook: true,
          isZeroDepositEligible: true,
          showZeroDepositTopBadge: true,
          emphasizeZeroDepositLine: false,
          featureTags: <String>['Nhỏ gọn đi phố'],
          illustrationKey: VehicleIllustrationKey.vf3YellowMiniSuv,
          relevanceRank: 1,
          evRangeKm: 210,
          imageUrl: 'asset:assets/images/vehicles/vf3_front.jpg',
        ),
        VehicleSearchCardSeedDto(
          id: 'veh_hcmc_cx5_03',
          name: 'Mazda CX-5 Premium',
          modelYear: 2023,
          cityCode: 'SGN',
          district: 'Quận Bình Thạnh, TP.HCM',
          latitude: 10.7985,
          longitude: 106.7212,
          isP2pBlurred: true,
          transmission: VehicleTransmission.at,
          fuelType: VehicleFuelType.gasoline,
          segment: VehicleSegmentType.standard,
          seats: 5,
          specHighlightVi: 'Cửa sổ trời',
          rating: 4.8,
          tripCount: 92,
          ownerName: 'Tuấn Anh',
          isOwnerVneidVerified: true,
          distanceKm: 1.5,
          supportsDelivery: true,
          locationPillLabel: 'Cách bạn • 1.5 km',
          dailyAllInVnd: 850000,
          calendarHealthScore: 95.0,
          isInstantBook: true,
          isZeroDepositEligible: true,
          showZeroDepositTopBadge: false,
          emphasizeZeroDepositLine: false,
          featureTags: <String>['Xe gia đình'],
          illustrationKey: VehicleIllustrationKey.cx5WhiteCrossover,
          relevanceRank: 2,
          imageUrl: 'asset:assets/images/vehicles/cx5_front.jpg',
        ),
        VehicleSearchCardSeedDto(
          id: 'veh_hcmc_xpander_01',
          name: 'Mitsubishi Xpander AT',
          modelYear: 2024,
          cityCode: 'SGN',
          district: 'Quận 7, TP.HCM',
          latitude: 10.7340,
          longitude: 106.7218,
          isP2pBlurred: true,
          transmission: VehicleTransmission.at,
          fuelType: VehicleFuelType.gasoline,
          segment: VehicleSegmentType.standard,
          seats: 7,
          specHighlightVi: 'Rộng rãi',
          rating: 4.9,
          tripCount: 146,
          ownerName: 'Hoàng Long',
          isOwnerVneidVerified: true,
          distanceKm: 1.8,
          supportsDelivery: true,
          locationPillLabel: 'Giao tận nơi • 1.8 km',
          dailyAllInVnd: 990000,
          calendarHealthScore: 94.0,
          isInstantBook: true,
          isZeroDepositEligible: true,
          showZeroDepositTopBadge: false,
          emphasizeZeroDepositLine: true,
          featureTags: <String>['7 chỗ gia đình', 'Bảo hiểm MIC'],
          illustrationKey: VehicleIllustrationKey.cx5WhiteCrossover,
          relevanceRank: 3,
          imageUrl: 'asset:assets/images/vehicles/xpander_front.jpg',
        ),
        VehicleSearchCardSeedDto(
          id: 'veh_hcmc_accent_mt_03',
          name: 'Hyundai Accent MT',
          modelYear: 2023,
          cityCode: 'SGN',
          district: 'Quận Tân Bình, TP.HCM',
          latitude: 10.8015,
          longitude: 106.6526,
          isP2pBlurred: false,
          transmission: VehicleTransmission.mt,
          fuelType: VehicleFuelType.gasoline,
          segment: VehicleSegmentType.standard,
          seats: 5,
          specHighlightVi: 'Tiết kiệm',
          rating: 4.7,
          tripCount: 61,
          ownerName: 'Quốc Bảo',
          isOwnerVneidVerified: true,
          distanceKm: 2.4,
          supportsDelivery: false,
          locationPillLabel: 'Cách bạn • 2.4 km',
          dailyAllInVnd: 550000,
          calendarHealthScore: 76.0,
          isInstantBook: true,
          isZeroDepositEligible: false,
          showZeroDepositTopBadge: false,
          emphasizeZeroDepositLine: false,
          featureTags: <String>['Tiết kiệm xăng'],
          illustrationKey: VehicleIllustrationKey.cx5WhiteCrossover,
          relevanceRank: 4,
          imageUrl: 'asset:assets/images/vehicles/accent_front.jpg',
        ),
        VehicleSearchCardSeedDto(
          id: 'veh_hcmc_vf8_02',
          name: 'VinFast VF 8 Eco',
          modelYear: 2024,
          cityCode: 'SGN',
          district: 'TP. Thủ Đức, TP.HCM',
          latitude: 10.8045,
          longitude: 106.7336,
          isP2pBlurred: true,
          transmission: VehicleTransmission.at,
          fuelType: VehicleFuelType.ev,
          segment: VehicleSegmentType.standard,
          seats: 5,
          specHighlightVi: '420 km',
          rating: 4.9,
          tripCount: 73,
          ownerName: 'Ngọc Hân',
          isOwnerVneidVerified: true,
          distanceKm: 2.2,
          supportsDelivery: true,
          locationPillLabel: 'Giao tận nơi • 2.2 km',
          dailyAllInVnd: 1050000,
          calendarHealthScore: 91.5,
          isInstantBook: true,
          isZeroDepositEligible: true,
          showZeroDepositTopBadge: true,
          emphasizeZeroDepositLine: true,
          featureTags: <String>['Bảo hiểm MIC', 'Camera 360'],
          illustrationKey: VehicleIllustrationKey.vf6BlueSuv,
          relevanceRank: 5,
          evRangeKm: 420,
          imageUrl: 'asset:assets/images/vehicles/vf8_front.jpg',
        ),
        VehicleSearchCardSeedDto(
          id: 'veh_hcmc_carnival_lux_04',
          name: 'Kia Carnival Signature',
          modelYear: 2024,
          cityCode: 'SGN',
          district: 'Quận 1, TP.HCM',
          latitude: 10.7757,
          longitude: 106.7004,
          isP2pBlurred: false,
          transmission: VehicleTransmission.at,
          fuelType: VehicleFuelType.diesel,
          segment: VehicleSegmentType.luxury,
          seats: 7,
          specHighlightVi: 'Thương gia',
          rating: 4.9,
          tripCount: 64,
          ownerName: 'Minh Quân',
          isOwnerVneidVerified: true,
          distanceKm: 3.1,
          supportsDelivery: true,
          locationPillLabel: 'Giao tận nơi • 3.1 km',
          dailyAllInVnd: 1730000,
          calendarHealthScore: 96.0,
          isInstantBook: true,
          isZeroDepositEligible: false,
          showZeroDepositTopBadge: false,
          emphasizeZeroDepositLine: false,
          featureTags: <String>['Khoang thương gia'],
          illustrationKey: VehicleIllustrationKey.cx5WhiteCrossover,
          relevanceRank: 6,
          imageUrl: 'asset:assets/images/vehicles/carnival_front.jpg',
        ),
        VehicleSearchCardSeedDto(
          id: 'veh_han_vf9_06',
          name: 'VinFast VF 9 Eco',
          modelYear: 2024,
          cityCode: 'HAN',
          district: 'Quận Hoàn Kiếm, Hà Nội',
          latitude: 21.0285,
          longitude: 105.8542,
          isP2pBlurred: true,
          transmission: VehicleTransmission.at,
          fuelType: VehicleFuelType.ev,
          segment: VehicleSegmentType.standard,
          seats: 7,
          specHighlightVi: '438 km',
          rating: 4.9,
          tripCount: 52,
          ownerName: 'Nam Anh',
          isOwnerVneidVerified: true,
          distanceKm: 1.1,
          supportsDelivery: true,
          locationPillLabel: 'Giao tận nơi • 1.1 km',
          dailyAllInVnd: 1350000,
          calendarHealthScore: 95.0,
          isInstantBook: true,
          isZeroDepositEligible: true,
          showZeroDepositTopBadge: true,
          emphasizeZeroDepositLine: true,
          featureTags: <String>['Bảo hiểm MIC', '7 chỗ rộng rãi'],
          illustrationKey: VehicleIllustrationKey.vf6BlueSuv,
          relevanceRank: 0,
          evRangeKm: 438,
          imageUrl: 'asset:assets/images/vehicles/vf9_front.jpg',
        ),
        VehicleSearchCardSeedDto(
          id: 'veh_dad_vf6_07',
          name: 'VinFast VF 6 Plus',
          modelYear: 2024,
          cityCode: 'DAD',
          district: 'Quận Hải Châu, Đà Nẵng',
          latitude: 16.0544,
          longitude: 108.2022,
          isP2pBlurred: true,
          transmission: VehicleTransmission.at,
          fuelType: VehicleFuelType.ev,
          segment: VehicleSegmentType.standard,
          seats: 5,
          specHighlightVi: '399 km',
          rating: 4.9,
          tripCount: 47,
          ownerName: 'Minh Quân',
          isOwnerVneidVerified: true,
          distanceKm: 1.4,
          supportsDelivery: true,
          locationPillLabel: 'Giao tận nơi • 1.4 km',
          dailyAllInVnd: 690000,
          calendarHealthScore: 95.0,
          isInstantBook: true,
          isZeroDepositEligible: true,
          showZeroDepositTopBadge: true,
          emphasizeZeroDepositLine: true,
          featureTags: <String>['Bảo hiểm MIC', 'Camera 360'],
          illustrationKey: VehicleIllustrationKey.vf6BlueSuv,
          relevanceRank: 0,
          evRangeKm: 399,
          imageUrl: 'asset:assets/images/vehicles/vf6_showroom.jpg',
        ),
      ];

  @override
  List<VehicleSummaryCard> getHomeVehicleCatalog() {
    return _homeSeedDtos.map((dto) => dto.toDomain()).toList(growable: false);
  }

  @override
  List<VehicleSearchCardItem> getSearchVehicleCatalog({
    required int rentalDays24h,
    required bool userZeroDepositUnlocked,
    required bool serverZeroDepositEnabled,
    required double instantBookMinCalendarHealth,
    required int standardDepositVnd,
    required int luxuryDepositVnd,
    required int p2pBlurRadiusMeters,
  }) {
    return _searchSeedDtos
        .map(
          (dto) => dto.toDomain(
            rentalDays24h: rentalDays24h,
            userZeroDepositUnlocked: userZeroDepositUnlocked,
            serverZeroDepositEnabled: serverZeroDepositEnabled,
            instantBookMinCalendarHealth: instantBookMinCalendarHealth,
            standardDepositVnd: standardDepositVnd,
            luxuryDepositVnd: luxuryDepositVnd,
            p2pBlurRadiusMeters: p2pBlurRadiusMeters,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<Result<List<DiscoveryVehicle>>> searchVehicles({
    required DiscoveryFilter filter,
    required double renterServiceFeeRate,
    required int dailyInsuranceRateVnd,
    required int blurRadiusMeters,
    required int standardTripDays,
  }) async {
    _activeSearchToken?.cancel('Superseded by newer search filter');
    final token = CancelToken();
    _activeSearchToken = token;

    final response = await apiClient.searchVehicles(
      lat: filter.cityCode == 'HAN' ? 21.0285 : 10.7769,
      lng: filter.cityCode == 'HAN' ? 105.8542 : 106.7009,
      radiusMeters: 8000,
      cityCode: filter.cityCode,
      startAt: filter.pickupAtUtc,
      endAt: filter.returnAtUtc,
      transmission: filter.transmission?.name.toUpperCase(),
      fuelType: filter.fuelType?.name.toUpperCase(),
      seats: filter.minSeats,
      instantBookOnly: filter.instantBookOnly ? true : null,
      minRangeKm: filter.minEvRangeKm,
      chargingPort: filter.chargingPort,
      minBatteryKwh: filter.minBatteryKwh,
      cancelToken: token,
    );

    final days = standardTripDays > 0 ? standardTripDays : 3;
    final vehicles = response.when(
      success: (dto) {
        if (dto.items.isEmpty) {
          return _buildCatalogPreview(
            renterServiceFeeRate: renterServiceFeeRate,
            dailyInsuranceRateVnd: dailyInsuranceRateVnd,
            blurRadiusMeters: blurRadiusMeters,
            days: days,
          );
        }
        return dto.items
            .map(
              (item) => DiscoveryVehicle(
                id: item.id,
                title: item.title,
                district: 'TP.HCM',
                latitude: item.displayLatitude,
                longitude: item.displayLongitude,
                isP2pBlurred: item.isP2pBlurred,
                blurRadiusMeters: item.locationBlurRadiusMeters > 0
                    ? item.locationBlurRadiusMeters
                    : blurRadiusMeters,
                transmission: item.transmission.toUpperCase() == 'MT'
                    ? VehicleTransmission.mt
                    : VehicleTransmission.at,
                fuelType: _parseFuel(item.fuelType),
                seats: item.seats,
                segment: item.segment.toUpperCase() == 'LUXURY'
                    ? VehicleSegmentType.luxury
                    : VehicleSegmentType.standard,
                batteryCapacityKwh: item.batteryCapacityKwh,
                dailyBaseRateVnd: item.dailyBaseRateVnd,
                dailyAllInVnd: item.dailyAllInVnd,
                standardTripTotalVnd: item.standardTripTotalVnd > 0
                    ? item.standardTripTotalVnd
                    : item.dailyAllInVnd * days,
                standardTripDays: days,
                instantBookEnabled: item.instantBookEnabled,
                calendarHealthScore: item.calendarHealthScore,
                deliveryAvailable: item.deliveryAvailable,
              ),
            )
            .toList(growable: false);
      },
      failure: (_) => _buildCatalogPreview(
        renterServiceFeeRate: renterServiceFeeRate,
        dailyInsuranceRateVnd: dailyInsuranceRateVnd,
        blurRadiusMeters: blurRadiusMeters,
        days: days,
      ),
    );

    _lastCatalog = vehicles;
    return Success<List<DiscoveryVehicle>>(vehicles);
  }

  @override
  DiscoveryVehicle? findCachedById(String vehicleId) {
    for (final item in _lastCatalog) {
      if (item.id == vehicleId) {
        return item;
      }
    }
    final fallback = _buildCatalogPreview(
      renterServiceFeeRate: 0.06,
      dailyInsuranceRateVnd: 90000,
      blurRadiusMeters: 500,
      days: 3,
    );
    for (final item in fallback) {
      if (item.id == vehicleId) {
        return item;
      }
    }
    return fallback.first;
  }

  List<DiscoveryVehicle> _buildCatalogPreview({
    required double renterServiceFeeRate,
    required int dailyInsuranceRateVnd,
    required int blurRadiusMeters,
    required int days,
  }) {
    final blur = blurRadiusMeters > 0 ? blurRadiusMeters : 500;
    int allIn(int base) {
      final raw =
          base + (base * renterServiceFeeRate).round() + dailyInsuranceRateVnd;
      return ((raw + 5000) ~/ 10000) * 10000;
    }

    final xpanderDaily = allIn(850000);
    final accentMtDaily = allIn(680000);
    final vf8EvDaily = allIn(1050000);
    final carnivalLuxDaily = allIn(1550000);

    return <DiscoveryVehicle>[
      DiscoveryVehicle(
        id: 'veh_hcmc_vf6_01',
        title: 'VinFast VF 6 Plus (2024) · 5 chỗ EV',
        district: 'Quận 2, TP. Thủ Đức, TP.HCM',
        latitude: 10.7872,
        longitude: 106.7498,
        isP2pBlurred: true,
        blurRadiusMeters: blur,
        transmission: VehicleTransmission.at,
        fuelType: VehicleFuelType.ev,
        seats: 5,
        segment: VehicleSegmentType.standard,
        batteryCapacityKwh: 59.6,
        evRangeKm: 381,
        evChargingPort: 'CCS2_DC_AC',
        evOwnerChargingPolicyVi:
            'Đối soát ΔSoC theo đơn giá công khai cấu hình hệ thống.',
        dailyBaseRateVnd: 530000,
        dailyAllInVnd: 650000,
        standardTripTotalVnd: 650000 * days,
        standardTripDays: days,
        instantBookEnabled: true,
        calendarHealthScore: 96.0,
        deliveryAvailable: true,
        isStaffedFleet: true,
        estimated12hCm1Vnd: 96000,
        hasActiveGps: true,
        ownerZeroDepositOptIn: true,
        hasStableTier2Keyless: true,
        estimatedHourlyCm1Vnd: 84000,
        iotBoxId: 'IOT-T2-SGN-VF6',
      ),
      DiscoveryVehicle(
        id: 'veh_hcmc_vf3_02',
        title: 'VinFast VF 3 Base (2024) · 4 chỗ EV',
        district: 'Quận 2, TP. Thủ Đức, TP.HCM',
        latitude: 10.7915,
        longitude: 106.7380,
        isP2pBlurred: true,
        blurRadiusMeters: blur,
        transmission: VehicleTransmission.at,
        fuelType: VehicleFuelType.ev,
        seats: 4,
        segment: VehicleSegmentType.standard,
        batteryCapacityKwh: 18.6,
        evRangeKm: 210,
        evChargingPort: 'CCS2_DC_AC',
        evOwnerChargingPolicyVi:
            'Đối soát ΔSoC theo đơn giá công khai cấu hình hệ thống.',
        dailyBaseRateVnd: 340000,
        dailyAllInVnd: 450000,
        standardTripTotalVnd: 450000 * days,
        standardTripDays: days,
        instantBookEnabled: true,
        calendarHealthScore: 93.0,
        deliveryAvailable: false,
        isStaffedFleet: true,
        estimated12hCm1Vnd: 72000,
        hasActiveGps: true,
        ownerZeroDepositOptIn: true,
      ),
      DiscoveryVehicle(
        id: 'veh_hcmc_cx5_03',
        title: 'Mazda CX-5 Premium (2023) · 5 chỗ',
        district: 'Quận Bình Thạnh, TP.HCM',
        latitude: 10.7985,
        longitude: 106.7212,
        isP2pBlurred: true,
        blurRadiusMeters: blur,
        transmission: VehicleTransmission.at,
        fuelType: VehicleFuelType.gasoline,
        seats: 5,
        segment: VehicleSegmentType.standard,
        dailyBaseRateVnd: 720000,
        dailyAllInVnd: 850000,
        standardTripTotalVnd: 850000 * days,
        standardTripDays: days,
        instantBookEnabled: true,
        calendarHealthScore: 95.0,
        deliveryAvailable: true,
        isStaffedFleet: true,
        estimated12hCm1Vnd: 112000,
        hasActiveGps: true,
        ownerZeroDepositOptIn: true,
      ),
      DiscoveryVehicle(
        id: 'veh_hcmc_xpander_01',
        title: 'Mitsubishi Xpander AT · 7 chỗ (Mẫu)',
        district: 'Quận 7, TP.HCM',
        latitude: 10.7340,
        longitude: 106.7218,
        isP2pBlurred: true,
        blurRadiusMeters: blur,
        transmission: VehicleTransmission.at,
        fuelType: VehicleFuelType.gasoline,
        seats: 7,
        segment: VehicleSegmentType.standard,
        dailyBaseRateVnd: 850000,
        dailyAllInVnd: xpanderDaily,
        standardTripTotalVnd: xpanderDaily * days,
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
        latitude: 10.8045,
        longitude: 106.7336,
        isP2pBlurred: true,
        blurRadiusMeters: blur,
        transmission: VehicleTransmission.at,
        fuelType: VehicleFuelType.ev,
        seats: 5,
        segment: VehicleSegmentType.standard,
        batteryCapacityKwh: 87.7,
        evRangeKm: 420,
        evChargingPort: 'CCS2_DC_AC',
        dailyBaseRateVnd: 1050000,
        dailyAllInVnd: vf8EvDaily,
        standardTripTotalVnd: vf8EvDaily * days,
        standardTripDays: days,
        instantBookEnabled: true,
        calendarHealthScore: 91.5,
        deliveryAvailable: true,
        hasStableTier2Keyless: true,
        estimatedHourlyCm1Vnd: 110000,
        iotBoxId: 'IOT-T2-SGN-088',
      ),
      DiscoveryVehicle(
        id: 'veh_hcmc_accent_mt_03',
        title: 'Hyundai Accent MT · 5 chỗ Số sàn',
        district: 'Quận Tân Bình, TP.HCM',
        latitude: 10.8015,
        longitude: 106.6526,
        isP2pBlurred: false,
        blurRadiusMeters: 0,
        transmission: VehicleTransmission.mt,
        fuelType: VehicleFuelType.gasoline,
        seats: 5,
        segment: VehicleSegmentType.standard,
        dailyBaseRateVnd: 680000,
        dailyAllInVnd: accentMtDaily,
        standardTripTotalVnd: accentMtDaily * days,
        standardTripDays: days,
        instantBookEnabled: false,
        calendarHealthScore: 76.0,
        deliveryAvailable: false,
      ),
      DiscoveryVehicle(
        id: 'veh_hcmc_carnival_lux_04',
        title: 'Kia Carnival Signature · 7 chỗ Cao cấp',
        district: 'Quận 1, TP.HCM',
        latitude: 10.7757,
        longitude: 106.7004,
        isP2pBlurred: false,
        blurRadiusMeters: 0,
        transmission: VehicleTransmission.at,
        fuelType: VehicleFuelType.diesel,
        seats: 7,
        segment: VehicleSegmentType.luxury,
        dailyBaseRateVnd: 1550000,
        dailyAllInVnd: carnivalLuxDaily,
        standardTripTotalVnd: carnivalLuxDaily * days,
        standardTripDays: days,
        instantBookEnabled: true,
        calendarHealthScore: 96.0,
        deliveryAvailable: true,
      ),
    ];
  }

  VehicleFuelType _parseFuel(String raw) {
    return switch (raw.trim().toUpperCase()) {
      'EV' => VehicleFuelType.ev,
      'DIESEL' => VehicleFuelType.diesel,
      'HYBRID' => VehicleFuelType.hybrid,
      _ => VehicleFuelType.gasoline,
    };
  }
}

final discoveryRepositoryProvider = Provider<DiscoveryRepository>((ref) {
  return DiscoveryRepositoryImpl(apiClient: ref.watch(drivoApiClientProvider));
});
