import 'package:flutter/foundation.dart';

/// Danh mục chuẩn 16 điểm chụp dẫn hướng bàn giao xe (BR-06, `lotrinh.md` §4.8).
/// Cấm tuyệt đối chọn ảnh từ thư viện — chỉ chụp trực tiếp qua camera.
@immutable
final class HandoverCheckpointSpec {
  const HandoverCheckpointSpec({
    required this.index,
    required this.code,
    required this.titleVi,
    required this.guidanceVi,
    required this.category,
  });

  final int index;
  final String code;
  final String titleVi;
  final String guidanceVi;
  final String category;

  static const bool galleryPickerAllowed = false;

  static const List<HandoverCheckpointSpec>
  required16Points = <HandoverCheckpointSpec>[
    HandoverCheckpointSpec(
      index: 1,
      code: 'FRONT',
      titleVi: 'Mặt trước xe',
      guidanceVi: 'Chụp chính diện đầu xe, rõ biển số, cản trước và đèn pha.',
      category: 'Ngoại thất 4 mặt',
    ),
    HandoverCheckpointSpec(
      index: 2,
      code: 'REAR',
      titleVi: 'Mặt sau xe',
      guidanceVi: 'Chụp chính diện đuôi xe, rõ biển số, cản sau và đèn hậu.',
      category: 'Ngoại thất 4 mặt',
    ),
    HandoverCheckpointSpec(
      index: 3,
      code: 'LEFT_SIDE',
      titleVi: 'Thân xe bên trái',
      guidanceVi: 'Chụp ngang toàn bộ hông trái và gương chiếu hậu.',
      category: 'Ngoại thất 4 mặt',
    ),
    HandoverCheckpointSpec(
      index: 4,
      code: 'RIGHT_SIDE',
      titleVi: 'Thân xe bên phải',
      guidanceVi: 'Chụp ngang toàn bộ hông phải và gương chiếu hậu.',
      category: 'Ngoại thất 4 mặt',
    ),
    HandoverCheckpointSpec(
      index: 5,
      code: 'FRONT_LEFT_CORNER',
      titleVi: 'Góc trước trái 45°',
      guidanceVi: 'Chụp chéo 45° cản trước trái và vè bánh xe.',
      category: '4 góc 45°',
    ),
    HandoverCheckpointSpec(
      index: 6,
      code: 'FRONT_RIGHT_CORNER',
      titleVi: 'Góc trước phải 45°',
      guidanceVi: 'Chụp chéo 45° cản trước phải và vè bánh xe.',
      category: '4 góc 45°',
    ),
    HandoverCheckpointSpec(
      index: 7,
      code: 'REAR_LEFT_CORNER',
      titleVi: 'Góc sau trái 45°',
      guidanceVi: 'Chụp chéo 45° cản sau trái và nắp bình xăng/cổng sạc.',
      category: '4 góc 45°',
    ),
    HandoverCheckpointSpec(
      index: 8,
      code: 'REAR_RIGHT_CORNER',
      titleVi: 'Góc sau phải 45°',
      guidanceVi: 'Chụp chéo 45° cản sau phải và vè bánh xe.',
      category: '4 góc 45°',
    ),
    HandoverCheckpointSpec(
      index: 9,
      code: 'WHEEL_FRONT_LEFT',
      titleVi: 'Lốp & la-zăng trước trái',
      guidanceVi: 'Chụp cận mâm xe, bề mặt gai lốp trước trái.',
      category: '4 bánh & la-zăng',
    ),
    HandoverCheckpointSpec(
      index: 10,
      code: 'WHEEL_FRONT_RIGHT',
      titleVi: 'Lốp & la-zăng trước phải',
      guidanceVi: 'Chụp cận mâm xe, bề mặt gai lốp trước phải.',
      category: '4 bánh & la-zăng',
    ),
    HandoverCheckpointSpec(
      index: 11,
      code: 'WHEEL_REAR_LEFT',
      titleVi: 'Lốp & la-zăng sau trái',
      guidanceVi: 'Chụp cận mâm xe, bề mặt gai lốp sau trái.',
      category: '4 bánh & la-zăng',
    ),
    HandoverCheckpointSpec(
      index: 12,
      code: 'WHEEL_REAR_RIGHT',
      titleVi: 'Lốp & la-zăng sau phải',
      guidanceVi: 'Chụp cận mâm xe, bề mặt gai lốp sau phải.',
      category: '4 bánh & la-zăng',
    ),
    HandoverCheckpointSpec(
      index: 13,
      code: 'WINDSHIELD',
      titleVi: 'Kính chắn gió trước',
      guidanceVi: 'Chụp toàn bộ kính lái, tem đăng kiểm & cần gạt mưa.',
      category: 'Kính & Nội thất',
    ),
    HandoverCheckpointSpec(
      index: 14,
      code: 'INTERIOR_FRONT',
      titleVi: 'Khoang lái & ghế trước',
      guidanceVi: 'Chụp vô lăng, màn hình giải trí, 2 ghế trước và thảm sàn.',
      category: 'Kính & Nội thất',
    ),
    HandoverCheckpointSpec(
      index: 15,
      code: 'INTERIOR_REAR',
      titleVi: 'Hàng ghế sau & cốp',
      guidanceVi: 'Chụp toàn bộ ghế sau, trần xe và khoang hành lý.',
      category: 'Kính & Nội thất',
    ),
    HandoverCheckpointSpec(
      index: 16,
      code: 'DASHBOARD_ODO_FUEL_SOC',
      titleVi: 'Táp-lô ODO · Xăng / %SoC EV',
      guidanceVi: 'Chụp rõ cụm đồng hồ ODO, vạch nhiên liệu hoặc % pin EV.',
      category: 'Đồng hồ & Chỉ số',
    ),
  ];
}
