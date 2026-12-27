import 'package:material_ui/material_ui.dart';

import 'drivo_auth_tokens.dart';
import 'drivo_detail_tokens.dart';
import 'drivo_home_tokens.dart';

/// Bảng màu chuẩn hóa Material 3 cho màn hình Danh sách Tìm kiếm xe
/// (`/r/search`) của DRIVO, đồng bộ chặt chẽ với [DrivoAuthTokens],
/// [DrivoHomeTokens] và [DrivoDetailTokens].
abstract final class DrivoSearchTokens {
  /// Xanh cyan thương hiệu chính (tab `Danh sách` đang chọn, giá thuê/ngày,
  /// viền chip đang kích hoạt và nút nổi `Bản đồ`).
  static const Color electricTeal = DrivoAuthTokens.electricTeal;

  /// Xanh cyan đậm cho chữ chip đang chọn và biểu tượng xác thực VNeID.
  static const Color electricTealDark = DrivoAuthTokens.electricTealDark;

  /// Xanh navy đậm cho tên xe, biểu tượng thanh tiêu đề và nút sắp xếp.
  static const Color deepNavy = DrivoAuthTokens.deepNavy;

  /// Xanh ngọc sáng cho điểm nhấn trạng thái xanh và xác thực tin cậy.
  static const Color emeraldGreen = DrivoAuthTokens.emeraldTrustBright;

  /// Xanh ngọc đậm cho dòng `Miễn thế chấp tiền mặt (Zero Cọc)` tương phản cao.
  static const Color emeraldDark = DrivoAuthTokens.emeraldTrust;

  /// Nền xanh lá nhạt cho huy hiệu `⚡ Xe điện EV` trên ảnh xe.
  static const Color evBadgeBg = DrivoHomeTokens.evTagBg;

  /// Chữ xanh ngọc đậm tương phản cao trên nền [evBadgeBg].
  static const Color evBadgeText = DrivoHomeTokens.evTagText;

  /// Nền vàng kem nhạt cho huy hiệu `ZERO CỌC ⚡` trên ảnh xe.
  static const Color zeroDepositBadgeBg = DrivoDetailTokens.warningAmberBg;

  /// Chữ nâu hổ phách đậm tương phản cao trên nền [zeroDepositBadgeBg].
  static const Color zeroDepositBadgeText = DrivoDetailTokens.warningAmberText;

  /// Nền xám sáng cho huy hiệu nhiên liệu `Xăng` và chip tiện ích trên thẻ xe.
  static const Color iceFuelBadgeBg = DrivoHomeTokens.gasTagBg;

  /// Chữ xám đá đậm cho nhãn nhiên liệu/tiện ích trên nền [iceFuelBadgeBg].
  static const Color iceFuelBadgeText = DrivoHomeTokens.gasTagText;

  /// Chữ xám tối sắc nét cho thẻ phân loại nhiên liệu `Xăng`.
  static const Color iceFuelTagText = DrivoAuthTokens.bodyDark;

  /// Nền xanh dương băng nhạt cho huy hiệu `Bảo hiểm MIC`.
  static const Color insuranceBadgeBg = Color(0xFFE0F2FE);

  /// Chữ xanh dương đậm tương phản cao trên nền [insuranceBadgeBg].
  static const Color insuranceBadgeText = Color(0xFF0369A1);

  /// Nền rãnh thanh chuyển đổi segmented (`Danh sách` | `Bản đồ`).
  static const Color segmentedTrackBg = DrivoAuthTokens.segmentedTrackBg;

  /// Nền xanh băng nhẹ cho chip lọc nhanh đang chọn (`✓ Gần bạn (<2km)`).
  static const Color activeChipBg = DrivoHomeTokens.activeChipFill;

  /// Nền xám rất sáng cho thanh tóm tắt tìm kiếm (`Quận 2, TP. Thủ Đức • ...`).
  static const Color searchPillBg = DrivoDetailTokens.chipSurface;

  /// Viền mảnh cho thẻ xe toàn chiều rộng, thanh tóm tắt và rãnh segmented.
  static const Color cardBorder = DrivoAuthTokens.segmentedTrackBorder;

  /// Viền mảnh cho các chip lọc nhanh ở trạng thái chưa chọn.
  static const Color outlineBorder = DrivoAuthTokens.outlineBorder;

  /// Xám tối cho nội dung chính, tiêu đề phụ và nhãn chip lọc chưa chọn.
  static const Color bodyDark = DrivoAuthTokens.bodyDark;

  /// Xám đá cho dòng thông số xe, tên chủ xe và tab chưa chọn.
  static const Color bodySlate = DrivoAuthTokens.bodySlate;

  /// Xám nhạt cho bộ đếm `Tìm thấy ... xe trống` và dòng `Tổng N ngày`.
  static const Color mutedGray = DrivoAuthTokens.mutedGray;

  /// Vàng hổ phách cho biểu tượng ngôi sao đánh giá chuyến đi.
  static const Color starAmber = DrivoHomeTokens.starAmber;

  /// Nền trắng bán trong suốt (`92%`) cho nhãn khoảng cách nổi góc dưới-phải ảnh xe.
  static const Color distanceOverlayBg = Color(0xEBFFFFFF);

  /// Trắng tinh khiết cho bề mặt thẻ xe, nền màn hình và chữ trên nút `Bản đồ`.
  static const Color surfaceWhite = DrivoAuthTokens.surfaceWhite;
}
