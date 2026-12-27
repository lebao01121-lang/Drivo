import 'package:material_ui/material_ui.dart';

import 'drivo_auth_tokens.dart';
import 'drivo_home_tokens.dart';

/// Bảng màu và dải chuyển sắc chuẩn hóa Material 3 cho màn hình Chi tiết xe
/// (`/r/vehicles/:vehicleId`) của DRIVO, đồng bộ chặt chẽ với [DrivoAuthTokens]
/// và [DrivoHomeTokens].
abstract final class DrivoDetailTokens {
  /// Xanh cyan thương hiệu chính (điểm đầu CTA, vòng mờ P2P, điểm nhấn chính).
  static const Color electricTeal = DrivoAuthTokens.electricTeal;

  /// Xanh cyan đậm cho liên kết chữ tương phản cao (`Bảng trần phụ phí`).
  static const Color electricTealDark = DrivoAuthTokens.electricTealDark;

  /// Xanh navy đậm cho tiêu đề tên xe, giá tổng, biểu tượng và ghim vị trí.
  static const Color deepNavy = DrivoAuthTokens.deepNavy;

  /// Xanh ngọc sáng cho huy hiệu Zero Cọc, xác thực chủ xe và điểm cuối CTA.
  static const Color emeraldGreen = DrivoAuthTokens.emeraldTrustBright;

  /// Xanh ngọc đậm cho chữ nổi bật trên nền xanh ngọc và nhãn miễn phí.
  static const Color emeraldDark = DrivoAuthTokens.emeraldTrust;

  /// Nền xanh ngọc rất dịu cho thẻ `MIỄN THẾ CHẤP TIỀN MẶT (Zero Cọc)`.
  static const Color emeraldSoftBg = Color(0xFFF2FBF7);

  /// Viền mảnh xanh ngọc nhạt cho thẻ Zero Cọc.
  static const Color emeraldSoftBorder = Color(0xFFC6EFE0);

  /// Dải chuyển sắc ngang (`#00A9C6 -> #10B981`) cho nút CTA `ĐẶT XE NGAY`.
  static const LinearGradient ctaGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: <Color>[electricTeal, emeraldGreen],
  );

  /// Nền xám rất sáng cho chip thông số, tiện nghi và thẻ bảng tính giá minh bạch.
  static const Color chipSurface = Color(0xFFF8FAFC);

  /// Viền mảnh cho thẻ giá, chip tiện nghi và đường phân cách thanh đặt xe.
  static const Color cardBorder = DrivoAuthTokens.segmentedTrackBorder;

  /// Viền mảnh cho nút liên hệ (`Nhắn tin`, `Gọi điện`) và chip viền ngoài.
  static const Color outlineBorder = DrivoAuthTokens.outlineBorder;

  /// Nền vàng hổ phách dịu cho dải cảnh báo điều kiện GPLX (`BR-01`).
  static const Color warningAmberBg = Color(0xFFFEF3C7);

  /// Viền vàng hổ phách cho dải cảnh báo điều kiện GPLX (`BR-01`).
  static const Color warningAmberBorder = Color(0xFFFCD34D);

  /// Chữ nâu hổ phách đậm tương phản cao trên nền [warningAmberBg].
  static const Color warningAmberText = Color(0xFF92400E);

  /// Xám đá cho phụ đề, dòng chi tiết giá và mô tả chính sách.
  static const Color bodySlate = DrivoAuthTokens.bodySlate;

  /// Xám nhạt cho mã xe (`#DRIVO-VF6`), chú thích phụ và nhãn thời gian.
  static const Color mutedGray = DrivoAuthTokens.mutedGray;

  /// Xám tối cho nội dung chính, thông số và giá trị từng dòng mục.
  static const Color bodyDark = DrivoAuthTokens.bodyDark;

  /// Vàng hổ phách cho biểu tượng ngôi sao đánh giá xe và chủ xe.
  static const Color starAmber = DrivoHomeTokens.starAmber;

  /// Nền trắng bán trong suốt cho nhãn nổi góc ảnh (`Xe thuần điện EV`).
  static const Color overlayWhitePill = Color(0xF2FFFFFF);

  /// Nền đen bán trong suốt cho bộ đếm ảnh carousel (`1 / 6`).
  static const Color overlayCounterDark = Color(0xA6000000);

  /// Trắng tinh khiết cho nền trang, thanh tiêu đề phẳng và thanh đặt xe đáy.
  static const Color surfaceWhite = DrivoAuthTokens.surfaceWhite;
}
