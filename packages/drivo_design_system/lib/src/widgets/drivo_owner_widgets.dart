import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tokens/drivo_owner_tokens.dart';

/// Thẻ anh hùng chuyển sắc `#083A4F -> #007991` hiển thị
/// **Thu nhập chờ thanh toán / Số dư đối soát** cho Chủ xe DRIVO.
///
/// Thiết kế đảm bảo an toàn bố cục không tràn viền ngay cả ở màn hình hẹp `320dp`.
class DrivoOwnerHeroBalanceCard extends StatelessWidget {
  const DrivoOwnerHeroBalanceCard({
    super.key,
    required this.title,
    required this.amountLabel,
    required this.subtitle,
    this.secondaryLabel,
    this.secondaryValue,
    this.trailing,
  });

  /// Tiêu đề khối đối soát (ví dụ: `Thu nhập chờ thanh toán (Số dư đối soát)`).
  final String title;

  /// Giá trị số tiền nổi bật định dạng sẵn (ví dụ: `18.450.000đ`).
  final String amountLabel;

  /// Mô tả ngắn về chu kỳ giải ngân TGTT hoặc ghi chú đối soát.
  final String subtitle;

  /// Nhãn dòng thông số phụ tùy chọn (ví dụ: `Khoản dự phòng (Rolling reserve)`).
  final String? secondaryLabel;

  /// Giá trị dòng thông số phụ tùy chọn (ví dụ: `1.500.000đ`).
  final String? secondaryValue;

  /// Tiện ích phụ ở góc trên bên phải (ví dụ: nút xem chi tiết hoặc huy hiệu trạng thái).
  final Widget? trailing;

  bool get _hasSecondary =>
      (secondaryLabel != null && secondaryLabel!.isNotEmpty) ||
      (secondaryValue != null && secondaryValue!.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final bool hasSecondaryLabel =
        secondaryLabel != null && secondaryLabel!.isNotEmpty;
    final bool hasSecondaryValue =
        secondaryValue != null && secondaryValue!.isNotEmpty;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: DrivoOwnerTokens.ownerHeroGradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: DrivoOwnerTokens.surfaceWhite.withValues(alpha: 0.16),
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x26083A4F),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            children: <Widget>[
              Positioned(
                top: -28,
                right: -24,
                child: IgnorePointer(
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: DrivoOwnerTokens.electricTeal.withValues(
                        alpha: 0.16,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: -36,
                right: 36,
                child: IgnorePointer(
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: DrivoOwnerTokens.emeraldGreen.withValues(
                        alpha: 0.14,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final bool bounded = constraints.hasBoundedWidth;
                    final double maxWidth = bounded
                        ? constraints.maxWidth
                        : 320.0;

                    final Widget titleContent = Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.account_balance_outlined,
                            size: 16,
                            color: DrivoOwnerTokens.iceTintBg,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: DrivoOwnerTokens.iceTintBg,
                              height: 1.25,
                            ),
                          ),
                        ),
                      ],
                    );

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: bounded
                              ? MainAxisSize.max
                              : MainAxisSize.min,
                          children: <Widget>[
                            if (bounded)
                              Expanded(child: titleContent)
                            else
                              titleContent,
                            if (trailing != null) ...<Widget>[
                              const SizedBox(width: 8),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: math.max(64.0, maxWidth * 0.46),
                                ),
                                child: trailing,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            amountLabel,
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: DrivoOwnerTokens.surfaceWhite,
                              letterSpacing: -0.5,
                              height: 1.15,
                            ),
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 6),
                          Text(
                            subtitle,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: DrivoOwnerTokens.iceTintBg.withValues(
                                alpha: 0.92,
                              ),
                              height: 1.35,
                            ),
                          ),
                        ],
                        if (_hasSecondary) ...<Widget>[
                          const SizedBox(height: 12),
                          Container(
                            width: bounded ? double.infinity : null,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: DrivoOwnerTokens.surfaceWhite.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: DrivoOwnerTokens.surfaceWhite.withValues(
                                  alpha: 0.18,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: bounded
                                  ? MainAxisSize.max
                                  : MainAxisSize.min,
                              children: <Widget>[
                                if (hasSecondaryLabel)
                                  if (bounded)
                                    Expanded(
                                      child: Text(
                                        secondaryLabel!,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: DrivoOwnerTokens.iceTintBg,
                                          height: 1.3,
                                        ),
                                      ),
                                    )
                                  else
                                    Text(
                                      secondaryLabel!,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: DrivoOwnerTokens.iceTintBg,
                                        height: 1.3,
                                      ),
                                    ),
                                if (hasSecondaryLabel && hasSecondaryValue)
                                  const SizedBox(width: 10),
                                if (hasSecondaryValue)
                                  ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth: math.max(72.0, maxWidth * 0.44),
                                    ),
                                    child: Text(
                                      secondaryValue!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: DrivoOwnerTokens.surfaceWhite,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ô chỉ số vận hành KPI nhỏ gọn dành cho bảng điều khiển Chủ xe Mini-SaaS.
///
/// Bề mặt trắng `#FFFFFF`, bo góc `14dp`, viền mảnh `#E2E8F0` và an toàn
/// không tràn viền ngay cả ở độ rộng nửa màn hình `150dp`.
class DrivoOwnerKpiTile extends StatelessWidget {
  const DrivoOwnerKpiTile({
    super.key,
    required this.label,
    required this.value,
    this.subtitle,
    required this.icon,
    this.accentColor = DrivoOwnerTokens.electricTeal,
  });

  /// Nhãn ngắn của chỉ số (ví dụ: `Calendar Health`, `Yêu cầu SLA 15p`).
  final String label;

  /// Giá trị KPI chính nổi bật (ví dụ: `92/100`, `2 chờ duyệt`).
  final String value;

  /// Chú thích phụ tùy chọn bên dưới giá trị chính.
  final String? subtitle;

  /// Biểu tượng đại diện cho nhóm chỉ số vận hành.
  final IconData icon;

  /// Màu nhấn thương hiệu cho ô biểu tượng và thanh điểm nhấn đầu thẻ.
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: DrivoOwnerTokens.surfaceWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DrivoOwnerTokens.cardBorder),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0A0F2336),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final bool bounded = constraints.hasBoundedWidth;
                final Widget labelWidget = Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: DrivoOwnerTokens.bodySlate,
                    height: 1.2,
                  ),
                );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      mainAxisSize: bounded
                          ? MainAxisSize.max
                          : MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: accentColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          alignment: Alignment.center,
                          child: Icon(icon, size: 17, color: accentColor),
                        ),
                        const SizedBox(width: 8),
                        if (bounded)
                          Expanded(child: labelWidget)
                        else
                          labelWidget,
                      ],
                    ),
                    const SizedBox(height: 10),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 18.5,
                          fontWeight: FontWeight.w800,
                          color: DrivoOwnerTokens.deepNavy,
                          letterSpacing: -0.3,
                          height: 1.15,
                        ),
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: DrivoOwnerTokens.mutedGray,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Huy hiệu đếm ngược hạn duyệt SLA dạng viên thuốc gọn nhẹ cho Chủ xe.
///
/// Chuyển sang tông hổ phách cảnh báo (`#FEF3C7` / `#92400E`) khi
/// `remainingMinutes <= urgentThresholdMinutes` và giữ tông xanh băng
/// (`#E0F4F8` / `#008BA3`) ở trạng thái bình thường.
class DrivoSlaCountdownBadge extends StatelessWidget {
  const DrivoSlaCountdownBadge({
    super.key,
    required this.remainingMinutes,
    this.urgentThresholdMinutes = 5,
  });

  /// Số phút còn lại trước khi chạm hạn duyệt SLA.
  final int remainingMinutes;

  /// Ngưỡng số phút để bật trạng thái khẩn cấp (mặc định `5` phút).
  final int urgentThresholdMinutes;

  static const Color _normalBorder = Color(0xFF99E2EE);

  String _buildLabel() {
    if (remainingMinutes <= 0) {
      return 'Hết hạn SLA';
    }
    if (remainingMinutes >= 60) {
      final int hours = remainingMinutes ~/ 60;
      final int mins = remainingMinutes % 60;
      if (mins == 0) {
        return 'SLA còn ${hours}g';
      }
      return 'SLA còn ${hours}g ${mins}p';
    }
    return 'SLA còn $remainingMinutes phút';
  }

  @override
  Widget build(BuildContext context) {
    final bool isUrgent = remainingMinutes <= urgentThresholdMinutes;
    final Color backgroundColor = isUrgent
        ? DrivoOwnerTokens.warningAmberBg
        : DrivoOwnerTokens.iceTintBg;
    final Color borderColor = isUrgent
        ? DrivoOwnerTokens.warningAmberBorder
        : _normalBorder;
    final Color foregroundColor = isUrgent
        ? DrivoOwnerTokens.warningAmberText
        : DrivoOwnerTokens.electricTealDark;
    final String label = _buildLabel();

    return Semantics(
      label: isUrgent ? 'Cảnh báo khẩn cấp, $label' : label,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: backgroundColor,
          shape: StadiumBorder(side: BorderSide(color: borderColor)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                isUrgent ? Icons.warning_amber_rounded : Icons.timer_outlined,
                size: 14,
                color: foregroundColor,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: foregroundColor,
                    letterSpacing: 0.1,
                    height: 1.15,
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

/// Thước đo ngang sức khỏe lịch xe (**Calendar Health · BR-12**) vẽ hoàn toàn
/// bằng [CustomPainter] với vạch ngưỡng `Instant Book` và nhãn trạng thái rõ nét.
///
/// Thiết kế đảm bảo an toàn không tràn viền ngay cả ở độ rộng hẹp `320dp`.
class DrivoCalendarHealthMeter extends StatelessWidget {
  const DrivoCalendarHealthMeter({
    super.key,
    required this.scorePercent,
    this.minInstantBookPercent = 85.0,
  });

  /// Điểm sức khỏe lịch hiện tại theo thang phần trăm (`0`–`100`).
  final double scorePercent;

  /// Ngưỡng tối thiểu để đủ điều kiện mở `Instant Book` theo quy tắc `BR-12` (mặc định `85.0`).
  final double minInstantBookPercent;

  String _formatPercentValue(double value) {
    if ((value - value.roundToDouble()).abs() < 0.05) {
      return '${value.round()}%';
    }
    return '${value.toStringAsFixed(1)}%';
  }

  @override
  Widget build(BuildContext context) {
    final double clampedScore = scorePercent.isFinite
        ? scorePercent.clamp(0.0, 100.0)
        : 0.0;
    final double clampedThreshold = minInstantBookPercent.isFinite
        ? minInstantBookPercent.clamp(0.0, 100.0)
        : 85.0;

    final bool isEligible = clampedScore >= clampedThreshold;
    final bool isWarning =
        !isEligible &&
        clampedScore >= (clampedThreshold - 15.0).clamp(0.0, 100.0);

    final Color statusBg = isEligible
        ? DrivoOwnerTokens.emeraldSoftBg
        : isWarning
        ? DrivoOwnerTokens.warningAmberBg
        : DrivoOwnerTokens.dangerSoftBg;
    final Color statusBorder = isEligible
        ? DrivoOwnerTokens.emeraldSoftBorder
        : isWarning
        ? DrivoOwnerTokens.warningAmberBorder
        : DrivoOwnerTokens.dangerSoftBorder;
    final Color statusFg = isEligible
        ? DrivoOwnerTokens.emeraldDark
        : isWarning
        ? DrivoOwnerTokens.warningAmberText
        : DrivoOwnerTokens.dangerRed;
    final IconData statusIcon = isEligible
        ? Icons.bolt_rounded
        : isWarning
        ? Icons.info_outline_rounded
        : Icons.warning_amber_rounded;
    final String statusLabel = isEligible
        ? 'Đạt Instant Book'
        : 'Chưa đạt Instant Book';

    final String scoreText = _formatPercentValue(clampedScore);
    final String thresholdText = _formatPercentValue(clampedThreshold);

    return Semantics(
      label:
          'Sức khỏe lịch $scoreText, ngưỡng Instant Book BR-12 là $thresholdText, $statusLabel',
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.hasBoundedWidth
              ? constraints.maxWidth
              : 288.0;

          return SizedBox(
            width: constraints.hasBoundedWidth ? double.infinity : width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: <Widget>[
                            Text(
                              scoreText,
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: DrivoOwnerTokens.deepNavy,
                                letterSpacing: -0.3,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'BR-12',
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: DrivoOwnerTokens.mutedGray,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: math.max(88.0, width * 0.58),
                      ),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: statusBg,
                          shape: StadiumBorder(
                            side: BorderSide(color: statusBorder),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(statusIcon, size: 13.5, color: statusFg),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  statusLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: statusFg,
                                    height: 1.15,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                RepaintBoundary(
                  child: SizedBox(
                    width: double.infinity,
                    height: 26,
                    child: CustomPaint(
                      painter: _DrivoCalendarHealthMeterPainter(
                        scorePercent: clampedScore,
                        minInstantBookPercent: clampedThreshold,
                        isEligible: isEligible,
                        isWarning: isWarning,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Ngưỡng Instant Book (BR-12): ≥ $thresholdText',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: DrivoOwnerTokens.bodySlate,
                          height: 1.25,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${clampedScore.round()}/100',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: statusFg,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DrivoCalendarHealthMeterPainter extends CustomPainter {
  const _DrivoCalendarHealthMeterPainter({
    required this.scorePercent,
    required this.minInstantBookPercent,
    required this.isEligible,
    required this.isWarning,
  });

  final double scorePercent;
  final double minInstantBookPercent;
  final bool isEligible;
  final bool isWarning;

  static const Color _amberLight = Color(0xFFF59E0B);
  static const Color _amberDeep = Color(0xFFD97706);
  static const Color _dangerLight = Color(0xFFEF4444);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    const double trackHeight = 10.0;
    final double trackTop = (size.height - trackHeight) / 2.0 + 2.0;
    final Rect trackRect = Rect.fromLTWH(
      0.0,
      trackTop,
      size.width,
      trackHeight,
    );
    final RRect trackRRect = RRect.fromRectAndRadius(
      trackRect,
      const Radius.circular(trackHeight / 2.0),
    );

    // 1. Rãnh nền thước đo.
    canvas.drawRRect(
      trackRRect,
      Paint()
        ..color = DrivoOwnerTokens.cardBorder
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // 2. Thanh tiến độ điểm sức khỏe lịch với dải chuyển sắc theo trạng thái.
    final double progressRatio = (scorePercent / 100.0).clamp(0.0, 1.0);
    final double fillWidth = size.width * progressRatio;
    if (fillWidth > 0.5) {
      final List<Color> gradientColors = isEligible
          ? const <Color>[
              DrivoOwnerTokens.electricTeal,
              DrivoOwnerTokens.emeraldGreen,
            ]
          : isWarning
          ? const <Color>[_amberLight, _amberDeep]
          : const <Color>[_dangerLight, DrivoOwnerTokens.dangerRed];

      final Rect fillRect = Rect.fromLTWH(
        0.0,
        trackTop,
        math.max(trackHeight, fillWidth).clamp(0.0, size.width),
        trackHeight,
      );

      canvas.save();
      canvas.clipRRect(trackRRect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          fillRect,
          const Radius.circular(trackHeight / 2.0),
        ),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: gradientColors,
          ).createShader(fillRect)
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );

      // Dải sáng nhẹ trên nửa trên thanh đo tạo độ nổi sắc nét.
      canvas.drawRect(
        Rect.fromLTWH(0.0, trackTop, fillRect.width, trackHeight * 0.42),
        Paint()
          ..color = DrivoOwnerTokens.surfaceWhite.withValues(alpha: 0.18)
          ..style = PaintingStyle.fill,
      );
      canvas.restore();
    }

    // 3. Các vạch chia phụ 25% / 50% / 75% giúp ước lượng nhanh trực quan.
    final Paint minorTickPaint = Paint()
      ..color = DrivoOwnerTokens.surfaceWhite.withValues(alpha: 0.55)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    for (final double frac in const <double>[0.25, 0.50, 0.75]) {
      final double x = size.width * frac;
      canvas.drawLine(
        Offset(x, trackTop + 1.5),
        Offset(x, trackTop + trackHeight - 1.5),
        minorTickPaint,
      );
    }

    // 4. Vạch ngưỡng Instant Book (BR-12) có viền trắng chống lẫn nền + mũi tam giác.
    final double thresholdRatio = (minInstantBookPercent / 100.0).clamp(
      0.0,
      1.0,
    );
    final double thresholdX = (size.width * thresholdRatio).clamp(
      3.0,
      math.max(3.0, size.width - 3.0),
    );
    final double tickTop = math.max(4.5, trackTop - 3.5);
    final double tickBottom = math.min(
      size.height - 1.0,
      trackTop + trackHeight + 3.5,
    );

    canvas.drawLine(
      Offset(thresholdX, tickTop),
      Offset(thresholdX, tickBottom),
      Paint()
        ..color = DrivoOwnerTokens.surfaceWhite
        ..strokeWidth = 4.0
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );
    canvas.drawLine(
      Offset(thresholdX, tickTop),
      Offset(thresholdX, tickBottom),
      Paint()
        ..color = DrivoOwnerTokens.deepNavy
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );

    final Path pointer = Path()
      ..moveTo(thresholdX, math.max(4.5, tickTop - 0.5))
      ..lineTo(thresholdX - 3.5, math.max(0.5, tickTop - 4.5))
      ..lineTo(thresholdX + 3.5, math.max(0.5, tickTop - 4.5))
      ..close();
    canvas.drawPath(
      pointer,
      Paint()
        ..color = DrivoOwnerTokens.deepNavy
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _DrivoCalendarHealthMeterPainter oldDelegate) =>
      oldDelegate.scorePercent != scorePercent ||
      oldDelegate.minInstantBookPercent != minInstantBookPercent ||
      oldDelegate.isEligible != isEligible ||
      oldDelegate.isWarning != isWarning;
}
