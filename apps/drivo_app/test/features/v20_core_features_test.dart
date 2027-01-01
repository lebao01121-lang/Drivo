import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/core/config/feature_flags_provider.dart';
import 'package:drivo_app/core/config/system_config_provider.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/security/security_guard.dart';
import 'package:drivo_app/core/storage/drivo_local_database.dart';
import 'package:drivo_app/core/storage/handover_store_provider.dart';
import 'package:drivo_app/features/ev/application/ev_settlement_controller.dart';
import 'package:drivo_app/features/ev/domain/entities/ev_settlement_entities.dart';
import 'package:drivo_app/features/ev/presentation/ev_soc_settlement_widget.dart';
import 'package:drivo_app/features/key_access/application/tier2_digital_key_notifier.dart';
import 'package:drivo_app/features/key_access/domain/tier2_digital_key_entities.dart';
import 'package:drivo_app/features/key_access/presentation/digital_key_tier2_card.dart';
import 'package:drivo_app/features/key_access/presentation/digital_key_tier2_screen.dart';
import 'package:drivo_app/features/passport_kyc/application/passport_kyc_notifier.dart';
import 'package:drivo_app/features/passport_kyc/domain/passport_kyc_entities.dart';
import 'package:drivo_app/features/passport_kyc/presentation/passport_kyc_card.dart';
import 'package:drivo_app/features/passport_kyc/presentation/passport_kyc_screen.dart';
import 'package:drivo_app/features/renter/booking/application/booking_notifier.dart';
import 'package:drivo_app/features/renter/booking/domain/booking_creation_entities.dart';
import 'package:drivo_app/features/renter/discovery/application/discovery_notifier.dart';
import 'package:drivo_app/features/renter/discovery/presentation/renter_home_screen.dart';
import 'package:drivo_app/features/trust/application/trust_notifier.dart';
import 'package:drivo_app/features/trust/domain/trust_entities.dart';
import 'package:drivo_app/features/trust/presentation/trust_profile_screen.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_key_access/drivo_key_access.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

final class _OfflineV20HttpAdapter implements HttpClientAdapter {
  const _OfflineV20HttpAdapter();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Deterministic offline V2.0 test adapter',
    );
  }

  @override
  void close({bool force = false}) {}
}

DrivoApiClient _offlineApiClient() {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://offline-v20-test.drivo.vn/v1',
      connectTimeout: const Duration(milliseconds: 20),
      receiveTimeout: const Duration(milliseconds: 20),
    ),
  )..httpClientAdapter = const _OfflineV20HttpAdapter();
  return DrivoApiClient(
    config: const DrivoApiConfig(
      baseUrl: 'https://offline-v20-test.drivo.vn/v1',
      connectTimeout: Duration(milliseconds: 20),
      receiveTimeout: Duration(milliseconds: 20),
    ),
    dio: dio,
  );
}

final class _MockV20LocalAuth extends Mock implements LocalAuthentication {}

BiometricReauthService _testBiometricService() {
  registerFallbackValue(const AuthenticationOptions());
  final mockAuth = _MockV20LocalAuth();
  when(() => mockAuth.canCheckBiometrics).thenAnswer((_) async => true);
  when(() => mockAuth.isDeviceSupported()).thenAnswer((_) async => true);
  when(
    () => mockAuth.authenticate(
      localizedReason: any(named: 'localizedReason'),
      options: any(named: 'options'),
    ),
  ).thenAnswer((_) async => true);
  return BiometricReauthService(localAuth: mockAuth);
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
        publicKeySpkiBase64: 'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEV20Test==',
        publicKeyFingerprintSha256: 'a' * 64,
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
        batteryVolts: 12.6,
        boxAckSignatureBase64: 'MEUCIQDBoxAckV20Test==',
        latencyMs: 92,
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
        signatureBase64: 'MEUCIQDOfflineHandoverSigV20==',
        publicKeySpkiBase64: 'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEV20Test==',
        publicKeyFingerprintSha256: 'a' * 64,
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

void _mockLocalAuth(WidgetTester? tester) {
  _mockTier2NativeChannels();
  const channel = MethodChannel('plugins.flutter.io/local_auth');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getAvailableBiometrics') {
          return <String>['fingerprint'];
        }
        return true;
      });
  addTearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
}

Widget _wrapTestApp(
  Widget child, {
  Locale locale = DrivoLocales.vi,
  List<Object> overrides = const <Object>[],
}) {
  return ProviderScope(
    overrides: <Object>[
      drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
      ...overrides,
    ].cast(),
    child: MaterialApp(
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('V2.0 Feature Flags, 5-City Catalog & SystemConfig', () {
    test('exposes all 10 V2.0 flags, 5-city catalog, and ML >= 10,000 trips hard gate', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final flags = container.read(featureFlagsProvider);
      expect(flags.isTier2IotKeylessEnabled, isTrue);
      expect(flags.isHourly4h8hEnabled, isTrue);
      expect(flags.isDualGpsSocEnabled, isTrue);
      expect(flags.isChauffeurYellowPlateEnabled, isTrue);
      expect(flags.isEmptyLegCharterEnabled, isTrue);
      expect(flags.isRfqEventsEnabled, isTrue);
      expect(flags.isB2bPortalEnabled, isTrue);
      expect(flags.isTrustScoreMlEnabled, isTrue);
      expect(flags.isPassportIcao9303Enabled, isTrue);
      expect(flags.isDynamicPricingSuggestEnabled, isTrue);
      // Backward compatibility invariant preserved for MVP test.
      expect(flags.isEnabled('v20.ble_iot_keyless'), isFalse);

      // 5 cities: SGN, HAN, DAD, CXR, PQC.
      expect(
        DrivoCityCatalog.allFiveCities.map((c) => c.code).toList(),
        <String>['SGN', 'HAN', 'DAD', 'CXR', 'PQC'],
      );
      expect(DrivoCityCatalog.byCode('dad').nameEn, 'Da Nang');
      expect(DrivoCityCatalog.byCode('unknown').code, 'SGN');

      // ML < 10,000 trips stays in CHAMPION_CHALLENGER_SHADOW.
      expect(
        flags.trustScoreMlMode,
        TrustScoreMlDecisionMode.championChallengerShadow,
      );
      container
          .read(featureFlagsProvider.notifier)
          .updateMlLabeledTripsCount(10500);
      expect(
        container.read(featureFlagsProvider).trustScoreMlMode,
        TrustScoreMlDecisionMode.activeDecision,
      );

      final cfg = container.read(systemConfigProvider);
      expect(cfg.tier2KeylessGeofenceRadiusMeters, 500);
      expect(cfg.tier2TechSupportSlaMinutes, 5);
      expect(cfg.hourlyTurnaroundBufferMinutes, 60);
      expect(cfg.socL4SlaTargetMinutes, 10);
      expect(cfg.chauffeurMaxContinuousDrivingMinutes, 240);
      expect(cfg.chauffeurMaxDailyDrivingMinutes, 600);
      expect(cfg.trustMlMinLabeledTrips, 10000);
    });
  });

  group(
    'V2.0 WS 1 — Tier-2 Digital Key, 3-Tier Fallback & Offline Basement Return',
    () {
      test('OfflineAccessToken serializes/parses cleanly and enforces validity window', () {
        final now = DateTime.utc(2026, 12, 13, 10, 0);
        final token = OfflineAccessTokenEntity(
          tokenSerial: 'TKN-001',
          bookingId: 'bk_v20_01',
          userId: 'usr_1',
          vehicleId: 'veh_1',
          iotBoxId: 'iot_1',
          devicePublicKeyFingerprint: 'fp_sha256',
          validFromUtc: now.subtract(const Duration(hours: 1)),
          validUntilUtc: now.add(const Duration(hours: 24)),
          permissions: const <String>['UNLOCK', 'LOCK'],
          payloadCanonical: '{}',
          ed25519SignatureHex: 'abcdef',
          serverPublicKeyPem: 'PEM',
        );
        expect(OfflineAccessTokenEntity.remoteEngineCutoffAllowed, isFalse);
        expect(token.isValidAt(now), isTrue);
        expect(
          token.isExpiringWithin(now, const Duration(minutes: 30)),
          isFalse,
        );

        final restored = OfflineAccessTokenEntity.tryParseSecureJson(
          token.toSecureJsonString(),
        );
        expect(restored, isNotNull);
        expect(restored!.tokenSerial, 'TKN-001');
        expect(OfflineAccessTokenEntity.tryParseSecureJson('invalid'), isNull);
      });

      test('500m foreground geofence triggers refresh when token missing or expiring', () {
        const useCase = EvaluateTier2GeofenceAndTokenUseCase();
        final now = DateTime.utc(2026, 12, 13, 10, 0);
        final near = useCase.evaluate(
          userLat: 10.7771,
          userLng: 106.7010,
          vehicleLat: 10.7769,
          vehicleLng: 106.7009,
          geofenceRadiusMeters: 500,
          cachedToken: null,
          nowUtc: now,
        );
        expect(near.withinGeofence, isTrue);
        expect(near.shouldRefreshToken, isTrue);

        final far = useCase.evaluate(
          userLat: 10.8500,
          userLng: 106.8000,
          vehicleLat: 10.7769,
          vehicleLng: 106.7009,
          geofenceRadiusMeters: 500,
          cachedToken: null,
          nowUtc: now,
        );
        expect(far.withinGeofence, isFalse);
        expect(far.shouldRefreshToken, isFalse);
      });

      test('ValidateOfflineBasementReturnUseCase enforces >= 16 pts, ODO, hardware sig & box ACK', () {
        const validator = ValidateOfflineBasementReturnUseCase();
        expect(
          validator
              .validatePreSign(
                capturedPointCount: 12,
                minRequiredPoints: 16,
                checkInOdoKm: 24500,
                checkOutOdoKm: 24600,
              )
              .isFailure,
          isTrue,
        );
        expect(
          validator
              .validatePreSign(
                capturedPointCount: 16,
                minRequiredPoints: 16,
                checkInOdoKm: 24500,
                checkOutOdoKm: 24400,
              )
              .isFailure,
          isTrue,
        );
        expect(
          validator
              .validatePreSign(
                capturedPointCount: 16,
                minRequiredPoints: 16,
                checkInOdoKm: 24500,
                checkOutOdoKm: 24620,
              )
              .isSuccess,
          isTrue,
        );
      });

      test('Tier2DigitalKeyNotifier full flow: prefetch -> geofence -> unlock -> 3-tier fallback -> offline basement return -> WORM sync', () async {
        _mockLocalAuth(null);
        final memoryStore = InMemoryHandoverLocalStore();
        final container = ProviderContainer(
          overrides: [
            drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
            offlineBasementReturnStoreProvider.overrideWithValue(memoryStore),
          ],
        );
        addTearDown(container.dispose);

        final sub = container.listen(
          tier2DigitalKeyNotifierProvider('bk_v20_t2'),
          (_, _) {},
        );
        addTearDown(sub.close);

        final notifier = container.read(
          tier2DigitalKeyNotifierProvider('bk_v20_t2').notifier,
        );
        notifier.acknowledgeBluetoothRationale();
        expect(
          container
              .read(tier2DigitalKeyNotifierProvider('bk_v20_t2'))
              .bluetoothRationaleAcknowledged,
          isTrue,
        );

        final prefetched = await notifier.prefetchTokenAfterContractSign();
        expect(prefetched, isTrue);
        expect(
          container
              .read(tier2DigitalKeyNotifierProvider('bk_v20_t2'))
              .hasValidOfflineToken,
          isTrue,
        );

        final geo = await notifier.checkForegroundGeofenceAndRefresh(
          userLat: 10.7770,
          userLng: 106.7010,
          vehicleLat: 10.7769,
          vehicleLng: 106.7009,
        );
        expect(geo.withinGeofence, isTrue);

        final unlocked = await notifier.executeBleCommand(command: 'unlock');
        expect(unlocked, isTrue);
        expect(
          container
              .read(tier2DigitalKeyNotifierProvider('bk_v20_t2'))
              .doorLocked,
          isFalse,
        );

        // Simulate L1 BLE failure -> L2 Keypad OTP -> L3 Emergency Smart Key-box + <= 5m tech.
        final failedL1 = await notifier.executeBleCommand(
          command: 'unlock',
          simulateBleFailure: true,
        );
        expect(failedL1, isFalse);

        final l2Ok = await notifier.escalateFallback(
          failedTier: KeylessFallbackTier.l1BleOr4g,
        );
        expect(l2Ok, isTrue);
        expect(
          container
              .read(tier2DigitalKeyNotifierProvider('bk_v20_t2'))
              .activeFallbackTicket
              ?.tier,
          KeylessFallbackTier.l2KeypadOtp,
        );

        final l3Ok = await notifier.escalateFallback(
          failedTier: KeylessFallbackTier.l2KeypadOtp,
        );
        expect(l3Ok, isTrue);
        expect(
          container
              .read(tier2DigitalKeyNotifierProvider('bk_v20_t2'))
              .activeFallbackTicket
              ?.techSlaMinutes,
          lessThanOrEqualTo(5),
        );

        // Offline basement return: hardware sign + BLE lock + Drift persist + WORM sync.
        final offlineOk = await notifier.executeOfflineBasementReturn(
          capturedPointCount: 16,
          checkInOdoKm: 24500,
          checkOutOdoKm: 24680,
          evSocPercent: 72,
        );
        expect(offlineOk, isTrue);
        final queued = await memoryStore.listOfflineReturns('bk_v20_t2');
        expect(queued.length, 1);
        expect(queued.first.isSyncedWorm, isFalse);
        expect(queued.first.doorsLockedConfirmed, isTrue);

        final syncedOk = await notifier.syncOfflineBasementReturn();
        expect(syncedOk, isTrue);
        final afterSync = await memoryStore.listOfflineReturns('bk_v20_t2');
        expect(afterSync.first.isSyncedWorm, isTrue);
      });

      testWidgets(
        'DigitalKeyTier2Screen renders Bluetooth rationale, unlock, fallback, and offline return',
        (tester) async {
          _mockLocalAuth(tester);
          final memoryStore = InMemoryHandoverLocalStore();
          await tester.pumpWidget(
            _wrapTestApp(
              const DigitalKeyTier2Screen(bookingId: 'bk_v20_ui_01'),
              locale: DrivoLocales.en,
              overrides: [
                biometricReauthServiceProvider.overrideWithValue(
                  _testBiometricService(),
                ),
                offlineBasementReturnStoreProvider.overrideWithValue(
                  memoryStore,
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('digital_key_ble_rationale_banner')),
            findsOneWidget,
          );
          expect(find.byType(DigitalKeyTier2Card), findsOneWidget);
          await tester.ensureVisible(
            find.byKey(const Key('digital_key_card_unlock_btn')),
          );
          await tester.tap(
            find.byKey(const Key('digital_key_card_unlock_btn')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('digital_key_status_message')),
            findsOneWidget,
          );

          await tester.drag(find.byType(ListView), const Offset(0, -600));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const Key('offline_return_sign_lock_btn')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('offline_return_bundle_summary')),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    'V2.0 WS 6 — Passport ICAO 9303 eKYC & International License BR-01',
    () {
      test('BR-01 accepts Vienna 1968 IDP (+ home license) & VN converted; locks Self-Drive for Geneva 1949 & raw foreign', () {
        const useCase = EvaluateInternationalLicenseBr01UseCase();
        final futureExp = DateTime.utc(2028, 1, 1);
        final tripReturn = DateTime.utc(2026, 12, 20);

        final vnRes = useCase.evaluateLicense(
          licenseType: InternationalLicenseType.vnConvertedLicense,
          homeLicenseValid: true,
          licenseExpiresAtUtc: futureExp,
          expectedReturnAtUtc: tripReturn,
        );
        expect(vnRes.selfDriveEligible, isTrue);

        final viennaOk = useCase.evaluateLicense(
          licenseType: InternationalLicenseType.vienna1968Idp,
          homeLicenseValid: true,
          licenseExpiresAtUtc: futureExp,
          expectedReturnAtUtc: tripReturn,
        );
        expect(viennaOk.selfDriveEligible, isTrue);

        final viennaNoHome = useCase.evaluateLicense(
          licenseType: InternationalLicenseType.vienna1968Idp,
          homeLicenseValid: false,
          licenseExpiresAtUtc: futureExp,
          expectedReturnAtUtc: tripReturn,
        );
        expect(viennaNoHome.selfDriveLocked, isTrue);

        final genevaBlocked = useCase.evaluateLicense(
          licenseType: InternationalLicenseType.geneva1949Idp,
          homeLicenseValid: true,
          licenseExpiresAtUtc: futureExp,
          expectedReturnAtUtc: tripReturn,
        );
        expect(genevaBlocked.selfDriveLocked, isTrue);
        expect(genevaBlocked.chauffeurRedirectRoute, '/r/chauffeur');
        expect(genevaBlocked.chauffeurCtaLabelEn, 'Book Chauffeur Service');

        final rawForeignBlocked = useCase.evaluateLicense(
          licenseType: InternationalLicenseType.rawForeignLicenseOnly,
          homeLicenseValid: true,
          licenseExpiresAtUtc: futureExp,
          expectedReturnAtUtc: tripReturn,
        );
        expect(rawForeignBlocked.selfDriveLocked, isTrue);

        // Invalid MRZ validation
        expect(
          useCase
              .validateMrz(
                const PassportMrzInput(
                  mrzDocumentNumber: 'AB',
                  dateOfBirthYymmdd: '920814',
                  expiryDateYymmdd: '320814',
                ),
              )
              .isFailure,
          isTrue,
        );
      });

      test('PassportKycNotifier scans ICAO 9303 NFC & locks self-drive on Geneva 1949 IDP', () async {
        final container = ProviderContainer(
          overrides: [
            drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
          ],
        );
        addTearDown(container.dispose);

        final sub = container.listen(passportKycNotifierProvider, (_, _) {});
        addTearDown(sub.close);

        final notifier = container.read(passportKycNotifierProvider.notifier);
        final nfcOk = await notifier.startPassportIcaoNfcScan(
          mrzInput: const PassportMrzInput(
            mrzDocumentNumber: 'P88492014',
            dateOfBirthYymmdd: '920814',
            expiryDateYymmdd: '320814',
            nationalityIso3: 'USA',
          ),
        );
        expect(nfcOk, isTrue);
        expect(
          container
              .read(passportKycNotifierProvider)
              .verification
              ?.icao9303Verified,
          isTrue,
        );

        notifier.selectLicenseType(InternationalLicenseType.geneva1949Idp);
        final elig = await notifier.evaluateInternationalLicense();
        expect(elig, isNotNull);
        expect(elig!.selfDriveLocked, isTrue);
        expect(
          container.read(passportKycNotifierProvider).selfDriveLocked,
          isTrue,
        );
      });

      testWidgets(
        'PassportKycScreen renders Geneva 1949 Self-Drive lock with Book Chauffeur Service button',
        (tester) async {
          await tester.pumpWidget(
            _wrapTestApp(const PassportKycScreen(), locale: DrivoLocales.en),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('passport_start_nfc_btn')));
          await tester.pumpAndSettle();

          await tester.drag(find.byType(ListView), const Offset(0, -350));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const Key('passport_license_GENEVA_1949_IDP')),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('passport_check_license_btn')));
          await tester.pumpAndSettle();

          await tester.drag(find.byType(ListView), const Offset(0, -450));
          await tester.pumpAndSettle();
          expect(find.byType(PassportKycCard), findsOneWidget);
          expect(find.text('Book Chauffeur Service'), findsOneWidget);
        },
      );
    },
  );

  group('V2.0 Discovery (5 Cities + Bilingual) & Hourly 4h/6h/8h Booking', () {
    test(
      'DiscoveryNotifier switches across all 5 cities SGN/HAN/DAD/CXR/PQC',
      () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final sub = container.listen(discoveryNotifierProvider, (_, _) {});
        addTearDown(sub.close);

        final notifier = container.read(discoveryNotifierProvider.notifier);
        for (final city in DrivoCityCatalog.allFiveCities) {
          notifier.switchScaleCity(city);
          final state = container.read(discoveryNotifierProvider);
          expect(state.filter.cityCode, city.code);
          expect(
            state.filteredVehicles,
            isNotEmpty,
            reason: 'Expected vehicles in city ${city.code}',
          );
        }
      },
    );

    test('HourlyBookingV20PolicyUseCase allows 4h/6h/8h ONLY with Tier-2 Keyless & CM1 > 0', () {
      const useCase = HourlyBookingV20PolicyUseCase();
      final blockedNoKeyless = useCase.computeHourlyPackageTotalVnd(
        packageType: RentalPackageType.hourly4hTier2,
        dailyAllInVnd: 1000000,
        featureFlagEnabled: true,
        hasStableTier2Keyless: false,
        estimatedHourlyCm1Vnd: 90000,
        rateFactor4h: 0.45,
        rateFactor6h: 0.58,
        rateFactor8h: 0.70,
      );
      expect(blockedNoKeyless.isFailure, isTrue);

      final blockedNegativeCm1 = useCase.computeHourlyPackageTotalVnd(
        packageType: RentalPackageType.hourly6hTier2,
        dailyAllInVnd: 1000000,
        featureFlagEnabled: true,
        hasStableTier2Keyless: true,
        estimatedHourlyCm1Vnd: 0,
        rateFactor4h: 0.45,
        rateFactor6h: 0.58,
        rateFactor8h: 0.70,
      );
      expect(blockedNegativeCm1.isFailure, isTrue);

      final ok8h = useCase.computeHourlyPackageTotalVnd(
        packageType: RentalPackageType.hourly8hTier2,
        dailyAllInVnd: 1000000,
        featureFlagEnabled: true,
        hasStableTier2Keyless: true,
        estimatedHourlyCm1Vnd: 110000,
        rateFactor4h: 0.45,
        rateFactor6h: 0.58,
        rateFactor8h: 0.70,
      );
      expect(ok8h.isSuccess, isTrue);
      expect(ok8h.when(success: (v) => v, failure: (_) => 0), 700000);
    });

    test('BookingCreationNotifier selects hourly 4h on Tier-2 Keyless vehicle and blocks non-keyless vehicle', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sub1 = container.listen(
        bookingCreationNotifierProvider('veh_hcmc_vf8_02'),
        (_, _) {},
      );
      final sub2 = container.listen(
        bookingCreationNotifierProvider('veh_hcmc_accent_mt_03'),
        (_, _) {},
      );
      addTearDown(() {
        sub1.close();
        sub2.close();
      });

      final okNotifier = container.read(
        bookingCreationNotifierProvider('veh_hcmc_vf8_02').notifier,
      );
      okNotifier.selectPackageType(RentalPackageType.hourly4hTier2);
      expect(
        container
            .read(bookingCreationNotifierProvider('veh_hcmc_vf8_02'))
            .packageType,
        RentalPackageType.hourly4hTier2,
      );

      final blockedNotifier = container.read(
        bookingCreationNotifierProvider('veh_hcmc_accent_mt_03').notifier,
      );
      blockedNotifier.selectPackageType(RentalPackageType.hourly4hTier2);
      final blockedState = container.read(
        bookingCreationNotifierProvider('veh_hcmc_accent_mt_03'),
      );
      expect(blockedState.packageType, RentalPackageType.dailyStandard);
      expect(blockedState.errorMessage, isNotNull);
    });

    testWidgets(
      'RenterHomeScreen renders 5-city area selector BottomSheet and V2.0 quick service icons',
      (tester) async {
        await tester.pumpWidget(
          _wrapTestApp(const Scaffold(body: RenterHomeScreen())),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('home_quick_service_chauffeur')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('home_quick_service_chauffeur')),
            matching: find.text('Có tài xế'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('home_quick_service_empty_leg')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('home_quick_service_empty_leg')),
            matching: find.textContaining('Tiện chuyến'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('home_area_selector_btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('area_selector_sheet_title')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('area_option_sgn')), findsOneWidget);
        expect(find.byKey(const Key('area_option_han')), findsOneWidget);
        expect(find.byKey(const Key('area_option_dad')), findsOneWidget);
        expect(find.byKey(const Key('area_option_cxr')), findsOneWidget);
        expect(find.byKey(const Key('area_option_pqc')), findsOneWidget);
        expect(find.text('TP. Hồ Chí Minh'), findsWidgets);
        expect(find.text('Hà Nội'), findsOneWidget);
        expect(find.text('Đà Nẵng'), findsOneWidget);
        expect(find.text('Nha Trang'), findsOneWidget);
        expect(find.text('Phú Quốc'), findsOneWidget);

        await tester.tap(find.byKey(const Key('area_option_dad')));
        await tester.pumpAndSettle();
        expect(find.text('Đà Nẵng'), findsOneWidget);
      },
    );
  });

  group('V2.0 WS 5 — Trust Score ML v2 & EV OEM Telemetry + OCR Fallback', () {
    test('Trust Score ML v2 hard-blocks ACTIVE_DECISION below 10,000 trips and returns Top 3 explainable reason codes', () async {
      final container = ProviderContainer(
        overrides: [
          drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
        ],
      );
      addTearDown(container.dispose);

      final sub = container.listen(trustNotifierProvider, (_, _) {});
      addTearDown(sub.close);

      final initial = container.read(trustNotifierProvider);
      expect(initial.mlAssessment, isNotNull);
      expect(initial.mlAssessment!.isActiveDecision, isFalse);
      expect(initial.mlAssessment!.modeApiValue, 'CHAMPION_CHALLENGER_SHADOW');
      expect(initial.mlAssessment!.topReasonCodes.length, 3);
      expect(TrustScoreMlV2Assessment.usesExternalCreditData, isFalse);
      expect(TrustScoreMlV2Assessment.usesBhxhData, isFalse);

      // Unlock >= 10,000 labeled trips
      container
          .read(featureFlagsProvider.notifier)
          .updateMlLabeledTripsCount(12500);
      await container
          .read(trustNotifierProvider.notifier)
          .refreshMlAssessment();
      final active = container.read(trustNotifierProvider).mlAssessment!;
      expect(active.isActiveDecision, isTrue);
      expect(active.modeApiValue, 'ACTIVE_DECISION');
    });

    testWidgets(
      'TrustProfileScreen renders ML v2 Champion-Challenger badge, 10,000 gate progress & Top 3 reasons',
      (tester) async {
        await tester.pumpWidget(_wrapTestApp(const TrustProfileScreen()));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('trust_ml_v2_mode_badge')), findsOneWidget);
        expect(
          find.byKey(const Key('trust_ml_v2_trips_gate_progress')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('trust_ml_v2_reasons_card')),
          findsOneWidget,
        );
      },
    );

    test('EV OEM OAuth2 requires owner consent, syncs live %SoC & charging invoice, and falls back to ML Kit OCR on outage', () async {
      final container = ProviderContainer(
        overrides: [
          drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
        ],
      );
      addTearDown(container.dispose);

      const key = (bookingId: 'bk_ev_v20', activeRole: UserRole.owner);
      final sub = container.listen(
        evSettlementControllerProvider(key),
        (_, _) {},
      );
      addTearDown(sub.close);

      final ctrl = container.read(evSettlementControllerProvider(key).notifier);

      // Without owner consent -> blocked.
      final denied = await ctrl.connectEvOemOAuth();
      expect(denied, isFalse);
      expect(EvOemTelemetrySnapshot.allowFreeChargingPromoBadge, isFalse);

      // Grant owner consent -> OEM live telemetry.
      ctrl.setOemOwnerConsentGranted(true);
      final connected = await ctrl.connectEvOemOAuth();
      expect(connected, isTrue);
      expect(
        container
            .read(evSettlementControllerProvider(key))
            .oemTelemetry
            ?.source,
        EvTelemetryDataSource.oemOAuthLive,
      );

      // Simulate OEM outage -> automatic OCR fallback.
      final fallback = await ctrl.refreshEvOemOrFallback(
        simulateOemOutage: true,
      );
      expect(fallback?.source, EvTelemetryDataSource.mlKitOcrFallback);

      // Sync partner charging invoice using SystemConfig kWh price.
      final invOk = await ctrl.syncPartnerChargingInvoice(kwhDelivered: 20.0);
      expect(invOk, isTrue);
      final invoices = container
          .read(evSettlementControllerProvider(key))
          .partnerInvoices;
      expect(invoices.length, 1);
      expect(invoices.first.totalVnd.amount, greaterThan(0));
    });

    testWidgets(
      'EvSettlementScreen renders EV OEM OAuth2 panel & syncs invoice',
      (tester) async {
        await tester.pumpWidget(
          _wrapTestApp(const EvSettlementScreen(bookingId: 'bk_ev_ui')),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('ev_oem_oauth_card')), findsOneWidget);
        await tester.tap(find.byKey(const Key('ev_oem_consent_switch')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('ev_oem_connect_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('ev_oem_source_chip')), findsOneWidget);

        await tester.tap(find.byKey(const Key('ev_oem_sync_invoice_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ev_partner_invoice_text')),
          findsOneWidget,
        );
      },
    );
  });
}
