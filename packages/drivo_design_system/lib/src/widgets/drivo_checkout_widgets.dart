import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tokens/drivo_checkout_tokens.dart';

/// Thanh tiến trình ngang gọn nhẹ gồm nhiều bước cho cụm luồng Cluster 1
/// (`Đặt xe -> Thanh toán -> Hợp đồng`), tối ưu hiển thị không tràn viền
/// ngay cả trên màn hình hẹp `320dp`–`360dp`.
class DrivoCheckoutStepper extends StatelessWidget {
  const DrivoCheckoutStepper({
    super.key,
    required this.currentStep,
    this.steps = const <String>['Đặt xe', 'Thanh toán', 'Hợp đồng'],
  });

  /// Chỉ số bước đang thực hiện (bắt đầu từ `0`).
  final int currentStep;

  /// Danh sách nhãn ngắn cho từng bước.
  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty) {
      return const SizedBox.shrink();
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: DrivoCheckoutTokens.iceHeaderGradient,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (int i = 0; i < steps.length; i++)
              Expanded(
                child: _CheckoutStepItem(
                  index: i,
                  label: steps[i],
                  isFirst: i == 0,
                  isLast: i == steps.length - 1,
                  isCompleted: i < currentStep,
                  isActive: i == currentStep,
                  leftConnectorCompleted: i <= currentStep,
                  rightConnectorCompleted: i < currentStep,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CheckoutStepItem extends StatelessWidget {
  const _CheckoutStepItem({
    required this.index,
    required this.label,
    required this.isFirst,
    required this.isLast,
    required this.isCompleted,
    required this.isActive,
    required this.leftConnectorCompleted,
    required this.rightConnectorCompleted,
  });

  final int index;
  final String label;
  final bool isFirst;
  final bool isLast;
  final bool isCompleted;
  final bool isActive;
  final bool leftConnectorCompleted;
  final bool rightConnectorCompleted;

  @override
  Widget build(BuildContext context) {
    final Color labelColor = isCompleted
        ? DrivoCheckoutTokens.emeraldDark
        : isActive
        ? DrivoCheckoutTokens.deepNavy
        : DrivoCheckoutTokens.mutedGray;

    final FontWeight labelWeight = isActive
        ? FontWeight.w800
        : isCompleted
        ? FontWeight.w700
        : FontWeight.w500;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          height: 28,
          child: Row(
            children: <Widget>[
              Expanded(
                child: isFirst
                    ? const SizedBox.shrink()
                    : Container(
                        height: 2.5,
                        color: leftConnectorCompleted
                            ? DrivoCheckoutTokens.emeraldGreen
                            : DrivoCheckoutTokens.cardBorder,
                      ),
              ),
              _StepBadgeCircle(
                stepNumber: index + 1,
                isCompleted: isCompleted,
                isActive: isActive,
              ),
              Expanded(
                child: isLast
                    ? const SizedBox.shrink()
                    : Container(
                        height: 2.5,
                        color: rightConnectorCompleted
                            ? DrivoCheckoutTokens.emeraldGreen
                            : DrivoCheckoutTokens.cardBorder,
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: labelWeight,
              color: labelColor,
              height: 1.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _StepBadgeCircle extends StatelessWidget {
  const _StepBadgeCircle({
    required this.stepNumber,
    required this.isCompleted,
    required this.isActive,
  });

  final int stepNumber;
  final bool isCompleted;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    if (isCompleted) {
      return Container(
        width: 24,
        height: 24,
        decoration: const BoxDecoration(
          color: DrivoCheckoutTokens.emeraldGreen,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: const Icon(
          Icons.check_rounded,
          size: 14,
          color: DrivoCheckoutTokens.surfaceWhite,
        ),
      );
    }

    if (isActive) {
      return Container(
        width: 24,
        height: 24,
        decoration: const BoxDecoration(
          color: DrivoCheckoutTokens.electricTeal,
          shape: BoxShape.circle,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: DrivoCheckoutTokens.iceTintBg,
              blurRadius: 0,
              spreadRadius: 3,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          '$stepNumber',
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: DrivoCheckoutTokens.surfaceWhite,
            height: 1,
          ),
        ),
      );
    }

    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: DrivoCheckoutTokens.surfaceWhite,
        shape: BoxShape.circle,
        border: Border.all(
          color: DrivoCheckoutTokens.outlineBorder,
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        '$stepNumber',
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: DrivoCheckoutTokens.mutedGray,
          height: 1,
        ),
      ),
    );
  }
}

/// Huy hiệu trạng thái bảo vệ màn hình nhạy cảm (`FLAG_SECURE` / chống chụp
/// màn hình) dạng viên thuốc nhỏ gọn chuẩn thương hiệu DRIVO.
class DrivoSecureScreenBadge extends StatelessWidget {
  const DrivoSecureScreenBadge({
    super.key,
    required this.isActive,
    this.label = 'FLAG_SECURE',
  });

  /// `true` khi lớp bảo vệ chống chụp / che App Switcher đang kích hoạt.
  final bool isActive;

  /// Nhãn ngắn hiển thị bên cạnh biểu tượng khiên bảo vệ.
  final String label;

  @override
  Widget build(BuildContext context) {
    final Color backgroundColor = isActive
        ? DrivoCheckoutTokens.emeraldBadgeBg
        : DrivoCheckoutTokens.surfaceMuted;
    final Color borderColor = isActive
        ? DrivoCheckoutTokens.emeraldSoftBorder
        : DrivoCheckoutTokens.cardBorder;
    final Color foregroundColor = isActive
        ? DrivoCheckoutTokens.emeraldDark
        : DrivoCheckoutTokens.bodySlate;
    final Color iconColor = isActive
        ? DrivoCheckoutTokens.emeraldDark
        : DrivoCheckoutTokens.mutedGray;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: backgroundColor,
        shape: StadiumBorder(side: BorderSide(color: borderColor)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              isActive ? Icons.verified_user_rounded : Icons.shield_outlined,
              size: 14,
              color: iconColor,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                  color: foregroundColor,
                  letterSpacing: 0.15,
                  height: 1.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thẻ nội dung chuẩn hóa của DRIVO với nền `#FFFFFF`, bo góc `16dp`,
/// viền mảnh `1dp #E2E8F0`, đổ bóng tinh tế và phần đầu tùy chọn.
class DrivoSectionCard extends StatelessWidget {
  const DrivoSectionCard({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.icon,
    this.trailing,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final String? title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  bool get _hasHeader =>
      title != null || subtitle != null || icon != null || trailing != null;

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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: padding,
            child: _hasHeader
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          if (icon != null) ...<Widget>[
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: DrivoCheckoutTokens.iceTintBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                icon,
                                size: 18,
                                color: DrivoCheckoutTokens.electricTealDark,
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                if (title != null)
                                  Text(
                                    title!,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: DrivoCheckoutTokens.deepNavy,
                                      height: 1.25,
                                    ),
                                  ),
                                if (subtitle != null) ...<Widget>[
                                  if (title != null) const SizedBox(height: 2),
                                  Text(
                                    subtitle!,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: DrivoCheckoutTokens.mutedGray,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (trailing != null) ...<Widget>[
                            const SizedBox(width: 8),
                            trailing!,
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      child,
                    ],
                  )
                : child,
          ),
        ),
      ),
    );
  }
}

/// Tông màu ngữ nghĩa chuẩn hóa cho [DrivoTrustNoticeBanner].
enum DrivoNoticeTone { emerald, info, warning, danger }

/// Dải thông báo tin cậy / cảnh báo bo góc `12dp` đồng bộ với phong cách
/// thẻ Zero Cọc và dải cảnh báo `BR-01` của DRIVO.
class DrivoTrustNoticeBanner extends StatelessWidget {
  const DrivoTrustNoticeBanner({
    super.key,
    required this.tone,
    required this.title,
    this.message,
    this.icon,
    this.titleKey,
    this.messageKey,
  });

  final DrivoNoticeTone tone;
  final String title;
  final String? message;
  final IconData? icon;
  final Key? titleKey;
  final Key? messageKey;

  @override
  Widget build(BuildContext context) {
    final _NoticeStyle style = _NoticeStyle.fromTone(tone);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: style.backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: style.borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              icon ?? style.defaultIcon,
              size: 20,
              color: style.iconColor,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  key: titleKey,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: style.titleColor,
                    height: 1.25,
                  ),
                ),
                if (message != null && message!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    message!,
                    key: messageKey,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: style.messageColor,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeStyle {
  const _NoticeStyle({
    required this.backgroundColor,
    required this.borderColor,
    required this.iconColor,
    required this.titleColor,
    required this.messageColor,
    required this.defaultIcon,
  });

  final Color backgroundColor;
  final Color borderColor;
  final Color iconColor;
  final Color titleColor;
  final Color messageColor;
  final IconData defaultIcon;

  static const Color _infoBlueBorder = Color(0xFFBAE6FD);

  static _NoticeStyle fromTone(DrivoNoticeTone tone) => switch (tone) {
    DrivoNoticeTone.emerald => const _NoticeStyle(
      backgroundColor: DrivoCheckoutTokens.emeraldSoftBg,
      borderColor: DrivoCheckoutTokens.emeraldSoftBorder,
      iconColor: DrivoCheckoutTokens.emeraldGreen,
      titleColor: DrivoCheckoutTokens.emeraldDark,
      messageColor: DrivoCheckoutTokens.bodySlate,
      defaultIcon: Icons.verified_user_rounded,
    ),
    DrivoNoticeTone.info => const _NoticeStyle(
      backgroundColor: DrivoCheckoutTokens.infoBlueBg,
      borderColor: _infoBlueBorder,
      iconColor: DrivoCheckoutTokens.infoBlueText,
      titleColor: DrivoCheckoutTokens.infoBlueText,
      messageColor: DrivoCheckoutTokens.bodyDark,
      defaultIcon: Icons.info_outline_rounded,
    ),
    DrivoNoticeTone.warning => const _NoticeStyle(
      backgroundColor: DrivoCheckoutTokens.warningAmberBg,
      borderColor: DrivoCheckoutTokens.warningAmberBorder,
      iconColor: DrivoCheckoutTokens.warningAmberText,
      titleColor: DrivoCheckoutTokens.warningAmberText,
      messageColor: DrivoCheckoutTokens.warningAmberText,
      defaultIcon: Icons.warning_amber_rounded,
    ),
    DrivoNoticeTone.danger => const _NoticeStyle(
      backgroundColor: DrivoCheckoutTokens.dangerSoftBg,
      borderColor: DrivoCheckoutTokens.dangerSoftBorder,
      iconColor: DrivoCheckoutTokens.dangerRed,
      titleColor: DrivoCheckoutTokens.dangerRed,
      messageColor: DrivoCheckoutTokens.bodyDark,
      defaultIcon: Icons.error_outline_rounded,
    ),
  };
}

/// Nút hành động chính dạng viên thuốc (`StadiumBorder`) với dải chuyển sắc
/// `#00A9C6 -> #10B981` khi kích hoạt (và xám đá nhạt khi vô hiệu hóa),
/// bọc trực tiếp một [FilledButton] thật để bảo toàn khả năng truy vấn trong
/// widget test (`tester.widget<FilledButton>(find.byKey(...))`).
class DrivoGradientPillButton extends StatelessWidget {
  const DrivoGradientPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.buttonKey,
    this.height = 50,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Key? buttonKey;
  final double height;

  /// Mở rộng hết chiều ngang khả dụng khi ràng buộc bố cục có giới hạn chiều rộng.
  final bool expand;

  static const Color _disabledSlateBg = Color(0xFF94A3B8);

  @override
  Widget build(BuildContext context) {
    if (!expand) {
      return _buildPillButton(minWidth: 0);
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double minWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 0;
        return _buildPillButton(minWidth: minWidth);
      },
    );
  }

  Widget _buildPillButton({required double minWidth}) {
    final bool isEnabled = onPressed != null;

    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        gradient: isEnabled ? DrivoCheckoutTokens.ctaGradient : null,
        color: isEnabled ? null : _disabledSlateBg,
        shadows: isEnabled
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x2E00A9C6),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: FilledButton(
        key: buttonKey,
        onPressed: onPressed,
        style:
            FilledButton.styleFrom(
              backgroundColor: Colors.transparent,
              disabledBackgroundColor: Colors.transparent,
              foregroundColor: DrivoCheckoutTokens.surfaceWhite,
              disabledForegroundColor: DrivoCheckoutTokens.surfaceWhite
                  .withValues(alpha: 0.92),
              elevation: 0,
              shadowColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              minimumSize: Size(minWidth, height),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
              ),
            ).copyWith(
              overlayColor: WidgetStateProperty.resolveWith<Color?>((
                Set<WidgetState> states,
              ) {
                if (states.contains(WidgetState.pressed)) {
                  return DrivoCheckoutTokens.deepNavy.withValues(alpha: 0.14);
                }
                return null;
              }),
            ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 18),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Con dấu chứng thực số dạng hoa thị kèm khiên bảo vệ và dấu kiểm xác nhận,
/// vẽ hoàn toàn bằng vector [CustomPainter] cho Hợp đồng điện tử (CA) và
/// Chứng nhận Bảo hiểm chuyến MIC (không phụ thuộc tài nguyên ảnh ngoài).
class DrivoOfficialSealArtwork extends StatelessWidget {
  const DrivoOfficialSealArtwork({
    super.key,
    this.size = 44,
    this.accentColor = DrivoCheckoutTokens.emeraldGreen,
  });

  final double size;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _DrivoOfficialSealPainter(accentColor: accentColor),
        ),
      ),
    );
  }
}

class _DrivoOfficialSealPainter extends CustomPainter {
  const _DrivoOfficialSealPainter({required this.accentColor});

  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final double side = math.min(size.width, size.height);
    if (side <= 0) {
      return;
    }

    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / 100.0, side / 100.0);

    const Offset center = Offset(50.0, 50.0);
    final Color deepAccent =
        Color.lerp(accentColor, DrivoCheckoutTokens.deepNavy, 0.28) ??
        DrivoCheckoutTokens.emeraldDark;

    // 1. Vành hoa thị 16 cánh mượt đặc trưng của con dấu chứng thực pháp lý.
    const int lobes = 16;
    const double outerPeak = 47.0;
    const double innerValley = 41.2;
    final Path rosettePath = Path();

    for (int i = 0; i < lobes; i++) {
      final double startAngle = (i * 2 * math.pi) / lobes - math.pi / 2;
      final double midAngle = ((i + 0.5) * 2 * math.pi) / lobes - math.pi / 2;
      final double endAngle = ((i + 1) * 2 * math.pi) / lobes - math.pi / 2;

      final Offset startPt = Offset(
        center.dx + innerValley * math.cos(startAngle),
        center.dy + innerValley * math.sin(startAngle),
      );
      final Offset peakCtrl = Offset(
        center.dx + (outerPeak + 2.4) * math.cos(midAngle),
        center.dy + (outerPeak + 2.4) * math.sin(midAngle),
      );
      final Offset endPt = Offset(
        center.dx + innerValley * math.cos(endAngle),
        center.dy + innerValley * math.sin(endAngle),
      );

      if (i == 0) {
        rosettePath.moveTo(startPt.dx, startPt.dy);
      }
      rosettePath.quadraticBezierTo(
        peakCtrl.dx,
        peakCtrl.dy,
        endPt.dx,
        endPt.dy,
      );
    }
    rosettePath.close();

    final Paint rosetteFill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          accentColor.withValues(alpha: 0.16),
          accentColor.withValues(alpha: 0.30),
        ],
      ).createShader(const Rect.fromLTWH(0, 0, 100, 100))
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(rosettePath, rosetteFill);

    final Paint rosetteStroke = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawPath(rosettePath, rosetteStroke);

    // 2. Vòng vạch chứng thực đồng tâm và nền huy chương trắng tinh khiết.
    const int tickCount = 24;
    final Paint tickPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.52)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    for (int i = 0; i < tickCount; i++) {
      final double angle = (i * 2 * math.pi) / tickCount;
      final Offset p1 = Offset(
        center.dx + 34.8 * math.cos(angle),
        center.dy + 34.8 * math.sin(angle),
      );
      final Offset p2 = Offset(
        center.dx + 37.4 * math.cos(angle),
        center.dy + 37.4 * math.sin(angle),
      );
      canvas.drawLine(p1, p2, tickPaint);
    }

    canvas.drawCircle(
      center,
      31.5,
      Paint()
        ..color = DrivoCheckoutTokens.surfaceWhite
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawCircle(
      center,
      31.5,
      Paint()
        ..color = accentColor.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..isAntiAlias = true,
    );

    // 3. Khiên bảo vệ trung tâm với dải sáng chuyển sắc sắc nét.
    final Path shieldPath = Path()
      ..moveTo(50.0, 26.5)
      ..lineTo(66.5, 32.8)
      ..lineTo(66.5, 48.2)
      ..cubicTo(66.5, 60.2, 58.6, 68.5, 50.0, 73.5)
      ..cubicTo(41.4, 68.5, 33.5, 60.2, 33.5, 48.2)
      ..lineTo(33.5, 32.8)
      ..close();

    final Paint shieldFill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[accentColor, deepAccent],
      ).createShader(const Rect.fromLTWH(32, 26, 36, 48))
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(shieldPath, shieldFill);

    // Ánh phản xạ nhẹ phía góc trên trái của khiên.
    final Path sheenPath = Path()
      ..moveTo(50.0, 28.5)
      ..lineTo(35.8, 34.0)
      ..lineTo(35.8, 47.0)
      ..cubicTo(35.8, 52.0, 38.0, 56.5, 41.5, 60.5)
      ..quadraticBezierTo(44.0, 44.0, 50.0, 28.5)
      ..close();
    canvas.drawPath(
      sheenPath,
      Paint()
        ..color = const Color(0x28FFFFFF)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // 4. Dấu kiểm xác thực màu trắng nổi bật chính giữa khiên.
    final Path checkPath = Path()
      ..moveTo(41.2, 50.4)
      ..lineTo(47.2, 56.4)
      ..lineTo(59.4, 43.4);

    canvas.drawPath(
      checkPath,
      Paint()
        ..color = DrivoCheckoutTokens.surfaceWhite
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DrivoOfficialSealPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}
