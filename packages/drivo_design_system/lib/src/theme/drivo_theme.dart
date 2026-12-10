import 'package:material_ui/material_ui.dart';

/// Vai trò ngữ cảnh giao diện trong kiến trúc Single-App, Dual-Role.
enum DrivoUiRole {
  renter,
  owner;

  String get label => switch (this) {
    DrivoUiRole.renter => 'Khách thuê',
    DrivoUiRole.owner => 'Chủ xe',
  };
}

/// Bộ màu thương hiệu phân biệt rõ ngữ cảnh Khách thuê vs Chủ xe để tránh thao tác nhầm.
abstract final class DrivoColors {
  /// Xanh lục bảo hiện đại cho chế độ Khách thuê.
  static const Color renterSeed = Color(0xFF0E7C66);

  /// Xanh dương đậm doanh nghiệp cho chế độ Chủ xe / Mini-SaaS.
  static const Color ownerSeed = Color(0xFF1D4ED8);

  /// Màu nhấn cảnh báo / SOS khẩn cấp.
  static const Color danger = Color(0xFFDC2626);
}

/// Xây dựng [ThemeData] Material 3 riêng cho từng vai trò.
abstract final class DrivoTheme {
  static ThemeData forRole(
    DrivoUiRole role, {
    Brightness brightness = Brightness.light,
  }) {
    final seed = switch (role) {
      DrivoUiRole.renter => DrivoColors.renterSeed,
      DrivoUiRole.owner => DrivoColors.ownerSeed,
    };

    final colorScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: colorScheme.secondaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
    );
  }
}
