import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app/env/app_env.dart';
import '../../../core/security/security_guard.dart';
import '../../../shared/domain/session_state.dart';
import '../application/payment_controller.dart';
import '../domain/entities/payment_entities.dart';
import 'widgets/payment_shared_widgets.dart';

/// Màn hình Thanh toán trực tuyến 2 nhịp qua đối tác TGTT (`BR-05`, Sprint 5).
///
/// Bất biến bảo mật & tài chính:
/// - Tự động bật `drivo_secure_screen` (`FLAG_SECURE` / che App Switcher) khi hiển thị VietQR.
/// - Deep Link quay về (`app_links`) CHỈ chuyển sang trạng thái chờ IPN/WebSocket máy chủ,
///   không bao giờ tự đổi trạng thái sang `CONFIRMED` hay `READY_FOR_HANDOVER`.
/// - Chỉ mở khóa Check-in khi máy chủ xác nhận `READY_FOR_HANDOVER`.
class PaymentCheckoutScreen extends ConsumerStatefulWidget {
  const PaymentCheckoutScreen({
    required this.bookingId,
    this.secureScreen,
    this.enablePlatformStreams = true,
    this.onOpenCheckIn,
    this.onOpenContract,
    this.onOpenInsurance,
    super.key,
  });

  final String bookingId;
  final DrivoSecureScreen? secureScreen;
  final bool enablePlatformStreams;
  final VoidCallback? onOpenCheckIn;
  final VoidCallback? onOpenContract;
  final VoidCallback? onOpenInsurance;

  @override
  ConsumerState<PaymentCheckoutScreen> createState() =>
      _PaymentCheckoutScreenState();
}

class _PaymentCheckoutScreenState extends ConsumerState<PaymentCheckoutScreen> {
  late final DrivoSecureScreen _secureScreen;
  StreamSubscription<Uri>? _deepLinkSub;
  bool _secureScreenEnabled = false;

  @override
  void initState() {
    super.initState();
    _secureScreen = widget.secureScreen ?? DrivoSecureScreen();
    unawaited(_setSecureMode(true));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final activeRole = ref.read(sessionProvider).activeRole;
      final key = (bookingId: widget.bookingId, activeRole: activeRole);
      unawaited(ref.read(paymentControllerProvider(key).notifier).loadAll());
      if (widget.enablePlatformStreams) {
        _subscribeDeepLinks(key);
      }
    });
  }

  Future<void> _setSecureMode(bool enabled) async {
    try {
      await _secureScreen.setSensitiveProtection(
        enabled,
        watermark: enabled
            ? buildSensitiveScreenWatermark(
                screenCode: 'PAYMENT_QR',
                sessionTag: widget.bookingId,
              )
            : null,
      );
      if (mounted) {
        setState(() => _secureScreenEnabled = enabled);
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() => _secureScreenEnabled = enabled);
      }
    } on PlatformException {
      // Môi trường test không gắn Activity.
    }
  }

  void _subscribeDeepLinks(PaymentSessionKey key) {
    try {
      final appLinks = AppLinks();
      _deepLinkSub = appLinks.uriLinkStream.listen((uri) {
        if (!mounted) {
          return;
        }
        ref
            .read(paymentControllerProvider(key).notifier)
            .handleAppLinksReturn(uri);
      }, onError: (_) {});
    } catch (_) {
      // Bỏ qua trong môi trường widget test.
    }
  }

  @override
  void dispose() {
    unawaited(_deepLinkSub?.cancel());
    unawaited(_setSecureMode(false));
    super.dispose();
  }

  IconData _channelIcon(PaymentChannelType channel) => switch (channel) {
    PaymentChannelType.vietQr => Icons.qr_code_2_rounded,
    PaymentChannelType.pspApp => Icons.smartphone_rounded,
    PaymentChannelType.domesticCard => Icons.credit_card_outlined,
  };

  String _channelSubtitle(PaymentChannelType channel) => switch (channel) {
    PaymentChannelType.vietQr => 'Chuyển khoản nhanh 24/7 · Chuẩn VietQR Napas',
    PaymentChannelType.pspApp =>
      'Chuyển sang ứng dụng thanh toán đối tác đã liên kết',
    PaymentChannelType.domesticCard =>
      'Thanh toán trực tuyến qua cổng thẻ nội địa Napas',
  };

  @override
  Widget build(BuildContext context) {
    final env = ref.watch(appEnvProvider);
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: widget.bookingId, activeRole: activeRole);
    final state = ref.watch(paymentControllerProvider(key));
    final controller = ref.read(paymentControllerProvider(key).notifier);
    final schedule = state.schedule;
    final intent = state.activeIntent;

    final holdTtl = state.policy?.bookingHoldTtlMinutes ?? 15;
    final remindHours =
        state.policy?.finalPaymentReminderHoursBeforePickup ?? 26;
    final dueHours = state.policy?.finalPaymentDueHoursBeforePickup ?? 24;
    final autoCancelHours =
        state.policy?.finalPaymentAutoCancelHoursBeforePickup ?? 12;
    final shortNoticeHours =
        state.policy?.shortNoticeFullPaymentThresholdHours ?? 24;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        appBar: buildDrivoPaymentAppBar(
          title: 'Thanh toán TGTT · ${widget.bookingId}',
          trailingBadge: DrivoSecureScreenBadge(
            key: const Key('payment_secure_screen_badge'),
            isActive: _secureScreenEnabled,
            label: _secureScreenEnabled ? 'Chống chụp MH' : 'Đang bảo vệ',
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const DrivoCheckoutStepper(currentStep: 1),
              const SizedBox(height: 12),
              DrivoTrustNoticeBanner(
                tone: DrivoNoticeTone.emerald,
                title: 'Dòng tiền bảo đảm qua đối tác TGTT được NHNN cấp phép (BR-05)',
                message:
                    'Nhịp 1: Tiền giữ chỗ (đặt cọc Điều 328 BLDS) trong $holdTtl phút. '
                    'Nhịp 2: Phần còn lại & Cọc bảo đảm nhắc lúc T-${remindHours}h, '
                    'hạn thanh toán T-${dueHours}h '
                    '(tự động hủy lúc T-${autoCancelHours}h; đặt sát giờ < ${shortNoticeHours}h thanh toán đủ ngay).',
              ),
              if (state.statusBanner != null) ...<Widget>[
                const SizedBox(height: 10),
                DrivoTrustNoticeBanner(
                  key: const Key('payment_status_banner'),
                  tone: state.ipnStage == PaymentIpnStage.verifiedByServerIpn
                      ? DrivoNoticeTone.emerald
                      : DrivoNoticeTone.info,
                  title: 'Trạng thái đối soát máy chủ TGTT',
                  message: state.statusBanner!,
                ),
              ],
              if (state.errorMessage != null) ...<Widget>[
                const SizedBox(height: 10),
                DrivoTrustNoticeBanner(
                  tone: DrivoNoticeTone.danger,
                  title: 'Không thể xử lý yêu cầu thanh toán',
                  message: state.errorMessage!,
                ),
              ],
              if (schedule != null) ...<Widget>[
                const SizedBox(height: 12),
                _ServerScheduleCard(
                  schedule: schedule,
                  onOpenCheckIn: widget.onOpenCheckIn,
                ),
              ],
              const SizedBox(height: 12),
              DrivoSectionCard(
                title: 'Chọn kênh thanh toán trực tuyến qua TGTT',
                subtitle: 'Xác thực server-to-server qua IPN có chữ ký HMAC',
                icon: Icons.account_balance_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final channel in PaymentChannelType.values)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _ChannelOptionTile(
                          title: channel.labelVi,
                          subtitle: _channelSubtitle(channel),
                          icon: _channelIcon(channel),
                          selected: state.selectedChannel == channel,
                          onTap: () => controller.selectChannel(channel),
                        ),
                      ),
                    const SizedBox(height: 4),
                    DrivoGradientPillButton(
                      buttonKey: const Key('payment_create_step1_button'),
                      icon: Icons.qr_code_2_rounded,
                      label: 'Tạo mã thanh toán Nhịp 1 (30%)',
                      onPressed: state.isBusy
                          ? null
                          : () => unawaited(
                              controller.initiatePaymentStep(
                                schedule?.isShortNoticeFullUpfront == true
                                    ? PaymentStepType.shortNoticeFullUpfront
                                    : PaymentStepType.bookingDeposit30,
                              ),
                            ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        key: const Key('payment_create_step2_button'),
                        onPressed: state.isBusy
                            ? null
                            : () => unawaited(
                                controller.initiatePaymentStep(
                                  PaymentStepType.finalBalance70AndDeposit,
                                ),
                              ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: DrivoCheckoutTokens.iceTintBg,
                          foregroundColor: DrivoCheckoutTokens.electricTealDark,
                          disabledForegroundColor:
                              DrivoCheckoutTokens.mutedGray,
                          side: const BorderSide(
                            color: DrivoCheckoutTokens.electricTeal,
                            width: 1.2,
                          ),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          textStyle: const TextStyle(
                            fontSize: 13.8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        icon: const Icon(Icons.payments_outlined, size: 18),
                        label: const Text(
                          'Thanh toán Nhịp 2 (70% + Cọc)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (intent != null) ...<Widget>[
                const SizedBox(height: 12),
                _BrandedVietQrCard(
                  intent: intent,
                  ipnStage: state.ipnStage,
                  isBusy: state.isBusy,
                  isDev: env.isDev,
                  onPollIpn: () => unawaited(controller.pollServerIpnStatus()),
                  onSimDeepLink: () {
                    controller.handleAppLinksReturn(
                      Uri.parse(intent.returnDeepLink),
                    );
                  },
                  onTriggerSandboxIpn: () =>
                      unawaited(controller.triggerDevSandboxIpn()),
                ),
              ],
              if (widget.onOpenContract != null ||
                  widget.onOpenInsurance != null) ...<Widget>[
                const SizedBox(height: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (widget.onOpenContract != null)
                      _QuickAccessPillCard(
                        icon: Icons.description_outlined,
                        accentBg: DrivoCheckoutTokens.iceTintBg,
                        accentFg: DrivoCheckoutTokens.electricTealDark,
                        title: 'Hợp đồng điện tử (CA)',
                        subtitle: 'Xem điều khoản & ký xác thực OTP theo Luật GDĐT 2023',
                        onTap: widget.onOpenContract!,
                      ),
                    if (widget.onOpenContract != null &&
                        widget.onOpenInsurance != null)
                      const SizedBox(height: 8),
                    if (widget.onOpenInsurance != null)
                      _QuickAccessPillCard(
                        icon: Icons.verified_user_outlined,
                        accentBg: DrivoCheckoutTokens.emeraldBadgeBg,
                        accentFg: DrivoCheckoutTokens.emeraldDark,
                        title: 'Chứng nhận Bảo hiểm chuyến',
                        subtitle:
                            'Kiểm tra hiệu lực MIC [start_at, end_at] & BR-04',
                        onTap: widget.onOpenInsurance!,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ServerScheduleCard extends StatelessWidget {
  const _ServerScheduleCard({
    required this.schedule,
    required this.onOpenCheckIn,
  });

  final PaymentScheduleEntity schedule;
  final VoidCallback? onOpenCheckIn;

  @override
  Widget build(BuildContext context) {
    final isReady = schedule.canUnlockCheckIn;
    final phaseEmerald =
        schedule.bookingPhase == TripBookingPhase.readyForHandover ||
        schedule.bookingPhase == TripBookingPhase.confirmed ||
        schedule.bookingPhase == TripBookingPhase.completed;

    return DrivoSectionCard(
      key: const Key('payment_schedule_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Text(
                    'Trạng thái máy chủ',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: DrivoCheckoutTokens.deepNavy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    schedule.bookingPhase.labelVi,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: DrivoCheckoutTokens.mutedGray,
                    ),
                  ),
                ],
              ),
              PaymentStatusPill(
                key: const Key('payment_booking_phase_chip'),
                label: schedule.bookingPhase.apiValue,
                backgroundColor: phaseEmerald
                    ? DrivoCheckoutTokens.emeraldBadgeBg
                    : DrivoCheckoutTokens.iceTintBg,
                borderColor: phaseEmerald
                    ? DrivoCheckoutTokens.emeraldSoftBorder
                    : DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.35),
                foregroundColor: phaseEmerald
                    ? DrivoCheckoutTokens.emeraldDark
                    : DrivoCheckoutTokens.electricTealDark,
                icon: phaseEmerald
                    ? Icons.verified_rounded
                    : Icons.schedule_rounded,
              ),
            ],
          ),
          const Divider(height: 20, color: DrivoCheckoutTokens.cardBorder),
          PaymentAmountRow(
            label: 'Tổng tiền thuê chuyến',
            value: schedule.totalRentalCustomer.format(),
            bold: true,
          ),
          PaymentAmountRow(
            label: 'Cọc bảo đảm chuyến (giữ tại TGTT)',
            value: schedule.securityDeposit.format(),
          ),
          PaymentAmountRow(
            label: 'Nhịp 1 — Tiền giữ chỗ (Điều 328 BLDS)',
            value: schedule.step1BookingDeposit.format(),
            valueColor: DrivoCheckoutTokens.electricTealDark,
          ),
          PaymentAmountRow(
            label: 'Nhịp 2 — Phần còn lại + Cọc bảo đảm',
            value: schedule.step2TotalDue.format(),
          ),
          const Divider(height: 18, color: DrivoCheckoutTokens.cardBorder),
          PaymentAmountRow(
            label: 'Đã ghi nhận IPN (Tiền thuê)',
            value: schedule.paidRental.format(),
            bold: schedule.paidRental.amount > 0,
            valueColor: schedule.paidRental.amount > 0
                ? DrivoCheckoutTokens.emeraldDark
                : DrivoCheckoutTokens.mutedGray,
          ),
          PaymentAmountRow(
            label: 'Đã ghi nhận IPN (Cọc bảo đảm)',
            value: schedule.paidDeposit.format(),
            bold: schedule.paidDeposit.amount > 0,
            valueColor: schedule.paidDeposit.amount > 0
                ? DrivoCheckoutTokens.emeraldDark
                : DrivoCheckoutTokens.mutedGray,
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: isReady
                  ? DrivoCheckoutTokens.emeraldSoftBg
                  : DrivoCheckoutTokens.surfaceMuted,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isReady
                    ? DrivoCheckoutTokens.emeraldSoftBorder
                    : DrivoCheckoutTokens.cardBorder,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    isReady
                        ? Icons.lock_open_rounded
                        : Icons.lock_outline_rounded,
                    size: 18,
                    color: isReady
                        ? DrivoCheckoutTokens.emeraldDark
                        : DrivoCheckoutTokens.mutedGray,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    isReady ? 'Nút Check-in đã mở khóa (READY_FOR_HANDOVER).' : 'Nút Check-in bị khóa cho tới khi máy chủ xác nhận READY_FOR_HANDOVER.',
                    key: const Key('payment_checkin_gate_text'),
                    style: TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                      color: isReady
                          ? DrivoCheckoutTokens.emeraldDark
                          : DrivoCheckoutTokens.bodySlate,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (isReady && onOpenCheckIn != null) ...<Widget>[
            const SizedBox(height: 12),
            DrivoGradientPillButton(
              buttonKey: const Key('payment_proceed_checkin_button'),
              onPressed: onOpenCheckIn,
              icon: Icons.qr_code_scanner_rounded,
              label: 'Bắt đầu Check-in 16+ điểm',
            ),
          ],
        ],
      ),
    );
  }
}

class _ChannelOptionTile extends StatelessWidget {
  const _ChannelOptionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? DrivoCheckoutTokens.iceTintBg
          : DrivoCheckoutTokens.surfaceWhite,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? DrivoCheckoutTokens.electricTeal
                  : DrivoCheckoutTokens.cardBorder,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: selected
                      ? DrivoCheckoutTokens.surfaceWhite
                      : DrivoCheckoutTokens.surfaceMuted,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 18,
                  color: selected
                      ? DrivoCheckoutTokens.electricTealDark
                      : DrivoCheckoutTokens.bodySlate,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.2,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: DrivoCheckoutTokens.deepNavy,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: DrivoCheckoutTokens.mutedGray,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 20,
                color: selected
                    ? DrivoCheckoutTokens.electricTeal
                    : DrivoCheckoutTokens.outlineBorder,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandedVietQrCard extends StatelessWidget {
  const _BrandedVietQrCard({
    required this.intent,
    required this.ipnStage,
    required this.isBusy,
    required this.isDev,
    required this.onPollIpn,
    required this.onSimDeepLink,
    required this.onTriggerSandboxIpn,
  });

  final PaymentIntentEntity intent;
  final PaymentIpnStage ipnStage;
  final bool isBusy;
  final bool isDev;
  final VoidCallback onPollIpn;
  final VoidCallback onSimDeepLink;
  final VoidCallback onTriggerSandboxIpn;

  @override
  Widget build(BuildContext context) {
    final isVerified = ipnStage == PaymentIpnStage.verifiedByServerIpn;
    final isWaitingDeepLink =
        ipnStage == PaymentIpnStage.returnedViaDeepLinkWaitingIpn;

    final String ipnStatusText = isWaitingDeepLink
        ? 'Đã nhận Deep Link quay về · Đang chờ IPN / WebSocket xác thực từ máy chủ...'
        : isVerified
        ? 'Đã xác nhận IPN hợp lệ từ máy chủ TGTT!'
        : 'Quét VietQR hoặc mở ứng dụng thanh toán. Hệ thống chỉ chốt đơn sau IPN máy chủ.';

    final Color statusBg = isVerified
        ? DrivoCheckoutTokens.emeraldSoftBg
        : isWaitingDeepLink
        ? DrivoCheckoutTokens.warningAmberBg
        : DrivoCheckoutTokens.surfaceMuted;
    final Color statusBorder = isVerified
        ? DrivoCheckoutTokens.emeraldSoftBorder
        : isWaitingDeepLink
        ? DrivoCheckoutTokens.warningAmberBorder
        : DrivoCheckoutTokens.cardBorder;
    final Color statusFg = isVerified
        ? DrivoCheckoutTokens.emeraldDark
        : isWaitingDeepLink
        ? DrivoCheckoutTokens.warningAmberText
        : DrivoCheckoutTokens.bodySlate;
    final IconData statusIcon = isVerified
        ? Icons.check_circle_rounded
        : isWaitingDeepLink
        ? Icons.hourglass_top_rounded
        : Icons.sync_lock_rounded;

    return Container(
      key: const Key('payment_vietqr_card'),
      decoration: BoxDecoration(
        color: DrivoCheckoutTokens.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x100F2336),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: <Color>[
                  DrivoCheckoutTokens.electricTeal,
                  DrivoCheckoutTokens.electricTealDark,
                ],
              ),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.qr_code_2_rounded,
                  size: 20,
                  color: DrivoCheckoutTokens.surfaceWhite,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    intent.stepType.labelVi,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: DrivoCheckoutTokens.surfaceWhite,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: <Widget>[
                const Text(
                  'Số tiền cần chuyển qua TGTT',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: DrivoCheckoutTokens.mutedGray,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    intent.amount.format(),
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: DrivoCheckoutTokens.electricTealDark,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                PaymentStatusPill(
                  label: intent.channel.labelVi,
                  backgroundColor: DrivoCheckoutTokens.surfaceMuted,
                  borderColor: DrivoCheckoutTokens.cardBorder,
                  foregroundColor: DrivoCheckoutTokens.bodySlate,
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: DrivoCheckoutTokens.surfaceWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: DrivoCheckoutTokens.electricTeal.withValues(
                        alpha: 0.35,
                      ),
                      width: 1.4,
                    ),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x0D00A9C6),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: QrImageView(
                    key: const Key('payment_vietqr_image'),
                    data: intent.vietQrPayload,
                    size: 180,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: statusBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(statusIcon, size: 17, color: statusFg),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ipnStatusText,
                          key: const Key('payment_ipn_stage_text'),
                          style: TextStyle(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w600,
                            color: statusFg,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    OutlinedButton.icon(
                      key: const Key('payment_poll_ipn_button'),
                      onPressed: isBusy ? null : onPollIpn,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: DrivoCheckoutTokens.deepNavy,
                        side: const BorderSide(
                          color: DrivoCheckoutTokens.outlineBorder,
                        ),
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12.8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: const Icon(Icons.sync_rounded, size: 17),
                      label: const Text('Kiểm tra IPN máy chủ'),
                    ),
                    if (isDev) ...<Widget>[
                      OutlinedButton(
                        key: const Key('payment_sim_deeplink_button'),
                        onPressed: onSimDeepLink,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: DrivoCheckoutTokens.electricTealDark,
                          side: const BorderSide(
                            color: DrivoCheckoutTokens.electricTeal,
                          ),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: const Text('Mô phỏng Return Deep Link'),
                      ),
                      FilledButton.tonal(
                        key: const Key('payment_trigger_sandbox_ipn_button'),
                        onPressed: isBusy ? null : onTriggerSandboxIpn,
                        style: FilledButton.styleFrom(
                          backgroundColor: DrivoCheckoutTokens.emeraldBadgeBg,
                          foregroundColor: DrivoCheckoutTokens.emeraldDark,
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: const Text('Kích hoạt Sandbox IPN'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAccessPillCard extends StatelessWidget {
  const _QuickAccessPillCard({
    required this.icon,
    required this.accentBg,
    required this.accentFg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accentBg;
  final Color accentFg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DrivoCheckoutTokens.surfaceWhite,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DrivoCheckoutTokens.cardBorder),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accentBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 19, color: accentFg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: DrivoCheckoutTokens.deepNavy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11.8,
                        color: DrivoCheckoutTokens.mutedGray,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: DrivoCheckoutTokens.mutedGray,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
