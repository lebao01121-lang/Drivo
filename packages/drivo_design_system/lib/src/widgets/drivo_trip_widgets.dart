import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tokens/drivo_checkout_tokens.dart';
import 'drivo_checkout_widgets.dart';

/// Nhãn trạng thái chuyến đi dạng viên thuốc gọn gàng (`StadiumBorder`) đồng bộ
/// tông màu ngữ nghĩa [DrivoNoticeTone] và bảng màu [DrivoCheckoutTokens].
class DrivoTripStatusPill extends StatelessWidget {
  const DrivoTripStatusPill({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
  });

  /// Nhãn ngắn mô tả trạng thái đơn đặt xe hoặc hành trình.
  final String label;

  /// Tông màu ngữ nghĩa (`emerald`, `info`, `warning`, `danger`).
  final DrivoNoticeTone tone;

  /// Biểu tượng tùy chọn phía trước nhãn; khi `null` hiển thị chấm trạng thái nhỏ.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final _TripToneStyle style = _TripToneStyle.fromTone(tone);

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: style.backgroundColor,
        shape: StadiumBorder(side: BorderSide(color: style.borderColor)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null)
              Icon(icon, size: 13.5, color: style.iconColor)
            else
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: style.dotColor,
                  shape: BoxShape.circle,
                ),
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
                  color: style.foregroundColor,
                  letterSpacing: 0.1,
                  height: 1.15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TripToneStyle {
  const _TripToneStyle({
    required this.backgroundColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.iconColor,
    required this.dotColor,
  });

  final Color backgroundColor;
  final Color borderColor;
  final Color foregroundColor;
  final Color iconColor;
  final Color dotColor;

  static const Color _infoBlueBorder = Color(0xFFBAE6FD);

  static _TripToneStyle fromTone(DrivoNoticeTone tone) => switch (tone) {
    DrivoNoticeTone.emerald => const _TripToneStyle(
      backgroundColor: DrivoCheckoutTokens.emeraldBadgeBg,
      borderColor: DrivoCheckoutTokens.emeraldSoftBorder,
      foregroundColor: DrivoCheckoutTokens.emeraldDark,
      iconColor: DrivoCheckoutTokens.emeraldDark,
      dotColor: DrivoCheckoutTokens.emeraldGreen,
    ),
    DrivoNoticeTone.info => const _TripToneStyle(
      backgroundColor: DrivoCheckoutTokens.infoBlueBg,
      borderColor: _infoBlueBorder,
      foregroundColor: DrivoCheckoutTokens.infoBlueText,
      iconColor: DrivoCheckoutTokens.infoBlueText,
      dotColor: DrivoCheckoutTokens.electricTeal,
    ),
    DrivoNoticeTone.warning => const _TripToneStyle(
      backgroundColor: DrivoCheckoutTokens.warningAmberBg,
      borderColor: DrivoCheckoutTokens.warningAmberBorder,
      foregroundColor: DrivoCheckoutTokens.warningAmberText,
      iconColor: DrivoCheckoutTokens.warningAmberText,
      dotColor: Color(0xFFD97706),
    ),
    DrivoNoticeTone.danger => const _TripToneStyle(
      backgroundColor: DrivoCheckoutTokens.dangerSoftBg,
      borderColor: DrivoCheckoutTokens.dangerSoftBorder,
      foregroundColor: DrivoCheckoutTokens.dangerRed,
      iconColor: DrivoCheckoutTokens.dangerRed,
      dotColor: DrivoCheckoutTokens.dangerRed,
    ),
  };
}

/// Dòng thời gian dọc trực quan ánh xạ đầy đủ 12 trạng thái Booking State
/// Machine của DRIVO thành 6 mốc chính rõ ràng kèm nhãn ngoại lệ nổi bật cho
/// `OVERDUE`, `ACCIDENT_IMPOUNDED`, `DISPUTED` và `CANCELLED`.
///
/// Thiết kế an toàn không tràn viền ngay cả ở màn hình hẹp `320dp`.
class DrivoLifecycleTimeline12 extends StatelessWidget {
  const DrivoLifecycleTimeline12({super.key, required this.currentStatusApi});

  /// Giá trị API chuẩn của 12 trạng thái Booking State Machine
  /// (ví dụ: `PENDING_PAYMENT`, `READY_FOR_HANDOVER`, `IN_PROGRESS`, `OVERDUE`).
  final String currentStatusApi;

  static const List<_LifecycleStageMeta> _stages = <_LifecycleStageMeta>[
    _LifecycleStageMeta(
      title: 'Đặt cọc & Xác nhận',
      defaultSubtitle: 'Đặt cọc giữ chỗ & chờ Chủ xe xác nhận đơn',
    ),
    _LifecycleStageMeta(
      title: 'Thanh toán đủ T-24h',
      defaultSubtitle: 'Hoàn tất thanh toán phần còn lại trước giờ nhận xe',
    ),
    _LifecycleStageMeta(
      title: 'Sẵn sàng nhận xe',
      defaultSubtitle: 'Kiểm tra biên bản bàn giao 16+ điểm & nhận chìa',
    ),
    _LifecycleStageMeta(
      title: 'Đang vận hành',
      defaultSubtitle: 'Hành trình đang diễn ra an toàn',
    ),
    _LifecycleStageMeta(
      title: 'Đối soát 24h',
      defaultSubtitle: 'Kiểm tra phụ phí, ODO & năng lượng trong 24 giờ',
    ),
    _LifecycleStageMeta(
      title: 'Hoàn tất',
      defaultSubtitle: 'Đóng chuyến đi & mở đánh giá hai chiều 7 ngày',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final String normalized = currentStatusApi.trim().toUpperCase();
    final _LifecycleStatusSpec spec = _LifecycleStatusSpec.resolve(normalized);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (spec.isException) ...<Widget>[
          _LifecycleExceptionCallout(spec: spec),
          const SizedBox(height: 12),
        ],
        for (int i = 0; i < _stages.length; i++)
          _LifecycleStageRow(
            index: i,
            isLast: i == _stages.length - 1,
            title: _stages[i].title,
            subtitle: i == spec.activeStageIndex
                ? spec.stageDetail
                : _stages[i].defaultSubtitle,
            visualState: _stageVisualState(index: i, spec: spec),
            activeBadgeLabel: i == spec.activeStageIndex
                ? spec.activeStageBadgeLabel
                : null,
            activeBadgeTone: spec.activeStageBadgeTone,
            nextConnectorCompleted: _isNextConnectorCompleted(
              index: i,
              spec: spec,
            ),
          ),
      ],
    );
  }

  _TimelineNodeState _stageVisualState({
    required int index,
    required _LifecycleStatusSpec spec,
  }) {
    if (spec.allCompleted) {
      return _TimelineNodeState.completed;
    }
    if (index < spec.activeStageIndex) {
      return _TimelineNodeState.completed;
    }
    if (index == spec.activeStageIndex) {
      if (spec.isException) {
        return spec.exceptionTone == DrivoNoticeTone.warning
            ? _TimelineNodeState.warning
            : _TimelineNodeState.danger;
      }
      return _TimelineNodeState.active;
    }
    return _TimelineNodeState.upcoming;
  }

  bool _isNextConnectorCompleted({
    required int index,
    required _LifecycleStatusSpec spec,
  }) {
    if (index >= _stages.length - 1) {
      return false;
    }
    if (spec.allCompleted) {
      return true;
    }
    return index < spec.activeStageIndex;
  }
}

enum _TimelineNodeState { completed, active, warning, danger, upcoming }

class _LifecycleStageMeta {
  const _LifecycleStageMeta({
    required this.title,
    required this.defaultSubtitle,
  });

  final String title;
  final String defaultSubtitle;
}

class _LifecycleStatusSpec {
  const _LifecycleStatusSpec({
    required this.activeStageIndex,
    required this.stageDetail,
    required this.activeStageBadgeLabel,
    required this.activeStageBadgeTone,
    this.allCompleted = false,
    this.isException = false,
    this.exceptionPillLabel = '',
    this.exceptionMessage = '',
    this.exceptionTone = DrivoNoticeTone.info,
    this.exceptionIcon = Icons.info_outline_rounded,
  });

  final int activeStageIndex;
  final String stageDetail;
  final String activeStageBadgeLabel;
  final DrivoNoticeTone activeStageBadgeTone;
  final bool allCompleted;
  final bool isException;
  final String exceptionPillLabel;
  final String exceptionMessage;
  final DrivoNoticeTone exceptionTone;
  final IconData exceptionIcon;

  static _LifecycleStatusSpec resolve(
    String normalizedStatus,
  ) => switch (normalizedStatus) {
    'PENDING_PAYMENT' => const _LifecycleStatusSpec(
      activeStageIndex: 0,
      stageDetail: 'Chờ thanh toán cọc giữ chỗ qua đối tác TGTT',
      activeStageBadgeLabel: 'Chờ cọc',
      activeStageBadgeTone: DrivoNoticeTone.info,
    ),
    'PENDING_APPROVAL' => const _LifecycleStatusSpec(
      activeStageIndex: 0,
      stageDetail: 'Đã ghi nhận đặt cọc · Chờ Chủ xe xác nhận đơn',
      activeStageBadgeLabel: 'Chờ duyệt',
      activeStageBadgeTone: DrivoNoticeTone.warning,
    ),
    'CONFIRMED' => const _LifecycleStatusSpec(
      activeStageIndex: 0,
      stageDetail: 'Chủ xe đã xác nhận · Chờ nhịp thanh toán T-24h',
      activeStageBadgeLabel: 'Đã xác nhận',
      activeStageBadgeTone: DrivoNoticeTone.emerald,
    ),
    'AWAITING_FINAL_PAYMENT' => const _LifecycleStatusSpec(
      activeStageIndex: 1,
      stageDetail: 'Cần thanh toán phần còn lại trước mốc T-24h nhận xe',
      activeStageBadgeLabel: 'Chờ thanh toán đủ',
      activeStageBadgeTone: DrivoNoticeTone.warning,
    ),
    'READY_FOR_HANDOVER' => const _LifecycleStatusSpec(
      activeStageIndex: 2,
      stageDetail: 'Sẵn sàng kiểm tra 16+ điểm & nhận chìa khóa xe',
      activeStageBadgeLabel: 'Sẵn sàng',
      activeStageBadgeTone: DrivoNoticeTone.emerald,
    ),
    'IN_PROGRESS' => const _LifecycleStatusSpec(
      activeStageIndex: 3,
      stageDetail: 'Chuyến đi đang hoạt động cùng hỗ trợ 24/7',
      activeStageBadgeLabel: 'Đang chạy',
      activeStageBadgeTone: DrivoNoticeTone.info,
    ),
    'OVERDUE' => const _LifecycleStatusSpec(
      activeStageIndex: 3,
      stageDetail: 'Chuyến đi đã vượt thời gian trả xe dự kiến',
      activeStageBadgeLabel: 'Quá hạn',
      activeStageBadgeTone: DrivoNoticeTone.warning,
      isException: true,
      exceptionPillLabel: 'Quá giờ trả xe',
      exceptionMessage: 'Vui lòng gửi yêu cầu gia hạn chuyến hoặc hoàn tất bàn giao trả xe sớm.',
      exceptionTone: DrivoNoticeTone.warning,
      exceptionIcon: Icons.schedule_rounded,
    ),
    'ACCIDENT_IMPOUNDED' => const _LifecycleStatusSpec(
      activeStageIndex: 3,
      stageDetail: 'Tạm dừng hành trình do ghi nhận sự cố / tạm giữ xe',
      activeStageBadgeLabel: 'Sự cố',
      activeStageBadgeTone: DrivoNoticeTone.danger,
      isException: true,
      exceptionPillLabel: 'Sự cố / Tạm giữ xe',
      exceptionMessage: 'Đơn chuyển trạng thái xử lý khẩn cấp — kết nối SOS 24/7 để hỗ trợ hiện trường.',
      exceptionTone: DrivoNoticeTone.danger,
      exceptionIcon: Icons.warning_amber_rounded,
    ),
    'SETTLEMENT_WINDOW_24H' => const _LifecycleStatusSpec(
      activeStageIndex: 4,
      stageDetail: 'Đang trong khung đối soát 24 giờ sau khi bàn giao trả',
      activeStageBadgeLabel: 'Đang đối soát',
      activeStageBadgeTone: DrivoNoticeTone.info,
    ),
    'DISPUTED' => const _LifecycleStatusSpec(
      activeStageIndex: 4,
      stageDetail: 'Đang giải quyết khiếu nại & tạm giữ khoản đối soát',
      activeStageBadgeLabel: 'Khiếu nại',
      activeStageBadgeTone: DrivoNoticeTone.danger,
      isException: true,
      exceptionPillLabel: 'Đang khiếu nại',
      exceptionMessage: 'Hồ sơ tranh chấp đang được đối chiếu theo biên bản bàn giao WORM SHA-256.',
      exceptionTone: DrivoNoticeTone.danger,
      exceptionIcon: Icons.gavel_rounded,
    ),
    'COMPLETED' => const _LifecycleStatusSpec(
      activeStageIndex: 5,
      stageDetail: 'Đã hoàn tất đối soát · Sẵn sàng đánh giá hai chiều',
      activeStageBadgeLabel: 'Đã đóng chuyến',
      activeStageBadgeTone: DrivoNoticeTone.emerald,
      allCompleted: true,
    ),
    'CANCELLED' => const _LifecycleStatusSpec(
      activeStageIndex: 0,
      stageDetail: 'Đơn đặt xe đã dừng trước khi hoàn thành hành trình',
      activeStageBadgeLabel: 'Đã hủy',
      activeStageBadgeTone: DrivoNoticeTone.danger,
      isException: true,
      exceptionPillLabel: 'Đã hủy chuyến',
      exceptionMessage:
          'Đơn đặt xe đã hủy theo chính sách áp dụng tại thời điểm yêu cầu.',
      exceptionTone: DrivoNoticeTone.danger,
      exceptionIcon: Icons.cancel_outlined,
    ),
    _ => _LifecycleStatusSpec(
      activeStageIndex: 0,
      stageDetail: normalizedStatus.isEmpty
          ? 'Đang cập nhật trạng thái đơn đặt xe'
          : 'Trạng thái hiện tại: $normalizedStatus',
      activeStageBadgeLabel: 'Đang xử lý',
      activeStageBadgeTone: DrivoNoticeTone.info,
    ),
  };
}

class _LifecycleExceptionCallout extends StatelessWidget {
  const _LifecycleExceptionCallout({required this.spec});

  final _LifecycleStatusSpec spec;

  @override
  Widget build(BuildContext context) {
    final bool isWarning = spec.exceptionTone == DrivoNoticeTone.warning;
    final Color bgColor = isWarning
        ? DrivoCheckoutTokens.warningAmberBg
        : DrivoCheckoutTokens.dangerSoftBg;
    final Color borderColor = isWarning
        ? DrivoCheckoutTokens.warningAmberBorder
        : DrivoCheckoutTokens.dangerSoftBorder;
    final Color messageColor = isWarning
        ? DrivoCheckoutTokens.warningAmberText
        : DrivoCheckoutTokens.bodyDark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DrivoTripStatusPill(
            label: spec.exceptionPillLabel,
            tone: spec.exceptionTone,
            icon: spec.exceptionIcon,
          ),
          const SizedBox(height: 6),
          Text(
            spec.exceptionMessage,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: messageColor,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _LifecycleStageRow extends StatelessWidget {
  const _LifecycleStageRow({
    required this.index,
    required this.isLast,
    required this.title,
    required this.subtitle,
    required this.visualState,
    required this.activeBadgeLabel,
    required this.activeBadgeTone,
    required this.nextConnectorCompleted,
  });

  final int index;
  final bool isLast;
  final String title;
  final String subtitle;
  final _TimelineNodeState visualState;
  final String? activeBadgeLabel;
  final DrivoNoticeTone activeBadgeTone;
  final bool nextConnectorCompleted;

  @override
  Widget build(BuildContext context) {
    final Color titleColor = switch (visualState) {
      _TimelineNodeState.completed => DrivoCheckoutTokens.emeraldDark,
      _TimelineNodeState.active => DrivoCheckoutTokens.deepNavy,
      _TimelineNodeState.warning => DrivoCheckoutTokens.warningAmberText,
      _TimelineNodeState.danger => DrivoCheckoutTokens.dangerRed,
      _TimelineNodeState.upcoming => DrivoCheckoutTokens.mutedGray,
    };

    final FontWeight titleWeight = switch (visualState) {
      _TimelineNodeState.active ||
      _TimelineNodeState.warning ||
      _TimelineNodeState.danger => FontWeight.w800,
      _TimelineNodeState.completed => FontWeight.w700,
      _TimelineNodeState.upcoming => FontWeight.w500,
    };

    final Color subtitleColor = visualState == _TimelineNodeState.upcoming
        ? DrivoCheckoutTokens.mutedGray
        : DrivoCheckoutTokens.bodySlate;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 28,
            child: Column(
              children: <Widget>[
                _LifecycleNodeBadge(
                  stepNumber: index + 1,
                  visualState: visualState,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      decoration: BoxDecoration(
                        color: nextConnectorCompleted
                            ? DrivoCheckoutTokens.emeraldGreen
                            : DrivoCheckoutTokens.cardBorder,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: titleWeight,
                          color: titleColor,
                          height: 1.25,
                        ),
                      ),
                      if (activeBadgeLabel != null)
                        DrivoTripStatusPill(
                          label: activeBadgeLabel!,
                          tone: activeBadgeTone,
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w400,
                      color: subtitleColor,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LifecycleNodeBadge extends StatelessWidget {
  const _LifecycleNodeBadge({
    required this.stepNumber,
    required this.visualState,
  });

  final int stepNumber;
  final _TimelineNodeState visualState;

  @override
  Widget build(BuildContext context) {
    return switch (visualState) {
      _TimelineNodeState.completed => Container(
        width: 22,
        height: 22,
        decoration: const BoxDecoration(
          color: DrivoCheckoutTokens.emeraldGreen,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: const Icon(
          Icons.check_rounded,
          size: 13,
          color: DrivoCheckoutTokens.surfaceWhite,
        ),
      ),
      _TimelineNodeState.active => Container(
        width: 22,
        height: 22,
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
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: DrivoCheckoutTokens.surfaceWhite,
            height: 1,
          ),
        ),
      ),
      _TimelineNodeState.warning => Container(
        width: 22,
        height: 22,
        decoration: const BoxDecoration(
          color: Color(0xFFD97706),
          shape: BoxShape.circle,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: DrivoCheckoutTokens.warningAmberBg,
              blurRadius: 0,
              spreadRadius: 3,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: const Icon(
          Icons.priority_high_rounded,
          size: 13,
          color: DrivoCheckoutTokens.surfaceWhite,
        ),
      ),
      _TimelineNodeState.danger => Container(
        width: 22,
        height: 22,
        decoration: const BoxDecoration(
          color: DrivoCheckoutTokens.dangerRed,
          shape: BoxShape.circle,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: DrivoCheckoutTokens.dangerSoftBg,
              blurRadius: 0,
              spreadRadius: 3,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: const Icon(
          Icons.priority_high_rounded,
          size: 13,
          color: DrivoCheckoutTokens.surfaceWhite,
        ),
      ),
      _TimelineNodeState.upcoming => Container(
        width: 22,
        height: 22,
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
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: DrivoCheckoutTokens.mutedGray,
            height: 1,
          ),
        ),
      ),
    };
  }
}

/// Thanh tiến độ kiểm tra bàn giao 16+ điểm với dải chuyển sắc cyan-ngọc
/// (`#00A9C6 -> #10B981`) và huy hiệu bộ đếm `capturedPoints / requiredPoints điểm`.
class DrivoHandoverChecklistProgress extends StatelessWidget {
  const DrivoHandoverChecklistProgress({
    super.key,
    required this.capturedPoints,
    required this.requiredPoints,
    this.subtitle,
  });

  /// Số góc ảnh / điểm kiểm tra đã ghi nhận.
  final int capturedPoints;

  /// Tổng số điểm kiểm tra tối thiểu theo quy chuẩn bàn giao.
  final int requiredPoints;

  /// Dòng mô tả bổ sung tùy chọn (ví dụ: trạng thái đồng bộ WORM SHA-256).
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final int safeCaptured = math.max(0, capturedPoints);
    final int safeRequired = math.max(0, requiredPoints);
    final double progress = safeRequired == 0
        ? 0.0
        : (safeCaptured / safeRequired).clamp(0.0, 1.0);
    final bool isComplete = safeRequired > 0 && safeCaptured >= safeRequired;

    final Color containerBg = isComplete
        ? DrivoCheckoutTokens.emeraldSoftBg
        : DrivoCheckoutTokens.surfaceMuted;
    final Color containerBorder = isComplete
        ? DrivoCheckoutTokens.emeraldSoftBorder
        : DrivoCheckoutTokens.cardBorder;
    final Color badgeBg = isComplete
        ? DrivoCheckoutTokens.emeraldBadgeBg
        : DrivoCheckoutTokens.iceTintBg;
    final Color badgeBorder = isComplete
        ? DrivoCheckoutTokens.emeraldSoftBorder
        : const Color(0xFF99E2EE);
    final Color badgeFg = isComplete
        ? DrivoCheckoutTokens.emeraldDark
        : DrivoCheckoutTokens.electricTealDark;

    return Semantics(
      label: 'Tiến độ kiểm tra bàn giao $safeCaptured trên $safeRequired điểm',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: containerBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: containerBorder),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          isComplete
                              ? 'Đủ điểm bàn giao'
                              : 'Tiến độ kiểm tra bàn giao',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: isComplete
                                ? DrivoCheckoutTokens.emeraldDark
                                : DrivoCheckoutTokens.deepNavy,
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
                  const SizedBox(width: 8),
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: badgeBg,
                      shape: StadiumBorder(
                        side: BorderSide(color: badgeBorder),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            isComplete
                                ? Icons.check_circle_rounded
                                : Icons.camera_alt_outlined,
                            size: 13.5,
                            color: badgeFg,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '$safeCaptured / $safeRequired điểm',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: badgeFg,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  height: 8,
                  width: double.infinity,
                  color: DrivoCheckoutTokens.cardBorder,
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: progress,
                    heightFactor: 1,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: DrivoCheckoutTokens.ctaGradient,
                        borderRadius: BorderRadius.all(Radius.circular(999)),
                      ),
                    ),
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

/// Sơ đồ bản vẽ kỹ thuật nhìn từ trên xuống của xe ô tô vẽ hoàn toàn bằng
/// [CustomPainter], làm nổi bật các vùng kiểm tra (`front`, `rear`, `left`,
/// `right`, `roof`, `interior`) bằng sắc cyan `#00A9C6` và ngọc `#10B981`.
class DrivoVehicleDamageMapArtwork extends StatelessWidget {
  const DrivoVehicleDamageMapArtwork({
    super.key,
    this.highlightedZones = const <String>{},
    this.height = 132,
  });

  /// Tập tên vùng kiểm tra đang được làm nổi bật:
  /// `front`, `rear`, `left`, `right`, `roof`, `interior`.
  final Set<String> highlightedZones;

  /// Chiều cao khung bản vẽ (mặc định `132dp`).
  final double height;

  @override
  Widget build(BuildContext context) {
    final Set<String> normalizedZones = highlightedZones
        .map((String z) => z.trim().toLowerCase())
        .where((String z) => z.isNotEmpty)
        .toSet();

    final double safeHeight = math.max(0.0, height);
    if (safeHeight == 0) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : safeHeight * 2.2;

        return RepaintBoundary(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: DrivoCheckoutTokens.surfaceMuted,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: DrivoCheckoutTokens.cardBorder),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: width,
                height: safeHeight,
                child: CustomPaint(
                  painter: _DrivoVehicleDamageMapPainter(
                    highlightedZones: normalizedZones,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DrivoVehicleDamageMapPainter extends CustomPainter {
  const _DrivoVehicleDamageMapPainter({required this.highlightedZones});

  final Set<String> highlightedZones;

  static const double _canvasW = 300.0;
  static const double _canvasH = 132.0;

  bool _isHighlighted(String zone) => highlightedZones.contains(zone);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    // 1. Nền lưới bản vẽ kỹ thuật mờ trên toàn bộ khung widget.
    _paintBlueprintGrid(canvas, size);

    // 2. Canh tỷ lệ chuẩn 300x132 ở chính giữa (BoxFit.contain).
    final double scale = math.min(
      size.width / _canvasW,
      size.height / _canvasH,
    );
    final double offsetX = (size.width - _canvasW * scale) / 2.0;
    final double offsetY = (size.height - _canvasH * scale) / 2.0;

    canvas.save();
    canvas.translate(offsetX, offsetY);
    canvas.scale(scale, scale);

    _paintCornerBrackets(canvas);
    _paintCarShadow(canvas);
    _paintWheelsAndMirrors(canvas);
    _paintBaseChassis(canvas);
    _paintInspectionZones(canvas);
    _paintCarDetails(canvas);
    _paintZoneMarkers(canvas);

    canvas.restore();
  }

  void _paintBlueprintGrid(Canvas canvas, Size size) {
    final Paint gridPaint = Paint()
      ..color = DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.08)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;

    const double step = 16.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
  }

  void _paintCornerBrackets(Canvas canvas) {
    final Paint bracketPaint = Paint()
      ..color = DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.35)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const double m = 10.0;
    const double len = 9.0;

    // Top-left
    canvas.drawLine(const Offset(m, m), const Offset(m + len, m), bracketPaint);
    canvas.drawLine(const Offset(m, m), const Offset(m, m + len), bracketPaint);
    // Top-right
    canvas.drawLine(
      const Offset(_canvasW - m, m),
      const Offset(_canvasW - m - len, m),
      bracketPaint,
    );
    canvas.drawLine(
      const Offset(_canvasW - m, m),
      const Offset(_canvasW - m, m + len),
      bracketPaint,
    );
    // Bottom-left
    canvas.drawLine(
      const Offset(m, _canvasH - m),
      const Offset(m + len, _canvasH - m),
      bracketPaint,
    );
    canvas.drawLine(
      const Offset(m, _canvasH - m),
      const Offset(m, _canvasH - m - len),
      bracketPaint,
    );
    // Bottom-right
    canvas.drawLine(
      const Offset(_canvasW - m, _canvasH - m),
      const Offset(_canvasW - m - len, _canvasH - m),
      bracketPaint,
    );
    canvas.drawLine(
      const Offset(_canvasW - m, _canvasH - m),
      const Offset(_canvasW - m, _canvasH - m - len),
      bracketPaint,
    );
  }

  void _paintCarShadow(Canvas canvas) {
    canvas.drawOval(
      const Rect.fromLTWH(48, 28, 204, 78),
      Paint()
        ..color = DrivoCheckoutTokens.deepNavy.withValues(alpha: 0.08)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  void _paintWheelsAndMirrors(Canvas canvas) {
    final Paint wheelPaint = Paint()
      ..color = DrivoCheckoutTokens.deepNavy.withValues(alpha: 0.80)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // 4 bánh xe nhô nhẹ ở hốc bánh (trái/phải phía sau & phía trước).
    const List<RRect> wheels = <RRect>[
      RRect.fromLTRBXY(74, 24.5, 102, 32.5, 3, 3),
      RRect.fromLTRBXY(194, 24.5, 222, 32.5, 3, 3),
      RRect.fromLTRBXY(74, 99.5, 102, 107.5, 3, 3),
      RRect.fromLTRBXY(194, 99.5, 222, 107.5, 3, 3),
    ];
    for (final RRect wheel in wheels) {
      canvas.drawRRect(wheel, wheelPaint);
    }

    final bool leftActive = _isHighlighted('left');
    final bool rightActive = _isHighlighted('right');

    // Gương chiếu hậu bên trái (phía trên sơ đồ vì đầu xe hướng sang phải).
    final Path topMirror = Path()
      ..moveTo(182, 31)
      ..lineTo(189, 21)
      ..quadraticBezierTo(195, 20.5, 196, 25)
      ..lineTo(192, 31.5)
      ..close();
    canvas.drawPath(
      topMirror,
      Paint()
        ..color = leftActive
            ? DrivoCheckoutTokens.electricTeal
            : DrivoCheckoutTokens.surfaceWhite
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawPath(
      topMirror,
      Paint()
        ..color = leftActive
            ? DrivoCheckoutTokens.electricTealDark
            : DrivoCheckoutTokens.outlineBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..isAntiAlias = true,
    );

    // Gương chiếu hậu bên phải (phía dưới sơ đồ).
    final Path bottomMirror = Path()
      ..moveTo(182, 101)
      ..lineTo(189, 111)
      ..quadraticBezierTo(195, 111.5, 196, 107)
      ..lineTo(192, 100.5)
      ..close();
    canvas.drawPath(
      bottomMirror,
      Paint()
        ..color = rightActive
            ? DrivoCheckoutTokens.electricTeal
            : DrivoCheckoutTokens.surfaceWhite
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawPath(
      bottomMirror,
      Paint()
        ..color = rightActive
            ? DrivoCheckoutTokens.electricTealDark
            : DrivoCheckoutTokens.outlineBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..isAntiAlias = true,
    );
  }

  Path _buildBodyPath() {
    return Path()
      ..moveTo(64, 30)
      ..lineTo(224, 30)
      ..cubicTo(240, 30, 249, 41, 249, 66)
      ..cubicTo(249, 91, 240, 102, 224, 102)
      ..lineTo(64, 102)
      ..cubicTo(53, 102, 50, 91, 50, 66)
      ..cubicTo(50, 41, 53, 30, 64, 30)
      ..close();
  }

  void _paintBaseChassis(Canvas canvas) {
    final Path body = _buildBodyPath();
    canvas.drawPath(
      body,
      Paint()
        ..color = DrivoCheckoutTokens.surfaceWhite
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawPath(
      body,
      Paint()
        ..color = DrivoCheckoutTokens.deepNavy.withValues(alpha: 0.34)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..isAntiAlias = true,
    );
  }

  void _paintInspectionZones(Canvas canvas) {
    final Path body = _buildBodyPath();

    // Cắt bên trong khung xe để các vùng tô màu ôm khít đường cong thân xe.
    canvas.save();
    canvas.clipPath(body);

    // 1. Vùng đầu xe (`front`, phía phải `x: 204..250`).
    if (_isHighlighted('front')) {
      const Rect frontRect = Rect.fromLTWH(204, 28, 48, 76);
      canvas.drawRect(
        frontRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[
              DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.24),
              DrivoCheckoutTokens.emeraldGreen.withValues(alpha: 0.36),
            ],
          ).createShader(frontRect)
          ..style = PaintingStyle.fill,
      );
      canvas.drawLine(
        const Offset(204, 30),
        const Offset(204, 102),
        Paint()
          ..color = DrivoCheckoutTokens.electricTeal
          ..strokeWidth = 1.6,
      );
    }

    // 2. Vùng đuôi xe (`rear`, phía trái `x: 48..92`).
    if (_isHighlighted('rear')) {
      const Rect rearRect = Rect.fromLTWH(48, 28, 44, 76);
      canvas.drawRect(
        rearRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[
              DrivoCheckoutTokens.emeraldGreen.withValues(alpha: 0.36),
              DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.24),
            ],
          ).createShader(rearRect)
          ..style = PaintingStyle.fill,
      );
      canvas.drawLine(
        const Offset(92, 30),
        const Offset(92, 102),
        Paint()
          ..color = DrivoCheckoutTokens.electricTeal
          ..strokeWidth = 1.6,
      );
    }

    // 3. Vùng thân trái (`left`, cạnh trên `y: 28..45`).
    if (_isHighlighted('left')) {
      const Rect leftRect = Rect.fromLTWH(92, 28, 112, 17);
      canvas.drawRect(
        leftRect,
        Paint()
          ..color = DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.30)
          ..style = PaintingStyle.fill,
      );
      canvas.drawLine(
        const Offset(92, 45),
        const Offset(204, 45),
        Paint()
          ..color = DrivoCheckoutTokens.electricTeal
          ..strokeWidth = 1.3,
      );
    }

    // 4. Vùng thân phải (`right`, cạnh dưới `y: 87..104`).
    if (_isHighlighted('right')) {
      const Rect rightRect = Rect.fromLTWH(92, 87, 112, 17);
      canvas.drawRect(
        rightRect,
        Paint()
          ..color = DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.30)
          ..style = PaintingStyle.fill,
      );
      canvas.drawLine(
        const Offset(92, 87),
        const Offset(204, 87),
        Paint()
          ..color = DrivoCheckoutTokens.electricTeal
          ..strokeWidth = 1.3,
      );
    }

    canvas.restore();

    // 5. Kính lái, kính hậu & vùng nóc xe (`roof`).
    const RRect cabinOuter = RRect.fromLTRBXY(96, 40, 200, 92, 14, 14);
    canvas.drawRRect(
      cabinOuter,
      Paint()
        ..color = DrivoCheckoutTokens.iceTintBg.withValues(alpha: 0.55)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawRRect(
      cabinOuter,
      Paint()
        ..color = DrivoCheckoutTokens.deepNavy.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..isAntiAlias = true,
    );

    final bool roofActive = _isHighlighted('roof');
    const RRect roofPanel = RRect.fromLTRBXY(112, 46, 176, 86, 9, 9);
    canvas.drawRRect(
      roofPanel,
      Paint()
        ..color = roofActive
            ? DrivoCheckoutTokens.emeraldGreen.withValues(alpha: 0.28)
            : DrivoCheckoutTokens.surfaceWhite
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawRRect(
      roofPanel,
      Paint()
        ..color = roofActive
            ? DrivoCheckoutTokens.emeraldGreen
            : DrivoCheckoutTokens.outlineBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = roofActive ? 1.8 : 1.1
        ..isAntiAlias = true,
    );

    // 6. Vùng nội thất khoang lái (`interior`): 2 ghế trước, băng ghế sau, vô-lăng.
    final bool interiorActive = _isHighlighted('interior');
    final Color seatFill = interiorActive
        ? DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.34)
        : DrivoCheckoutTokens.segmentedTrackBg;
    final Color seatStroke = interiorActive
        ? DrivoCheckoutTokens.emeraldDark
        : DrivoCheckoutTokens.outlineBorder;

    final Paint seatFillPaint = Paint()
      ..color = seatFill
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final Paint seatStrokePaint = Paint()
      ..color = seatStroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = interiorActive ? 1.4 : 1.0
      ..isAntiAlias = true;

    // 2 ghế trước
    const RRect frontLeftSeat = RRect.fromLTRBXY(146, 50, 165, 62, 3.5, 3.5);
    const RRect frontRightSeat = RRect.fromLTRBXY(146, 70, 165, 82, 3.5, 3.5);
    // Băng ghế sau
    const RRect rearBench = RRect.fromLTRBXY(118, 51, 134, 81, 4, 4);

    for (final RRect seat in const <RRect>[
      frontLeftSeat,
      frontRightSeat,
      rearBench,
    ]) {
      canvas.drawRRect(seat, seatFillPaint);
      canvas.drawRRect(seat, seatStrokePaint);
    }

    // Vô-lăng phía trước bên trái khoang lái (lái thuận Việt Nam).
    canvas.drawCircle(
      const Offset(171, 56),
      4.0,
      Paint()
        ..color = interiorActive
            ? DrivoCheckoutTokens.emeraldDark
            : DrivoCheckoutTokens.mutedGray.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = interiorActive ? 1.7 : 1.2
        ..isAntiAlias = true,
    );
  }

  void _paintCarDetails(Canvas canvas) {
    final bool frontActive = _isHighlighted('front');
    final bool rearActive = _isHighlighted('rear');

    // Cụm đèn pha LED phía đầu xe (phải).
    final Paint headlightPaint = Paint()
      ..color = frontActive
          ? DrivoCheckoutTokens.electricTeal
          : DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.55)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;

    canvas.drawLine(
      const Offset(236, 35),
      const Offset(244, 42),
      headlightPaint,
    );
    canvas.drawLine(
      const Offset(236, 97),
      const Offset(244, 90),
      headlightPaint,
    );

    // Cụm đèn hậu phía đuôi xe (trái).
    final Paint taillightPaint = Paint()
      ..color = rearActive
          ? DrivoCheckoutTokens.emeraldGreen
          : DrivoCheckoutTokens.dangerRed.withValues(alpha: 0.52)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;

    canvas.drawLine(const Offset(54, 37), const Offset(54, 48), taillightPaint);
    canvas.drawLine(const Offset(54, 84), const Offset(54, 95), taillightPaint);

    // Đường gân nắp capo và khe cửa tinh tế.
    final Paint seamPaint = Paint()
      ..color = DrivoCheckoutTokens.deepNavy.withValues(alpha: 0.16)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    canvas.drawLine(const Offset(202, 44), const Offset(234, 48), seamPaint);
    canvas.drawLine(const Offset(202, 88), const Offset(234, 84), seamPaint);
    canvas.drawLine(const Offset(144, 31), const Offset(144, 40), seamPaint);
    canvas.drawLine(const Offset(144, 92), const Offset(144, 101), seamPaint);

    // Viền sáng bao quanh khi vùng đầu/đuôi/trái/phải đang được kiểm tra.
    if (frontActive) {
      canvas.drawArc(
        const Rect.fromLTWH(218, 28, 34, 76),
        -math.pi / 2.2,
        math.pi / 1.1,
        false,
        Paint()
          ..color = DrivoCheckoutTokens.electricTeal
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke
          ..isAntiAlias = true,
      );
    }
    if (rearActive) {
      canvas.drawArc(
        const Rect.fromLTWH(47, 28, 28, 76),
        math.pi / 2 + 0.16,
        math.pi - 0.32,
        false,
        Paint()
          ..color = DrivoCheckoutTokens.electricTeal
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke
          ..isAntiAlias = true,
      );
    }
  }

  void _paintZoneMarkers(Canvas canvas) {
    const Map<String, Offset> markers = <String, Offset>{
      'rear': Offset(30, 66),
      'front': Offset(270, 66),
      'left': Offset(150, 14),
      'right': Offset(150, 118),
      'roof': Offset(144, 66),
      'interior': Offset(171, 66),
    };

    for (final MapEntry<String, Offset> entry in markers.entries) {
      final bool active = _isHighlighted(entry.key);
      final Offset pos = entry.value;

      if (active) {
        canvas.drawCircle(
          pos,
          7.2,
          Paint()
            ..color = DrivoCheckoutTokens.emeraldGreen.withValues(alpha: 0.22)
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );
        canvas.drawCircle(
          pos,
          4.2,
          Paint()
            ..color = entry.key == 'roof' || entry.key == 'interior'
                ? DrivoCheckoutTokens.emeraldGreen
                : DrivoCheckoutTokens.electricTeal
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );
        canvas.drawCircle(
          pos,
          1.7,
          Paint()
            ..color = DrivoCheckoutTokens.surfaceWhite
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );
      } else {
        canvas.drawCircle(
          pos,
          3.2,
          Paint()
            ..color = DrivoCheckoutTokens.surfaceWhite
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );
        canvas.drawCircle(
          pos,
          3.2,
          Paint()
            ..color = DrivoCheckoutTokens.outlineBorder
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..isAntiAlias = true,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DrivoVehicleDamageMapPainter oldDelegate) {
    if (oldDelegate.highlightedZones.length != highlightedZones.length) {
      return true;
    }
    return !oldDelegate.highlightedZones.containsAll(highlightedZones);
  }
}

/// Huy hiệu Chìa khóa số BLE/4G đồng tâm vẽ hoàn toàn bằng [CustomPainter]
/// (navy/teal sâu khi khóa xe, hào quang xanh ngọc khi mở khóa, kèm chấm trạng
/// thái kết nối BLE/4G trực quan).
class DrivoDigitalKeyRingArtwork extends StatelessWidget {
  const DrivoDigitalKeyRingArtwork({
    super.key,
    required this.isLocked,
    required this.isConnected,
    this.size = 104,
  });

  /// `true` khi xe đang khóa cửa; `false` khi đã mở khóa.
  final bool isLocked;

  /// `true` khi kết nối BLE/4G khả dụng; `false` khi đang ngoại tuyến / tìm tín hiệu.
  final bool isConnected;

  /// Kích thước vuông của huy hiệu (mặc định `104dp`).
  final double size;

  @override
  Widget build(BuildContext context) {
    final double safeSize = math.max(0.0, size);
    return RepaintBoundary(
      child: SizedBox(
        width: safeSize,
        height: safeSize,
        child: CustomPaint(
          painter: _DrivoDigitalKeyRingPainter(
            isLocked: isLocked,
            isConnected: isConnected,
          ),
        ),
      ),
    );
  }
}

class _DrivoDigitalKeyRingPainter extends CustomPainter {
  const _DrivoDigitalKeyRingPainter({
    required this.isLocked,
    required this.isConnected,
  });

  final bool isLocked;
  final bool isConnected;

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
    final Color ringAccent = isLocked
        ? DrivoCheckoutTokens.electricTeal
        : DrivoCheckoutTokens.emeraldGreen;

    // 1. Hào quang đồng tâm nền (xanh ngọc rực rỡ khi mở khóa, teal/navy khi khóa).
    final Paint glowPaint = Paint()
      ..shader = RadialGradient(
        colors: isLocked
            ? <Color>[
                DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.22),
                DrivoCheckoutTokens.deepNavy.withValues(alpha: 0.08),
                DrivoCheckoutTokens.deepNavy.withValues(alpha: 0.0),
              ]
            : <Color>[
                DrivoCheckoutTokens.emeraldGreen.withValues(alpha: 0.34),
                DrivoCheckoutTokens.emeraldGreen.withValues(alpha: 0.14),
                DrivoCheckoutTokens.emeraldGreen.withValues(alpha: 0.0),
              ],
        stops: const <double>[0.45, 0.78, 1.0],
      ).createShader(const Rect.fromLTWH(0, 0, 100, 100))
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawCircle(center, 49.0, glowPaint);

    // 2. Các vòng sóng BLE/4G đồng tâm (nhạt hơn khi mất kết nối).
    final Color outerWaveColor = isConnected
        ? ringAccent.withValues(alpha: 0.42)
        : DrivoCheckoutTokens.mutedGray.withValues(alpha: 0.28);
    final Color innerWaveColor = isConnected
        ? ringAccent.withValues(alpha: 0.72)
        : DrivoCheckoutTokens.mutedGray.withValues(alpha: 0.42);

    final Paint outerArcPaint = Paint()
      ..color = outerWaveColor
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;
    final Paint innerArcPaint = Paint()
      ..color = innerWaveColor
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;

    const Rect outerRect = Rect.fromLTWH(5.5, 5.5, 89.0, 89.0);
    const Rect innerRect = Rect.fromLTWH(11.5, 11.5, 77.0, 77.0);

    // Cung sóng đối xứng 2 phía đặc trưng cho tín hiệu không dây BLE/4G.
    canvas.drawArc(
      outerRect,
      -math.pi * 0.78,
      math.pi * 0.56,
      false,
      outerArcPaint,
    );
    canvas.drawArc(
      outerRect,
      math.pi * 0.22,
      math.pi * 0.56,
      false,
      outerArcPaint,
    );
    canvas.drawArc(
      innerRect,
      -math.pi * 0.72,
      math.pi * 0.44,
      false,
      innerArcPaint,
    );
    canvas.drawArc(
      innerRect,
      math.pi * 0.28,
      math.pi * 0.44,
      false,
      innerArcPaint,
    );

    // Vòng chia vạch tinh xảo quanh lõi huy hiệu.
    final Paint bezelTickPaint = Paint()
      ..color = (isConnected ? ringAccent : DrivoCheckoutTokens.mutedGray)
          .withValues(alpha: 0.36)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;
    const int tickCount = 24;
    for (int i = 0; i < tickCount; i++) {
      final double angle = (i * 2 * math.pi) / tickCount;
      canvas.drawLine(
        Offset(
          center.dx + 33.4 * math.cos(angle),
          center.dy + 33.4 * math.sin(angle),
        ),
        Offset(
          center.dx + 35.6 * math.cos(angle),
          center.dy + 35.6 * math.sin(angle),
        ),
        bezelTickPaint,
      );
    }

    // 3. Đĩa trung tâm (deep navy -> teal khi khóa; emerald -> teal khi mở khóa).
    final Paint coreFill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isLocked
            ? const <Color>[
                DrivoCheckoutTokens.deepNavy,
                Color(0xFF133A52),
                DrivoCheckoutTokens.electricTealDark,
              ]
            : const <Color>[
                DrivoCheckoutTokens.emeraldDark,
                DrivoCheckoutTokens.emeraldGreen,
                DrivoCheckoutTokens.electricTeal,
              ],
      ).createShader(const Rect.fromLTWH(20, 20, 60, 60))
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawCircle(center, 30.0, coreFill);

    // Ánh phản xạ nhẹ góc trên trái tạo độ nổi hiện đại.
    canvas.drawArc(
      const Rect.fromLTWH(22.5, 22.5, 55.0, 55.0),
      -math.pi * 0.85,
      math.pi * 0.60,
      false,
      Paint()
        ..color = DrivoCheckoutTokens.surfaceWhite.withValues(alpha: 0.28)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true,
    );

    canvas.drawCircle(
      center,
      30.0,
      Paint()
        ..color = ringAccent.withValues(alpha: 0.88)
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true,
    );

    // 4. Biểu tượng ổ khóa vector (đóng kín khi khóa, mở nâng khi đã mở khóa).
    final Paint shacklePaint = Paint()
      ..color = DrivoCheckoutTokens.surfaceWhite
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;

    final Path shacklePath = Path();
    if (isLocked) {
      shacklePath
        ..moveTo(42.5, 48.5)
        ..lineTo(42.5, 41.5)
        ..arcToPoint(
          const Offset(57.5, 41.5),
          radius: const Radius.circular(7.5),
        )
        ..lineTo(57.5, 48.5);
    } else {
      shacklePath
        ..moveTo(42.5, 48.5)
        ..lineTo(42.5, 39.0)
        ..arcToPoint(
          const Offset(57.5, 39.0),
          radius: const Radius.circular(7.5),
        )
        ..lineTo(57.5, 42.2);
    }
    canvas.drawPath(shacklePath, shacklePaint);

    const RRect lockBody = RRect.fromLTRBXY(38.0, 48.0, 62.0, 65.5, 4.5, 4.5);
    canvas.drawRRect(
      lockBody,
      Paint()
        ..color = DrivoCheckoutTokens.surfaceWhite
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Lỗ khóa trung tâm đồng bộ màu nền lõi.
    final Color keyholeColor = isLocked
        ? DrivoCheckoutTokens.deepNavy
        : DrivoCheckoutTokens.emeraldDark;
    canvas.drawCircle(
      const Offset(50.0, 55.2),
      2.4,
      Paint()
        ..color = keyholeColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawLine(
      const Offset(50.0, 56.5),
      const Offset(50.0, 60.8),
      Paint()
        ..color = keyholeColor
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );

    // 5. Chấm chỉ báo trạng thái kết nối BLE/4G tinh tế góc dưới phải.
    const Offset statusDotCenter = Offset(75.5, 75.5);
    canvas.drawCircle(
      statusDotCenter,
      7.6,
      Paint()
        ..color = DrivoCheckoutTokens.surfaceWhite
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawCircle(
      statusDotCenter,
      7.6,
      Paint()
        ..color = DrivoCheckoutTokens.cardBorder
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true,
    );

    final Color statusColor = isConnected
        ? (isLocked
              ? DrivoCheckoutTokens.electricTeal
              : DrivoCheckoutTokens.emeraldGreen)
        : DrivoCheckoutTokens.mutedGray;

    canvas.drawCircle(
      statusDotCenter,
      4.6,
      Paint()
        ..color = statusColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DrivoDigitalKeyRingPainter oldDelegate) =>
      oldDelegate.isLocked != isLocked ||
      oldDelegate.isConnected != isConnected;
}

/// Thước đo pin xe điện (%SoC) vẽ bằng [CustomPainter] so sánh trực quan mức
/// pin Nhận xe (Check-in) và Trả xe (Check-out) cùng vùng dung sai mặc định `±3%`.
///
/// Thiết kế tối ưu nhãn sắc nét, không tràn viền ở màn hình hẹp `320dp`.
class DrivoEvBatteryGauge extends StatelessWidget {
  const DrivoEvBatteryGauge({
    super.key,
    required this.startSocPercent,
    required this.endSocPercent,
    this.tolerancePercent = 3.0,
  });

  /// Mức pin %SoC khi Nhận xe (Check-in, `0..100`).
  final double startSocPercent;

  /// Mức pin %SoC khi Trả xe (Check-out, `0..100`).
  final double endSocPercent;

  /// Biên độ dung sai cho phép theo cấu hình (mặc định `3.0%`).
  final double tolerancePercent;

  static String _formatSoc(double value) {
    final double rounded = value.roundToDouble();
    if ((value - rounded).abs() < 0.05) {
      return '${rounded.round()}';
    }
    return value.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final double safeStart = startSocPercent.clamp(0.0, 100.0);
    final double safeEnd = endSocPercent.clamp(0.0, 100.0);
    final double safeTolerance = tolerancePercent.clamp(0.0, 100.0);
    final double delta = safeEnd - safeStart;
    final bool isDeficitOutsideTolerance = delta < -safeTolerance - 0.0001;
    final bool isSurplusOutsideTolerance = delta > safeTolerance + 0.0001;

    final String tolLabel = _formatSoc(safeTolerance);
    final String deltaSign = delta > 0.05
        ? '+'
        : delta < -0.05
        ? '-'
        : '';
    final String deltaLabel = '$deltaSign${_formatSoc(delta.abs())}%';

    final String pillLabel = isDeficitOutsideTolerance
        ? 'Thiếu ngoài ±$tolLabel%'
        : isSurplusOutsideTolerance
        ? 'Dư pin $deltaLabel'
        : 'Trong ngưỡng ±$tolLabel%';
    final DrivoNoticeTone pillTone = isDeficitOutsideTolerance
        ? DrivoNoticeTone.warning
        : isSurplusOutsideTolerance
        ? DrivoNoticeTone.info
        : DrivoNoticeTone.emerald;
    final IconData pillIcon = isDeficitOutsideTolerance
        ? Icons.bolt_rounded
        : Icons.verified_outlined;

    final Color endColor = isDeficitOutsideTolerance
        ? DrivoCheckoutTokens.warningAmberText
        : DrivoCheckoutTokens.emeraldDark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.battery_charging_full_rounded,
                    size: 16,
                    color: DrivoCheckoutTokens.electricTealDark,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'Đối chiếu pin EV',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: DrivoCheckoutTokens.deepNavy,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
              DrivoTripStatusPill(
                label: pillLabel,
                tone: pillTone,
                icon: pillIcon,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        RepaintBoundary(
          child: SizedBox(
            width: double.infinity,
            height: 62,
            child: CustomPaint(
              painter: _DrivoEvBatteryGaugePainter(
                startSocPercent: safeStart,
                endSocPercent: safeEnd,
                tolerancePercent: safeTolerance,
                isDeficitOutsideTolerance: isDeficitOutsideTolerance,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(
              child: _EvSocMetricTile(
                dotColor: DrivoCheckoutTokens.electricTeal,
                label: 'Check-in',
                value: '${_formatSoc(safeStart)}%',
                valueColor: DrivoCheckoutTokens.deepNavy,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _EvSocMetricTile(
                dotColor: isDeficitOutsideTolerance
                    ? const Color(0xFFD97706)
                    : DrivoCheckoutTokens.emeraldGreen,
                label: 'Check-out',
                value: '${_formatSoc(safeEnd)}%',
                valueColor: endColor,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _EvSocMetricTile(
                dotColor: isDeficitOutsideTolerance
                    ? const Color(0xFFD97706)
                    : DrivoCheckoutTokens.emeraldDark,
                label: 'ΔSoC',
                value: deltaLabel,
                valueColor: endColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Vùng dung sai ±$tolLabel% được đánh dấu quanh mức Check-in.',
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: DrivoCheckoutTokens.mutedGray,
            height: 1.3,
          ),
        ),
      ],
    );
  }
}

class _EvSocMetricTile extends StatelessWidget {
  const _EvSocMetricTile({
    required this.dotColor,
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final Color dotColor;
  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: DrivoCheckoutTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: DrivoCheckoutTokens.bodySlate,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: valueColor,
                height: 1.15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DrivoEvBatteryGaugePainter extends CustomPainter {
  const _DrivoEvBatteryGaugePainter({
    required this.startSocPercent,
    required this.endSocPercent,
    required this.tolerancePercent,
    required this.isDeficitOutsideTolerance,
  });

  final double startSocPercent;
  final double endSocPercent;
  final double tolerancePercent;
  final bool isDeficitOutsideTolerance;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 12 || size.height <= 12) {
      return;
    }

    const double padLeft = 5.0;
    const double capWidth = 6.0;
    const double capGap = 2.5;
    final double bodyRight = size.width - capWidth - capGap - 2.0;
    final double bodyWidth = math.max(1.0, bodyRight - padLeft);
    final double barTop = size.height * 0.27;
    final double barHeight = size.height * 0.46;
    final double barBottom = barTop + barHeight;

    final Rect outerRect = Rect.fromLTWH(padLeft, barTop, bodyWidth, barHeight);
    final RRect outerRRect = RRect.fromRectAndRadius(
      outerRect,
      const Radius.circular(8),
    );

    // 1. Nền khung pin EV và cực dương bên phải.
    canvas.drawRRect(
      outerRRect,
      Paint()
        ..color = DrivoCheckoutTokens.surfaceMuted
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    final RRect batteryCap = RRect.fromRectAndCorners(
      Rect.fromLTWH(
        bodyRight + capGap,
        barTop + barHeight * 0.24,
        capWidth,
        barHeight * 0.52,
      ),
      topRight: const Radius.circular(3),
      bottomRight: const Radius.circular(3),
    );
    canvas.drawRRect(
      batteryCap,
      Paint()
        ..color = DrivoCheckoutTokens.outlineBorder
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Khu vực thanh bên trong (có lề 2.5dp để sắc nét trong vỏ pin).
    final Rect innerRect = outerRect.deflate(2.5);
    final RRect innerRRect = RRect.fromRectAndRadius(
      innerRect,
      const Radius.circular(5.5),
    );

    double xForPercent(double pct) =>
        innerRect.left + innerRect.width * (pct.clamp(0.0, 100.0) / 100.0);

    final double startX = xForPercent(startSocPercent);
    final double endX = xForPercent(endSocPercent);
    final double tolLowX = xForPercent(startSocPercent - tolerancePercent);
    final double tolHighX = xForPercent(startSocPercent + tolerancePercent);

    canvas.save();
    canvas.clipRRect(innerRRect);

    // 2. Nền tham chiếu Check-in mờ (để người dùng thấy ngay độ chênh khi thiếu pin).
    if (startSocPercent > 0) {
      canvas.drawRect(
        Rect.fromLTRB(innerRect.left, innerRect.top, startX, innerRect.bottom),
        Paint()
          ..color = DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.14)
          ..style = PaintingStyle.fill,
      );
    }

    // 3. Dải pin thực tế khi Check-out.
    if (endSocPercent > 0) {
      final Rect endFillRect = Rect.fromLTRB(
        innerRect.left,
        innerRect.top,
        endX,
        innerRect.bottom,
      );
      canvas.drawRect(
        endFillRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: isDeficitOutsideTolerance
                ? const <Color>[
                    DrivoCheckoutTokens.electricTeal,
                    Color(0xFFF59E0B),
                  ]
                : const <Color>[
                    DrivoCheckoutTokens.electricTeal,
                    DrivoCheckoutTokens.emeraldGreen,
                  ],
          ).createShader(innerRect)
          ..style = PaintingStyle.fill,
      );
    }

    // 4. Khi thiếu pin ngoài ngưỡng dung sai, tô nổi vùng thiếu giữa Check-out và Check-in.
    if (isDeficitOutsideTolerance && endX < startX) {
      canvas.drawRect(
        Rect.fromLTRB(endX, innerRect.top, startX, innerRect.bottom),
        Paint()
          ..color = const Color(0xFFF59E0B).withValues(alpha: 0.28)
          ..style = PaintingStyle.fill,
      );
    }

    // 5. Vùng dung sai ±tolerancePercent quanh mốc Check-in.
    if (tolHighX > tolLowX) {
      final Rect tolRect = Rect.fromLTRB(
        tolLowX,
        innerRect.top,
        tolHighX,
        innerRect.bottom,
      );
      canvas.drawRect(
        tolRect,
        Paint()
          ..color = DrivoCheckoutTokens.emeraldGreen.withValues(alpha: 0.24)
          ..style = PaintingStyle.fill,
      );
      final Paint tolEdgePaint = Paint()
        ..color = DrivoCheckoutTokens.emeraldDark.withValues(alpha: 0.72)
        ..strokeWidth = 1.1;
      canvas.drawLine(
        Offset(tolLowX, innerRect.top),
        Offset(tolLowX, innerRect.bottom),
        tolEdgePaint,
      );
      canvas.drawLine(
        Offset(tolHighX, innerRect.top),
        Offset(tolHighX, innerRect.bottom),
        tolEdgePaint,
      );
    }

    // 6. Vạch chia 10 ô tế bào pin tinh tế.
    final Paint cellDivider = Paint()
      ..color = DrivoCheckoutTokens.surfaceWhite.withValues(alpha: 0.42)
      ..strokeWidth = 1.0;
    for (int i = 1; i < 10; i++) {
      final double gx = innerRect.left + innerRect.width * (i / 10.0);
      canvas.drawLine(
        Offset(gx, innerRect.top),
        Offset(gx, innerRect.bottom),
        cellDivider,
      );
    }

    canvas.restore();

    // 7. Viền vỏ pin sắc nét.
    canvas.drawRRect(
      outerRRect,
      Paint()
        ..color = DrivoCheckoutTokens.outlineBorder
        ..strokeWidth = 1.3
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true,
    );

    // 8. Mốc định vị Check-in (tam giác trên thanh pin + đường trục dọc navy).
    canvas.drawLine(
      Offset(startX, barTop - 4),
      Offset(startX, barBottom + 1),
      Paint()
        ..color = DrivoCheckoutTokens.deepNavy
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
    final Path startPointer = Path()
      ..moveTo(startX, barTop - 2)
      ..lineTo(startX - 4.5, barTop - 9.5)
      ..lineTo(startX + 4.5, barTop - 9.5)
      ..close();
    canvas.drawPath(
      startPointer,
      Paint()
        ..color = DrivoCheckoutTokens.deepNavy
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // 9. Mốc định vị Check-out (tam giác dưới thanh pin).
    final Color checkoutMarkerColor = isDeficitOutsideTolerance
        ? const Color(0xFFD97706)
        : DrivoCheckoutTokens.emeraldDark;
    final Path endPointer = Path()
      ..moveTo(endX, barBottom + 2)
      ..lineTo(endX - 4.5, barBottom + 9.5)
      ..lineTo(endX + 4.5, barBottom + 9.5)
      ..close();
    canvas.drawPath(
      endPointer,
      Paint()
        ..color = checkoutMarkerColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _DrivoEvBatteryGaugePainter oldDelegate) =>
      oldDelegate.startSocPercent != startSocPercent ||
      oldDelegate.endSocPercent != endSocPercent ||
      oldDelegate.tolerancePercent != tolerancePercent ||
      oldDelegate.isDeficitOutsideTolerance != isDeficitOutsideTolerance;
}
