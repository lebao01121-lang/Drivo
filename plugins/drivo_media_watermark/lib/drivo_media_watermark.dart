import 'src/media_watermark_api.g.dart';

export 'src/media_watermark_api.g.dart';

/// Lớp bọc Dart chuẩn cho plugin native `drivo_media_watermark`.
///
/// - Ảnh tĩnh: hỗ trợ hook native (và pipeline Isolate ở tầng app).
/// - Video: cầu nối native sang Android Media3 Transformer (`OverlayEffect`)
///   và iOS AVFoundation (`AVMutableVideoComposition` + `CATextLayer`).
class DrivoMediaWatermark {
  DrivoMediaWatermark({MediaWatermarkHostApi? hostApi})
    : _hostApi = hostApi ?? MediaWatermarkHostApi();

  final MediaWatermarkHostApi _hostApi;

  Future<WatermarkedMediaResult> applyImageWatermark(
    ImageWatermarkRequest request,
  ) {
    return _hostApi.applyImageWatermark(request);
  }

  Future<WatermarkedMediaResult> applyVideoWatermark(
    VideoWatermarkRequest request,
  ) {
    return _hostApi.applyVideoWatermark(request);
  }

  Future<String> getEngineCapabilities() {
    return _hostApi.getEngineCapabilities();
  }
}
