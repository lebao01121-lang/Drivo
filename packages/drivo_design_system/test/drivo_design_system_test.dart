import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('DrivoTheme', () {
    test('phân biệt màu nhấn giữa vai trò Khách thuê và Chủ xe', () {
      final renterTheme = DrivoTheme.forRole(DrivoUiRole.renter);
      final ownerTheme = DrivoTheme.forRole(DrivoUiRole.owner);

      expect(
        renterTheme.colorScheme.primary,
        isNot(equals(ownerTheme.colorScheme.primary)),
      );
    });
  });

  group('DrivoPriceBadge', () {
    testWidgets('hiển thị giá All-in 2 lớp đúng định dạng VND', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: DrivoTheme.forRole(DrivoUiRole.renter),
          home: const Scaffold(
            body: Center(
              child: DrivoPriceBadge(
                dailyAllInPrice: Money.vnd(990000),
                tripTotalPrice: Money.vnd(2970000),
                days: 3,
              ),
            ),
          ),
        ),
      );

      expect(find.text('990.000đ'), findsOneWidget);
      expect(find.text('/ngày'), findsOneWidget);
      expect(
        find.text('Tổng 3 ngày: 2.970.000đ (đã gồm phí sàn & BH)'),
        findsOneWidget,
      );
    });
  });

  group('DrivoRoleBanner', () {
    testWidgets('kích hoạt callback khi nhấn chuyển vai trò', (tester) async {
      var switched = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: DrivoTheme.forRole(DrivoUiRole.renter),
          home: Scaffold(
            body: DrivoRoleBanner(
              activeRole: DrivoUiRole.renter,
              onSwitchRole: () => switched = true,
            ),
          ),
        ),
      );

      expect(find.text('Chế độ hiện tại: Khách thuê'), findsOneWidget);
      await tester.tap(find.text('Chuyển sang Chủ xe'));
      await tester.pump();

      expect(switched, isTrue);
    });
  });
}
