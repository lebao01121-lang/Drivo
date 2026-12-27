import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/core/config/feature_flags_provider.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/features/b2b_driver/b2b_driver_feature_exports.dart';
import 'package:drivo_app/features/chauffeur/chauffeur_feature_exports.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final class _OfflineCluster3Adapter implements HttpClientAdapter {
  const _OfflineCluster3Adapter();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Deterministic offline Cluster 3 expansion UI test adapter',
    );
  }

  @override
  void close({bool force = false}) {}
}

DrivoApiClient _createOfflineClient() {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://offline-c3-expansion.drivo.test/v1',
      connectTimeout: const Duration(milliseconds: 20),
      receiveTimeout: const Duration(milliseconds: 20),
    ),
  )..httpClientAdapter = const _OfflineCluster3Adapter();
  return DrivoApiClient(
    config: const DrivoApiConfig(
      baseUrl: 'https://offline-c3-expansion.drivo.test/v1',
      connectTimeout: Duration(milliseconds: 20),
      receiveTimeout: Duration(milliseconds: 20),
    ),
    dio: dio,
  );
}

const List<String> _bannedUiTerms = <String>[
  'ZOTO',
  'Ví Chủ xe',
  'Ví khách',
  'Nạp ví',
  'Ví Drivo',
  'giá cuối',
  '100%',
  'tuyệt đối',
  'triệt để',
  '0 rủi ro',
];

void _expectNoBannedTerms(WidgetTester tester) {
  final allTexts = tester
      .widgetList<Text>(find.byType(Text))
      .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '')
      .join('\n');
  final lower = allTexts.toLowerCase();
  for (final term in _bannedUiTerms) {
    expect(
      lower,
      isNot(contains(term.toLowerCase())),
      reason: 'Phát hiện cụm từ bị cấm "$term" trong cây UI hiển thị.',
    );
  }
  // Đảm bảo không xuất hiện "Ví" tích cực (chỉ cho phép khuyến cáo phủ định từ hợp đồng domain "không dùng ví nội bộ").
  final withoutNegatedDisclaimer = allTexts.replaceAll(
    RegExp(r'không\s+dùng\s+ví\s+nội\s+bộ', caseSensitive: false),
    '',
  );
  expect(
    RegExp(
      r'(?:^|\s)ví(?:\s|$|[.,:;!?)])',
      caseSensitive: false,
    ).hasMatch(withoutNegatedDisclaimer),
    isFalse,
    reason: 'Không được hiển thị từ cấm "Ví" trên giao diện DRIVO.',
  );
}

Widget _wrapScreen(Widget child, {Locale locale = DrivoLocales.vi}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      drivoApiClientProvider.overrideWithValue(_createOfflineClient()),
    ],
    child: MaterialApp(
      theme: DrivoTheme.forRole(DrivoUiRole.renter),
      locale: locale,
      supportedLocales: DrivoLocales.supported,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        DrivoL10n.delegate,
        DrivoAppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: child,
    ),
  );
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  final scrollable = find
      .descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.scrollUntilVisible(target, 240, scrollable: scrollable);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

Future<void> _sweepScrollListView(WidgetTester tester) async {
  final listFinder = find.byType(ListView);
  if (listFinder.evaluate().isEmpty) {
    return;
  }
  for (var i = 0; i < 6; i++) {
    await tester.drag(listFinder.first, const Offset(0, -450));
    await tester.pumpAndSettle();
  }
  for (var i = 0; i < 6; i++) {
    await tester.drag(listFinder.first, const Offset(0, 450));
    await tester.pumpAndSettle();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Cluster 3 Expansion & Corporate V2.0 UI Redesign', () {
    testWidgets(
      'ChauffeurBookingScreen renders DRIVO brand AppBar, ND 158 emerald banner, floating inputs, fare summary & DrivoGradientPillButton',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(_wrapScreen(const ChauffeurBookingScreen()));
        await tester.pumpAndSettle();

        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.backgroundColor, DrivoCheckoutTokens.surfaceWhite);
        expect(appBar.elevation, 0);

        final banner = tester.widget<DrivoTrustNoticeBanner>(
          find.byKey(const Key('chauffeur_nd158_banner')),
        );
        expect(banner.tone, DrivoNoticeTone.emerald);
        expect(
          find.byKey(const Key('chauffeur_yellow_plate_badge')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('chauffeur_driver_hours_indicator')),
          findsOneWidget,
        );
        expect(find.byType(DrivoSectionCard), findsWidgets);
        expect(find.byType(DrivoTripStatusPill), findsWidgets);

        final pickupFinder = find.byKey(const Key('chauffeur_pickup_field'));
        await _scrollTo(tester, pickupFinder);
        final pickupField = tester.widget<TextField>(pickupFinder);
        final dropoffFinder = find.byKey(const Key('chauffeur_dropoff_field'));
        await _scrollTo(tester, dropoffFinder);
        final dropoffField = tester.widget<TextField>(dropoffFinder);
        expect(
          pickupField.decoration?.floatingLabelBehavior,
          FloatingLabelBehavior.always,
        );
        expect(
          dropoffField.decoration?.floatingLabelBehavior,
          FloatingLabelBehavior.always,
        );

        final fareSummary = find.byKey(
          const Key('chauffeur_fare_summary_card'),
        );
        await _scrollTo(tester, fareSummary);
        expect(fareSummary, findsOneWidget);

        final contractCard = find.byKey(
          const Key('chauffeur_bilingual_contract_card'),
        );
        await _scrollTo(tester, contractCard);
        expect(find.byType(DrivoOfficialSealArtwork), findsOneWidget);

        final submitBtn = find.byKey(const Key('chauffeur_submit_booking_btn'));
        await _scrollTo(tester, submitBtn);
        expect(find.byType(DrivoGradientPillButton), findsOneWidget);
        expect(tester.widget<FilledButton>(submitBtn), isNotNull);

        _expectNoBannedTerms(tester);
      },
    );

    testWidgets(
      'EmptyLegScreen renders whole-vehicle charter info banner, corridor filter pills, mode badge & untouched ChauffeurEmptyLegCard',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(_wrapScreen(const EmptyLegScreen()));
        await tester.pumpAndSettle();

        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.backgroundColor, DrivoCheckoutTokens.surfaceWhite);
        expect(appBar.elevation, 0);

        final guardBanner = tester.widget<DrivoTrustNoticeBanner>(
          find.byKey(const Key('empty_leg_whole_vehicle_guard_banner')),
        );
        expect(guardBanner.tone, DrivoNoticeTone.info);
        expect(guardBanner.title, contains('WHOLE_VEHICLE_CHARTER_ONLY'));

        expect(
          find.byKey(const Key('empty_leg_match_mode_badge')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('empty_leg_city_ALL')), findsOneWidget);
        expect(find.byKey(const Key('empty_leg_city_SGN')), findsOneWidget);
        expect(find.byKey(const Key('empty_leg_city_HAN')), findsOneWidget);
        expect(find.byType(ChauffeurEmptyLegCard), findsWidgets);

        await tester.tap(find.byKey(const Key('empty_leg_city_HAN')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('empty_leg_card_el-han-halong-02')),
          findsOneWidget,
        );
        _expectNoBannedTerms(tester);
      },
    );

    testWidgets(
      'RfqEventsScreen renders emerald fleet banner, floating-label form inputs, quote list cards & DrivoGradientPillButton submit CTA',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(_wrapScreen(const RfqEventsScreen()));
        await tester.pumpAndSettle();

        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.backgroundColor, DrivoCheckoutTokens.surfaceWhite);
        expect(appBar.elevation, 0);

        final complianceBanner = tester.widget<DrivoTrustNoticeBanner>(
          find.byKey(const Key('rfq_nd158_compliance_banner')),
        );
        expect(complianceBanner.tone, DrivoNoticeTone.emerald);

        for (final key in const <Key>[
          Key('rfq_title_field'),
          Key('rfq_stops_field'),
          Key('rfq_passengers_field'),
          Key('rfq_fleet_count_field'),
          Key('rfq_event_dates_field'),
        ]) {
          final field = tester.widget<TextField>(find.byKey(key));
          expect(
            field.decoration?.floatingLabelBehavior,
            FloatingLabelBehavior.always,
          );
        }

        await tester.enterText(
          find.byKey(const Key('rfq_title_field')),
          'Hội nghị Khách hàng Doanh nghiệp SGN',
        );
        await tester.enterText(
          find.byKey(const Key('rfq_fleet_count_field')),
          '2',
        );

        final submitBtn = find.byKey(const Key('rfq_submit_btn'));
        await _scrollTo(tester, submitBtn);
        expect(find.byType(DrivoGradientPillButton), findsOneWidget);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        final firstQuoteCard = find.byKey(const Key('rfq_card_rfq-2026-001'));
        await _scrollTo(tester, firstQuoteCard);
        expect(firstQuoteCard, findsOneWidget);
        _expectNoBannedTerms(tester);
      },
    );

    testWidgets(
      'B2bDriverHubScreen renders VAT & Cost Center emerald banner, shift status pill, untouched B2bDriverTripCard & handover CTA',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final handoverNavs = <String>[];
        final keyNavs = <String>[];
        await tester.pumpWidget(
          _wrapScreen(
            B2bDriverHubScreen(
              onNavigateHandover: handoverNavs.add,
              onNavigateDigitalKey: keyNavs.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.backgroundColor, DrivoCheckoutTokens.surfaceWhite);
        expect(appBar.elevation, 0);

        final vatBanner = tester.widget<DrivoTrustNoticeBanner>(
          find.byKey(const Key('b2b_vat_cost_center_banner')),
        );
        expect(vatBanner.tone, DrivoNoticeTone.emerald);
        expect(vatBanner.title, contains('is_b2b_vat_ready'));

        final initialShiftPill = tester.widget<DrivoTripStatusPill>(
          find.byKey(const Key('b2b_driver_shift_status_pill')),
        );
        expect(initialShiftPill.tone, DrivoNoticeTone.warning);

        // Chấp nhận lời mời & hoàn tất BR-01 -> Ca lái chuyển sang emerald
        final acceptBtn = find.byKey(
          const Key('b2b_accept_invite_b2b-inv-2026-01'),
        );
        await _scrollTo(tester, acceptBtn);
        await tester.tap(acceptBtn);
        await tester.pumpAndSettle();

        final kycBtn = find.byKey(const Key('b2b_complete_personal_kyc_btn'));
        await _scrollTo(tester, kycBtn);
        await tester.tap(kycBtn);
        await tester.pumpAndSettle();

        await tester.drag(find.byType(ListView).first, const Offset(0, 1200));
        await tester.pumpAndSettle();
        final readyShiftPillFinder = find.byKey(
          const Key('b2b_driver_shift_status_pill'),
        );
        await tester.ensureVisible(readyShiftPillFinder);
        final readyShiftPill = tester.widget<DrivoTripStatusPill>(
          readyShiftPillFinder,
        );
        expect(readyShiftPill.tone, DrivoNoticeTone.emerald);

        // Kiểm tra nút điều hướng bàn giao nhanh & thẻ B2bDriverTripCard nguyên bản
        final quickHandoverBtn = find.byKey(
          const Key('b2b_quick_handover_cta'),
        );
        await _scrollTo(tester, quickHandoverBtn);
        expect(quickHandoverBtn, findsOneWidget);
        await tester.tap(quickHandoverBtn);
        await tester.pumpAndSettle();
        expect(handoverNavs, contains('bk-b2b-2026-01'));

        final tripCard = find.byKey(const Key('b2b_trip_card_bk-b2b-2026-01'));
        await _scrollTo(tester, tripCard);
        expect(find.byType(B2bDriverTripCard), findsWidgets);
        _expectNoBannedTerms(tester);
      },
    );

    for (final viewport in const <Size>[Size(360, 800), Size(412, 915)]) {
      testWidgets(
        '0 RenderFlex overflow across all 4 Expansion V2.0 screens at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final capturedErrors = <FlutterErrorDetails>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            capturedErrors.add(details);
          };

          try {
            // 1. ChauffeurBookingScreen
            await tester.pumpWidget(
              _wrapScreen(const ChauffeurBookingScreen()),
            );
            await tester.pumpAndSettle();
            await _sweepScrollListView(tester);
            _expectNoBannedTerms(tester);

            // 2. EmptyLegScreen
            await tester.pumpWidget(_wrapScreen(const EmptyLegScreen()));
            await tester.pumpAndSettle();
            await _sweepScrollListView(tester);
            _expectNoBannedTerms(tester);

            // 3. RfqEventsScreen
            await tester.pumpWidget(_wrapScreen(const RfqEventsScreen()));
            await tester.pumpAndSettle();
            await _sweepScrollListView(tester);
            _expectNoBannedTerms(tester);

            // 4. B2bDriverHubScreen
            await tester.pumpWidget(
              _wrapScreen(
                B2bDriverHubScreen(
                  onNavigateHandover: (_) {},
                  onNavigateDigitalKey: (_) {},
                ),
              ),
            );
            await tester.pumpAndSettle();
            await _sweepScrollListView(tester);
            _expectNoBannedTerms(tester);
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(
            capturedErrors,
            isEmpty,
            reason:
                'Phát hiện lỗi bố cục/overflow tại ${viewport.width.toInt()}x${viewport.height.toInt()}: '
                '${capturedErrors.map((e) => e.exceptionAsString()).join(' | ')}',
          );
        },
      );
    }

    testWidgets(
      'All 4 screens render DrivoEmptyStateCard when V2.0 feature flags are disabled',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final cases = <({String flagKey, Widget screen})>[
          (
            flagKey: DrivoFeatureFlagKeys.v20ChauffeurYellowPlate,
            screen: const ChauffeurBookingScreen(),
          ),
          (
            flagKey: DrivoFeatureFlagKeys.v20EmptyLegCharter,
            screen: const EmptyLegScreen(),
          ),
          (
            flagKey: DrivoFeatureFlagKeys.v20RfqEvents,
            screen: const RfqEventsScreen(),
          ),
          (
            flagKey: DrivoFeatureFlagKeys.v20B2bPortal,
            screen: const B2bDriverHubScreen(),
          ),
        ];

        for (final entry in cases) {
          final container = ProviderContainer(
            overrides: [
              drivoApiClientProvider.overrideWithValue(_createOfflineClient()),
            ],
          );
          addTearDown(container.dispose);
          container
              .read(featureFlagsProvider.notifier)
              .setFlagOverride(entry.flagKey, false);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: DrivoTheme.forRole(DrivoUiRole.renter),
                locale: DrivoLocales.vi,
                supportedLocales: DrivoLocales.supported,
                localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                  DrivoL10n.delegate,
                  DrivoAppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                home: entry.screen,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(DrivoEmptyStateCard), findsOneWidget);
          _expectNoBannedTerms(tester);
        }
      },
    );
  });
}
