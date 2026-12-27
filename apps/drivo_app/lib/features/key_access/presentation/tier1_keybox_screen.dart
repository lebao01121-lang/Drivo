import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/security/security_guard.dart';
import '../application/key_access_notifier.dart';
import '../domain/key_access_entities.dart';

/// Màn hình Hộp khóa thông minh Tier-1 (`/trips/:bookingId/keybox`, WS 5 — V1.5).
///
/// Bất biến bảo mật & thiết kế DRIVO:
/// - Tự động bật `drivo_secure_screen` (`FLAG_SECURE` / che App Switcher) khi hiển thị PIN.
/// - Huy chương [DrivoDigitalKeyRingArtwork], ô hiển thị từng chữ số PIN monospace tương phản cao
///   (`#F8FAFC` / `#00A9C6`), huy hiệu đếm ngược TTL và hướng dẫn mở hộp khóa vật lý từng bước.
/// - Chỉ cấp mã PIN 1 lần khi đủ 4 cổng điều kiện; lưu PIN thuần trong RAM (`inMemoryOnly == true`),
///   xóa trắng ngay khi rời màn hình.
class Tier1KeyboxScreen extends ConsumerStatefulWidget {
  const Tier1KeyboxScreen({
    required this.bookingId,
    this.secureScreen,
    super.key,
  });

  final String bookingId;
  final DrivoSecureScreen? secureScreen;

  @override
  ConsumerState<Tier1KeyboxScreen> createState() => _Tier1KeyboxScreenState();
}

class _Tier1KeyboxScreenState extends ConsumerState<Tier1KeyboxScreen> {
  late final DrivoSecureScreen _secureScreen;
  bool _secureActive = false;

  @override
  void initState() {
    super.initState();
    _secureScreen = widget.secureScreen ?? DrivoSecureScreen();
    unawaited(_setSecure(true));
  }

  Future<void> _setSecure(bool enabled) async {
    try {
      await _secureScreen.setSensitiveProtection(
        enabled,
        watermark: enabled
            ? buildSensitiveScreenWatermark(
                screenCode: 'TIER1_KEYBOX_PIN',
                sessionTag: widget.bookingId,
              )
            : null,
      );
      if (mounted) {
        setState(() => _secureActive = enabled);
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() => _secureActive = enabled);
      }
    } on PlatformException {
      // Môi trường test.
    }
  }

  @override
  void dispose() {
    unawaited(_setSecure(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DrivoL10n.of(context);
    final state = ref.watch(tier1KeyboxNotifierProvider(widget.bookingId));
    final notifier = ref.read(
      tier1KeyboxNotifierProvider(widget.bookingId).notifier,
    );
    final session = state.pinSession;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        appBar: AppBar(
          backgroundColor: DrivoCheckoutTokens.surfaceWhite,
          foregroundColor: DrivoCheckoutTokens.deepNavy,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          iconTheme: const IconThemeData(color: DrivoCheckoutTokens.deepNavy),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                l10n.smartKeyboxTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: DrivoCheckoutTokens.deepNavy,
                  height: 1.15,
                ),
              ),
              Text(
                '#${widget.bookingId}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: DrivoCheckoutTokens.mutedGray,
                  height: 1.15,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: DrivoSecureScreenBadge(
                  key: const Key('keybox_flag_secure_badge'),
                  isActive: _secureActive,
                  label: 'FLAG_SECURE',
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          key: const Key('keybox_scroll_list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: <Widget>[
            // 1. Hero huy chương hộp khóa thông minh Tier-1
            DrivoSectionCard(
              key: const Key('keybox_hero_card'),
              padding: const EdgeInsets.all(14),
              child: Column(
                children: <Widget>[
                  DrivoDigitalKeyRingArtwork(
                    key: const Key('keybox_ring_artwork'),
                    isLocked: session == null,
                    isConnected: session != null,
                    size: 96,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Hộp khóa vật lý thông minh Tier-1',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: DrivoCheckoutTokens.deepNavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  DrivoTripStatusPill(
                    label: session != null
                        ? 'Đã cấp mã PIN 1 lần (RAM-only)'
                        : 'Chờ xác thực sinh trắc học 4 cổng',
                    tone: session != null
                        ? DrivoNoticeTone.emerald
                        : DrivoNoticeTone.info,
                    icon: session != null
                        ? Icons.verified_user_rounded
                        : Icons.vpn_key_outlined,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // 2. Bốn cổng điều kiện bắt buộc nhận PIN Tier-1
            DrivoSectionCard(
              key: const Key('keybox_gates_card'),
              title: '4 cổng điều kiện bắt buộc nhận PIN Tier-1',
              subtitle: 'Bảo vệ chìa khóa xe bằng sinh trắc học & lưu PIN thuần trong RAM',
              icon: Icons.verified_user_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _gateRow(
                    '1. Thanh toán đủ qua TGTT / Pre-auth',
                    state.isFullPaymentConfirmed,
                  ),
                  _gateRow(
                    '2. Hợp đồng điện tử đã ký 2 bên',
                    state.isElectronicContractSigned,
                  ),
                  _gateRow(
                    '3. Hoàn tất biên bản Check-in 16+ điểm',
                    state.isCheckIn16PointsCompleted,
                  ),
                  _gateRow(
                    '4. Xác thực sinh trắc học (local_auth)',
                    state.isBiometricVerified,
                  ),
                  const SizedBox(height: 12),
                  DrivoGradientPillButton(
                    buttonKey: const Key('keybox_request_pin_btn'),
                    icon: Icons.fingerprint_rounded,
                    label: 'Xác thực sinh trắc học & Lấy mã PIN 1 lần',
                    onPressed: state.isBusy
                        ? null
                        : () => unawaited(notifier.authenticateAndRequestPin()),
                  ),
                ],
              ),
            ),

            if (state.errorMessage != null) ...<Widget>[
              const SizedBox(height: 10),
              DrivoTrustNoticeBanner(
                tone: DrivoNoticeTone.danger,
                title: 'Chưa đủ điều kiện cấp mã PIN',
                message: state.errorMessage!,
              ),
            ],

            if (session != null) ...<Widget>[
              const SizedBox(height: 12),
              _buildPinDisplayCard(
                session: session,
                pinRevealed: state.pinRevealed,
                notifier: notifier,
              ),
            ],

            const SizedBox(height: 12),

            // 3. Hướng dẫn mở hộp khóa vật lý từng bước
            const DrivoSectionCard(
              key: Key('keybox_physical_guide_card'),
              title: 'Hướng dẫn mở hộp khóa vật lý từng bước',
              subtitle:
                  'Thực hiện đúng thứ tự để lấy chìa khóa an toàn tại điểm đỗ',
              icon: Icons.menu_book_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _GuideStepItem(
                    stepNumber: 1,
                    title: 'Xác định vị trí hộp khóa trên xe',
                    detail: 'Kiểm tra kính cửa lái hoặc tay nắm theo ghi chú bàn giao của Chủ xe.',
                  ),
                  SizedBox(height: 8),
                  _GuideStepItem(
                    stepNumber: 2,
                    title: 'Nhập lần lượt 6 chữ số mã PIN 1 lần',
                    detail: 'Mở nắp trượt chống bụi, bấm chính xác từng chữ số hiển thị trong ô PIN phía trên.',
                  ),
                  SizedBox(height: 8),
                  _GuideStepItem(
                    stepNumber: 3,
                    title: 'Gạt lẫy lấy chìa & đóng kín hộp khóa',
                    detail: 'Nhận chìa khóa cơ bên trong, đóng nắp và xoay lẫy về trạng thái khóa.',
                  ),
                  SizedBox(height: 8),
                  _GuideStepItem(
                    stepNumber: 4,
                    title: 'Xóa mã PIN khỏi RAM sau khi nhận chìa',
                    detail: 'Bấm nút xóa PIN ngay hoặc rời màn hình để hệ thống tự xóa sạch bộ nhớ.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPinDisplayCard({
    required Tier1KeyboxPinSession session,
    required bool pinRevealed,
    required Tier1KeyboxNotifier notifier,
  }) {
    final remainingSeconds = session.remainingSecondsAt(DateTime.now().toUtc());
    final remainingMinutes = remainingSeconds == 0
        ? 0
        : (remainingSeconds / 60).ceil();
    final pinDisplayString = pinRevealed
        ? session.oneTimePin
        : session.maskedPinPreview;
    final digitChars = pinDisplayString.split('');

    return DrivoSectionCard(
      key: const Key('keybox_pin_display_card'),
      title: 'Hộp khóa: ${session.keyboxSerial}',
      subtitle: 'Mã PIN 1 lần được bảo vệ bởi FLAG_SECURE & Watermark động',
      icon: Icons.password_rounded,
      trailing: DrivoTripStatusPill(
        key: const Key('keybox_ttl_countdown_pill'),
        label: remainingSeconds > 0
            ? 'Còn ~$remainingMinutes phút'
            : 'Đã hết hạn',
        tone: remainingSeconds > 0
            ? DrivoNoticeTone.emerald
            : DrivoNoticeTone.danger,
        icon: Icons.timer_outlined,
      ),
      child: Column(
        children: <Widget>[
          // Các ô chữ số PIN monospace tương phản cao (#F8FAFC / #00A9C6)
          Row(
            key: const Key('keybox_pin_digit_boxes'),
            children: <Widget>[
              for (int i = 0; i < digitChars.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: DrivoCheckoutTokens.surfaceMuted,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: DrivoCheckoutTokens.electricTeal,
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      digitChars[i],
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: DrivoCheckoutTokens.deepNavy,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: DrivoCheckoutTokens.iceTintBg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFF99E2EE)),
            ),
            child: Text(
              pinDisplayString,
              key: const Key('keybox_pin_value_text'),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: 4,
                color: DrivoCheckoutTokens.electricTealDark,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Lưu thuần trong RAM (inMemoryOnly: ${session.inMemoryOnly}) · '
            'Hiệu lực đến ${session.validUntilUtc.toIso8601String()}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11.8,
              fontWeight: FontWeight.w500,
              color: DrivoCheckoutTokens.bodySlate,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: <Widget>[
              OutlinedButton.icon(
                key: const Key('keybox_toggle_reveal_btn'),
                onPressed: notifier.togglePinReveal,
                style: OutlinedButton.styleFrom(
                  foregroundColor: DrivoCheckoutTokens.deepNavy,
                  side: const BorderSide(
                    color: DrivoCheckoutTokens.electricTeal,
                  ),
                  shape: const StadiumBorder(),
                ),
                icon: Icon(
                  pinRevealed
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 17,
                ),
                label: Text(pinRevealed ? 'Ẩn mã PIN' : 'Hiện mã PIN'),
              ),
              OutlinedButton.icon(
                key: const Key('keybox_clear_ram_btn'),
                onPressed: () => unawaited(notifier.clearPinFromMemory()),
                style: OutlinedButton.styleFrom(
                  foregroundColor: DrivoCheckoutTokens.dangerRed,
                  side: const BorderSide(
                    color: DrivoCheckoutTokens.dangerSoftBorder,
                  ),
                  backgroundColor: DrivoCheckoutTokens.dangerSoftBg,
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.delete_sweep_outlined, size: 17),
                label: const Text('Xóa PIN khỏi RAM ngay'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _gateRow(String label, bool passed) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              passed
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked,
              size: 18,
              color: passed
                  ? DrivoCheckoutTokens.emeraldGreen
                  : DrivoCheckoutTokens.mutedGray,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.8,
                fontWeight: passed ? FontWeight.w700 : FontWeight.w500,
                color: passed
                    ? DrivoCheckoutTokens.deepNavy
                    : DrivoCheckoutTokens.bodySlate,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GuideStepItem extends StatelessWidget {
  const _GuideStepItem({
    required this.stepNumber,
    required this.title,
    required this.detail,
  });

  final int stepNumber;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 22,
          height: 22,
          decoration: const BoxDecoration(
            color: DrivoCheckoutTokens.iceTintBg,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            '$stepNumber',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.electricTealDark,
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12.8,
                  fontWeight: FontWeight.w800,
                  color: DrivoCheckoutTokens.deepNavy,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(
                  fontSize: 11.8,
                  color: DrivoCheckoutTokens.bodySlate,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
