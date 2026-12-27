import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/app/app.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/app/router/app_router.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/features/growth/presentation/growth_hub_screen.dart';
import 'package:drivo_app/features/profile_settings/presentation/chat_inbox_screen.dart';
import 'package:drivo_app/features/profile_settings/presentation/notification_center_screen.dart';
import 'package:drivo_app/features/profile_settings/presentation/profile_settings_screen.dart';
import 'package:drivo_app/features/profile_settings/presentation/saved_vehicles_screen.dart';
import 'package:drivo_app/features/trust/presentation/trust_profile_screen.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const AppEnv _testDevEnv = AppEnv(
  environment: AppEnvironment.dev,
  appName: 'Drivo DEV',
  apiBaseUrl: 'https://api-dev.drivo.vn/v1',
  wsUrl: 'wss://ws-dev.drivo.vn/v1',
  mapStyleUrl: 'https://maps-dev.drivo.vn/style.json',
  supportHotline: '1900-0000-00',
  enableDebugBanner: false,
);

final class _OfflineTestHttpAdapter implements HttpClientAdapter {
  const _OfflineTestHttpAdapter();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Deterministic offline test adapter',
    );
  }

  @override
  void close({bool force = false}) {}
}

DrivoApiClient _offlineApiClient() {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3001/v1'))
    ..httpClientAdapter = const _OfflineTestHttpAdapter();
  return DrivoApiClient(
    config: const DrivoApiConfig(baseUrl: 'http://localhost:3001/v1'),
    dio: dio,
    enableLogging: false,
  );
}

ProviderContainer _createContainer() {
  return ProviderContainer(
    overrides: [
      appEnvProvider.overrideWithValue(_testDevEnv),
      authTokenStoreProvider.overrideWithValue(InMemoryAuthTokenStore()),
      drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
    ],
  );
}

Widget _wrapScreen(Widget child, {ProviderContainer? container}) {
  final app = MaterialApp(
    theme: DrivoTheme.forRole(DrivoUiRole.renter),
    locale: DrivoLocales.vi,
    supportedLocales: DrivoLocales.supported,
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      DrivoL10n.delegate,
      DrivoAppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: child,
  );
  if (container != null) {
    return UncontrolledProviderScope(container: container, child: app);
  }
  return ProviderScope(
    overrides: [
      appEnvProvider.overrideWithValue(_testDevEnv),
      authTokenStoreProvider.overrideWithValue(InMemoryAuthTokenStore()),
      drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
    ],
    child: app,
  );
}

void _assertZeroBannedTerms(WidgetTester tester, String screenLabel) {
  final bannedPatterns = <({String label, RegExp regex})>[
    (label: 'ZOTO', regex: RegExp(r'zoto', caseSensitive: false)),
    (
      label: 'Ví (banned wallet term)',
      regex: RegExp(
        r'(?:^|\s)v[íÍ](?:\s|$|[.,:;!?])|n[ạa]p\s+v[íi]|v[íi]\s+(?:ch[ủu]\s+xe|kh[áa]ch|drivo|ti[ềe]n)|\b(?:owner_wallet|renter_wallet)\b',
        caseSensitive: false,
      ),
    ),
    (
      label: 'giá cuối',
      regex: RegExp(r'gi[áa]\s+cu[ốo]i', caseSensitive: false),
    ),
    (label: '100%', regex: RegExp(r'100%')),
    (
      label: 'tuyệt đối',
      regex: RegExp(r'tuy[ệe]t\s+[đd][ốo]i', caseSensitive: false),
    ),
    (
      label: 'triệt để',
      regex: RegExp(r'tri[ệe]t\s+[đd][ểe]', caseSensitive: false),
    ),
    (
      label: '0 rủi ro',
      regex: RegExp(r'0\s*r[ủu]i\s*ro', caseSensitive: false),
    ),
  ];

  final allTexts = <String>[];
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    if (widget.data != null) {
      allTexts.add(widget.data!);
    }
    if (widget.textSpan != null) {
      allTexts.add(widget.textSpan!.toPlainText());
    }
  }
  for (final widget in tester.widgetList<RichText>(find.byType(RichText))) {
    allTexts.add(widget.text.toPlainText());
  }

  final combined = allTexts.join('\n');
  for (final pattern in bannedPatterns) {
    expect(
      pattern.regex.hasMatch(combined),
      isFalse,
      reason:
          'Screen $screenLabel contained banned term "${pattern.label}" in rendered UI text.',
    );
  }
}

void main() {
  group(
    'Cluster 3 — Trust, Growth, Account & 3 New Sub-Screens UI & Routing',
    () {
      testWidgets(
        'TrustProfileScreen hiển thị DrivoTrustScoreDial, ML v2 đơn nhất, 4 điều kiện Miễn cọc & gửi khiếu nại Luật 91/2025',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(_wrapScreen(const TrustProfileScreen()));
          await tester.pumpAndSettle();

          expect(find.byType(DrivoTrustScoreDial), findsOneWidget);
          expect(find.byType(DrivoTrustTierBadge), findsOneWidget);
          expect(
            find.byKey(const Key('trust_profile_summary_card')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('trust_ml_v2_reasons_card')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('trust_ml_v2_mode_badge')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('trust_ml_v2_trips_gate_progress')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('trust_behavioral_criteria_card')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('trust_zero_deposit_checklist_card')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('trust_human_review_card')),
            findsOneWidget,
          );

          _assertZeroBannedTerms(tester, 'TrustProfileScreen');

          await tester.ensureVisible(
            find.byKey(const Key('trust_appeal_input')),
          );
          await tester.enterText(
            find.byKey(const Key('trust_appeal_input')),
            'Tôi đã hoàn tất 5 chuyến đúng hẹn, đề nghị soát xét lại hạng tín nhiệm.',
          );
          await tester.ensureVisible(
            find.byKey(const Key('trust_appeal_submit_btn')),
          );
          await tester.tap(find.byKey(const Key('trust_appeal_submit_btn')));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('trust_appeal_receipt_text')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'GrowthHubScreen hiển thị Kho mã ưu đãi DRIVO, đa thành phố, DrivoVoucherTicketCard, giới thiệu & áp mã thành công',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(_wrapScreen(const GrowthHubScreen()));
          await tester.pumpAndSettle();

          expect(find.text('Kho mã ưu đãi DRIVO'), findsOneWidget);
          expect(find.byKey(const Key('growth_city_selector')), findsOneWidget);
          expect(find.byKey(const Key('growth_city_sgn')), findsOneWidget);
          expect(find.byKey(const Key('growth_city_han')), findsOneWidget);
          expect(find.byKey(const Key('growth_city_dad')), findsOneWidget);
          expect(
            find.byKey(const Key('growth_voucher_vault_card')),
            findsOneWidget,
          );
          expect(find.byType(DrivoVoucherTicketCard), findsNWidgets(3));
          expect(find.byKey(const Key('growth_referral_card')), findsOneWidget);
          expect(
            find.byKey(const Key('growth_copy_referral_btn')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('growth_repeat_renter_card')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('growth_antifraud_banner')),
            findsOneWidget,
          );

          _assertZeroBannedTerms(tester, 'GrowthHubScreen');

          await tester.tap(find.byKey(const Key('growth_apply_voucher_btn')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('growth_voucher_applied_text')),
            findsOneWidget,
          );

          await tester.tap(find.byKey(const Key('growth_city_han')));
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(const Key('growth_voucher_use_hanoi200k')),
          );
          await tester.tap(
            find.byKey(const Key('growth_voucher_use_hanoi200k')),
          );
          await tester.pumpAndSettle();
          expect(find.textContaining('HANOI200K'), findsWidgets);
        },
      );

      testWidgets(
        'ProfileSettingsScreen hiển thị hero card, 4 shortcut, menu DrivoSettingsMenuTile & điều hướng tới /r/notifications, /r/inbox, /r/saved',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final container = _createContainer();
          addTearDown(container.dispose);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: const DrivoApp(),
            ),
          );
          await tester.pumpAndSettle();

          // Mở tab Cá nhân (/r/account)
          await tester.tap(find.text('Cá nhân'));
          await tester.pumpAndSettle();

          expect(find.text('Drivo DEV · Khách thuê'), findsOneWidget);
          expect(
            find.byKey(const Key('appbar_switch_to_owner')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('profile_hero_card')), findsOneWidget);
          expect(
            find.byKey(const Key('profile_shortcut_saved')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('profile_shortcut_inbox')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('profile_shortcut_notifications')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('profile_open_trust_btn')),
            findsOneWidget,
          );
          expect(find.byType(DrivoSettingsMenuTile), findsWidgets);
          expect(
            find.byKey(const Key('profile_open_ekyc_btn')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('profile_open_passport_btn')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('profile_open_b2b_btn')), findsOneWidget);
          expect(
            find.byKey(const Key('profile_withdraw_marketing_switch')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('profile_delete_account_btn')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('profile_sign_out_btn')), findsOneWidget);

          _assertZeroBannedTerms(tester, 'ProfileSettingsScreen');

          final router = container.read(appRouterProvider);

          // 1. Điều hướng sang /r/notifications
          await tester.tap(
            find.byKey(const Key('profile_shortcut_notifications')),
          );
          await tester.pumpAndSettle();
          expect(
            router.routerDelegate.currentConfiguration.last.matchedLocation,
            '/r/notifications',
          );
          expect(find.byType(NotificationCenterScreen), findsOneWidget);
          router.pop();
          await tester.pumpAndSettle();

          // 2. Điều hướng sang /r/inbox -> chạm thread -> /trips/bk_mvp_demo_001/chat
          await tester.tap(find.byKey(const Key('profile_shortcut_inbox')));
          await tester.pumpAndSettle();
          expect(
            router.routerDelegate.currentConfiguration.last.matchedLocation,
            '/r/inbox',
          );
          expect(find.byType(ChatInboxScreen), findsOneWidget);

          await tester.tap(
            find.byKey(const Key('chat_thread_card_bk_mvp_demo_001')),
          );
          await tester.pumpAndSettle();
          expect(
            router.routerDelegate.currentConfiguration.last.matchedLocation,
            '/trips/bk_mvp_demo_001/chat',
          );
          router.pop();
          await tester.pumpAndSettle();
          router.pop();
          await tester.pumpAndSettle();

          // 3. Điều hướng sang /r/saved -> chạm thẻ xe -> /r/vehicles/veh_hcmc_vf6_01
          await tester.tap(find.byKey(const Key('profile_shortcut_saved')));
          await tester.pumpAndSettle();
          expect(
            router.routerDelegate.currentConfiguration.last.matchedLocation,
            '/r/saved',
          );
          expect(find.byType(SavedVehiclesScreen), findsOneWidget);

          await tester.tap(
            find.byKey(const Key('saved_vehicle_card_veh_hcmc_vf6_01')),
          );
          await tester.pumpAndSettle();
          expect(
            router.routerDelegate.currentConfiguration.last.matchedLocation,
            '/r/vehicles/veh_hcmc_vf6_01',
          );
        },
      );

      testWidgets(
        'NotificationCenterScreen lọc 5 kênh, Đọc tất cả, trạng thái trống & mở dialog chuyển vai trò Chủ xe',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final container = _createContainer();
          addTearDown(container.dispose);

          await tester.pumpWidget(
            _wrapScreen(const NotificationCenterScreen(), container: container),
          );
          await tester.pumpAndSettle();

          expect(find.text('Đọc tất cả'), findsOneWidget);
          expect(find.byKey(const Key('notif_filter_all')), findsOneWidget);
          expect(
            find.byKey(const Key('notif_filter_security')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('notif_filter_booking')), findsOneWidget);
          expect(find.byKey(const Key('notif_filter_chat')), findsOneWidget);
          expect(find.byKey(const Key('notif_filter_promo')), findsOneWidget);
          expect(
            find.byKey(const Key('notif_unread_dot_notif_owner_booking_01')),
            findsOneWidget,
          );

          _assertZeroBannedTerms(tester, 'NotificationCenterScreen');

          // Chạm thông báo đơn Chủ xe -> hiện hộp thoại xác nhận chuyển vai trò
          await tester.tap(
            find.byKey(const Key('notif_card_notif_owner_booking_01')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('notif_role_switch_dialog')),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const Key('notif_role_switch_cancel_btn')),
          );
          await tester.pumpAndSettle();
          expect(container.read(sessionProvider).activeRole, UserRole.renter);

          // Chạm lại & xác nhận chuyển sang Chủ xe
          await tester.tap(
            find.byKey(const Key('notif_card_notif_owner_booking_01')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const Key('notif_role_switch_confirm_btn')),
          );
          await tester.pumpAndSettle();
          expect(container.read(sessionProvider).activeRole, UserRole.owner);

          // Đọc tất cả + lọc Chưa đọc -> hiện DrivoEmptyStateCard
          await tester.tap(
            find.byKey(const Key('notifications_mark_all_read_btn')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('notif_unread_only_chip')));
          await tester.pumpAndSettle();
          expect(find.byType(DrivoEmptyStateCard), findsOneWidget);
        },
      );

      testWidgets(
        'ChatInboxScreen hiển thị cảnh báo BR-09, danh sách hội thoại & DrivoEmptyStateCard khi lọc trống',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(_wrapScreen(const ChatInboxScreen()));
          await tester.pumpAndSettle();

          expect(find.text('Hộp thư chuyến đi'), findsOneWidget);
          expect(
            find.byKey(const Key('chat_inbox_br09_banner')),
            findsOneWidget,
          );
          expect(find.text('#DRIVO-XP7'), findsOneWidget);
          expect(find.text('#DRIVO-VF8'), findsOneWidget);
          expect(
            find.byKey(const Key('chat_unread_badge_bk_mvp_demo_001')),
            findsOneWidget,
          );

          _assertZeroBannedTerms(tester, 'ChatInboxScreen');

          await tester.ensureVisible(
            find.byKey(const Key('inbox_filter_archived')),
          );
          await tester.tap(find.byKey(const Key('inbox_filter_archived')));
          await tester.pumpAndSettle();
          expect(find.byType(DrivoEmptyStateCard), findsOneWidget);
          expect(
            find.byKey(const Key('chat_inbox_empty_state')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'SavedVehiclesScreen hiển thị DrivoVehicleGalleryArtwork, giá Money VNĐ & DrivoEmptyStateCard khi bỏ lưu hết',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(_wrapScreen(const SavedVehiclesScreen()));
          await tester.pumpAndSettle();

          expect(find.text('Xe đã lưu'), findsOneWidget);
          expect(find.byType(DrivoVehicleGalleryArtwork), findsNWidgets(3));
          expect(find.textContaining('650.000 đ'), findsOneWidget);
          expect(find.textContaining('450.000 đ'), findsOneWidget);
          expect(find.textContaining('850.000 đ'), findsOneWidget);

          _assertZeroBannedTerms(tester, 'SavedVehiclesScreen');

          // Bỏ lưu toàn bộ 3 xe -> hiện DrivoEmptyStateCard
          await tester.tap(
            find.byKey(const Key('saved_unfavorite_btn_veh_hcmc_vf6_01')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const Key('saved_unfavorite_btn_veh_hcmc_vf3_02')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const Key('saved_unfavorite_btn_veh_hcmc_cx5_03')),
          );
          await tester.pumpAndSettle();

          expect(find.byType(DrivoEmptyStateCard), findsOneWidget);
          expect(
            find.byKey(const Key('saved_vehicles_empty_state')),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    'Zero RenderFlex Overflow Matrix — All 6 Screens at 360x800 & 412x915',
    () {
      Future<void> verifyAllScreensNoOverflow(
        WidgetTester tester,
        Size viewport,
      ) async {
        final capturedErrors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          capturedErrors.add(details);
        };

        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;

        final screens = <({String name, Widget widget})>[
          (name: 'TrustProfileScreen', widget: const TrustProfileScreen()),
          (name: 'GrowthHubScreen', widget: const GrowthHubScreen()),
          (
            name: 'ProfileSettingsScreen',
            widget: const Scaffold(body: ProfileSettingsScreen()),
          ),
          (
            name: 'NotificationCenterScreen',
            widget: const NotificationCenterScreen(),
          ),
          (name: 'ChatInboxScreen', widget: const ChatInboxScreen()),
          (name: 'SavedVehiclesScreen', widget: const SavedVehiclesScreen()),
        ];

        try {
          for (final entry in screens) {
            final container = _createContainer();
            await tester.pumpWidget(
              _wrapScreen(entry.widget, container: container),
            );
            await tester.pumpAndSettle();

            final scrollables = find.byType(Scrollable);
            if (scrollables.evaluate().isNotEmpty) {
              await tester.drag(scrollables.first, const Offset(0, -320));
              await tester.pumpAndSettle();
            }

            _assertZeroBannedTerms(tester, entry.name);
            container.dispose();
          }
        } finally {
          FlutterError.onError = previousOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }

        expect(
          capturedErrors,
          isEmpty,
          reason:
              'RenderFlex overflow or layout error at $viewport:\n'
              '${capturedErrors.map((e) => e.exceptionAsString()).join('\n')}',
        );
      }

      testWidgets(
        'Tất cả 6 màn hình Cluster 3 đạt 0 RenderFlex overflow tại 360x800',
        (tester) async {
          await verifyAllScreensNoOverflow(tester, const Size(360, 800));
        },
      );

      testWidgets(
        'Tất cả 6 màn hình Cluster 3 đạt 0 RenderFlex overflow tại 412x915',
        (tester) async {
          await verifyAllScreensNoOverflow(tester, const Size(412, 915));
        },
      );
    },
  );
}
