import 'package:drivo_app/app/app.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/features/owner/calendar/data/owner_calendar_drift_store.dart';
import 'package:drivo_app/features/owner/fleet/application/fleet_controller.dart';
import 'package:drivo_app/features/owner/fleet/domain/fleet_role.dart';
import 'package:drivo_app/features/owner/owner_feature_exports.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const AppEnv _testEnv = AppEnv(
  environment: AppEnvironment.dev,
  appName: 'Drivo DEV',
  apiBaseUrl: 'https://api-dev.drivo.vn/v1',
  wsUrl: 'wss://ws-dev.drivo.vn/v1',
  mapStyleUrl: 'https://maps-dev.drivo.vn/style.json',
  supportHotline: '1900-0000-00',
  enableDebugBanner: false,
);

const List<Size> _testViewports = <Size>[Size(360, 800), Size(412, 915)];

final List<RegExp> _bannedTermPatterns = <RegExp>[
  RegExp(r'\bví\b', caseSensitive: false),
  RegExp(r'ví\s+chủ\s+xe', caseSensitive: false),
  RegExp(r'nạp\s+ví', caseSensitive: false),
  RegExp(r'\bzoto\b', caseSensitive: false),
  RegExp(r'giá\s+cuối', caseSensitive: false),
  RegExp(r'100%', caseSensitive: false),
  RegExp(r'tuyệt\s+đối', caseSensitive: false),
  RegExp(r'triệt\s+để', caseSensitive: false),
  RegExp(r'0\s*rủi\s*ro', caseSensitive: false),
];

final class _FixedFleetRoleNotifier extends OwnerActiveFleetRoleNotifier {
  _FixedFleetRoleNotifier(this._fixedRole);

  final FleetMemberRole _fixedRole;

  @override
  FleetMemberRole build() => _fixedRole;
}

Widget _wrapOwnerScreen(
  Widget child, {
  Key? scopeKey,
  FleetMemberRole? forceFleetRole,
}) {
  return ProviderScope(
    key: scopeKey,
    overrides: [
      ownerCalendarLocalStoreProvider.overrideWithValue(
        InMemoryOwnerCalendarStore(),
      ),
      if (forceFleetRole != null)
        ownerActiveFleetRoleProvider.overrideWith(
          () => _FixedFleetRoleNotifier(forceFleetRole),
        ),
    ],
    child: MaterialApp(
      locale: DrivoLocales.vi,
      theme: DrivoTheme.forRole(DrivoUiRole.owner),
      supportedLocales: DrivoLocales.supported,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        DrivoL10n.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(body: child),
    ),
  );
}

void _setViewport(WidgetTester tester, Size logicalSize) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = logicalSize;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void _assertNoBannedTermsInRenderedTree(
  WidgetTester tester,
  String contextTag,
) {
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    final text = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    for (final pattern in _bannedTermPatterns) {
      expect(
        pattern.hasMatch(text),
        isFalse,
        reason:
            '[$contextTag] Phát hiện từ cấm khớp "${pattern.pattern}" trong text: "$text"',
      );
    }
  }
}

Future<void> _pumpAndCheckZeroOverflow(
  WidgetTester tester,
  Future<void> Function() body, {
  required String tag,
}) async {
  final capturedErrors = <FlutterErrorDetails>[];
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    capturedErrors.add(details);
  };
  try {
    await body();
  } finally {
    FlutterError.onError = previousOnError;
  }

  final overflowErrors = capturedErrors.where(
    (d) =>
        d.exceptionAsString().contains('RenderFlex overflowed') ||
        d.exceptionAsString().contains('A RenderFlex overflowed'),
  );
  expect(
    overflowErrors,
    isEmpty,
    reason:
        '[$tag] RenderFlex overflow detected: '
        '${overflowErrors.map((e) => e.exceptionAsString()).join('\n')}',
  );
  expect(
    capturedErrors,
    isEmpty,
    reason:
        '[$tag] Unexpected Flutter errors: '
        '${capturedErrors.map((e) => e.exceptionAsString()).join('\n')}',
  );
}

void main() {
  group('Cluster 4 — OwnerShellScaffold & 5 Primary Owner Tabs UI & Overflow', () {
    for (final viewport in _testViewports) {
      final vpLabel = '${viewport.width.toInt()}x${viewport.height.toInt()}';

      testWidgets(
        'OwnerShellScaffold + 5 tab render chuẩn DRIVO với 0 RenderFlex overflow tại $vpLabel',
        (tester) async {
          _setViewport(tester, viewport);

          await _pumpAndCheckZeroOverflow(tester, () async {
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  appEnvProvider.overrideWithValue(_testEnv),
                  ownerCalendarLocalStoreProvider.overrideWithValue(
                    InMemoryOwnerCalendarStore(),
                  ),
                ],
                child: const DrivoApp(),
              ),
            );
            await tester.pumpAndSettle();

            // Mở tab Cá nhân -> chuyển sang Shell Chủ xe
            await tester.tap(find.text('Cá nhân'));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const Key('appbar_switch_to_owner')));
            await tester.pumpAndSettle();

            // Kiểm tra OwnerShellScaffold
            expect(find.text('Drivo DEV · Chủ xe'), findsOneWidget);
            expect(
              find.byKey(const Key('appbar_switch_to_renter')),
              findsOneWidget,
            );
            expect(
              find.byKey(const Key('owner_bottom_nav_bar')),
              findsOneWidget,
            );
            expect(find.text('Tổng quan'), findsOneWidget);
            expect(find.text('Lịch xe'), findsOneWidget);
            expect(find.text('Yêu cầu'), findsOneWidget);
            expect(find.text('Đội xe'), findsOneWidget);
            expect(find.text('Thu nhập'), findsOneWidget);

            // Bảo toàn Theme Chủ xe chuẩn
            final ownerTheme = Theme.of(
              tester.element(find.text('Tổng quan Chủ xe · Mini-SaaS')),
            );
            expect(
              ownerTheme.colorScheme.primary,
              equals(DrivoTheme.forRole(DrivoUiRole.owner).colorScheme.primary),
            );
            _assertNoBannedTermsInRenderedTree(
              tester,
              'OwnerShell/Dashboard $vpLabel',
            );

            // Tab 2: Lịch xe
            await tester.tap(find.text('Lịch xe'));
            await tester.pumpAndSettle();
            expect(find.byType(DrivoCalendarHealthMeter), findsOneWidget);
            expect(find.byType(RepaintBoundary), findsWidgets);
            _assertNoBannedTermsInRenderedTree(
              tester,
              'OwnerShell/Calendar $vpLabel',
            );

            // Tab 3: Yêu cầu (có Timer 1s nên dùng pump có giới hạn)
            await tester.tap(find.text('Yêu cầu'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 250));
            expect(
              find.textContaining('Yêu cầu đặt xe (SLA 15 phút)'),
              findsOneWidget,
            );
            expect(find.byType(DrivoSlaCountdownBadge), findsWidgets);
            _assertNoBannedTermsInRenderedTree(
              tester,
              'OwnerShell/Requests $vpLabel',
            );

            // Tab 4: Đội xe
            await tester.tap(find.text('Đội xe'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 250));
            expect(find.text('Đội xe & Hồ sơ pháp lý'), findsOneWidget);
            expect(find.byType(DrivoVehicleGalleryArtwork), findsWidgets);
            _assertNoBannedTermsInRenderedTree(
              tester,
              'OwnerShell/Fleet $vpLabel',
            );

            // Tab 5: Thu nhập
            await tester.tap(find.text('Thu nhập'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 250));
            expect(find.text('Thu nhập & Thuế khấu trừ'), findsOneWidget);
            expect(
              find.text('Thu nhập chờ thanh toán (Số dư đối soát)'),
              findsOneWidget,
            );
            expect(find.byType(DrivoOwnerHeroBalanceCard), findsWidgets);
            _assertNoBannedTermsInRenderedTree(
              tester,
              'OwnerShell/Earnings $vpLabel',
            );

            // Chuyển về Khách thuê sạch không lỗi
            await tester.tap(find.byKey(const Key('appbar_switch_to_renter')));
            await tester.pumpAndSettle();
            expect(find.text('Bạn muốn đi đâu hôm nay?'), findsOneWidget);
          }, tag: 'OwnerShellScaffold $vpLabel');
        },
      );

      testWidgets(
        'OwnerDashboardScreen hiển thị HeroBalanceCard, 4 KPI tiles, /o/driver-dispatch và 0 overflow tại $vpLabel',
        (tester) async {
          _setViewport(tester, viewport);
          final navigated = <String>[];

          await _pumpAndCheckZeroOverflow(tester, () async {
            await tester.pumpWidget(
              _wrapOwnerScreen(
                OwnerDashboardScreen(onNavigateRoute: navigated.add),
                scopeKey: ValueKey('dash_owner_$vpLabel'),
                forceFleetRole: FleetMemberRole.fleetOwner,
              ),
            );
            await tester.pumpAndSettle();

            expect(find.byType(DrivoRoleBanner), findsOneWidget);
            expect(find.text('Tổng quan Chủ xe · Mini-SaaS'), findsOneWidget);
            expect(
              find.text('Thu nhập chờ thanh toán (Số dư đối soát)'),
              findsOneWidget,
            );
            expect(find.byType(DrivoOwnerHeroBalanceCard), findsOneWidget);
            expect(find.byType(DrivoOwnerKpiTile), findsNWidgets(4));

            final dispatchShortcut = find.byKey(
              const Key('owner_nav_driver_dispatch'),
            );
            final listScrollable = find
                .descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable),
                )
                .first;
            await tester.scrollUntilVisible(
              dispatchShortcut,
              220,
              scrollable: listScrollable,
            );
            await tester.pumpAndSettle();
            expect(dispatchShortcut, findsOneWidget);
            expect(find.text('Điều phối tài xế biển vàng'), findsOneWidget);

            await tester.tap(dispatchShortcut);
            await tester.pumpAndSettle();
            expect(navigated, contains('/o/driver-dispatch'));

            _assertNoBannedTermsInRenderedTree(
              tester,
              'OwnerDashboardScreen $vpLabel',
            );
          }, tag: 'OwnerDashboardScreen $vpLabel');
        },
      );

      testWidgets(
        'OwnerCalendarScreen render DrivoCalendarHealthMeter, 2-tap block, Gantt RepaintBoundary với 0 overflow tại $vpLabel',
        (tester) async {
          _setViewport(tester, viewport);

          await _pumpAndCheckZeroOverflow(tester, () async {
            await tester.pumpWidget(
              _wrapOwnerScreen(
                const OwnerCalendarScreen(),
                scopeKey: ValueKey('cal_$vpLabel'),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.byType(DrivoCalendarHealthMeter), findsOneWidget);
            expect(
              find.byKey(const Key('calendar_freemium_status_card')),
              findsOneWidget,
            );
            expect(find.byType(RepaintBoundary), findsWidgets);

            final listScrollable = find
                .descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable),
                )
                .first;
            final confirmBtn = find.byKey(
              const Key('two_tap_confirm_block_btn'),
            );
            await tester.scrollUntilVisible(
              confirmBtn,
              220,
              scrollable: listScrollable,
            );
            await tester.pumpAndSettle();
            expect(confirmBtn, findsOneWidget);

            _assertNoBannedTermsInRenderedTree(
              tester,
              'OwnerCalendarScreen $vpLabel',
            );
          }, tag: 'OwnerCalendarScreen $vpLabel');
        },
      );

      testWidgets(
        'OwnerRequestsScreen render DrivoSlaCountdownBadge, Approve/Reject pills và 0 overflow tại $vpLabel',
        (tester) async {
          _setViewport(tester, viewport);

          await _pumpAndCheckZeroOverflow(tester, () async {
            await tester.pumpWidget(
              _wrapOwnerScreen(
                const OwnerRequestsScreen(),
                scopeKey: ValueKey('req_$vpLabel'),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 250));

            expect(find.byType(DrivoSlaCountdownBadge), findsWidgets);
            expect(find.byType(DrivoGradientPillButton), findsWidgets);
            expect(find.textContaining('GPLX'), findsWidgets);
            expect(find.text('Ước tính thực nhận'), findsWidgets);

            _assertNoBannedTermsInRenderedTree(
              tester,
              'OwnerRequestsScreen $vpLabel',
            );
          }, tag: 'OwnerRequestsScreen $vpLabel');
        },
      );

      testWidgets(
        'OwnerFleetScreen render DrivoVehicleGalleryArtwork (96x64), legal pills, Add-Vehicle sheet và 0 overflow tại $vpLabel',
        (tester) async {
          _setViewport(tester, viewport);

          await _pumpAndCheckZeroOverflow(tester, () async {
            await tester.pumpWidget(
              _wrapOwnerScreen(
                const OwnerFleetScreen(),
                scopeKey: ValueKey('fleet_$vpLabel'),
              ),
            );
            await tester.pumpAndSettle();

            final artworkFinder = find.byType(DrivoVehicleGalleryArtwork);
            expect(artworkFinder, findsWidgets);
            final firstArt = tester.widget<DrivoVehicleGalleryArtwork>(
              artworkFinder.first,
            );
            expect(firstArt.width, 96);
            expect(firstArt.height, 64);

            expect(find.textContaining('Đăng kiểm:'), findsWidgets);
            expect(find.textContaining('TNDS:'), findsWidgets);

            // Mở sheet thêm xe dùng DrivoCheckoutTokens.floatingInputDecoration
            await tester.tap(find.byKey(const Key('add_vehicle_btn')));
            await tester.pumpAndSettle();
            expect(find.text('Đăng ký xe tự lái mới'), findsOneWidget);
            await tester.tap(find.text('Hủy'));
            await tester.pumpAndSettle();

            // Chuyển sang tab Tổ chức & Nhân viên
            await tester.tap(find.text('Tổ chức & Nhân viên'));
            await tester.pumpAndSettle();
            expect(
              find.byKey(const Key('fleet_role_switcher')),
              findsOneWidget,
            );

            _assertNoBannedTermsInRenderedTree(
              tester,
              'OwnerFleetScreen $vpLabel',
            );
          }, tag: 'OwnerFleetScreen $vpLabel');
        },
      );

      testWidgets(
        'OwnerEarningsTaxScreen render HeroBalanceCard, NĐ 117/2025, Certificate Preview Sheet và 0 overflow tại $vpLabel',
        (tester) async {
          _setViewport(tester, viewport);

          await _pumpAndCheckZeroOverflow(tester, () async {
            await tester.pumpWidget(
              _wrapOwnerScreen(
                const OwnerEarningsTaxScreen(),
                scopeKey: ValueKey('earn_owner_$vpLabel'),
                forceFleetRole: FleetMemberRole.fleetOwner,
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('Thu nhập & Thuế khấu trừ'), findsOneWidget);
            expect(
              find.text('Thu nhập chờ thanh toán (Số dư đối soát)'),
              findsOneWidget,
            );
            expect(find.byType(DrivoOwnerHeroBalanceCard), findsOneWidget);
            expect(find.textContaining('NĐ 117/2025'), findsWidgets);
            expect(find.textContaining('Rolling Reserve'), findsWidgets);

            // Cuộn xuống mở modal xem trước chứng từ khấu trừ thuế
            final previewBtnFinder = find.byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith(
                    'preview_tax_cert_',
                  ),
            );
            final listScrollable = find
                .descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable),
                )
                .first;
            await tester.scrollUntilVisible(
              previewBtnFinder,
              250,
              scrollable: listScrollable,
            );
            await tester.pumpAndSettle();
            await tester.tap(previewBtnFinder.first);
            await tester.pumpAndSettle();

            expect(find.byType(DrivoOfficialSealArtwork), findsOneWidget);
            expect(find.text('Tải bản PDF chứng thực'), findsOneWidget);

            await tester.tap(find.text('Đóng'));
            await tester.pumpAndSettle();

            _assertNoBannedTermsInRenderedTree(
              tester,
              'OwnerEarningsTaxScreen $vpLabel',
            );

            // Kiểm tra chế độ FLEET_STAFF restricted card cũng 0 overflow
            await tester.pumpWidget(
              _wrapOwnerScreen(
                const OwnerEarningsTaxScreen(),
                scopeKey: ValueKey('earn_staff_$vpLabel'),
                forceFleetRole: FleetMemberRole.fleetStaff,
              ),
            );
            await tester.pumpAndSettle();
            expect(
              find.textContaining('Quyền truy cập bị giới hạn'),
              findsOneWidget,
            );
            _assertNoBannedTermsInRenderedTree(
              tester,
              'OwnerEarningsTaxScreen/Staff $vpLabel',
            );
          }, tag: 'OwnerEarningsTaxScreen $vpLabel');
        },
      );
    }
  });
}
