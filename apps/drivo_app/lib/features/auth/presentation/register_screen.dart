import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/register_controller.dart';

enum _RegisterRoleOption { renter, owner, both }

/// Màn hình ĐĂNG KÝ tài khoản tối giản, lưu trực tiếp trên Supabase Auth & `public.profiles`.
/// Người dùng chọn vai trò ngay lúc đăng ký: Khách thuê / Chủ xe / Cả hai.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  _RegisterRoleOption _roleOption = _RegisterRoleOption.both;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _navigateToLogin() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/auth/login');
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  List<UserRole> _selectedRoles() => switch (_roleOption) {
    _RegisterRoleOption.renter => const <UserRole>[UserRole.renter],
    _RegisterRoleOption.owner => const <UserRole>[UserRole.owner],
    _RegisterRoleOption.both => const <UserRole>[
      UserRole.renter,
      UserRole.owner,
    ],
  };

  Future<void> _onSubmit() async {
    final nextRoute = await ref
        .read(registerControllerProvider.notifier)
        .submitSupabaseRegistration(
          fullName: _fullNameController.text,
          email: _emailController.text,
          phone: _phoneController.text,
          password: _passwordController.text,
          selectedRoles: _selectedRoles(),
        );
    if (nextRoute != null && mounted) {
      GoRouter.maybeOf(context)?.go(nextRoute);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(registerControllerProvider);
    final controller = ref.read(registerControllerProvider.notifier);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoAuthTokens.surfaceWhite,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              Container(
                height: 54,
                decoration: const BoxDecoration(
                  color: DrivoAuthTokens.surfaceWhite,
                  border: Border(
                    bottom: BorderSide(
                      color: DrivoAuthTokens.segmentedTrackBorder,
                      width: 0.8,
                    ),
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        key: const Key('register_back_btn'),
                        tooltip: 'Quay lại Đăng nhập',
                        onPressed: _navigateToLogin,
                        icon: const Icon(
                          Icons.chevron_left_rounded,
                          size: 26,
                          color: DrivoAuthTokens.deepNavy,
                        ),
                      ),
                    ),
                    const Text(
                      'Tạo tài khoản DRIVO',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: DrivoAuthTokens.deepNavy,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CustomScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: <Widget>[
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            const Text(
                              'Chọn vai trò sử dụng',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: DrivoAuthTokens.deepNavy,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: _RoleOptionCard(
                                    cardKey: const Key(
                                      'register_role_renter_chip',
                                    ),
                                    icon: Icons.directions_car_outlined,
                                    title: 'Khách thuê',
                                    subtitle: 'Tìm & đặt xe',
                                    selected:
                                        _roleOption ==
                                        _RegisterRoleOption.renter,
                                    onTap: () {
                                      setState(() {
                                        _roleOption =
                                            _RegisterRoleOption.renter;
                                      });
                                      controller.selectRole(UserRole.renter);
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _RoleOptionCard(
                                    cardKey: const Key(
                                      'register_role_owner_chip',
                                    ),
                                    icon: Icons.key_rounded,
                                    title: 'Chủ xe',
                                    subtitle: 'Duyệt đơn thuê',
                                    selected:
                                        _roleOption ==
                                        _RegisterRoleOption.owner,
                                    onTap: () {
                                      setState(() {
                                        _roleOption = _RegisterRoleOption.owner;
                                      });
                                      controller.selectRole(UserRole.owner);
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _RoleOptionCard(
                                    cardKey: const Key(
                                      'register_role_both_chip',
                                    ),
                                    icon: Icons.swap_horiz_rounded,
                                    title: 'Cả hai',
                                    subtitle: 'Đổi vai nhanh',
                                    selected:
                                        _roleOption == _RegisterRoleOption.both,
                                    onTap: () {
                                      setState(() {
                                        _roleOption = _RegisterRoleOption.both;
                                      });
                                      controller.selectRole(UserRole.renter);
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            TextFormField(
                              key: const Key('register_fullname_input'),
                              controller: _fullNameController,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              style: const TextStyle(
                                fontSize: 15,
                                color: DrivoAuthTokens.deepNavy,
                              ),
                              decoration: DrivoAuthTokens.authInputDecoration(
                                labelText: 'Họ và tên',
                                hintText: 'Nguyễn Văn Duy',
                                prefixIcon: const Icon(
                                  Icons.person_outline_rounded,
                                  color: DrivoAuthTokens.bodySlate,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              key: const Key('register_email_input'),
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
                            const SizedBox(height: 14),
                            TextFormField(
                              key: const Key('register_phone_input'),
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              style: const TextStyle(
                                fontSize: 15,
                                color: DrivoAuthTokens.deepNavy,
                              ),
                              decoration: DrivoAuthTokens.authInputDecoration(
                                labelText: 'Số điện thoại (tùy chọn)',
                                hintText: '0909 123 456',
                                prefixIcon: const Icon(
                                  Icons.phone_outlined,
                                  color: DrivoAuthTokens.bodySlate,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              key: const Key('register_password_input'),
                              controller: _passwordController,
                              obscureText: state.obscurePassword,
                              obscuringCharacter: '•',
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => unawaited(_onSubmit()),
                              style: const TextStyle(
                                fontSize: 15,
                                color: DrivoAuthTokens.deepNavy,
                              ),
                              decoration: DrivoAuthTokens.authInputDecoration(
                                labelText: 'Mật khẩu (tối thiểu 6 ký tự)',
                                hintText: '••••••••',
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                  color: DrivoAuthTokens.bodySlate,
                                ),
                                suffixIcon: IconButton(
                                  key: const Key(
                                    'register_password_visibility_toggle',
                                  ),
                                  tooltip: state.obscurePassword
                                      ? 'Hiện mật khẩu'
                                      : 'Ẩn mật khẩu',
                                  onPressed:
                                      controller.togglePasswordVisibility,
                                  icon: Icon(
                                    state.obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: DrivoAuthTokens.bodySlate,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            InkWell(
                              key: const Key('register_terms_checkbox'),
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => controller.setTermsAccepted(
                                !state.termsAccepted,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Checkbox(
                                      value: state.termsAccepted,
                                      activeColor: DrivoAuthTokens.electricTeal,
                                      onChanged: (val) => controller
                                          .setTermsAccepted(val ?? false),
                                    ),
                                    const Expanded(
                                      child: Text(
                                        'Tôi đồng ý với Điều khoản & Chính sách bảo mật của DRIVO.',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: DrivoAuthTokens.bodyTerms,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (state.errorMessage != null) ...<Widget>[
                              const SizedBox(height: 10),
                              Container(
                                key: const Key('register_error_text'),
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
                            const Spacer(),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 52,
                              child: FilledButton(
                                key: const Key('register_submit_btn'),
                                style: DrivoAuthTokens.primaryPillButtonStyle(
                                  minHeight: 52,
                                ),
                                onPressed: state.isLoading
                                    ? null
                                    : () => unawaited(_onSubmit()),
                                child: state.isLoading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text('TẠO TÀI KHOẢN'),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                const Text(
                                  'Đã có tài khoản? ',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: DrivoAuthTokens.bodyDark,
                                  ),
                                ),
                                InkWell(
                                  key: const Key('register_goto_login_link'),
                                  borderRadius: BorderRadius.circular(6),
                                  onTap: _navigateToLogin,
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 4,
                                    ),
                                    child: Text(
                                      'Đăng nhập',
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
      ),
    );
  }
}

class _RoleOptionCard extends StatelessWidget {
  const _RoleOptionCard({
    required this.cardKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final Key cardKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: cardKey,
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? DrivoAuthTokens.electricTeal.withValues(alpha: 0.1)
              : DrivoAuthTokens.surfaceWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? DrivoAuthTokens.electricTeal
                : DrivoAuthTokens.outlineBorder,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          children: <Widget>[
            Icon(
              icon,
              size: 22,
              color: selected
                  ? DrivoAuthTokens.electricTealDark
                  : DrivoAuthTokens.bodySlate,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected
                    ? DrivoAuthTokens.electricTealDark
                    : DrivoAuthTokens.deepNavy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                color: DrivoAuthTokens.mutedGray,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
