import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/app/app.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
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

final class _OfflineMapHttpAdapter implements HttpClientAdapter {
  const _OfflineMapHttpAdapter();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Offline renter map discovery widget test',
    );
  }

  @override
  void close({bool force = false}) {}
}

DrivoApiClient _offlineApiClient() {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3001/v1'))
    ..httpClientAdapter = const _OfflineMapHttpAdapter();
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

Future<void> _openMapTab(
  WidgetTester tester,
  ProviderContainer container,
) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const DrivoApp()),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.text('Bản đồ'));
  await tester.pumpAndSettle();

  expect(find.byKey(const Key('renter_map_title')), findsOneWidget);
}

void main() {
  group('RenterMapDiscoveryScreen (/r/map) — DRIVO Interactive Search Bar', () {
    testWidgets(
      'hiển thị thanh tìm kiếm chuẩn nhận diện DRIVO & lọc tức thời không dấu theo tên xe, khu vực, nhiên liệu, số chỗ',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = _createTestContainer();
        addTearDown(container.dispose);

        await _openMapTab(tester, container);

        // Kiểm tra nhận diện thương hiệu thanh tìm kiếm DRIVO
        final searchFieldFinder = find.byKey(
          const Key('map_discovery_search_field'),
        );
        expect(searchFieldFinder, findsOneWidget);
        expect(
          find.byKey(const Key('map_discovery_search_clear')),
          findsNothing,
        );

        final textField = tester.widget<TextField>(searchFieldFinder);
        final decoration = textField.decoration!;
        expect(decoration.fillColor, const Color(0xFFFFFFFF));
        expect(decoration.hintText, 'Tìm xe, khu vực, Quận 2, VinFast...');
        final prefixIcon = decoration.prefixIcon! as Icon;
        expect(prefixIcon.icon, Icons.search_rounded);
        expect(prefixIcon.color, const Color(0xFF008BA3));
        final enabledBorder = decoration.enabledBorder! as OutlineInputBorder;
        expect(enabledBorder.borderRadius, BorderRadius.circular(16));
        expect(enabledBorder.borderSide.color, const Color(0xFFE2E8F0));
        final focusedBorder = decoration.focusedBorder! as OutlineInputBorder;
        expect(focusedBorder.borderRadius, BorderRadius.circular(16));
        expect(focusedBorder.borderSide.color, const Color(0xFF00A9C6));
        expect(focusedBorder.borderSide.width, 1.6);

        // Kiểm tra giữ nguyên toàn bộ khóa, chip & ảnh thật hiện hữu + không có từ cấm
        expect(
          find.byKey(const Key('renter_map_back_home_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('renter_map_p2p_blur_chip')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('renter_map_ev_filter_chip')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('renter_map_zero_deposit_chip')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('renter_map_canvas')), findsOneWidget);
        expect(find.byKey(const Key('renter_map_zoom_in')), findsOneWidget);
        expect(find.byKey(const Key('renter_map_zoom_out')), findsOneWidget);
        expect(
          find.byKey(const Key('renter_map_selected_vehicle_card')),
          findsOneWidget,
        );
        expect(find.byType(DrivoVehicleIllustration), findsOneWidget);
        expect(find.textContaining('Làm mờ P2P 500m'), findsOneWidget);

        for (final banned in const <String>[
          'ZOTO',
          'zoto',
          '100%',
          'tuyệt đối',
          'giá cuối',
          '0 rủi ro',
        ]) {
          expect(find.textContaining(banned), findsNothing);
        }

        // 1. Lọc theo hãng xe: VinFast -> 3 xe (VF 6 Plus, VF 3 Base, VF 8 Eco)
        await tester.enterText(searchFieldFinder, 'VinFast');
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('map_discovery_search_clear')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('map_discovery_result_count_pill')),
          findsOneWidget,
        );
        expect(find.text('Tìm thấy 3 xe trên bản đồ'), findsOneWidget);
        expect(
          find.bySemanticsLabel('Bản đồ hiển thị 3 vị trí xe'),
          findsOneWidget,
        );
        expect(find.text('VinFast VF 6 Plus (2024)'), findsOneWidget);

        // 2. Lọc không dấu theo khu vực: "quan 7" -> Mitsubishi Xpander AT
        await tester.enterText(searchFieldFinder, 'quan 7');
        await tester.pumpAndSettle();

        expect(find.text('Tìm thấy 1 xe trên bản đồ'), findsOneWidget);
        expect(
          find.bySemanticsLabel('Bản đồ hiển thị 1 vị trí xe'),
          findsOneWidget,
        );
        expect(find.text('Mitsubishi Xpander AT (2024)'), findsOneWidget);

        // 3. Lọc không dấu theo khu vực: "binh thanh" -> Mazda CX-5 Premium
        await tester.enterText(searchFieldFinder, 'binh thanh');
        await tester.pumpAndSettle();

        expect(find.text('Tìm thấy 1 xe trên bản đồ'), findsOneWidget);
        expect(find.text('Mazda CX-5 Premium (2023)'), findsOneWidget);

        // 4. Lọc có dấu theo khu vực: "Quận 2" -> 2 xe (không khớp nhầm xe 2024 quận khác)
        await tester.enterText(searchFieldFinder, 'Quận 2');
        await tester.pumpAndSettle();

        expect(find.text('Tìm thấy 2 xe trên bản đồ'), findsOneWidget);
        expect(find.text('VinFast VF 6 Plus (2024)'), findsOneWidget);

        // 5. Lọc không dấu theo số chỗ: "7 cho" -> 2 xe (Xpander & Carnival)
        await tester.enterText(searchFieldFinder, '7 cho');
        await tester.pumpAndSettle();

        expect(find.text('Tìm thấy 2 xe trên bản đồ'), findsOneWidget);
        expect(find.text('Mitsubishi Xpander AT (2024)'), findsOneWidget);

        // 6. Lọc không dấu theo nhiên liệu: "xe dien" -> 3 xe EV
        await tester.enterText(searchFieldFinder, 'xe dien');
        await tester.pumpAndSettle();

        expect(find.text('Tìm thấy 3 xe trên bản đồ'), findsOneWidget);
        expect(find.text('VinFast VF 6 Plus (2024)'), findsOneWidget);

        // 7. Lọc theo nhiên liệu "dau" -> 1 xe Kia Carnival
        await tester.enterText(searchFieldFinder, 'dau');
        await tester.pumpAndSettle();

        expect(find.text('Tìm thấy 1 xe trên bản đồ'), findsOneWidget);
        expect(find.text('Kia Carnival Signature (2024)'), findsOneWidget);

        // 8. Lọc tên mẫu viết liền: "vf3" -> 1 xe VinFast VF 3 Base
        await tester.enterText(searchFieldFinder, 'vf3');
        await tester.pumpAndSettle();

        expect(find.text('Tìm thấy 1 xe trên bản đồ'), findsOneWidget);
        expect(find.text('VinFast VF 3 Base (2024)'), findsOneWidget);
      },
    );

    testWidgets(
      'nút xóa nhanh đặt lại bộ lọc, trạng thái rỗng 0 kết quả và nút Xóa từ khóa hoạt động mượt',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = _createTestContainer();
        addTearDown(container.dispose);

        await _openMapTab(tester, container);

        final searchFieldFinder = find.byKey(
          const Key('map_discovery_search_field'),
        );

        // Nhập từ khóa -> nhấn nút xóa nhanh trailing -> khôi phục trạng thái ban đầu
        await tester.enterText(searchFieldFinder, 'Xpander');
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 1 xe trên bản đồ'), findsOneWidget);
        expect(find.text('Mitsubishi Xpander AT (2024)'), findsOneWidget);

        await tester.tap(find.byKey(const Key('map_discovery_search_clear')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('map_discovery_search_clear')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('map_discovery_result_count_pill')),
          findsNothing,
        );
        expect(find.text('VinFast VF 6 Plus (2024)'), findsOneWidget);

        // Nhập từ khóa không khớp -> hiển thị trạng thái rỗng & nút Xóa từ khóa
        await tester.enterText(searchFieldFinder, 'Lamborghini Aventador');
        await tester.pumpAndSettle();

        expect(find.text('Tìm thấy 0 xe trên bản đồ'), findsOneWidget);
        expect(
          find.bySemanticsLabel('Bản đồ hiển thị 0 vị trí xe'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('renter_map_selected_vehicle_card')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('map_discovery_empty_state_card')),
          findsOneWidget,
        );
        expect(find.text('Không tìm thấy xe phù hợp'), findsOneWidget);
        expect(find.text('Xóa từ khóa'), findsOneWidget);

        // Chạm nút Xóa từ khóa -> xóa tìm kiếm & khôi phục thẻ xe
        await tester.tap(
          find.byKey(const Key('map_discovery_empty_clear_btn')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('map_discovery_empty_state_card')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('renter_map_selected_vehicle_card')),
          findsOneWidget,
        );
        expect(find.text('VinFast VF 6 Plus (2024)'), findsOneWidget);
      },
    );

    testWidgets(
      'chip Xe điện EV & Miễn cọc kết hợp đồng bộ với thanh tìm kiếm trên bản đồ',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = _createTestContainer();
        addTearDown(container.dispose);

        await _openMapTab(tester, container);

        // Bật chip Xe điện EV -> 3 xe EV
        await tester.tap(find.byKey(const Key('renter_map_ev_filter_chip')));
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 3 xe trên bản đồ'), findsOneWidget);

        // Kết hợp thêm từ khóa Quận 2 -> 2 xe EV tại Quận 2
        final searchFieldFinder = find.byKey(
          const Key('map_discovery_search_field'),
        );
        await tester.enterText(searchFieldFinder, 'quan 2');
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 2 xe trên bản đồ'), findsOneWidget);

        // Tìm Mazda khi đang bật EV -> 0 kết quả; bấm Xóa từ khóa vẫn giữ 3 xe EV
        await tester.enterText(searchFieldFinder, 'Mazda');
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 0 xe trên bản đồ'), findsOneWidget);
        expect(
          find.byKey(const Key('map_discovery_empty_state_card')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('map_discovery_empty_clear_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 3 xe trên bản đồ'), findsOneWidget);

        // Tắt EV & bật Miễn cọc -> 5 xe hỗ trợ Zero Cọc
        await tester.tap(find.byKey(const Key('renter_map_ev_filter_chip')));
        await tester.pumpAndSettle();
        final zeroDepositChip = find.byKey(
          const Key('renter_map_zero_deposit_chip'),
        );
        await tester.ensureVisible(zeroDepositChip);
        await tester.pumpAndSettle();
        await tester.tap(zeroDepositChip);
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 5 xe trên bản đồ'), findsOneWidget);
      },
    );
  });

  group('Zero RenderFlex Overflow Matrix — 360x800 & 412x915', () {
    Future<void> verifyNoOverflowOnMap(
      WidgetTester tester,
      Size viewport,
    ) async {
      final capturedErrors = <FlutterErrorDetails>[];
      final previousHandler = FlutterError.onError;
      FlutterError.onError = (details) {
        capturedErrors.add(details);
      };

      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        FlutterError.onError = previousHandler;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = _createTestContainer();
      addTearDown(container.dispose);

      await _openMapTab(tester, container);

      final searchFieldFinder = find.byKey(
        const Key('map_discovery_search_field'),
      );

      // Trạng thái lọc nhiều kết quả (có pill đếm + badge 1/3 + fuel tag)
      await tester.enterText(searchFieldFinder, 'VinFast');
      await tester.pumpAndSettle();
      expect(find.text('Tìm thấy 3 xe trên bản đồ'), findsOneWidget);

      // Trạng thái lọc xe có tên dài & giá cao nhất
      await tester.enterText(searchFieldFinder, 'Carnival');
      await tester.pumpAndSettle();
      expect(find.text('Tìm thấy 1 xe trên bản đồ'), findsOneWidget);

      // Trạng thái rỗng 0 kết quả kèm nút Xóa từ khóa
      await tester.enterText(searchFieldFinder, 'KhongTonTai999');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('map_discovery_empty_state_card')),
        findsOneWidget,
      );

      // Xóa từ khóa quay về trạng thái đầy đủ
      await tester.tap(find.byKey(const Key('map_discovery_empty_clear_btn')));
      await tester.pumpAndSettle();

      final overflowErrors = capturedErrors.where(
        (e) =>
            e.exceptionAsString().contains('RenderFlex overflowed') ||
            e.exceptionAsString().contains('overflowed by'),
      );
      expect(
        overflowErrors,
        isEmpty,
        reason:
            'Phát hiện RenderFlex overflow tại ${viewport.width.toInt()}x${viewport.height.toInt()}: $overflowErrors',
      );
    }

    testWidgets('0 overflow ở khung 360x800', (tester) async {
      await verifyNoOverflowOnMap(tester, const Size(360, 800));
    });

    testWidgets('0 overflow ở khung 412x915', (tester) async {
      await verifyNoOverflowOnMap(tester, const Size(412, 915));
    });
  });
}
