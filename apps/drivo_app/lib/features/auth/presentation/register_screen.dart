import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/register_controller.dart';
import 'widgets/granular_consent_bottom_sheet.dart';
import 'widgets/otp_six_box_input.dart';
import 'widgets/vietnam_phone_input_formatter.dart';

/// Màn hình ĐĂNG KÝ tài khoản DRIVO (`/auth/register`):
/// - Thanh tiêu đề phẳng `52dp` (`Tạo tài khoản DRIVO`) + nút quay lại `/auth/login`.
/// - Dải tín nhiệm eKYC xanh ngọc (`Định danh eKYC 3 phút • Nhận đặc quyền Zero Cọc`).
/// - Chip chọn vai trò kép (`Khách thuê xe` mặc định vs `Chủ xe / Đối tác`).
/// - Ô Họ và tên, SĐT tích hợp nút `Gửi OTP`, cụm 6 ô OTP độc lập + đếm ngược 60s.
/// - Ô Tạo mật khẩu ẩn/hiện, checkbox điều khoản mở BottomSheet đồng ý tách lớp Luật 91/2025.
/// - Nút CTA `ĐĂNG KÝ & ĐỊNH DANH eKYC` và chân trang neo đáy bằng `SliverFillRemaining`.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  @override
  void dispose() {
    _fullNameController.dispose();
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

  Future<void> _onSendOtp() async {
    await ref
        .read(registerControllerProvider.notifier)
        .sendOtp(_phoneController.text);
  }

  Future<void> _onSubmitRegistration() async {
    final nextRoute = await ref
        .read(registerControllerProvider.notifier)
        .submitRegistration(
          fullName: _fullNameController.text,
          rawPhone: _phoneController.text,
          password: _passwordController.text,
        );
    if (nextRoute != null && mounted) {
      final router = GoRouter.maybeOf(context);
      router?.go(nextRoute);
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
              _RegisterTopBar(onBack: _navigateToLogin),
              Expanded(
                child: CustomScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: <Widget>[
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            const SizedBox(height: 12),
                            const _EkycTrustBadge(),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              children: <Widget>[
                                _DualRoleChip(
                                  chipKey: const Key(
                                    'register_role_renter_chip',
                                  ),
                                  label: 'Khách thuê xe',
                                  selected:
                                      state.selectedRole == UserRole.renter,
                                  onTap: () =>
                                      controller.selectRole(UserRole.renter),
                                ),
                                _DualRoleChip(
                                  chipKey: const Key(
                                    'register_role_owner_chip',
                                  ),
                                  label: 'Chủ xe / Đối tác',
                                  selected:
                                      state.selectedRole == UserRole.owner,
                                  onTap: () =>
                                      controller.selectRole(UserRole.owner),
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
                                fontWeight: FontWeight.w400,
                                color: DrivoAuthTokens.deepNavy,
                              ),
                              decoration: DrivoAuthTokens.authInputDecoration(
                                labelText: 'Họ và tên (Theo CCCD / GPLX)',
                                hintText: 'Nguyễn Văn Duy',
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              key: const Key('register_phone_input'),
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
                                suffixIconConstraints: const BoxConstraints(
                                  minHeight: 34,
                                  minWidth: 0,
                                ),
                                suffixIcon: Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: SizedBox(
                                    height: 34,
                                    child: FilledButton(
                                      key: const Key('register_send_otp_btn'),
                                      onPressed:
                                          state.isLoading ||
                                              state.isCountdownActive
                                          ? null
                                          : () => unawaited(_onSendOtp()),
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            DrivoAuthTokens.electricTeal,
                                        foregroundColor:
                                            DrivoAuthTokens.surfaceWhite,
                                        disabledBackgroundColor: DrivoAuthTokens
                                            .electricTeal
                                            .withValues(alpha: 0.45),
                                        disabledForegroundColor:
                                            DrivoAuthTokens.surfaceWhite,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                        ),
                                        textStyle: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      child: const Text('Gửi OTP'),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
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
                              key: const Key('register_otp_input'),
                              boxKeyPrefix: 'register_otp_box',
                              initialValue: state.otpCode,
                              enabled: !state.isLoading,
                              onChanged: controller.updateOtpCode,
                            ),
                            const SizedBox(height: 8),
                            _OtpCountdownCaption(
                              state: state,
                              onResend: () => unawaited(_onSendOtp()),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              key: const Key('register_password_input'),
                              controller: _passwordController,
                              obscureText: state.obscurePassword,
                              obscuringCharacter: '•',
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) =>
                                  unawaited(_onSubmitRegistration()),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 1.0,
                                color: DrivoAuthTokens.deepNavy,
                              ),
                              decoration: DrivoAuthTokens.authInputDecoration(
                                labelText: 'Tạo mật khẩu',
                                hintText: '••••••••••',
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
                                    size: 22,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            _TermsConsentRow(
                              accepted: state.termsAccepted,
                              onToggleAccepted: () => controller
                                  .setTermsAccepted(!state.termsAccepted),
                              onOpenConsentSheet: () => unawaited(
                                showGranularConsentBottomSheet(context),
                              ),
                            ),
                            if (state.errorMessage != null) ...<Widget>[
                              const SizedBox(height: 10),
                              Text(
                                state.errorMessage!,
                                key: const Key('register_error_text'),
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
                                key: const Key('register_info_text'),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: DrivoAuthTokens.emeraldTrust,
                                ),
                              ),
                            ],
                            const Spacer(),
                            const SizedBox(height: 18),
                            SizedBox(
                              height: 52,
                              width: double.infinity,
                              child: FilledButton(
                                key: const Key('register_submit_btn'),
                                style: DrivoAuthTokens.primaryPillButtonStyle(
                                  minHeight: 52,
                                ),
                                onPressed: state.isLoading
                                    ? null
                                    : () => unawaited(_onSubmitRegistration()),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Flexible(
                                      child: Text(
                                        state.isLoading
                                            ? 'ĐANG KHỞI TẠO...'
                                            : 'ĐĂNG KÝ & ĐỊNH DANH eKYC',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (!state.isLoading) ...<Widget>[
                                      const SizedBox(width: 8),
                                      const Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 18,
                                        color: DrivoAuthTokens.surfaceWhite,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  const Text(
                                    'Đã có tài khoản? ',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w400,
                                      color: DrivoAuthTokens.bodyDark,
                                    ),
                                  ),
                                  InkWell(
                                    key: const Key('register_goto_login_link'),
                                    borderRadius: BorderRadius.circular(6),
                                    onTap: _navigateToLogin,
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 2,
                                        vertical: 4,
                                      ),
                                      child: Text(
                                        'Đăng nhập',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color:
                                              DrivoAuthTokens.electricTealDark,
                                        ),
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

class _RegisterTopBar extends StatelessWidget {
  const _RegisterTopBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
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
              onPressed: onBack,
              icon: const Icon(
                Icons.chevron_left_rounded,
                size: 26,
                color: DrivoAuthTokens.deepNavy,
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 52),
            child: Text(
              'Tạo tài khoản DRIVO',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: DrivoAuthTokens.deepNavy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EkycTrustBadge extends StatelessWidget {
  const _EkycTrustBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('register_ekyc_trust_badge'),
      constraints: const BoxConstraints(minHeight: 38),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: DrivoAuthTokens.emeraldBadgeBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(
            Icons.verified_user_rounded,
            size: 17,
            color: DrivoAuthTokens.emeraldTrustBright,
          ),
          SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                'Định danh eKYC 3 phút • Nhận đặc quyền Zero Cọc',
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: DrivoAuthTokens.emeraldTrust,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DualRoleChip extends StatelessWidget {
  const _DualRoleChip({
    required this.chipKey,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key chipKey;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        key: chipKey,
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected
                ? DrivoAuthTokens.electricTeal
                : DrivoAuthTokens.surfaceWhite,
            borderRadius: BorderRadius.circular(18),
            border: selected
                ? null
                : Border.all(color: DrivoAuthTokens.outlineBorder, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (selected) ...<Widget>[
                const Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: DrivoAuthTokens.surfaceWhite,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? DrivoAuthTokens.surfaceWhite
                      : DrivoAuthTokens.bodyDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OtpCountdownCaption extends StatelessWidget {
  const _OtpCountdownCaption({required this.state, required this.onResend});

  final RegisterFlowState state;
  final VoidCallback onResend;

  @override
  Widget build(BuildContext context) {
    if (state.isCountdownActive) {
      return Text(
        'Gửi lại sau ${state.otpResendSeconds}s',
        key: const Key('register_otp_countdown_text'),
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w400,
          color: DrivoAuthTokens.mutedGray,
        ),
      );
    }
    if (state.canResendOtp) {
      return Align(
        alignment: Alignment.centerLeft,
        child: InkWell(
          key: const Key('register_otp_resend_link'),
          borderRadius: BorderRadius.circular(4),
          onTap: state.isLoading ? null : onResend,
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 2),
            child: Text(
              'Gửi lại mã OTP',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: DrivoAuthTokens.electricTealDark,
              ),
            ),
          ),
        ),
      );
    }
    return const Text(
      'Nhấn Gửi OTP để nhận mã xác thực 6 chữ số',
      key: Key('register_otp_countdown_text'),
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        color: DrivoAuthTokens.mutedGray,
      ),
    );
  }
}

class _TermsConsentRow extends StatelessWidget {
  const _TermsConsentRow({
    required this.accepted,
    required this.onToggleAccepted,
    required this.onOpenConsentSheet,
  });

  final bool accepted;
  final VoidCallback onToggleAccepted;
  final VoidCallback onOpenConsentSheet;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Semantics(
            checked: accepted,
            child: InkWell(
              key: const Key('register_terms_checkbox'),
              borderRadius: BorderRadius.circular(4),
              onTap: onToggleAccepted,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: accepted
                      ? DrivoAuthTokens.electricTeal
                      : DrivoAuthTokens.surfaceWhite,
                  borderRadius: BorderRadius.circular(4),
                  border: accepted
                      ? null
                      : Border.all(
                          color: DrivoAuthTokens.otpBorder,
                          width: 1.5,
                        ),
                ),
                child: accepted
                    ? const Icon(
                        Icons.check_rounded,
                        size: 15,
                        color: DrivoAuthTokens.surfaceWhite,
                      )
                    : null,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w400,
                color: DrivoAuthTokens.bodyTerms,
              ),
              children: <InlineSpan>[
                const TextSpan(text: 'Tôi đồng ý với '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: GestureDetector(
                    key: const Key('register_terms_link'),
                    onTap: onOpenConsentSheet,
                    child: const Text(
                      'Điều khoản & Chính sách bảo mật',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: DrivoAuthTokens.electricTealDark,
                      ),
                    ),
                  ),
                ),
                const TextSpan(text: ' của DRIVO'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
