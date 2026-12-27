import 'package:material_ui/material_ui.dart';

import 'drivo_vehicle_illustration.dart';

/// 6 góc ảnh sản phẩm thực tế cho carousel màn hình Chi tiết xe
/// (`/r/vehicles/:vehicleId`) và thẻ tìm kiếm khổ rộng của DRIVO.
enum DrivoVehicleGalleryAngle {
  /// Góc chính diện 3/4 đầu xe thực tế.
  frontThreeQuarter,

  /// Góc ngang toàn thân xe thực tế.
  sideProfile,

  /// Góc đuôi xe 3/4 thực tế.
  rearThreeQuarter,

  /// Góc khoang lái & nội thất thực tế.
  evCockpitInterior,

  /// Góc cổng sạc nhanh EV hoặc khoang nhiên liệu thực tế.
  chargingPortOrFuel,

  /// Góc khoang hành lý rộng rãi thực tế.
  spaciousTrunk,
}

/// Widget hiển thị bộ ảnh sản phẩm thật 6 góc chụp cho DRIVO:
/// - Sử dụng hoàn toàn ảnh chụp thực tế của từng dòng xe & góc chụp (đóng gói
///   cục bộ trong `drivo_design_system`), không dùng hình vẽ demo/cartoon.
/// - Hỗ trợ [imageUrl] dạng `asset:assets/images/vehicles/...` cho từng mẫu xe
///   riêng hoặc URL `https://...` từ máy chủ với fallback mượt về ảnh thật cục bộ.
class DrivoVehicleGalleryArtwork extends StatelessWidget {
  const DrivoVehicleGalleryArtwork({
    super.key,
    required this.carKind,
    required this.angle,
    this.imageUrl,
    this.borderRadius,
    this.width,
    this.height,
  });

  final DrivoCarIllustrationKind carKind;
  final DrivoVehicleGalleryAngle angle;
  final String? imageUrl;
  final BorderRadiusGeometry? borderRadius;
  final double? width;
  final double? height;

  /// Trả về đường dẫn ảnh sản phẩm thật mặc định tương ứng với ([carKind], [angle]).
  static String defaultAssetPath(
    DrivoCarIllustrationKind carKind,
    DrivoVehicleGalleryAngle angle,
  ) {
    return switch (carKind) {
      DrivoCarIllustrationKind.vf6BlueSuv => switch (angle) {
        DrivoVehicleGalleryAngle.frontThreeQuarter =>
          DrivoVehiclePhotoAssets.vf6Front,
        DrivoVehicleGalleryAngle.sideProfile => DrivoVehiclePhotoAssets.vf6Side,
        DrivoVehicleGalleryAngle.rearThreeQuarter =>
          DrivoVehiclePhotoAssets.vf6Rear,
        DrivoVehicleGalleryAngle.evCockpitInterior =>
          DrivoVehiclePhotoAssets.vfEvInterior,
        DrivoVehicleGalleryAngle.chargingPortOrFuel =>
          DrivoVehiclePhotoAssets.evCharging,
        DrivoVehicleGalleryAngle.spaciousTrunk =>
          DrivoVehiclePhotoAssets.suvTrunk,
      },
      DrivoCarIllustrationKind.vf3YellowMiniSuv => switch (angle) {
        DrivoVehicleGalleryAngle.frontThreeQuarter =>
          DrivoVehiclePhotoAssets.vf3Front,
        DrivoVehicleGalleryAngle.sideProfile => DrivoVehiclePhotoAssets.vf3Side,
        DrivoVehicleGalleryAngle.rearThreeQuarter =>
          DrivoVehiclePhotoAssets.vf3Rear,
        DrivoVehicleGalleryAngle.evCockpitInterior =>
          DrivoVehiclePhotoAssets.vf3Interior,
        DrivoVehicleGalleryAngle.chargingPortOrFuel =>
          DrivoVehiclePhotoAssets.evCharging,
        DrivoVehicleGalleryAngle.spaciousTrunk =>
          DrivoVehiclePhotoAssets.suvTrunk,
      },
      DrivoCarIllustrationKind.cx5WhiteCrossover => switch (angle) {
        DrivoVehicleGalleryAngle.frontThreeQuarter =>
          DrivoVehiclePhotoAssets.cx5Front,
        DrivoVehicleGalleryAngle.sideProfile => DrivoVehiclePhotoAssets.cx5Side,
        DrivoVehicleGalleryAngle.rearThreeQuarter =>
          DrivoVehiclePhotoAssets.cx5Rear,
        DrivoVehicleGalleryAngle.evCockpitInterior =>
          DrivoVehiclePhotoAssets.cx5Interior,
        DrivoVehicleGalleryAngle.chargingPortOrFuel =>
          DrivoVehiclePhotoAssets.cx5Side,
        DrivoVehicleGalleryAngle.spaciousTrunk =>
          DrivoVehiclePhotoAssets.suvTrunk,
      },
    };
  }

  @override
  Widget build(BuildContext context) {
    final String fallbackAssetPath = defaultAssetPath(carKind, angle);
    final String? explicitAssetPath =
        DrivoVehiclePhotoAssets.parseLocalAssetPath(imageUrl);
    final String effectiveLocalAsset = explicitAssetPath ?? fallbackAssetPath;

    final Widget localRealPhoto = _buildBundledPhoto(effectiveLocalAsset);

    final String trimmedUrl = imageUrl?.trim() ?? '';
    final Widget content = DrivoVehiclePhotoAssets.isNetworkUrl(trimmedUrl)
        ? Image.network(
            trimmedUrl,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            filterQuality: FilterQuality.medium,
            frameBuilder:
                (
                  BuildContext context,
                  Widget child,
                  int? frame,
                  bool wasSynchronouslyLoaded,
                ) {
                  if (wasSynchronouslyLoaded || frame != null) {
                    return child;
                  }
                  return localRealPhoto;
                },
            loadingBuilder:
                (
                  BuildContext context,
                  Widget child,
                  ImageChunkEvent? loadingProgress,
                ) {
                  if (loadingProgress == null) {
                    return child;
                  }
                  return localRealPhoto;
                },
            errorBuilder: (
              BuildContext context,
              Object error,
              StackTrace? stackTrace,
            ) => localRealPhoto,
          )
        : localRealPhoto;

    final Widget clipped = borderRadius != null
        ? ClipRRect(borderRadius: borderRadius!, child: content)
        : content;

    if (width != null || height != null) {
      return SizedBox(width: width, height: height, child: clipped);
    }
    return clipped;
  }

  Widget _buildBundledPhoto(String assetPath) {
    return Image.asset(
      assetPath,
      package: DrivoVehiclePhotoAssets.packageName,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      filterQuality: FilterQuality.medium,
      errorBuilder:
          (BuildContext context, Object error, StackTrace? stackTrace) {
            return const ColoredBox(
              color: Color(0xFFEAF2F6),
              child: Center(
                child: Icon(
                  Icons.directions_car_filled_rounded,
                  color: Color(0xFF64748B),
                  size: 36,
                ),
              ),
            );
          },
    );
  }
}
