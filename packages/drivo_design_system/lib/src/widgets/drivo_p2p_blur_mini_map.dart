import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tokens/drivo_detail_tokens.dart';

/// Bản đồ thu nhỏ minh họa khu vực Thảo Điền (TP. Thủ Đức, TP.HCM) với vùng
/// làm mờ riêng tư P2P vẽ thuần bằng [CustomPainter], không phụ thuộc SDK bản đồ
/// ngoài hay tài nguyên ảnh cục bộ:
/// - Nền bản đồ đô thị sáng sạch, nhánh sông Sài Gòn uốn lượn màu ngọc nhạt,
///   mảng công viên xanh mint và các trục đường trắng viền xám mảnh.
/// - Vùng tròn mờ bảo vệ riêng tư P2P màu `#00A9C6` (20% opacity) kèm vòng
///   viền nét đứt `#00A9C6` sắc nét.
/// - Ghim định vị màu `#0F2336` đặt chuẩn tâm, giúp hiển thị khu vực ước lượng
///   trước khi mở khóa vị trí bàn giao chi tiết sau khi đặt giữ chỗ.
class DrivoP2pBlurMiniMap extends StatelessWidget {
  const DrivoP2pBlurMiniMap({
    super.key,
    this.size = 54,
    this.borderRadius = 12,
  });

  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final BorderRadius resolvedRadius = BorderRadius.circular(borderRadius);

    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: resolvedRadius,
            border: Border.all(color: DrivoDetailTokens.cardBorder),
          ),
          child: ClipRRect(
            borderRadius: resolvedRadius,
            child: const CustomPaint(painter: _DrivoP2pBlurMiniMapPainter()),
          ),
        ),
      ),
    );
  }
}

class _DrivoP2pBlurMiniMapPainter extends CustomPainter {
  const _DrivoP2pBlurMiniMapPainter();

  static const double _canvasSize = 100.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final double scaleX = size.width / _canvasSize;
    final double scaleY = size.height / _canvasSize;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scaleX, scaleY);

    // 1. Nền bản đồ đô thị sáng tông kem xám dịu.
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, _canvasSize, _canvasSize),
      Paint()..color = const Color(0xFFF5F6F3),
    );

    // 2. Các khối ô phố nhẹ tạo cảm giác bản đồ đô thị chi tiết.
    final Paint blockPaint = Paint()..color = const Color(0xFFECEFE9);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(12, 34, 24, 18),
        const Radius.circular(3),
      ),
      blockPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(44, 30, 26, 20),
        const Radius.circular(3),
      ),
      blockPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(16, 60, 22, 24),
        const Radius.circular(3),
      ),
      blockPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(50, 58, 28, 20),
        const Radius.circular(3),
      ),
      blockPaint,
    );

    // 3. Mảng công viên ven sông và cây xanh Thảo Điền màu mint dịu.
    final Paint parkPaint = Paint()..color = const Color(0xFFD6F3DF);
    canvas.drawPath(
      Path()
        ..moveTo(64, 16)
        ..quadraticBezierTo(82, 18, 96, 30)
        ..lineTo(100, 44)
        ..lineTo(74, 42)
        ..quadraticBezierTo(64, 30, 64, 16)
        ..close(),
      parkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(4, 68, 22, 20),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFFDDF5E4),
    );

    // 4. Đoạn cong sông Sài Gòn ôm bán đảo Thảo Điền màu xanh ngọc nhạt.
    final Path riverPath = Path()
      ..moveTo(-10, 32)
      ..cubicTo(14, 12, 52, 4, 110, 22);
    canvas.drawPath(
      riverPath,
      Paint()
        ..color = const Color(0xFFD9F3F7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      riverPath,
      Paint()
        ..color = const Color(0xFFBCE8EE)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 17.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      riverPath,
      Paint()
        ..color = const Color(0xFFA9DFE8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.0
        ..strokeCap = StrokeCap.round,
    );

    // 5. Hệ thống đường trục chính (vỏ xám mảnh + lõi trắng/kem vàng nhạt).
    final Path coastalRoad = Path()
      ..moveTo(-4, 44)
      ..cubicTo(20, 24, 56, 18, 104, 36);
    final Path crossStreetA = Path()
      ..moveTo(34, 18)
      ..quadraticBezierTo(38, 52, 30, 104);
    final Path crossStreetB = Path()
      ..moveTo(68, 24)
      ..quadraticBezierTo(64, 58, 72, 104);
    final Path midStreet = Path()
      ..moveTo(-4, 58)
      ..quadraticBezierTo(48, 52, 104, 60);
    final Path majorAvenue = Path()
      ..moveTo(-4, 92)
      ..quadraticBezierTo(46, 78, 104, 72);

    final Paint roadCasing = Paint()
      ..color = const Color(0xFFD8E1E8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.2
      ..strokeCap = StrokeCap.round;
    final Paint roadFill = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;

    for (final Path road in <Path>[
      coastalRoad,
      crossStreetA,
      crossStreetB,
      midStreet,
    ]) {
      canvas.drawPath(road, roadCasing);
      canvas.drawPath(road, roadFill);
    }

    // Đại lộ hướng Đông - Tây phía dưới có tông vàng kem nhẹ chuẩn bản đồ.
    canvas.drawPath(
      majorAvenue,
      Paint()
        ..color = const Color(0xFFE5D7A4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      majorAvenue,
      Paint()
        ..color = const Color(0xFFFEF3C7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.4
        ..strokeCap = StrokeCap.round,
    );

    // 6. Vùng tròn làm mờ riêng tư P2P (`#00A9C6` 20% opacity + vòng nét đứt).
    const Offset center = Offset(50, 50);
    const double privacyRadius = 28.0;

    // Vầng sáng mờ dịu bên ngoài.
    canvas.drawCircle(
      center,
      privacyRadius + 3.5,
      Paint()..color = DrivoDetailTokens.electricTeal.withValues(alpha: 0.08),
    );
    // Vùng tròn bán trong suốt 20% opacity chuẩn đặc tả riêng tư P2P.
    canvas.drawCircle(
      center,
      privacyRadius,
      Paint()..color = DrivoDetailTokens.electricTeal.withValues(alpha: 0.20),
    );

    // Đường tròn nét đứt mảnh `#00A9C6` bao quanh bán kính ước lượng.
    final Paint dashedRingPaint = Paint()
      ..color = DrivoDetailTokens.electricTeal.withValues(alpha: 0.82)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    const int dashCount = 16;
    const double segmentAngle = (2 * math.pi) / dashCount;
    const double dashSweep = segmentAngle * 0.54;
    final Rect ringRect = Rect.fromCircle(
      center: center,
      radius: privacyRadius,
    );
    for (int i = 0; i < dashCount; i++) {
      canvas.drawArc(
        ringRect,
        i * segmentAngle,
        dashSweep,
        false,
        dashedRingPaint,
      );
    }

    // 7. Ghim định vị giọt nước `#0F2336` sắc nét tại trung tâm vòng mờ.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(50, 58.5), width: 14, height: 4.5),
      Paint()..color = DrivoDetailTokens.deepNavy.withValues(alpha: 0.24),
    );

    final Path pinPath = Path()
      ..moveTo(50, 57.5)
      ..cubicTo(42.5, 49.0, 38.5, 44.0, 38.5, 38.0)
      ..arcToPoint(
        const Offset(61.5, 38.0),
        radius: const Radius.circular(11.5),
      )
      ..cubicTo(61.5, 44.0, 57.5, 49.0, 50, 57.5)
      ..close();

    // Viền sáng mảnh giúp ghim navy tách nền rõ ràng trên mọi chi tiết đường.
    canvas.drawPath(
      pinPath,
      Paint()
        ..color = DrivoDetailTokens.surfaceWhite
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      pinPath,
      Paint()
        ..color = DrivoDetailTokens.deepNavy
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Tâm tròn trắng sắc nét bên trong ghim vị trí.
    canvas.drawCircle(
      const Offset(50, 38.2),
      4.1,
      Paint()..color = DrivoDetailTokens.surfaceWhite,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DrivoP2pBlurMiniMapPainter oldDelegate) =>
      false;
}
