import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;

/// Dữ liệu đầu vào truyền sang `Isolate.run` để đóng watermark & tính SHA-256 ngoài UI thread.
final class HandoverImageWatermarkInput {
  const HandoverImageWatermarkInput({
    required this.sourceBytes,
    required this.contractOrBookingId,
    required this.checkpointCode,
    required this.serverAdjustedUtc,
    required this.latitude,
    required this.longitude,
    required this.isMockedGps,
    this.maxLongestEdgePx = 2048,
    this.jpegQuality = 86,
  });

  final Uint8List sourceBytes;
  final String contractOrBookingId;
  final String checkpointCode;
  final DateTime serverAdjustedUtc;
  final double latitude;
  final double longitude;
  final bool isMockedGps;
  final int maxLongestEdgePx;
  final int jpegQuality;
}

/// Kết quả ảnh bàn giao sau khi resize `<= 2048px`, đóng watermark và băm `SHA-256`.
final class HandoverImageWatermarkOutput {
  const HandoverImageWatermarkOutput({
    required this.jpegBytes,
    required this.sha256Hash,
    required this.width,
    required this.height,
    required this.processingDurationMs,
    required this.overlayLine1,
    required this.overlayLine2,
  });

  final Uint8List jpegBytes;
  final String sha256Hash;
  final int width;
  final int height;
  final int processingDurationMs;
  final String overlayLine1;
  final String overlayLine2;
}

/// Bộ xử lý ảnh bàn giao 16+ điểm chạy hoàn toàn trên Dart `Isolate.run` (`BR-06`).
final class IsolateImageWatermarkProcessor {
  const IsolateImageWatermarkProcessor();

  Future<HandoverImageWatermarkOutput> process(
    HandoverImageWatermarkInput input,
  ) {
    return Isolate.run<HandoverImageWatermarkOutput>(() => _processSync(input));
  }

  /// Tạo khung ảnh giả lập kích thước lớn (> 2048px) cho emulator / unit test kiểm chứng resize.
  Future<Uint8List> generateSyntheticCameraFrame({
    required String checkpointCode,
    int width = 2400,
    int height = 1600,
  }) {
    return Isolate.run<Uint8List>(() {
      final frame = img.Image(width: width, height: height);
      img.fill(frame, color: img.ColorRgb8(24, 36, 50));
      img.drawRect(
        frame,
        x1: (width * 0.1).round(),
        y1: (height * 0.18).round(),
        x2: (width * 0.9).round(),
        y2: (height * 0.78).round(),
        color: img.ColorRgb8(14, 124, 102),
        thickness: 6,
      );
      img.drawString(
        frame,
        'DRIVO HANDOVER · $checkpointCode (${width}x$height)',
        font: img.arial48,
        x: (width * 0.14).round(),
        y: (height * 0.45).round(),
        color: img.ColorRgb8(241, 245, 249),
      );
      return Uint8List.fromList(img.encodeJpg(frame, quality: 80));
    });
  }

  static HandoverImageWatermarkOutput _processSync(
    HandoverImageWatermarkInput input,
  ) {
    final stopwatch = Stopwatch()..start();
    final decoded = img.decodeImage(input.sourceBytes);
    if (decoded == null) {
      throw const FormatException('Không thể giải mã khung ảnh từ camera.');
    }

    final longest = decoded.width > decoded.height
        ? decoded.width
        : decoded.height;
    final img.Image normalized;
    if (longest > input.maxLongestEdgePx) {
      if (decoded.width >= decoded.height) {
        normalized = img.copyResize(
          decoded,
          width: input.maxLongestEdgePx,
          interpolation: img.Interpolation.linear,
        );
      } else {
        normalized = img.copyResize(
          decoded,
          height: input.maxLongestEdgePx,
          interpolation: img.Interpolation.linear,
        );
      }
    } else {
      normalized = decoded;
    }

    final utc7 = input.serverAdjustedUtc.toUtc().add(const Duration(hours: 7));
    final timeStr =
        '${utc7.year}-${_two(utc7.month)}-${_two(utc7.day)} '
        '${_two(utc7.hour)}:${_two(utc7.minute)}:${_two(utc7.second)} UTC+7';
    final gpsStr =
        '${input.latitude.toStringAsFixed(5)}, ${input.longitude.toStringAsFixed(5)}';
    final mockTag = input.isMockedGps ? ' | [MOCK GPS]' : ' | GPS OK';

    final line1 =
        'DRIVO WORM | HD: ${input.contractOrBookingId} | PT: ${input.checkpointCode}';
    final line2 = 'SRV: $timeStr | GPS: $gpsStr$mockTag';

    final bandHeight = (normalized.height * 0.11).round().clamp(68, 128);
    final bandTop = normalized.height - bandHeight;
    final bandColor = input.isMockedGps
        ? img.ColorRgba8(153, 27, 27, 232)
        : img.ColorRgba8(15, 23, 42, 224);

    img.fillRect(
      normalized,
      x1: 0,
      y1: bandTop,
      x2: normalized.width - 1,
      y2: normalized.height - 1,
      color: bandColor,
    );

    final font = normalized.width >= 900 ? img.arial24 : img.arial14;
    final lineHeight = normalized.width >= 900 ? 30 : 20;
    img.drawString(
      normalized,
      line1,
      font: font,
      x: 16,
      y: bandTop + 12,
      color: img.ColorRgb8(255, 255, 255),
    );
    img.drawString(
      normalized,
      line2,
      font: font,
      x: 16,
      y: bandTop + 16 + lineHeight,
      color: input.isMockedGps
          ? img.ColorRgb8(254, 240, 138)
          : img.ColorRgb8(167, 243, 208),
    );

    final jpegBytes = Uint8List.fromList(
      img.encodeJpg(normalized, quality: input.jpegQuality),
    );
    final hashHex = sha256.convert(jpegBytes).toString();
    stopwatch.stop();

    return HandoverImageWatermarkOutput(
      jpegBytes: jpegBytes,
      sha256Hash: hashHex,
      width: normalized.width,
      height: normalized.height,
      processingDurationMs: stopwatch.elapsedMilliseconds,
      overlayLine1: line1,
      overlayLine2: line2,
    );
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
}
