import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/auth_notifier.dart';
import 'register_screen.dart';

/// Màn hình ĐĂNG NHẬP tối giản, dễ dùng, kết nối trực tiếp Supabase Auth (`/auth/login`).
/// Hỗ trợ đăng nhập Email + Mật khẩu và nút vào nhanh tài khoản demo để thử nghiệm.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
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
    router.go(session.activeRole.homePath);
  }

  Future<void> _onSubmitLogin() async {
    final ok = await ref
        .read(authNotifierProvider.notifier)
        .signInWithSupabaseEmail(
          email: _emailController.text,
          password: _passwordController.text,
        );
    if (ok) {
      _navigateAfterAuth();
    }
  }

  void _onEnterDemo() {
    ref.read(authNotifierProvider.notifier).enterDemoAccount();
    _navigateAfterAuth();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authNotifierProvider);
    final notifier = ref.read(authNotifierProvider.notifier);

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
                        padding: EdgeInsets.fromLTRB(20, 26, 20, 22),
                        child: Column(
                          children: <Widget>[
                            DrivoLogoMark(size: 66),
                            SizedBox(height: 10),
                            Text(
                              'DRIVO',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                                color: DrivoAuthTokens.deepNavy,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Thuê xe tự lái & Quản lý xe cho thuê',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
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
                        _AuthTabSwitch(
                          isLoginActive: true,
                          onSelectLogin: () {},
                          onSelectRegister: _navigateToRegister,
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Đăng nhập',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: DrivoAuthTokens.deepNavy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Tài khoản được lưu đồng bộ trên Supabase',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: DrivoAuthTokens.bodySlate,
                          ),
                        ),
                        const SizedBox(height: 22),
                        TextFormField(
                          key: const Key('auth_email_input'),
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          style: const TextStyle(
                            fontSize: 15,
                            color: DrivoAuthTokens.deepNavy,
                          ),
                          decoration: DrivoAuthTokens.authInputDecoration(
                            labelText: 'Email',
                            hintText: 'tenban@gmail.com',
                            prefixIcon: const Icon(
                              Icons.mail_outline_rounded,
                              color: DrivoAuthTokens.bodySlate,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          key: const Key('auth_password_input'),
                          controller: _passwordController,
                          obscureText: state.obscurePassword,
                          obscuringCharacter: '•',
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => unawaited(_onSubmitLogin()),
                          style: const TextStyle(
                            fontSize: 15,
                            color: DrivoAuthTokens.deepNavy,
                          ),
                          decoration: DrivoAuthTokens.authInputDecoration(
                            labelText: 'Mật khẩu',
                            hintText: 'Nhập mật khẩu',
                            prefixIcon: const Icon(
                              Icons.lock_outline_rounded,
                              color: DrivoAuthTokens.bodySlate,
                            ),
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
                              ),
                            ),
                          ),
                        ),
                        if (state.errorMessage != null) ...<Widget>[
                          const SizedBox(height: 12),
                          Container(
                            key: const Key('auth_error_text'),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFFECACA),
                              ),
                            ),
                            child: Text(
                              state.errorMessage!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ),
                        ],
                        if (state.infoMessage != null) ...<Widget>[
                          const SizedBox(height: 10),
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
                        const SizedBox(height: 22),
                        SizedBox(
                          height: 52,
                          child: FilledButton(
                            key: const Key('auth_login_submit_btn'),
                            style: DrivoAuthTokens.primaryPillButtonStyle(
                              minHeight: 52,
                            ),
                            onPressed: state.isLoading
                                ? null
                                : () => unawaited(_onSubmitLogin()),
                            child: state.isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('ĐĂNG NHẬP'),
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            key: const Key('auth_demo_quick_enter_btn'),
                            onPressed: state.isLoading ? null : _onEnterDemo,
                            icon: const Icon(
                              Icons.flash_on_rounded,
                              size: 18,
                              color: DrivoAuthTokens.electricTealDark,
                            ),
                            label: const Text(
                              'Vào nhanh tài khoản demo (Khách & Chủ xe)',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: DrivoAuthTokens.deepNavy,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                color: DrivoAuthTokens.outlineBorder,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(26),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          const Text(
                            'Chưa có tài khoản? ',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: DrivoAuthTokens.bodyDark,
                            ),
                          ),
                          InkWell(
                            key: const Key('auth_goto_register_link'),
                            borderRadius: BorderRadius.circular(6),
                            onTap: _navigateToRegister,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 4,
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

class _AuthTabSwitch extends StatelessWidget {
  const _AuthTabSwitch({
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
        border: Border.all(color: DrivoAuthTokens.segmentedTrackBorder),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: InkWell(
              key: const Key('auth_tab_login'),
              borderRadius: BorderRadius.circular(19),
              onTap: onSelectLogin,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isLoginActive
                      ? DrivoAuthTokens.electricTeal
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(19),
                ),
                child: Text(
                  'Đăng nhập',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isLoginActive
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: isLoginActive
                        ? Colors.white
                        : DrivoAuthTokens.mutedGray,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              key: const Key('auth_tab_register'),
              borderRadius: BorderRadius.circular(19),
              onTap: onSelectRegister,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: !isLoginActive
                      ? DrivoAuthTokens.electricTeal
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(19),
                ),
                child: Text(
                  'Đăng ký',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: !isLoginActive
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: !isLoginActive
                        ? Colors.white
                        : DrivoAuthTokens.mutedGray,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
