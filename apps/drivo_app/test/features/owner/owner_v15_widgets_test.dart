import 'package:drivo_app/features/owner/owner_feature_exports.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrapApp(
  Widget child, {
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
}) {
  return ProviderScope(
    child: MaterialApp(
      locale: DrivoLocales.vi,
      supportedLocales: DrivoLocales.supported,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        DrivoL10n.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: DrivoTheme.forRole(DrivoUiRole.owner, brightness: brightness),
      builder: (context, inner) {
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: inner ?? const SizedBox.shrink(),
        );
      },
      home: child,
    ),
  );
}

void main() {
  group(
    'Alchemist-ready V1.5 Golden Cards (vi/en · Light/Dark · 1.35x text)',
    () {
      testWidgets(
        'OwnerPnlDashboardCard renders cleanly in VI/EN Light/Dark 1.35x',
        (tester) async {
          for (final scenario
              in <({String locale, Brightness brightness, double scale})>[
                (locale: 'vi', brightness: Brightness.light, scale: 1.0),
                (locale: 'en', brightness: Brightness.dark, scale: 1.0),
                (locale: 'vi', brightness: Brightness.light, scale: 1.35),
              ]) {
            await tester.pumpWidget(
              _wrapApp(
                Scaffold(
                  body: SingleChildScrollView(
                    child: SizedBox(
                      width: 344,
                      child: OwnerPnlDashboardCard(
                        vehicleTitle: 'VinFast VF 8 Plus 2025',
                        licensePlate: '51K-882.19',
                        periodLabel: '12/2026',
                        branchName: 'Quận 1',
                        onPlatformRevenue: const Money.vnd(24300000),
                        offPlatformRevenue: const Money.vnd(5400000),
                        platformCommission: const Money.vnd(1458000),
                        withholdingTaxNd117: const Money.vnd(2430000),
                        operatingCosts: const Money.vnd(3000000),
                        netProfit: const Money.vnd(22812000),
                        utilizationPercent: 73.3,
                        bookedDays: 22,
                        availableDays: 30,
                        tripsCount: 9,
                        localeCode: scenario.locale,
                      ),
                    ),
                  ),
                ),
                brightness: scenario.brightness,
                textScale: scenario.scale,
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('VinFast VF 8 Plus 2025'), findsOneWidget);
            expect(tester.takeException(), isNull);
          }
        },
      );

      testWidgets(
        'OwnerGpsTrackingCard renders cleanly for <L3 coarse and >=L3 realtime',
        (tester) async {
          for (final scenario
              in <
                ({
                  String locale,
                  Brightness brightness,
                  double scale,
                  SecurityAlertLevel level,
                  TrackingRefreshMode mode,
                })
              >[
                (
                  locale: 'vi',
                  brightness: Brightness.light,
                  scale: 1.0,
                  level: SecurityAlertLevel.l0,
                  mode: TrackingRefreshMode.coarseP2pInterval,
                ),
                (
                  locale: 'en',
                  brightness: Brightness.dark,
                  scale: 1.0,
                  level: SecurityAlertLevel.l3,
                  mode: TrackingRefreshMode.realtimeWebSocket,
                ),
                (
                  locale: 'vi',
                  brightness: Brightness.light,
                  scale: 1.35,
                  level: SecurityAlertLevel.l4,
                  mode: TrackingRefreshMode.realtimeWebSocket,
                ),
              ]) {
            await tester.pumpWidget(
              _wrapApp(
                Scaffold(
                  body: SingleChildScrollView(
                    child: SizedBox(
                      width: 344,
                      child: OwnerGpsTrackingCard(
                        vehicleTitle: 'VinFast VF 8 Plus 2025',
                        licensePlate: '51K-882.19',
                        gpsDeviceId: 'GPS-4G-VF8-88219',
                        alertLevel: scenario.level,
                        theftRiskScore: scenario.level.triggersRealtimeTracking
                            ? 86
                            : 14,
                        refreshMode: scenario.mode,
                        coarseRefreshMinutes: 15,
                        zoneLabel: 'Quận 1 · TP.HCM',
                        speedKmh: 42,
                        batteryPercent: 86,
                        lastUpdatedLabel: '13/12/2026 10:30',
                        localeCode: scenario.locale,
                      ),
                    ),
                  ),
                ),
                brightness: scenario.brightness,
                textScale: scenario.scale,
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('VinFast VF 8 Plus 2025'), findsOneWidget);
            expect(tester.takeException(), isNull);
          }
        },
      );
    },
  );

  group('V1.5 Owner Screens Widget Tests', () {
    testWidgets(
      'OwnerTeamScreen switches roles, segments, and runs foreground GPS check-in',
      (tester) async {
        await tester.pumpWidget(_wrapApp(const OwnerTeamScreen()));
        await tester.pumpAndSettle();

        expect(find.textContaining('Chi nhánh TP.HCM'), findsOneWidget);

        // Switch to Staff Dispatch segment
        await tester.tap(find.text('Giao ca GPS'));
        await tester.pumpAndSettle();

        final acceptBtn = find.byKey(
          const Key('staff_checkin_accept_assign-2026-001'),
        );
        final listScrollable = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          acceptBtn,
          200,
          scrollable: listScrollable,
        );
        await tester.ensureVisible(acceptBtn);
        await tester.pumpAndSettle();
        await tester.tap(acceptBtn);
        await tester.pumpAndSettle();

        expect(find.textContaining('Check-in nhận ca'), findsWidgets);

        // Switch to Audit Log segment
        final auditLogTab = find.text('Audit Log');
        await tester.scrollUntilVisible(
          auditLogTab,
          -300,
          scrollable: listScrollable,
        );
        await tester.ensureVisible(auditLogTab);
        await tester.pumpAndSettle();
        await tester.tap(auditLogTab);
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Nhật ký kiểm toán bất biến'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'OwnerPnlSaasScreen renders P&L cards, DPA gate and Zero-Deposit section',
      (tester) async {
        await tester.pumpWidget(_wrapApp(const OwnerPnlSaasScreen()));
        await tester.pumpAndSettle();

        expect(find.byType(OwnerPnlDashboardCard), findsWidgets);

        // Switch to DPA & Private Orders tab -> verify DPA gate warning
        await tester.tap(find.text('DPA & Khách riêng'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('private_order_dpa_gate_warning')),
          findsOneWidget,
        );

        // Sign DPA -> unlocks private order form
        final signBtn = find.byKey(const Key('dpa_sign_submit_btn'));
        final listScrollable = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          signBtn,
          200,
          scrollable: listScrollable,
        );
        await tester.ensureVisible(signBtn);
        await tester.pumpAndSettle();
        await tester.tap(signBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('dpa_signed_status_text')), findsOneWidget);

        // Switch to Zero-Deposit tab -> verify non-GPS switch is disabled
        final zeroDepositTab = find.text('Miễn cọc (BR-11)');
        await tester.scrollUntilVisible(
          zeroDepositTab,
          -300,
          scrollable: listScrollable,
        );
        await tester.ensureVisible(zeroDepositTab);
        await tester.pumpAndSettle();
        await tester.tap(zeroDepositTab);
        await tester.pumpAndSettle();

        final noGpsSwitch = find.byKey(
          const Key('zero_deposit_switch_veh-hcm-003'),
        );
        await tester.scrollUntilVisible(
          noGpsSwitch,
          250,
          scrollable: listScrollable,
        );
        final switchWidget = tester.widget<SwitchListTile>(noGpsSwitch);
        expect(switchWidget.onChanged, isNull);
      },
    );

    testWidgets(
      'OwnerTrackingScreen starts in coarse mode and upgrades to WS realtime at L3',
      (tester) async {
        await tester.pumpWidget(_wrapApp(const OwnerTrackingScreen()));
        await tester.pumpAndSettle();

        expect(find.byType(OwnerGpsTrackingCard), findsOneWidget);

        final listScrollable = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        final wsStatus = find.byKey(const Key('tracking_ws_status_text'));
        await tester.scrollUntilVisible(
          wsStatus,
          200,
          scrollable: listScrollable,
        );
        expect(
          find.textContaining('Trạng thái WebSocket: ĐANG TẮT'),
          findsOneWidget,
        );

        final l3Chip = find.byKey(const Key('tracking_sim_level_L3'));
        await tester.scrollUntilVisible(
          l3Chip,
          200,
          scrollable: listScrollable,
        );
        await tester.ensureVisible(l3Chip);
        await tester.pumpAndSettle();
        await tester.tap(l3Chip);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.textContaining('ĐÃ KẾT NỐI REALTIME'), findsOneWidget);
      },
    );

    testWidgets(
      'OwnerFinesCenterScreen shows Fine Support Pilot Circuit Breaker and trips at 85%',
      (tester) async {
        await tester.pumpWidget(_wrapApp(const OwnerFinesCenterScreen()));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('fine_support_pilot_card')),
          findsOneWidget,
        );

        final tripBtn = find.byKey(const Key('fine_pilot_sim_85_btn'));
        final listScrollable = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          tripBtn,
          200,
          scrollable: listScrollable,
        );
        await tester.tap(tripBtn);
        await tester.pumpAndSettle();

        expect(find.textContaining('Chưa bật thí điểm'), findsWidgets);
      },
    );

    testWidgets('OwnerDashboardScreen exposes V1.5 quick-nav chips', (
      tester,
    ) async {
      final routes = <String>[];
      await tester.pumpWidget(
        _wrapApp(
          Scaffold(body: OwnerDashboardScreen(onNavigateRoute: routes.add)),
        ),
      );
      await tester.pumpAndSettle();

      final listScrollable = find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first;
      for (final entry in <({Key key, String expectedRoute})>[
        (key: const Key('owner_nav_team'), expectedRoute: '/o/team'),
        (key: const Key('owner_nav_pnl'), expectedRoute: '/o/pnl'),
        (key: const Key('owner_nav_tracking'), expectedRoute: '/o/tracking'),
      ]) {
        final chip = find.byKey(entry.key);
        await tester.scrollUntilVisible(chip, 200, scrollable: listScrollable);
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pump();
        expect(routes, contains(entry.expectedRoute));
      }
    });
  });
}
