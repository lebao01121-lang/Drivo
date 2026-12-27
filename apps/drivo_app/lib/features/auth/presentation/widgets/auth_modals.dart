import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/auth_notifier.dart';
import 'vietnam_phone_input_formatter.dart';

/// Hộp thoại Quên mật khẩu gửi mã OTP khôi phục qua số điện thoại Việt Nam.
Future<void> showForgotPasswordSheet(
  BuildContext context, {
  String initialPhone = '',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: DrivoAuthTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => _ForgotPasswordSheet(initialPhone: initialPhone),
  );
}

class _ForgotPasswordSheet extends ConsumerStatefulWidget {
  const _ForgotPasswordSheet({required this.initialPhone});

  final String initialPhone;

  @override
  ConsumerState<_ForgotPasswordSheet> createState() =>
      _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends ConsumerState<_ForgotPasswordSheet> {
  late final TextEditingController _phoneController;
  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController(text: widget.initialPhone);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _onSubmit() async {
    final notifier = ref.read(authNotifierProvider.notifier);
    final ok = await notifier.requestPasswordReset(_phoneController.text);
    if (!mounted) {
      return;
    }
    final flowState = ref.read(authNotifierProvider);
    setState(() {
      _isError = !ok;
      _statusMessage = ok ? flowState.infoMessage : flowState.errorMessage;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(
      authNotifierProvider.select((state) => state.isLoading),
    );
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: DrivoAuthTokens.outlineBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Khôi phục mật khẩu DRIVO',
              key: Key('forgot_password_sheet_title'),
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: DrivoAuthTokens.deepNavy,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Nhập số điện thoại đã đăng ký để nhận mã OTP 6 chữ số đặt lại mật khẩu.',
              style: TextStyle(fontSize: 13, color: DrivoAuthTokens.bodySlate),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('forgot_password_phone_input'),
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              inputFormatters: const <TextInputFormatter>[
                VietnamPhoneInputFormatter(),
              ],
              style: const TextStyle(
                fontSize: 15,
                color: DrivoAuthTokens.deepNavy,
              ),
              decoration: DrivoAuthTokens.authInputDecoration(
                labelText: 'Số điện thoại',
                hintText: '0909 123 456',
              ),
            ),
            if (_statusMessage != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _statusMessage!,
                key: const Key('forgot_password_status_text'),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _isError
                      ? const Color(0xFFDC2626)
                      : DrivoAuthTokens.emeraldTrust,
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              height: 48,
              child: FilledButton(
                key: const Key('forgot_password_submit_btn'),
                style: DrivoAuthTokens.primaryPillButtonStyle(minHeight: 48),
                onPressed: isLoading ? null : () => unawaited(_onSubmit()),
                child: const Text('GỬI MÃ KHÔI PHỤC'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
