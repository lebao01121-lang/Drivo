import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'drivo_media_watermark',
    dartOut: 'lib/src/media_watermark_api.g.dart',
    kotlinOut: 'android/src/main/kotlin/vn/drivo/plugins/mediawatermark/MediaWatermarkApi.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'vn.drivo.plugins.mediawatermark',
      errorClassName: 'DrivoMediaWatermarkFlutterError',
    ),
    swiftOut: 'ios/drivo_media_watermark/Sources/drivo_media_watermark/MediaWatermarkApi.g.swift',
    swiftOptions: SwiftOptions(
      errorClassName: 'DrivoMediaWatermarkPigeonError',
    ),
  ),
)
enum MediaWatermarkType { image, video }

class WatermarkMetadata {
  WatermarkMetadata({
    required this.bookingId,
    required this.checkpointCode,
    required this.serverTimestampIso,
    required this.latitude,
    required this.longitude,
    required this.isMockedGps,
    this.deviceLabel,
  });

  final String bookingId;
  final String checkpointCode;
  final String serverTimestampIso;
  final double latitude;
  final double longitude;
  final bool isMockedGps;
  final String? deviceLabel;
}

class ImageWatermarkRequest {
  ImageWatermarkRequest({
    required this.inputPath,
    required this.outputPath,
    required this.metadata,
    this.maxDimensionPx = 2048,
    this.jpegQuality = 88,
  });

  final String inputPath;
  final String outputPath;
  final WatermarkMetadata metadata;
  final int maxDimensionPx;
  final int jpegQuality;
}

class VideoWatermarkRequest {
  VideoWatermarkRequest({
    required this.inputPath,
    required this.outputPath,
    required this.metadata,
    this.maxDurationSeconds = 60,
    this.targetBitrateKbps = 2500,
  });

  final String inputPath;
  final String outputPath;
  final WatermarkMetadata metadata;
  final int maxDurationSeconds;
  final int targetBitrateKbps;
}

class WatermarkedMediaResult {
  WatermarkedMediaResult({
    required this.success,
    required this.mediaType,
    required this.outputPath,
    required this.sha256Hash,
    required this.fileSizeBytes,
    required this.processingDurationMs,
    required this.engineName,
    required this.appliedOverlayText,
    required this.isMockedGps,
    required this.sandboxPassThrough,
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final MediaWatermarkType mediaType;
  final String outputPath;
  final String sha256Hash;
  final int fileSizeBytes;
  final int processingDurationMs;
  final String engineName;
  final String appliedOverlayText;
  final bool isMockedGps;
  final bool sandboxPassThrough;
  final String? errorCode;
  final String? errorMessage;
}

@HostApi()
abstract class MediaWatermarkHostApi {
  @async
  WatermarkedMediaResult applyImageWatermark(ImageWatermarkRequest request);

  @async
  WatermarkedMediaResult applyVideoWatermark(VideoWatermarkRequest request);

  @async
  String getEngineCapabilities();
}
