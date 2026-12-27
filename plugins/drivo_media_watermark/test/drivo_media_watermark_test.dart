import 'package:drivo_media_watermark/drivo_media_watermark.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MessageCodec<Object?> codec = MediaWatermarkHostApi.pigeonChannelCodec;

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_media_watermark.MediaWatermarkHostApi.applyVideoWatermark',
            codec,
          ),
          null,
        );
  });

  test('DrivoMediaWatermark encodes VideoWatermarkRequest and decodes WatermarkedMediaResult', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_media_watermark.MediaWatermarkHostApi.applyVideoWatermark',
            codec,
          ),
          (Object? message) async {
            final List<Object?> args = message! as List<Object?>;
            final VideoWatermarkRequest req = args[0]! as VideoWatermarkRequest;
            return <Object?>[
              WatermarkedMediaResult(
                success: true,
                mediaType: MediaWatermarkType.video,
                outputPath: req.outputPath,
                sha256Hash: 'a' * 64,
                fileSizeBytes: 102400,
                processingDurationMs: 42,
                engineName:
                    'Android Media3 Transformer (OverlayEffect Sandbox Bridge)',
                appliedOverlayText: 'DRIVO #${req.metadata.bookingId}',
                isMockedGps: req.metadata.isMockedGps,
                sandboxPassThrough: true,
              ),
            ];
          },
        );

    final DrivoMediaWatermark plugin = DrivoMediaWatermark();
    final WatermarkedMediaResult result = await plugin.applyVideoWatermark(
      VideoWatermarkRequest(
        inputPath: '/tmp/in.mp4',
        outputPath: '/tmp/out.mp4',
        metadata: WatermarkMetadata(
          bookingId: 'BK-2026-001',
          checkpointCode: 'WALKAROUND_VIDEO',
          serverTimestampIso: '2026-12-13T09:00:00+07:00',
          latitude: 10.77689,
          longitude: 106.70098,
          isMockedGps: false,
        ),
      ),
    );

    expect(result.success, isTrue);
    expect(result.mediaType, equals(MediaWatermarkType.video));
    expect(result.sha256Hash.length, equals(64));
    expect(result.isMockedGps, isFalse);
  });
}
