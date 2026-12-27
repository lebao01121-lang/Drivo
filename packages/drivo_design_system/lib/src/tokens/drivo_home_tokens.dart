import 'package:material_ui/material_ui.dart';

import 'drivo_auth_tokens.dart';

/// Bảng màu và dải chuyển sắc chuẩn hóa Material 3 cho màn hình Trang chủ
/// Khách thuê (`/r/explore`) và thanh điều hướng 5 tab của DRIVO, đồng bộ chặt
/// chẽ với [DrivoAuthTokens].
abstract final class DrivoHomeTokens {
  /// Xanh cyan thương hiệu chính (nút TÌM XE NGAY, viền chip đang chọn, liên kết).
  static const Color electricTeal = DrivoAuthTokens.electricTeal;

  /// Xanh cyan đậm cho liên kết chữ ("Xem tất cả ->") và điểm nhấn tương phản.
  static const Color electricTealDark = DrivoAuthTokens.electricTealDark;

  /// Xanh navy đậm cho tiêu đề chào hỏi, tên xe và biểu tượng chính.
  static const Color deepNavy = DrivoAuthTokens.deepNavy;

  /// Điểm đầu dải chuyển sắc banner DRIVO ZERO CỌC (xanh navy ngọc đậm).
  static const Color bannerGradientStart = Color(0xFF083A4F);

  /// Điểm cuối dải chuyển sắc banner DRIVO ZERO CỌC (xanh teal sâu).
  static const Color bannerGradientEnd = Color(0xFF007991);

  /// Dải chuyển sắc ngang cho banner DRIVO ZERO CỌC (`#083A4F -> #007991`).
  static const LinearGradient bannerGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: <Color>[bannerGradientStart, bannerGradientEnd],
  );

  /// Xanh ngọc sáng cho huy hiệu khiên eKYC, vòng avatar xác thực và nút bật Zero Cọc.
  static const Color emeraldGreen = DrivoAuthTokens.emeraldTrustBright;

  /// Xanh ngọc đậm cho điểm tín nhiệm eKYC (`98/100`) có độ tương phản cao.
  static const Color emeraldDark = DrivoAuthTokens.emeraldTrust;

  /// Cam rực cho nhãn `HOT` nổi bật trên biểu tượng dịch vụ Xe điện.
  static const Color hotBadgeOrange = Color(0xFFF97316);

  /// Nền vàng kem nhạt cho thẻ nổi bật (`Zero Cọc`, `Đặt nhanh`).
  static const Color goldTagBg = Color(0xFFFEF3C7);

  /// Chữ vàng hổ phách đậm trên nền [goldTagBg].
  static const Color goldTagText = Color(0xFFB45309);

  /// Nền xanh lá nhạt cho thẻ phân loại `Xe điện EV`.
  static const Color evTagBg = Color(0xFFDCFCE7);

  /// Chữ xanh ngọc đậm trên nền [evTagBg].
  static const Color evTagText = Color(0xFF047857);

  /// Nền xám sáng cho thẻ phân loại xe `Xăng`.
  static const Color gasTagBg = Color(0xFFF1F5F9);

  /// Chữ xám đá đậm trên nền [gasTagBg].
  static const Color gasTagText = DrivoAuthTokens.bodyTerms;

  /// Dải chuyển sắc dọc xanh băng -> trắng cho phần đầu màn hình Trang chủ.
  static const LinearGradient headerIceBg = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      DrivoAuthTokens.iceHeaderTop,
      Color(0xFFF6FAFB),
      DrivoAuthTokens.surfaceWhite,
    ],
  );

  /// Nền tròn xanh băng dịu cho hàng 5 nút dịch vụ nhanh (`48dp`).
  static const Color quickIconCircleBg = Color(0xFFEDF4F7);

  /// Nền xanh băng nhẹ cho chip lọc nhanh đang được chọn.
  static const Color activeChipFill = Color(0xFFE0F4F8);

  /// Nền viên thuốc chỉ báo tab đang chọn trên thanh điều hướng dưới 5 tab.
  static const Color navIndicatorIce = Color(0xFFDDF4F8);

  /// Vàng hổ phách cho biểu tượng ngôi sao đánh giá chuyến đi.
  static const Color starAmber = Color(0xFFF59E0B);

  /// Viền mảnh cho thẻ tìm kiếm, thẻ xe và đường phân tách thanh điều hướng.
  static const Color cardBorder = DrivoAuthTokens.segmentedTrackBorder;

  /// Viền mảnh cho chip lọc nhanh và nút chọn chưa kích hoạt.
  static const Color chipBorder = DrivoAuthTokens.outlineBorder;

  /// Xám đá cho phụ đề, nhãn phụ và thông số quãng đường/chuyến đi.
  static const Color bodySlate = DrivoAuthTokens.bodySlate;

  /// Xám nhạt cho văn bản gợi ý và chú thích phụ trợ.
  static const Color mutedGray = DrivoAuthTokens.mutedGray;

  /// Xám tối cho tên địa điểm và văn bản nội dung chính.
  static const Color bodyDark = DrivoAuthTokens.bodyDark;

  /// Trắng tinh khiết cho bề mặt thẻ tìm kiếm, thẻ xe và thanh điều hướng.
  static const Color surfaceWhite = DrivoAuthTokens.surfaceWhite;
}
