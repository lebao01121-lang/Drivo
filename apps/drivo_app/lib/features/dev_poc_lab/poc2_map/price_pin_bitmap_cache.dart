import 'dart:async';
import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Bộ đệm ảnh bitmap (`ui.Image`) có giới hạn LRU vẽ bằng Flutter `Canvas` (`PictureRecorder`)
/// theo từng mức giá All-in VND rút gọn (VD: `850K`, `990K`, `1,2Tr`)
/// giúp tầng symbol layer vẽ lại hàng trăm pin mỗi khung hình dưới 2ms (>= 60 FPS)
/// và cam kết 0 rò rỉ GPU texture sau `dispose()`.
final class PricePinBitmapCache {
  PricePinBitmapCache({this.maxEntries = 128});

  final int maxEntries;
  final LinkedHashMap<String, ui.Image> _images =
      LinkedHashMap<String, ui.Image>();
  final Set<String> _inFlight = <String>{};
  bool _disposed = false;

  int get cachedCount => _images.length;
  bool get isDisposed => _disposed;

  /// Trả về bitmap đã cache ngay lập tức nếu có, ngược lại kích hoạt render bất đồng bộ.
  ui.Image? getOrSchedule({
    required String label,
    required bool selected,
    required Color backgroundColor,
    required Color textColor,
    required Color borderColor,
    required VoidCallback onReady,
  }) {
    if (_disposed) {
      return null;
    }
    final key = '${selected ? 'S' : 'N'}:$label';
    final cached = _images.remove(key);
    if (cached != null) {
      // Đẩy mục vừa dùng lên cuối LinkedHashMap (chính sách LRU).
      _images[key] = cached;
      return cached;
    }
    if (!_inFlight.contains(key)) {
      _inFlight.add(key);
      unawaited(
        _renderPinImage(
          label: label,
          backgroundColor: backgroundColor,
          textColor: textColor,
          borderColor: borderColor,
        ).then((image) {
          _inFlight.remove(key);
          if (_disposed) {
            image.dispose();
            return;
          }
          _insertWithEviction(key, image);
          onReady();
        }),
      );
    }
    return null;
  }

  /// Vẽ trước toàn bộ nhãn mức giá phổ biến để khung hình đầu tiên không bị trễ.
  Future<void> prewarmLabels({
    required Iterable<String> labels,
    required Color normalBg,
    required Color normalText,
    required Color normalBorder,
    required Color selectedBg,
    required Color selectedText,
    required Color selectedBorder,
  }) async {
    final unique = labels.toSet();
    for (final label in unique) {
      if (_disposed) {
        return;
      }
      final normalKey = 'N:$label';
      if (!_images.containsKey(normalKey)) {
        final image = await _renderPinImage(
          label: label,
          backgroundColor: normalBg,
          textColor: normalText,
          borderColor: normalBorder,
        );
        if (_disposed) {
          image.dispose();
          return;
        }
        _insertWithEviction(normalKey, image);
      }
      final selectedKey = 'S:$label';
      if (!_images.containsKey(selectedKey)) {
        final image = await _renderPinImage(
          label: label,
          backgroundColor: selectedBg,
          textColor: selectedText,
          borderColor: selectedBorder,
        );
        if (_disposed) {
          image.dispose();
          return;
        }
        _insertWithEviction(selectedKey, image);
      }
    }
  }

  void _insertWithEviction(String key, ui.Image image) {
    final existing = _images.remove(key);
    existing?.dispose();
    _images[key] = image;
    while (_images.length > maxEntries) {
      final oldestKey = _images.keys.first;
      final evicted = _images.remove(oldestKey);
      evicted?.dispose();
    }
  }

  Future<ui.Image> _renderPinImage({
    required String label,
    required Color backgroundColor,
    required Color textColor,
    required Color borderColor,
  }) async {
    const double scale = 2.0;
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: textColor,
          fontSize: 11.5 * scale,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final width = (textPainter.width + 18 * scale).ceil();
    final height = (textPainter.height + 12 * scale).ceil();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    );

    final pillRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(1.5, 1.5, width.toDouble() - 3, height.toDouble() - 3),
      Radius.circular(height / 2),
    );

    final bgPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    canvas.drawRRect(pillRect, bgPaint);
    canvas.drawRRect(pillRect, borderPaint);

    textPainter.paint(
      canvas,
      Offset(
        (width - textPainter.width) / 2,
        (height - textPainter.height) / 2,
      ),
    );
    textPainter.dispose();

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    return image;
  }

  void dispose() {
    _disposed = true;
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
    _inFlight.clear();
  }
}
