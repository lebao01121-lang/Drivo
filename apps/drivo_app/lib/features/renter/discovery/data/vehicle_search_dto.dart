import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

import '../domain/discovery_entities.dart';

/// DTO tầng `data/` phản ánh bản ghi tìm kiếm xe trước khi ánh xạ sang
/// thực thể thuần `domain/` ([VehicleSearchCardItem]).
@immutable
final class VehicleSearchCardSeedDto {
  const VehicleSearchCardSeedDto({
    required this.id,
    required this.name,
    required this.modelYear,
    required this.cityCode,
    required this.district,
    required this.latitude,
    required this.longitude,
    required this.isP2pBlurred,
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
    required this.dailyAllInVnd,
    required this.calendarHealthScore,
    required this.isInstantBook,
    required this.isZeroDepositEligible,
    required this.showZeroDepositTopBadge,
    required this.emphasizeZeroDepositLine,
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
  final int dailyAllInVnd;
  final double calendarHealthScore;
  final bool isInstantBook;
  final bool isZeroDepositEligible;
  final bool showZeroDepositTopBadge;
  final bool emphasizeZeroDepositLine;
  final List<String> featureTags;
  final VehicleIllustrationKey illustrationKey;
  final int relevanceRank;
  final int? evRangeKm;
  final String? imageUrl;

  VehicleSearchCardItem toDomain({
    required int rentalDays24h,
    required bool userZeroDepositUnlocked,
    required bool serverZeroDepositEnabled,
    required double instantBookMinCalendarHealth,
    required int standardDepositVnd,
    required int luxuryDepositVnd,
    required int p2pBlurRadiusMeters,
    ComputeTripTotalForSearchUseCase computeTripTotal =
        const ComputeTripTotalForSearchUseCase(),
  }) {
    final safeDays = rentalDays24h.clamp(1, 30);
    final safeBlur = p2pBlurRadiusMeters > 0 ? p2pBlurRadiusMeters : 500;
    final minHealth = instantBookMinCalendarHealth > 0
        ? instantBookMinCalendarHealth
        : 85.0;
    final hasCalendarHealth = calendarHealthScore >= minHealth;

    final zeroDepositActive =
        isZeroDepositEligible &&
        userZeroDepositUnlocked &&
        serverZeroDepositEnabled &&
        segment != VehicleSegmentType.luxury;

    final requiredDepositVnd = segment == VehicleSegmentType.luxury
        ? (luxuryDepositVnd > 0 ? luxuryDepositVnd : 30000000)
        : (standardDepositVnd > 0 ? standardDepositVnd : 15000000);

    final depositPolicy = zeroDepositActive
        ? VehicleSearchDepositPolicy.zeroDeposit(
            showLineOnCard: emphasizeZeroDepositLine,
          )
        : VehicleSearchDepositPolicy.tgttSecurityDeposit(
            securityDepositAmount: Money.vnd(requiredDepositVnd),
          );

    final primaryFuelBadge = switch (fuelType) {
      VehicleFuelType.ev => const VehicleSearchTopBadge(
        kind: VehicleSearchTopBadgeKind.ev,
      ),
      VehicleFuelType.gasoline => const VehicleSearchTopBadge(
        kind: VehicleSearchTopBadgeKind.gasoline,
      ),
      VehicleFuelType.diesel => const VehicleSearchTopBadge(
        kind: VehicleSearchTopBadgeKind.diesel,
      ),
      VehicleFuelType.hybrid => const VehicleSearchTopBadge(
        kind: VehicleSearchTopBadgeKind.hybrid,
      ),
    };

    final secondaryBadge = (showZeroDepositTopBadge && zeroDepositActive)
        ? const VehicleSearchTopBadge(
            kind: VehicleSearchTopBadgeKind.zeroDeposit,
          )
        : const VehicleSearchTopBadge(
            kind: VehicleSearchTopBadgeKind.insuranceMic,
          );

    final dailyMoney = Money.vnd(dailyAllInVnd);
    final totalMoney = computeTripTotal.execute(
      dailyAllInPrice: dailyMoney,
      rentalDays24h: safeDays,
    );

    return VehicleSearchCardItem(
      id: id,
      name: name,
      modelYear: modelYear,
      cityCode: cityCode,
      district: district,
      latitude: latitude,
      longitude: longitude,
      isP2pBlurred: isP2pBlurred,
      blurRadiusMeters: isP2pBlurred ? safeBlur : 0,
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
      dailyAllInPrice: dailyMoney,
      tripTotalPrice: totalMoney,
      tripDays: safeDays,
      hasCalendarHealth: hasCalendarHealth,
      calendarHealthScore: calendarHealthScore,
      isInstantBook: isInstantBook,
      isZeroDepositEligible: isZeroDepositEligible,
      depositPolicy: depositPolicy,
      topBadges: List<VehicleSearchTopBadge>.unmodifiable(
        <VehicleSearchTopBadge>[primaryFuelBadge, secondaryBadge],
      ),
      featureTags: List<String>.unmodifiable(featureTags),
      illustrationKey: illustrationKey,
      relevanceRank: relevanceRank,
      evRangeKm: evRangeKm,
      imageUrl: imageUrl,
    );
  }
}
