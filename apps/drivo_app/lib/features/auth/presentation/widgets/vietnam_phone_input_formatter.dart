import 'package:flutter/services.dart';

import '../../domain/auth_entities.dart';

/// Định dạng số điện thoại Việt Nam theo nhóm `xxxx xxx xxx` (VD: `0909 123 456`)
/// và giữ đúng vị trí con trỏ khi gõ hoặc xóa.
final class VietnamPhoneInputFormatter extends TextInputFormatter {
  const VietnamPhoneInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final formatted = AuthUseCases.formatVietnamPhoneDisplay(newValue.text);

    // Đếm số chữ số nằm trước con trỏ ở chuỗi mới để ánh xạ sang vị trí mới sau khi định dạng.
    final selectionEnd = newValue.selection.end.clamp(0, newValue.text.length);
    final digitsBeforeCursor = newValue.text
        .substring(0, selectionEnd)
        .replaceAll(RegExp(r'\D'), '')
        .length;

    var cursorOffset = 0;
    var seenDigits = 0;
    while (cursorOffset < formatted.length && seenDigits < digitsBeforeCursor) {
      final char = formatted[cursorOffset];
      if (char != ' ') {
        seenDigits++;
      }
      cursorOffset++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursorOffset),
    );
  }
}
