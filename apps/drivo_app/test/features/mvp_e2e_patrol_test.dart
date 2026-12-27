import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/app/app.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/app/router/app_router.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/storage/drivo_local_database.dart';
import 'package:drivo_app/core/storage/handover_store_provider.dart';
import 'package:drivo_app/features/auth/application/auth_notifier.dart';
import 'package:drivo_app/features/ekyc/data/ekyc_repository_impl.dart';
import 'package:drivo_app/features/handover/application/handover_controller.dart';
import 'package:drivo_app/features/handover/domain/entities/handover_entities.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_ekyc/drivo_ekyc.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patrol_finders/patrol_finders.dart';

/// Adapter HTTP ngoại tuyến tức thì cho kiểm thử E2E tất định (không mở socket thật).
final class _OfflineE2eHttpAdapter implements HttpClientAdapter {
  const _OfflineE2eHttpAdapter();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Deterministic offline E2E sandbox adapter',
    );
  }

  @override
  void close({bool force = false}) {}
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
      vendorSessionToken: 'drivo_e2e_nfc_token_${request.sessionId}',
      attemptNumber: request.attemptNumber,
      firstAttemptSuccess: true,
      hardwareHasNfc: true,
      chipMaskedId: '079***8912',
      livenessPassed: true,
      livenessConfidence: 0.99,
      passiveAuthVerified: true,
      vendorProvider: request.vendorProvider,
      completedAtEpochMs: DateTime.utc(2026, 12, 13, 10).millisecondsSinceEpoch,
    );
  }
}

DrivoApiClient _createOfflineApiClient() {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://offline-e2e.drivo.test/v1',
      connectTimeout: const Duration(milliseconds: 50),
      receiveTimeout: const Duration(milliseconds: 50),
    ),
  )..httpClientAdapter = const _OfflineE2eHttpAdapter();

  return DrivoApiClient(
    config: const DrivoApiConfig(
      baseUrl: 'https://offline-e2e.drivo.test/v1',
      connectTimeout: Duration(milliseconds: 50),
      receiveTimeout: Duration(milliseconds: 50),
    ),
    dio: dio,
  );
}

/// Bộ kịch bản Patrol E2E Phase 1 MVP dùng chung cho cả CI headless (`flutter test`)
/// và thiết bị thật / giả lập (`integration_test/mvp_e2e_test.dart`).
void registerMvpPatrolE2eTests() {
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
    'Phase 1 MVP E2E: OTP -> Consent -> eKYC -> Search -> Book -> Sandbox IPN -> Sign Contract -> Check-in 16+ pt Offline -> Check-out -> Blind Review',
    ($) async {
      // Đăng ký mock EventChannel cho app_links trong môi trường widget test headless.
      const appLinksEventChannel = MethodChannel(
        'com.llfbandit.app_links/events',
      );
      $.tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        appLinksEventChannel,
        (call) async => null,
      );
      addTearDown(() {
        $.tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          appLinksEventChannel,
          null,
        );
      });

      final offlineApiClient = _createOfflineApiClient();
      final memoryStore = InMemoryHandoverLocalStore();
      final container = ProviderContainer(
        overrides: [
          appEnvProvider.overrideWithValue(devEnv),
          authTokenStoreProvider.overrideWithValue(InMemoryAuthTokenStore()),
          drivoApiClientProvider.overrideWithValue(offlineApiClient),
          ekycRepositoryProvider.overrideWithValue(
            EkycRepositoryImpl(
              apiClient: offlineApiClient,
              ekycPlugin: _SandboxDrivoEkyc(),
            ),
          ),
          handoverLocalStoreProvider.overrideWithValue(memoryStore),
          calendarLocalStoreProvider.overrideWithValue(memoryStore),
          chatOutboxStoreProvider.overrideWithValue(memoryStore),
        ],
      );
      addTearDown(container.dispose);

      // Bắt đầu từ trạng thái chưa đăng nhập để kiểm chứng trọn vẹn guard OTP + Đồng ý tách lớp.
      container.read(sessionProvider.notifier).signOut();

      // Cố định khung hình điện thoại gọn gàng để mọi thao tác cuộn/nhấn tất định.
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

      // 1. OTP LOGIN (GoRouter tự chuyển từ /r/explore -> /auth/login khi chưa đăng nhập)
      expect($(const Key('auth_phone_input')), findsOneWidget);
      expect($(const Key('auth_zalo_btn')), findsOneWidget);
      expect($(const Key('auth_google_btn')), findsOneWidget);
      await $(const Key('auth_phone_input')).enterText('0909123456');
      await $(const Key('auth_otp_mode_btn')).tap();
      await $.pumpAndSettle();

      await $(const Key('auth_send_otp_btn')).tap();
      await $.pumpAndSettle();

      expect($(const Key('auth_otp_pinput')), findsOneWidget);
      await $(const Key('auth_otp_box_0')).scrollTo().enterText('123456');
      await $.pumpAndSettle();

      if ($(const Key('auth_verify_otp_btn')).exists) {
        await $(const Key('auth_verify_otp_btn')).scrollTo().tap();
        await $.pumpAndSettle();
      }

      final sessionAfterOtp = container.read(sessionProvider);
      final authState = container.read(authNotifierProvider);
      expect(
        sessionAfterOtp.isAuthenticated,
        isTrue,
        reason:
            'OTP did not authenticate! route=${container.read(appRouterProvider).routerDelegate.currentConfiguration.uri} '
            'err=${authState.errorMessage} challenge=${authState.challenge?.challengeId} loading=${authState.isLoading}',
      );

      // 2. GRANULAR CONSENT (4 công tắc độc lập, Marketing mặc định TẮT)
      expect($(const Key('consent_switch_basic')), findsOneWidget);
      final marketingSwitch = $.tester.widget<SwitchListTile>(
        find.byKey(const Key('consent_switch_marketing')),
      );
      expect(marketingSwitch.value, isFalse);

      await $(const Key('consent_switch_basic')).tap();
      await $(const Key('consent_switch_biometric')).tap();
      await $(const Key('consent_submit_btn')).scrollTo().tap();
      await $.pumpAndSettle();

      // Đã vào Shell Khách thuê (/r/explore — RenterHomeScreen 5 tab)
      expect(find.text('Bạn muốn đi đâu hôm nay?'), findsOneWidget);

      // 3. SANDBOX eKYC NFC + GPLX OCR (xóa ảnh tạm khỏi RAM)
      await $('Cá nhân').tap();
      await $.pumpAndSettle();
      await $(const Key('profile_open_ekyc_btn')).tap();
      await $.pumpAndSettle();

      await $(const Key('ekyc_start_btn')).tap();
      await $.pumpAndSettle();
      expect($(const Key('ekyc_result_text')), findsOneWidget);

      await $(const Key('ekyc_submit_license_btn')).scrollTo().tap();
      await $.pumpAndSettle();
      expect(find.textContaining('Đã xóa'), findsOneWidget);

      // Quay về /r/explore
      final router = container.read(appRouterProvider);
      router.go('/r/explore');
      await $.pumpAndSettle();

      // 4. SEARCH & FILTER -> VEHICLE DETAIL (BR-01, BR-03, BR-04) -> CREATE BOOKING
      await $.tester.ensureVisible(find.byKey(const Key('quick_filter_ev')));
      await $.pumpAndSettle();
      await $(const Key('quick_filter_ev')).tap();
      await $.pumpAndSettle();
      await $(const Key('vehicle_card_veh_hcmc_vf6_01')).scrollTo().tap();
      await $.pumpAndSettle();

      expect(find.text('#DRIVO-VF6'), findsOneWidget);
      await $(const Key('vehicle_insurance_info_btn')).scrollTo().tap();
      await $.pumpAndSettle();
      expect($(const Key('insurance_exclusions_sheet_title')), findsOneWidget);
      await $(const Key('insurance_exclusions_close_btn')).tap();
      await $.pumpAndSettle();

      await $(const Key('vehicle_book_now_btn')).tap();
      await $.pumpAndSettle();

      await $(const Key('booking_accept_exclusions_checkbox')).scrollTo();
      final bookingCheck = $.tester.widget<CheckboxListTile>(
        find.byKey(const Key('booking_accept_exclusions_checkbox')),
      );
      if (bookingCheck.value != true) {
        await $(const Key('booking_accept_exclusions_checkbox')).tap();
      }
      await $(const Key('booking_create_submit_btn')).scrollTo().tap();
      await $.pumpAndSettle();

      // 5. SANDBOX TGTT PAYMENT (Return Deep Link ≠ CONFIRMED; chỉ IPN mới chốt)
      await $(const Key('payment_create_step1_button')).scrollTo().tap();
      await $.pumpAndSettle();
      await $(const Key('payment_vietqr_card')).scrollTo();
      expect($(const Key('payment_vietqr_card')), findsOneWidget);

      // Return Deep Link tuyệt đối KHÔNG xác nhận đơn.
      await $(const Key('payment_sim_deeplink_button')).scrollTo().tap();
      await $.pumpAndSettle();
      expect(find.textContaining('Đang chờ IPN / WebSocket'), findsOneWidget);

      // Kích hoạt Sandbox IPN Nhịp 1 -> xác nhận máy chủ.
      await $(const Key('payment_trigger_sandbox_ipn_button')).scrollTo().tap();
      await $.pumpAndSettle();
      expect(find.textContaining('Đã xác nhận IPN hợp lệ'), findsOneWidget);

      final currentPath = router.routerDelegate.currentConfiguration.uri.path;
      final segments = currentPath.split('/');
      final bookingId = segments.length >= 3 ? segments[2] : 'bk_e2e_001';

      // 6. KÝ HỢP ĐỒNG ĐIỆN TỬ BẰNG OTP (Luật GDĐT 2023)
      unawaited(router.push('/trips/$bookingId/contract'));
      await $.pumpAndSettle();
      expect($(const Key('contract_otp_sign_card')), findsOneWidget);
      await $.tester.enterText(
        find.byKey(const Key('contract_otp_field')),
        '654321',
      );
      await $(const Key('contract_sign_button')).scrollTo().tap();
      await $.pumpAndSettle();
      expect($(const Key('contract_ca_hash_text')), findsOneWidget);

      // 7. CHECK-IN 16+ ĐIỂM CHẾ ĐỘ MẤT SÓNG TẦNG HẦM (DRIFT OFFLINE -> AUTO SYNC WORM)
      unawaited(router.push('/trips/$bookingId/check-in'));
      await $.pumpAndSettle();
      expect($(const Key('handover_camera_only_notice')), findsOneWidget);

      // Bật chế độ mất sóng tầng hầm
      await $(const Key('handover_basement_offline_switch')).tap();
      await $.pumpAndSettle();

      // Face-check khớp eKYC
      await $(const Key('checkin_verify_face_button')).scrollTo().tap();
      await $.pumpAndSettle();

      // Chụp đủ 16 điểm bắt buộc (chạy Isolate.run watermark + SHA-256 + lưu nháp Drift offline).
      final checkInKey = (
        bookingId: bookingId,
        handoverType: HandoverType.checkIn,
        activeRole: UserRole.renter,
      );
      final checkInNotifier = container.read(
        handoverControllerProvider(checkInKey).notifier,
      );
      await $.tester.runAsync(() async {
        for (final point in HandoverCheckpoint.required16Points) {
          await checkInNotifier.capturePoint(checkpointCode: point.code);
        }
      });
      await $.pumpAndSettle();
      expect(
        container
            .read(handoverControllerProvider(checkInKey))
            .capturedUniquePointCount,
        equals(16),
      );
      // Xác minh khi bật chế độ tầng hầm, các ảnh lưu nháp offline chưa tự đẩy lên WORM.
      expect(
        container
            .read(handoverControllerProvider(checkInKey))
            .uploadedWormCount,
        equals(0),
      );

      // Có sóng trở lại -> tắt chế độ tầng hầm và đồng bộ hàng đợi WORM lên 16/16.
      await $.tester.runAsync(() async {
        await checkInNotifier.setBasementOfflineMode(false);
        await checkInNotifier.syncPendingUploads();
      });
      await $.pumpAndSettle();
      expect(
        container
            .read(handoverControllerProvider(checkInKey))
            .uploadedWormCount,
        equals(16),
      );

      // Đánh dấu toàn bộ giấy tờ bàn giao & ký OTP Check-in -> IN_PROGRESS.
      for (final doc
          in container.read(handoverControllerProvider(checkInKey)).documents) {
        if (!doc.checked) {
          checkInNotifier.toggleDocumentChecked(doc.code);
        }
      }
      await $.pumpAndSettle();
      await $(const Key('checkin_otp_field'))
          .scrollTo(step: 400)
          .enterText('123456');
      await $(const Key('checkin_submit_button')).scrollTo(step: 400).tap();
      await $.pumpAndSettle();
      expect(
        container.read(handoverControllerProvider(checkInKey)).bookingStatusApi,
        equals('IN_PROGRESS'),
      );

      // 8. CHECK-OUT ĐỐI CHIẾU 16+ ĐIỂM & QUYẾT TOÁN PHỤ PHÍ CÓ TRẦN / HOÀN CỌC
      unawaited(router.push('/trips/$bookingId/check-out'));
      await $.pumpAndSettle();
      final checkOutKey = (
        bookingId: bookingId,
        handoverType: HandoverType.checkOut,
        activeRole: UserRole.renter,
      );
      final checkOutNotifier = container.read(
        handoverControllerProvider(checkOutKey).notifier,
      );
      await $.tester.runAsync(() async {
        for (final point in HandoverCheckpoint.required16Points) {
          await checkOutNotifier.capturePoint(checkpointCode: point.code);
        }
      });
      await $.pumpAndSettle();

      await $(const Key('checkout_otp_field'))
          .scrollTo(step: 400)
          .enterText('123456');
      await $(const Key('checkout_submit_button')).scrollTo(step: 400).tap();
      await $.pumpAndSettle();
      expect(
        container
            .read(handoverControllerProvider(checkOutKey))
            .bookingStatusApi,
        equals('SETTLEMENT_WINDOW_24H'),
      );

      // 9. ĐÁNH GIÁ 2 CHIỀU ẨN ĐỒNG THỜI 7 NGÀY (BR-10 · KHÔNG TỰ CHẤM 5 SAO)
      unawaited(router.push('/trips/$bookingId/review'));
      await $.pumpAndSettle();
      await $(const Key('review_star_5')).scrollTo().tap();
      await $(const Key('review_comment_field'))
          .scrollTo()
          .enterText('Xe sạch, bàn giao đúng giờ, quy trình minh bạch.');
      await $(const Key('review_submit_button')).scrollTo().tap();
      await $.pumpAndSettle();

      expect(find.textContaining('Đánh giá bạn đã nộp: 5 ★'), findsOneWidget);
      expect(find.textContaining('quy tắc BR-10'), findsOneWidget);
    },
  );
}

void main() {
  registerMvpPatrolE2eTests();
}
