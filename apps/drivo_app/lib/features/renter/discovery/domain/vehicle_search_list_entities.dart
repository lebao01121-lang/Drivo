import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

import 'discovery_entities.dart';

/// Chế độ hiển thị trên màn hình Danh sách Tìm kiếm xe (`/r/search`).
enum VehicleSearchViewMode {
  list,
  map;

  String get labelVi => switch (this) {
    VehicleSearchViewMode.list => 'Danh sách',
    VehicleSearchViewMode.map => 'Bản đồ',
  };
}

/// Tiêu chí sắp xếp danh sách xe kết quả tìm kiếm.
enum VehicleSearchSortOption {
  bestMatch,
  nearest,
  priceLowToHigh,
  priceHighToLow,
  highestRated;

  String get labelVi => switch (this) {
    VehicleSearchSortOption.bestMatch => 'Phù hợp nhất',
    VehicleSearchSortOption.nearest => 'Khoảng cách gần nhất',
    VehicleSearchSortOption.priceLowToHigh => 'Giá thấp đến cao',
    VehicleSearchSortOption.priceHighToLow => 'Giá cao đến thấp',
    VehicleSearchSortOption.highestRated => 'Đánh giá cao nhất',
  };

  String get descriptionVi => switch (this) {
    VehicleSearchSortOption.bestMatch =>
      'Cân bằng vị trí gần bạn, độ uy tín và lịch xe ổn định',
    VehicleSearchSortOption.nearest =>
      'Ưu tiên xe có khoảng cách gần điểm nhận',
    VehicleSearchSortOption.priceLowToHigh =>
      'Đơn giá hiển thị từ thấp đến cao',
    VehicleSearchSortOption.priceHighToLow =>
      'Đơn giá hiển thị từ cao đến thấp',
    VehicleSearchSortOption.highestRated =>
      'Ưu tiên điểm đánh giá & số chuyến cao',
  };
}

/// 7 chip lọc nhanh cuộn ngang trên `VehicleSearchListScreen` (`/r/search`).
enum SearchQuickFilterTag {
  nearbyUnder2Km,
  ev,
  zeroDeposit,
  instantBook,
  sevenSeats,
  under600k,
  automaticTransmission;

  static const Money under600kLimit = Money.vnd(600000);
  static const double nearbyRadiusKm = 2.0;

  String get labelVi => switch (this) {
    SearchQuickFilterTag.nearbyUnder2Km => 'Gần bạn (<2km)',
    SearchQuickFilterTag.ev => 'Xe điện EV ⚡',
    SearchQuickFilterTag.zeroDeposit => 'Miễn cọc',
    SearchQuickFilterTag.instantBook => 'Đặt nhanh ⚡',
    SearchQuickFilterTag.sevenSeats => '7 chỗ',
    SearchQuickFilterTag.under600k => 'Dưới 600k / ngày',
    SearchQuickFilterTag.automaticTransmission => 'Hộp số: Tự động',
  };
}

/// Loại nhãn nổi góc trên-trái trên ảnh bìa xe ở thẻ dọc toàn chiều rộng.
enum VehicleSearchTopBadgeKind {
  ev,
  zeroDeposit,
  gasoline,
  diesel,
  hybrid,
  insuranceMic;

  String get defaultLabelVi => switch (this) {
    VehicleSearchTopBadgeKind.ev => '⚡ Xe điện EV',
    VehicleSearchTopBadgeKind.zeroDeposit => 'ZERO CỌC ⚡',
    VehicleSearchTopBadgeKind.gasoline => 'Xăng',
    VehicleSearchTopBadgeKind.diesel => 'Dầu',
    VehicleSearchTopBadgeKind.hybrid => 'Hybrid',
    VehicleSearchTopBadgeKind.insuranceMic => 'Bảo hiểm MIC',
  };
}

/// Nhãn nổi góc trên-trái ảnh bìa xe (thuần Dart, bất biến).
@immutable
final class VehicleSearchTopBadge {
  const VehicleSearchTopBadge({required this.kind, this.customLabelVi});

  final VehicleSearchTopBadgeKind kind;
  final String? customLabelVi;

  String get labelVi => customLabelVi ?? kind.defaultLabelVi;
}

/// Chính sách ký quỹ / miễn cọc cho từng xe trên thẻ tìm kiếm (tuân thủ BR-11).
enum VehicleSearchDepositMode { zeroDeposit, tgttSecurityDeposit }

/// Chi tiết chính sách cọc theo cấu hình máy chủ & hồ sơ tín nhiệm eKYC (BR-11).
@immutable
final class VehicleSearchDepositPolicy {
  const VehicleSearchDepositPolicy({
    required this.mode,
    required this.securityDepositAmount,
    required this.headlineVi,
    this.showLineOnCard = false,
  });

  factory VehicleSearchDepositPolicy.zeroDeposit({
    bool showLineOnCard = false,
  }) {
    return VehicleSearchDepositPolicy(
      mode: VehicleSearchDepositMode.zeroDeposit,
      securityDepositAmount: Money.zero,
      headlineVi: 'Miễn thế chấp tiền mặt (Zero Cọc)',
      showLineOnCard: showLineOnCard,
    );
  }

  factory VehicleSearchDepositPolicy.tgttSecurityDeposit({
    required Money securityDepositAmount,
  }) {
    return VehicleSearchDepositPolicy(
      mode: VehicleSearchDepositMode.tgttSecurityDeposit,
      securityDepositAmount: securityDepositAmount,
      headlineVi: 'Cọc bảo đảm chuyến qua TGTT',
      showLineOnCard: true,
    );
  }

  final VehicleSearchDepositMode mode;
  final Money securityDepositAmount;
  final String headlineVi;
  final bool showLineOnCard;

  bool get isZeroDeposit => mode == VehicleSearchDepositMode.zeroDeposit;
}

/// Bộ lọc nâng cao nhiều lớp mở từ nút `Icons.tune_rounded` trên Top Bar.
@immutable
final class AdvancedSearchFilter {
  const AdvancedSearchFilter({
    this.minSeats,
    this.transmission,
    this.fuelType,
    this.maxDailyPrice,
    this.instantBookOnly = false,
    this.deliveryOnly = false,
  });

  static const AdvancedSearchFilter empty = AdvancedSearchFilter();

  final int? minSeats;
  final VehicleTransmission? transmission;
  final VehicleFuelType? fuelType;
  final Money? maxDailyPrice;
  final bool instantBookOnly;
  final bool deliveryOnly;

  int get activeCount {
    var count = 0;
    if (minSeats != null) count++;
    if (transmission != null) count++;
    if (fuelType != null) count++;
    if (maxDailyPrice != null) count++;
    if (instantBookOnly) count++;
    if (deliveryOnly) count++;
    return count;
  }

  bool get isEmpty => activeCount == 0;

  AdvancedSearchFilter copyWith({
    int? minSeats,
    bool clearMinSeats = false,
    VehicleTransmission? transmission,
    bool clearTransmission = false,
    VehicleFuelType? fuelType,
    bool clearFuelType = false,
    Money? maxDailyPrice,
    bool clearMaxDailyPrice = false,
    bool? instantBookOnly,
    bool? deliveryOnly,
  }) {
    return AdvancedSearchFilter(
      minSeats: clearMinSeats ? null : (minSeats ?? this.minSeats),
      transmission: clearTransmission
          ? null
          : (transmission ?? this.transmission),
      fuelType: clearFuelType ? null : (fuelType ?? this.fuelType),
      maxDailyPrice: clearMaxDailyPrice
          ? null
          : (maxDailyPrice ?? this.maxDailyPrice),
      instantBookOnly: instantBookOnly ?? this.instantBookOnly,
      deliveryOnly: deliveryOnly ?? this.deliveryOnly,
    );
  }
}

/// Thực thể thẻ xe dọc toàn chiều rộng trên `VehicleSearchListScreen` (`/r/search`).
@immutable
final class VehicleSearchCardItem {
  const VehicleSearchCardItem({
    required this.id,
    required this.name,
    required this.modelYear,
    required this.cityCode,
    required this.district,
    required this.latitude,
    required this.longitude,
    required this.isP2pBlurred,
    required this.blurRadiusMeters,
    required this.transmission,
    required this.fuelType,
    required this.segment,
    required this.seats,
    required this.specHighlightVi,
    required this.rating,
    required this.tripCount,
    required this.ownerName,
    required this.isOwnerVneidVerified,
    required this.distanceKm,
    required this.supportsDelivery,
    required this.locationPillLabel,
    required this.dailyAllInPrice,
    required this.tripTotalPrice,
    required this.tripDays,
    required this.hasCalendarHealth,
    required this.calendarHealthScore,
    required this.isInstantBook,
    required this.isZeroDepositEligible,
    required this.depositPolicy,
    required this.topBadges,
    required this.featureTags,
    required this.illustrationKey,
    required this.relevanceRank,
    this.evRangeKm,
    this.imageUrl,
  });

  final String id;
  final String name;
  final int modelYear;
  final String cityCode;
  final String district;
  final double latitude;
  final double longitude;
  final bool isP2pBlurred;
  final int blurRadiusMeters;
  final VehicleTransmission transmission;
  final VehicleFuelType fuelType;
  final VehicleSegmentType segment;
  final int seats;
  final String specHighlightVi;
  final double rating;
  final int tripCount;
  final String ownerName;
  final bool isOwnerVneidVerified;
  final double distanceKm;
  final bool supportsDelivery;
  final String locationPillLabel;
  final Money dailyAllInPrice;
  final Money tripTotalPrice;
  final int tripDays;
  final bool hasCalendarHealth;
  final double calendarHealthScore;
  final bool isInstantBook;
  final bool isZeroDepositEligible;
  final VehicleSearchDepositPolicy depositPolicy;
  final List<VehicleSearchTopBadge> topBadges;
  final List<String> featureTags;
  final VehicleIllustrationKey illustrationKey;
  final int relevanceRank;
  final int? evRangeKm;
  final String? imageUrl;

  String get displayTitle => '$name ($modelYear)';

  bool get isEv => fuelType == VehicleFuelType.ev;

  /// Quy tắc BR-12: Chỉ gắn nhãn & cho phép `Đặt nhanh ⚡` khi sức khỏe lịch đạt ngưỡng.
  bool get canInstantBook => hasCalendarHealth && isInstantBook;

  /// Quy tắc BR-11: Chỉ đánh dấu miễn cọc khi chính sách động từ máy chủ xác nhận.
  bool get isZeroDepositActive => depositPolicy.isZeroDeposit;

  String get transmissionLabelVi =>
      transmission == VehicleTransmission.at ? 'Tự động' : 'Số sàn';

  String get fuelLabelVi => switch (fuelType) {
    VehicleFuelType.ev => 'Điện (EV)',
    VehicleFuelType.gasoline => 'Xăng',
    VehicleFuelType.diesel => 'Dầu',
    VehicleFuelType.hybrid => 'Hybrid',
  };

  String get specsSummaryVi =>
      '$transmissionLabelVi • $seats chỗ • $fuelLabelVi • $specHighlightVi';

  List<String> get bodyFeatureChips => <String>[
    if (canInstantBook) 'Đặt nhanh ⚡',
    ...featureTags,
  ];

  String get tripTotalCaptionVi =>
      'Tổng $tripDays ngày: ${tripTotalPrice.format()}';

  VehicleSearchCardItem withComputedTotal({
    required Money tripTotalPrice,
    required int tripDays,
  }) {
    return VehicleSearchCardItem(
      id: id,
      name: name,
      modelYear: modelYear,
      cityCode: cityCode,
      district: district,
      latitude: latitude,
      longitude: longitude,
      isP2pBlurred: isP2pBlurred,
      blurRadiusMeters: blurRadiusMeters,
      transmission: transmission,
      fuelType: fuelType,
      segment: segment,
      seats: seats,
      specHighlightVi: specHighlightVi,
      rating: rating,
      tripCount: tripCount,
      ownerName: ownerName,
      isOwnerVneidVerified: isOwnerVneidVerified,
      distanceKm: distanceKm,
      supportsDelivery: supportsDelivery,
      locationPillLabel: locationPillLabel,
      dailyAllInPrice: dailyAllInPrice,
      tripTotalPrice: tripTotalPrice,
      tripDays: tripDays,
      hasCalendarHealth: hasCalendarHealth,
      calendarHealthScore: calendarHealthScore,
      isInstantBook: isInstantBook,
      isZeroDepositEligible: isZeroDepositEligible,
      depositPolicy: depositPolicy,
      topBadges: topBadges,
      featureTags: featureTags,
      illustrationKey: illustrationKey,
      relevanceRank: relevanceRank,
      evRangeKm: evRangeKm,
      imageUrl: imageUrl,
    );
  }
}

/// Use-case thuần Dart tính tổng giá trọn gói theo bội số khối 24h bằng `Money` nguyên VNĐ.
final class ComputeTripTotalForSearchUseCase {
  const ComputeTripTotalForSearchUseCase();

  Money execute({required Money dailyAllInPrice, required int rentalDays24h}) {
    final safeDays = rentalDays24h.clamp(1, 30);
    return Money.vnd(dailyAllInPrice.amount * safeDays);
  }

  List<VehicleSearchCardItem> applyTripDuration({
    required List<VehicleSearchCardItem> vehicles,
    required int rentalDays24h,
  }) {
    final safeDays = rentalDays24h.clamp(1, 30);
    return vehicles
        .map(
          (vehicle) => vehicle.withComputedTotal(
            tripTotalPrice: execute(
              dailyAllInPrice: vehicle.dailyAllInPrice,
              rentalDays24h: safeDays,
            ),
            tripDays: safeDays,
          ),
        )
        .toList(growable: false);
  }
}

/// Use-case thuần Dart lọc đa điều kiện & sắp xếp danh sách kết quả tìm kiếm xe.
final class FilterAndSortSearchVehiclesUseCase {
  const FilterAndSortSearchVehiclesUseCase({
    this.computeTripTotal = const ComputeTripTotalForSearchUseCase(),
  });

  final ComputeTripTotalForSearchUseCase computeTripTotal;

  List<VehicleSearchCardItem> execute({
    required List<VehicleSearchCardItem> vehicles,
    required String cityCode,
    required Set<SearchQuickFilterTag> activeQuickFilters,
    required AdvancedSearchFilter advancedFilter,
    required VehicleSearchSortOption sortOption,
    required int rentalDays24h,
    String searchQuery = '',
  }) {
    final normalizedCity = cityCode.trim().toUpperCase();
    final safeDays = rentalDays24h.clamp(1, 30);
    final trimmedQuery = searchQuery.trim();

    final filtered = vehicles
        .where((vehicle) {
          if (normalizedCity.isNotEmpty &&
              vehicle.cityCode.toUpperCase() != normalizedCity) {
            return false;
          }

          // 0. Lọc theo từ khóa tiếng Việt không phân biệt dấu / hoa thường
          if (trimmedQuery.isNotEmpty &&
              !matchesVehicleSearchQuery(
                vehicle: vehicle,
                query: trimmedQuery,
              )) {
            return false;
          }

          // 1. Lọc nhanh đa chọn (Quick Filter Chips)
          if (activeQuickFilters.contains(
                SearchQuickFilterTag.nearbyUnder2Km,
              ) &&
              vehicle.distanceKm >= SearchQuickFilterTag.nearbyRadiusKm) {
            return false;
          }
          if (activeQuickFilters.contains(SearchQuickFilterTag.ev) &&
              !vehicle.isEv) {
            return false;
          }
          if (activeQuickFilters.contains(SearchQuickFilterTag.zeroDeposit) &&
              !vehicle.isZeroDepositActive) {
            return false;
          }
          if (activeQuickFilters.contains(SearchQuickFilterTag.instantBook) &&
              !vehicle.canInstantBook) {
            return false;
          }
          if (activeQuickFilters.contains(SearchQuickFilterTag.sevenSeats) &&
              vehicle.seats < 7) {
            return false;
          }
          if (activeQuickFilters.contains(SearchQuickFilterTag.under600k) &&
              vehicle.dailyAllInPrice.compareTo(
                    SearchQuickFilterTag.under600kLimit,
                  ) >
                  0) {
            return false;
          }
          if (activeQuickFilters.contains(
                SearchQuickFilterTag.automaticTransmission,
              ) &&
              vehicle.transmission != VehicleTransmission.at) {
            return false;
          }

          // 2. Bộ lọc nâng cao nhiều lớp (Advanced Filter Sheet)
          if (advancedFilter.minSeats != null &&
              vehicle.seats < advancedFilter.minSeats!) {
            return false;
          }
          if (advancedFilter.transmission != null &&
              vehicle.transmission != advancedFilter.transmission) {
            return false;
          }
          if (advancedFilter.fuelType != null &&
              vehicle.fuelType != advancedFilter.fuelType) {
            return false;
          }
          if (advancedFilter.maxDailyPrice != null &&
              vehicle.dailyAllInPrice.compareTo(advancedFilter.maxDailyPrice!) >
                  0) {
            return false;
          }
          if (advancedFilter.instantBookOnly && !vehicle.canInstantBook) {
            return false;
          }
          if (advancedFilter.deliveryOnly && !vehicle.supportsDelivery) {
            return false;
          }

          return true;
        })
        .map(
          (vehicle) => vehicle.withComputedTotal(
            tripTotalPrice: computeTripTotal.execute(
              dailyAllInPrice: vehicle.dailyAllInPrice,
              rentalDays24h: safeDays,
            ),
            tripDays: safeDays,
          ),
        )
        .toList();

    filtered.sort((a, b) {
      return switch (sortOption) {
        VehicleSearchSortOption.bestMatch => a.relevanceRank.compareTo(
          b.relevanceRank,
        ),
        VehicleSearchSortOption.nearest => _compareThenRank(
          a.distanceKm.compareTo(b.distanceKm),
          a,
          b,
        ),
        VehicleSearchSortOption.priceLowToHigh => _compareThenRank(
          a.dailyAllInPrice.amount.compareTo(b.dailyAllInPrice.amount),
          a,
          b,
        ),
        VehicleSearchSortOption.priceHighToLow => _compareThenRank(
          b.dailyAllInPrice.amount.compareTo(a.dailyAllInPrice.amount),
          a,
          b,
        ),
        VehicleSearchSortOption.highestRated => _compareRating(a, b),
      };
    });

    return List<VehicleSearchCardItem>.unmodifiable(filtered);
  }

  int _compareThenRank(
    int primary,
    VehicleSearchCardItem a,
    VehicleSearchCardItem b,
  ) {
    if (primary != 0) {
      return primary;
    }
    return a.relevanceRank.compareTo(b.relevanceRank);
  }

  int _compareRating(VehicleSearchCardItem a, VehicleSearchCardItem b) {
    final byRating = b.rating.compareTo(a.rating);
    if (byRating != 0) {
      return byRating;
    }
    final byTrips = b.tripCount.compareTo(a.tripCount);
    if (byTrips != 0) {
      return byTrips;
    }
    return a.relevanceRank.compareTo(b.relevanceRank);
  }
}

/// Định dạng tóm tắt vị trí & khoảng ngày khối 24h cho thanh tìm kiếm trên cùng.
String formatSearchSummaryPillVi({
  required String pickupAddress,
  required DateTime pickupAtLocal,
  required DateTime returnAtLocal,
  required int rentalDays24h,
}) {
  String two(int value) => value.toString().padLeft(2, '0');
  var shortAddress = pickupAddress.trim();
  for (final suffix in const <String>[
    ', TP.HCM',
    ', TP. Hồ Chí Minh',
    ', Hà Nội',
    ', Đà Nẵng',
  ]) {
    if (shortAddress.endsWith(suffix) &&
        shortAddress.length > suffix.length + 2) {
      shortAddress = shortAddress
          .substring(0, shortAddress.length - suffix.length)
          .trim();
      break;
    }
  }
  if (shortAddress.isEmpty) {
    shortAddress = 'Quận 2, TP. Thủ Đức';
  }
  final start = '${two(pickupAtLocal.day)}/${two(pickupAtLocal.month)}';
  final end = '${two(returnAtLocal.day)}/${two(returnAtLocal.month)}';
  return '$shortAddress • $start — $end ($rentalDays24h ngày)';
}

final RegExp _combiningDiacriticsRegExp = RegExp(r'[\u0300-\u036f]');
final RegExp _nonAlphanumericRegExp = RegExp(r'[^a-z0-9]+');
final RegExp _digitsOnlyRegExp = RegExp(r'^\d+$');

const Map<String, String> _vietnameseDiacriticMap = <String, String>{
  'à': 'a',
  'á': 'a',
  'ạ': 'a',
  'ả': 'a',
  'ã': 'a',
  'â': 'a',
  'ầ': 'a',
  'ấ': 'a',
  'ậ': 'a',
  'ẩ': 'a',
  'ẫ': 'a',
  'ă': 'a',
  'ằ': 'a',
  'ắ': 'a',
  'ặ': 'a',
  'ẳ': 'a',
  'ẵ': 'a',
  'è': 'e',
  'é': 'e',
  'ẹ': 'e',
  'ẻ': 'e',
  'ẽ': 'e',
  'ê': 'e',
  'ề': 'e',
  'ế': 'e',
  'ệ': 'e',
  'ể': 'e',
  'ễ': 'e',
  'ì': 'i',
  'í': 'i',
  'ị': 'i',
  'ỉ': 'i',
  'ĩ': 'i',
  'ò': 'o',
  'ó': 'o',
  'ọ': 'o',
  'ỏ': 'o',
  'õ': 'o',
  'ô': 'o',
  'ồ': 'o',
  'ố': 'o',
  'ộ': 'o',
  'ổ': 'o',
  'ỗ': 'o',
  'ơ': 'o',
  'ờ': 'o',
  'ớ': 'o',
  'ợ': 'o',
  'ở': 'o',
  'ỡ': 'o',
  'ù': 'u',
  'ú': 'u',
  'ụ': 'u',
  'ủ': 'u',
  'ũ': 'u',
  'ư': 'u',
  'ừ': 'u',
  'ứ': 'u',
  'ự': 'u',
  'ử': 'u',
  'ữ': 'u',
  'ỳ': 'y',
  'ý': 'y',
  'ỵ': 'y',
  'ỷ': 'y',
  'ỹ': 'y',
  'đ': 'd',
};

/// Chuẩn hóa chuỗi tiếng Việt (chữ thường, bỏ dấu thanh & dấu mũ `ăâđêôơư`,
/// gom ký tự ngăn cách thành khoảng trắng đơn) dùng chung cho tìm kiếm xe và địa điểm.
String normalizeVietnameseSearchText(String input) {
  if (input.isEmpty) {
    return '';
  }
  final lowered = input.toLowerCase().replaceAll(
    _combiningDiacriticsRegExp,
    '',
  );
  final buffer = StringBuffer();
  for (var i = 0; i < lowered.length; i++) {
    final char = lowered[i];
    buffer.write(_vietnameseDiacriticMap[char] ?? char);
  }
  return buffer.toString().replaceAll(_nonAlphanumericRegExp, ' ').trim();
}

/// Phiên bản rút gọn không khoảng trắng giúp khớp nhanh cụm liền như `vf6` -> `VinFast VF 6 Plus`.
String normalizeVietnameseCompactText(String input) {
  return normalizeVietnameseSearchText(input).replaceAll(' ', '');
}

List<String> _buildSearchTokens(String normalizedQuery) {
  final rawTokens = normalizedQuery
      .split(' ')
      .where((token) => token.isNotEmpty)
      .toList(growable: false);
  final grouped = <String>[];
  var index = 0;
  while (index < rawTokens.length) {
    final current = rawTokens[index];
    final hasNext = index + 1 < rawTokens.length;
    if (hasNext) {
      final next = rawTokens[index + 1];
      final isDistrictPair =
          current == 'quan' && _digitsOnlyRegExp.hasMatch(next);
      final isSeatPair = _digitsOnlyRegExp.hasMatch(current) && next == 'cho';
      final isModelPair =
          (current == 'vf' || current == 'cx') &&
          _digitsOnlyRegExp.hasMatch(next);
      if (isDistrictPair || isSeatPair || isModelPair) {
        grouped.add('$current $next');
        index += 2;
        continue;
      }
    }
    grouped.add(current);
    index++;
  }
  return grouped;
}

/// Kiểm tra tập trường dữ liệu có khớp từ khóa tiếng Việt không phân biệt dấu hay không.
bool matchesVietnameseSearchFields({
  required Iterable<String> fields,
  required String query,
}) {
  final trimmedQuery = query.trim();
  if (trimmedQuery.isEmpty) {
    return true;
  }
  final normalizedQuery = normalizeVietnameseSearchText(trimmedQuery);
  if (normalizedQuery.isEmpty) {
    final loweredRaw = trimmedQuery.toLowerCase();
    return fields.any((field) => field.toLowerCase().contains(loweredRaw));
  }
  final compactQuery = normalizedQuery.replaceAll(' ', '');
  final normalizedFields = <String>[];
  final compactFields = <String>[];
  for (final field in fields) {
    final normalizedField = normalizeVietnameseSearchText(field);
    if (normalizedField.isEmpty) {
      continue;
    }
    final compactField = normalizedField.replaceAll(' ', '');
    if (normalizedField.contains(normalizedQuery) ||
        (compactQuery.length >= 2 && compactField.contains(compactQuery))) {
      return true;
    }
    normalizedFields.add(normalizedField);
    compactFields.add(compactField);
  }

  final tokens = _buildSearchTokens(normalizedQuery);
  for (final token in tokens) {
    final compactToken = token.replaceAll(' ', '');
    var matchedToken = false;
    for (var i = 0; i < normalizedFields.length; i++) {
      if (normalizedFields[i].contains(token) ||
          (compactToken.length >= 2 &&
              compactFields[i].contains(compactToken))) {
        matchedToken = true;
        break;
      }
    }
    if (!matchedToken) {
      return false;
    }
  }
  return true;
}

/// Kiểm tra một chuỗi đơn lẻ (như địa chỉ điểm nhận xe) có khớp từ khóa không phân biệt dấu.
bool matchesVietnameseSearchQuery({
  required String target,
  required String query,
}) {
  return matchesVietnameseSearchFields(fields: <String>[target], query: query);
}

/// Kiểm tra thực thể xe trên `/r/search` có khớp từ khóa tìm kiếm hay không.
bool matchesVehicleSearchQuery({
  required VehicleSearchCardItem vehicle,
  required String query,
}) {
  return matchesVietnameseSearchFields(
    fields: <String>[
      vehicle.name,
      vehicle.displayTitle,
      vehicle.district,
      vehicle.ownerName,
      vehicle.specHighlightVi,
      '${vehicle.seats} chỗ',
      vehicle.fuelLabelVi,
      vehicle.transmissionLabelVi,
      vehicle.locationPillLabel,
      ...vehicle.featureTags,
      for (final badge in vehicle.topBadges) badge.labelVi,
    ],
    query: query,
  );
}
