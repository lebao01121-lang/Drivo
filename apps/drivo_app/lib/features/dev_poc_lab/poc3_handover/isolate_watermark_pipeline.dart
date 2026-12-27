import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Dữ liệu đầu vào bất biến truyền sang `Isolate.run` (tránh chặn UI Isolate).
@immutable
final class WatermarkJobInput {
  const WatermarkJobInput({
    required this.sourceBytes,
    required this.bookingId,
    required this.checkpointCode,
    required this.serverAdjustedUtc,
    required this.latitude,
    required this.longitude,
    required this.isMockedGps,
    this.maxLongestEdgePx = 2048,
    this.jpegQuality = 86,
  });

  final Uint8List sourceBytes;
  final String bookingId;
  final String checkpointCode;
  final DateTime serverAdjustedUtc;
  final double latitude;
  final double longitude;
  final bool isMockedGps;
  final int maxLongestEdgePx;
  final int jpegQuality;
}

/// Kết quả xử lý watermark & băm SHA-256 trên Isolate nền.
@immutable
final class WatermarkedEvidenceOutput {
  const WatermarkedEvidenceOutput({
    required this.watermarkedJpegBytes,
    required this.sha256Hash,
    required this.width,
    required this.height,
    required this.processingDurationMs,
    required this.watermarkTextLine1,
    required this.watermarkTextLine2,
    required this.isMockedGps,
  });

  final Uint8List watermarkedJpegBytes;
  final String sha256Hash;
  final int width;
  final int height;
  final int processingDurationMs;
  final String watermarkTextLine1;
  final String watermarkTextLine2;
  final bool isMockedGps;
}

/// Pipeline xử lý bằng chứng ảnh bàn giao hoàn toàn ngoài UI Isolate (`Isolate.run`):
/// 1. Resize cạnh dài tối đa `<= 2048 px`.
/// 2. Đóng dải watermark (Mã đơn · Điểm chụp · Giờ server UTC+7 · GPS · cảnh báo `MOCK GPS`).
/// 3. Nén JPEG và băm `SHA-256` để làm chứng cứ bất biến WORM.
abstract final class IsolateWatermarkPipeline {
  /// Chạy toàn bộ xử lý ảnh trong `Isolate.run` để giữ 0 khung hình bị rớt trên UI thread.
  static Future<WatermarkedEvidenceOutput> processInBackground(
    WatermarkJobInput input,
  ) {
    return Isolate.run<WatermarkedEvidenceOutput>(
      () => _processSynchronously(input),
    );
  }

  /// Tạo khung ảnh giả lập từ camera (mặc định 2400x1600 > 2048px) phục vụ kiểm thử
  /// trên Android Emulator không có camera vật lý và kiểm chứng resize `<= 2048px`.
  static Future<Uint8List> generateSyntheticCameraFrame({
    required String checkpointCode,
    int width = 2400,
    int height = 1600,
  }) {
    return Isolate.run<Uint8List>(() {
      final frame = img.Image(width: width, height: height);
      // Vẽ nền gradient giả lập ảnh chụp xe trong bãi/tầng hầm.
      img.fill(frame, color: img.ColorRgb8(26, 38, 52));
      img.fillRect(
        frame,
        x1: (width * 0.10).round(),
        y1: (height * 0.18).round(),
        x2: (width * 0.90).round(),
        y2: (height * 0.78).round(),
        color: img.ColorRgb8(42, 68, 92),
      );
      img.drawRect(
        frame,
        x1: (width * 0.12).round(),
        y1: (height * 0.20).round(),
        x2: (width * 0.88).round(),
        y2: (height * 0.76).round(),
        color: img.ColorRgb8(14, 124, 102),
        thickness: 6,
      );
      img.drawString(
        frame,
        'DRIVO CAMERA CAPTURE · $checkpointCode (${width}x$height)',
        font: img.arial48,
        x: (width * 0.14).round(),
        y: (height * 0.44).round(),
        color: img.ColorRgb8(241, 245, 249),
      );
      return Uint8List.fromList(img.encodeJpg(frame, quality: 82));
    });
  }

  static WatermarkedEvidenceOutput _processSynchronously(
    WatermarkJobInput input,
  ) {
    final stopwatch = Stopwatch()..start();

    final decoded = img.decodeImage(input.sourceBytes);
    if (decoded == null) {
      throw const FormatException('Không thể giải mã dữ liệu ảnh từ camera.');
    }

    // 1. Resize giữ tỷ lệ sao cho cạnh dài nhất <= 2048 px.
    final img.Image normalized;
    final longest = decoded.width > decoded.height
        ? decoded.width
        : decoded.height;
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

    // 2. Định dạng thời gian UTC+7 đã hiệu chỉnh theo server_time_offset.
    final utc7 = input.serverAdjustedUtc.toUtc().add(const Duration(hours: 7));
    final timeStr =
        '${utc7.year}-${_two(utc7.month)}-${_two(utc7.day)} '
        '${_two(utc7.hour)}:${_two(utc7.minute)}:${_two(utc7.second)} UTC+7';
    final gpsStr =
        '${input.latitude.toStringAsFixed(5)}, ${input.longitude.toStringAsFixed(5)}';
    final mockFlag = input.isMockedGps ? ' | [MOCK GPS DETECTED]' : ' | GPS OK';

    final line1 =
        'DRIVO WORM | ORDER: ${input.bookingId} | PT: ${input.checkpointCode}';
    final line2 = 'SRV: $timeStr | GPS: $gpsStr$mockFlag';

    // 3. Vẽ dải băng watermark dưới cùng ảnh.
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

    // 4. Mã hóa JPEG & tính SHA-256 trên byte thành phẩm.
    final jpegBytes = Uint8List.fromList(
      img.encodeJpg(normalized, quality: input.jpegQuality),
    );
    final hashHex = sha256.convert(jpegBytes).toString();

    stopwatch.stop();

    return WatermarkedEvidenceOutput(
      watermarkedJpegBytes: jpegBytes,
      sha256Hash: hashHex,
      width: normalized.width,
      height: normalized.height,
      processingDurationMs: stopwatch.elapsedMilliseconds,
      watermarkTextLine1: line1,
      watermarkTextLine2: line2,
      isMockedGps: input.isMockedGps,
    );
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
}
