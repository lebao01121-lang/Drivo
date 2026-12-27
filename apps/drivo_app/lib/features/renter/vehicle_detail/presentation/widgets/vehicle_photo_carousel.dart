import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/vehicle_detail_entities.dart';

/// Băng chuyền ảnh xe tràn lề (215dp) hỗ trợ vuốt mượt 6 góc chụp vector offline-first
/// kèm 3 nhãn nổi: nhiên liệu/EV góc trên-trái, chính sách cọc góc trên-phải và bộ đếm `1 / 6`.
class VehiclePhotoCarousel extends StatefulWidget {
  const VehiclePhotoCarousel({
    required this.illustrationModel,
    required this.photos,
    required this.currentIndex,
    required this.fuelBadgeLabel,
    required this.depositBadgeText,
    required this.isZeroDepositEligible,
    required this.onPageChanged,
    super.key,
  });

  final VehicleIllustrationModelKey illustrationModel;
  final List<VehiclePhotoItem> photos;
  final int currentIndex;
  final String fuelBadgeLabel;
  final String depositBadgeText;
  final bool isZeroDepositEligible;
  final ValueChanged<int> onPageChanged;

  @override
  State<VehiclePhotoCarousel> createState() => _VehiclePhotoCarouselState();
}

class _VehiclePhotoCarouselState extends State<VehiclePhotoCarousel> {
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  DrivoCarIllustrationKind get _carKind => switch (widget.illustrationModel) {
    VehicleIllustrationModelKey.vf6BlueSuv =>
      DrivoCarIllustrationKind.vf6BlueSuv,
    VehicleIllustrationModelKey.vf3YellowMiniSuv =>
      DrivoCarIllustrationKind.vf3YellowMiniSuv,
    VehicleIllustrationModelKey.cx5WhiteCrossover =>
      DrivoCarIllustrationKind.cx5WhiteCrossover,
  };

  DrivoVehicleGalleryAngle _mapAngle(VehicleGalleryAngleKey key) =>
      switch (key) {
        VehicleGalleryAngleKey.frontThreeQuarter =>
          DrivoVehicleGalleryAngle.frontThreeQuarter,
        VehicleGalleryAngleKey.sideProfile =>
          DrivoVehicleGalleryAngle.sideProfile,
        VehicleGalleryAngleKey.rearThreeQuarter =>
          DrivoVehicleGalleryAngle.rearThreeQuarter,
        VehicleGalleryAngleKey.evCockpitInterior =>
          DrivoVehicleGalleryAngle.evCockpitInterior,
        VehicleGalleryAngleKey.chargingPortOrFuel =>
          DrivoVehicleGalleryAngle.chargingPortOrFuel,
        VehicleGalleryAngleKey.spaciousTrunk =>
          DrivoVehicleGalleryAngle.spaciousTrunk,
      };

  @override
  Widget build(BuildContext context) {
    final total = widget.photos.length;
    final displayIndex = total == 0 ? 0 : widget.currentIndex + 1;

    return SizedBox(
      height: 215,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          PageView.builder(
            key: const Key('vehicle_photo_carousel'),
            controller: _pageController,
            itemCount: total,
            onPageChanged: widget.onPageChanged,
            itemBuilder: (context, index) {
              final photo = widget.photos[index];
              return RepaintBoundary(
                child: DrivoVehicleGalleryArtwork(
                  carKind: _carKind,
                  angle: _mapAngle(photo.angle),
                  imageUrl: photo.imageUrl,
                ),
              );
            },
          ),
          // Top-left fuel / EV pill
          Positioned(
            top: 12,
            left: 12,
            child: Container(
              key: const Key('vehicle_fuel_badge'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: DrivoDetailTokens.overlayWhitePill,
                borderRadius: BorderRadius.circular(8),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x1A0F2336),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                widget.fuelBadgeLabel,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: DrivoDetailTokens.deepNavy,
                  height: 1.15,
                ),
              ),
            ),
          ),
          // Top-right deposit status pill (driven dynamically from Server PricingQuote)
          if (widget.depositBadgeText.trim().isNotEmpty)
            Positioned(
              top: 12,
              right: 12,
              child: Container(
                key: const Key('vehicle_deposit_hero_badge'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: widget.isZeroDepositEligible
                      ? DrivoDetailTokens.emeraldGreen
                      : DrivoDetailTokens.deepNavy,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x260F2336),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  widget.depositBadgeText,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: DrivoDetailTokens.surfaceWhite,
                    letterSpacing: 0.2,
                    height: 1.15,
                  ),
                ),
              ),
            ),
          // Bottom-right photo index counter (`1 / 6`)
          Positioned(
            bottom: 10,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
              decoration: BoxDecoration(
                color: DrivoDetailTokens.overlayCounterDark,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$displayIndex / $total',
                key: const Key('vehicle_photo_counter'),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: DrivoDetailTokens.surfaceWhite,
                  height: 1.1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
