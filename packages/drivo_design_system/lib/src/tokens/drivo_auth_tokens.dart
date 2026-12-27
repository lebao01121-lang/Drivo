import 'package:material_ui/material_ui.dart';

/// Bảng màu chuẩn hóa và các helper Material 3 cho cụm màn hình Xác thực
/// (Đăng nhập `/auth/login` và Đăng ký `/auth/register`) của DRIVO.
abstract final class DrivoAuthTokens {
  /// Xanh cyan thương hiệu chính (nút CTA, tab đang chọn, đường viền focus).
  static const Color electricTeal = Color(0xFF00A9C6);

  /// Xanh cyan đậm cho liên kết chữ, trạng thái nhấn và điểm nhấn tương phản.
  static const Color electricTealDark = Color(0xFF008BA3);

  /// Xanh navy đậm cho tiêu đề, nhãn logo DRIVO và vòng vô lăng.
  static const Color deepNavy = Color(0xFF0F2336);

  /// Xám đá cho phụ đề, nhãn floating-label mặc định và mô tả phụ.
  static const Color bodySlate = Color(0xFF475569);

  /// Xám nhạt cho placeholder, tab chưa chọn và bộ đếm thời gian OTP.
  static const Color mutedGray = Color(0xFF64748B);

  /// Xám tối cho nội dung chính, chip vai trò chưa chọn và chân trang.
  static const Color bodyDark = Color(0xFF1E293B);

  /// Xám đậm vừa cho dòng điều khoản & chính sách bảo mật.
  static const Color bodyTerms = Color(0xFF334155);

  /// Viền xám mảnh cho ô nhập liệu, nút đăng nhập mạng xã hội và chip.
  static const Color outlineBorder = Color(0xFFCBD5E1);

  /// Viền sắc nét hơn cho 6 ô nhập mã xác thực OTP.
  static const Color otpBorder = Color(0xFF94A3B8);

  /// Nền rãnh thanh chuyển đổi segmented (Đăng nhập / Đăng ký).
  static const Color segmentedTrackBg = Color(0xFFF4F7F9);

  /// Viền mảnh cho thanh chuyển đổi segmented.
  static const Color segmentedTrackBorder = Color(0xFFE2E8F0);

  /// Nền xanh ngọc nhạt cho dải tín nhiệm eKYC.
  static const Color emeraldBadgeBg = Color(0xFFE6F6F0);

  /// Xanh ngọc đậm cho chữ trên dải tín nhiệm eKYC.
  static const Color emeraldTrust = Color(0xFF059669);

  /// Xanh ngọc sáng cho biểu tượng khiên xác thực eKYC.
  static const Color emeraldTrustBright = Color(0xFF10B981);

  /// Xanh băng nhạt đỉnh màn hình cho nền hero Đăng nhập.
  static const Color iceHeaderTop = Color(0xFFE4F5F8);

  /// Trắng tinh khiết cho bề mặt form và nền màn hình chính.
  static const Color surfaceWhite = Color(0xFFFFFFFF);

  /// Màu viền lỗi chuẩn thống nhất với hệ thống thiết kế Drivo.
  static const Color _errorRed = Color(0xFFDC2626);

  /// Dải chuyển sắc dọc xanh băng -> trắng cho phần hero màn hình Đăng nhập.
  static const LinearGradient iceHeaderGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[Color(0xFFE4F5F8), Color(0xFFF3FBFD), Color(0xFFFFFFFF)],
  );

  /// Tạo [InputDecoration] chuẩn Material 3 với floating label luôn nổi trên viền,
  /// bo góc `10dp`, viền thường `#CBD5E1` (`1.0dp`), viền focus `#00A9C6` (`1.6dp`)
  /// và chiều cao tổng ~`54dp`.
  static InputDecoration authInputDecoration({
    required String labelText,
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    BoxConstraints? prefixIconConstraints,
    BoxConstraints? suffixIconConstraints,
  }) {
    final BorderRadius radius = BorderRadius.circular(10);
    final OutlineInputBorder normalBorder = OutlineInputBorder(
      borderRadius: radius,
      borderSide: const BorderSide(color: outlineBorder, width: 1.0),
    );
    final OutlineInputBorder focusedBorder = OutlineInputBorder(
      borderRadius: radius,
      borderSide: const BorderSide(color: electricTeal, width: 1.6),
    );
    final OutlineInputBorder errorBorder = OutlineInputBorder(
      borderRadius: radius,
      borderSide: const BorderSide(color: _errorRed, width: 1.2),
    );
    final OutlineInputBorder focusedErrorBorder = OutlineInputBorder(
      borderRadius: radius,
      borderSide: const BorderSide(color: _errorRed, width: 1.6),
    );
    final OutlineInputBorder disabledBorder = OutlineInputBorder(
      borderRadius: radius,
      borderSide: const BorderSide(color: segmentedTrackBorder, width: 1.0),
    );

    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      prefixIconConstraints: prefixIconConstraints,
      suffixIconConstraints: suffixIconConstraints,
      filled: true,
      fillColor: surfaceWhite,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      labelStyle: const TextStyle(
        color: bodySlate,
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
      ),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith((
        Set<WidgetState> states,
      ) {
        if (states.contains(WidgetState.error)) {
          return const TextStyle(
            color: _errorRed,
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          );
        }
        if (states.contains(WidgetState.focused)) {
          return const TextStyle(
            color: electricTeal,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          );
        }
        return const TextStyle(
          color: bodySlate,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        );
      }),
      hintStyle: const TextStyle(
        color: mutedGray,
        fontSize: 15,
        fontWeight: FontWeight.w400,
      ),
      border: normalBorder,
      enabledBorder: normalBorder,
      focusedBorder: focusedBorder,
      errorBorder: errorBorder,
      focusedErrorBorder: focusedErrorBorder,
      disabledBorder: disabledBorder,
    );
  }

  /// Kiểu nút chính dạng viên thuốc (`StadiumBorder`), nền phẳng `#00A9C6`,
  /// `elevation: 0`, chữ trắng đậm `15sp`.
  static ButtonStyle primaryPillButtonStyle({double minHeight = 50}) {
    return FilledButton.styleFrom(
      backgroundColor: electricTeal,
      foregroundColor: surfaceWhite,
      disabledBackgroundColor: electricTeal.withValues(alpha: 0.45),
      disabledForegroundColor: surfaceWhite,
      elevation: 0,
      shadowColor: Colors.transparent,
      minimumSize: Size(0, minHeight),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      shape: const StadiumBorder(),
      textStyle: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.3,
      ),
    ).copyWith(
      overlayColor: WidgetStateProperty.resolveWith<Color?>((
        Set<WidgetState> states,
      ) {
        if (states.contains(WidgetState.pressed)) {
          return electricTealDark.withValues(alpha: 0.22);
        }
        return null;
      }),
    );
  }
}
