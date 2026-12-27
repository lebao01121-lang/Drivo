import 'package:flutter/foundation.dart';

/// Hướng dẫn vị trí ăng-ten NFC theo từng hãng điện thoại phổ biến tại Việt Nam (`lotrinh.md` §4.8).
@immutable
final class NfcAntennaGuide {
  const NfcAntennaGuide({
    required this.brandId,
    required this.brandLabel,
    required this.antennaZoneVi,
    required this.tapInstructionVi,
    required this.antennaNormalizedY,
    required this.recommendedHoldSeconds,
  });

  final String brandId;
  final String brandLabel;
  final String antennaZoneVi;
  final String tapInstructionVi;
  final double antennaNormalizedY;
  final int recommendedHoldSeconds;

  static const String metalCaseWarningVi =
      'Vui lòng tháo ốp lưng kim loại, ốp dày hoặc thẻ từ gắn sau máy trước khi chạm CCCD gắn chip.';

  static const String noNfcFallbackTitleVi =
      'Xác minh trực tiếp tại điểm giao nhận';

  static const String noNfcFallbackBodyVi =
      'Thiết bị này không có phần cứng NFC hoặc NFC chưa khả dụng. '
      'Hệ thống kích hoạt luồng dự phòng: OCR CCCD + Liveness trên app và '
      'đối chiếu trực tiếp khuôn mặt (Face-check) + CCCD gốc tại điểm giao nhận xe.';

  static const List<NfcAntennaGuide> supportedBrands = <NfcAntennaGuide>[
    NfcAntennaGuide(
      brandId: 'samsung',
      brandLabel: 'Samsung',
      antennaZoneVi: 'Giữa mặt lưng (ngay dưới cụm camera)',
      tapInstructionVi: 'Đặt vùng chip vàng mặt sau CCCD áp sát giữa lưng máy và giữ yên 3–5 giây.',
      antennaNormalizedY: 0.45,
      recommendedHoldSeconds: 4,
    ),
    NfcAntennaGuide(
      brandId: 'xiaomi',
      brandLabel: 'Xiaomi / Redmi',
      antennaZoneVi: 'Nửa trên mặt lưng (cạnh cụm camera)',
      tapInstructionVi: 'Chạm chip CCCD sát cạnh cụm camera sau, không xê dịch khi thanh tiến trình đang chạy.',
      antennaNormalizedY: 0.28,
      recommendedHoldSeconds: 5,
    ),
    NfcAntennaGuide(
      brandId: 'oppo',
      brandLabel: 'Oppo / Realme',
      antennaZoneVi: 'Phía trên giữa mặt lưng',
      tapInstructionVi: 'Áp mặt sau CCCD vào 1/3 trên mặt lưng máy và giữ cố định tới khi đạt 100%.',
      antennaNormalizedY: 0.34,
      recommendedHoldSeconds: 4,
    ),
    NfcAntennaGuide(
      brandId: 'iphone',
      brandLabel: 'iPhone',
      antennaZoneVi: 'Cạnh đỉnh trên cùng (gần loa thoại & camera)',
      tapInstructionVi: 'Đưa đỉnh trên cùng của iPhone chạm trực tiếp vào chip CCCD gắn trên mặt phẳng.',
      antennaNormalizedY: 0.14,
      recommendedHoldSeconds: 3,
    ),
  ];
}

/// Bộ theo dõi tỷ lệ đọc NFC CCCD thành công ngay lần đầu (tiêu chí nghiệm thu PoC 1 >= 85%).
@immutable
final class EkycFirstAttemptMetrics {
  const EkycFirstAttemptMetrics({
    required this.totalSessions,
    required this.firstAttemptSuccessCount,
    required this.targetRate,
  });

  final int totalSessions;
  final int firstAttemptSuccessCount;
  final double targetRate;

  double get firstAttemptSuccessRate =>
      totalSessions == 0 ? 0.0 : firstAttemptSuccessCount / totalSessions;

  bool get meetsTarget =>
      totalSessions > 0 && firstAttemptSuccessRate >= targetRate;

  EkycFirstAttemptMetrics recordSession({required bool firstAttemptSuccess}) {
    return EkycFirstAttemptMetrics(
      totalSessions: totalSessions + 1,
      firstAttemptSuccessCount:
          firstAttemptSuccessCount + (firstAttemptSuccess ? 1 : 0),
      targetRate: targetRate,
    );
  }
}
