import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/app/app.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/app/router/app_router.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/features/renter/booking/presentation/booking_creation_screen.dart';
import 'package:drivo_app/features/renter/discovery/domain/discovery_entities.dart';
import 'package:drivo_app/features/renter/vehicle_detail/application/vehicle_detail_notifier.dart';
import 'package:drivo_app/features/renter/vehicle_detail/domain/br01_eligibility_use_case.dart';
import 'package:drivo_app/features/renter/vehicle_detail/presentation/vehicle_detail_screen.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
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

final class _OfflineDetailHttpAdapter implements HttpClientAdapter {
  const _OfflineDetailHttpAdapter();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Offline vehicle detail test adapter',
    );
  }

  @override
  void close({bool force = false}) {}
}

DrivoApiClient _offlineApiClient() {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3001/v1'))
    ..httpClientAdapter = const _OfflineDetailHttpAdapter();
  return DrivoApiClient(
    config: const DrivoApiConfig(baseUrl: 'http://localhost:3001/v1'),
    dio: dio,
    enableLogging: false,
  );
}

void main() {
  group('CheckLicenseEligibilityUseCase — BR-01 Pure Dart Unit Tests', () {
    const useCase = CheckLicenseEligibilityUseCase();
    const params = EligibilityAndPricingParams(
      standardMinAgeYears: 21,
      standardMinTenureMonths: 12,
      luxuryMinAgeYears: 25,
      luxuryMinTenureMonths: 24,
      renterServiceFeeRate: 0.06,
      dailyInsuranceRateVnd: 90000,
      standardDepositVnd: 15000000,
      luxuryDepositVnd: 30000000,
      fineHold30dVnd: 2000000,
      bookingDepositRatio: 0.30,
    );
    final now = DateTime.utc(2026, 12, 13);
    final expectedReturn = DateTime.utc(2026, 12, 18, 11);

    test('chặn GPLX hạng B AT-only sau 2025 & B1_AT trên xe số sàn MT, cho phép trên xe AT', () {
      final bAtOnly = DriverLicenseInput(
        licenseClass: 'B',
        isAutomaticOnly: true,
        issuedAtUtc: DateTime.utc(2025, 2, 1),
        expiresAtUtc: DateTime.utc(2035, 2, 1),
        holderBirthDateUtc: DateTime.utc(1995, 4, 15),
      );

      final mtDecision = useCase.execute(
        kycVerifiedOrFallbackAllowed: true,
        license: bAtOnly,
        vehicleTransmission: VehicleTransmission.mt,
        vehicleSegment: VehicleSegmentType.standard,
        expectedReturnAtUtc: expectedReturn,
        nowUtc: now,
        params: params,
      );
      expect(mtDecision.isEligible, isFalse);
      expect(mtDecision.primaryBlockingCode, 'LICENSE_AT_ONLY_FOR_MT');

      final atDecision = useCase.execute(
        kycVerifiedOrFallbackAllowed: true,
        license: bAtOnly,
        vehicleTransmission: VehicleTransmission.at,
        vehicleSegment: VehicleSegmentType.standard,
        expectedReturnAtUtc: expectedReturn,
        nowUtc: now,
        params: params,
      );
      expect(atDecision.isEligible, isTrue);

      final legacyB1At = DriverLicenseInput(
        licenseClass: 'B1_AT',
        isAutomaticOnly: true,
        issuedAtUtc: DateTime.utc(2020, 1, 1),
        expiresAtUtc: DateTime.utc(2030, 1, 1),
        holderBirthDateUtc: DateTime.utc(1992, 6, 1),
      );
      final legacyMtDecision = useCase.execute(
        kycVerifiedOrFallbackAllowed: true,
        license: legacyB1At,
        vehicleTransmission: VehicleTransmission.mt,
        vehicleSegment: VehicleSegmentType.standard,
        expectedReturnAtUtc: expectedReturn,
        nowUtc: now,
        params: params,
      );
      expect(legacyMtDecision.isEligible, isFalse);
      expect(legacyMtDecision.primaryBlockingCode, 'LICENSE_AT_ONLY_FOR_MT');
    });

    test('chặn GPLX hết hạn trước hoặc đúng thời điểm trả xe dự kiến', () {
      final expiresOnReturn = DriverLicenseInput(
        licenseClass: 'B2',
        isAutomaticOnly: false,
        issuedAtUtc: DateTime.utc(2018, 1, 1),
        expiresAtUtc: expectedReturn,
        holderBirthDateUtc: DateTime.utc(1990, 1, 1),
      );
      final decision = useCase.execute(
        kycVerifiedOrFallbackAllowed: true,
        license: expiresOnReturn,
        vehicleTransmission: VehicleTransmission.at,
        vehicleSegment: VehicleSegmentType.standard,
        expectedReturnAtUtc: expectedReturn,
        nowUtc: now,
        params: params,
      );
      expect(decision.isEligible, isFalse);
      expect(decision.primaryBlockingCode, 'LICENSE_EXPIRED');
    });
  });

  group(
    'VehicleDetailScreen — 1:1 UI, Compliance, Sheets, BR-01 & Navigation',
    () {
      testWidgets(
        'hiển thị chuẩn #DRIVO-VF6 (0 ZOTO), VinFast VF 6 Plus (2024), vuốt 1/6 -> 2/6, tim yêu thích & Bảng tính giá minh bạch',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
              ],
              child: const MaterialApp(
                localizationsDelegates: <LocalizationsDelegate<Object>>[
                  DrivoL10n.delegate,
                ],
                home: VehicleDetailScreen(vehicleId: 'veh_hcmc_vf6_01'),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // 1. Flat white AppBar + dynamic code (#DRIVO-VF6) & ZERO ZOTO
          expect(find.text('Chi tiết xe'), findsOneWidget);
          expect(find.text('#DRIVO-VF6'), findsOneWidget);
          expect(find.textContaining('ZOTO'), findsNothing);
          expect(find.textContaining('zoto'), findsNothing);

          // Toggle Favorite icon
          expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
          await tester.tap(find.byKey(const Key('vehicle_favorite_btn')));
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
          await tester.tap(find.byKey(const Key('vehicle_favorite_btn')));
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);

          // 2. Hero Carousel badges & swipe `1 / 6` -> `2 / 6`
          expect(find.text('⚡ Xe thuần điện EV'), findsOneWidget);
          expect(find.text('ZERO CỌC ⚡'), findsOneWidget);
          expect(find.text('1 / 6'), findsOneWidget);
          expect(find.byType(DrivoVehicleGalleryArtwork), findsOneWidget);

          await tester.drag(
            find.byKey(const Key('vehicle_photo_carousel')),
            const Offset(-380, 0),
          );
          await tester.pumpAndSettle();
          expect(find.text('2 / 6'), findsOneWidget);

          // 3. Title, Daily Price, Rating (`Phản hồi nhanh`, ZERO `100%`) & Zero-Cọc Banner
          expect(find.text('VinFast VF 6 Plus (2024)'), findsOneWidget);
          expect(find.textContaining('650.000 đ'), findsWidgets);
          expect(find.textContaining('Phản hồi nhanh'), findsOneWidget);
          expect(find.textContaining('100%'), findsNothing);
          expect(
            find.text('MIỄN THẾ CHẤP TIỀN MẶT (Zero Cọc)'),
            findsOneWidget,
          );
          expect(
            find.text('Dựa trên điểm tín nhiệm eKYC 98/100 của bạn'),
            findsOneWidget,
          );

          // 4. Tech specs & masked license plate `51K-928.**`
          expect(find.text('Số tự động'), findsOneWidget);
          expect(find.text('5 chỗ ngồi'), findsOneWidget);
          expect(find.text('Động cơ Điện EV'), findsOneWidget);
          expect(find.text('Tầm hoạt động: 399 km'), findsOneWidget);
          expect(
            find.text(
              'Pin: 59.6 kWh • Sạc nhanh 24 phút • Biển số: 51K-928.**',
            ),
            findsOneWidget,
          );
          expect(find.textContaining('51K-928.34'), findsNothing);

          // 5. Owner profile & BR-13 compliant amenities (ZERO free V-Green!)
          expect(find.text('Chủ xe: Nam Anh'), findsOneWidget);
          expect(find.text('Hỗ trợ sạc trạm V-Green'), findsOneWidget);
          expect(find.text('Khóa thông minh'), findsOneWidget);
          expect(find.textContaining('Sạc miễn phí V-Green'), findsNothing);
          expect(find.textContaining('(Free)'), findsNothing);

          // 6. Scroll to Transparent Price Card, P2P Mini-Map & 3 Policy Commitments
          await tester.drag(
            find.byKey(const Key('vehicle_detail_scroll')),
            const Offset(0, -420),
          );
          await tester.pumpAndSettle();

          expect(find.text('Bảng tính giá minh bạch'), findsOneWidget);
          expect(find.text('Bảng trần phụ phí'), findsOneWidget);
          expect(find.text('1.950.000 đ'), findsOneWidget);
          expect(find.text('0 đ (Không phí ẩn)'), findsOneWidget);
          expect(find.text('150.000 đ'), findsOneWidget);
          expect(find.text('0 đ (Miễn phí)'), findsOneWidget);
          expect(find.text('2.100.000 đ (Miễn thế chấp)'), findsOneWidget);

          // Legal compliance: zero banned claims
          expect(find.textContaining('giá cuối'), findsNothing);
          expect(find.textContaining('0 rủi ro'), findsNothing);

          // 7. P2P Blur Mini-Map & 3 standardized policy lines
          expect(find.byType(DrivoP2pBlurMiniMap), findsOneWidget);
          expect(
            find.text('Thảo Điền, Quận 2, TP. Thủ Đức, TP.HCM'),
            findsOneWidget,
          );
          expect(
            find.textContaining('Bảo hiểm vật chất MIC theo chuyến'),
            findsOneWidget,
          );
          expect(
            find.text(
              'Miễn phí hủy chuyến trong 1 giờ đầu (khi giờ nhận xe còn ≥ 24h)',
            ),
            findsOneWidget,
          );
          expect(
            find.text(
              'Nghiệm thu điện tử 16+ điểm minh bạch • Hỗ trợ bàn giao nhanh',
            ),
            findsOneWidget,
          );

          // 8. Sticky Bottom Bar
          expect(
            find.byKey(const Key('sticky_bar_total_price')),
            findsOneWidget,
          );
          expect(find.text('Tổng cộng / 3 ngày'), findsOneWidget);
          expect(find.text('ĐẶT XE NGAY →'), findsOneWidget);
        },
      );

      testWidgets(
        'mở đủ 4 sheet/dialog tuân thủ: BR-03 Bảng trần phụ phí, BR-04 Loại trừ Bảo hiểm MIC, BR-09 Chat có cấu trúc & Gọi số ảo',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
              ],
              child: const MaterialApp(
                localizationsDelegates: <LocalizationsDelegate<Object>>[
                  DrivoL10n.delegate,
                ],
                home: VehicleDetailScreen(vehicleId: 'veh_hcmc_vf6_01'),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // 1. BR-09 Structured Chat BottomSheet
          await tester.ensureVisible(
            find.byKey(const Key('vehicle_owner_chat_btn')),
          );
          await tester.tap(find.byKey(const Key('vehicle_owner_chat_btn')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('structured_chat_sheet_title')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('structured_chat_br09_banner')),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const Key('structured_chat_prompt_0')));
          await tester.pumpAndSettle();
          expect(find.textContaining('bảo vệ bởi Drivo'), findsOneWidget);
          await tester.tap(find.byKey(const Key('structured_chat_close_btn')));
          await tester.pumpAndSettle();

          // 2. BR-09 Virtual Call Dialog
          await tester.tap(find.byKey(const Key('vehicle_owner_call_btn')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('virtual_call_dialog_title')),
            findsOneWidget,
          );
          expect(find.textContaining('Nhánh ảo'), findsOneWidget);
          expect(
            find.byKey(const Key('virtual_call_privacy_note')),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const Key('virtual_call_close_btn')));
          await tester.pumpAndSettle();

          // Scroll to price card
          await tester.drag(
            find.byKey(const Key('vehicle_detail_scroll')),
            const Offset(0, -400),
          );
          await tester.pumpAndSettle();

          // 3. BR-03 Surcharge Caps BottomSheet
          await tester.tap(find.byKey(const Key('vehicle_surcharge_caps_btn')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('surcharge_caps_sheet_title')),
            findsOneWidget,
          );
          expect(find.textContaining('30 phút'), findsWidgets);
          await tester.scrollUntilVisible(
            find.textContaining('ΔSoC'),
            160,
            scrollable: find.byType(Scrollable).last,
          );
          expect(find.textContaining('ΔSoC'), findsOneWidget);
          await tester.tap(find.byKey(const Key('surcharge_caps_close_btn')));
          await tester.pumpAndSettle();

          // 4. BR-04 Insurance Exclusions BottomSheet
          await tester.tap(find.byKey(const Key('vehicle_insurance_info_btn')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('insurance_exclusions_sheet_title')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('insurance_deductible_callout')),
            findsOneWidget,
          );
          expect(find.textContaining('2.000.000 đ/vụ'), findsWidgets);
          await tester.tap(
            find.byKey(const Key('insurance_exclusions_close_btn')),
          );
          await tester.pumpAndSettle();
        },
      );

      testWidgets(
        'BR-01 Auto-Lock: override GPLX hạng B AT-only trên xe số sàn MT hiện cảnh báo vàng & vô hiệu hóa nút ĐẶT XE NGAY',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
                vehicleDetailLicenseInputProvider.overrideWithValue(
                  DriverLicenseInput(
                    licenseClass: 'B',
                    isAutomaticOnly: true,
                    issuedAtUtc: DateTime.utc(2025, 2, 1),
                    expiresAtUtc: DateTime.utc(2035, 2, 1),
                    holderBirthDateUtc: DateTime.utc(1995, 4, 15),
                  ),
                ),
              ],
              child: const MaterialApp(
                localizationsDelegates: <LocalizationsDelegate<Object>>[
                  DrivoL10n.delegate,
                ],
                home: VehicleDetailScreen(vehicleId: 'veh_hcmc_accent_mt_03'),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('#DRIVO-ACMT'), findsOneWidget);
          expect(find.text('Hyundai Accent MT (2023)'), findsOneWidget);
          expect(
            find.byKey(const Key('vehicle_br01_blocked_card')),
            findsOneWidget,
          );
          expect(
            find.textContaining('không đủ điều kiện lái xe số sàn (MT)'),
            findsOneWidget,
          );

          final ctaButton = tester.widget<FilledButton>(
            find.byKey(const Key('vehicle_book_now_btn')),
          );
          expect(ctaButton.onPressed, isNull);
        },
      );

      testWidgets(
        'BR-11 Dynamic Deposit Policy: khi máy chủ không mở Zero Cọc, hiển thị chính sách Cọc TGTT',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
                vehicleDetailTrustSummaryProvider.overrideWithValue(
                  const UserTrustSummary(
                    firstName: 'Duy',
                    ekycTrustScore: 62,
                    maxTrustScore: 100,
                    isZeroDepositUnlocked: false,
                    isEkycVerified: true,
                  ),
                ),
              ],
              child: const MaterialApp(
                localizationsDelegates: <LocalizationsDelegate<Object>>[
                  DrivoL10n.delegate,
                ],
                home: VehicleDetailScreen(vehicleId: 'veh_hcmc_vf6_01'),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('CỌC TGTT'), findsOneWidget);
          expect(
            find.textContaining('CỌC BẢO ĐẢM TẠI ĐỐI TÁC TGTT'),
            findsOneWidget,
          );
          expect(find.text('ZERO CỌC ⚡'), findsNothing);
        },
      );

      testWidgets(
        'Điều hướng trọn vẹn: Trang chủ -> chạm thẻ VF 6 Plus -> VehicleDetailScreen -> ĐẶT XE NGAY -> /r/booking/checkout',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final container = ProviderContainer(
            overrides: [
              appEnvProvider.overrideWithValue(_testDevEnv),
              authTokenStoreProvider.overrideWithValue(
                InMemoryAuthTokenStore(),
              ),
              drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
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

          // Scroll Home to nearby vehicle carousel and tap VF 6 Plus
          await tester.drag(
            find.byType(CustomScrollView).first,
            const Offset(0, -450),
          );
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(const Key('vehicle_card_veh_hcmc_vf6_01')),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const Key('vehicle_card_veh_hcmc_vf6_01')),
          );
          await tester.pumpAndSettle();

          final router = container.read(appRouterProvider);
          expect(
            router.routerDelegate.currentConfiguration.last.matchedLocation,
            '/r/vehicles/veh_hcmc_vf6_01',
          );
          expect(find.byType(VehicleDetailScreen), findsOneWidget);
          expect(find.text('#DRIVO-VF6'), findsOneWidget);
          expect(find.text('VinFast VF 6 Plus (2024)'), findsOneWidget);

          // Tap Sticky CTA `ĐẶT XE NGAY →` -> /r/booking/checkout?vehicleId=...&priceQuoteId=...
          await tester.tap(find.byKey(const Key('vehicle_book_now_btn')));
          await tester.pumpAndSettle();

          expect(
            router.routerDelegate.currentConfiguration.last.matchedLocation,
            '/r/booking/checkout',
          );
          expect(
            router.state.uri.queryParameters['vehicleId'],
            'veh_hcmc_vf6_01',
          );
          expect(router.state.uri.queryParameters['priceQuoteId'], isNotNull);
          expect(find.byType(BookingCreationScreen), findsOneWidget);
        },
      );
    },
  );

  group('Zero RenderFlex Overflow Matrix — 360x800 & 412x915', () {
    Future<void> verifyNoOverflowAt(
      WidgetTester tester, {
      required Size viewport,
      required String vehicleId,
      DriverLicenseInput? licenseOverride,
    }) async {
      final capturedErrors = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = capturedErrors.add;

      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;

      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
              if (licenseOverride != null)
                vehicleDetailLicenseInputProvider.overrideWithValue(
                  licenseOverride,
                ),
            ],
            child: MaterialApp(
              localizationsDelegates: const <LocalizationsDelegate<Object>>[
                DrivoL10n.delegate,
              ],
              home: VehicleDetailScreen(vehicleId: vehicleId),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Scroll full detail page and swipe carousel to verify every section has 0 overflow
        await tester.drag(
          find.byKey(const Key('vehicle_photo_carousel')),
          const Offset(-300, 0),
        );
        await tester.pumpAndSettle();

        await tester.drag(
          find.byKey(const Key('vehicle_detail_scroll')),
          const Offset(0, -600),
        );
        await tester.pumpAndSettle();
      } finally {
        FlutterError.onError = previousOnError;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }

      expect(
        capturedErrors,
        isEmpty,
        reason:
            'Phát hiện lỗi layout/overflow tại $viewport ($vehicleId): '
            '${capturedErrors.map((e) => e.exceptionAsString()).join('\n')}',
      );
    }

    testWidgets(
      'VehicleDetailScreen (VF 6 Plus): 0 RenderFlex overflow trên 360x800',
      (tester) async {
        await verifyNoOverflowAt(
          tester,
          viewport: const Size(360, 800),
          vehicleId: 'veh_hcmc_vf6_01',
        );
      },
    );

    testWidgets(
      'VehicleDetailScreen (VF 6 Plus): 0 RenderFlex overflow trên 412x915',
      (tester) async {
        await verifyNoOverflowAt(
          tester,
          viewport: const Size(412, 915),
          vehicleId: 'veh_hcmc_vf6_01',
        );
      },
    );

    testWidgets(
      'VehicleDetailScreen (BR-01 Blocked MT): 0 RenderFlex overflow trên 360x800',
      (tester) async {
        await verifyNoOverflowAt(
          tester,
          viewport: const Size(360, 800),
          vehicleId: 'veh_hcmc_accent_mt_03',
          licenseOverride: DriverLicenseInput(
            licenseClass: 'B',
            isAutomaticOnly: true,
            issuedAtUtc: DateTime.utc(2025, 2, 1),
            expiresAtUtc: DateTime.utc(2035, 2, 1),
            holderBirthDateUtc: DateTime.utc(1995, 4, 15),
          ),
        );
      },
    );
  });
}
