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
import 'package:drivo_app/features/key_access/data/key_access_repository_impl.dart';
import 'package:drivo_app/features/renter/guarantee/data/guarantee_repository_impl.dart';
import 'package:drivo_key_access/drivo_key_access.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patrol_finders/patrol_finders.dart';

final class _OfflineV15HttpAdapter implements HttpClientAdapter {
  const _OfflineV15HttpAdapter();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Deterministic offline V1.5 E2E sandbox adapter',
    );
  }

  @override
  void close({bool force = false}) {}
}

final class _SandboxV15KeyAccess extends DrivoKeyAccess {
  @override
  Future<KeyboxPinSessionResult> prepareKeyboxPinSession(
    KeyboxPinSessionRequest request,
  ) async {
    return KeyboxPinSessionResult(
      active: true,
      bookingId: request.bookingId,
      keyboxSerial: request.keyboxSerial,
      maskedPinPreview: '•••916',
      remainingSeconds: 900,
      inMemoryOnly: true,
      requiresFlagSecure: true,
    );
  }

  @override
  Future<void> clearKeyboxSession() async {}
}

DrivoApiClient _createOfflineV15ApiClient() {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://offline-v15-e2e.drivo.test/v1',
      connectTimeout: const Duration(milliseconds: 50),
      receiveTimeout: const Duration(milliseconds: 50),
    ),
  )..httpClientAdapter = const _OfflineV15HttpAdapter();

  return DrivoApiClient(
    config: const DrivoApiConfig(
      baseUrl: 'https://offline-v15-e2e.drivo.test/v1',
      connectTimeout: Duration(milliseconds: 50),
      receiveTimeout: Duration(milliseconds: 50),
    ),
    dio: dio,
  );
}

/// Bộ kịch bản Patrol V1.5 E2E dùng chung cho CI headless (`flutter test`)
/// và thiết bị thật / giả lập (`integration_test/v15_e2e_test.dart`):
/// Apply Valid Voucher -> Select Sandbox Card Pre-auth -> Receive Tier-1 Key-box PIN after Check-in -> Handle Quick Micro-Claim at Check-out.
void registerV15PatrolE2eTests() {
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
    'Phase 2 V1.5 E2E: Apply Valid Voucher -> Sandbox Card Pre-auth -> Tier-1 Key-box PIN after Check-in -> Quick Micro-Claim at Check-out',
    ($) async {
      const appLinksEventChannel = MethodChannel(
        'com.llfbandit.app_links/events',
      );
      const localAuthChannel = MethodChannel('plugins.flutter.io/local_auth');
      $.tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        appLinksEventChannel,
        (call) async => null,
      );
      $.tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        localAuthChannel,
        (call) async {
          if (call.method == 'getAvailableBiometrics') {
            return <String>['fingerprint'];
          }
          return true;
        },
      );
      addTearDown(() {
        $.tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          appLinksEventChannel,
          null,
        );
        $.tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          localAuthChannel,
          null,
        );
      });

      final offlineApi = _createOfflineV15ApiClient();
      final memoryStore = InMemoryHandoverLocalStore();
      final container = ProviderContainer(
        overrides: [
          appEnvProvider.overrideWithValue(devEnv),
          authTokenStoreProvider.overrideWithValue(InMemoryAuthTokenStore()),
          drivoApiClientProvider.overrideWithValue(offlineApi),
          handoverLocalStoreProvider.overrideWithValue(memoryStore),
          calendarLocalStoreProvider.overrideWithValue(memoryStore),
          chatOutboxStoreProvider.overrideWithValue(memoryStore),
          guaranteeRepositoryProvider.overrideWithValue(
            GuaranteeRepositoryImpl(urlLauncher: (_) async => true),
          ),
          keyAccessRepositoryProvider.overrideWithValue(
            KeyAccessRepositoryImpl(
              apiClient: offlineApi,
              biometricService: BiometricReauthService(),
              keyAccessPlugin: _SandboxV15KeyAccess(),
            ),
          ),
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

      // 1. APPLY VALID VOUCHER (Kho ưu đãi / Mã giảm giá — qua lớp CM2 Guard & Anti-Fraud)
      await $('Ưu đãi').tap();
      await $.pumpAndSettle();
      expect($(const Key('growth_voucher_vault_card')), findsOneWidget);
      await $(const Key('growth_apply_voucher_btn')).scrollTo().tap();
      await $.pumpAndSettle();
      expect($(const Key('growth_voucher_applied_text')), findsOneWidget);

      // Áp dụng mã ưu đãi trực tiếp vào đơn đặt xe và tạo booking
      unawaited(router.push('/r/booking/veh_hcmc_xpander_01'));
      await $.pumpAndSettle();
      await $(const Key('booking_apply_voucher_quick_btn')).scrollTo().tap();
      await $.pumpAndSettle();
      expect(find.textContaining('DRIVO150K'), findsWidgets);

      await $(const Key('booking_create_submit_btn')).scrollTo().tap();
      await $.pumpAndSettle();
      final currentPath = router.routerDelegate.currentConfiguration.uri.path;
      final segments = currentPath.split('/');
      final bookingId = segments.length >= 3 ? segments[2] : 'bk_v15_e2e_001';

      // 2. SELECT SANDBOX CARD PRE-AUTH (PCI DSS SAQ-A — KHÔNG nhập số thẻ/CVV, đồng ý MIT tách riêng)
      unawaited(router.push('/trips/$bookingId/guarantee'));
      await $.pumpAndSettle();
      expect($(const Key('guarantee_selector_card')), findsOneWidget);

      await $(const Key('guarantee_option_card_preauth')).scrollTo().tap();
      await $.pumpAndSettle();
      await $(const Key('guarantee_mit_consent_checkbox')).scrollTo().tap();
      await $.pumpAndSettle();
      await $(const Key('guarantee_start_preauth_btn')).scrollTo().tap();
      await $.pumpAndSettle();
      expect($(const Key('guarantee_preauth_timeline_card')), findsOneWidget);

      await $(const Key('guarantee_sim_3ds_hold_btn')).scrollTo().tap();
      await $.pumpAndSettle();
      expect(find.textContaining('Đang phong tỏa hạn mức thẻ'), findsOneWidget);

      // 3. RECEIVE TIER-1 SMART KEY-BOX PIN AFTER CHECK-IN (FLAG_SECURE + Biometric + RAM-only)
      unawaited(router.push('/trips/$bookingId/keybox'));
      await $.pumpAndSettle();
      expect($(const Key('keybox_flag_secure_badge')), findsOneWidget);

      await $(const Key('keybox_request_pin_btn')).scrollTo().tap();
      await $.pumpAndSettle();
      expect($(const Key('keybox_pin_display_card')), findsOneWidget);
      expect($(const Key('keybox_pin_value_text')), findsOneWidget);
      expect(find.textContaining('inMemoryOnly: true'), findsOneWidget);

      // 4. HANDLE QUICK MICRO-CLAIM AT CHECK-OUT (Exclusion Matrix sạch -> Bước 1 chốt nhanh bằng sinh trắc học)
      unawaited(router.push('/trips/$bookingId/micro-claim'));
      await $.pumpAndSettle();
      await $(const Key('micro_claim_create_proposal_button'))
          .scrollTo(step: 300)
          .tap();
      await $.pumpAndSettle();

      await $(const Key('micro_claim_accept_step1_button'))
          .scrollTo(step: 300)
          .tap();
      await $.pumpAndSettle();
      expect(find.textContaining('Bước 1'), findsWidgets);
      expect(find.textContaining('local_auth'), findsWidgets);
    },
  );
}

void main() {
  registerV15PatrolE2eTests();
}
