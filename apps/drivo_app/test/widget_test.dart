import 'package:drivo_app/app/app.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const testEnv = AppEnv(
    environment: AppEnvironment.dev,
    appName: 'Drivo DEV',
    apiBaseUrl: 'https://api-dev.drivo.vn/v1',
    wsUrl: 'wss://ws-dev.drivo.vn/v1',
    mapStyleUrl: 'https://maps-dev.drivo.vn/style.json',
    supportHotline: '1900-0000-00',
    enableDebugBanner: false,
  );

  testWidgets(
    'chuyển đổi mượt giữa shell Khách thuê và shell Chủ xe (Dual-Role)',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appEnvProvider.overrideWithValue(testEnv)],
          child: const DrivoApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Khởi đầu ở chế độ Khách thuê (/r/explore — RenterHomeScreen 5 tab)
      expect(find.text('Chào Duy! 👋'), findsOneWidget);
      expect(find.text('Bạn muốn đi đâu hôm nay?'), findsOneWidget);
      expect(find.textContaining('650.000 đ'), findsOneWidget);
      expect(find.text('Trang chủ'), findsOneWidget);
      expect(find.text('Bản đồ'), findsOneWidget);
      expect(find.text('Chuyến đi'), findsOneWidget);
      expect(find.text('Ưu đãi'), findsOneWidget);
      expect(find.text('Cá nhân'), findsOneWidget);

      // Kiểm tra màu theme của Khách thuê
      final renterTheme = Theme.of(
        tester.element(find.text('Bạn muốn đi đâu hôm nay?')),
      );
      expect(
        renterTheme.colorScheme.primary,
        equals(DrivoTheme.forRole(DrivoUiRole.renter).colorScheme.primary),
      );

      // 2. Mở tab Cá nhân và nhấn chuyển sang vai trò Chủ xe
      await tester.tap(find.text('Cá nhân'));
      await tester.pumpAndSettle();
      expect(find.text('Drivo DEV · Khách thuê'), findsOneWidget);
      await tester.tap(find.byKey(const Key('appbar_switch_to_owner')));
      await tester.pumpAndSettle();

      // Xác minh đã chuyển sang shell Chủ xe (/o/dashboard) & đổi theme
      expect(find.text('Drivo DEV · Chủ xe'), findsOneWidget);
      expect(find.text('Tổng quan Chủ xe · Mini-SaaS'), findsOneWidget);
      expect(
        find.text('Thu nhập chờ thanh toán (Số dư đối soát)'),
        findsOneWidget,
      );
      expect(find.text('Ví Chủ Xe'), findsNothing);

      final ownerTheme = Theme.of(
        tester.element(find.text('Tổng quan Chủ xe · Mini-SaaS')),
      );
      expect(
        ownerTheme.colorScheme.primary,
        equals(DrivoTheme.forRole(DrivoUiRole.owner).colorScheme.primary),
      );

      // 3. Chuyển tab trong shell Chủ xe sang "Thu nhập"
      await tester.tap(find.text('Thu nhập'));
      await tester.pumpAndSettle();
      expect(find.text('Thu nhập & Thuế khấu trừ'), findsOneWidget);

      // 4. Chuyển ngược về chế độ Khách thuê
      await tester.tap(find.byKey(const Key('appbar_switch_to_renter')));
      await tester.pumpAndSettle();

      expect(find.text('Chào Duy! 👋'), findsOneWidget);
      expect(find.text('Bạn muốn đi đâu hôm nay?'), findsOneWidget);
    },
  );
}
