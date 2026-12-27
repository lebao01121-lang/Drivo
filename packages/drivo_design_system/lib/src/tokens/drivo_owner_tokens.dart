import 'package:material_ui/material_ui.dart';

import 'drivo_auth_tokens.dart';
import 'drivo_checkout_tokens.dart';
import 'drivo_detail_tokens.dart';
import 'drivo_home_tokens.dart';

/// Bảng màu và dải chuyển sắc chuẩn hóa Material 3 cho cụm màn hình
/// Chủ xe / Mini-SaaS (`/o/*`, Cluster 4) của DRIVO.
///
/// Đồng bộ chặt chẽ với [DrivoAuthTokens], [DrivoHomeTokens],
/// [DrivoDetailTokens] và [DrivoCheckoutTokens] theo nhận diện thương hiệu
/// DRIVO (Deep Navy, Electric Teal, Emerald).
abstract final class DrivoOwnerTokens {
  /// Xanh navy đậm cho tiêu đề màn hình, tiêu đề thẻ KPI và điểm nhấn điều hành.
  static const Color deepNavy = DrivoAuthTokens.deepNavy;

  /// Xanh navy sáng hơn cho bề mặt phụ, huy hiệu vai trò chủ bãi và điểm nhấn tối.
  static const Color ownerNavyLight = Color(0xFF1B3654);

  /// Xanh cyan thương hiệu chính (điểm nhấn KPI, thanh tiến độ, trạng thái kích hoạt).
  static const Color electricTeal = DrivoAuthTokens.electricTeal;

  /// Xanh cyan đậm cho chữ nổi bật trên nền xanh băng và liên kết điều hướng.
  static const Color electricTealDark = DrivoAuthTokens.electricTealDark;

  /// Xanh ngọc sáng cho trạng thái đạt chuẩn Instant Book, xác thực và tăng trưởng.
  static const Color emeraldGreen = DrivoAuthTokens.emeraldTrustBright;

  /// Xanh ngọc đậm cho văn bản và biểu tượng tin cậy trên nền xanh ngọc nhạt.
  static const Color emeraldDark = DrivoAuthTokens.emeraldTrust;

  /// Nền xanh ngọc dịu cho huy hiệu đạt chuẩn và dải xác thực tuân thủ.
  static const Color emeraldSoftBg = DrivoDetailTokens.emeraldSoftBg;

  /// Viền mảnh xanh ngọc nhạt cho huy hiệu và thẻ tin cậy.
  static const Color emeraldSoftBorder = DrivoDetailTokens.emeraldSoftBorder;

  /// Nền xanh băng nhẹ cho pill SLA bình thường, tab đang chọn và ô biểu tượng.
  static const Color iceTintBg = DrivoHomeTokens.activeChipFill;

  /// Nền vàng hổ phách dịu cho cảnh báo SLA sắp hết hạn và lưu ý vận hành.
  static const Color warningAmberBg = DrivoDetailTokens.warningAmberBg;

  /// Viền vàng hổ phách cho pill cảnh báo SLA và dải nhắc nhở.
  static const Color warningAmberBorder = DrivoDetailTokens.warningAmberBorder;

  /// Chữ nâu hổ phách đậm tương phản cao trên nền [warningAmberBg].
  static const Color warningAmberText = DrivoDetailTokens.warningAmberText;

  /// Đỏ cảnh báo cho quá hạn SLA, hồ sơ pháp lý hết hạn và cảnh báo an ninh.
  static const Color dangerRed = DrivoCheckoutTokens.dangerRed;

  /// Nền đỏ dịu cho dải thông báo cảnh báo mức cao và trạng thái tạm khóa.
  static const Color dangerSoftBg = DrivoCheckoutTokens.dangerSoftBg;

  /// Viền đỏ nhạt cho thẻ và huy hiệu cảnh báo mức cao.
  static const Color dangerSoftBorder = DrivoCheckoutTokens.dangerSoftBorder;

  /// Trắng tinh khiết cho bề mặt thẻ KPI, thanh điều hướng và chữ trên nền tối.
  static const Color surfaceWhite = DrivoAuthTokens.surfaceWhite;

  /// Nền xám rất sáng cho bề mặt thứ cấp và khối tóm tắt thông số vận hành.
  static const Color surfaceMuted = DrivoDetailTokens.chipSurface;

  /// Viền mảnh cho thẻ KPI, thẻ tổng quan và đường phân cách thanh điều hướng.
  static const Color cardBorder = DrivoAuthTokens.segmentedTrackBorder;

  /// Viền mảnh cho ô nhập liệu, chip chưa chọn và nút viền ngoài.
  static const Color outlineBorder = DrivoAuthTokens.outlineBorder;

  /// Xám tối cho nội dung văn bản chính và giá trị số liệu vận hành.
  static const Color bodyDark = DrivoAuthTokens.bodyDark;

  /// Xám đá cho phụ đề, nhãn KPI và mô tả nghiệp vụ Mini-SaaS.
  static const Color bodySlate = DrivoAuthTokens.bodySlate;

  /// Xám nhạt cho chú thích phụ, mốc thời gian và văn bản gợi ý.
  static const Color mutedGray = DrivoAuthTokens.mutedGray;

  /// Dải chuyển sắc ngang (`#083A4F -> #007991`) cho thẻ đầu trang
  /// "Thu nhập chờ thanh toán / Số dư đối soát" của Chủ xe.
  static const LinearGradient ownerHeroGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: <Color>[Color(0xFF083A4F), Color(0xFF007991)],
  );
}
