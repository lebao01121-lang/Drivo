import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/app/app.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/app/router/app_router.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/features/auth/presentation/auth_screen.dart';
import 'package:drivo_app/features/renter/discovery/application/renter_home_notifier.dart';
import 'package:drivo_app/features/renter/discovery/presentation/renter_home_screen.dart';
import 'package:drivo_app/features/renter/discovery/presentation/vehicle_search_list_screen.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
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

final class _OfflineHomeHttpAdapter implements HttpClientAdapter {
  const _OfflineHomeHttpAdapter();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Offline renter home widget test',
    );
  }

  @override
  void close({bool force = false}) {}
}

DrivoApiClient _offlineApiClient() {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3001/v1'))
    ..httpClientAdapter = const _OfflineHomeHttpAdapter();
  return DrivoApiClient(
    config: const DrivoApiConfig(baseUrl: 'http://localhost:3001/v1'),
    dio: dio,
    enableLogging: false,
  );
}

ProviderContainer _createTestContainer() {
  return ProviderContainer(
    overrides: [
      appEnvProvider.overrideWithValue(_testDevEnv),
      authTokenStoreProvider.overrideWithValue(InMemoryAuthTokenStore()),
      drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
    ],
  );
}

void main() {
  group('RenterHomeScreen (/r/explore) — 1:1 UI, Compliance & 5-Tab Shell', () {
    testWidgets(
      'hiển thị đầy đủ 6 khối Trang chủ, 3 thẻ xe chuẩn VNĐ, 6 chip lọc, 5 tab đáy & tuyệt đối không có ZOTO/100%',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = _createTestContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const DrivoApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Block 1 — Personalized Header
        expect(find.text('TP. Hồ Chí Minh'), findsOneWidget);
        expect(find.text('Chào Duy! 👋'), findsOneWidget);
        expect(find.textContaining('Tín nhiệm eKYC'), findsOneWidget);
        expect(find.textContaining('98/100'), findsOneWidget);
        expect(find.byKey(const Key('home_notification_btn')), findsOneWidget);
        expect(find.byKey(const Key('home_avatar_btn')), findsOneWidget);

        // Block 2 — Hero Search Card
        expect(find.text('Bạn muốn đi đâu hôm nay?'), findsOneWidget);
        expect(
          find.text('Tìm xe tự lái & xe điện, không giữ cọc'),
          findsOneWidget,
        );
        expect(
          find.text('Điểm nhận: Quận 2, TP. Thủ Đức, TP.HCM'),
          findsOneWidget,
        );
        expect(find.text('Hỗ trợ giao xe tận nơi'), findsOneWidget);
        expect(
          find.text('08:00, 15/12 — 18:00, 18/12 (3 ngày)'),
          findsOneWidget,
        );
        expect(find.text('Miễn thế chấp tiền mặt (Zero Cọc)'), findsOneWidget);
        final zeroDepositSwitch = tester.widget<Switch>(
          find.byKey(const Key('home_zero_deposit_switch')),
        );
        expect(zeroDepositSwitch.value, isTrue);
        expect(find.text('TÌM XE NGAY'), findsOneWidget);

        // Block 3 — 5 Quick Service Icons
        expect(find.text('HOT'), findsOneWidget);
        expect(find.text('Xe điện ⚡'), findsOneWidget);
        expect(find.text('Tiện chuyến\n(-50%)'), findsOneWidget);
        expect(find.text('Thuê tháng'), findsOneWidget);

        // Block 4 — DRIVO ZERO CỌC Brand Banner (compliance: ZERO ZOTO, ZERO 100%)
        expect(find.textContaining('DRIVO ZERO CỌC'), findsOneWidget);
        expect(
          find.textContaining('Bảo hiểm vật chất MIC theo chuyến'),
          findsOneWidget,
        );
        expect(find.textContaining('ZOTO'), findsNothing);
        expect(find.textContaining('zoto'), findsNothing);
        expect(find.textContaining('100%'), findsNothing);

        // Block 5 — 6 Quick Filter Chips (tất cả 6 chip hiện diện trong cây widget & cuộn ngang mượt)
        expect(find.byKey(const Key('quick_filter_nearby')), findsOneWidget);
        expect(find.byKey(const Key('quick_filter_ev')), findsOneWidget);
        expect(
          find.byKey(const Key('quick_filter_zero_deposit')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('quick_filter_instant_book')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('quick_filter_seven_seats')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('quick_filter_under_600k')),
          findsOneWidget,
        );

        // Block 6 — Nearby Vehicle Carousel (3 signature cars & VND prices)
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -340),
        );
        await tester.pumpAndSettle();

        expect(find.text('Xe trống đặt ngay gần bạn'), findsOneWidget);
        expect(find.text('Xem tất cả →'), findsOneWidget);
        expect(find.byType(DrivoVehicleIllustration), findsWidgets);

        expect(find.text('VinFast VF 6 Plus\n(2024)'), findsOneWidget);
        expect(find.textContaining('650.000 đ'), findsOneWidget);
        expect(find.text('VinFast VF 3 Base\n(2024)'), findsOneWidget);
        expect(find.textContaining('450.000 đ'), findsOneWidget);

        // Cuộn ngang băng chuyền để kiểm tra thẻ thứ 3 (Mazda CX-5 Premium)
        await tester.drag(
          find.byKey(const Key('home_nearby_vehicles_carousel')),
          const Offset(-240, 0),
        );
        await tester.pumpAndSettle();
        expect(find.text('Mazda CX-5 Premium\n(2023)'), findsOneWidget);
        expect(find.textContaining('850.000 đ'), findsOneWidget);

        // 5-Tab Bottom Navigation Bar
        expect(find.byKey(const Key('renter_bottom_nav_bar')), findsOneWidget);
        expect(find.text('Trang chủ'), findsOneWidget);
        expect(find.text('Bản đồ'), findsOneWidget);
        expect(find.text('Chuyến đi'), findsOneWidget);
        expect(find.text('Ưu đãi'), findsOneWidget);
        expect(find.text('Cá nhân'), findsOneWidget);
      },
    );

    testWidgets(
      'lọc trực tiếp theo chip Xe điện EV ⚡, Dưới 600k, 7 chỗ & công tắc Zero Cọc',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = _createTestContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const DrivoApp(),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Chọn chip `Xe điện EV ⚡` -> ẩn Mazda CX-5, giữ VinFast VF 6 Plus & VF 3 Base
        await tester.tap(find.byKey(const Key('quick_filter_ev')));
        await tester.pumpAndSettle();

        final evVehicles = container
            .read(renterHomeNotifierProvider)
            .filteredVehicles;
        expect(evVehicles.map((v) => v.id), <String>[
          'veh_hcmc_vf6_01',
          'veh_hcmc_vf3_02',
        ]);
        expect(find.text('VinFast VF 6 Plus\n(2024)'), findsOneWidget);
        expect(find.text('VinFast VF 3 Base\n(2024)'), findsOneWidget);
        expect(find.text('Mazda CX-5 Premium\n(2023)'), findsNothing);

        // 2. Cuộn ngang thanh chip & chọn `Dưới 600k` -> hiển thị VinFast VF 3 Base (450.000 đ)
        await tester.drag(
          find.byKey(const Key('home_quick_filters_scroll')),
          const Offset(-320, 0),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('quick_filter_under_600k')),
        );
        await tester.tap(find.byKey(const Key('quick_filter_under_600k')));
        await tester.pumpAndSettle();

        final under600kVehicles = container
            .read(renterHomeNotifierProvider)
            .filteredVehicles;
        expect(under600kVehicles.map((v) => v.id), <String>['veh_hcmc_vf3_02']);
        expect(find.text('VinFast VF 3 Base\n(2024)'), findsOneWidget);
        expect(find.text('VinFast VF 6 Plus\n(2024)'), findsNothing);

        // 3. Chọn `7 chỗ` & bật/tắt công tắc `Miễn thế chấp tiền mặt (Zero Cọc)`
        await tester.tap(find.byKey(const Key('quick_filter_seven_seats')));
        await tester.pumpAndSettle();
        expect(
          container.read(renterHomeNotifierProvider).filteredVehicles.length,
          1,
        );

        await tester.ensureVisible(
          find.byKey(const Key('home_zero_deposit_switch')),
        );
        await tester.tap(find.byKey(const Key('home_zero_deposit_switch')));
        await tester.pumpAndSettle();
        expect(
          container.read(renterHomeNotifierProvider).criteria.zeroDepositOnly,
          isFalse,
        );
        expect(
          container.read(renterHomeNotifierProvider).filteredVehicles.length,
          2,
        );

        // Bật lại Zero Cọc -> lọc còn xe 7 chỗ hỗ trợ Zero Cọc
        await tester.tap(find.byKey(const Key('home_zero_deposit_switch')));
        await tester.pumpAndSettle();
        expect(
          container.read(renterHomeNotifierProvider).criteria.zeroDepositOnly,
          isTrue,
        );
        expect(
          container.read(renterHomeNotifierProvider).filteredVehicles.length,
          1,
        );
      },
    );

    testWidgets(
      'mở BottomSheet Có tài xế, Thuê tháng, Chọn khu vực (Hà Nội V1.5) & chạm thẻ xe -> /r/vehicles/:id',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2220);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = _createTestContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const DrivoApp(),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Chọn khu vực -> hiển thị nhãn Lộ trình V1.5 cho Hà Nội
        await tester.tap(find.byKey(const Key('home_area_selector_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('area_selector_sheet_title')),
          findsOneWidget,
        );
        expect(find.text('Hà Nội'), findsOneWidget);
        expect(find.text('Lộ trình V1.5'), findsWidgets);
        Navigator.of(
          tester.element(find.byKey(const Key('area_selector_sheet_title'))),
        ).pop();
        await tester.pumpAndSettle();

        // 2. Nhấn nút dịch vụ nhanh `Có tài xế` -> mở sheet lộ trình đối tác biển vàng
        await tester.tap(find.byKey(const Key('home_quick_service_chauffeur')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('transport_roadmap_sheet_title')),
          findsOneWidget,
        );
        expect(find.textContaining('biển vàng'), findsWidgets);
        Navigator.of(
          tester.element(
            find.byKey(const Key('transport_roadmap_sheet_title')),
          ),
        ).pop();
        await tester.pumpAndSettle();

        // 3. Nhấn nút dịch vụ nhanh `Thuê tháng` -> mở sheet tư vấn thuê tháng
        await tester.tap(find.byKey(const Key('home_quick_service_monthly')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('monthly_rental_sheet_title')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('monthly_rental_confirm_btn')));
        await tester.pumpAndSettle();

        // 4. Chọn thời lượng khối 24h (5 ngày)
        await tester.tap(find.byKey(const Key('home_datetime_box')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('duration_option_5d')));
        await tester.pumpAndSettle();
        expect(find.textContaining('(5 ngày)'), findsOneWidget);

        // 5. Cuộn xuống băng chuyền & chạm thẻ VinFast VF 6 Plus -> /r/vehicles/veh_hcmc_vf6_01
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -340),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('vehicle_card_veh_hcmc_vf6_01')));
        await tester.pumpAndSettle();

        final router = container.read(appRouterProvider);
        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          '/r/vehicles/veh_hcmc_vf6_01',
        );
        expect(find.text('VinFast VF 6 Plus (2024)'), findsOneWidget);
        expect(find.text('#DRIVO-VF6'), findsOneWidget);
      },
    );

    testWidgets(
      'chuyển đổi mượt giữa tất cả 5 tab Bản đồ / Chuyến đi / Ưu đãi / Cá nhân và Login ĐĂNG NHẬP -> RenterHomeScreen',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = _createTestContainer();
        addTearDown(container.dispose);

        // Bắt đầu từ trạng thái chưa đăng nhập -> vào /auth/login
        container.read(sessionProvider.notifier).signOut();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const DrivoApp(),
          ),
        );
        await tester.pumpAndSettle();

        final router = container.read(appRouterProvider);
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/auth/login',
        );

        // Nhập SĐT + Mật khẩu và nhấn ĐĂNG NHẬP -> vào thẳng /r/explore (RenterHomeScreen 5 tab)
        await tester.enterText(
          find.byKey(const Key('auth_phone_input')),
          '0909123456',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_input')),
          'Drivo2026!',
        );
        await tester.tap(find.byKey(const Key('auth_login_submit_btn')));
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/r/explore',
        );
        expect(find.byType(RenterHomeScreen), findsOneWidget);
        expect(find.text('Chào Duy! 👋'), findsOneWidget);

        // Chuyển từng tab trên thanh điều hướng 5 tab
        await tester.tap(find.text('Bản đồ'));
        await tester.pumpAndSettle();
        expect(router.routerDelegate.currentConfiguration.uri.path, '/r/map');
        expect(find.byKey(const Key('renter_map_title')), findsOneWidget);

        await tester.tap(find.text('Chuyến đi'));
        await tester.pumpAndSettle();
        expect(router.routerDelegate.currentConfiguration.uri.path, '/r/trips');
        expect(find.text('Chuyến đi của tôi'), findsOneWidget);

        await tester.tap(find.text('Ưu đãi'));
        await tester.pumpAndSettle();
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/r/growth',
        );
        expect(
          find.byKey(const Key('growth_voucher_vault_card')),
          findsOneWidget,
        );

        await tester.tap(find.text('Cá nhân'));
        await tester.pumpAndSettle();
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/r/account',
        );
        expect(find.byKey(const Key('appbar_switch_to_owner')), findsOneWidget);
      },
    );

    testWidgets(
      'Option 1 Startup Flow: initialSessionStateProvider unauthenticated mở LoginScreen trước, đăng nhập vào RenterHomeScreen 5 tab, /r/catalog -> /r/search & Đăng xuất xóa token',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final tokenStore = InMemoryAuthTokenStore();
        final container = ProviderContainer(
          overrides: [
            appEnvProvider.overrideWithValue(_testDevEnv),
            authTokenStoreProvider.overrideWithValue(tokenStore),
            drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
            initialSessionStateProvider.overrideWithValue(
              SessionState.unauthenticated(),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const DrivoApp(),
          ),
        );
        await tester.pumpAndSettle();

        final router = container.read(appRouterProvider);
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/auth/login',
        );
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(RenterHomeScreen), findsNothing);
        expect(await tokenStore.readAccessToken(), isNull);

        // Nhập SĐT + mật khẩu hợp lệ -> đăng nhập thẳng vào RenterHomeScreen (/r/explore) với thanh 5 tab
        await tester.enterText(
          find.byKey(const Key('auth_phone_input')),
          '0909123456',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_input')),
          'Drivo2026',
        );
        await tester.tap(find.byKey(const Key('auth_login_submit_btn')));
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/r/explore',
        );
        expect(find.byType(RenterHomeScreen), findsOneWidget);
        expect(find.byKey(const Key('renter_bottom_nav_bar')), findsOneWidget);
        expect(find.text('Trang chủ'), findsOneWidget);
        expect(find.text('Bản đồ'), findsOneWidget);
        expect(find.text('Chuyến đi'), findsOneWidget);
        expect(find.text('Ưu đãi'), findsOneWidget);
        expect(find.text('Cá nhân'), findsOneWidget);
        expect(await tokenStore.readAccessToken(), isNotEmpty);

        final signedInSession = container.read(sessionProvider);
        expect(signedInSession.driverLicense, isNotNull);
        expect(signedInSession.driverLicense!.licenseClass, 'B');
        expect(signedInSession.canAccessOwnerFinance, isTrue);

        // Mở chi tiết xe #DRIVO-VF6 -> nút ĐẶT XE NGAY hoạt động (không bị khóa BR-01)
        unawaited(router.push('/r/vehicles/veh_hcmc_vf6_01'));
        await tester.pumpAndSettle();
        expect(find.text('#DRIVO-VF6'), findsOneWidget);
        expect(find.textContaining('ĐẶT XE NGAY'), findsOneWidget);
        expect(find.textContaining('ĐÃ KHÓA (BR-01)'), findsNothing);
        router.pop();
        await tester.pumpAndSettle();

        // Tuyến cũ /r/catalog chuyển hướng thẳng sang /r/search (VehicleSearchListScreen)
        router.go('/r/catalog');
        await tester.pumpAndSettle();
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/r/search',
        );
        expect(find.byType(VehicleSearchListScreen), findsOneWidget);

        // Đăng xuất từ tab Cá nhân xóa sạch token đã lưu và quay về /auth/login
        await tester.tap(find.text('Cá nhân'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('profile_sign_out_btn')),
        );
        await tester.tap(find.byKey(const Key('profile_sign_out_btn')));
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/auth/login',
        );
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(await tokenStore.readAccessToken(), isNull);
      },
    );
  });

  group('Zero RenderFlex Overflow Matrix — 360x800 & 412x915', () {
    Future<void> verifyNoOverflowAt(WidgetTester tester, Size viewport) async {
      final capturedErrors = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        capturedErrors.add(details);
      };

      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;

      final container = _createTestContainer();

      try {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const DrivoApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Cuộn dọc xuống hết trang & cuộn ngang băng chuyền xe để kiểm tra mọi widget.
        final mainScroll = find.byType(CustomScrollView).first;
        await tester.drag(mainScroll, const Offset(0, -350));
        await tester.pumpAndSettle();

        await tester.drag(
          find.byKey(const Key('home_nearby_vehicles_carousel')),
          const Offset(-220, 0),
        );
        await tester.pumpAndSettle();

        // Kiểm tra thêm tab Bản đồ & Cá nhân cũng 0 overflow.
        await tester.tap(find.text('Bản đồ'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cá nhân'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Trang chủ'));
        await tester.pumpAndSettle();
      } finally {
        FlutterError.onError = previousOnError;
        container.dispose();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }

      expect(
        capturedErrors,
        isEmpty,
        reason:
            'Phát hiện lỗi layout/overflow tại $viewport: '
            '${capturedErrors.map((e) => e.exceptionAsString()).join('\n')}',
      );
    }

    testWidgets(
      'RenterHomeScreen + 5-Tab Shell: 0 RenderFlex overflow trên 360x800',
      (tester) async {
        await verifyNoOverflowAt(tester, const Size(360, 800));
      },
    );

    testWidgets(
      'RenterHomeScreen + 5-Tab Shell: 0 RenderFlex overflow trên 412x915',
      (tester) async {
        await verifyNoOverflowAt(tester, const Size(412, 915));
      },
    );
  });
}
