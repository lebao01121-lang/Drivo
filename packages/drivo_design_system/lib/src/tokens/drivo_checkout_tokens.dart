import 'package:material_ui/material_ui.dart';

import 'drivo_auth_tokens.dart';
import 'drivo_detail_tokens.dart';
import 'drivo_home_tokens.dart';
import 'drivo_search_tokens.dart';

/// Bảng màu, dải chuyển sắc và helper Material 3 chuẩn hóa cho cụm màn hình
/// Đặt xe, Bảo đảm, Thanh toán TGTT, Hợp đồng điện tử (CA), Bảo hiểm chuyến,
/// Chính sách hủy và Đề xuất giá dài ngày (Cluster 1) của DRIVO.
///
/// Đồng bộ chặt chẽ với [DrivoAuthTokens], [DrivoHomeTokens],
/// [DrivoSearchTokens] và [DrivoDetailTokens].
abstract final class DrivoCheckoutTokens {
  /// Xanh cyan thương hiệu chính (điểm đầu CTA gradient, viền focus, bước hiện tại).
  static const Color electricTeal = DrivoAuthTokens.electricTeal;

  /// Xanh cyan đậm cho liên kết chữ, tiêu đề phụ nhấn mạnh và biểu tượng tương phản.
  static const Color electricTealDark = DrivoAuthTokens.electricTealDark;

  /// Xanh navy đậm cho tiêu đề màn hình, tiêu đề thẻ và điểm nhấn pháp lý.
  static const Color deepNavy = DrivoAuthTokens.deepNavy;

  /// Xanh ngọc sáng cho bước hoàn tất, con dấu xác thực và điểm cuối CTA gradient.
  static const Color emeraldGreen = DrivoAuthTokens.emeraldTrustBright;

  /// Xanh ngọc đậm cho văn bản và biểu tượng tin cậy trên nền xanh ngọc nhạt.
  static const Color emeraldDark = DrivoAuthTokens.emeraldTrust;

  /// Nền xanh ngọc rất dịu cho dải thông báo tin cậy TGTT / bảo hiểm / miễn cọc.
  static const Color emeraldSoftBg = DrivoDetailTokens.emeraldSoftBg;

  /// Viền mảnh xanh ngọc nhạt cho thẻ và dải thông báo tin cậy.
  static const Color emeraldSoftBorder = DrivoDetailTokens.emeraldSoftBorder;

  /// Nền xanh ngọc nhạt cho huy hiệu `FLAG_SECURE` và nhãn xác thực.
  static const Color emeraldBadgeBg = DrivoAuthTokens.emeraldBadgeBg;

  /// Nền xanh băng nhẹ cho chip đang chọn, ô biểu tượng tiêu đề và phương thức chọn.
  static const Color iceTintBg = DrivoHomeTokens.activeChipFill;

  /// Nền xanh dương băng nhạt cho dải thông tin trung lập và bảo hiểm MIC.
  static const Color infoBlueBg = DrivoSearchTokens.insuranceBadgeBg;

  /// Chữ xanh dương đậm tương phản cao trên nền [infoBlueBg].
  static const Color infoBlueText = DrivoSearchTokens.insuranceBadgeText;

  /// Nền vàng hổ phách dịu cho dải cảnh báo điều kiện và lưu ý quan trọng.
  static const Color warningAmberBg = DrivoDetailTokens.warningAmberBg;

  /// Viền vàng hổ phách cho dải cảnh báo.
  static const Color warningAmberBorder = DrivoDetailTokens.warningAmberBorder;

  /// Chữ nâu hổ phách đậm tương phản cao trên nền [warningAmberBg].
  static const Color warningAmberText = DrivoDetailTokens.warningAmberText;

  /// Đỏ cảnh báo cho lỗi xác thực, khấu trừ hủy chuyến và trạng thái bị khóa.
  static const Color dangerRed = Color(0xFFDC2626);

  /// Nền đỏ dịu cho dải thông báo lỗi và cảnh báo vi phạm quy tắc.
  static const Color dangerSoftBg = Color(0xFFFEF2F2);

  /// Viền đỏ nhạt cho dải thông báo lỗi.
  static const Color dangerSoftBorder = Color(0xFFFECACA);

  /// Trắng tinh khiết cho nền màn hình, bề mặt thẻ và văn bản nút CTA.
  static const Color surfaceWhite = DrivoAuthTokens.surfaceWhite;

  /// Nền xám rất sáng cho khối thông số phụ, hộp chi tiết và bề mặt thứ cấp.
  static const Color surfaceMuted = DrivoDetailTokens.chipSurface;

  /// Nền rãnh thanh chuyển đổi segmented (như bên hủy chuyến Khách thuê / Chủ xe).
  static const Color segmentedTrackBg = DrivoAuthTokens.segmentedTrackBg;

  /// Viền mảnh cho thẻ nội dung, đường phân cách và khung tóm tắt.
  static const Color cardBorder = DrivoAuthTokens.segmentedTrackBorder;

  /// Viền mảnh cho ô nhập liệu, chip chưa chọn và nút viền ngoài.
  static const Color outlineBorder = DrivoAuthTokens.outlineBorder;

  /// Xám tối cho nội dung văn bản chính và giá trị số liệu tài chính.
  static const Color bodyDark = DrivoAuthTokens.bodyDark;

  /// Xám đá cho phụ đề, nhãn floating-label và mô tả quy tắc nghiệp vụ.
  static const Color bodySlate = DrivoAuthTokens.bodySlate;

  /// Xám nhạt cho chú thích phụ, mã tham chiếu và văn bản gợi ý.
  static const Color mutedGray = DrivoAuthTokens.mutedGray;

  /// Dải chuyển sắc ngang (`#00A9C6 -> #10B981`) cho nút CTA chính dạng viên thuốc.
  static const LinearGradient ctaGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: <Color>[Color(0xFF00A9C6), Color(0xFF10B981)],
  );

  /// Dải chuyển sắc dọc xanh băng -> trắng (`#E4F5F8 -> #FFFFFF`) cho vùng đầu trang.
  static const LinearGradient iceHeaderGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[Color(0xFFE4F5F8), Color(0xFFFFFFFF)],
  );

  /// Tạo [InputDecoration] chuẩn Material 3 cho các biểu mẫu Cluster 1
  /// (đề xuất giá dài ngày, mã OTP ký hợp đồng điện tử, lý do hủy chuyến) với
  /// floating label luôn nổi, bo góc `10dp`, viền thường `#CBD5E1` (`1.0dp`),
  /// viền focus `#00A9C6` (`1.6dp`) và lề ngang `16dp`.
  static InputDecoration floatingInputDecoration({
    required String labelText,
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    String? helperText,
    String? errorText,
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
      borderSide: const BorderSide(color: dangerRed, width: 1.2),
    );
    final OutlineInputBorder focusedErrorBorder = OutlineInputBorder(
      borderRadius: radius,
      borderSide: const BorderSide(color: dangerRed, width: 1.6),
    );
    final OutlineInputBorder disabledBorder = OutlineInputBorder(
      borderRadius: radius,
      borderSide: const BorderSide(color: cardBorder, width: 1.0),
    );

    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      helperText: helperText,
      errorText: errorText,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      prefixIconConstraints: prefixIconConstraints,
      suffixIconConstraints: suffixIconConstraints,
      filled: true,
      fillColor: surfaceWhite,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
            color: dangerRed,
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
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
      ),
      helperStyle: const TextStyle(
        color: mutedGray,
        fontSize: 12,
        fontWeight: FontWeight.w400,
      ),
      errorStyle: const TextStyle(
        color: dangerRed,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      border: normalBorder,
      enabledBorder: normalBorder,
      focusedBorder: focusedBorder,
      errorBorder: errorBorder,
      focusedErrorBorder: focusedErrorBorder,
      disabledBorder: disabledBorder,
    );
  }
}
