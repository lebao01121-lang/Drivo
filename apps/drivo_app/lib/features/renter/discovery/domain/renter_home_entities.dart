import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

/// Chế độ dịch vụ hiển thị trên Hero Search Card & hàng biểu tượng dịch vụ nhanh.
enum ServiceMode {
  selfDrive,
  ev,
  chauffeur,
  emptyLeg;

  String get labelVi => switch (this) {
    ServiceMode.selfDrive => 'Xe tự lái',
    ServiceMode.ev => 'Xe điện EV',
    ServiceMode.chauffeur => 'Có tài xế',
    ServiceMode.emptyLeg => 'Tiện chuyến',
  };

  /// Hai dịch vụ cần đối tác vận tải biển vàng theo Nghị định 158/2024 (mở rộng V2.0).
  bool get isExpansionRoadmap =>
      this == ServiceMode.chauffeur || this == ServiceMode.emptyLeg;
}

/// 6 bộ lọc nhanh ngay phía trên băng chuyền xe gần bạn.
enum QuickFilterTag {
  nearbyUnder2Km,
  ev,
  zeroDeposit,
  instantBook,
  sevenSeats,
  under600k;

  static const Money under600kLimit = Money.vnd(600000);
  static const double nearbyRadiusKm = 2.0;

  String get labelVi => switch (this) {
    QuickFilterTag.nearbyUnder2Km => 'Gần bạn (<2km)',
    QuickFilterTag.ev => 'Xe điện EV ⚡',
    QuickFilterTag.zeroDeposit => 'Miễn cọc',
    QuickFilterTag.instantBook => 'Đặt nhanh ⚡',
    QuickFilterTag.sevenSeats => '7 chỗ',
    QuickFilterTag.under600k => 'Dưới 600k',
  };
}

/// Khóa thuần Dart đại diện cho hình minh họa vector xe ở tầng presentation.
enum VehicleIllustrationKey { vf6BlueSuv, vf3YellowMiniSuv, cx5WhiteCrossover }

/// Phân loại nhãn nổi góc trên-trái ảnh thẻ xe.
enum VehicleBadgeKind {
  ev,
  zeroDeposit,
  gasoline,
  instantBook;

  String get labelVi => switch (this) {
    VehicleBadgeKind.ev => 'Xe điện EV',
    VehicleBadgeKind.zeroDeposit => 'Zero Cọc ⚡',
    VehicleBadgeKind.gasoline => 'Xăng',
    VehicleBadgeKind.instantBook => 'Đặt nhanh ⚡',
  };
}

/// Tùy chọn khu vực / thành phố phục vụ trong BottomSheet chọn địa điểm.
@immutable
final class DiscoveryAreaOption {
  const DiscoveryAreaOption({
    required this.cityCode,
    required this.displayName,
    required this.defaultPickupAddress,
    this.isRoadmapV15 = false,
    this.statusNoteVi,
  });

  final String cityCode;
  final String displayName;
  final String defaultPickupAddress;
  final bool isRoadmapV15;
  final String? statusNoteVi;
}

/// Tóm tắt hồ sơ tín nhiệm eKYC của khách thuê hiển thị tại Header Trang chủ.
@immutable
final class UserTrustSummary {
  const UserTrustSummary({
    required this.firstName,
    required this.ekycTrustScore,
    required this.maxTrustScore,
    required this.isZeroDepositUnlocked,
    required this.isEkycVerified,
    this.unreadNotificationCount = 1,
  });

  final String firstName;
  final int ekycTrustScore;
  final int maxTrustScore;
  final bool isZeroDepositUnlocked;
  final bool isEkycVerified;
  final int unreadNotificationCount;

  String get scoreLabel => '$ekycTrustScore/$maxTrustScore';
}

/// Thẻ tóm tắt xe trên Trang chủ Khách thuê (`/r/explore`) với đơn giá dùng `Money` nguyên VNĐ.
@immutable
final class VehicleSummaryCard {
  const VehicleSummaryCard({
    required this.id,
    required this.name,
    required this.modelYear,
    required this.dailyPrice,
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
  final Money dailyPrice;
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

  String get displayTitle => '$name\n($modelYear)';
}

/// Tiêu chí tìm kiếm & lọc tức thời cho `RenterHomeScreen`.
@immutable
final class SearchFilterCriteria {
  const SearchFilterCriteria({
    required this.cityCode,
    required this.cityName,
    required this.serviceMode,
    required this.pickupAddress,
    required this.pickupAtLocal,
    required this.returnAtLocal,
    required this.rentalDays24h,
    required this.zeroDepositOnly,
    this.activeQuickFilter = QuickFilterTag.nearbyUnder2Km,
  });

  factory SearchFilterCriteria.hcmcDefault() {
    return SearchFilterCriteria(
      cityCode: 'SGN',
      cityName: 'TP. Hồ Chí Minh',
      serviceMode: ServiceMode.selfDrive,
      pickupAddress: 'Quận 2, TP. Thủ Đức, TP.HCM',
      pickupAtLocal: DateTime(2026, 12, 15, 8, 0),
      returnAtLocal: DateTime(2026, 12, 18, 18, 0),
      rentalDays24h: 3,
      zeroDepositOnly: true,
      activeQuickFilter: QuickFilterTag.nearbyUnder2Km,
    );
  }

  final String cityCode;
  final String cityName;
  final ServiceMode serviceMode;
  final String pickupAddress;
  final DateTime pickupAtLocal;
  final DateTime returnAtLocal;
  final int rentalDays24h;
  final bool zeroDepositOnly;
  final QuickFilterTag? activeQuickFilter;

  String get formattedDateRangeVi {
    String two(int value) => value.toString().padLeft(2, '0');
    final startStr =
        '${two(pickupAtLocal.hour)}:${two(pickupAtLocal.minute)}, '
        '${two(pickupAtLocal.day)}/${two(pickupAtLocal.month)}';
    final endStr =
        '${two(returnAtLocal.hour)}:${two(returnAtLocal.minute)}, '
        '${two(returnAtLocal.day)}/${two(returnAtLocal.month)}';
    return '$startStr — $endStr ($rentalDays24h ngày)';
  }

  SearchFilterCriteria copyWith({
    String? cityCode,
    String? cityName,
    ServiceMode? serviceMode,
    String? pickupAddress,
    DateTime? pickupAtLocal,
    DateTime? returnAtLocal,
    int? rentalDays24h,
    bool? zeroDepositOnly,
    QuickFilterTag? activeQuickFilter,
    bool clearQuickFilter = false,
  }) {
    return SearchFilterCriteria(
      cityCode: cityCode ?? this.cityCode,
      cityName: cityName ?? this.cityName,
      serviceMode: serviceMode ?? this.serviceMode,
      pickupAddress: pickupAddress ?? this.pickupAddress,
      pickupAtLocal: pickupAtLocal ?? this.pickupAtLocal,
      returnAtLocal: returnAtLocal ?? this.returnAtLocal,
      rentalDays24h: rentalDays24h ?? this.rentalDays24h,
      zeroDepositOnly: zeroDepositOnly ?? this.zeroDepositOnly,
      activeQuickFilter: clearQuickFilter
          ? null
          : (activeQuickFilter ?? this.activeQuickFilter),
    );
  }
}

/// Use-case thuần Dart lọc danh sách thẻ xe Trang chủ theo `SearchFilterCriteria`.
final class FilterHomeVehiclesUseCase {
  const FilterHomeVehiclesUseCase();

  List<VehicleSummaryCard> execute({
    required List<VehicleSummaryCard> vehicles,
    required SearchFilterCriteria criteria,
  }) {
    final targetCity = criteria.cityCode.trim().toUpperCase();
    return vehicles
        .where((vehicle) {
          if (targetCity.isNotEmpty &&
              vehicle.cityCode.toUpperCase() != targetCity) {
            return false;
          }
          if (criteria.zeroDepositOnly && !vehicle.isZeroDepositEligible) {
            return false;
          }
          if (criteria.serviceMode == ServiceMode.ev && !vehicle.isEv) {
            return false;
          }
          switch (criteria.activeQuickFilter) {
            case QuickFilterTag.nearbyUnder2Km:
              if (vehicle.distanceKm >= QuickFilterTag.nearbyRadiusKm) {
                return false;
              }
            case QuickFilterTag.ev:
              if (!vehicle.isEv) {
                return false;
              }
            case QuickFilterTag.zeroDeposit:
              if (!vehicle.isZeroDepositEligible) {
                return false;
              }
            case QuickFilterTag.instantBook:
              if (!vehicle.isInstantBook) {
                return false;
              }
            case QuickFilterTag.sevenSeats:
              if (vehicle.seats < 7) {
                return false;
              }
            case QuickFilterTag.under600k:
              if (vehicle.dailyPrice.compareTo(QuickFilterTag.under600kLimit) >
                  0) {
                return false;
              }
            case null:
              break;
          }
          return true;
        })
        .toList(growable: false);
  }
}
