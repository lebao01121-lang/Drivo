import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/app/app.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/app/router/app_router.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/features/renter/discovery/application/vehicle_search_list_notifier.dart';
import 'package:drivo_app/features/renter/discovery/domain/discovery_entities.dart';
import 'package:drivo_app/features/renter/discovery/presentation/renter_home_screen.dart';
import 'package:drivo_app/features/renter/discovery/presentation/vehicle_search_list_screen.dart';
import 'package:drivo_app/features/renter/discovery/presentation/widgets/search_embedded_map_view.dart';
import 'package:drivo_app/features/renter/discovery/presentation/widgets/search_summary_app_bar.dart';
import 'package:drivo_app/features/renter/discovery/presentation/widgets/vehicle_full_width_card.dart';
import 'package:drivo_core/drivo_core.dart';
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

final class _OfflineSearchHttpAdapter implements HttpClientAdapter {
  const _OfflineSearchHttpAdapter();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Offline vehicle search list test',
    );
  }

  @override
  void close({bool force = false}) {}
}

DrivoApiClient _offlineApiClient() {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3001/v1'))
    ..httpClientAdapter = const _OfflineSearchHttpAdapter();
  return DrivoApiClient(
    config: const DrivoApiConfig(baseUrl: 'http://localhost:3001/v1'),
    dio: dio,
    enableLogging: false,
  );
}

ProviderContainer _createTestContainer({bool? serverZeroDepositOverride}) {
  return ProviderContainer(
    overrides: [
      appEnvProvider.overrideWithValue(_testDevEnv),
      authTokenStoreProvider.overrideWithValue(InMemoryAuthTokenStore()),
      drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
      if (serverZeroDepositOverride != null)
        vehicleSearchServerZeroDepositProvider.overrideWithValue(
          serverZeroDepositOverride,
        ),
    ],
  );
}

Future<void> _pumpSearchScreenViaRouter(
  WidgetTester tester,
  ProviderContainer container, {
  Size viewport = const Size(412, 915),
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;

  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const DrivoApp()),
  );
  await tester.pumpAndSettle();

  container.read(appRouterProvider).go('/r/search');
  await tester.pumpAndSettle();
}

void main() {
  group('Domain Use Cases — Price Math, Multi-Filter, Sort, BR-11 & BR-12', () {
    test('ComputeTripTotalForSearchUseCase tính tổng VNĐ nguyên chính xác', () {
      const useCase = ComputeTripTotalForSearchUseCase();
      expect(
        useCase.execute(
          dailyAllInPrice: const Money.vnd(650000),
          rentalDays24h: 3,
        ),
        const Money.vnd(1950000),
      );
      expect(
        useCase.execute(
          dailyAllInPrice: const Money.vnd(450000),
          rentalDays24h: 3,
        ),
        const Money.vnd(1350000),
      );
      expect(
        useCase.execute(
          dailyAllInPrice: const Money.vnd(850000),
          rentalDays24h: 3,
        ),
        const Money.vnd(2550000),
      );
      expect(
        useCase.execute(
          dailyAllInPrice: const Money.vnd(650000),
          rentalDays24h: 5,
        ),
        const Money.vnd(3250000),
      );
    });

    test('VehicleSearchListNotifier áp dụng lọc đa điều kiện, sắp xếp, BR-12 (Calendar Health) và BR-11 (TGTT)', () {
      final container = _createTestContainer();
      addTearDown(container.dispose);

      final sub = container.listen(
        vehicleSearchListNotifierProvider,
        (_, _) {},
      );
      addTearDown(sub.close);

      final initial = container.read(vehicleSearchListNotifierProvider);
      expect(
        initial.summaryPillText,
        'Quận 2, TP. Thủ Đức • 15/12 — 18/12 (3 ngày)',
      );
      expect(initial.activeQuickFilters, <SearchQuickFilterTag>{
        SearchQuickFilterTag.nearbyUnder2Km,
      });
      expect(
        initial.filteredVehicles.take(3).map((v) => v.id).toList(),
        <String>['veh_hcmc_vf6_01', 'veh_hcmc_vf3_02', 'veh_hcmc_cx5_03'],
      );

      final notifier = container.read(
        vehicleSearchListNotifierProvider.notifier,
      );

      // Xóa bộ lọc -> hiển thị đầy đủ 7 xe tại SGN & kiểm tra BR-12 trên Accent MT.
      notifier.clearAllFilters();
      final allSgn = container
          .read(vehicleSearchListNotifierProvider)
          .filteredVehicles;
      expect(allSgn.length, 7);

      final accentMt = allSgn.firstWhere(
        (v) => v.id == 'veh_hcmc_accent_mt_03',
      );
      expect(accentMt.hasCalendarHealth, isFalse);
      expect(accentMt.canInstantBook, isFalse);
      expect(accentMt.bodyFeatureChips, isNot(contains('Đặt nhanh ⚡')));
      expect(accentMt.depositPolicy.isZeroDeposit, isFalse);
      expect(accentMt.depositPolicy.headlineVi, 'Cọc bảo đảm chuyến qua TGTT');

      // Lọc Đặt nhanh -> loại bỏ Accent MT theo BR-12.
      notifier.toggleQuickFilter(SearchQuickFilterTag.instantBook);
      expect(
        container
            .read(vehicleSearchListNotifierProvider)
            .filteredVehicles
            .any((v) => v.id == 'veh_hcmc_accent_mt_03'),
        isFalse,
      );

      // Sắp xếp Giá thấp đến cao -> đưa VF 3 Base (450.000 đ) lên vị trí đầu tiên.
      notifier.selectSortOption(VehicleSearchSortOption.priceLowToHigh);
      final sortedLowToHigh = container
          .read(vehicleSearchListNotifierProvider)
          .filteredVehicles;
      expect(sortedLowToHigh.first.id, 'veh_hcmc_vf3_02');
      expect(sortedLowToHigh.first.dailyAllInPrice, const Money.vnd(450000));

      // Đổi số ngày sang 5 ngày -> tổng giá tính lại bằng Money nguyên VNĐ.
      notifier.updateLocationAndDuration(rentalDays24h: 5);
      final updated = container.read(vehicleSearchListNotifierProvider);
      expect(updated.rentalDays24h, 5);
      expect(updated.filteredVehicles.first.tripTotalPrice.amount, 2250000);
      expect(
        updated.filteredVehicles.first.tripTotalCaptionVi,
        'Tổng 5 ngày: 2.250.000 đ',
      );

      // BR-11: Khi cấu hình máy chủ tắt Zero Cọc -> mọi xe tự chuyển sang TGTT.
      final tgttContainer = _createTestContainer(
        serverZeroDepositOverride: false,
      );
      addTearDown(tgttContainer.dispose);
      final tgttState = tgttContainer.read(vehicleSearchListNotifierProvider);
      for (final vehicle in tgttState.allVehicles) {
        expect(vehicle.depositPolicy.isZeroDeposit, isFalse);
        expect(vehicle.depositPolicy.headlineVi, 'Cọc bảo đảm chuyến qua TGTT');
        expect(
          vehicle.topBadges.any(
            (b) => b.kind == VehicleSearchTopBadgeKind.zeroDeposit,
          ),
          isFalse,
        );
      }
    });
  });

  group('VehicleSearchListScreen (/r/search) — 1:1 UI, Compliance & Flows', () {
    testWidgets(
      'hiển thị chuẩn thanh tóm tắt, Danh sách|Bản đồ, 7 chip cắt gọn trong khung, 3 thẻ All-in 2 lớp, nút Bản đồ nổi & 0 từ cấm/Verified',
      (tester) async {
        final container = _createTestContainer();
        addTearDown(() {
          container.dispose();
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await _pumpSearchScreenViaRouter(tester, container);

        // 1. Thanh tóm tắt tìm kiếm
        expect(
          find.text('Quận 2, TP. Thủ Đức • 15/12 — 18/12 (3 ngày)'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('search_back_btn')), findsOneWidget);
        expect(
          find.byKey(const Key('search_advanced_filter_btn')),
          findsOneWidget,
        );

        // 2. Thanh chuyển đổi Danh sách | Bản đồ & nút nổi Bản đồ
        expect(find.byKey(const Key('search_view_mode_list')), findsOneWidget);
        expect(find.byKey(const Key('search_view_mode_map')), findsOneWidget);
        expect(
          find.byKey(const Key('search_floating_map_fab')),
          findsOneWidget,
        );

        // 3. Thanh 7 chip lọc nhanh nằm trọn & cắt gọn (Clip.hardEdge) trong khung 412dp
        final chipListFinder = find.byKey(
          const Key('search_quick_filters_list'),
        );
        expect(chipListFinder, findsOneWidget);
        final chipListWidget = tester.widget<ListView>(chipListFinder);
        expect(chipListWidget.clipBehavior, Clip.hardEdge);
        final chipListRect = tester.getRect(chipListFinder);
        expect(chipListRect.left, greaterThanOrEqualTo(0));
        expect(chipListRect.right, lessThanOrEqualTo(412.0));

        final chipScrollable = find.descendant(
          of: chipListFinder,
          matching: find.byType(Scrollable),
        );
        expect(
          find.byKey(const Key('search_quick_chip_nearby')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('search_quick_chip_ev')), findsOneWidget);

        // Cuộn ngang dải chip để xác minh đủ tất cả 7 chip trong ListView cắt gọn
        for (final keyName in const <String>[
          'search_quick_chip_zero_deposit',
          'search_quick_chip_instant_book',
          'search_quick_chip_seven_seats',
          'search_quick_chip_under_600k',
          'search_quick_chip_auto',
        ]) {
          await tester.scrollUntilVisible(
            find.byKey(Key(keyName)),
            180,
            scrollable: chipScrollable,
          );
          await tester.pumpAndSettle();
          expect(find.byKey(Key(keyName)), findsOneWidget);
        }

        // 4. Bộ đếm kết quả & nút sắp xếp
        expect(find.text('Tìm thấy 4 xe trống'), findsOneWidget);
        expect(find.text('Phù hợp nhất'), findsOneWidget);

        // 5. Ba thẻ xe đầu tiên (VF 6 Plus, VF 3 Base, Mazda CX-5 Premium) với giá All-in 2 lớp
        expect(find.byType(DrivoVehicleGalleryArtwork), findsWidgets);

        expect(find.text('VinFast VF 6 Plus (2024)'), findsOneWidget);
        expect(
          find.text('Tự động • 5 chỗ • Điện (EV) • 399 km'),
          findsOneWidget,
        );
        expect(find.text('Giao tận nơi • 0.8 km'), findsOneWidget);
        expect(find.text('650.000 đ / ngày'), findsOneWidget);
        expect(find.text('Tổng 3 ngày: 1.950.000 đ'), findsOneWidget);
        expect(find.text('Miễn thế chấp tiền mặt (Zero Cọc)'), findsOneWidget);
        expect(
          find.byKey(const Key('search_vneid_icon_veh_hcmc_vf6_01')),
          findsOneWidget,
        );

        expect(find.text('VinFast VF 3 Base (2024)'), findsOneWidget);
        expect(find.text('Cách bạn • 1.2 km'), findsOneWidget);
        expect(find.text('450.000 đ / ngày'), findsOneWidget);
        expect(find.text('Tổng 3 ngày: 1.350.000 đ'), findsOneWidget);

        await tester.drag(
          find.byKey(const Key('search_vehicle_list_view')),
          const Offset(0, -360),
        );
        await tester.pumpAndSettle();

        expect(find.text('Mazda CX-5 Premium (2023)'), findsOneWidget);
        expect(
          find.text('Tự động • 5 chỗ • Xăng • Cửa sổ trời'),
          findsOneWidget,
        );
        expect(find.text('Cách bạn • 1.5 km'), findsOneWidget);
        expect(find.text('850.000 đ / ngày'), findsOneWidget);
        expect(find.text('Tổng 3 ngày: 2.550.000 đ'), findsOneWidget);

        // 6. Thanh điều hướng 5 tab của RenterShellScaffold vẫn hiện diện
        expect(find.byKey(const Key('renter_bottom_nav_bar')), findsOneWidget);
        expect(find.text('Trang chủ'), findsOneWidget);
        expect(find.text('Chuyến đi'), findsOneWidget);
        expect(find.text('Ưu đãi'), findsOneWidget);
        expect(find.text('Cá nhân'), findsOneWidget);

        // 7. Kiểm tra tuân thủ nghiêm ngặt: ZERO Verified, ZOTO, từ cấm pháp lý
        expect(find.textContaining('Verified'), findsNothing);
        expect(find.textContaining('verified'), findsNothing);
        expect(find.textContaining('ZOTO'), findsNothing);
        expect(find.textContaining('zoto'), findsNothing);
        expect(find.textContaining('Sạc miễn phí V-Green'), findsNothing);
        expect(find.textContaining('100%'), findsNothing);
        expect(find.textContaining('giá cuối'), findsNothing);
        expect(find.textContaining('tuyệt đối'), findsNothing);
        expect(find.textContaining('triệt để'), findsNothing);
        expect(find.textContaining('0 rủi ro'), findsNothing);
        expect(find.textContaining('Ví '), findsNothing);
      },
    );

    testWidgets(
      'lọc thật theo Xe điện EV, Dưới 600k, 7 chỗ, Empty State -> Xóa bộ lọc, BR-12 Accent MT, sắp xếp Giá thấp đến cao & đổi số ngày 3 -> 5 ngày',
      (tester) async {
        final container = _createTestContainer();
        addTearDown(() {
          container.dispose();
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await _pumpSearchScreenViaRouter(tester, container);

        // 1. Bấm chip `Xe điện EV ⚡` -> còn 2 xe (VF 6 Plus & VF 3 Base)
        await tester.tap(find.byKey(const Key('search_quick_chip_ev')));
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 2 xe trống'), findsOneWidget);
        expect(find.text('VinFast VF 6 Plus (2024)'), findsOneWidget);
        expect(find.text('VinFast VF 3 Base (2024)'), findsOneWidget);
        expect(find.text('Mazda CX-5 Premium (2023)'), findsNothing);

        // 2. Cuộn ngang & bấm `Dưới 600k / ngày` -> còn 1 xe (VF 3 Base 450.000 đ)
        final chipList = find.byKey(const Key('search_quick_filters_list'));
        final chipScrollable = find.descendant(
          of: chipList,
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('search_quick_chip_under_600k')),
          180,
          scrollable: chipScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('search_quick_chip_under_600k')));
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 1 xe trống'), findsOneWidget);
        expect(find.text('VinFast VF 3 Base (2024)'), findsOneWidget);
        expect(find.text('VinFast VF 6 Plus (2024)'), findsNothing);

        // 3. Tắt `Dưới 600k / ngày` và bấm `7 chỗ` (kết hợp với `Xe điện EV ⚡` đang bật) -> Empty State
        await tester.tap(find.byKey(const Key('search_quick_chip_under_600k')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('search_quick_chip_seven_seats')),
          -180,
          scrollable: chipScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('search_quick_chip_seven_seats')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('search_empty_state')), findsOneWidget);
        expect(find.text('Tìm thấy 0 xe trống'), findsOneWidget);

        // 4. Bấm `Xóa bộ lọc` -> hiện toàn bộ 7 xe SGN
        await tester.tap(find.byKey(const Key('search_clear_filters_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 7 xe trống'), findsOneWidget);

        // 5. Bấm chip `7 chỗ` -> hiển thị Mitsubishi Xpander AT & Kia Carnival Signature
        await tester.scrollUntilVisible(
          find.byKey(const Key('search_quick_chip_seven_seats')),
          180,
          scrollable: chipScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('search_quick_chip_seven_seats')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 2 xe trống'), findsOneWidget);
        expect(find.text('Mitsubishi Xpander AT (2024)'), findsOneWidget);

        // Tắt `7 chỗ` để kiểm tra sắp xếp trên toàn bộ 7 xe
        await tester.tap(
          find.byKey(const Key('search_quick_chip_seven_seats')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 7 xe trống'), findsOneWidget);

        // 6. Đổi sắp xếp -> `Giá thấp đến cao` đưa VF 3 (450.000 đ) lên đầu, Accent MT (550.000 đ) thứ hai
        await tester.tap(find.byKey(const Key('search_sort_btn')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('search_sort_option_priceLowToHigh')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Giá thấp đến cao'), findsOneWidget);
        final firstCard = tester.widget<VehicleFullWidthCard>(
          find.byType(VehicleFullWidthCard).first,
        );
        expect(firstCard.vehicle.id, 'veh_hcmc_vf3_02');
        expect(firstCard.vehicle.dailyAllInPrice.amount, 450000);

        // Kiểm tra trực tiếp trên UI thẻ Hyundai Accent MT (index 1 sau khi sắp giá tăng dần):
        // BR-12 ẩn chip `Đặt nhanh ⚡` & BR-11 hiển thị `Cọc bảo đảm chuyến qua TGTT`.
        final accentCardFinder = find.byKey(
          const Key('search_vehicle_card_veh_hcmc_accent_mt_03'),
        );
        expect(accentCardFinder, findsOneWidget);
        expect(
          find.descendant(
            of: accentCardFinder,
            matching: find.text('Đặt nhanh ⚡'),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: accentCardFinder,
            matching: find.text('Cọc bảo đảm chuyến qua TGTT'),
          ),
          findsOneWidget,
        );

        // 6.5 Bấm chip `Hộp số: Tự động` -> loại trừ Hyundai Accent MT (Số sàn)
        await tester.scrollUntilVisible(
          find.byKey(const Key('search_quick_chip_auto')),
          180,
          scrollable: chipScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('search_quick_chip_auto')));
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 6 xe trống'), findsOneWidget);
        expect(find.text('Hyundai Accent MT (2023)'), findsNothing);
        // Tắt chip `Hộp số: Tự động`
        await tester.tap(find.byKey(const Key('search_quick_chip_auto')));
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 7 xe trống'), findsOneWidget);

        // 7. Mở Quick Edit trên thanh tóm tắt -> đổi từ 3 ngày sang 5 ngày -> tổng giá đổi sang Tổng 5 ngày
        await tester.tap(find.byKey(const Key('search_summary_pill')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('search_edit_days_5d')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('search_edit_apply_btn')));
        await tester.pumpAndSettle();

        expect(
          find.text('Quận 2, TP. Thủ Đức • 15/12 — 20/12 (5 ngày)'),
          findsOneWidget,
        );
        expect(find.text('Tổng 5 ngày: 2.250.000 đ'), findsOneWidget);

        // 8. Mở Bộ lọc nâng cao (Icons.tune_rounded) -> lọc Hộp số Tự động + Giao tận nơi
        await tester.tap(find.byKey(const Key('search_advanced_filter_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('search_adv_trans_at')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('search_adv_delivery_switch')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('search_adv_delivery_switch')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('search_adv_apply_btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('search_advanced_filter_badge')),
          findsOneWidget,
        );
        expect(find.text('Hyundai Accent MT (2023)'), findsNothing);
      },
    );

    testWidgets(
      'chuyển đổi Danh sách <-> Bản đồ qua cả segmented tab và nút Bản đồ nổi mà vẫn giữ nguyên bộ lọc',
      (tester) async {
        final container = _createTestContainer();
        addTearDown(() {
          container.dispose();
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await _pumpSearchScreenViaRouter(tester, container);

        // Kích hoạt bộ lọc `Xe điện EV ⚡` (còn 2 xe)
        await tester.tap(find.byKey(const Key('search_quick_chip_ev')));
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 2 xe trống'), findsOneWidget);

        // Nhấn nút nổi `Bản đồ` -> mở bản đồ tích hợp, ẩn nút nổi, giữ nguyên 2 xe EV
        await tester.tap(find.byKey(const Key('search_floating_map_fab')));
        await tester.pumpAndSettle();
        expect(find.byType(SearchEmbeddedMapView), findsOneWidget);
        expect(find.byKey(const Key('search_floating_map_fab')), findsNothing);
        expect(find.text('Làm mờ P2P 500m · 2 xe'), findsOneWidget);
        expect(
          find.byKey(const Key('search_map_preview_card')),
          findsOneWidget,
        );

        // Quay lại `Danh sách` bằng segmented tab -> nút nổi hiện lại & giữ nguyên bộ lọc EV
        await tester.tap(find.byKey(const Key('search_view_mode_list')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('search_floating_map_fab')),
          findsOneWidget,
        );
        expect(find.text('Tìm thấy 2 xe trống'), findsOneWidget);

        // Chuyển sang `Bản đồ` bằng segmented tab
        await tester.tap(find.byKey(const Key('search_view_mode_map')));
        await tester.pumpAndSettle();
        expect(find.byType(SearchEmbeddedMapView), findsOneWidget);
      },
    );

    testWidgets(
      'BR-11 UI fallback: khi máy chủ tắt Zero Cọc, thẻ xe tự ẩn ZERO CỌC ⚡ và hiển thị Cọc bảo đảm chuyến qua TGTT',
      (tester) async {
        final container = _createTestContainer(
          serverZeroDepositOverride: false,
        );
        addTearDown(() {
          container.dispose();
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await _pumpSearchScreenViaRouter(tester, container);

        expect(find.text('ZERO CỌC ⚡'), findsNothing);
        expect(find.text('Miễn thế chấp tiền mặt (Zero Cọc)'), findsNothing);
        expect(find.text('Cọc bảo đảm chuyến qua TGTT'), findsWidgets);
      },
    );

    testWidgets(
      'luồng điều hướng hai chiều RenterHomeScreen (TÌM XE NGAY / Xem tất cả →) -> VehicleSearchListScreen (giữ Shell 5 tab) -> VehicleDetailScreen',
      (tester) async {
        final container = _createTestContainer();
        addTearDown(() {
          container.dispose();
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const DrivoApp(),
          ),
        );
        await tester.pumpAndSettle();

        final router = container.read(appRouterProvider);
        expect(find.byType(RenterHomeScreen), findsOneWidget);

        // 1. Nhấn `TÌM XE NGAY` trên Trang chủ -> đi tới `/r/search`
        await tester.tap(find.byKey(const Key('home_search_cta_btn')));
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          '/r/search',
        );
        expect(find.byType(VehicleSearchListScreen), findsOneWidget);
        expect(find.byKey(const Key('renter_bottom_nav_bar')), findsOneWidget);

        // 2. Chạm thẻ VinFast VF 6 Plus -> đi tới `/r/vehicles/veh_hcmc_vf6_01`
        await tester.tap(
          find.byKey(const Key('search_vehicle_card_veh_hcmc_vf6_01')),
        );
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          '/r/vehicles/veh_hcmc_vf6_01',
        );
        expect(find.text('#DRIVO-VF6'), findsOneWidget);
        expect(find.text('VinFast VF 6 Plus (2024)'), findsOneWidget);

        // 3. Quay lại `/r/search` rồi bấm mũi tên quay lại `/r/explore`
        router.pop();
        await tester.pumpAndSettle();
        expect(find.byType(VehicleSearchListScreen), findsOneWidget);

        await tester.tap(find.byKey(const Key('search_back_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(RenterHomeScreen), findsOneWidget);

        // 4. Cuộn xuống nhấn `Xem tất cả →` -> mở lại `/r/search` với thanh 5 tab
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -340),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('home_view_all_btn')));
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          '/r/search',
        );
        expect(find.byType(VehicleSearchListScreen), findsOneWidget);
        expect(find.byKey(const Key('renter_bottom_nav_bar')), findsOneWidget);
      },
    );
  });

  group('Inline Keyword Search Bar & Location/Duration Sheet Redesign (/r/search)', () {
    testWidgets(
      'lọc tức thời theo từ khóa vf6, xpander, quan 7, xóa nhanh & empty-state đồng bộ hai chiều với clearAllFilters',
      (tester) async {
        final container = _createTestContainer();
        addTearDown(() {
          container.dispose();
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await _pumpSearchScreenViaRouter(tester, container);

        final keywordFinder = find.byKey(
          const Key('search_list_keyword_field'),
        );
        expect(keywordFinder, findsOneWidget);
        expect(
          find.byKey(const Key('search_list_keyword_clear')),
          findsNothing,
        );
        expect(find.text('Tìm thấy 4 xe trống'), findsOneWidget);

        // Kiểm tra nhận diện thương hiệu DRIVO của ô tìm kiếm từ khóa
        final fieldWidget = tester.widget<TextField>(keywordFinder);
        final decoration = fieldWidget.decoration!;
        expect(decoration.fillColor, const Color(0xFFF8FAFC));
        expect(decoration.hintText, 'Tìm tên xe, hãng xe, 7 chỗ, quận...');
        final prefixIcon = decoration.prefixIcon! as Icon;
        expect(prefixIcon.icon, Icons.search_rounded);
        expect(prefixIcon.size, 18);
        expect(prefixIcon.color, const Color(0xFF008BA3));
        final enabledBorder = decoration.enabledBorder! as OutlineInputBorder;
        expect(enabledBorder.borderSide.color, const Color(0xFFCBD5E1));
        expect(enabledBorder.borderSide.width, 1.0);
        final focusedBorder = decoration.focusedBorder! as OutlineInputBorder;
        expect(focusedBorder.borderSide.color, const Color(0xFF00A9C6));
        expect(focusedBorder.borderSide.width, 1.6);

        // 1. Gõ "vf6" -> lọc tức thời còn 1 xe (VinFast VF 6 Plus)
        await tester.enterText(keywordFinder, 'vf6');
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('search_list_keyword_clear')),
          findsOneWidget,
        );
        expect(find.text('Tìm thấy 1 xe trống'), findsOneWidget);
        expect(find.text('VinFast VF 6 Plus (2024)'), findsOneWidget);
        expect(find.text('VinFast VF 3 Base (2024)'), findsNothing);

        // 2. Gõ "xpander" -> lọc tức thời còn 1 xe (Mitsubishi Xpander AT)
        await tester.enterText(keywordFinder, 'xpander');
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 1 xe trống'), findsOneWidget);
        expect(find.text('Mitsubishi Xpander AT (2024)'), findsOneWidget);

        // 3. Gõ không dấu "quan 7" -> lọc tức thời còn 1 xe tại Quận 7
        await tester.enterText(keywordFinder, 'quan 7');
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 1 xe trống'), findsOneWidget);
        expect(find.text('Mitsubishi Xpander AT (2024)'), findsOneWidget);

        // 4. Bấm nút xóa nhanh -> khôi phục đầy đủ danh sách 4 xe & xóa text controller
        await tester.tap(find.byKey(const Key('search_list_keyword_clear')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('search_list_keyword_clear')),
          findsNothing,
        );
        expect(
          tester.widget<TextField>(keywordFinder).controller?.text,
          isEmpty,
        );
        expect(find.text('Tìm thấy 4 xe trống'), findsOneWidget);

        // 5. Gõ từ khóa không khớp -> hiển thị Empty State với 2 nút hành động
        await tester.enterText(keywordFinder, 'Ferrari SF90');
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 0 xe trống'), findsOneWidget);
        expect(find.byKey(const Key('search_empty_state')), findsOneWidget);
        expect(find.text('Xóa từ khóa tìm kiếm'), findsOneWidget);
        expect(find.text('Đặt lại bộ lọc'), findsOneWidget);

        // Bấm `Xóa từ khóa tìm kiếm` -> xóa controller text & khôi phục 4 xe gần bạn
        await tester.tap(
          find.byKey(const Key('search_empty_clear_keyword_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(keywordFinder).controller?.text,
          isEmpty,
        );
        expect(find.text('Tìm thấy 4 xe trống'), findsOneWidget);

        // Gõ lại từ khóa không khớp rồi bấm `Đặt lại bộ lọc` (clearAllFilters)
        // -> xóa đồng thời controller text & mọi bộ lọc, trả về 7 xe SGN
        await tester.enterText(keywordFinder, 'Bugatti Chiron');
        await tester.pumpAndSettle();
        expect(find.text('Tìm thấy 0 xe trống'), findsOneWidget);
        await tester.tap(find.byKey(const Key('search_clear_filters_btn')));
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(keywordFinder).controller?.text,
          isEmpty,
        );
        expect(
          container.read(vehicleSearchListNotifierProvider).searchQuery,
          isEmpty,
        );
        expect(find.text('Tìm thấy 7 xe trống'), findsOneWidget);
      },
    );

    testWidgets(
      'sheet Chỉnh sửa địa điểm & thời lượng thuê mở trên Root Navigator phủ thanh 5 tab, lọc "san bay" & nhận địa chỉ tùy chỉnh',
      (tester) async {
        final container = _createTestContainer();
        addTearDown(() {
          container.dispose();
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await _pumpSearchScreenViaRouter(tester, container);

        await tester.tap(find.byKey(const Key('search_summary_pill')));
        await tester.pumpAndSettle();

        final sheetTitleFinder = find.byKey(
          const Key('search_quick_edit_sheet_title'),
        );
        expect(sheetTitleFinder, findsOneWidget);

        // Xác minh BottomSheet mở bằng useRootNavigator: true (phủ kín đáy màn hình,
        // không để thanh 5 tab RenterShellScaffold lọt xuống dưới sheet).
        final sheetNav = Navigator.of(tester.element(sheetTitleFinder));
        final rootNav = Navigator.of(
          tester.element(find.byType(VehicleSearchListScreen)),
          rootNavigator: true,
        );
        expect(sheetNav, same(rootNav));
        final sheetRect = tester.getRect(find.byType(BottomSheet));
        expect(sheetRect.bottom, closeTo(915.0, 1.0));

        // 1. Gõ "san bay" vào ô tìm kiếm địa điểm -> lọc trực tiếp các gợi ý sân bay
        final sheetSearchFinder = find.byKey(
          const Key('sheet_location_search_field'),
        );
        expect(sheetSearchFinder, findsOneWidget);
        await tester.enterText(sheetSearchFinder, 'san bay');
        await tester.pumpAndSettle();

        expect(
          find.text('Sân bay Tân Sơn Nhất, Quận Tân Bình'),
          findsOneWidget,
        );
        expect(find.text('Quận 7, Phú Mỹ Hưng, TP.HCM'), findsNothing);

        // 2. Gõ địa chỉ tùy chỉnh "123 Nguyễn Huệ, Quận 1" -> hiện tùy chọn địa chỉ tùy chỉnh
        await tester.enterText(sheetSearchFinder, '123 Nguyễn Huệ, Quận 1');
        await tester.pumpAndSettle();

        final customTileFinder = find.byKey(
          const Key('sheet_use_custom_address_tile'),
        );
        expect(customTileFinder, findsOneWidget);

        await tester.tap(customTileFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('search_edit_apply_btn')));
        await tester.pumpAndSettle();

        // Xác minh thanh tóm tắt đã cập nhật đúng địa chỉ tùy chỉnh
        expect(
          find.text('123 Nguyễn Huệ, Quận 1 • 15/12 — 18/12 (3 ngày)'),
          findsOneWidget,
        );
        expect(
          container.read(vehicleSearchListNotifierProvider).pickupAddress,
          '123 Nguyễn Huệ, Quận 1',
        );
      },
    );

    testWidgets(
      'sheet Chọn điểm nhận xe trên RenterHomeScreen mở trên Root Navigator phủ thanh 5 tab & chọn được địa chỉ tùy chỉnh',
      (tester) async {
        final container = _createTestContainer();
        addTearDown(() {
          container.dispose();
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const DrivoApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('home_pickup_location_box')));
        await tester.pumpAndSettle();

        final titleFinder = find.byKey(
          const Key('pickup_location_sheet_title'),
        );
        expect(titleFinder, findsOneWidget);

        final sheetNav = Navigator.of(tester.element(titleFinder));
        final rootNav = Navigator.of(
          tester.element(find.byType(RenterHomeScreen)),
          rootNavigator: true,
        );
        expect(sheetNav, same(rootNav));
        final sheetRect = tester.getRect(find.byType(BottomSheet));
        expect(sheetRect.bottom, closeTo(915.0, 1.0));

        await tester.enterText(
          find.byKey(const Key('home_pickup_search_field')),
          '123 Nguyễn Huệ, Quận 1',
        );
        await tester.pumpAndSettle();

        final customTile = find.byKey(
          const Key('sheet_use_custom_address_tile'),
        );
        expect(customTile, findsOneWidget);
        await tester.tap(customTile);
        await tester.pumpAndSettle();

        expect(find.text('Điểm nhận: 123 Nguyễn Huệ, Quận 1'), findsOneWidget);
      },
    );

    testWidgets(
      'SearchSummaryAppBar hoạt động tương thích ngược độc lập khi không truyền onSearchQueryChanged',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SearchSummaryAppBar(
                summaryText: 'Quận 2, TP. Thủ Đức • 15/12 — 18/12 (3 ngày)',
                activeAdvancedFilterCount: 2,
                onTapBack: () {},
                onTapEditSummary: () {},
                onTapAdvancedFilter: () {},
              ),
            ),
          ),
        );

        expect(find.byKey(const Key('search_summary_pill')), findsOneWidget);
        expect(
          find.byKey(const Key('search_advanced_filter_badge')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('search_list_keyword_field')),
          findsNothing,
        );
        expect(tester.getSize(find.byType(SearchSummaryAppBar)).height, 56.0);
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

      final container = _createTestContainer();

      try {
        await _pumpSearchScreenViaRouter(tester, container, viewport: viewport);

        // Kiểm tra ô tìm kiếm từ khóa trực tiếp (khớp xe, không khớp -> empty state, rồi xóa)
        final keywordField = find.byKey(const Key('search_list_keyword_field'));
        await tester.enterText(keywordField, 'vf6');
        await tester.pumpAndSettle();
        await tester.enterText(keywordField, 'KhongTonTai999');
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('search_empty_clear_keyword_btn')),
        );
        await tester.pumpAndSettle();

        // Cuộn danh sách dọc xuống hết các thẻ xe
        await tester.drag(
          find.byKey(const Key('search_vehicle_list_view')),
          const Offset(0, -600),
        );
        await tester.pumpAndSettle();

        // Cuộn dải 7 chip lọc nhanh
        await tester.drag(
          find.byKey(const Key('search_quick_filters_list')),
          const Offset(-340, 0),
        );
        await tester.pumpAndSettle();

        // Mở & đóng BottomSheet Sắp xếp
        await tester.tap(find.byKey(const Key('search_sort_btn')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('search_sort_option_priceLowToHigh')),
        );
        await tester.pumpAndSettle();

        // Mở BottomSheet Sửa nhanh địa điểm/ngày với giao diện tìm kiếm mới
        await tester.tap(find.byKey(const Key('search_summary_pill')));
        await tester.pumpAndSettle();
        final sheetSearch = find.byKey(
          const Key('sheet_location_search_field'),
        );
        await tester.enterText(sheetSearch, 'san bay');
        await tester.pumpAndSettle();
        await tester.enterText(sheetSearch, '123 Nguyễn Huệ, Quận 1');
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('sheet_use_custom_address_tile')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('search_edit_apply_btn')));
        await tester.pumpAndSettle();

        // Mở & đóng BottomSheet Bộ lọc nâng cao
        await tester.tap(find.byKey(const Key('search_advanced_filter_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('search_adv_apply_btn')));
        await tester.pumpAndSettle();

        // Chuyển sang Bản đồ & quay lại Danh sách
        await tester.tap(find.byKey(const Key('search_floating_map_fab')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('search_view_mode_list')));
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
      'VehicleSearchListScreen + 5-Tab Shell: 0 RenderFlex overflow trên 360x800',
      (tester) async {
        await verifyNoOverflowAt(tester, const Size(360, 800));
      },
    );

    testWidgets(
      'VehicleSearchListScreen + 5-Tab Shell: 0 RenderFlex overflow trên 412x915',
      (tester) async {
        await verifyNoOverflowAt(tester, const Size(412, 915));
      },
    );
  });
}
