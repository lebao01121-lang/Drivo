import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/features/auth/presentation/auth_screen.dart';
import 'package:drivo_app/features/consent_privacy/presentation/consent_screen.dart';
import 'package:drivo_app/features/ekyc/data/ekyc_repository_impl.dart';
import 'package:drivo_app/features/ekyc/presentation/ekyc_screen.dart';
import 'package:drivo_app/features/passport_kyc/presentation/passport_kyc_card.dart';
import 'package:drivo_app/features/passport_kyc/presentation/passport_kyc_screen.dart';
import 'package:drivo_app/features/role_switch/presentation/become_owner_screen.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_ekyc/drivo_ekyc.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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

void _expectNoBannedTerms(
  WidgetTester tester, {
  bool forbidBareWallet = false,
}) {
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
  if (forbidBareWallet) {
    expect(
      RegExp(r'\bví\b', caseSensitive: false).hasMatch(allTexts),
      isFalse,
      reason: 'Không được hiển thị từ "Ví" trên màn hình Chủ xe DRIVO.',
    );
  }
}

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
      reason: 'Deterministic offline test adapter for Cluster 3',
    );
  }

  @override
  void close({bool force = false}) {}
}

DrivoApiClient _createOfflineApiClient() {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://offline-c3-test.drivo.vn/v1',
      connectTimeout: const Duration(milliseconds: 20),
      receiveTimeout: const Duration(milliseconds: 20),
    ),
  )..httpClientAdapter = const _InstantOfflineHttpAdapter();
  return DrivoApiClient(
    config: const DrivoApiConfig(
      baseUrl: 'https://offline-c3-test.drivo.vn/v1',
      connectTimeout: Duration(milliseconds: 20),
      receiveTimeout: Duration(milliseconds: 20),
    ),
    dio: dio,
    enableLogging: false,
  );
}

final class _SandboxDrivoEkyc extends DrivoEkyc {
  @override
  Future<bool> hasNfcHardware() async => true;

  @override
  Future<EkycSessionResult> startCccdNfcAndLiveness(
    EkycStartRequest request,
  ) async {
    return EkycSessionResult(
      sessionId: request.sessionId,
      success: true,
      vendorSessionToken: 'c3_nfc_token_${request.sessionId}',
      attemptNumber: request.attemptNumber,
      firstAttemptSuccess: true,
      hardwareHasNfc: true,
      chipMaskedId: '079***8842',
      livenessPassed: true,
      livenessConfidence: 0.98,
      passiveAuthVerified: true,
      vendorProvider: request.vendorProvider,
      completedAtEpochMs: DateTime.utc(2026, 12, 13, 11).millisecondsSinceEpoch,
    );
  }
}

final class _RecordingSecureScreen extends DrivoSecureScreen {
  final List<bool> enabledCalls = <bool>[];
  final List<String?> watermarkCodes = <String?>[];

  @override
  Future<void> setSecureModeEnabled(bool enabled) async {
    enabledCalls.add(enabled);
  }

  @override
  Future<void> setDynamicWatermark(SecureScreenWatermarkConfig? config) async {
    watermarkCodes.add(config?.screenCode);
  }
}

Future<void> _scrollAndTap(WidgetTester tester, Finder target) async {
  final scrollable = find.byType(Scrollable).first;
  await tester.scrollUntilVisible(target, 220, scrollable: scrollable);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Widget _wrapScreen(
  Widget child, {
  ProviderContainer? container,
  Locale locale = DrivoLocales.vi,
}) {
  final app = MaterialApp(
    theme: DrivoTheme.forRole(DrivoUiRole.renter),
    locale: locale,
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

  final offlineApi = _createOfflineApiClient();
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      drivoApiClientProvider.overrideWithValue(offlineApi),
      ekycRepositoryProvider.overrideWithValue(
        EkycRepositoryImpl(
          apiClient: offlineApi,
          ekycPlugin: _SandboxDrivoEkyc(),
        ),
      ),
    ],
    child: app,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Cluster 3 UI Redesign — Onboarding, Privacy & KYC (6 Screens)', () {
    testWidgets(
      'SplashScreen renders IceWaveHeaderBackdrop, DrivoLogoMark(76), DRIVO wordmark, tagline, teal progress & routes to /r/explore',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final router = GoRouter(
          initialLocation: '/splash',
          routes: <RouteBase>[
            GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
            GoRoute(
              path: '/r/explore',
              builder: (_, _) =>
                  const Scaffold(body: Center(child: Text('EXPLORE_ROUTE_OK'))),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp.router(
              theme: DrivoTheme.forRole(DrivoUiRole.renter),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(IceWaveHeaderBackdrop), findsOneWidget);
        final logo = tester.widget<DrivoLogoMark>(
          find.byKey(const Key('splash_logo_mark')),
        );
        expect(logo.size, 76);
        expect(find.text('DRIVO'), findsOneWidget);
        expect(
          find.text('Thuê xe tự lái & xe điện • Minh bạch'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('splash_progress_indicator')),
          findsOneWidget,
        );
        expect(find.byType(DrivoGradientPillButton), findsOneWidget);
        expect(find.byKey(const Key('splash_continue_btn')), findsOneWidget);
        _expectNoBannedTerms(tester);

        await tester.tap(find.byKey(const Key('splash_continue_btn')));
        await tester.pumpAndSettle();
        expect(find.text('EXPLORE_ROUTE_OK'), findsOneWidget);
      },
    );

    testWidgets(
      'ConsentPrivacyScreen enforces 4 independent Law 91/2025 switches, Marketing default OFF & DrivoGradientPillButton submit',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final offlineApi = _createOfflineApiClient();
        final container = ProviderContainer(
          overrides: [drivoApiClientProvider.overrideWithValue(offlineApi)],
        );
        addTearDown(container.dispose);
        container.read(sessionProvider.notifier).signOut();

        final router = GoRouter(
          initialLocation: '/consent',
          routes: <RouteBase>[
            GoRoute(
              path: '/consent',
              builder: (_, _) => const ConsentPrivacyScreen(),
            ),
            GoRoute(
              path: '/r/explore',
              builder: (_, _) => const Scaffold(
                body: Center(child: Text('CONSENT_SAVED_EXPLORE')),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: DrivoTheme.forRole(DrivoUiRole.renter),
              locale: DrivoLocales.vi,
              supportedLocales: DrivoLocales.supported,
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                DrivoL10n.delegate,
                DrivoAppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('consent_law91_trust_header')),
          findsOneWidget,
        );
        expect(find.byType(DrivoSectionCard), findsNWidgets(4));
        expect(find.text('Bắt buộc'), findsNWidgets(2));
        expect(find.text('Tùy chọn (Mặc định TẮT)'), findsNWidgets(2));

        final basicSw = tester.widget<SwitchListTile>(
          find.byKey(const Key('consent_switch_basic')),
        );
        final bioSw = tester.widget<SwitchListTile>(
          find.byKey(const Key('consent_switch_biometric')),
        );
        final teleSw = tester.widget<SwitchListTile>(
          find.byKey(const Key('consent_switch_telematics')),
        );
        final mktSw = tester.widget<SwitchListTile>(
          find.byKey(const Key('consent_switch_marketing')),
        );
        expect(basicSw.value, isFalse);
        expect(bioSw.value, isFalse);
        expect(teleSw.value, isFalse);
        expect(mktSw.value, isFalse);
        _expectNoBannedTerms(tester);

        // Chưa bật mục bắt buộc -> báo lỗi xác thực
        final submitBtn = find.byKey(const Key('consent_submit_btn'));
        await _scrollAndTap(tester, submitBtn);
        expect(find.byKey(const Key('consent_error_text')), findsOneWidget);

        // Bật độc lập mục (1) & (2), giữ nguyên Marketing TẮT -> xác nhận thành công
        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, 600),
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(
          tester,
          find.byKey(const Key('consent_switch_basic')),
        );
        await _scrollAndTap(
          tester,
          find.byKey(const Key('consent_switch_biometric')),
        );
        await _scrollAndTap(tester, submitBtn);

        expect(find.text('CONSENT_SAVED_EXPLORE'), findsOneWidget);
        expect(
          container.read(sessionProvider).consents.marketingPromotions,
          isFalse,
        );
        expect(container.read(sessionProvider).hasRequiredConsents, isTrue);
      },
    );

    testWidgets(
      'EkycScreen preserves FLAG_SECURE + watermark, renders DrivoNfcScanGuideArtwork, 3-step strip, non-NFC fallback, buffer wipe & 0/2 secondary drivers',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeSecure = _RecordingSecureScreen();
        await tester.pumpWidget(
          _wrapScreen(EkycScreen(secureScreen: fakeSecure)),
        );
        await tester.pumpAndSettle();

        expect(fakeSecure.enabledCalls, contains(true));
        expect(fakeSecure.watermarkCodes, contains('EKYC_CCCD_GPLX'));
        expect(find.byType(DrivoSecureScreenBadge), findsOneWidget);
        expect(find.byType(DrivoCheckoutStepper), findsOneWidget);
        expect(find.byType(DrivoNfcScanGuideArtwork), findsOneWidget);
        expect(find.text('NFC CCCD'), findsOneWidget);
        expect(find.text('Liveness'), findsOneWidget);
        expect(find.text('GPLX OCR'), findsOneWidget);
        _expectNoBannedTerms(tester);

        // Bật chế độ không NFC -> hiện thẻ luồng dự phòng không NFC
        await _scrollAndTap(
          tester,
          find.byKey(const Key('ekyc_has_nfc_switch')),
        );
        expect(
          find.byKey(const Key('ekyc_non_nfc_fallback_card')),
          findsOneWidget,
        );

        // Chuyển lại có NFC & chạy xác minh
        await _scrollAndTap(
          tester,
          find.byKey(const Key('ekyc_has_nfc_switch')),
        );
        await _scrollAndTap(tester, find.byKey(const Key('ekyc_start_btn')));
        expect(find.byKey(const Key('ekyc_result_text')), findsOneWidget);

        // Nộp OCR GPLX -> xác nhận huy hiệu xóa trắng RAM & đúng 1 thông báo 'Đã xóa'
        final submitLicense = find.byKey(const Key('ekyc_submit_license_btn'));
        await tester.scrollUntilVisible(
          submitLicense,
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(submitLicense);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('ekyc_buffer_wipe_badge')), findsOneWidget);
        await tester.tap(submitLicense);
        await tester.pumpAndSettle();
        expect(find.textContaining('Đã xóa'), findsOneWidget);

        // Quản lý người lái phụ 0/2 -> 1/2 -> 2/2
        final addDriverBtn = find.byKey(
          const Key('ekyc_add_secondary_driver_btn'),
        );
        await tester.scrollUntilVisible(
          addDriverBtn,
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(addDriverBtn);
        await tester.pumpAndSettle();
        expect(find.text('0/2'), findsOneWidget);
        await tester.tap(addDriverBtn);
        await tester.pumpAndSettle();
        expect(find.text('1/2'), findsOneWidget);
        await tester.ensureVisible(addDriverBtn);
        await tester.pumpAndSettle();
        await tester.tap(addDriverBtn);
        await tester.pumpAndSettle();
        expect(find.text('2/2'), findsOneWidget);
        _expectNoBannedTerms(tester);

        // Rời màn hình -> tắt FLAG_SECURE & gỡ watermark
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        await tester.pumpAndSettle();
        expect(fakeSecure.enabledCalls.last, isFalse);
        expect(fakeSecure.watermarkCodes.last, isNull);
      },
    );

    testWidgets(
      'PassportKycScreen preserves FLAG_SECURE + watermark, renders DrivoNfcScanGuideArtwork, ICAO/IDP banner & untouched PassportKycCard',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeSecure = _RecordingSecureScreen();
        await tester.pumpWidget(
          _wrapScreen(
            PassportKycScreen(secureScreen: fakeSecure),
            locale: DrivoLocales.en,
          ),
        );
        await tester.pumpAndSettle();

        expect(fakeSecure.enabledCalls, contains(true));
        expect(fakeSecure.watermarkCodes, contains('EKYC_PASSPORT_ICAO9303'));
        expect(find.byType(DrivoSecureScreenBadge), findsOneWidget);
        expect(find.byType(DrivoNfcScanGuideArtwork), findsOneWidget);
        expect(
          find.byKey(const Key('passport_compliance_banner')),
          findsOneWidget,
        );
        _expectNoBannedTerms(tester);

        // Quét chip NFC hộ chiếu ICAO 9303
        await _scrollAndTap(
          tester,
          find.byKey(const Key('passport_start_nfc_btn')),
        );

        // Chọn IDP Geneva 1949 -> khóa tự lái & mở nút Book Chauffeur Service trong PassportKycCard
        await _scrollAndTap(
          tester,
          find.byKey(const Key('passport_license_GENEVA_1949_IDP')),
        );
        await _scrollAndTap(
          tester,
          find.byKey(const Key('passport_check_license_btn')),
        );

        final cardFinder = find.byType(PassportKycCard);
        await tester.scrollUntilVisible(
          cardFinder,
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(cardFinder);
        await tester.pumpAndSettle();
        expect(cardFinder, findsOneWidget);
        expect(
          find.byKey(const Key('passport_kyc_card_frame')),
          findsOneWidget,
        );
        expect(find.text('Book Chauffeur Service'), findsOneWidget);
        _expectNoBannedTerms(tester);

        // Rời màn hình -> tắt FLAG_SECURE & gỡ watermark
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        await tester.pumpAndSettle();
        expect(fakeSecure.enabledCalls.last, isFalse);
        expect(fakeSecure.watermarkCodes.last, isNull);
      },
    );

    testWidgets(
      'BecomeOwnerScreen & OwnerPendingScreen (pending + suspended): branded hero, Law 122/2025 & Decree 117/2025, ZERO "Ví", status medallion & support sheet',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final router = GoRouter(
          initialLocation: '/role/become-owner',
          routes: <RouteBase>[
            GoRoute(
              path: '/role/become-owner',
              builder: (_, _) => const BecomeOwnerScreen(),
            ),
            GoRoute(
              path: '/o/onboarding',
              builder: (_, _) => const Scaffold(
                body: Center(child: Text('OWNER_VNEID_ONBOARDING_OK')),
              ),
            ),
            GoRoute(
              path: '/role/owner-pending',
              builder: (_, _) => const OwnerPendingScreen(),
            ),
            GoRoute(
              path: '/r/explore',
              builder: (_, _) => const Scaffold(
                body: Center(child: Text('BACK_TO_RENTER_EXPLORE_OK')),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        final container = ProviderContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: DrivoTheme.forRole(DrivoUiRole.renter),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('become_owner_hero_card')), findsOneWidget);
        expect(find.byKey(const Key('become_owner_logo_mark')), findsOneWidget);
        expect(
          find.byKey(const Key('become_owner_vneid_checklist_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('become_owner_payout_card')),
          findsOneWidget,
        );
        expect(find.textContaining('Thu nhập chờ thanh toán'), findsWidgets);
        expect(find.textContaining('Số dư đối soát'), findsWidgets);
        _expectNoBannedTerms(tester, forbidBareWallet: true);

        final vneidBtn = find.byKey(const Key('become_owner_start_vneid_btn'));
        await _scrollAndTap(tester, vneidBtn);
        expect(find.text('OWNER_VNEID_ONBOARDING_OK'), findsOneWidget);

        // Chuyển sang OwnerPendingScreen (trạng thái pendingReview)
        container
            .read(sessionProvider.notifier)
            .updateOwnerStatus(OwnerStatus.pendingReview);
        router.go('/role/owner-pending');
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('owner_pending_medallion')),
          findsOneWidget,
        );
        expect(find.text('Hồ sơ Chủ xe đang chờ kiểm duyệt'), findsOneWidget);
        expect(
          find.byKey(const Key('owner_pending_steps_card')),
          findsOneWidget,
        );
        _expectNoBannedTerms(tester, forbidBareWallet: true);

        // Mở bảng hỗ trợ CSKH 24/7
        await tester.tap(find.byKey(const Key('owner_pending_support_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('owner_pending_support_sheet_title')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('owner_pending_support_sheet_close_btn')),
        );
        await tester.pumpAndSettle();

        // Chuyển sang trạng thái suspended
        container
            .read(sessionProvider.notifier)
            .updateOwnerStatus(OwnerStatus.suspended);
        await tester.pumpAndSettle();
        expect(find.text('Tài khoản Chủ xe đang tạm khóa'), findsOneWidget);
        expect(
          find.byKey(const Key('owner_suspended_guidance_banner')),
          findsOneWidget,
        );
        _expectNoBannedTerms(tester, forbidBareWallet: true);

        // Quay về chế độ Khách thuê
        await tester.tap(
          find.byKey(const Key('owner_pending_back_renter_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('BACK_TO_RENTER_EXPLORE_OK'), findsOneWidget);
      },
    );

    for (final viewport in const <Size>[Size(360, 800), Size(412, 915)]) {
      testWidgets(
        'ZERO RenderFlex overflow across all 6 Cluster 3 onboarding & KYC screens at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          final capturedErrors = <FlutterErrorDetails>[];
          final FlutterExceptionHandler? originalOnError = FlutterError.onError;
          FlutterError.onError = capturedErrors.add;

          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            FlutterError.onError = originalOnError;
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          try {
            // 1. SplashScreen
            await tester.pumpWidget(_wrapScreen(const SplashScreen()));
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester);

            // 2. ConsentPrivacyScreen (kèm thông báo lỗi thiếu mục bắt buộc)
            final consentContainer = ProviderContainer(
              overrides: [
                drivoApiClientProvider.overrideWithValue(
                  _createOfflineApiClient(),
                ),
              ],
            );
            addTearDown(consentContainer.dispose);
            consentContainer.read(sessionProvider.notifier).signOut();
            await tester.pumpWidget(
              _wrapScreen(
                const ConsentPrivacyScreen(),
                container: consentContainer,
              ),
            );
            await tester.pumpAndSettle();
            final consentSubmit = find.byKey(const Key('consent_submit_btn'));
            await _scrollAndTap(tester, consentSubmit);
            _expectNoBannedTerms(tester);

            // 3. EkycScreen (kèm dự phòng không NFC, kết quả xác minh, biên nhận GPLX & người lái phụ)
            await tester.pumpWidget(
              _wrapScreen(EkycScreen(secureScreen: _RecordingSecureScreen())),
            );
            await tester.pumpAndSettle();
            await _scrollAndTap(
              tester,
              find.byKey(const Key('ekyc_has_nfc_switch')),
            );
            await _scrollAndTap(
              tester,
              find.byKey(const Key('ekyc_start_btn')),
            );
            await _scrollAndTap(
              tester,
              find.byKey(const Key('ekyc_submit_license_btn')),
            );
            await _scrollAndTap(
              tester,
              find.byKey(const Key('ekyc_add_secondary_driver_btn')),
            );
            _expectNoBannedTerms(tester);

            // 4. PassportKycScreen (VI & EN kèm thẻ PassportKycCard)
            for (final locale in const <Locale>[
              DrivoLocales.vi,
              DrivoLocales.en,
            ]) {
              await tester.pumpWidget(
                _wrapScreen(
                  PassportKycScreen(secureScreen: _RecordingSecureScreen()),
                  locale: locale,
                ),
              );
              await tester.pumpAndSettle();
              await _scrollAndTap(
                tester,
                find.byKey(const Key('passport_start_nfc_btn')),
              );
              await _scrollAndTap(
                tester,
                find.byKey(const Key('passport_check_license_btn')),
              );
              await tester.drag(find.byType(ListView), const Offset(0, -400));
              await tester.pumpAndSettle();
              _expectNoBannedTerms(tester);
            }

            // 5. BecomeOwnerScreen
            await tester.pumpWidget(_wrapScreen(const BecomeOwnerScreen()));
            await tester.pumpAndSettle();
            await tester.drag(find.byType(ListView), const Offset(0, -450));
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester, forbidBareWallet: true);

            // 6. OwnerPendingScreen (pendingReview & suspended)
            final ownerContainer = ProviderContainer();
            addTearDown(ownerContainer.dispose);
            ownerContainer
                .read(sessionProvider.notifier)
                .updateOwnerStatus(OwnerStatus.pendingReview);
            await tester.pumpWidget(
              _wrapScreen(
                const OwnerPendingScreen(),
                container: ownerContainer,
              ),
            );
            await tester.pumpAndSettle();
            await tester.drag(find.byType(ListView), const Offset(0, -300));
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester, forbidBareWallet: true);

            ownerContainer
                .read(sessionProvider.notifier)
                .updateOwnerStatus(OwnerStatus.suspended);
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester, forbidBareWallet: true);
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
  });
}
