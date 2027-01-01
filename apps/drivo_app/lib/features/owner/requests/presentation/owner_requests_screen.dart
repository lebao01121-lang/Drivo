import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../application/requests_controller.dart';
import '../domain/request_entities.dart';

/// Màn hình Yêu cầu đặt xe (`/o/requests`) với bộ đếm ngược SLA 15 phút & khung giờ đêm.
class OwnerRequestsScreen extends ConsumerStatefulWidget {
  const OwnerRequestsScreen({super.key});

  @override
  ConsumerState<OwnerRequestsScreen> createState() =>
      _OwnerRequestsScreenState();
}

class _OwnerRequestsScreenState extends ConsumerState<OwnerRequestsScreen> {
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        ref
            .read(ownerRequestsControllerProvider.notifier)
            .refreshSlaCountdowns();
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ownerRequestsControllerProvider);
    final controller = ref.read(ownerRequestsControllerProvider.notifier);

    return ColoredBox(
      color: DrivoOwnerTokens.surfaceMuted,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Text(
                  'Yêu cầu đặt xe (SLA ${state.policy.approvalSlaMinutes} phút)',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: DrivoOwnerTokens.deepNavy,
                    letterSpacing: -0.25,
                    height: 1.25,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                key: const Key('owner_requests_refresh_btn'),
                tooltip: 'Làm mới đơn đặt xe',
                visualDensity: VisualDensity.compact,
                onPressed: () => controller.loadRequests(),
                icon: const Icon(
                  Icons.refresh_rounded,
                  size: 20,
                  color: DrivoOwnerTokens.electricTealDark,
                ),
              ),
              DecoratedBox(
                decoration: const ShapeDecoration(
                  color: DrivoOwnerTokens.iceTintBg,
                  shape: StadiumBorder(
                    side: BorderSide(color: Color(0xFF99E2EE)),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: Text(
                    '${state.pendingCount} chờ duyệt',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: DrivoOwnerTokens.electricTealDark,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DrivoTrustNoticeBanner(
            tone: DrivoNoticeTone.info,
            icon: Icons.nightlight_round,
            title: 'Quy tắc Request-to-Book & Khung giờ đêm',
            message:
                'Request-to-Book 1 xe/lần (đã thu tiền giữ chỗ 30% qua TGTT). '
                'Khung giờ đêm (${state.policy.nightWindowStartHourVn}:00 – '
                '${state.policy.nightWindowEndHourVn}:00 giờ VN) tạm dừng đếm hạn SLA.',
          ),
          const SizedBox(height: 12),
          if (!state.canDecideRequests) ...<Widget>[
            const DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.warning,
              icon: Icons.visibility_outlined,
              title: 'Chế độ chỉ xem (FLEET_STAFF)',
              message:
                  'Tài khoản Nhân viên giao nhận (FLEET_STAFF) chỉ có quyền xem — '
                  'việc duyệt hoặc từ chối đơn chỉ dành cho Chủ bãi xe (FLEET_OWNER).',
            ),
            const SizedBox(height: 12),
          ],
          OwnerStatusMessageBanner(
            errorMessage: state.errorMessage,
            feedbackMessage: state.feedbackMessage,
          ),
          if (state.isLoading && state.requests.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(
                  color: DrivoOwnerTokens.electricTeal,
                ),
              ),
            )
          else
            ...state.requests.map(
              (request) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _BookingRequestCard(
                  request: request,
                  sla: state.slaByBookingId[request.bookingId],
                  urgentThresholdMinutes: state.policy.urgentThresholdMinutes,
                  canDecide: state.canDecideRequests,
                  isProcessing: state.processingBookingId == request.bookingId,
                  onApprove: () => controller.approveRequest(request.bookingId),
                  onReject: () => _showRejectDialog(
                    context,
                    bookingId: request.bookingId,
                    controller: controller,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showRejectDialog(
    BuildContext context, {
    required String bookingId,
    required OwnerRequestsController controller,
  }) async {
    final reasonCtrl = TextEditingController(
      text: 'Xe bảo dưỡng đột xuất trong khung giờ này',
    );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DrivoOwnerTokens.surfaceWhite,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Từ chối yêu cầu đặt xe',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: DrivoOwnerTokens.deepNavy,
          ),
        ),
        content: TextField(
          key: const Key('reject_reason_field'),
          controller: reasonCtrl,
          maxLines: 3,
          decoration: DrivoCheckoutTokens.floatingInputDecoration(
            labelText: 'Lý do từ chối (khách được hoàn tiền giữ chỗ)',
            hintText: 'Nhập lý do từ chối ngắn gọn...',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: TextButton.styleFrom(
              foregroundColor: DrivoOwnerTokens.bodySlate,
            ),
            child: const Text('Đóng'),
          ),
          FilledButton(
            key: const Key('confirm_reject_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: DrivoOwnerTokens.dangerRed,
              foregroundColor: DrivoOwnerTokens.surfaceWhite,
              shape: const StadiumBorder(),
            ),
            onPressed: () async {
              await controller.rejectRequest(
                bookingId: bookingId,
                reason: reasonCtrl.text,
              );
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
              }
            },
            child: const Text('Xác nhận từ chối'),
          ),
        ],
      ),
    );
    reasonCtrl.dispose();
  }
}

class _BookingRequestCard extends StatelessWidget {
  const _BookingRequestCard({
    required this.request,
    required this.sla,
    required this.urgentThresholdMinutes,
    required this.canDecide,
    required this.isProcessing,
    required this.onApprove,
    required this.onReject,
  });

  final OwnerBookingRequest request;
  final RequestSlaSnapshot? sla;
  final int urgentThresholdMinutes;
  final bool canDecide;
  final bool isProcessing;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  String _formatCountdown(Duration duration) {
    final totalSeconds = duration.inSeconds;
    if (totalSeconds <= 0) {
      return '00:00';
    }
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    if (hours > 0) {
      return '${two(hours)}:${two(minutes)}:${two(seconds)}';
    }
    return '${two(minutes)}:${two(seconds)}';
  }

  ({Color bg, Color border, Color fg}) _statusColors(
    OwnerRequestStatus status,
  ) => switch (status) {
    OwnerRequestStatus.pendingApproval => (
      bg: DrivoOwnerTokens.warningAmberBg,
      border: DrivoOwnerTokens.warningAmberBorder,
      fg: DrivoOwnerTokens.warningAmberText,
    ),
    OwnerRequestStatus.approved => (
      bg: DrivoOwnerTokens.emeraldSoftBg,
      border: DrivoOwnerTokens.emeraldSoftBorder,
      fg: DrivoOwnerTokens.emeraldDark,
    ),
    OwnerRequestStatus.rejected => (
      bg: DrivoOwnerTokens.surfaceMuted,
      border: DrivoOwnerTokens.cardBorder,
      fg: DrivoOwnerTokens.bodySlate,
    ),
    OwnerRequestStatus.expired => (
      bg: DrivoOwnerTokens.dangerSoftBg,
      border: DrivoOwnerTokens.dangerSoftBorder,
      fg: DrivoOwnerTokens.dangerRed,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final isPending = request.status == OwnerRequestStatus.pendingApproval;
    final isUrgent = sla?.status == RequestSlaStatus.urgent;
    final isNightPaused = sla?.status == RequestSlaStatus.nightPaused;
    final statusStyle = _statusColors(request.status);
    final int remainingMinutes = sla == null || sla!.remaining.inSeconds <= 0
        ? 0
        : (sla!.remaining.inSeconds / 60).ceil();

    return DrivoSectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${request.vehicleTitle} (${request.licensePlate})',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: DrivoOwnerTokens.deepNavy,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Mã đơn: ${request.bookingId}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: DrivoOwnerTokens.mutedGray,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: statusStyle.bg,
                  shape: StadiumBorder(
                    side: BorderSide(color: statusStyle.border),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  child: Text(
                    request.status.labelVi,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: statusStyle.fg,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (isPending && sla != null) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                DrivoSlaCountdownBadge(
                  remainingMinutes: remainingMinutes,
                  urgentThresholdMinutes: urgentThresholdMinutes,
                ),
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: isUrgent
                        ? DrivoOwnerTokens.dangerSoftBg
                        : DrivoOwnerTokens.surfaceMuted,
                    shape: StadiumBorder(
                      side: BorderSide(
                        color: isUrgent
                            ? DrivoOwnerTokens.dangerSoftBorder
                            : DrivoOwnerTokens.cardBorder,
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          isNightPaused
                              ? Icons.nightlight_round
                              : Icons.schedule_rounded,
                          size: 13.5,
                          color: isUrgent
                              ? DrivoOwnerTokens.dangerRed
                              : DrivoOwnerTokens.bodySlate,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            '${sla!.status.labelVi}: ${_formatCountdown(sla!.remaining)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isUrgent
                                  ? DrivoOwnerTokens.dangerRed
                                  : DrivoOwnerTokens.bodySlate,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _VerificationPill(
                icon: Icons.person_outline_rounded,
                label: 'Khách thuê: ${request.renterDisplayName}',
                bg: DrivoOwnerTokens.surfaceMuted,
                border: DrivoOwnerTokens.cardBorder,
                fg: DrivoOwnerTokens.deepNavy,
              ),
              _VerificationPill(
                icon: request.renterKycVerified
                    ? Icons.verified_user_rounded
                    : Icons.gpp_maybe_outlined,
                label: request.renterKycVerified ? 'Đã eKYC NFC' : 'Chưa NFC',
                bg: request.renterKycVerified
                    ? DrivoOwnerTokens.emeraldSoftBg
                    : DrivoOwnerTokens.warningAmberBg,
                border: request.renterKycVerified
                    ? DrivoOwnerTokens.emeraldSoftBorder
                    : DrivoOwnerTokens.warningAmberBorder,
                fg: request.renterKycVerified
                    ? DrivoOwnerTokens.emeraldDark
                    : DrivoOwnerTokens.warningAmberText,
              ),
              _VerificationPill(
                icon: Icons.badge_outlined,
                label: 'GPLX ${request.renterLicenseClass}',
                bg: DrivoOwnerTokens.iceTintBg,
                border: const Color(0xFF99E2EE),
                fg: DrivoOwnerTokens.electricTealDark,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.date_range_rounded,
                  size: 16,
                  color: DrivoOwnerTokens.mutedGray,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Thời gian: ${formatVietnamDateTime(request.startAtUtc)} → '
                  '${formatVietnamDateTime(request.endAtUtc)} (${request.rentalDays} ngày)',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: DrivoOwnerTokens.bodyDark,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          if (request.deliveryRequested) ...<Widget>[
            const SizedBox(height: 5),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.local_shipping_outlined,
                    size: 16,
                    color: DrivoOwnerTokens.electricTealDark,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Yêu cầu giao xe tận nơi: ${request.deliveryAreaMasked ?? 'Khu vực TP.HCM'}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: DrivoOwnerTokens.bodyDark,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: DrivoOwnerTokens.surfaceMuted,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: DrivoOwnerTokens.cardBorder),
            ),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Tiền thuê gộp',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: DrivoOwnerTokens.bodySlate,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      request.rentalBase.format(),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: DrivoOwnerTokens.deepNavy,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Ước tính thực nhận',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: DrivoOwnerTokens.deepNavy,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      request.ownerEstimatedNet.format(),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: DrivoOwnerTokens.emeraldDark,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Lưu ý bảo mật (Luật 91/2025): Chủ xe chỉ xem trạng thái định danh, không tải ảnh gốc CCCD/GPLX của khách.',
            style: TextStyle(
              fontSize: 11.5,
              color: DrivoOwnerTokens.mutedGray,
              height: 1.35,
            ),
          ),
          if (isPending && canDecide) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    key: Key('reject_request_${request.bookingId}'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DrivoOwnerTokens.deepNavy,
                      side: const BorderSide(
                        color: DrivoOwnerTokens.outlineBorder,
                      ),
                      shape: const StadiumBorder(),
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      textStyle: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: isProcessing ? null : onReject,
                    child: const Text('Từ chối'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: DrivoGradientPillButton(
                    buttonKey: Key('approve_request_${request.bookingId}'),
                    label: isProcessing ? 'Đang duyệt...' : 'Duyệt đơn',
                    icon: isProcessing ? null : Icons.check_circle_outline,
                    height: 44,
                    onPressed: isProcessing || (sla?.isExpired ?? false)
                        ? null
                        : onApprove,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _VerificationPill extends StatelessWidget {
  const _VerificationPill({
    required this.icon,
    required this.label,
    required this.bg,
    required this.border,
    required this.fg,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color border;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: bg,
        shape: StadiumBorder(side: BorderSide(color: border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 13.5, color: fg),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
