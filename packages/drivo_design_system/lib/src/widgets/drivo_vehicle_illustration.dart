import 'package:material_ui/material_ui.dart';

/// Chủng loại xe chuẩn của DRIVO ánh xạ trực tiếp sang bộ ảnh sản phẩm thật
/// đã đóng gói sẵn trong `packages/drivo_design_system/assets/images/vehicles/`.
enum DrivoCarIllustrationKind {
  /// VinFast VF 6 Plus — SUV điện thực tế.
  vf6BlueSuv,

  /// VinFast VF 3 Base — Mini SUV điện thực tế.
  vf3YellowMiniSuv,

  /// Mazda CX-5 Premium — Crossover trắng thực tế.
  cx5WhiteCrossover,
}

/// Bảng ánh xạ đường dẫn ảnh sản phẩm thật (không dùng hình vẽ demo/cartoon)
/// đóng gói cục bộ trong `drivo_design_system` cho tất cả các dòng xe.
abstract final class DrivoVehiclePhotoAssets {
  static const String packageName = 'drivo_design_system';
  static const String assetUriPrefix = 'asset:';

  static const String vf6Front = 'assets/images/vehicles/vf6_front.jpg';
  static const String vf6Side = 'assets/images/vehicles/vf6_side.jpg';
  static const String vf6Rear = 'assets/images/vehicles/vf6_rear.jpg';
  static const String vf6Showroom = 'assets/images/vehicles/vf6_showroom.jpg';

  static const String vf3Front = 'assets/images/vehicles/vf3_front.jpg';
  static const String vf3Side = 'assets/images/vehicles/vf3_side.jpg';
  static const String vf3Rear = 'assets/images/vehicles/vf3_rear.jpg';
  static const String vf3Interior = 'assets/images/vehicles/vf3_interior.jpg';

  static const String cx5Front = 'assets/images/vehicles/cx5_front.jpg';
  static const String cx5Side = 'assets/images/vehicles/cx5_side.jpg';
  static const String cx5Rear = 'assets/images/vehicles/cx5_rear.jpg';
  static const String cx5Interior = 'assets/images/vehicles/cx5_interior.jpg';

  static const String xpanderFront = 'assets/images/vehicles/xpander_front.jpg';
  static const String xpanderInterior =
      'assets/images/vehicles/xpander_interior.jpg';
  static const String vf8Front = 'assets/images/vehicles/vf8_front.jpg';
  static const String vf8Rear = 'assets/images/vehicles/vf8_rear.jpg';
  static const String vfEvInterior =
      'assets/images/vehicles/vf_ev_interior.jpg';
  static const String vf9Front = 'assets/images/vehicles/vf9_front.jpg';
  static const String carnivalFront =
      'assets/images/vehicles/carnival_front.jpg';
  static const String accentFront = 'assets/images/vehicles/accent_front.jpg';
  static const String evCharging = 'assets/images/vehicles/ev_charging.jpg';
  static const String suvTrunk = 'assets/images/vehicles/suv_trunk.jpg';

  /// Trả về đường dẫn ảnh sản phẩm thật mặc định theo nhóm dòng xe.
  static String heroAssetForKind(DrivoCarIllustrationKind kind) {
    return switch (kind) {
      DrivoCarIllustrationKind.vf6BlueSuv => vf6Front,
      DrivoCarIllustrationKind.vf3YellowMiniSuv => vf3Front,
      DrivoCarIllustrationKind.cx5WhiteCrossover => cx5Front,
    };
  }

  /// Giải mã URI nội bộ `asset:<path>` thành đường dẫn asset chuẩn.
  static String? parseLocalAssetPath(String? rawUrl) {
    final String trimmed = rawUrl?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    if (trimmed.startsWith(assetUriPrefix)) {
      final String stripped = trimmed.substring(assetUriPrefix.length).trim();
      return stripped.isEmpty ? null : stripped;
    }
    if (trimmed.startsWith('assets/')) {
      return trimmed;
    }
    return null;
  }

  /// Kiểm tra chuỗi có phải URL ảnh mạng HTTP/HTTPS hợp lệ hay không.
  static bool isNetworkUrl(String? rawUrl) {
    final String trimmed = rawUrl?.trim().toLowerCase() ?? '';
    return trimmed.startsWith('http://') || trimmed.startsWith('https://');
  }
}

/// Widget hiển thị ảnh sản phẩm xe thật độ phân giải cao cho DRIVO:
/// - Luôn sử dụng ảnh chụp thực tế của dòng xe (đóng gói cục bộ trong package
///   `drivo_design_system`) để hiển thị sắc nét, tức thời ngay cả khi ngoại tuyến.
/// - Hỗ trợ truyền [imageUrl] dạng `asset:assets/images/vehicles/...` cho từng
///   mẫu xe riêng biệt (Xpander, VF 8, VF 9, Kia Carnival, Hyundai Accent) hoặc
///   URL `https://...` từ Backend/CDN với cơ chế dự phòng mượt về ảnh thật cục bộ.
class DrivoVehicleIllustration extends StatelessWidget {
  const DrivoVehicleIllustration({
    super.key,
    required this.kind,
    this.imageUrl,
    this.borderRadius = const BorderRadius.vertical(top: Radius.circular(14)),
    this.width,
    this.height,
  });

  final DrivoCarIllustrationKind kind;
  final String? imageUrl;
  final BorderRadiusGeometry borderRadius;
  final double? width;
  final double? height;

  /// Đường dẫn asset ảnh thật mặc định theo [kind].
  static String defaultAssetPath(DrivoCarIllustrationKind kind) =>
      DrivoVehiclePhotoAssets.heroAssetForKind(kind);

  @override
  Widget build(BuildContext context) {
    final String fallbackAssetPath = defaultAssetPath(kind);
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

    final Widget clipped = ClipRRect(
      borderRadius: borderRadius,
      child: content,
    );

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
                  size: 32,
                ),
              ),
            );
          },
    );
  }
}
