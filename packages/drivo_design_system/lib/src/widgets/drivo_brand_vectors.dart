import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tokens/drivo_auth_tokens.dart';

/// Biểu trưng chữ D của DRIVO vẽ hoàn toàn bằng vector [CustomPainter]:
/// nửa trái là tia sét xanh `#00A9C6` sắc cạnh, nửa phải là vô lăng navy
/// `#0F2336` với chấu ngang cong, tâm tròn rỗng và chấu đứng tạo hình chữ D.
class DrivoLogoMark extends StatelessWidget {
  const DrivoLogoMark({super.key, this.size = 64});

  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: const CustomPaint(painter: _DrivoLogoMarkPainter()),
      ),
    );
  }
}

class _DrivoLogoMarkPainter extends CustomPainter {
  const _DrivoLogoMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double side = math.min(size.width, size.height);
    if (side <= 0) {
      return;
    }

    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / 100.0, side / 100.0);

    // 1. Nửa trái: tia sét electric-teal (#00A9C6) nghiêng tạo cạnh trái chữ D.
    final Path boltPath = Path()
      ..moveTo(39.0, 12.0)
      ..lineTo(9.0, 55.0)
      ..lineTo(24.0, 55.0)
      ..lineTo(16.0, 86.0)
      ..lineTo(44.5, 43.0)
      ..lineTo(29.5, 43.0)
      ..close();

    final Paint boltPaint = Paint()
      ..color = DrivoAuthTokens.electricTeal
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(boltPath, boltPaint);

    // 2. Nửa phải: vô lăng navy (#0F2336) với các khe hở trong suốt thật qua Path.combine.
    const double cx = 54.0;
    const double cy = 51.0;
    const double rOut = 39.0;
    const double rIn = 28.5;
    const double hubCx = 53.5;
    const double hubCy = 52.5;
    const double hubOuterR = 12.6;
    const double hubInnerR = 6.2;

    final Rect outerOval = Rect.fromCircle(
      center: const Offset(cx, cy),
      radius: rOut,
    );
    final Rect innerOval = Rect.fromCircle(
      center: const Offset(cx, cy),
      radius: rIn,
    );

    // Vành ngoài kết hợp chân đế phẳng phía dưới tạo phom chữ D mượt không gờ nhọn.
    final Path outerCircle = Path()..addOval(outerOval);
    final Path bottomFoot = Path()
      ..moveTo(19.0, cy + rOut)
      ..lineTo(cx, cy + rOut)
      ..lineTo(cx, cy + rIn)
      ..lineTo(29.0, cy + rIn)
      ..close();
    final Path outerDShape = Path.combine(
      PathOperation.union,
      outerCircle,
      bottomFoot,
    );

    final Path innerCircle = Path()..addOval(innerOval);
    final Path rimPath = Path.combine(
      PathOperation.difference,
      outerDShape,
      innerCircle,
    );

    // Tâm vô lăng + chấu ngang cong nhẹ + chấu dọc đáy cân xứng.
    final Path hubCircle = Path()
      ..addOval(
        Rect.fromCircle(center: const Offset(hubCx, hubCy), radius: hubOuterR),
      );

    // Chấu ngang phải cong nhẹ theo phom vô lăng thật.
    final Path rightSpoke = Path()
      ..moveTo(49.5, 40.2)
      ..quadraticBezierTo(68.0, 41.0, 85.0, 45.2)
      ..lineTo(85.0, 56.2)
      ..quadraticBezierTo(67.5, 55.2, 60.0, 65.5)
      ..lineTo(52.5, 62.5)
      ..close();

    // Chấu dọc đáy cân đối dưới tâm vô lăng, loe mềm ở 2 cửa sổ dưới.
    final Path bottomSpoke = Path()
      ..moveTo(47.2, 59.5)
      ..quadraticBezierTo(48.2, 73.5, 41.0, 81.5)
      ..lineTo(66.0, 81.5)
      ..quadraticBezierTo(58.8, 73.5, 59.8, 59.5)
      ..close();

    Path interiorStructure = Path.combine(
      PathOperation.union,
      hubCircle,
      rightSpoke,
    );
    interiorStructure = Path.combine(
      PathOperation.union,
      interiorStructure,
      bottomSpoke,
    );
    // Giới hạn toàn bộ chấu nằm gọn bên trong hình tròn ngoài.
    interiorStructure = Path.combine(
      PathOperation.intersect,
      interiorStructure,
      outerCircle,
    );

    Path wheelPath = Path.combine(
      PathOperation.union,
      rimPath,
      interiorStructure,
    );

    // Đục lỗ tròn trong suốt tại chính giữa tâm vô lăng.
    final Path centerHole = Path()
      ..addOval(
        Rect.fromCircle(center: const Offset(hubCx, hubCy), radius: hubInnerR),
      );
    wheelPath = Path.combine(PathOperation.difference, wheelPath, centerHole);

    // Mặt nạ rãnh chéo trong suốt song song chính xác với cạnh phải tia sét.
    final Path diagonalGapCutout = Path()
      ..moveTo(-10.0, -10.0)
      ..lineTo(50.8, -10.0)
      ..lineTo(36.1, 38.0)
      ..lineTo(50.6, 38.0)
      ..lineTo(50.6, 42.6)
      ..lineTo(19.6, 90.0)
      ..lineTo(13.0, 105.0)
      ..lineTo(-10.0, 105.0)
      ..close();

    wheelPath = Path.combine(
      PathOperation.difference,
      wheelPath,
      diagonalGapCutout,
    );

    final Paint wheelPaint = Paint()
      ..color = DrivoAuthTokens.deepNavy
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(wheelPath, wheelPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DrivoLogoMarkPainter oldDelegate) => false;
}

/// Cờ Việt Nam bo góc `2dp` màu đỏ `#DA251D` với ngôi sao vàng 5 cánh `#FFFF00`
/// cân đối chính giữa, vẽ hoàn toàn bằng [CustomPainter].
class VietnamFlagIcon extends StatelessWidget {
  const VietnamFlagIcon({super.key, this.width = 20, this.height = 14});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: width,
        height: height,
        child: const CustomPaint(painter: _VietnamFlagPainter()),
      ),
    );
  }
}

class _VietnamFlagPainter extends CustomPainter {
  const _VietnamFlagPainter();

  static const Color _flagRed = Color(0xFFDA251D);
  static const Color _starYellow = Color(0xFFFFFF00);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final RRect flagRect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(2),
    );
    final Paint redPaint = Paint()
      ..color = _flagRed
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawRRect(flagRect, redPaint);

    // Ngôi sao 5 cánh chuẩn hình học: bán kính trong = R * sin(18°) / sin(54°).
    final double cx = size.width / 2;
    final double cy = size.height / 2;
    final double outerR = math.min(size.width * 0.22, size.height * 0.34);
    final double innerR =
        outerR * (math.sin(math.pi / 10) / math.sin(3 * math.pi / 10));

    final Path starPath = Path();
    for (int i = 0; i < 10; i++) {
      final double radius = i.isEven ? outerR : innerR;
      final double angle = -math.pi / 2 + i * (math.pi / 5);
      final double x = cx + radius * math.cos(angle);
      final double y = cy + radius * math.sin(angle);
      if (i == 0) {
        starPath.moveTo(x, y);
      } else {
        starPath.lineTo(x, y);
      }
    }
    starPath.close();

    final Paint starPaint = Paint()
      ..color = _starYellow
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(starPath, starPaint);
  }

  @override
  bool shouldRepaint(covariant _VietnamFlagPainter oldDelegate) => false;
}

/// Biểu tượng chữ G 4 màu chuẩn thương hiệu Google (`#4285F4`, `#34A853`,
/// `#FBBC05`, `#EA4335`) dựng bằng cung tròn và thanh ngang chính xác.
class GoogleGIcon extends StatelessWidget {
  const GoogleGIcon({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: const CustomPaint(painter: _GoogleGPainter()),
      ),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  const _GoogleGPainter();

  static const Color _googleBlue = Color(0xFF4285F4);
  static const Color _googleGreen = Color(0xFF34A853);
  static const Color _googleYellow = Color(0xFFFBBC05);
  static const Color _googleRed = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    final double side = math.min(size.width, size.height);
    if (side <= 0) {
      return;
    }

    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);

    final double cx = side / 2;
    final double cy = side / 2;
    final double outerR = side * 0.44;
    final double innerR = side * 0.26;
    final Rect outerRect = Rect.fromCircle(
      center: Offset(cx, cy),
      radius: outerR,
    );
    final Rect innerRect = Rect.fromCircle(
      center: Offset(cx, cy),
      radius: innerR,
    );

    double deg(double degrees) => degrees * math.pi / 180.0;

    Path buildArcRing(double startDeg, double endDeg) {
      final double startRad = deg(startDeg);
      final double endRad = deg(endDeg);
      final double sweep = endRad - startRad;

      return Path()
        ..moveTo(
          cx + outerR * math.cos(startRad),
          cy + outerR * math.sin(startRad),
        )
        ..arcTo(outerRect, startRad, sweep, false)
        ..lineTo(cx + innerR * math.cos(endRad), cy + innerR * math.sin(endRad))
        ..arcTo(innerRect, endRad, -sweep, false)
        ..close();
    }

    // Chồng mép siêu nhỏ 1 độ giữa các đoạn màu để triệt tiêu đường khe khử răng cưa.
    // 1. Đỏ (cung trên).
    canvas.drawPath(
      buildArcRing(-147.0, -42.0),
      Paint()
        ..color = _googleRed
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // 2. Vàng (cung trái).
    canvas.drawPath(
      buildArcRing(146.0, 214.0),
      Paint()
        ..color = _googleYellow
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // 3. Xanh lá (cung dưới).
    canvas.drawPath(
      buildArcRing(40.0, 147.0),
      Paint()
        ..color = _googleGreen
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // 4. Xanh dương (thanh ngang giữa + cung phải dưới).
    final double barHalf = side * 0.082;
    final double yTop = cy - barHalf;
    final double yBot = cy + barHalf;
    final double outerTopAngle = -math.asin(barHalf / outerR);
    final double innerBotAngle = math.asin(barHalf / innerR);
    final double blueEndAngle = deg(41.0);
    final double outerRightX =
        cx + math.sqrt(outerR * outerR - barHalf * barHalf);

    final Path bluePath = Path()
      ..moveTo(cx, yTop)
      ..lineTo(outerRightX, yTop)
      ..arcTo(outerRect, outerTopAngle, blueEndAngle - outerTopAngle, false)
      ..lineTo(
        cx + innerR * math.cos(blueEndAngle),
        cy + innerR * math.sin(blueEndAngle),
      )
      ..arcTo(innerRect, blueEndAngle, innerBotAngle - blueEndAngle, false)
      ..lineTo(cx, yBot)
      ..close();

    canvas.drawPath(
      bluePath,
      Paint()
        ..color = _googleBlue
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GoogleGPainter oldDelegate) => false;
}

/// Biểu tượng Zalo xanh `#0068FF` dạng khung thoại bo tròn có đuôi nhỏ
/// và chữ `"Zalo"` trắng vẽ hoàn toàn bằng vector [CustomPainter].
class ZaloLogoIcon extends StatelessWidget {
  const ZaloLogoIcon({super.key, this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: const CustomPaint(painter: _ZaloLogoPainter()),
      ),
    );
  }
}

class _ZaloLogoPainter extends CustomPainter {
  const _ZaloLogoPainter();

  static const Color _zaloBlue = Color(0xFF0068FF);

  @override
  void paint(Canvas canvas, Size size) {
    final double side = math.min(size.width, size.height);
    if (side <= 0) {
      return;
    }

    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / 24.0, side / 24.0);

    // Khung thoại bo tròn góc kiểu Zalo kèm đuôi nhỏ tinh tế ở góc dưới trái.
    final Path bubblePath = Path()
      ..moveTo(7.2, 1.4)
      ..lineTo(16.8, 1.4)
      ..cubicTo(20.6, 1.4, 22.6, 3.4, 22.6, 7.2)
      ..lineTo(22.6, 15.8)
      ..cubicTo(22.6, 19.6, 20.6, 21.6, 16.8, 21.6)
      ..lineTo(7.4, 21.6)
      ..cubicTo(5.6, 21.6, 3.6, 22.4, 2.0, 22.6)
      ..cubicTo(1.5, 22.65, 1.25, 22.3, 1.45, 21.85)
      ..cubicTo(1.85, 20.85, 2.15, 19.6, 2.0, 18.2)
      ..cubicTo(1.55, 17.1, 1.4, 15.9, 1.4, 14.5)
      ..lineTo(1.4, 7.2)
      ..cubicTo(1.4, 3.4, 3.4, 1.4, 7.2, 1.4)
      ..close();

    final Paint bubblePaint = Paint()
      ..color = _zaloBlue
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(bubblePath, bubblePaint);

    // Chữ "Zalo" trắng vẽ hoàn toàn bằng nét vector sắc nét ở mọi kích thước.
    final Paint strokePaint = Paint()
      ..color = DrivoAuthTokens.surfaceWhite
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    // Z
    final Path zPath = Path()
      ..moveTo(3.85, 8.85)
      ..lineTo(7.55, 8.85)
      ..lineTo(3.85, 14.85)
      ..lineTo(7.65, 14.85);
    canvas.drawPath(zPath, strokePaint);

    // a (vòng bầu + nét thẳng phải)
    final Rect aBowl = Rect.fromCenter(
      center: const Offset(10.85, 12.95),
      width: 3.1,
      height: 3.7,
    );
    canvas.drawOval(aBowl, strokePaint);
    canvas.drawLine(
      const Offset(12.4, 11.15),
      const Offset(12.4, 14.85),
      strokePaint,
    );

    // l
    canvas.drawLine(
      const Offset(14.7, 8.6),
      const Offset(14.7, 14.85),
      strokePaint,
    );

    // o
    final Rect oBowl = Rect.fromCenter(
      center: const Offset(18.4, 12.95),
      width: 3.3,
      height: 3.7,
    );
    canvas.drawOval(oBowl, strokePaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ZaloLogoPainter oldDelegate) => false;
}

/// Nền phần đầu màn hình Đăng nhập với dải gradient dọc `#E4F5F8 -> #FFFFFF`
/// kết hợp các dải sóng chéo bán trong suốt tinh tế ở góc trên.
class IceWaveHeaderBackdrop extends StatelessWidget {
  const IceWaveHeaderBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: CustomPaint(
        painter: const _IceWaveHeaderPainter(),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}

class _IceWaveHeaderPainter extends CustomPainter {
  const _IceWaveHeaderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final Rect bounds = Offset.zero & size;

    // 1. Nền gradient dọc xanh băng -> trắng tinh khiết.
    final Paint basePaint = Paint()
      ..shader = DrivoAuthTokens.iceHeaderGradient.createShader(bounds);
    canvas.drawRect(bounds, basePaint);

    // 2. Dải sóng chéo góc trên phải (xanh băng dịu tạo chiều sâu).
    final Path upperRightWave = Path()
      ..moveTo(size.width * 0.24, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.44)
      ..cubicTo(
        size.width * 0.72,
        size.height * 0.40,
        size.width * 0.46,
        size.height * 0.26,
        size.width * 0.24,
        0,
      )
      ..close();

    final Paint upperRightPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: <Color>[
          Color(0x52BCEBF2),
          Color(0x1800A9C6),
          Color(0x00FFFFFF),
        ],
      ).createShader(bounds)
      ..isAntiAlias = true;
    canvas.drawPath(upperRightWave, upperRightPaint);

    // 3. Dải sóng lụa ngang chéo trải nhẹ từ góc trái trên xuống mép phải.
    final Path diagonalRibbon = Path()
      ..moveTo(0, size.height * 0.06)
      ..cubicTo(
        size.width * 0.28,
        size.height * 0.02,
        size.width * 0.62,
        size.height * 0.30,
        size.width,
        size.height * 0.24,
      )
      ..lineTo(size.width, size.height * 0.68)
      ..cubicTo(
        size.width * 0.64,
        size.height * 0.46,
        size.width * 0.30,
        size.height * 0.66,
        0,
        size.height * 0.50,
      )
      ..close();

    final Paint ribbonPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0x38D2F0F6),
          Color(0x2200A9C6),
          Color(0x00FFFFFF),
        ],
      ).createShader(bounds)
      ..isAntiAlias = true;
    canvas.drawPath(diagonalRibbon, ribbonPaint);

    // 4. Đường sáng trắng dịu vắt chéo phần trên trái tạo hiệu ứng kính mờ nhẹ.
    final Path softHighlightWave = Path()
      ..moveTo(0, size.height * 0.56)
      ..cubicTo(
        size.width * 0.26,
        size.height * 0.66,
        size.width * 0.56,
        size.height * 0.34,
        size.width,
        size.height * 0.58,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final Paint highlightPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0x66FFFFFF),
          Color(0xDDFFFFFF),
          Color(0xFFFFFFFF),
        ],
      ).createShader(bounds)
      ..isAntiAlias = true;
    canvas.drawPath(softHighlightWave, highlightPaint);
  }

  @override
  bool shouldRepaint(covariant _IceWaveHeaderPainter oldDelegate) => false;
}
