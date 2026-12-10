import 'package:flutter/widgets.dart';

/// Danh sách locale được hỗ trợ trên Drivo (tiếng Việt là ngôn ngữ mặc định).
abstract final class DrivoLocales {
  static const Locale vi = Locale('vi', 'VN');
  static const Locale en = Locale('en', 'US');

  static const List<Locale> supported = <Locale>[vi, en];
}

/// Chuỗi tĩnh giai đoạn khởi tạo trước khi sinh `AppLocalizations` từ `.arb` bằng `flutter gen-l10n`.
abstract final class DrivoStrings {
  static const String appTitle = 'Drivo';
  static const String renterMode = 'Khách thuê';
  static const String ownerMode = 'Chủ xe';
  static const String transparentPricingNote =
      'Giá hiển thị đã gồm phí sàn & bảo hiểm cơ bản — phụ phí phát sinh (nếu có) được công bố minh bạch trước khi đặt.';
}
