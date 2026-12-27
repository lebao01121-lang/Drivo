import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/auth_notifier.dart';
import '../domain/auth_entities.dart';
import 'register_screen.dart';
import 'widgets/auth_modals.dart';
import 'widgets/otp_six_box_input.dart';
import 'widgets/vietnam_phone_input_formatter.dart';

/// Màn hình ĐĂNG NHẬP chuẩn Material 3 của DRIVO (`/auth/login`):
/// - Hero header với `IceWaveHeaderBackdrop` + `DrivoLogoMark` (`CustomPainter`).
/// - Thanh chuyển đổi segmented pill `Đăng nhập` / `Đăng ký`.
/// - Đăng nhập SĐT (`+84` + định dạng `xxxx xxx xxx`) + Mật khẩu hoặc chuyển nhanh sang OTP 6 số.
/// - Xác thực sinh trắc học (`BiometricReauthService`), Zalo, Google (và Apple trên iOS tuân thủ Guideline 4.8).
/// - `CustomScrollView` + `SliverFillRemaining(hasScrollBody: false)` đảm bảo 0 overflow khi mở bàn phím ảo.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  String _otpCode = '';

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _navigateToRegister() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/auth/register');
      return;
    }
    unawaited(
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const RegisterScreen())),
    );
  }

  void _navigateAfterAuth() {
    if (!mounted) {
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      return;
    }
    final session = ref.read(sessionProvider);
    if (!session.hasRequiredConsents) {
      router.go('/consent');
    } else {
      router.go(session.activeRole.homePath);
    }
  }

  Future<void> _onSubmitPasswordLogin() async {
    final ok = await ref
        .read(authNotifierProvider.notifier)
        .signInWithPassword(
          rawPhone: _phoneController.text,
          password: _passwordController.text,
        );
    if (ok) {
      _navigateAfterAuth();
    }
  }

  Future<void> _onSendOtp() async {
    await ref
        .read(authNotifierProvider.notifier)
        .sendOtp(_phoneController.text);
  }

  Future<void> _onVerifyOtp([String? overrideCode]) async {
    final code = overrideCode ?? _otpCode;
    final ok = await ref.read(authNotifierProvider.notifier).verifyOtp(code);
    if (ok) {
      _navigateAfterAuth();
    }
  }

  Future<void> _onBiometricSignIn() async {
    final ok = await ref
        .read(authNotifierProvider.notifier)
        .signInWithBiometric();
    if (ok) {
      _navigateAfterAuth();
    }
  }

  Future<void> _onSocialSignIn(SocialAuthProvider provider) async {
    final ok = await ref
        .read(authNotifierProvider.notifier)
        .signInWithSocial(provider);
    if (ok) {
      _navigateAfterAuth();
    }
  }

  Future<void> _onSelectCountryCode() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: DrivoAuthTokens.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ListTile(
                  leading: const VietnamFlagIcon(width: 24, height: 16),
                  title: const Text(
                    'Việt Nam (+84)',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: DrivoAuthTokens.deepNavy,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.check_rounded,
                    color: DrivoAuthTokens.electricTeal,
                  ),
                  onTap: () => Navigator.of(sheetContext).pop('+84'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (selected != null && mounted) {
      ref.read(authNotifierProvider.notifier).selectCountryDialCode(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DrivoL10n.of(context);
    final state = ref.watch(authNotifierProvider);
    final notifier = ref.read(authNotifierProvider.notifier);
    final showAppleButton = defaultTargetPlatform == TargetPlatform.iOS;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoAuthTokens.surfaceWhite,
        resizeToAvoidBottomInset: true,
        body: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: <Widget>[
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const IceWaveHeaderBackdrop(
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(20, 20, 20, 18),
                        child: Column(
                          children: <Widget>[
                            DrivoLogoMark(size: 64),
                            SizedBox(height: 8),
                            Text(
                              'DRIVO',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                                color: DrivoAuthTokens.deepNavy,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Thuê xe tự lái & xe điện • Zero Cọc',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                color: DrivoAuthTokens.bodySlate,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _AuthSegmentedPill(
                          isLoginActive: true,
                          onSelectLogin: () {},
                          onSelectRegister: _navigateToRegister,
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'Chào mừng trở lại!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: DrivoAuthTokens.deepNavy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Đặt xe nhanh, miễn thế chấp tiền mặt',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w400,
                            color: DrivoAuthTokens.bodySlate,
                          ),
                        ),
                        const SizedBox(height: 22),
                        TextFormField(
                          key: const Key('auth_phone_input'),
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          inputFormatters: const <TextInputFormatter>[
                            VietnamPhoneInputFormatter(),
                          ],
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            color: DrivoAuthTokens.deepNavy,
                          ),
                          decoration: DrivoAuthTokens.authInputDecoration(
                            labelText: 'Số điện thoại',
                            hintText: '0909 123 456',
                            prefixIconConstraints: const BoxConstraints(
                              minWidth: 0,
                              minHeight: 0,
                            ),
                            prefixIcon: InkWell(
                              key: const Key('auth_country_code_btn'),
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => unawaited(_onSelectCountryCode()),
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  left: 14,
                                  right: 8,
                                  top: 8,
                                  bottom: 8,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    const VietnamFlagIcon(
                                      width: 20,
                                      height: 14,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      state.countryDialCode,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                        color: DrivoAuthTokens.deepNavy,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    const Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      size: 18,
                                      color: DrivoAuthTokens.bodySlate,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (!state.isOtpLoginMode)
                          TextFormField(
                            key: const Key('auth_password_input'),
                            controller: _passwordController,
                            obscureText: state.obscurePassword,
                            obscuringCharacter: '•',
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) =>
                                unawaited(_onSubmitPasswordLogin()),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 1.0,
                              color: DrivoAuthTokens.deepNavy,
                            ),
                            decoration: DrivoAuthTokens.authInputDecoration(
                              labelText: 'Mật khẩu',
                              hintText: '••••••••••',
                              suffixIcon: IconButton(
                                key: const Key(
                                  'auth_password_visibility_toggle',
                                ),
                                tooltip: state.obscurePassword
                                    ? 'Hiện mật khẩu'
                                    : 'Ẩn mật khẩu',
                                onPressed: notifier.togglePasswordVisibility,
                                icon: Icon(
                                  state.obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: DrivoAuthTokens.bodySlate,
                                  size: 22,
                                ),
                              ),
                            ),
                          )
                        else
                          _InlineOtpLoginSection(
                            state: state,
                            onSelectChannel: notifier.selectChannel,
                            onSendOtp: () => unawaited(_onSendOtp()),
                            onOtpChanged: (code) => _otpCode = code,
                            onOtpCompleted: (code) {
                              _otpCode = code;
                              unawaited(_onVerifyOtp(code));
                            },
                          ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Flexible(
                              child: InkWell(
                                key: const Key('auth_otp_mode_btn'),
                                borderRadius: BorderRadius.circular(6),
                                onTap: () => notifier.setOtpLoginMode(
                                  !state.isOtpLoginMode,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    state.isOtpLoginMode
                                        ? 'Đăng nhập bằng mật khẩu'
                                        : 'Đăng nhập bằng OTP',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: DrivoAuthTokens.electricTealDark,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: InkWell(
                                key: const Key('auth_forgot_password_btn'),
                                borderRadius: BorderRadius.circular(6),
                                onTap: () => unawaited(
                                  showForgotPasswordSheet(
                                    context,
                                    initialPhone: _phoneController.text,
                                  ),
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 4),
                                  child: Text(
                                    'Quên mật khẩu?',
                                    textAlign: TextAlign.end,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: DrivoAuthTokens.electricTealDark,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (state.errorMessage != null) ...<Widget>[
                          const SizedBox(height: 10),
                          Text(
                            state.errorMessage!,
                            key: const Key('auth_error_text'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFDC2626),
                            ),
                          ),
                        ],
                        if (state.infoMessage != null) ...<Widget>[
                          const SizedBox(height: 8),
                          Text(
                            state.infoMessage!,
                            key: const Key('auth_info_text'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: DrivoAuthTokens.emeraldTrust,
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: SizedBox(
                                height: 50,
                                child: FilledButton(
                                  key: state.isOtpLoginMode
                                      ? const Key('auth_verify_otp_btn')
                                      : const Key('auth_login_submit_btn'),
                                  style: DrivoAuthTokens.primaryPillButtonStyle(
                                    minHeight: 50,
                                  ),
                                  onPressed: state.isLoading
                                      ? null
                                      : () {
                                          if (state.isOtpLoginMode) {
                                            unawaited(_onVerifyOtp());
                                          } else {
                                            unawaited(_onSubmitPasswordLogin());
                                          }
                                        },
                                  child: Text(
                                    state.isLoading
                                        ? 'ĐANG XỬ LÝ...'
                                        : (state.isOtpLoginMode
                                              ? 'XÁC THỰC OTP'
                                              : 'ĐĂNG NHẬP'),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 48,
                              height: 50,
                              child: OutlinedButton(
                                key: const Key('auth_biometric_btn'),
                                onPressed: state.isLoading
                                    ? null
                                    : () => unawaited(_onBiometricSignIn()),
                                style: OutlinedButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  backgroundColor: DrivoAuthTokens.surfaceWhite,
                                  side: const BorderSide(
                                    color: DrivoAuthTokens.otpBorder,
                                    width: 1.2,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.fingerprint_rounded,
                                  size: 26,
                                  color: DrivoAuthTokens.electricTeal,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        const Row(
                          children: <Widget>[
                            Expanded(
                              child: Divider(
                                color: DrivoAuthTokens.segmentedTrackBorder,
                                thickness: 1,
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                'Hoặc tiếp tục với',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                  color: DrivoAuthTokens.mutedGray,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Divider(
                                color: DrivoAuthTokens.segmentedTrackBorder,
                                thickness: 1,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _SocialPillButton(
                                buttonKey: const Key('auth_zalo_btn'),
                                icon: const ZaloLogoIcon(size: 22),
                                label: 'Zalo',
                                onPressed: state.isLoading
                                    ? null
                                    : () => unawaited(
                                        _onSocialSignIn(
                                          SocialAuthProvider.zalo,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _SocialPillButton(
                                buttonKey: const Key('auth_google_btn'),
                                icon: const GoogleGIcon(size: 20),
                                label: 'Google',
                                onPressed: state.isLoading
                                    ? null
                                    : () => unawaited(
                                        _onSocialSignIn(
                                          SocialAuthProvider.google,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                        // App Store Guideline 4.8: hiển thị Sign in with Apple bắt buộc trên iOS.
                        if (showAppleButton) ...<Widget>[
                          const SizedBox(height: 10),
                          _SocialPillButton(
                            buttonKey: const Key('auth_apple_btn'),
                            icon: const Icon(
                              Icons.apple,
                              size: 21,
                              color: DrivoAuthTokens.deepNavy,
                            ),
                            label: l10n.signInWithApple,
                            onPressed: state.isLoading
                                ? null
                                : () => unawaited(
                                    _onSocialSignIn(SocialAuthProvider.apple),
                                  ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Spacer(),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          const Text(
                            'Chưa có tài khoản? ',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w400,
                              color: DrivoAuthTokens.bodyDark,
                            ),
                          ),
                          InkWell(
                            key: const Key('auth_goto_register_link'),
                            borderRadius: BorderRadius.circular(6),
                            onTap: _navigateToRegister,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 4,
                              ),
                              child: Text(
                                'Đăng ký ngay',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: DrivoAuthTokens.electricTealDark,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthSegmentedPill extends StatelessWidget {
  const _AuthSegmentedPill({
    required this.isLoginActive,
    required this.onSelectLogin,
    required this.onSelectRegister,
  });

  final bool isLoginActive;
  final VoidCallback onSelectLogin;
  final VoidCallback onSelectRegister;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: DrivoAuthTokens.segmentedTrackBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: DrivoAuthTokens.segmentedTrackBorder,
          width: 1,
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SegmentPillItem(
              itemKey: const Key('auth_tab_login'),
              label: 'Đăng nhập',
              isActive: isLoginActive,
              onTap: onSelectLogin,
            ),
          ),
          Expanded(
            child: _SegmentPillItem(
              itemKey: const Key('auth_tab_register'),
              label: 'Đăng ký',
              isActive: !isLoginActive,
              onTap: onSelectRegister,
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentPillItem extends StatelessWidget {
  const _SegmentPillItem({
    required this.itemKey,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final Key itemKey;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: itemKey,
      borderRadius: BorderRadius.circular(19),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive ? DrivoAuthTokens.electricTeal : Colors.transparent,
          borderRadius: BorderRadius.circular(19),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color: isActive
                ? DrivoAuthTokens.surfaceWhite
                : DrivoAuthTokens.mutedGray,
          ),
        ),
      ),
    );
  }
}

class _InlineOtpLoginSection extends StatelessWidget {
  const _InlineOtpLoginSection({
    required this.state,
    required this.onSelectChannel,
    required this.onSendOtp,
    required this.onOtpChanged,
    required this.onOtpCompleted,
  });

  final AuthFlowState state;
  final ValueChanged<OtpChannel> onSelectChannel;
  final VoidCallback onSendOtp;
  final ValueChanged<String> onOtpChanged;
  final ValueChanged<String> onOtpCompleted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  ChoiceChip(
                    key: const Key('auth_channel_sms'),
                    label: const Text('SMS OTP'),
                    selected: state.channel == OtpChannel.sms,
                    onSelected: (_) => onSelectChannel(OtpChannel.sms),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  ChoiceChip(
                    key: const Key('auth_channel_zalo'),
                    label: const Text('Zalo OTP'),
                    selected: state.channel == OtpChannel.zalo,
                    onSelected: (_) => onSelectChannel(OtpChannel.zalo),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 36,
              child: FilledButton(
                key: const Key('auth_send_otp_btn'),
                style: FilledButton.styleFrom(
                  backgroundColor: DrivoAuthTokens.electricTeal,
                  foregroundColor: DrivoAuthTokens.surfaceWhite,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: state.isLoading || !state.canResendOtp
                    ? null
                    : onSendOtp,
                child: Text(
                  state.canResendOtp
                      ? 'Gửi OTP'
                      : 'Gửi lại (${state.otpResendSeconds}s)',
                ),
              ),
            ),
          ],
        ),
        if (state.hasActiveChallenge) ...<Widget>[
          const SizedBox(height: 14),
          const Text(
            'Mã xác thực OTP (6 số)',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: DrivoAuthTokens.deepNavy,
            ),
          ),
          const SizedBox(height: 10),
          OtpSixBoxInput(
            key: const Key('auth_otp_pinput'),
            boxKeyPrefix: 'auth_otp_box',
            enabled: !state.isLoading,
            onChanged: onOtpChanged,
            onCompleted: onOtpCompleted,
          ),
        ],
      ],
    );
  }
}

class _SocialPillButton extends StatelessWidget {
  const _SocialPillButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final Key buttonKey;
  final Widget icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: OutlinedButton(
        key: buttonKey,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: DrivoAuthTokens.surfaceWhite,
          foregroundColor: DrivoAuthTokens.deepNavy,
          elevation: 0,
          side: const BorderSide(
            color: DrivoAuthTokens.outlineBorder,
            width: 1,
          ),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            icon,
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: DrivoAuthTokens.deepNavy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
