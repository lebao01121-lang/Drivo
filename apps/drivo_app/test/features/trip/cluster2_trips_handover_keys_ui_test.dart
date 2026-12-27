import 'package:drivo_app/app/app.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/app/router/app_router.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/security/security_guard.dart';
import 'package:drivo_app/core/storage/drivo_local_database.dart';
import 'package:drivo_app/core/storage/handover_store_provider.dart';
import 'package:drivo_app/features/handover/application/handover_controller.dart';
import 'package:drivo_app/features/handover/domain/entities/handover_entities.dart';
import 'package:drivo_app/features/handover/presentation/handover_check_in_screen.dart';
import 'package:drivo_app/features/handover/presentation/handover_check_out_screen.dart';
import 'package:drivo_app/features/handover/presentation/handover_report_card.dart';
import 'package:drivo_app/features/key_access/data/key_access_repository_impl.dart';
import 'package:drivo_app/features/key_access/presentation/digital_key_tier2_card.dart';
import 'package:drivo_app/features/key_access/presentation/digital_key_tier2_screen.dart';
import 'package:drivo_app/features/key_access/presentation/tier1_keybox_screen.dart';
import 'package:drivo_app/features/renter/trips/presentation/renter_trips_screen.dart';
import 'package:drivo_app/features/renter/trips/presentation/trip_detail_screen.dart';
import 'package:drivo_app/features/trip_support/presentation/early_return_screen.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_key_access/drivo_key_access.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

const AppEnv _cluster2DevEnv = AppEnv(
  environment: AppEnvironment.dev,
  appName: 'Drivo DEV',
  apiBaseUrl: 'https://api-dev.drivo.vn/v1',
  wsUrl: 'wss://ws-dev.drivo.vn/v1',
  mapStyleUrl: 'https://maps-dev.drivo.vn/style.json',
  supportHotline: '1900-636-899',
  enableDebugBanner: false,
);

const List<String> _bannedUiTerms = <String>[
  'Ví Chủ xe',
  'Ví khách',
  'Nạp ví',
  'Ví Drivo',
  'giá cuối',
  '100%',
  'tuyệt đối',
  'triệt để',
  '0 rủi ro',
  'ZOTO',
  'Sạc miễn phí V-Green',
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
}

final class _FakeCluster2KeyAccess extends DrivoKeyAccess {
  @override
  Future<KeyboxPinSessionResult> prepareKeyboxPinSession(
    KeyboxPinSessionRequest request,
  ) async {
    return KeyboxPinSessionResult(
      active: true,
      bookingId: request.bookingId,
      keyboxSerial: request.keyboxSerial,
      maskedPinPreview: '•••824',
      remainingSeconds: 900,
      inMemoryOnly: true,
      requiresFlagSecure: true,
    );
  }

  @override
  Future<void> clearKeyboxSession() async {}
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

void _mockTier2NativeChannels() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const secureStorageChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  final memoryKv = <String, String>{};
  messenger.setMockMethodCallHandler(secureStorageChannel, (call) async {
    final args = call.arguments as Map<Object?, Object?>?;
    final key = args?['key'] as String?;
    switch (call.method) {
      case 'write':
        if (key != null) {
          memoryKv[key] = (args?['value'] as String?) ?? '';
        }
        return null;
      case 'read':
        return key == null ? null : memoryKv[key];
      case 'delete':
        if (key != null) {
          memoryKv.remove(key);
        }
        return null;
      default:
        return null;
    }
  });

  const codec = KeyAccessHostApi.pigeonChannelCodec;
  const exportChannel = BasicMessageChannel<Object?>(
    'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.exportDevicePublicKey',
    codec,
  );
  const bleChannel = BasicMessageChannel<Object?>(
    'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.executeTier2BleCommand',
    codec,
  );
  const signChannel = BasicMessageChannel<Object?>(
    'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.signOfflineHandoverPayload',
    codec,
  );

  messenger.setMockDecodedMessageHandler<Object?>(exportChannel, (msg) async {
    final alias = (msg! as List<Object?>)[0]! as String;
    return <Object?>[
      DevicePublicKeyResult(
        success: true,
        keyAlias: alias,
        algorithm: 'ECDSA_P256',
        publicKeySpkiBase64: 'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEC2Test==',
        publicKeyFingerprintSha256: 'c' * 64,
        backedByStrongBoxOrSecureEnclave: true,
        storageBackend: 'AndroidKeyStore (StrongBox ECDSA P-256)',
      ),
    ];
  });
  messenger.setMockDecodedMessageHandler<Object?>(bleChannel, (msg) async {
    final req = (msg! as List<Object?>)[0]! as Tier2BleCommandRequest;
    return <Object?>[
      Tier2BleCommandResult(
        success: true,
        doorLocked: req.command == Tier2BleCommand.lock,
        batteryVolts: 12.7,
        boxAckSignatureBase64: 'MEUCIQDBoxAckC2Test==',
        latencyMs: 84,
        usedFallbackMock: true,
        monotonicTimestampMs: DateTime.now().toUtc().millisecondsSinceEpoch,
        adapterName: 'MockBleVehicleBox',
      ),
    ];
  });
  messenger.setMockDecodedMessageHandler<Object?>(signChannel, (msg) async {
    final req = (msg! as List<Object?>)[0]! as OfflineHandoverSignRequest;
    return <Object?>[
      OfflineHandoverSignResult(
        success: true,
        bookingId: req.bookingId,
        keyAlias: req.keyAlias,
        algorithm: 'SHA256withECDSA',
        signatureBase64: 'MEUCIQDOfflineHandoverSigC2==',
        publicKeySpkiBase64: 'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEC2Test==',
        publicKeyFingerprintSha256: 'c' * 64,
        signedPayloadHashSha256: req.payloadSha256,
        monotonicTimestampMs: req.monotonicTimestampMs,
        backedByStrongBoxOrSecureEnclave: true,
      ),
    ];
  });

  addTearDown(() {
    messenger.setMockMethodCallHandler(secureStorageChannel, null);
    messenger.setMockDecodedMessageHandler<Object?>(exportChannel, null);
    messenger.setMockDecodedMessageHandler<Object?>(bleChannel, null);
    messenger.setMockDecodedMessageHandler<Object?>(signChannel, null);
  });
}

Widget _wrapScopedScreen(
  Widget home, {
  InMemoryHandoverLocalStore? store,
  BiometricReauthService? biometricService,
}) {
  final memoryStore = store ?? InMemoryHandoverLocalStore();
  final offlineApi = createOfflineTestApiClient();
  final bio = biometricService ?? createTestBiometricReauthService();

  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      appEnvProvider.overrideWithValue(_cluster2DevEnv),
      drivoApiClientProvider.overrideWithValue(offlineApi),
      handoverLocalStoreProvider.overrideWithValue(memoryStore),
      offlineBasementReturnStoreProvider.overrideWithValue(memoryStore),
      biometricReauthServiceProvider.overrideWithValue(bio),
      keyAccessRepositoryProvider.overrideWithValue(
        KeyAccessRepositoryImpl(
          apiClient: offlineApi,
          biometricService: bio,
          keyAccessPlugin: _FakeCluster2KeyAccess(),
        ),
      ),
    ],
    child: MaterialApp(
      theme: DrivoTheme.forRole(DrivoUiRole.renter),
      locale: DrivoLocales.vi,
      supportedLocales: DrivoLocales.supported,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        DrivoL10n.delegate,
        DrivoAppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: home,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Cluster 2 UI Redesign — Trips, 12-State Detail, Handover & Keys', () {
    testWidgets(
      'RenterTripsScreen: branded header, filter chips, artwork, all E2E keys & navigation to TripDetailScreen (/trips/:bookingId)',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final testRouter = GoRouter(
          initialLocation: '/r/trips',
          routes: <RouteBase>[
            GoRoute(
              path: '/r/trips',
              builder: (context, state) =>
                  const Scaffold(body: RenterTripsScreen()),
            ),
            GoRoute(
              path: '/trips/:bookingId',
              builder: (context, state) => TripDetailScreen(
                bookingId: state.pathParameters['bookingId']!,
              ),
            ),
          ],
        );
        addTearDown(testRouter.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appEnvProvider.overrideWithValue(_cluster2DevEnv),
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
            ],
            child: MaterialApp.router(
              theme: DrivoTheme.forRole(DrivoUiRole.renter),
              routerConfig: testRouter,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Chuyến đi của tôi'), findsOneWidget);
        expect(
          find.byKey(const Key('renter_trips_count_pill')),
          findsOneWidget,
        );
        expect(find.byType(DrivoVehicleGalleryArtwork), findsWidgets);
        expect(find.byType(DrivoTripStatusPill), findsWidgets);
        expect(
          find.byKey(const Key('renter_trip_card_bk_mvp_demo_001')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('trip_btn_payment_bk_mvp_demo_001')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('trip_btn_checkin_bk_mvp_demo_001')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('trip_btn_detail_bk_mvp_demo_001')),
          findsOneWidget,
        );
        _expectNoBannedTerms(tester);

        // Bộ lọc Hoàn tất -> chỉ hiện đơn COMPLETED
        await tester.tap(find.byKey(const Key('trips_filter_completed')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('renter_trip_card_bk_mvp_done_003')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('renter_trip_card_bk_mvp_demo_001')),
          findsNothing,
        );

        // Bộ lọc Đang hoạt động -> hiện đơn READY_FOR_HANDOVER & IN_PROGRESS
        await tester.tap(find.byKey(const Key('trips_filter_active')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('renter_trip_card_bk_mvp_demo_001')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('renter_trip_card_bk_mvp_done_003')),
          findsNothing,
        );

        // Chạm "Chi tiết 12 bước" -> mở TripDetailScreen (/trips/bk_mvp_demo_001)
        await tester.tap(
          find.byKey(const Key('trip_btn_detail_bk_mvp_demo_001')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(TripDetailScreen), findsOneWidget);
        expect(find.byType(DrivoLifecycleTimeline12), findsOneWidget);
        expect(find.text('Chi tiết chuyến đi'), findsOneWidget);
        expect(find.text('#bk_mvp_demo_001'), findsOneWidget);
        _expectNoBannedTerms(tester);
      },
    );

    testWidgets(
      'TripDetailScreen registered in appRouterProvider (/trips/:bookingId) with 12-state timeline & Early Return route',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final memoryStore = InMemoryHandoverLocalStore();
        final container = ProviderContainer(
          overrides: [
            appEnvProvider.overrideWithValue(_cluster2DevEnv),
            drivoApiClientProvider.overrideWithValue(
              createOfflineTestApiClient(),
            ),
            handoverLocalStoreProvider.overrideWithValue(memoryStore),
            calendarLocalStoreProvider.overrideWithValue(memoryStore),
            chatOutboxStoreProvider.overrideWithValue(memoryStore),
            offlineBasementReturnStoreProvider.overrideWithValue(memoryStore),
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
        router.go('/trips/bk_mvp_ev_002');
        await tester.pumpAndSettle();

        expect(find.byType(TripDetailScreen), findsOneWidget);
        expect(find.byType(DrivoLifecycleTimeline12), findsOneWidget);
        expect(find.byKey(const Key('trip_detail_hero_card')), findsOneWidget);
        expect(
          find.byKey(const Key('trip_detail_timeline_card')),
          findsOneWidget,
        );
        _expectNoBannedTerms(tester);

        // Cuộn tới nút Trả xe sớm (/trips/:bookingId/early-return) & mở màn hình
        final scroll = find.byType(Scrollable).first;
        final earlyReturnBtn = find.byKey(
          const Key('trip_detail_action_early_return'),
        );
        await tester.scrollUntilVisible(
          earlyReturnBtn,
          300,
          scrollable: scroll,
        );
        await tester.ensureVisible(earlyReturnBtn);
        await tester.pumpAndSettle();
        await tester.tap(earlyReturnBtn);
        await tester.pumpAndSettle();

        expect(find.byType(EarlyReturnScreen), findsOneWidget);
        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          '/trips/bk_mvp_ev_002/early-return',
        );
      },
    );

    testWidgets(
      'HandoverCheckInScreen & HandoverCheckOutScreen: checklist progress, interactive damage map, WORM banner & untouched HandoverReportCard',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final memoryStore = InMemoryHandoverLocalStore();
        final ciContainer = ProviderContainer(
          overrides: [
            appEnvProvider.overrideWithValue(_cluster2DevEnv),
            drivoApiClientProvider.overrideWithValue(
              createOfflineTestApiClient(),
            ),
            handoverLocalStoreProvider.overrideWithValue(memoryStore),
          ],
        );
        addTearDown(ciContainer.dispose);

        // 1. Check-in screen
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: ciContainer,
            child: MaterialApp(
              theme: DrivoTheme.forRole(DrivoUiRole.renter),
              locale: DrivoLocales.vi,
              supportedLocales: DrivoLocales.supported,
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                DrivoL10n.delegate,
                DrivoAppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: const HandoverCheckInScreen(
                bookingId: 'bk_c2_ci',
                isElectricVehicle: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DrivoHandoverChecklistProgress), findsOneWidget);
        expect(find.byType(DrivoVehicleDamageMapArtwork), findsOneWidget);
        expect(find.byType(HandoverReportCard), findsOneWidget);
        expect(
          find.byKey(const Key('handover_camera_only_notice')),
          findsOneWidget,
        );
        expect(find.text('0 / 16 điểm'), findsOneWidget);
        _expectNoBannedTerms(tester);

        // Chạm chọn vùng Đầu xe trên sơ đồ kiểm tra
        await tester.tap(find.byKey(const Key('handover_zone_chip_front')));
        await tester.pumpAndSettle();

        // Chụp 1 điểm -> thanh tiến độ cập nhật 1 / 16 điểm (chờ Isolate hoàn tất)
        const checkInKey = (
          bookingId: 'bk_c2_ci',
          handoverType: HandoverType.checkIn,
          activeRole: UserRole.renter,
        );
        await tester.runAsync(() async {
          await ciContainer
              .read(handoverControllerProvider(checkInKey).notifier)
              .capturePoint(
                checkpointCode: 'FRONT_LEFT_CORNER',
                isElectricVehicle: true,
              );
        });
        await tester.pumpAndSettle();
        expect(find.text('1 / 16 điểm'), findsOneWidget);

        // 2. Check-out screen + bảng kê quyết toán
        await tester.pumpWidget(
          _wrapScopedScreen(
            const HandoverCheckOutScreen(
              bookingId: 'bk_c2_co',
              isElectricVehicle: true,
            ),
            store: memoryStore,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DrivoHandoverChecklistProgress), findsOneWidget);
        expect(find.byType(DrivoVehicleDamageMapArtwork), findsOneWidget);
        expect(find.byType(HandoverReportCard), findsOneWidget);
        _expectNoBannedTerms(tester);

        final scrollCo = find.byType(Scrollable).first;
        final previewBtn = find.byKey(
          const Key('checkout_preview_settlement_button'),
        );
        await tester.scrollUntilVisible(previewBtn, 350, scrollable: scrollCo);
        await tester.ensureVisible(previewBtn);
        await tester.pumpAndSettle();
        await tester.tap(previewBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('checkout_settlement_card')),
          findsOneWidget,
        );
        _expectNoBannedTerms(tester);
      },
    );

    testWidgets(
      'DigitalKeyTier2Screen & Tier1KeyboxScreen: FLAG_SECURE lifecycle, DrivoDigitalKeyRingArtwork, PIN boxes & untouched DigitalKeyTier2Card',
      (tester) async {
        _mockTier2NativeChannels();
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // 1. DigitalKeyTier2Screen
        final digitalKeySecure = _RecordingSecureScreen();
        await tester.pumpWidget(
          _wrapScopedScreen(
            DigitalKeyTier2Screen(
              bookingId: 'bk_c2_dk',
              secureScreen: digitalKeySecure,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(digitalKeySecure.enabledCalls, contains(true));
        expect(digitalKeySecure.watermarkCodes, contains('DIGITAL_KEY_BLE'));
        expect(find.byType(DrivoSecureScreenBadge), findsOneWidget);
        expect(
          find.byKey(const Key('digital_key_flag_secure_badge')),
          findsOneWidget,
        );
        expect(find.byType(DrivoDigitalKeyRingArtwork), findsOneWidget);
        expect(find.byType(DigitalKeyTier2Card), findsOneWidget);
        expect(
          find.byKey(const Key('digital_key_hero_unlock_btn')),
          findsOneWidget,
        );
        _expectNoBannedTerms(tester);

        await tester.tap(find.byKey(const Key('digital_key_hero_unlock_btn')));
        await tester.pumpAndSettle();
        final statusMsgFinder = find.byKey(
          const Key('digital_key_status_message'),
        );
        await tester.scrollUntilVisible(
          statusMsgFinder,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(statusMsgFinder, findsOneWidget);

        // Rời màn hình DigitalKey -> tắt FLAG_SECURE
        final keyboxSecure = _RecordingSecureScreen();
        await tester.pumpWidget(
          _wrapScopedScreen(
            Tier1KeyboxScreen(
              bookingId: 'bk_c2_kb',
              secureScreen: keyboxSecure,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(digitalKeySecure.enabledCalls.last, isFalse);
        expect(keyboxSecure.enabledCalls, contains(true));
        expect(keyboxSecure.watermarkCodes, contains('TIER1_KEYBOX_PIN'));
        expect(find.byType(DrivoSecureScreenBadge), findsOneWidget);
        expect(
          find.byKey(const Key('keybox_flag_secure_badge')),
          findsOneWidget,
        );
        expect(find.byType(DrivoDigitalKeyRingArtwork), findsOneWidget);
        expect(
          find.byKey(const Key('keybox_physical_guide_card')),
          findsOneWidget,
        );
        _expectNoBannedTerms(tester);

        // Xác thực sinh trắc học & hiển thị các ô PIN monospace + TTL countdown
        await tester.ensureVisible(
          find.byKey(const Key('keybox_request_pin_btn')),
        );
        await tester.tap(find.byKey(const Key('keybox_request_pin_btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('keybox_pin_display_card')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('keybox_pin_digit_boxes')), findsOneWidget);
        expect(find.byKey(const Key('keybox_pin_value_text')), findsOneWidget);
        expect(
          find.byKey(const Key('keybox_ttl_countdown_pill')),
          findsOneWidget,
        );
        expect(find.textContaining('inMemoryOnly: true'), findsOneWidget);
        _expectNoBannedTerms(tester);

        // Xóa PIN khỏi RAM & rời màn hình -> tắt FLAG_SECURE
        await tester.ensureVisible(
          find.byKey(const Key('keybox_clear_ram_btn')),
        );
        await tester.tap(find.byKey(const Key('keybox_clear_ram_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('keybox_pin_display_card')), findsNothing);

        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        await tester.pumpAndSettle();
        expect(keyboxSecure.enabledCalls.last, isFalse);
      },
    );

    for (final viewport in const <Size>[Size(360, 800), Size(412, 915)]) {
      testWidgets(
        'ZERO RenderFlex overflow across all 6 Cluster 2 screens at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          _mockTier2NativeChannels();
          final List<FlutterErrorDetails> capturedErrors =
              <FlutterErrorDetails>[];
          final FlutterExceptionHandler? originalOnError = FlutterError.onError;
          FlutterError.onError = (FlutterErrorDetails details) {
            capturedErrors.add(details);
          };

          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            FlutterError.onError = originalOnError;
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          try {
            final store = InMemoryHandoverLocalStore();

            // 1. RenterTripsScreen
            await tester.pumpWidget(
              _wrapScopedScreen(
                const Scaffold(body: RenterTripsScreen()),
                store: store,
              ),
            );
            await tester.pumpAndSettle();
            await tester.drag(find.byType(ListView), const Offset(0, -400));
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester);

            // 2. TripDetailScreen (bao gồm trạng thái ngoại lệ DISPUTED)
            await tester.pumpWidget(
              _wrapScopedScreen(
                const TripDetailScreen(
                  bookingId: 'bk_c2_ovf_long_2026',
                  initialStatusApi: 'DISPUTED',
                ),
                store: store,
              ),
            );
            await tester.pumpAndSettle();
            await tester.drag(find.byType(ListView), const Offset(0, -500));
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester);

            // 3. HandoverCheckInScreen (EV mode với trường Range)
            await tester.pumpWidget(
              _wrapScopedScreen(
                const HandoverCheckInScreen(
                  bookingId: 'bk_c2_ovf_long_2026',
                  isElectricVehicle: true,
                ),
                store: store,
              ),
            );
            await tester.pumpAndSettle();
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -500),
            );
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester);

            // 4. HandoverCheckOutScreen (EV mode + quyết toán)
            await tester.pumpWidget(
              _wrapScopedScreen(
                const HandoverCheckOutScreen(
                  bookingId: 'bk_c2_ovf_long_2026',
                  isElectricVehicle: true,
                ),
                store: store,
              ),
            );
            await tester.pumpAndSettle();
            final coScroll = find.byType(Scrollable).first;
            final previewBtn = find.byKey(
              const Key('checkout_preview_settlement_button'),
            );
            await tester.scrollUntilVisible(
              previewBtn,
              350,
              scrollable: coScroll,
            );
            await tester.ensureVisible(previewBtn);
            await tester.pumpAndSettle();
            await tester.tap(previewBtn);
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester);

            // 5. DigitalKeyTier2Screen
            await tester.pumpWidget(
              _wrapScopedScreen(
                DigitalKeyTier2Screen(
                  bookingId: 'bk_c2_ovf_long_2026',
                  secureScreen: _RecordingSecureScreen(),
                ),
                store: store,
              ),
            );
            await tester.pumpAndSettle();
            await tester.drag(find.byType(ListView), const Offset(0, -500));
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester);

            // 6. Tier1KeyboxScreen (kèm PIN 6 chữ số đã cấp)
            await tester.pumpWidget(
              _wrapScopedScreen(
                Tier1KeyboxScreen(
                  bookingId: 'bk_c2_ovf_long_2026',
                  secureScreen: _RecordingSecureScreen(),
                ),
                store: store,
              ),
            );
            await tester.pumpAndSettle();
            await tester.ensureVisible(
              find.byKey(const Key('keybox_request_pin_btn')),
            );
            await tester.tap(find.byKey(const Key('keybox_request_pin_btn')));
            await tester.pumpAndSettle();
            await tester.drag(find.byType(ListView), const Offset(0, -400));
            await tester.pumpAndSettle();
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
  });
}
