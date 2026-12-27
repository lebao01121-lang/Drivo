import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tokens/drivo_checkout_tokens.dart';
import 'drivo_checkout_widgets.dart';

/// Vòng cung đo Điểm tín nhiệm (Trust Score) vẽ hoàn toàn bằng [CustomPainter]
/// với dải chuyển sắc cyan-ngọc (`#00A9C6 -> #10B981`) trên nền rãnh mềm
/// (`#E2E8F0`), hiển thị sắc nét `$score/$maxScore` và nhãn hạng `tierLabel`
/// ở chính giữa.
class DrivoTrustScoreDial extends StatelessWidget {
  const DrivoTrustScoreDial({
    super.key,
    required this.score,
    required this.maxScore,
    required this.tierLabel,
    this.size = 128,
  });

  /// Điểm tín nhiệm hiện tại của người dùng.
  final int score;

  /// Điểm tín nhiệm tối đa của thang đo (như `100`).
  final int maxScore;

  /// Nhãn hạng tín nhiệm hiển thị ở tâm vòng đo (như `Hạng Vàng`, `Zero Cọc`).
  final String tierLabel;

  /// Đường kính tổng của vòng đo tính theo logical pixel (mặc định `128`).
  final double size;

  @override
  Widget build(BuildContext context) {
    final double safeSize = math.max(0.0, size);
    if (safeSize == 0) {
      return const SizedBox.shrink();
    }

    final double progress = maxScore <= 0
        ? 0.0
        : (score / maxScore).clamp(0.0, 1.0);
    final double strokeWidth = (safeSize * 0.095).clamp(4.0, 16.0);
    final double innerInset = (strokeWidth + safeSize * 0.08).clamp(8.0, 32.0);
    final double innerMaxWidth = math.max(24.0, safeSize - innerInset * 2);
    final double scoreFontSize = (safeSize * 0.175).clamp(12.0, 28.0);
    final double tierFontSize = (safeSize * 0.092).clamp(9.0, 13.5);
    final bool isHighTier = progress >= 0.8;

    return Semantics(
      label: 'Điểm tín nhiệm $score trên $maxScore, $tierLabel',
      child: RepaintBoundary(
        child: SizedBox(
          width: safeSize,
          height: safeSize,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(
                  painter: _DrivoTrustScoreDialPainter(
                    progress: progress,
                    strokeWidth: strokeWidth,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(innerInset),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '$score/$maxScore',
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: scoreFontSize,
                          fontWeight: FontWeight.w800,
                          color: DrivoCheckoutTokens.deepNavy,
                          letterSpacing: -0.4,
                          height: 1.1,
                        ),
                      ),
                      if (tierLabel.trim().isNotEmpty) ...<Widget>[
                        SizedBox(height: (safeSize * 0.045).clamp(3.0, 7.0)),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: innerMaxWidth),
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              color: isHighTier
                                  ? DrivoCheckoutTokens.emeraldBadgeBg
                                  : DrivoCheckoutTokens.iceTintBg,
                              shape: StadiumBorder(
                                side: BorderSide(
                                  color: isHighTier
                                      ? DrivoCheckoutTokens.emeraldSoftBorder
                                      : const Color(0xFF99E2EE),
                                ),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              child: Text(
                                tierLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: tierFontSize,
                                  fontWeight: FontWeight.w700,
                                  color: isHighTier
                                      ? DrivoCheckoutTokens.emeraldDark
                                      : DrivoCheckoutTokens.electricTealDark,
                                  height: 1.15,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrivoTrustScoreDialPainter extends CustomPainter {
  const _DrivoTrustScoreDialPainter({
    required this.progress,
    required this.strokeWidth,
  });

  final double progress;
  final double strokeWidth;

  // Cung mở 270° (bắt đầu từ 135° ở góc dưới trái, quét theo chiều kim đồng hồ
  // đến 45° ở góc dưới phải), để khoảng hở 90° ở đáy giúp SweepGradient không
  // bao giờ bị lem màu đầu-cuối tại đầu bo tròn StrokeCap.round.
  static const double _startAngle = 0.75 * math.pi;
  static const double _totalSweep = 1.5 * math.pi;

  @override
  void paint(Canvas canvas, Size size) {
    final double side = math.min(size.width, size.height);
    if (side <= 4) {
      return;
    }

    final Offset center = Offset(size.width / 2.0, size.height / 2.0);
    final double radius = math.max(2.0, (side - strokeWidth) / 2.0 - 2.0);
    final Rect arcRect = Rect.fromCircle(center: center, radius: radius);

    // 1. Nền đĩa trong nhẹ nhàng tạo chiều sâu thương hiệu DRIVO.
    final double innerPlateRadius = math.max(1.0, radius - strokeWidth * 0.72);
    canvas.drawCircle(
      center,
      innerPlateRadius,
      Paint()
        ..color = DrivoCheckoutTokens.surfaceWhite
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawCircle(
      center,
      innerPlateRadius,
      Paint()
        ..color = DrivoCheckoutTokens.cardBorder.withValues(alpha: 0.7)
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true,
    );

    // 2. Rãnh cung nền mềm (#E2E8F0) bo tròn hai đầu.
    final Paint trackPaint = Paint()
      ..color = DrivoCheckoutTokens.cardBorder
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;
    canvas.drawArc(arcRect, _startAngle, _totalSweep, false, trackPaint);

    // 3. Cung tiến độ mượt (#00A9C6 -> #10B981) khi progress > 0.
    if (progress > 0) {
      final double clampedProgress = progress.clamp(0.0, 1.0);
      final double activeSweep = math.max(0.02, _totalSweep * clampedProgress);

      // Vầng sáng mờ dịu phía sau cung tiến độ.
      canvas.drawArc(
        arcRect,
        _startAngle,
        activeSweep,
        false,
        Paint()
          ..color = DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.16)
          ..strokeWidth = strokeWidth + 4.0
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke
          ..isAntiAlias = true,
      );

      // Dải SweepGradient xoay điểm nối về chính giữa khoảng hở đáy (90°).
      const SweepGradient progressGradient = SweepGradient(
        startAngle: 0.0,
        endAngle: 2.0 * math.pi,
        colors: <Color>[
          DrivoCheckoutTokens.electricTeal,
          DrivoCheckoutTokens.electricTeal,
          DrivoCheckoutTokens.emeraldGreen,
          DrivoCheckoutTokens.emeraldGreen,
        ],
        stops: <double>[0.0, 0.125, 0.875, 1.0],
        transform: GradientRotation(math.pi / 2.0),
      );

      final Paint progressPaint = Paint()
        ..shader = progressGradient.createShader(arcRect)
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true;
      canvas.drawArc(arcRect, _startAngle, activeSweep, false, progressPaint);

      // Điểm nhấn cuối cung giúp đọc vị trí điểm tín nhiệm trực quan.
      final double tipAngle = _startAngle + activeSweep;
      final Offset tipCenter = Offset(
        center.dx + radius * math.cos(tipAngle),
        center.dy + radius * math.sin(tipAngle),
      );
      final Color tipColor =
          Color.lerp(
            DrivoCheckoutTokens.electricTeal,
            DrivoCheckoutTokens.emeraldGreen,
            clampedProgress,
          ) ??
          DrivoCheckoutTokens.emeraldGreen;

      canvas.drawCircle(
        tipCenter,
        strokeWidth * 0.44,
        Paint()
          ..color = DrivoCheckoutTokens.surfaceWhite
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
      canvas.drawCircle(
        tipCenter,
        strokeWidth * 0.25,
        Paint()
          ..color = tipColor
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DrivoTrustScoreDialPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// Minh họa vector thuần [CustomPainter] hướng dẫn đặt mặt sau CCCD gắn chip /
/// Hộ chiếu ICAO sát ăng-ten NFC của điện thoại kèm các vòng sóng `#00A9C6`
/// đồng tâm (không dùng ảnh PNG/SVG ngoài).
class DrivoNfcScanGuideArtwork extends StatelessWidget {
  const DrivoNfcScanGuideArtwork({
    super.key,
    required this.isScanning,
    this.caption = 'Áp mặt sau CCCD / Hộ chiếu sát ăng-ten NFC',
    this.height = 128,
  });

  /// `true` khi thiết bị đang chủ động đọc chip NFC.
  final bool isScanning;

  /// Dòng hướng dẫn ngắn hiển thị phía dưới khung minh họa NFC.
  final String caption;

  /// Chiều cao vùng vẽ vector NFC tính theo logical pixel (mặc định `128`).
  final double height;

  @override
  Widget build(BuildContext context) {
    final double safeHeight = math.max(0.0, height);
    if (safeHeight == 0) {
      return const SizedBox.shrink();
    }

    final Color borderColor = isScanning
        ? DrivoCheckoutTokens.electricTeal
        : DrivoCheckoutTokens.cardBorder;
    final Color accentColor = isScanning
        ? DrivoCheckoutTokens.emeraldDark
        : DrivoCheckoutTokens.electricTealDark;

    return Semantics(
      label: isScanning ? 'Đang quét chip NFC. $caption' : caption,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.hasBoundedWidth
              ? constraints.maxWidth
              : safeHeight * 2.2;

          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: DrivoCheckoutTokens.iceHeaderGradient,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: borderColor,
                width: isScanning ? 1.4 : 1.0,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: width,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    RepaintBoundary(
                      child: SizedBox(
                        width: width,
                        height: safeHeight,
                        child: CustomPaint(
                          painter: _DrivoNfcScanGuidePainter(
                            isScanning: isScanning,
                          ),
                        ),
                      ),
                    ),
                    if (caption.trim().isNotEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isScanning
                              ? DrivoCheckoutTokens.emeraldSoftBg
                              : DrivoCheckoutTokens.surfaceWhite,
                          border: Border(
                            top: BorderSide(
                              color: isScanning
                                  ? DrivoCheckoutTokens.emeraldSoftBorder
                                  : DrivoCheckoutTokens.cardBorder,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              Icons.nfc_rounded,
                              size: 16,
                              color: accentColor,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                caption,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isScanning
                                      ? DrivoCheckoutTokens.emeraldDark
                                      : DrivoCheckoutTokens.deepNavy,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DrivoNfcScanGuidePainter extends CustomPainter {
  const _DrivoNfcScanGuidePainter({required this.isScanning});

  final bool isScanning;

  static const double _canvasW = 280.0;
  static const double _canvasH = 128.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final double scale = math.min(
      size.width / _canvasW,
      size.height / _canvasH,
    );
    final double offsetX = (size.width - _canvasW * scale) / 2.0;
    final double offsetY = (size.height - _canvasH * scale) / 2.0;

    canvas.save();
    canvas.translate(offsetX, offsetY);
    canvas.scale(scale, scale);

    // Tâm phát sóng NFC giữa cạnh trên mặt lưng điện thoại và chip trên thẻ.
    const Offset waveOrigin = Offset(132.0, 54.0);

    // 1. Vầng sáng nền dịu tại vùng tiếp xúc ăng-ten NFC.
    canvas.drawCircle(
      waveOrigin,
      isScanning ? 48.0 : 40.0,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            (isScanning
                    ? DrivoCheckoutTokens.emeraldGreen
                    : DrivoCheckoutTokens.electricTeal)
                .withValues(alpha: isScanning ? 0.24 : 0.14),
            DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: waveOrigin, radius: 48.0))
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // 2. Các vòng sóng NFC đồng tâm màu #00A9C6 (mạnh hơn khi đang quét).
    final List<double> waveRadii = isScanning
        ? const <double>[14.0, 23.5, 33.0, 42.5]
        : const <double>[15.0, 25.0, 35.0];
    final List<double> waveAlphas = isScanning
        ? const <double>[0.90, 0.65, 0.42, 0.24]
        : const <double>[0.52, 0.32, 0.16];

    for (int i = 0; i < waveRadii.length; i++) {
      final double r = waveRadii[i];
      final Color waveColor = (isScanning && i == 0)
          ? DrivoCheckoutTokens.emeraldGreen
          : DrivoCheckoutTokens.electricTeal;
      final Paint wavePaint = Paint()
        ..color = waveColor.withValues(alpha: waveAlphas[i])
        ..strokeWidth = isScanning ? 2.3 : 1.7
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true;

      final Rect waveRect = Rect.fromCircle(center: waveOrigin, radius: r);
      // Cánh sóng phải hướng sang chip thẻ CCCD/Hộ chiếu.
      canvas.drawArc(
        waveRect,
        -0.34 * math.pi,
        0.68 * math.pi,
        false,
        wavePaint,
      );
      // Cánh sóng trái hướng về ăng-ten điện thoại.
      canvas.drawArc(
        waveRect,
        0.66 * math.pi,
        0.68 * math.pi,
        false,
        wavePaint,
      );
    }

    // 3. Thân điện thoại thông minh bên trái với cụm ăng-ten NFC phía trên lưng.
    const RRect phoneShadow = RRect.fromLTRBXY(
      64.0,
      19.0,
      122.0,
      115.0,
      11.0,
      11.0,
    );
    canvas.drawRRect(
      phoneShadow,
      Paint()
        ..color = DrivoCheckoutTokens.deepNavy.withValues(alpha: 0.10)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    const RRect phoneBody = RRect.fromLTRBXY(
      62.0,
      16.0,
      120.0,
      112.0,
      11.0,
      11.0,
    );
    canvas.drawRRect(
      phoneBody,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[DrivoCheckoutTokens.deepNavy, Color(0xFF163A54)],
        ).createShader(const Rect.fromLTWH(62.0, 16.0, 58.0, 96.0))
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Khung mặt lưng sáng nhẹ bên trong thân máy.
    const RRect phoneInner = RRect.fromLTRBXY(
      66.5,
      21.0,
      115.5,
      107.0,
      7.5,
      7.5,
    );
    canvas.drawRRect(
      phoneInner,
      Paint()
        ..color = DrivoCheckoutTokens.surfaceWhite
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Cụm camera góc trên trái điện thoại.
    const RRect cameraIsland = RRect.fromLTRBXY(
      71.0,
      26.0,
      85.0,
      44.0,
      4.5,
      4.5,
    );
    canvas.drawRRect(
      cameraIsland,
      Paint()
        ..color = DrivoCheckoutTokens.segmentedTrackBg
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawCircle(
      const Offset(78.0, 31.5),
      2.6,
      Paint()
        ..color = DrivoCheckoutTokens.deepNavy
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawCircle(
      const Offset(78.0, 38.5),
      2.6,
      Paint()
        ..color = DrivoCheckoutTokens.bodySlate
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Biểu tượng tâm ăng-ten NFC ở nửa trên điện thoại.
    const Offset phoneAntenna = Offset(101.0, 54.0);
    canvas.drawCircle(
      phoneAntenna,
      9.0,
      Paint()
        ..color = (isScanning
            ? DrivoCheckoutTokens.emeraldBadgeBg
            : DrivoCheckoutTokens.iceTintBg)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawCircle(
      phoneAntenna,
      9.0,
      Paint()
        ..color = isScanning
            ? DrivoCheckoutTokens.emeraldGreen
            : DrivoCheckoutTokens.electricTeal
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true,
    );
    canvas.drawCircle(
      phoneAntenna,
      3.2,
      Paint()
        ..color = isScanning
            ? DrivoCheckoutTokens.emeraldDark
            : DrivoCheckoutTokens.electricTealDark
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Vạch định danh mặt lưng tinh tế.
    canvas.drawLine(
      const Offset(80.0, 94.0),
      const Offset(102.0, 94.0),
      Paint()
        ..color = DrivoCheckoutTokens.cardBorder
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    // 4. Thẻ CCCD gắn chip / Hộ chiếu bên phải (dịch sát hơn khi đang quét).
    final double cardShiftX = isScanning ? -6.0 : 0.0;
    final double cardLeft = 148.0 + cardShiftX;
    const double cardTop = 34.0;
    const double cardW = 78.0;
    const double cardH = 54.0;

    final RRect cardShadow = RRect.fromLTRBXY(
      cardLeft + 2.0,
      cardTop + 3.0,
      cardLeft + cardW + 2.0,
      cardTop + cardH + 3.0,
      8.0,
      8.0,
    );
    canvas.drawRRect(
      cardShadow,
      Paint()
        ..color = DrivoCheckoutTokens.deepNavy.withValues(alpha: 0.09)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    final Rect cardRect = Rect.fromLTWH(cardLeft, cardTop, cardW, cardH);
    final RRect cardRRect = RRect.fromRectAndRadius(
      cardRect,
      const Radius.circular(8.0),
    );
    canvas.drawRRect(
      cardRRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[DrivoCheckoutTokens.surfaceWhite, Color(0xFFF0FAFC)],
        ).createShader(cardRect)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Dải đầu thẻ CCCD / Hộ chiếu ICAO.
    canvas.save();
    canvas.clipRRect(cardRRect);
    canvas.drawRect(
      Rect.fromLTWH(cardLeft, cardTop, cardW, 11.5),
      Paint()
        ..shader = DrivoCheckoutTokens.ctaGradient.createShader(
          Rect.fromLTWH(cardLeft, cardTop, cardW, 11.5),
        )
        ..style = PaintingStyle.fill,
    );
    canvas.restore();

    canvas.drawRRect(
      cardRRect,
      Paint()
        ..color = isScanning
            ? DrivoCheckoutTokens.electricTeal
            : DrivoCheckoutTokens.outlineBorder
        ..strokeWidth = isScanning ? 1.6 : 1.2
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true,
    );

    // Con chip điện tử vàng ánh kim trên thẻ CCCD / Hộ chiếu.
    final RRect chipRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(cardLeft + 9.0, cardTop + 20.0, 17.0, 13.5),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(
      chipRRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFFDE68A), Color(0xFFF59E0B)],
        ).createShader(chipRRect.outerRect)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawRRect(
      chipRRect,
      Paint()
        ..color = const Color(0xFFB45309).withValues(alpha: 0.72)
        ..strokeWidth = 0.9
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true,
    );

    // Mạch chip tinh tế bên trong chip EMV/NFC.
    final Paint chipLinePaint = Paint()
      ..color = const Color(0xFF92400E).withValues(alpha: 0.55)
      ..strokeWidth = 0.85;
    canvas.drawLine(
      Offset(cardLeft + 14.5, cardTop + 20.5),
      Offset(cardLeft + 14.5, cardTop + 33.0),
      chipLinePaint,
    );
    canvas.drawLine(
      Offset(cardLeft + 20.5, cardTop + 20.5),
      Offset(cardLeft + 20.5, cardTop + 33.0),
      chipLinePaint,
    );
    canvas.drawLine(
      Offset(cardLeft + 9.5, cardTop + 26.8),
      Offset(cardLeft + 25.5, cardTop + 26.8),
      chipLinePaint,
    );

    // Các dòng thông tin định danh mô phỏng bên phải chip.
    final Paint cardTextLine = Paint()
      ..color = DrivoCheckoutTokens.deepNavy.withValues(alpha: 0.24)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(cardLeft + 33.0, cardTop + 21.5),
      Offset(cardLeft + 68.0, cardTop + 21.5),
      cardTextLine,
    );
    canvas.drawLine(
      Offset(cardLeft + 33.0, cardTop + 28.5),
      Offset(cardLeft + 61.0, cardTop + 28.5),
      cardTextLine,
    );
    canvas.drawLine(
      Offset(cardLeft + 33.0, cardTop + 35.5),
      Offset(cardLeft + 54.0, cardTop + 35.5),
      Paint()
        ..color = DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.45)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    // Dải mã MRZ mảnh ở cạnh đáy thẻ.
    canvas.drawLine(
      Offset(cardLeft + 9.0, cardTop + 45.0),
      Offset(cardLeft + 68.0, cardTop + 45.0),
      Paint()
        ..color = DrivoCheckoutTokens.outlineBorder
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );

    // 5. Đường căn chỉnh nhỏ nối ăng-ten điện thoại và con chip thẻ.
    final Color guideDotColor = isScanning
        ? DrivoCheckoutTokens.emeraldGreen
        : DrivoCheckoutTokens.electricTeal;
    canvas.drawCircle(
      waveOrigin,
      isScanning ? 4.2 : 3.2,
      Paint()
        ..color = guideDotColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DrivoNfcScanGuidePainter oldDelegate) =>
      oldDelegate.isScanning != isScanning;
}

/// Thẻ mã ưu đãi chuẩn thương hiệu DRIVO với nền trắng `#FFFFFF`, dải nhấn trái
/// `#00A9C6`, đường phân cách đứt nét dọc kiểu cuống vé, nhãn mã ưu đãi và nút
/// CTA dạng viên thuốc (`Áp dụng` / `Đã áp dụng`) an toàn không tràn viền ở `320dp`.
class DrivoVoucherTicketCard extends StatelessWidget {
  const DrivoVoucherTicketCard({
    super.key,
    required this.code,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    this.onApply,
    this.isApplied = false,
    this.actionKey,
  });

  /// Mã ưu đãi (như `DRIVO150K`).
  final String code;

  /// Tiêu đề ngắn của chương trình ưu đãi.
  final String title;

  /// Điều kiện áp dụng hoặc hạn sử dụng của mã ưu đãi.
  final String subtitle;

  /// Nhãn giá trị ưu đãi nổi bật (như `Giảm 150K`, `Khách quay lại`).
  final String badgeText;

  /// Hàm gọi khi người dùng nhấn nút áp dụng mã ưu đãi.
  final VoidCallback? onApply;

  /// `true` khi mã ưu đãi đã được áp dụng cho chuyến đi.
  final bool isApplied;

  /// [Key] tùy chọn gắn trực tiếp lên nút hành động để hỗ trợ kiểm thử widget.
  final Key? actionKey;

  static const Color _disabledSlateBg = Color(0xFF94A3B8);

  @override
  Widget build(BuildContext context) {
    final Color cardBorderColor = isApplied
        ? DrivoCheckoutTokens.emeraldSoftBorder
        : DrivoCheckoutTokens.cardBorder;
    final bool canApply = !isApplied && onApply != null;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: DrivoCheckoutTokens.surfaceWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorderColor),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D0F2336),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          type: MaterialType.transparency,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // 1. Dải nhấn màu xanh cyan #00A9C6 bên trái đặc trưng vé ưu đãi DRIVO.
                Container(width: 6, color: DrivoCheckoutTokens.electricTeal),
                // 2. Khu vực thông tin mã ưu đãi (co giãn linh hoạt, không tràn ở 320dp).
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(11, 11, 8, 11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            if (badgeText.trim().isNotEmpty)
                              _IdentityStatusPill(
                                label: badgeText,
                                tone: isApplied
                                    ? DrivoNoticeTone.emerald
                                    : DrivoNoticeTone.info,
                              ),
                            if (code.trim().isNotEmpty)
                              DecoratedBox(
                                decoration: const ShapeDecoration(
                                  color: DrivoCheckoutTokens.surfaceMuted,
                                  shape: StadiumBorder(
                                    side: BorderSide(
                                      color: DrivoCheckoutTokens.outlineBorder,
                                    ),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      const Icon(
                                        Icons.confirmation_number_outlined,
                                        size: 12,
                                        color: DrivoCheckoutTokens
                                            .electricTealDark,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          code,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: DrivoCheckoutTokens.deepNavy,
                                            letterSpacing: 0.4,
                                            height: 1.15,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: DrivoCheckoutTokens.deepNavy,
                            height: 1.25,
                          ),
                        ),
                        if (subtitle.trim().isNotEmpty) ...<Widget>[
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: DrivoCheckoutTokens.bodySlate,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // 3. Đường cắt dọc nét đứt kiểu cuống vé kèm hai khuyết bán nguyệt.
                SizedBox(
                  width: 12,
                  child: CustomPaint(
                    painter: _VoucherDashedDividerPainter(
                      borderColor: cardBorderColor,
                    ),
                  ),
                ),
                // 4. Nút CTA dạng viên thuốc bên phải (Áp dụng / Đã áp dụng).
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 10, 10),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 102),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          shape: StadiumBorder(
                            side: isApplied
                                ? const BorderSide(
                                    color:
                                        DrivoCheckoutTokens.emeraldSoftBorder,
                                  )
                                : BorderSide.none,
                          ),
                          gradient: canApply
                              ? DrivoCheckoutTokens.ctaGradient
                              : null,
                          color: isApplied
                              ? DrivoCheckoutTokens.emeraldBadgeBg
                              : (canApply ? null : _disabledSlateBg),
                        ),
                        child: FilledButton(
                          key: actionKey,
                          onPressed: onApply,
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            disabledBackgroundColor: Colors.transparent,
                            foregroundColor: isApplied
                                ? DrivoCheckoutTokens.emeraldDark
                                : DrivoCheckoutTokens.surfaceWhite,
                            disabledForegroundColor: isApplied
                                ? DrivoCheckoutTokens.emeraldDark
                                : DrivoCheckoutTokens.surfaceWhite.withValues(
                                    alpha: 0.92,
                                  ),
                            elevation: 0,
                            shadowColor: Colors.transparent,
                            surfaceTintColor: Colors.transparent,
                            minimumSize: const Size(0, 34),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            shape: const StadiumBorder(),
                            textStyle: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              if (isApplied) ...<Widget>[
                                const Icon(Icons.check_rounded, size: 13.5),
                                const SizedBox(width: 3),
                              ],
                              Flexible(
                                child: Text(
                                  isApplied ? 'Đã áp dụng' : 'Áp dụng',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VoucherDashedDividerPainter extends CustomPainter {
  const _VoucherDashedDividerPainter({required this.borderColor});

  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.height <= 12) {
      return;
    }

    final double cx = size.width / 2.0;
    const double notchRadius = 5.0;

    // 1. Đường phân cách đứt nét dọc giữa hai khuyết cuống vé.
    final Paint dashPaint = Paint()
      ..color = DrivoCheckoutTokens.outlineBorder
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;

    const double dashHeight = 4.0;
    const double dashGap = 3.5;
    double y = notchRadius + 4.0;
    final double endY = size.height - notchRadius - 4.0;
    while (y < endY) {
      final double nextY = math.min(y + dashHeight, endY);
      canvas.drawLine(Offset(cx, y), Offset(cx, nextY), dashPaint);
      y += dashHeight + dashGap;
    }

    // 2. Hai khuyết bán nguyệt tinh tế ở mép trên và mép dưới thẻ vé.
    final Paint notchFill = Paint()
      ..color = DrivoCheckoutTokens.surfaceMuted
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final Paint notchStroke = Paint()
      ..color = borderColor
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;

    final Rect topNotch = Rect.fromCircle(
      center: Offset(cx, 0),
      radius: notchRadius,
    );
    canvas.drawArc(topNotch, 0, math.pi, true, notchFill);
    canvas.drawArc(topNotch, 0, math.pi, false, notchStroke);

    final Rect bottomNotch = Rect.fromCircle(
      center: Offset(cx, size.height),
      radius: notchRadius,
    );
    canvas.drawArc(bottomNotch, math.pi, math.pi, true, notchFill);
    canvas.drawArc(bottomNotch, math.pi, math.pi, false, notchStroke);
  }

  @override
  bool shouldRepaint(covariant _VoucherDashedDividerPainter oldDelegate) =>
      oldDelegate.borderColor != borderColor;
}

/// Dòng cài đặt Material 3 sắc nét với ô biểu tượng bo tròn `36x36`, tiêu đề
/// đậm `#0F2336`, phụ đề xám nhẹ, huy hiệu trạng thái tùy chọn theo
/// [DrivoNoticeTone] và mũi tên điều hướng bên phải.
class DrivoSettingsMenuTile extends StatelessWidget {
  const DrivoSettingsMenuTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.badgeText,
    this.badgeTone = DrivoNoticeTone.info,
    this.iconColor,
    this.onTap,
  });

  /// Biểu tượng minh họa chức năng ở đầu dòng.
  final IconData icon;

  /// Tiêu đề chính của mục cài đặt.
  final String title;

  /// Mô tả phụ tùy chọn phía dưới tiêu đề.
  final String? subtitle;

  /// Nhãn trạng thái tùy chọn hiển thị dạng viên thuốc trước mũi tên.
  final String? badgeText;

  /// Tông màu ngữ nghĩa của nhãn [badgeText] (mặc định [DrivoNoticeTone.info]).
  final DrivoNoticeTone badgeTone;

  /// Màu tùy chỉnh cho biểu tượng và nền nhẹ `36x36` (mặc định xanh cyan đậm).
  final Color? iconColor;

  /// Hành động khi người dùng chạm vào dòng cài đặt.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color effectiveIconColor =
        iconColor ?? DrivoCheckoutTokens.electricTealDark;
    final Color iconBadgeBg = iconColor != null
        ? iconColor!.withValues(alpha: 0.12)
        : DrivoCheckoutTokens.iceTintBg;

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBadgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 19, color: effectiveIconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: DrivoCheckoutTokens.deepNavy,
                        height: 1.25,
                      ),
                    ),
                    if (subtitle != null &&
                        subtitle!.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: DrivoCheckoutTokens.mutedGray,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (badgeText != null &&
                  badgeText!.trim().isNotEmpty) ...<Widget>[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 112),
                  child: _IdentityStatusPill(
                    label: badgeText!,
                    tone: badgeTone,
                  ),
                ),
              ],
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: onTap != null
                    ? DrivoCheckoutTokens.mutedGray
                    : DrivoCheckoutTokens.outlineBorder,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thẻ trạng thái rỗng chuẩn thương hiệu DRIVO gồm vòng tròn biểu tượng xanh
/// băng nhẹ (`#E0F4F8`), tiêu đề xanh navy đậm, nội dung xám đá và nút hành động
/// dạng viên thuốc tùy chọn.
class DrivoEmptyStateCard extends StatelessWidget {
  const DrivoEmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.actionKey,
  });

  /// Biểu tượng hiển thị trong vòng tròn xanh băng nhẹ `#E0F4F8`.
  final IconData icon;

  /// Tiêu đề chính của trạng thái rỗng.
  final String title;

  /// Thông điệp giải thích ngắn gọn cho người dùng.
  final String message;

  /// Nhãn nút CTA dạng viên thuốc tùy chọn (ẩn nút khi `null` hoặc rỗng).
  final String? actionLabel;

  /// Hàm gọi khi nhấn nút CTA hành động.
  final VoidCallback? onAction;

  /// [Key] tùy chọn gắn lên nút CTA [FilledButton] phục vụ kiểm thử.
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: DrivoCheckoutTokens.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D0F2336),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: DrivoCheckoutTokens.iceTintBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFBAE6FD)),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 28,
                  color: DrivoCheckoutTokens.electricTealDark,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: DrivoCheckoutTokens.deepNavy,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: DrivoCheckoutTokens.bodySlate,
                  height: 1.4,
                ),
              ),
              if (actionLabel != null &&
                  actionLabel!.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                DrivoGradientPillButton(
                  buttonKey: actionKey,
                  label: actionLabel!,
                  onPressed: onAction,
                  height: 44,
                  expand: false,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _IdentityStatusPill extends StatelessWidget {
  const _IdentityStatusPill({required this.label, required this.tone});

  final String label;
  final DrivoNoticeTone tone;

  @override
  Widget build(BuildContext context) {
    final _IdentityToneColors colors = _IdentityToneColors.fromTone(tone);

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.backgroundColor,
        shape: StadiumBorder(side: BorderSide(color: colors.borderColor)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: colors.foregroundColor,
            letterSpacing: 0.1,
            height: 1.15,
          ),
        ),
      ),
    );
  }
}

class _IdentityToneColors {
  const _IdentityToneColors({
    required this.backgroundColor,
    required this.borderColor,
    required this.foregroundColor,
  });

  final Color backgroundColor;
  final Color borderColor;
  final Color foregroundColor;

  static const Color _infoBlueBorder = Color(0xFFBAE6FD);

  static _IdentityToneColors fromTone(DrivoNoticeTone tone) => switch (tone) {
    DrivoNoticeTone.emerald => const _IdentityToneColors(
      backgroundColor: DrivoCheckoutTokens.emeraldBadgeBg,
      borderColor: DrivoCheckoutTokens.emeraldSoftBorder,
      foregroundColor: DrivoCheckoutTokens.emeraldDark,
    ),
    DrivoNoticeTone.info => const _IdentityToneColors(
      backgroundColor: DrivoCheckoutTokens.infoBlueBg,
      borderColor: _infoBlueBorder,
      foregroundColor: DrivoCheckoutTokens.infoBlueText,
    ),
    DrivoNoticeTone.warning => const _IdentityToneColors(
      backgroundColor: DrivoCheckoutTokens.warningAmberBg,
      borderColor: DrivoCheckoutTokens.warningAmberBorder,
      foregroundColor: DrivoCheckoutTokens.warningAmberText,
    ),
    DrivoNoticeTone.danger => const _IdentityToneColors(
      backgroundColor: DrivoCheckoutTokens.dangerSoftBg,
      borderColor: DrivoCheckoutTokens.dangerSoftBorder,
      foregroundColor: DrivoCheckoutTokens.dangerRed,
    ),
  };
}
