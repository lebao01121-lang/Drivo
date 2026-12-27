import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/env/app_env.dart';
import '../../../../core/security/security_guard.dart';
import '../application/guarantee_notifier.dart';
import '../domain/guarantee_entities.dart';
import 'guarantee_selector_card.dart';
import 'widgets/preauth_lifecycle_timeline_card.dart';

/// Màn hình Chọn Bảo đảm chuyến & Phong tỏa thẻ Pre-auth 3DS2 (`/trips/:bookingId/guarantee`).
///
/// Tự động bật `drivo_secure_screen` (`FLAG_SECURE` / iOS Dynamic Watermark),
/// tuân thủ PCI DSS SAQ-A (không có ô nhập số thẻ/CVV), hiển thị rõ hạn <= 7 ngày,
/// ô đồng ý MIT tách riêng và dòng thời gian `Đang phong tỏa -> Đã giải tỏa / Khấu trừ`.
class GuaranteeCheckoutScreen extends ConsumerStatefulWidget {
  const GuaranteeCheckoutScreen({
    required this.bookingId,
    this.onProceedToPayment,
    this.secureScreen,
    super.key,
  });

  final String bookingId;
  final VoidCallback? onProceedToPayment;
  final DrivoSecureScreen? secureScreen;

  @override
  ConsumerState<GuaranteeCheckoutScreen> createState() =>
      _GuaranteeCheckoutScreenState();
}

class _GuaranteeCheckoutScreenState
    extends ConsumerState<GuaranteeCheckoutScreen> {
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
                screenCode: 'PAYMENT_PREAUTH',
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
      // Môi trường test không gắn Activity.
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
    final theme = Theme.of(context);
    final env = ref.watch(appEnvProvider);
    final state = ref.watch(guaranteeNotifierProvider(widget.bookingId));
    final notifier = ref.read(
      guaranteeNotifierProvider(widget.bookingId).notifier,
    );
    final session = state.session;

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
          title: Text(
            '${l10n.guaranteeTitle} · ${widget.bookingId}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
          actions: <Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: DrivoSecureScreenBadge(
                  key: const Key('guarantee_flag_secure_badge'),
                  isActive: _secureActive,
                  label: 'FLAG_SECURE',
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          key: const Key('guarantee_checkout_scroll'),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: <Widget>[
            DrivoTrustNoticeBanner(
              key: const Key('guarantee_pci_trust_banner'),
              tone: DrivoNoticeTone.emerald,
              icon: Icons.verified_user_outlined,
              title: 'Bảo mật chuẩn PCI DSS SAQ-A',
              message:
                  'Không lưu trữ số thẻ PAN/CVV trên ứng dụng. '
                  'Hiệu lực phong tỏa hạn mức thẻ chỉ áp dụng ≤ '
                  '${state.options.maxPreauthHoldDays} ngày tại cổng Hosted 3DS2.',
            ),
            const SizedBox(height: 12),
            // Bao bọc GuaranteeSelectorCard nguyên vẹn (được khóa bởi Alchemist Golden Test)
            // trong nền trắng & viền chuẩn DRIVO.
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x0D0F2336),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Theme(
                data: theme.copyWith(
                  cardTheme: CardThemeData(
                    color: DrivoCheckoutTokens.surfaceWhite,
                    surfaceTintColor: Colors.transparent,
                    elevation: 0,
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(
                        color: DrivoCheckoutTokens.cardBorder,
                      ),
                    ),
                  ),
                ),
                child: GuaranteeSelectorCard(
                  options: state.options,
                  selectedMethod: state.selectedMethod,
                  onSelectMethod: notifier.selectMethod,
                  localeCode: l10n.locale.languageCode,
                ),
              ),
            ),
            if (state.selectedMethod ==
                GuaranteeMethod.cardPreauth) ...<Widget>[
              const SizedBox(height: 12),
              DrivoSectionCard(
                key: const Key('guarantee_hosted_3ds2_card'),
                title: 'Xác thực thẻ qua cổng Hosted 3DS2 (PCI DSS SAQ-A)',
                subtitle:
                    'Phong tỏa tối đa ${state.options.maxPreauthHoldDays} ngày · Đồng ý MIT riêng biệt',
                icon: Icons.credit_score_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: DrivoCheckoutTokens.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: DrivoCheckoutTokens.cardBorder,
                        ),
                      ),
                      child: Text(
                        l10n.guaranteePreauthHoldLimitNote,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: DrivoCheckoutTokens.bodySlate,
                          height: 1.35,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Material(
                      color: state.acceptedSeparateMitConsent
                          ? DrivoCheckoutTokens.emeraldSoftBg
                          : DrivoCheckoutTokens.surfaceMuted,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: state.acceptedSeparateMitConsent
                              ? DrivoCheckoutTokens.emeraldSoftBorder
                              : DrivoCheckoutTokens.cardBorder,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: CheckboxListTile(
                        key: const Key('guarantee_mit_consent_checkbox'),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: DrivoCheckoutTokens.electricTeal,
                        checkColor: DrivoCheckoutTokens.surfaceWhite,
                        value: state.acceptedSeparateMitConsent,
                        onChanged: (v) =>
                            notifier.setAcceptedSeparateMitConsent(v ?? false),
                        title: const Text(
                          'Tôi đồng ý riêng biệt điều khoản trích thu MIT (Merchant-Initiated Transaction) cho phụ phí hợp lệ có bằng chứng sau chuyến.',
                          style: TextStyle(
                            fontSize: 12.4,
                            fontWeight: FontWeight.w600,
                            color: DrivoCheckoutTokens.deepNavy,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DrivoGradientPillButton(
                      buttonKey: const Key('guarantee_start_preauth_btn'),
                      icon: Icons.credit_score_outlined,
                      height: 48,
                      label: 'Mở cổng Hosted 3DS2 để phong tỏa thẻ',
                      onPressed: state.isBusy
                          ? null
                          : () =>
                                unawaited(notifier.initiateHosted3ds2Preauth()),
                    ),
                  ],
                ),
              ),
            ],
            if (state.errorMessage != null) ...<Widget>[
              const SizedBox(height: 12),
              DrivoTrustNoticeBanner(
                tone: DrivoNoticeTone.danger,
                title: 'Không thể khởi tạo bảo đảm chuyến',
                message: state.errorMessage!,
                messageKey: const Key('guarantee_error_text'),
              ),
            ],
            if (session != null) ...<Widget>[
              const SizedBox(height: 12),
              PreauthLifecycleTimelineCard(
                session: session,
                isDev: env.isDev,
                isBusy: state.isBusy,
                onSimulateAuthorizedHold: () => unawaited(
                  notifier.applyPreauthLifecycleEvent(
                    PreauthLifecycleStatus.authorizedHold,
                  ),
                ),
                onSimulateRelease: () => unawaited(
                  notifier.applyPreauthLifecycleEvent(
                    PreauthLifecycleStatus.voidedReleased,
                  ),
                ),
              ),
            ],
            if (widget.onProceedToPayment != null) ...<Widget>[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('guarantee_proceed_payment_btn'),
                  onPressed: widget.onProceedToPayment,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DrivoCheckoutTokens.deepNavy,
                    backgroundColor: DrivoCheckoutTokens.surfaceWhite,
                    side: const BorderSide(
                      color: DrivoCheckoutTokens.deepNavy,
                      width: 1.3,
                    ),
                    shape: const StadiumBorder(),
                    minimumSize: const Size(double.infinity, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  icon: const Icon(Icons.qr_code_2, size: 19),
                  label: const Text('Sang màn hình Thanh toán TGTT'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
