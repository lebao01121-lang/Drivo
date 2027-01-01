import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drivo_analytics/drivo_analytics.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/core/config/feature_flags_provider.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/realtime/spki_pinned_websocket_connector.dart';
import 'package:drivo_app/core/security/security_guard.dart';
import 'package:drivo_app/core/startup/startup_optimizer.dart';
import 'package:drivo_app/core/storage/temp_evidence_cache_cleaner.dart';
import 'package:drivo_app/features/dev_poc_lab/poc2_map/price_pin_bitmap_cache.dart';
import 'package:drivo_app/features/ekyc/application/ekyc_notifier.dart';
import 'package:drivo_app/features/ekyc/domain/ekyc_entities.dart';
import 'package:drivo_app/features/ekyc/presentation/ekyc_screen.dart';
import 'package:drivo_app/features/key_access/application/tier2_digital_key_notifier.dart';
import 'package:drivo_app/features/key_access/presentation/digital_key_tier2_screen.dart';
import 'package:drivo_app/features/key_access/presentation/tier1_keybox_screen.dart';
import 'package:drivo_app/features/owner/calendar/data/owner_calendar_drift_store.dart';
import 'package:drivo_app/features/owner/calendar/presentation/owner_calendar_screen.dart';
import 'package:drivo_app/features/owner/earnings_tax/presentation/owner_earnings_tax_screen.dart';
import 'package:drivo_app/features/passport_kyc/application/passport_kyc_notifier.dart';
import 'package:drivo_app/features/passport_kyc/domain/passport_kyc_entities.dart';
import 'package:drivo_app/features/passport_kyc/presentation/passport_kyc_screen.dart';
import 'package:drivo_app/features/payment/application/payment_controller.dart';
import 'package:drivo_app/features/payment/domain/entities/payment_entities.dart';
import 'package:drivo_app/features/payment/presentation/electronic_contract_screen.dart';
import 'package:drivo_app/features/payment/presentation/payment_checkout_screen.dart';
import 'package:drivo_app/features/renter/discovery/presentation/renter_home_screen.dart';
import 'package:drivo_app/features/renter/discovery/presentation/vehicle_search_list_screen.dart';
import 'package:drivo_app/features/renter/discovery/presentation/widgets/nearby_vehicle_card.dart';
import 'package:drivo_app/features/renter/discovery/presentation/widgets/vehicle_full_width_card.dart';
import 'package:drivo_app/features/renter/guarantee/application/guarantee_notifier.dart';
import 'package:drivo_app/features/renter/guarantee/presentation/guarantee_checkout_screen.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const AppEnv _prodEnv = AppEnv(
  environment: AppEnvironment.prod,
  appName: 'Drivo',
  apiBaseUrl: 'https://api.drivo.vn/v1',
  wsUrl: 'wss://ws.drivo.vn/v1',
  mapStyleUrl: 'https://maps.drivo.vn/style.json',
  supportHotline: '1900-0000-00',
  enableDebugBanner: false,
);

const AppEnv _stagingEnv = AppEnv(
  environment: AppEnvironment.staging,
  appName: 'Drivo STG',
  apiBaseUrl: 'https://api-stg.drivo.vn/v1',
  wsUrl: 'wss://ws-stg.drivo.vn/v1',
  mapStyleUrl: 'https://maps-stg.drivo.vn/style.json',
  supportHotline: '1900-0000-00',
  enableDebugBanner: false,
);

final class _InstantOfflineHttpAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Offline widget test',
    );
  }

  @override
  void close({bool force = false}) {}
}

DrivoApiClient _offlineApiClient() {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3001/v1'))
    ..httpClientAdapter = _InstantOfflineHttpAdapter();
  return DrivoApiClient(
    config: const DrivoApiConfig(baseUrl: 'http://localhost:3001/v1'),
    dio: dio,
    enableLogging: false,
  );
}

Widget _wrapForTest(
  Widget child, {
  Key? scopeKey,
  List<dynamic> overrides = const <dynamic>[],
}) {
  return ProviderScope(
    key: scopeKey,
    overrides: [
      drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
      ownerCalendarLocalStoreProvider.overrideWithValue(
        InMemoryOwnerCalendarStore(),
      ),
      ...overrides.cast(),
    ],
    child: MaterialApp(
      locale: DrivoLocales.vi,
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group(
    'Phase 4 — 1. SPKI Pinning (REST & WebSocket) + Remote Config Rotation',
    () {
      test('chặn ws:// không mã hóa trên prod/staging, xác thực SPKI cho cả Dio REST & WebSocket và xoay vòng khẩn cấp qua FeatureFlagsController', () {
        final container = ProviderContainer(
          overrides: [appEnvProvider.overrideWithValue(_prodEnv)],
        );
        addTearDown(container.dispose);

        final restPinning = container.read(spkiPinningConfiguratorProvider);
        final wsConnector = container.read(
          spkiPinnedWebSocketConnectorProvider,
        );
        final flagsNotifier = container.read(featureFlagsProvider.notifier);

        // Chặn tuyệt đối plaintext ws:// trên môi trường prod.
        expect(
          () => wsConnector.validateEndpointPolicy(
            Uri.parse('ws://ws.drivo.vn/v1?bookingId=bk_1'),
          ),
          throwsA(
            isA<SpkiPinnedWebSocketException>().having(
              (e) => e.code,
              'code',
              'INSECURE_WS_SCHEME_BLOCKED',
            ),
          ),
        );

        // Chặn host lạ chưa cấu hình SPKI pin.
        expect(
          () => wsConnector.validateEndpointPolicy(
            Uri.parse('wss://evil-mitm.example.com/ws'),
          ),
          throwsA(
            isA<SpkiPinnedWebSocketException>().having(
              (e) => e.code,
              'code',
              'MISSING_HOST_PIN',
            ),
          ),
        );

        // Cho phép wss://ws.drivo.vn đã cấu hình SPKI pin.
        expect(
          () => wsConnector.validateEndpointPolicy(
            Uri.parse('wss://ws.drivo.vn/v1?bookingId=bk_1'),
          ),
          returnsNormally,
        );

        // Xoay vòng khẩn cấp qua Remote Config / FeatureFlagsController đồng bộ TỨC THÌ cho cả REST và WebSocket.
        flagsNotifier.applyEmergencySpkiPinRotation(
          primaryPinSha256: 'EMERGENCY_PROD_PRIMARY_2026_V2==',
          backupPinsSha256: const <String>['EMERGENCY_PROD_BACKUP_2026_V2=='],
          version: 'rc-emergency-2026-12-13',
        );

        expect(
          restPinning.verifyPin(
            'api.drivo.vn',
            'EMERGENCY_PROD_PRIMARY_2026_V2==',
          ),
          isTrue,
        );
        expect(
          wsConnector.verifyPinForHost(
            'ws.drivo.vn',
            'EMERGENCY_PROD_BACKUP_2026_V2==',
          ),
          isTrue,
        );
        expect(
          wsConnector.verifyPinForHost('ws.drivo.vn', 'ROGUE_MITM_CERT_PIN=='),
          isFalse,
        );

        // Kiểm tra Remote Config staging cũng xoay vòng đồng bộ cả api-stg.drivo.vn và ws-stg.drivo.vn.
        final stgContainer = ProviderContainer(
          overrides: [appEnvProvider.overrideWithValue(_stagingEnv)],
        );
        addTearDown(stgContainer.dispose);
        stgContainer
            .read(featureFlagsProvider.notifier)
            .applyRemoteResponse(
              FeatureFlagsResponseDto(
                version: 'rc-stg-v4',
                flags: const <String, bool>{'mvp.instant_book': true},
                spkiPinsByHost: const <String, List<String>>{
                  '*': <String>['STG_ROTATED_PIN_1==', 'STG_ROTATED_PIN_2=='],
                },
                updatedAt: DateTime.utc(2026, 12, 13, 12),
              ),
            );
        expect(
          stgContainer
              .read(spkiPinningConfiguratorProvider)
              .verifyPin('api-stg.drivo.vn', 'STG_ROTATED_PIN_1=='),
          isTrue,
        );
        expect(
          stgContainer
              .read(spkiPinnedWebSocketConnectorProvider)
              .verifyPinForHost('ws-stg.drivo.vn', 'STG_ROTATED_PIN_2=='),
          isTrue,
        );
      });
    },
  );

  group('Phase 4 — 2. freeRASP prod HARD-BLOCK Policy', () {
    test('HARD-BLOCK toàn bộ thao tác tài chính/Pre-auth, eKYC/Passport và Tier-2 BLE trên prod khi có Root/Frida/Tampering/Overlay', () async {
      final blockedEvents = <RuntimeOperationGuardDecision>[];
      final guard = RuntimeSecurityGuard(
        initialEnvironment: AppEnvironment.prod,
        onSensitiveOperationBlocked: blockedEvents.add,
      );

      // Khi thiết bị sạch -> cho phép mọi thao tác nhạy cảm.
      for (final op in SensitiveOperationCategory.values) {
        expect(guard.evaluateSensitiveOperation(op).isAllowed, isTrue);
        expect(guard.assertSensitiveOperationAllowed(op).isSuccess, isTrue);
      }

      // Mỗi mối đe dọa nghiêm trọng đều phải kích hoạt HARD-BLOCK trên prod.
      for (final threat in const <RuntimeThreatType>[
        RuntimeThreatType.privilegedAccess,
        RuntimeThreatType.fridaOrHookDetected,
        RuntimeThreatType.appTampering,
        RuntimeThreatType.overlayDetected,
      ]) {
        guard
          ..clearThreatsForTest()
          ..reportThreat(threat);
        for (final op in SensitiveOperationCategory.values) {
          final decision = guard.evaluateSensitiveOperation(op);
          expect(
            decision.isHardBlocked,
            isTrue,
            reason: 'Thiếu HARD-BLOCK trên prod cho $threat / $op',
          );
          expect(guard.assertSensitiveOperationAllowed(op).isFailure, isTrue);
        }
      }
      expect(blockedEvents.length, greaterThanOrEqualTo(12));

      // Kiểm chứng end-to-end 5 controller nhạy cảm bị chặn cứng khi chạy trên prod có Frida.
      final prodGuard = RuntimeSecurityGuard(
        initialEnvironment: AppEnvironment.prod,
      )..reportThreat(RuntimeThreatType.fridaOrHookDetected);

      final container = ProviderContainer(
        overrides: [
          appEnvProvider.overrideWithValue(_prodEnv),
          securityGuardProvider.overrideWithValue(prodGuard),
        ],
      );
      addTearDown(container.dispose);

      final payCtrl = container.read(
        paymentControllerProvider((
          bookingId: 'bk_sec_01',
          activeRole: UserRole.renter,
        )).notifier,
      );
      expect(
        await payCtrl.initiatePaymentStep(PaymentStepType.bookingDeposit30),
        isFalse,
      );
      expect(
        container
            .read(
              paymentControllerProvider((
                bookingId: 'bk_sec_01',
                activeRole: UserRole.renter,
              )),
            )
            .errorMessage,
        contains('FINANCIAL_PAYMENT_PREAUTH'),
      );

      final guaranteeCtrl = container.read(
        guaranteeNotifierProvider('bk_sec_01').notifier,
      );
      guaranteeCtrl.setAcceptedSeparateMitConsent(true);
      expect(
        await guaranteeCtrl.initiateHosted3ds2Preauth(
          launchExternalBrowser: false,
        ),
        isFalse,
      );

      final ekycCtrl = container.read(ekycNotifierProvider.notifier);
      expect(await ekycCtrl.startNfcAndLiveness(), isFalse);
      expect(
        await ekycCtrl.submitDriverLicense(
          submission: const DriverLicenseSubmission(
            licenseNumber: '790198001234',
            licenseClass: 'B',
            isAutomaticOnly: false,
            issuedAtIso: '2020-01-01',
            expiresAtIso: '2030-01-01',
            holderBirthDateIso: '1995-01-01',
          ),
        ),
        isFalse,
      );

      final passportCtrl = container.read(passportKycNotifierProvider.notifier);
      expect(
        await passportCtrl.startPassportIcaoNfcScan(
          mrzInput: const PassportMrzInput(
            mrzDocumentNumber: 'P88492014',
            dateOfBirthYymmdd: '920814',
            expiryDateYymmdd: '320814',
          ),
        ),
        isFalse,
      );

      final tier2Ctrl = container.read(
        tier2DigitalKeyNotifierProvider('bk_sec_01').notifier,
      );
      expect(await tier2Ctrl.executeBleCommand(command: 'unlock'), isFalse);
      expect(
        container
            .read(tier2DigitalKeyNotifierProvider('bk_sec_01'))
            .errorMessage,
        contains('TIER2_DIGITAL_KEY_BLE'),
      );
    });
  });

  group('Phase 4 — 3. TempEvidenceCacheCleaner & PII-Free Release Logging', () {
    test('ghi đè 0x00 và xóa sạch tệp ảnh tạm trên đĩa cùng bộ đệm RAM khi dispose', () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'drivo_p4_evidence_',
      );
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final ekycFile = File('${tempDir.path}/cccd_capture_tmp.jpg');
      final handoverFile = File('${tempDir.path}/handover_front_tmp.jpg');
      await ekycFile.writeAsBytes(Uint8List.fromList(List<int>.filled(64, 9)));
      await handoverFile.writeAsBytes(
        Uint8List.fromList(List<int>.filled(128, 7)),
      );

      final ramBuffer = Uint8List.fromList(<int>[11, 22, 33, 44, 55]);
      final cleaner = TempEvidenceCacheCleaner()
        ..registerEphemeralBuffer(ramBuffer);

      final report = await cleaner.wipeConfirmedUploadedFiles(<String>[
        ekycFile.path,
        handoverFile.path,
        'memory://drivo_handover_vault/virtual.jpg',
      ]);

      expect(report.isClean, isTrue);
      expect(report.filesWiped, 2);
      expect(report.bytesOverwritten, 192);
      expect(report.skippedVirtualPaths, 1);
      expect(ekycFile.existsSync(), isFalse);
      expect(handoverFile.existsSync(), isFalse);

      // Xác minh dispose() xóa trắng bộ đệm RAM đã đăng ký.
      cleaner.dispose();
      expect(ramBuffer.every((byte) => byte == 0), isTrue);
      expect(cleaner.trackedBufferCount, 0);
    });

    test('DrivoSafeLogger tắt hoàn toàn console output ở release mode và che PII qua PiiRedactor', () {
      final consoleLines = <String>[];
      final releaseLogger = DrivoSafeLogger(
        isReleaseMode: true,
        consoleSink: consoleLines.add,
      );
      releaseLogger.error('CCCD 079200012345 phone 0901234567 a@drivo.vn');
      expect(consoleLines, isEmpty);

      final sanitized = PiiRedactor.sanitizeText(
        'CCCD 079200012345 · 51K-882.19 · user@drivo.vn',
      );
      expect(sanitized, isNot(contains('079200012345')));
      expect(sanitized, isNot(contains('51K-882.19')));
      expect(sanitized, isNot(contains('user@drivo.vn')));
    });
  });

  group(
    'Phase 4 — 4. StartupOptimizer, BitmapCache & RepaintBoundary KPIs',
    () {
      testWidgets(
        'StartupOptimizer trì hoãn toàn bộ tác vụ nặng sang sau khung hình đầu tiên và đạt ngân sách < 2.5s',
        (tester) async {
          final optimizer = StartupOptimizer()..markBootstrapStarted();
          final executed = <String>[];
          StartupTelemetrySnapshot? capturedTelemetry;

          optimizer.scheduleNamedAfterFirstFrame(<DeferredStartupTask>[
            DeferredStartupTask(
              name: 'runtime_security_init',
              run: () async => executed.add('runtime_security_init'),
            ),
            DeferredStartupTask(
              name: 'failing_optional_task',
              run: () async => throw StateError('simulated_offline'),
            ),
            DeferredStartupTask(
              name: 'remote_config_sync',
              run: () async => executed.add('remote_config_sync'),
            ),
          ], onTelemetryReady: (snapshot) => capturedTelemetry = snapshot);

          // Trước khung hình đầu tiên, không có tác vụ nặng nào chạy đồng bộ.
          expect(executed, isEmpty);
          expect(optimizer.deferredTasksCompleted, isFalse);

          await tester.pumpWidget(const MaterialApp(home: SizedBox()));
          await tester.pumpAndSettle();

          expect(
            executed,
            orderedEquals(<String>[
              'runtime_security_init',
              'remote_config_sync',
            ]),
          );
          expect(optimizer.deferredTasksCompleted, isTrue);
          expect(optimizer.timeToFirstFrame, isNotNull);
          expect(optimizer.meetsColdStartBudget, isTrue);
          expect(optimizer.failedTaskNames, <String>['failing_optional_task']);
          expect(capturedTelemetry, isNotNull);
          expect(capturedTelemetry!.meetsColdStartBudget, isTrue);
        },
      );

      test('PricePinBitmapCache giới hạn bộ nhớ LRU và giải phóng sạch sau dispose()', () async {
        final cache = PricePinBitmapCache(maxEntries: 4);
        await cache.prewarmLabels(
          labels: const <String>['650K', '850K', '990K', '1,2Tr'],
          normalBg: Colors.white,
          normalText: Colors.black,
          normalBorder: Colors.teal,
          selectedBg: Colors.teal,
          selectedText: Colors.white,
          selectedBorder: Colors.black,
        );
        expect(cache.cachedCount, lessThanOrEqualTo(4));
        cache.dispose();
        expect(cache.isDisposed, isTrue);
        expect(cache.cachedCount, 0);
      });

      testWidgets(
        'RenterHomeScreen, VehicleSearchListScreen vehicle cards và OwnerCalendarScreen Gantt timeline được bọc RepaintBoundary',
        (tester) async {
          await tester.pumpWidget(
            _wrapForTest(
              const Scaffold(body: RenterHomeScreen()),
              scopeKey: const ValueKey('renter_home_scope'),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(RepaintBoundary), findsWidgets);
          expect(
            find.descendant(
              of: find.byType(NearbyVehicleCard),
              matching: find.byType(RepaintBoundary),
            ),
            findsWidgets,
          );

          await tester.pumpWidget(
            _wrapForTest(
              const VehicleSearchListScreen(),
              scopeKey: const ValueKey('vehicle_search_list_scope'),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(RepaintBoundary), findsWidgets);
          expect(
            find.descendant(
              of: find.byType(VehicleFullWidthCard),
              matching: find.byType(RepaintBoundary),
            ),
            findsWidgets,
          );

          await tester.pumpWidget(
            _wrapForTest(
              const Scaffold(body: OwnerCalendarScreen()),
              scopeKey: const ValueKey('owner_calendar_scope'),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(RepaintBoundary), findsWidgets);
        },
      );
    },
  );

  group('Phase 4 — 5. Sensitive Screens FLAG_SECURE + iOS Dynamic Watermark Binding', () {
    const MessageCodec<Object?> codec = SecureScreenHostApi.pigeonChannelCodec;
    final secureModeCalls = <bool>[];
    final watermarkScreenCodes = <String?>[];

    setUp(() {
      secureModeCalls.clear();
      watermarkScreenCodes.clear();

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            const BasicMessageChannel<Object?>(
              'dev.flutter.pigeon.drivo_secure_screen.SecureScreenHostApi.setSecureModeEnabled',
              codec,
            ),
            (Object? message) async {
              final args = message! as List<Object?>;
              secureModeCalls.add(args[0]! as bool);
              return <Object?>[null];
            },
          );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            const BasicMessageChannel<Object?>(
              'dev.flutter.pigeon.drivo_secure_screen.SecureScreenHostApi.setDynamicWatermark',
              codec,
            ),
            (Object? message) async {
              final args = message! as List<Object?>;
              final cfg = args[0] as SecureScreenWatermarkConfig?;
              watermarkScreenCodes.add(cfg?.screenCode);
              return <Object?>[null];
            },
          );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            const BasicMessageChannel<Object?>(
              'dev.flutter.pigeon.drivo_secure_screen.SecureScreenHostApi.setSecureModeEnabled',
              codec,
            ),
            null,
          );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            const BasicMessageChannel<Object?>(
              'dev.flutter.pigeon.drivo_secure_screen.SecureScreenHostApi.setDynamicWatermark',
              codec,
            ),
            null,
          );
    });

    Future<void> verifyScreenLifecycle(
      WidgetTester tester,
      Widget screen,
      String expectedWatermarkCode,
    ) async {
      secureModeCalls.clear();
      watermarkScreenCodes.clear();

      await tester.pumpWidget(_wrapForTest(screen));
      await tester.pumpAndSettle();

      expect(
        secureModeCalls,
        contains(true),
        reason:
            '$expectedWatermarkCode phải bật drivo_secure_screen khi vào màn hình',
      );
      expect(
        watermarkScreenCodes,
        contains(expectedWatermarkCode),
        reason:
            '$expectedWatermarkCode phải gắn Dynamic Watermark iOS khi vào màn hình',
      );

      // Rời màn hình -> tự động tắt FLAG_SECURE & gỡ watermark.
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pumpAndSettle();

      expect(
        secureModeCalls.last,
        isFalse,
        reason:
            '$expectedWatermarkCode phải tắt drivo_secure_screen khi dispose',
      );
      expect(
        watermarkScreenCodes.last,
        isNull,
        reason: '$expectedWatermarkCode phải gỡ Dynamic Watermark khi dispose',
      );
    }

    testWidgets(
      '100% màn hình nhạy cảm tự bật FLAG_SECURE + iOS Dynamic Watermark khi vào và tắt sạch khi rời',
      (tester) async {
        await verifyScreenLifecycle(
          tester,
          const EkycScreen(),
          'EKYC_CCCD_GPLX',
        );
        await verifyScreenLifecycle(
          tester,
          const PassportKycScreen(),
          'EKYC_PASSPORT_ICAO9303',
        );
        await verifyScreenLifecycle(
          tester,
          const ElectronicContractScreen(bookingId: 'bk_sec_contract'),
          'ELECTRONIC_CONTRACT',
        );
        await verifyScreenLifecycle(
          tester,
          const PaymentCheckoutScreen(
            bookingId: 'bk_sec_pay',
            enablePlatformStreams: false,
          ),
          'PAYMENT_QR',
        );
        await verifyScreenLifecycle(
          tester,
          const GuaranteeCheckoutScreen(bookingId: 'bk_sec_preauth'),
          'PAYMENT_PREAUTH',
        );
        await verifyScreenLifecycle(
          tester,
          const Tier1KeyboxScreen(bookingId: 'bk_sec_keybox'),
          'TIER1_KEYBOX_PIN',
        );
        await verifyScreenLifecycle(
          tester,
          const DigitalKeyTier2Screen(bookingId: 'bk_sec_ble'),
          'DIGITAL_KEY_BLE',
        );
        await verifyScreenLifecycle(
          tester,
          const Scaffold(body: OwnerEarningsTaxScreen()),
          'OWNER_EARNINGS_TAX',
        );
      },
    );
  });
}
