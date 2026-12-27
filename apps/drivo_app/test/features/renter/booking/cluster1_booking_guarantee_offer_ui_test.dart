import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/features/offer/presentation/offer_chat_card.dart';
import 'package:drivo_app/features/offer/presentation/offer_screen.dart';
import 'package:drivo_app/features/renter/booking/presentation/booking_creation_screen.dart';
import 'package:drivo_app/features/renter/guarantee/data/guarantee_repository_impl.dart';
import 'package:drivo_app/features/renter/guarantee/presentation/guarantee_checkout_screen.dart';
import 'package:drivo_app/features/renter/guarantee/presentation/guarantee_selector_card.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const AppEnv _devTestEnv = AppEnv(
  environment: AppEnvironment.dev,
  appName: 'Drivo DEV',
  apiBaseUrl: 'https://api-dev.drivo.vn/v1',
  wsUrl: 'wss://ws-dev.drivo.vn/v1',
  mapStyleUrl: 'https://maps-dev.drivo.vn/style.json',
  supportHotline: '1900-0000-00',
  enableDebugBanner: false,
);

final class _InstantOfflineHttpAdapter implements HttpClientAdapter {
  const _InstantOfflineHttpAdapter();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Deterministic offline test adapter for Cluster 1 UI tests',
    );
  }

  @override
  void close({bool force = false}) {}
}

DrivoApiClient _offlineApiClient() {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://offline-c1.drivo.test/v1',
      connectTimeout: const Duration(milliseconds: 25),
      receiveTimeout: const Duration(milliseconds: 25),
    ),
  )..httpClientAdapter = const _InstantOfflineHttpAdapter();

  return DrivoApiClient(
    config: const DrivoApiConfig(
      baseUrl: 'https://offline-c1.drivo.test/v1',
      connectTimeout: Duration(milliseconds: 25),
      receiveTimeout: Duration(milliseconds: 25),
    ),
    dio: dio,
    enableLogging: false,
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
      appEnvProvider.overrideWithValue(_devTestEnv),
      drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
      guaranteeRepositoryProvider.overrideWithValue(
        GuaranteeRepositoryImpl(urlLauncher: (_) async => true),
      ),
    ],
    child: app,
  );
}

void _expectNoBannedTerms(WidgetTester tester) {
  final allTexts = <String>[];
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    if (widget.data != null) {
      allTexts.add(widget.data!);
    } else if (widget.textSpan != null) {
      allTexts.add(widget.textSpan!.toPlainText());
    }
  }
  final joined = allTexts.join('\n').toLowerCase();
  const bannedTerms = <String>[
    'zoto',
    'ví chủ xe',
    'ví khách',
    'nạp ví',
    'ví drivo',
    'giá cuối',
    '100%',
    'tuyệt đối',
    'triệt để',
    '0 rủi ro',
  ];
  for (final term in bannedTerms) {
    expect(
      joined.contains(term),
      isFalse,
      reason: 'Phát hiện từ cấm "$term" trong giao diện đang hiển thị.',
    );
  }
}

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    220,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final monStart = DateTime.utc(2026, 12, 14, 2);
  final friEnd = DateTime.utc(2026, 12, 18, 2);

  group('Cluster 1 — BookingCreationScreen UI, Interactions & Compliance', () {
    testWidgets(
      'hiển thị chuẩn DRIVO (DrivoCheckoutStepper, Gallery Artwork, gói thuê, voucher, người lái phụ, sticky CTA) và không từ cấm',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapScreen(
            const BookingCreationScreen(vehicleId: 'veh_hcmc_vf6_01'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Xác nhận yêu cầu đặt xe'), findsOneWidget);
        expect(find.textContaining('#DRIVO-VF6'), findsOneWidget);
        expect(find.byType(DrivoCheckoutStepper), findsOneWidget);
        expect(find.byType(DrivoVehicleGalleryArtwork), findsOneWidget);
        expect(
          find.byKey(const Key('booking_hourly_eligibility_note')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('booking_pkg_DAILY_STANDARD')),
          findsOneWidget,
        );

        // Chuyển gói thuê tháng đơn giản
        await tester.ensureVisible(
          find.byKey(const Key('booking_pkg_MONTHLY_SIMPLE')),
        );
        await tester.tap(find.byKey(const Key('booking_pkg_MONTHLY_SIMPLE')));
        await tester.pumpAndSettle();

        // Áp dụng nhanh mã ưu đãi DRIVO150K
        await tester.scrollUntilVisible(
          find.byKey(const Key('booking_apply_voucher_quick_btn')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(
          find.byKey(const Key('booking_apply_voucher_quick_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('booking_voucher_status_text')),
          findsOneWidget,
        );
        expect(find.textContaining('DRIVO150K'), findsWidgets);

        // Chọn xe dự phòng Multi-Car RtB
        await tester.scrollUntilVisible(
          find.byKey(const Key('booking_multirtb_veh_hcmc_vf8_02')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(
          find.byKey(const Key('booking_multirtb_veh_hcmc_vf8_02')),
        );
        await tester.pumpAndSettle();

        // Giao xe tận nơi & chọn 1 người lái phụ -> bộ đếm 1/2
        await tester.scrollUntilVisible(
          find.byKey(const Key('booking_delivery_switch')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('booking_delivery_switch')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Trần Minh Quân (B2 · eKYC OK)'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Trần Minh Quân (B2 · eKYC OK)'));
        await tester.pumpAndSettle();
        expect(find.text('1/2'), findsOneWidget);

        // Nút submit cố định đáy là FilledButton thật bên trong DrivoGradientPillButton
        final submitBtn = tester.widget<FilledButton>(
          find.byKey(const Key('booking_create_submit_btn')),
        );
        expect(submitBtn.onPressed, isNotNull);
        expect(
          find.text('Tạo đơn PENDING_PAYMENT & Sang Thanh toán TGTT'),
          findsOneWidget,
        );

        // Bỏ tick điều khoản pháp lý -> submit báo lỗi qua DrivoTrustNoticeBanner
        await tester.scrollUntilVisible(
          find.byKey(const Key('booking_accept_exclusions_checkbox')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(
          find.byKey(const Key('booking_accept_exclusions_checkbox')),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('booking_create_submit_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(DrivoTrustNoticeBanner), findsWidgets);

        // Tick lại điều khoản & tạo đơn thành công -> hiện thẻ biên nhận
        await tester.tap(
          find.byKey(const Key('booking_accept_exclusions_checkbox')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('booking_create_submit_btn')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Đã tạo đơn'), findsOneWidget);

        _expectNoBannedTerms(tester);
      },
    );
  });

  group(
    'Cluster 1 — GuaranteeCheckoutScreen UI, PCI SAQ-A & 3DS2 Timeline',
    () {
      testWidgets(
        'hiển thị FLAG_SECURE badge, PCI SAQ-A banner, GuaranteeSelectorCard nguyên vẹn, MIT consent, 3DS2 timeline & nút sang Thanh toán TGTT',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          var proceedTapped = false;
          await tester.pumpWidget(
            _wrapScreen(
              GuaranteeCheckoutScreen(
                bookingId: 'bk_c1_g01',
                onProceedToPayment: () => proceedTapped = true,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(DrivoSecureScreenBadge), findsOneWidget);
          expect(
            find.byKey(const Key('guarantee_flag_secure_badge')),
            findsOneWidget,
          );
          expect(find.byType(GuaranteeSelectorCard), findsOneWidget);
          expect(
            find.byKey(const Key('guarantee_pci_trust_banner')),
            findsOneWidget,
          );
          // PCI DSS SAQ-A: Không có ô nhập số thẻ / CVV nào trên màn hình
          expect(find.byType(TextField), findsNothing);

          // Chọn phương thức phong tỏa thẻ Pre-auth
          await _scrollAndTap(
            tester,
            find.byKey(const Key('guarantee_option_card_preauth')),
          );

          await tester.scrollUntilVisible(
            find.byKey(const Key('guarantee_start_preauth_btn')),
            220,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(
            find.byKey(const Key('guarantee_start_preauth_btn')),
          );
          await tester.pumpAndSettle();
          final preauthBtn = tester.widget<FilledButton>(
            find.byKey(const Key('guarantee_start_preauth_btn')),
          );
          expect(preauthBtn.onPressed, isNotNull);

          // Bấm khi chưa đồng ý MIT -> hiển thị lỗi
          await tester.tap(
            find.byKey(const Key('guarantee_start_preauth_btn')),
          );
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.byKey(const Key('guarantee_error_text')),
            220,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.byKey(const Key('guarantee_error_text')), findsOneWidget);

          // Đồng ý MIT riêng biệt & mở cổng Hosted 3DS2
          await tester.ensureVisible(
            find.byKey(const Key('guarantee_mit_consent_checkbox')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const Key('guarantee_mit_consent_checkbox')),
          );
          await tester.pumpAndSettle();
          await _scrollAndTap(
            tester,
            find.byKey(const Key('guarantee_start_preauth_btn')),
          );

          await tester.scrollUntilVisible(
            find.byKey(const Key('guarantee_preauth_timeline_card')),
            250,
            scrollable: find.byType(Scrollable).first,
          );
          expect(
            find.byKey(const Key('guarantee_preauth_timeline_card')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('guarantee_preauth_status_text')),
            findsOneWidget,
          );

          // Mô phỏng chuyển sang Đang phong tỏa -> Giải tỏa hạn mức
          await _scrollAndTap(
            tester,
            find.byKey(const Key('guarantee_sim_3ds_hold_btn')),
          );
          expect(
            find.textContaining('Đang phong tỏa hạn mức thẻ'),
            findsOneWidget,
          );

          await _scrollAndTap(
            tester,
            find.byKey(const Key('guarantee_sim_release_btn')),
          );
          expect(
            tester
                .widget<Text>(
                  find.byKey(const Key('guarantee_preauth_status_text')),
                )
                .data,
            contains('Đã giải tỏa toàn bộ hạn mức'),
          );

          // Nút chuyển sang Thanh toán TGTT
          await _scrollAndTap(
            tester,
            find.text('Sang màn hình Thanh toán TGTT'),
          );
          expect(proceedTapped, isTrue);

          _expectNoBannedTerms(tester);
        },
      );
    },
  );

  group('Cluster 1 — OfferScreen UI, Guardrails & Owner Counter Flow', () {
    testWidgets(
      'hiển thị rào chắn xanh ngày thường, khóa đỏ ngày lễ, gửi đề xuất tạo OfferChatCard và hiện ô đề xuất lại cho Chủ xe',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // 1. Trạng thái bị khóa ngày lễ/cao điểm
        await tester.pumpWidget(
          _wrapScreen(
            OfferScreen(
              bookingId: 'bk_c1_holiday',
              startAtUtc: monStart,
              endAtUtc: friEnd,
              isHolidayOrPeak: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('offer_guardrails_banner')),
          findsOneWidget,
        );
        expect(
          find.text('Đề xuất giá đang bị khóa theo rào chắn'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('offer_submit_form_card')), findsNothing);
        _expectNoBannedTerms(tester);

        // 2. Trạng thái hợp lệ 4 ngày thường T2-T6 -> gửi đề xuất & kiểm tra chế độ Chủ xe
        final container = ProviderContainer(
          overrides: [
            appEnvProvider.overrideWithValue(_devTestEnv),
            drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapScreen(
            OfferScreen(
              bookingId: 'bk_c1_weekday',
              vehicleName: 'VinFast VF 6 Plus',
              listedDailyRate: const Money.vnd(1100000),
              startAtUtc: monStart,
              endAtUtc: friEnd,
              isHolidayOrPeak: false,
            ),
            container: container,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('offer_submit_form_card')), findsOneWidget);
        expect(
          find.byKey(const Key('offer_proposed_rate_field')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('offer_note_field')), findsOneWidget);

        final submitOfferBtn = tester.widget<FilledButton>(
          find.byKey(const Key('offer_submit_button')),
        );
        expect(submitOfferBtn.onPressed, isNotNull);

        await tester.enterText(
          find.byKey(const Key('offer_note_field')),
          'Lịch trình công tác 4 ngày thường T2-T6.',
        );
        await tester.tap(find.byKey(const Key('offer_submit_button')));
        await tester.pumpAndSettle();

        expect(find.byType(OfferChatCard), findsOneWidget);
        expect(find.byKey(const Key('offer_status_banner')), findsOneWidget);
        _expectNoBannedTerms(tester);

        // 3. Vai trò Chủ xe thấy thẻ nhập giá đề xuất lại sau khi gửi đề xuất
        container
            .read(sessionProvider.notifier)
            .updateOwnerStatus(OwnerStatus.approved);
        container.read(sessionProvider.notifier).switchRole(UserRole.owner);

        await tester.pumpWidget(
          _wrapScreen(
            OfferScreen(
              key: const ValueKey('owner_offer_screen'),
              bookingId: 'bk_c1_owner_counter',
              startAtUtc: monStart,
              endAtUtc: friEnd,
              isHolidayOrPeak: false,
            ),
            container: container,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('offer_submit_button')));
        await tester.pumpAndSettle();

        expect(find.byType(OfferChatCard), findsOneWidget);
        expect(
          find.byKey(const Key('offer_counter_rate_field')),
          findsOneWidget,
        );
        _expectNoBannedTerms(tester);
      },
    );
  });

  group(
    'Zero RenderFlex Overflow Matrix — 360x800 & 412x915 (All 3 Screens)',
    () {
      Future<void> verifyZeroOverflow(
        WidgetTester tester, {
        required Size viewport,
        required String label,
        required Widget screen,
        required Future<void> Function(WidgetTester tester) exercise,
      }) async {
        final capturedErrors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = capturedErrors.add;

        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;

        try {
          await tester.pumpWidget(_wrapScreen(screen));
          await tester.pumpAndSettle();
          await exercise(tester);
        } finally {
          FlutterError.onError = previousOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }

        expect(
          capturedErrors,
          isEmpty,
          reason:
              'Phát hiện lỗi layout/overflow trên $label tại $viewport:\n'
              '${capturedErrors.map((e) => e.exceptionAsString()).join('\n')}',
        );
      }

      for (final viewport in const <Size>[Size(360, 800), Size(412, 915)]) {
        final vpTag = '${viewport.width.toInt()}x${viewport.height.toInt()}';

        testWidgets('BookingCreationScreen: 0 RenderFlex overflow tại $vpTag', (
          tester,
        ) async {
          await verifyZeroOverflow(
            tester,
            viewport: viewport,
            label: 'BookingCreationScreen',
            screen: const BookingCreationScreen(vehicleId: 'veh_hcmc_vf8_02'),
            exercise: (t) async {
              await _scrollAndTap(
                t,
                find.byKey(const Key('booking_apply_voucher_quick_btn')),
              );

              await t.scrollUntilVisible(
                find.byKey(const Key('booking_accept_exclusions_checkbox')),
                250,
                scrollable: find.byType(Scrollable).first,
              );
              await t.pumpAndSettle();

              await t.tap(find.byKey(const Key('booking_create_submit_btn')));
              await t.pumpAndSettle();
            },
          );
        });

        testWidgets(
          'GuaranteeCheckoutScreen: 0 RenderFlex overflow tại $vpTag',
          (tester) async {
            await verifyZeroOverflow(
              tester,
              viewport: viewport,
              label: 'GuaranteeCheckoutScreen',
              screen: GuaranteeCheckoutScreen(
                bookingId: 'bk_overflow_$vpTag',
                onProceedToPayment: () {},
              ),
              exercise: (t) async {
                await _scrollAndTap(
                  t,
                  find.byKey(const Key('guarantee_option_card_preauth')),
                );
                await _scrollAndTap(
                  t,
                  find.byKey(const Key('guarantee_mit_consent_checkbox')),
                );
                await _scrollAndTap(
                  t,
                  find.byKey(const Key('guarantee_start_preauth_btn')),
                );

                await t.scrollUntilVisible(
                  find.byKey(const Key('guarantee_proceed_payment_btn')),
                  300,
                  scrollable: find.byType(Scrollable).first,
                );
                await t.ensureVisible(
                  find.byKey(const Key('guarantee_proceed_payment_btn')),
                );
                await t.pumpAndSettle();
              },
            );
          },
        );

        testWidgets('OfferScreen: 0 RenderFlex overflow tại $vpTag', (
          tester,
        ) async {
          await verifyZeroOverflow(
            tester,
            viewport: viewport,
            label: 'OfferScreen',
            screen: OfferScreen(
              bookingId: 'bk_offer_$vpTag',
              startAtUtc: monStart,
              endAtUtc: friEnd,
              isHolidayOrPeak: false,
            ),
            exercise: (t) async {
              await t.tap(find.byKey(const Key('offer_submit_button')));
              await t.pumpAndSettle();
              await t.drag(
                find.byKey(const Key('offer_screen_scroll')),
                const Offset(0, -300),
              );
              await t.pumpAndSettle();
            },
          );
        });
      }
    },
  );
}
