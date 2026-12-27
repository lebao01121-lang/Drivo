import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Cụm 6 ô nhập mã xác thực OTP độc lập theo chuẩn Material 3:
/// - Tự động nhảy sang ô kế tiếp khi gõ 1 chữ số.
/// - Nhấn Backspace trên ô trống lùi về và xóa ô trước đó.
/// - Hỗ trợ dán trực tiếp chuỗi 6 chữ số (VD: `482915`) phân bổ đều vào 6 ô.
/// - Tự co giãn đều bằng [Expanded] + khoảng cách `8dp`, không bao giờ tràn ngang.
class OtpSixBoxInput extends StatefulWidget {
  const OtpSixBoxInput({
    required this.onChanged,
    super.key,
    this.initialValue = '',
    this.boxKeyPrefix = 'otp_box',
    this.onCompleted,
    this.enabled = true,
  });

  final String initialValue;
  final String boxKeyPrefix;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onCompleted;
  final bool enabled;

  @override
  State<OtpSixBoxInput> createState() => _OtpSixBoxInputState();
}

class _OtpSixBoxInputState extends State<OtpSixBoxInput> {
  static const int _boxCount = 6;

  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _focusNodes;
  bool _isUpdatingProgrammatically = false;

  @override
  void initState() {
    super.initState();
    final initialDigits = widget.initialValue.replaceAll(RegExp(r'\D'), '');
    _controllers = List<TextEditingController>.generate(_boxCount, (index) {
      final char = index < initialDigits.length ? initialDigits[index] : '';
      return TextEditingController(text: char);
    });
    _focusNodes = List<FocusNode>.generate(_boxCount, (index) {
      final node = FocusNode(
        debugLabel: '${widget.boxKeyPrefix}_focus_$index',
        onKeyEvent: (focusNode, event) => _handleKeyEvent(index, event),
      );
      node.addListener(_onFocusChanged);
      return node;
    });
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node
        ..removeListener(_onFocusChanged)
        ..dispose();
    }
    super.dispose();
  }

  void _onFocusChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  KeyEventResult _handleKeyEvent(int index, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      if (_controllers[index].text.isEmpty && index > 0) {
        _isUpdatingProgrammatically = true;
        _controllers[index - 1].clear();
        _isUpdatingProgrammatically = false;
        _focusNodes[index - 1].requestFocus();
        _notifyCombinedCode();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  String get _combinedCode => _controllers.map((c) => c.text).join();

  void _notifyCombinedCode() {
    final code = _combinedCode;
    widget.onChanged(code);
    if (code.length == _boxCount) {
      widget.onCompleted?.call(code);
    }
  }

  void _onBoxChanged(int index, String rawValue) {
    if (_isUpdatingProgrammatically) {
      return;
    }
    final digits = rawValue.replaceAll(RegExp(r'\D'), '');

    // Hỗ trợ dán đồng loạt nhiều chữ số (VD: dán mã 6 số "482915").
    if (digits.length > 1) {
      _isUpdatingProgrammatically = true;
      final startIndex = digits.length >= _boxCount ? 0 : index;
      for (var i = 0; i < digits.length && (startIndex + i) < _boxCount; i++) {
        _controllers[startIndex + i].text = digits[i];
        _controllers[startIndex + i].selection = const TextSelection.collapsed(
          offset: 1,
        );
      }
      _isUpdatingProgrammatically = false;

      final targetFocus = (startIndex + digits.length).clamp(0, _boxCount - 1);
      if (startIndex + digits.length >= _boxCount) {
        _focusNodes[_boxCount - 1].requestFocus();
      } else {
        _focusNodes[targetFocus].requestFocus();
      }
      _notifyCombinedCode();
      return;
    }

    if (digits.isEmpty) {
      _isUpdatingProgrammatically = true;
      _controllers[index].clear();
      _isUpdatingProgrammatically = false;
      _notifyCombinedCode();
      if (index > 0) {
        _focusNodes[index - 1].requestFocus();
      }
      return;
    }

    // Nhập đúng 1 chữ số -> chuẩn hóa lại ô hiện tại và nhảy sang ô kế tiếp.
    final singleDigit = digits.substring(digits.length - 1);
    if (_controllers[index].text != singleDigit) {
      _isUpdatingProgrammatically = true;
      _controllers[index].text = singleDigit;
      _controllers[index].selection = const TextSelection.collapsed(offset: 1);
      _isUpdatingProgrammatically = false;
    }

    if (index + 1 < _boxCount) {
      _focusNodes[index + 1].requestFocus();
    } else {
      _focusNodes[index].unfocus();
    }
    _notifyCombinedCode();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List<Widget>.generate(_boxCount, (index) {
        final isFocused = _focusNodes[index].hasFocus;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index == _boxCount - 1 ? 0 : 8),
            child: SizedBox(
              height: 50,
              child: TextField(
                key: Key('${widget.boxKeyPrefix}_$index'),
                controller: _controllers[index],
                focusNode: _focusNodes[index],
                enabled: widget.enabled,
                keyboardType: TextInputType.number,
                textInputAction: index == _boxCount - 1
                    ? TextInputAction.done
                    : TextInputAction.next,
                textAlign: TextAlign.center,
                textAlignVertical: TextAlignVertical.center,
                cursorColor: DrivoAuthTokens.electricTeal,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: DrivoAuthTokens.deepNavy,
                ),
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(_boxCount),
                ],
                decoration: InputDecoration(
                  counterText: '',
                  filled: true,
                  fillColor: DrivoAuthTokens.surfaceWhite,
                  contentPadding: EdgeInsets.zero,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(
                      color: isFocused
                          ? DrivoAuthTokens.electricTeal
                          : DrivoAuthTokens.otpBorder,
                      width: isFocused ? 1.8 : 1.2,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                      color: DrivoAuthTokens.electricTeal,
                      width: 1.8,
                    ),
                  ),
                  disabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                      color: DrivoAuthTokens.outlineBorder,
                      width: 1.0,
                    ),
                  ),
                ),
                onChanged: (value) => _onBoxChanged(index, value),
              ),
            ),
          ),
        );
      }),
    );
  }
}
