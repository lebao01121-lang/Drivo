import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/app/app.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/app/router/app_router.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/security/security_guard.dart';
import 'package:drivo_app/core/storage/drivo_local_database.dart';
import 'package:drivo_app/core/storage/handover_store_provider.dart';
import 'package:drivo_key_access/drivo_key_access.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_finders/patrol_finders.dart';

final class _MockV20PatrolLocalAuth extends Mock
    implements LocalAuthentication {}

BiometricReauthService _createV20PatrolBiometricService() {
  registerFallbackValue(const AuthenticationOptions());
  final mockAuth = _MockV20PatrolLocalAuth();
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

final class _OfflineV20E2eHttpAdapter implements HttpClientAdapter {
  const _OfflineV20E2eHttpAdapter();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Deterministic offline V2.0 Patrol E2E adapter',
    );
  }

  @override
  void close({bool force = false}) {}
}

DrivoApiClient _createOfflineV20ApiClient() {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://offline-v20-e2e.drivo.test/v1',
      connectTimeout: const Duration(milliseconds: 50),
      receiveTimeout: const Duration(milliseconds: 50),
    ),
  )..httpClientAdapter = const _OfflineV20E2eHttpAdapter();

  return DrivoApiClient(
    config: const DrivoApiConfig(
      baseUrl: 'https://offline-v20-e2e.drivo.test/v1',
      connectTimeout: Duration(milliseconds: 50),
      receiveTimeout: Duration(milliseconds: 50),
    ),
    dio: dio,
  );
}

/// Bộ kịch bản Patrol V2.0 E2E dùng chung cho CI headless (`flutter test`)
/// và thiết bị thật / giả lập (`integration_test/v20_e2e_test.dart`):
/// 1. Simulated BLE Offline Token Unlock & Basement Offline Return (Ed25519 + Keystore sign + BLE Lock + Drift -> WORM)
/// 2. Yellow-Plate Chauffeur Booking w/ Passenger Manifest (NĐ 158/2024 + bilingual transport contract)
/// 3. B2B Authorized Employee Handover (Accept corporate invite + Personal BR-01 eKYC + 16+ pt Handover / Digital Key)
void registerV20PatrolE2eTests() {
  const devEnv = AppEnv(
    environment: AppEnvironment.dev,
    appName: 'Drivo DEV',
    apiBaseUrl: 'https://api-dev.drivo.vn/v1',
    wsUrl: 'wss://ws-dev.drivo.vn/v1',
    mapStyleUrl: 'https://maps-dev.drivo.vn/style.json',
    supportHotline: '1900-0000-00',
    enableDebugBanner: false,
  );

  patrolWidgetTest(
    'Phase 3 V2.0 E2E: Simulated BLE Offline Token Unlock & Basement Offline Return -> Yellow-Plate Chauffeur Booking w/ Passenger Manifest -> B2B Authorized Employee Handover',
    ($) async {
      const appLinksEventChannel = MethodChannel(
        'com.llfbandit.app_links/events',
      );
      const localAuthChannel = MethodChannel('plugins.flutter.io/local_auth');
      const secureStorageChannel = MethodChannel(
        'plugins.it_nomads.com/flutter_secure_storage',
      );
      const keyAccessCodec = KeyAccessHostApi.pigeonChannelCodec;
      const exportKeyChannel = BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.exportDevicePublicKey',
        keyAccessCodec,
      );
      const bleCmdChannel = BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.executeTier2BleCommand',
        keyAccessCodec,
      );
      const offlineSignChannel = BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.signOfflineHandoverPayload',
        keyAccessCodec,
      );
      final memorySecureKv = <String, String>{};
      final messenger = $.tester.binding.defaultBinaryMessenger;

      messenger.setMockMethodCallHandler(
        appLinksEventChannel,
        (call) async => null,
      );
      messenger.setMockMethodCallHandler(localAuthChannel, (call) async {
        if (call.method == 'getAvailableBiometrics') {
          return <String>['fingerprint'];
        }
        return true;
      });
      messenger.setMockMethodCallHandler(secureStorageChannel, (call) async {
        final args = call.arguments as Map<Object?, Object?>?;
        final key = args?['key'] as String?;
        switch (call.method) {
          case 'write':
            if (key != null) {
              memorySecureKv[key] = (args?['value'] as String?) ?? '';
            }
            return null;
          case 'read':
            return key == null ? null : memorySecureKv[key];
          case 'delete':
            if (key != null) {
              memorySecureKv.remove(key);
            }
            return null;
          default:
            return null;
        }
      });
      messenger.setMockDecodedMessageHandler<Object?>(exportKeyChannel, (
        msg,
      ) async {
        final alias = (msg! as List<Object?>)[0]! as String;
        return <Object?>[
          DevicePublicKeyResult(
            success: true,
            keyAlias: alias,
            algorithm: 'ECDSA_P256',
            publicKeySpkiBase64:
                'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEV20Patrol==',
            publicKeyFingerprintSha256: 'b' * 64,
            backedByStrongBoxOrSecureEnclave: true,
            storageBackend: 'AndroidKeyStore (StrongBox ECDSA P-256)',
          ),
        ];
      });
      messenger.setMockDecodedMessageHandler<Object?>(bleCmdChannel, (
        msg,
      ) async {
        final req = (msg! as List<Object?>)[0]! as Tier2BleCommandRequest;
        return <Object?>[
          Tier2BleCommandResult(
            success: true,
            doorLocked: req.command == Tier2BleCommand.lock,
            batteryVolts: 12.6,
            boxAckSignatureBase64: 'MEUCIQDBoxAckPatrolV20==',
            latencyMs: 86,
            usedFallbackMock: true,
            monotonicTimestampMs: DateTime.now().toUtc().millisecondsSinceEpoch,
            adapterName: 'MockBleVehicleBox',
          ),
        ];
      });
      messenger.setMockDecodedMessageHandler<Object?>(offlineSignChannel, (
        msg,
      ) async {
        final req = (msg! as List<Object?>)[0]! as OfflineHandoverSignRequest;
        return <Object?>[
          OfflineHandoverSignResult(
            success: true,
            bookingId: req.bookingId,
            keyAlias: req.keyAlias,
            algorithm: 'SHA256withECDSA',
            signatureBase64: 'MEUCIQDOfflineHandoverPatrolV20==',
            publicKeySpkiBase64:
                'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEV20Patrol==',
            publicKeyFingerprintSha256: 'b' * 64,
            signedPayloadHashSha256: req.payloadSha256,
            monotonicTimestampMs: req.monotonicTimestampMs,
            backedByStrongBoxOrSecureEnclave: true,
          ),
        ];
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(appLinksEventChannel, null);
        messenger.setMockMethodCallHandler(localAuthChannel, null);
        messenger.setMockMethodCallHandler(secureStorageChannel, null);
        messenger.setMockDecodedMessageHandler<Object?>(exportKeyChannel, null);
        messenger.setMockDecodedMessageHandler<Object?>(bleCmdChannel, null);
        messenger.setMockDecodedMessageHandler<Object?>(
          offlineSignChannel,
          null,
        );
      });

      final offlineApi = _createOfflineV20ApiClient();
      final memoryStore = InMemoryHandoverLocalStore();
      final container = ProviderContainer(
        overrides: [
          appEnvProvider.overrideWithValue(devEnv),
          authTokenStoreProvider.overrideWithValue(InMemoryAuthTokenStore()),
          biometricReauthServiceProvider.overrideWithValue(
            _createV20PatrolBiometricService(),
          ),
          drivoApiClientProvider.overrideWithValue(offlineApi),
          handoverLocalStoreProvider.overrideWithValue(memoryStore),
          calendarLocalStoreProvider.overrideWithValue(memoryStore),
          chatOutboxStoreProvider.overrideWithValue(memoryStore),
          offlineBasementReturnStoreProvider.overrideWithValue(memoryStore),
        ],
      );
      addTearDown(container.dispose);

      $.tester.view.physicalSize = const Size(1080, 2220);
      $.tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        $.tester.view.resetPhysicalSize();
        $.tester.view.resetDevicePixelRatio();
      });

      await $.pumpWidgetAndSettle(
        UncontrolledProviderScope(
          container: container,
          child: const DrivoApp(),
        ),
      );

      final router = container.read(appRouterProvider);

      // =====================================================================
      // 1. SIMULATED BLE OFFLINE TOKEN UNLOCK & BASEMENT OFFLINE RETURN
      // =====================================================================
      unawaited(router.push('/trips/bk_v20_e2e_001/digital-key'));
      await $.pumpAndSettle();

      expect($(const Key('digital_key_ble_rationale_banner')), findsOneWidget);
      expect($(const Key('digital_key_tier2_card')), findsOneWidget);

      // Mở khóa xe BLE Challenge-Response bằng sinh trắc học + Offline Access Token Ed25519
      await $(const Key('digital_key_card_unlock_btn')).scrollTo().tap();
      await $.pumpAndSettle();
      expect($(const Key('digital_key_status_message')), findsOneWidget);

      // Trả xe Offline dưới tầng hầm: Ký khóa phần cứng + Khóa cửa BLE + Lưu Drift SQLite
      await $(const Key('offline_return_sign_lock_btn')).scrollTo().tap();
      await $.pumpAndSettle();
      expect($(const Key('offline_return_bundle_summary')), findsOneWidget);

      final queuedOffline = await memoryStore.listOfflineReturns(
        'bk_v20_e2e_001',
      );
      expect(queuedOffline.length, 1);
      expect(queuedOffline.first.doorsLockedConfirmed, isTrue);
      expect(queuedOffline.first.isSyncedWorm, isFalse);

      // Khi ra khỏi tầng hầm có mạng -> Đồng bộ gói trả xe ký phần cứng lên WORM
      await $(const Key('offline_return_sync_worm_btn')).scrollTo().tap();
      await $.pumpAndSettle();
      final syncedOffline = await memoryStore.listOfflineReturns(
        'bk_v20_e2e_001',
      );
      expect(syncedOffline.first.isSyncedWorm, isTrue);

      // =====================================================================
      // 2. YELLOW-PLATE CHAUFFEUR BOOKING W/ PASSENGER MANIFEST (NĐ 158/2024)
      // =====================================================================
      unawaited(router.push('/r/chauffeur'));
      await $.pumpAndSettle();

      expect($(const Key('chauffeur_nd158_banner')), findsOneWidget);
      expect($(const Key('chauffeur_manifest_card')), findsOneWidget);

      // Thêm hành khách vào Danh sách hành khách bắt buộc
      await $(const Key('manifest_pax_name_field'))
          .scrollTo()
          .enterText('Trần Hoàng Phúc');
      await $(const Key('manifest_pax_doc_field'))
          .scrollTo()
          .enterText('0790***5521');
      await $(const Key('manifest_pax_phone_field'))
          .scrollTo()
          .enterText('091***7788');
      await $(const Key('manifest_add_pax_btn')).scrollTo().tap();
      await $.pumpAndSettle();
      expect(find.textContaining('Trần Hoàng Phúc'), findsWidgets);

      // Xem trước Hợp đồng vận chuyển hành khách song ngữ VI/EN và đặt chuyến TGTT
      await $(const Key('chauffeur_bilingual_contract_card')).scrollTo();
      expect($(const Key('chauffeur_bilingual_contract_card')), findsOneWidget);
      await $(const Key('chauffeur_submit_booking_btn')).scrollTo().tap();
      await $.pumpAndSettle();

      // =====================================================================
      // 3. B2B AUTHORIZED EMPLOYEE HANDOVER (/b2b/driver)
      // =====================================================================
      unawaited(router.push('/b2b/driver'));
      await $.pumpAndSettle();

      expect($(const Key('b2b_personal_kyc_card')), findsOneWidget);
      expect($(const Key('b2b_credit_limit_card')), findsOneWidget);

      // Chấp nhận lời mời ủy quyền tài xế từ Quản trị viên Doanh nghiệp (nếu đang chờ)
      final acceptInviteFinder = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('b2b_accept_invite_'),
      );
      if (acceptInviteFinder.evaluate().isNotEmpty) {
        await $.tester.ensureVisible(acceptInviteFinder.first);
        await $.tester.tap(acceptInviteFinder.first);
        await $.pumpAndSettle();
      }

      // Hoàn tất xác thực cá nhân eKYC CCCD NFC + GPLX BR-01
      if (find
          .byKey(const Key('b2b_complete_personal_kyc_btn'))
          .evaluate()
          .isNotEmpty) {
        await $(const Key('b2b_complete_personal_kyc_btn')).scrollTo().tap();
        await $.pumpAndSettle();
      }
      expect($(const Key('b2b_kyc_verified_text')), findsOneWidget);

      // Mở bàn giao 16+ điểm từ thẻ chuyến công tác B2B-Ready VAT
      final handoverBtnFinder = find.textContaining('16+');
      expect(handoverBtnFinder, findsWidgets);
    },
  );
}

void main() {
  registerV20PatrolE2eTests();
}
