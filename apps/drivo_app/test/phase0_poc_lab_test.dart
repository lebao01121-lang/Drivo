import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/app/app.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/app/router/app_router.dart';
import 'package:drivo_app/core/config/system_config_provider.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/storage/drivo_local_database.dart';
import 'package:drivo_app/features/dev_poc_lab/poc1_ekyc/ekyc_poc_models.dart';
import 'package:drivo_app/features/dev_poc_lab/poc1_ekyc/poc1_ekyc_tab.dart';
import 'package:drivo_app/features/dev_poc_lab/poc2_map/map_adapter.dart';
import 'package:drivo_app/features/dev_poc_lab/poc2_map/viewport_search_debouncer.dart';
import 'package:drivo_app/features/dev_poc_lab/poc3_handover/handover_checkpoints.dart';
import 'package:drivo_app/features/dev_poc_lab/poc3_handover/handover_gps_service.dart';
import 'package:drivo_app/features/dev_poc_lab/poc3_handover/handover_upload_manager.dart';
import 'package:drivo_app/features/dev_poc_lab/poc3_handover/isolate_watermark_pipeline.dart';
import 'package:drivo_app/features/dev_poc_lab/poc4_payment/payment_poc_controller.dart';
import 'package:drivo_app/features/dev_poc_lab/poc4_payment/poc4_payment_tab.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final class _OfflineDioAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Offline sandbox test',
    );
  }

  @override
  void close({bool force = false}) {}
}

final class _FakeSecureScreen extends DrivoSecureScreen {
  final List<bool> toggledStates = <bool>[];

  @override
  Future<void> enable() => setSecureModeEnabled(true);

  @override
  Future<void> disable() => setSecureModeEnabled(false);

  @override
  Future<void> setSecureModeEnabled(bool enabled) async {
    toggledStates.add(enabled);
  }

  @override
  Stream<SecureScreenEvent> watchEvents() =>
      const Stream<SecureScreenEvent>.empty();
}

DrivoApiClient _offlineClient() {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3001/v1'))
    ..httpClientAdapter = _OfflineDioAdapter();
  return DrivoApiClient(
    config: const DrivoApiConfig(baseUrl: 'http://localhost:3001/v1'),
    dio: dio,
    enableLogging: false,
  );
}

void main() {
  const devEnv = AppEnv(
    environment: AppEnvironment.dev,
    appName: 'Drivo DEV',
    apiBaseUrl: 'https://api-dev.drivo.vn/v1',
    wsUrl: 'wss://ws-dev.drivo.vn/v1',
    mapStyleUrl: 'https://maps-dev.drivo.vn/style.json',
    supportHotline: '1900-0000-00',
    enableDebugBanner: false,
  );

  const stagingEnv = AppEnv(
    environment: AppEnvironment.staging,
    appName: 'Drivo STG',
    apiBaseUrl: 'https://api-stg.drivo.vn/v1',
    wsUrl: 'wss://ws-stg.drivo.vn/v1',
    mapStyleUrl: 'https://maps-stg.drivo.vn/style.json',
    supportHotline: '1900-0000-00',
    enableDebugBanner: false,
  );

  const prodEnv = AppEnv(
    environment: AppEnvironment.prod,
    appName: 'Drivo',
    apiBaseUrl: 'https://api.drivo.vn/v1',
    wsUrl: 'wss://ws.drivo.vn/v1',
    mapStyleUrl: 'https://maps.drivo.vn/style.json',
    supportHotline: '1900-0000-00',
    enableDebugBanner: false,
  );

  group('Phase 0 Env Gating & Dynamic SystemConfig', () {
    testWidgets('hiển thị Phase 0 PoC Lab ở môi trường dev và ẩn ở staging', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appEnvProvider.overrideWithValue(devEnv),
            drivoApiClientProvider.overrideWithValue(_offlineClient()),
          ],
          child: const DrivoApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dev_poc_lab_banner')), findsOneWidget);
      expect(find.byKey(const Key('open_poc_lab_button')), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appEnvProvider.overrideWithValue(stagingEnv),
            drivoApiClientProvider.overrideWithValue(_offlineClient()),
          ],
          child: const DrivoApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('dev_poc_lab_banner')), findsNothing);
    });

    testWidgets(
      'ẩn hoàn toàn Phase 0 PoC Lab ở môi trường prod & chặn route /dev/poc-lab',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            appEnvProvider.overrideWithValue(prodEnv),
            drivoApiClientProvider.overrideWithValue(_offlineClient()),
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

        expect(find.byKey(const Key('dev_poc_lab_banner')), findsNothing);
        expect(find.byKey(const Key('open_poc_lab_button')), findsNothing);

        // Thử điều hướng trực tiếp tới /dev/poc-lab ở prod -> bị redirect về /r/explore.
        container.read(appRouterProvider).go('/dev/poc-lab');
        await tester.pumpAndSettle();
        expect(find.text('Phase 0 PoC Lab (DEV)'), findsNothing);
        expect(find.text('Bạn muốn đi đâu hôm nay?'), findsOneWidget);
      },
    );

    test('đọc động tham số tiền/thuế/TTL từ PublicSystemConfigResponseDto', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final customServerDto = PublicSystemConfigResponseDto.fromJson(
        <String, Object?>{
          'version': '2026.12.custom',
          'updatedAt': '2026-12-13T10:00:00Z',
          'configs': <String, Object?>{
            'tax.self_drive.total_rate': 0.07,
            'pricing.renter_service_fee_rate': 0.08,
            'payment.booking_deposit_rate': 0.35,
            'ttl.booking_hold_minutes': 20,
            'map.p2p_privacy_blur_radius_meters': 650,
            'ev.kwh_rate_vnd': 4100,
          },
        },
      );

      container
          .read(systemConfigProvider.notifier)
          .applyRemoteDto(customServerDto);

      final cfg = container.read(systemConfigProvider);
      expect(cfg.source, SystemConfigSource.liveBackend);
      expect(cfg.taxRateTotal, 0.07);
      expect(cfg.renterServiceFeeRate, 0.08);
      expect(cfg.bookingDepositRate, 0.35);
      expect(cfg.bookingHoldTtlMinutes, 20);
      expect(cfg.p2pPrivacyBlurRadiusMeters, 650);
      expect(cfg.evKwhRateVnd, 4100);
    });
  });

  group('PoC 1 — eKYC NFC CCCD Metrics, Antenna Guides & Fallback', () {
    test(
      'theo dõi tỷ lệ đọc NFC lần đầu lũy kế so với ngưỡng mục tiêu 85%',
      () {
        var metrics = const EkycFirstAttemptMetrics(
          totalSessions: 0,
          firstAttemptSuccessCount: 0,
          targetRate: 0.85,
        );
        expect(metrics.meetsTarget, isFalse);

        for (var i = 0; i < 6; i++) {
          metrics = metrics.recordSession(firstAttemptSuccess: true);
        }
        metrics = metrics.recordSession(firstAttemptSuccess: false);

        expect(metrics.totalSessions, 7);
        expect(metrics.firstAttemptSuccessCount, 6);
        expect(metrics.firstAttemptSuccessRate, greaterThanOrEqualTo(0.85));
        expect(metrics.meetsTarget, isTrue);

        metrics = metrics.recordSession(firstAttemptSuccess: false);
        expect(metrics.totalSessions, 8);
        expect(metrics.firstAttemptSuccessRate, 0.75);
        expect(metrics.meetsTarget, isFalse);
      },
    );

    testWidgets(
      'bật drivo_secure_screen khi vào PoC 1, tắt khi rời và mở luồng dự phòng khi không có NFC',
      (tester) async {
        final fakeSecure = _FakeSecureScreen();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appEnvProvider.overrideWithValue(devEnv),
              drivoApiClientProvider.overrideWithValue(_offlineClient()),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: Poc1EkycTab(
                  secureScreen: fakeSecure,
                  initialHardwareHasNfc: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(fakeSecure.toggledStates, contains(true));
        expect(find.text('Samsung'), findsOneWidget);
        expect(find.text('iPhone'), findsOneWidget);

        await tester.tap(find.byKey(const Key('poc1_brand_iphone')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Cạnh đỉnh trên cùng'), findsOneWidget);

        // Chuyển giả lập máy không có NFC -> hiển thị luồng xác minh tại điểm giao nhận.
        await tester.tap(find.byKey(const Key('poc1_no_nfc_toggle')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('poc1_fallback_card')), findsOneWidget);
        expect(find.text(NfcAntennaGuide.noNfcFallbackTitleVi), findsOneWidget);

        // Unmount widget -> xác nhận tắt FLAG_SECURE.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        expect(fakeSecure.toggledStates.last, isFalse);
      },
    );
  });

  group('PoC 2 — Map 2,000 All-in Pins, Spatial Clustering & Debounce/CancelToken', () {
    test('sinh đúng 2.000 xe TP.HCM, gom cụm ở zoom thấp và tách pin lẻ ở zoom cao', () {
      final vehicles = VietmapSpatialClusterEngine.generateHcmcVehicles(
        count: 2000,
        renterServiceFeeRate: 0.06,
      );
      expect(vehicles, hasLength(2000));
      for (final v in vehicles) {
        expect(v.latitude, inInclusiveRange(10.5, 11.1));
        expect(v.longitude, inInclusiveRange(106.4, 107.0));
        expect(v.dailyAllInVnd, greaterThan(0));
      }

      const engine = VietmapSpatialClusterEngine(
        styleUrl: 'https://maps-dev.drivo.vn/style.json',
      );
      final lowZoomNodes = engine.clusterForViewport(
        vehicles: vehicles,
        viewport: MapCameraViewport.hcmcDefault(zoom: 11.2),
      );
      expect(lowZoomNodes, isNotEmpty);
      expect(lowZoomNodes.length, lessThan(200));
      expect(lowZoomNodes.any((n) => n.isCluster), isTrue);

      final highZoomNodes = engine.clusterForViewport(
        vehicles: vehicles,
        viewport: MapCameraViewport.hcmcDefault(zoom: 15.0),
      );
      expect(highZoomNodes, isNotEmpty);
      expect(highZoomNodes.every((n) => !n.isCluster), isTrue);
    });

    test(
      'debounce 350ms onCameraIdle và hủy Dio CancelToken của khung nhìn cũ',
      () async {
        final capturedTokens = <CancelToken>[];
        final completers = <Completer<int>>[];

        final debouncer = ViewportSearchDebouncer(
          debounceDuration: const Duration(milliseconds: 80),
          executor: (viewport, cancelToken) {
            capturedTokens.add(cancelToken);
            final completer = Completer<int>();
            completers.add(completer);
            return completer.future;
          },
        );
        addTearDown(debouncer.dispose);

        // 3 lần pan liên tiếp trong cửa sổ debounce -> chỉ phát đúng 1 request.
        debouncer.onCameraIdle(MapCameraViewport.hcmcDefault(zoom: 12.0));
        debouncer.onCameraIdle(MapCameraViewport.hcmcDefault(zoom: 12.4));
        debouncer.onCameraIdle(MapCameraViewport.hcmcDefault(zoom: 12.8));

        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(debouncer.dispatchedRequests, 1);
        expect(capturedTokens, hasLength(1));
        expect(capturedTokens.first.isCancelled, isFalse);

        // Camera di chuyển tiếp khi request 1 chưa xong -> hủy CancelToken cũ!
        debouncer.onCameraIdle(MapCameraViewport.hcmcDefault(zoom: 14.2));
        expect(capturedTokens.first.isCancelled, isTrue);
        expect(debouncer.cancelledRequests, 1);

        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(debouncer.dispatchedRequests, 2);
        completers.last.complete(42);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(debouncer.completedRequests, 1);
        expect(debouncer.lastResultCount, 42);
      },
    );
  });

  group(
    'PoC 3 — 16+ Point Handover, Isolate Watermark, SHA-256 & Offline Queue',
    () {
      test(
        'danh mục bàn giao đủ 16 điểm duy nhất và khóa bộ chọn thư viện ảnh',
        () {
          expect(HandoverCheckpointSpec.required16Points, hasLength(16));
          expect(HandoverCheckpointSpec.galleryPickerAllowed, isFalse);
          final uniqueCodes = HandoverCheckpointSpec.required16Points
              .map((e) => e.code)
              .toSet();
          expect(uniqueCodes, hasLength(16));
        },
      );

      test('Isolate.run resize cạnh dài <= 2048px, đóng watermark MOCK GPS và tính SHA-256 khớp byte', () async {
        final rawBytes =
            await IsolateWatermarkPipeline.generateSyntheticCameraFrame(
              checkpointCode: 'FRONT',
              width: 2400,
              height: 1600,
            );

        final output = await IsolateWatermarkPipeline.processInBackground(
          WatermarkJobInput(
            sourceBytes: rawBytes,
            bookingId: 'bk_poc3_test',
            checkpointCode: 'FRONT',
            serverAdjustedUtc: DateTime.utc(2026, 12, 13, 3, 15, 0),
            latitude: 10.77689,
            longitude: 106.70090,
            isMockedGps: true,
          ),
        );

        expect(output.width, lessThanOrEqualTo(2048));
        expect(output.height, lessThanOrEqualTo(2048));
        expect(output.width, 2048);
        expect(output.sha256Hash, hasLength(64));
        expect(
          output.sha256Hash,
          sha256.convert(output.watermarkedJpegBytes).toString(),
        );
        expect(output.watermarkTextLine2, contains('MOCK GPS DETECTED'));
        expect(output.watermarkTextLine1, contains('bk_poc3_test'));
      });

      test('lưu nháp hàng đợi khi mất sóng tầng hầm và tự nối lại upload khi có mạng', () async {
        final store = InMemoryHandoverLocalStore();
        final manager = HandoverEvidenceManager(
          store: store,
          apiClient: _offlineClient(),
          persistFileWriter: (fileName, _) async => 'memory://$fileName',
        );

        final frameBytes =
            await IsolateWatermarkPipeline.generateSyntheticCameraFrame(
              checkpointCode: 'REAR',
              width: 800,
              height: 600,
            );

        // Chụp khi đang mất sóng tầng hầm -> trạng thái PAUSED_OFFLINE.
        final draft = await manager.captureAndQueueEvidence(
          bookingId: 'bk_basement_01',
          checkpointCode: 'REAR',
          rawCameraBytes: frameBytes,
          gps: const HandoverGpsReading(
            latitude: 10.77689,
            longitude: 106.70090,
            isMocked: false,
            sourceLabel: 'Test GPS',
          ),
          serverAdjustedUtc: DateTime.utc(2026, 12, 13, 4, 0, 0),
          isBasementOfflineMode: true,
        );

        expect(draft.uploadStatus, EvidenceUploadStatus.pausedOffline);
        final queuedOffline = await store.listUploadQueue('bk_basement_01');
        expect(queuedOffline, hasLength(1));
        expect(queuedOffline.first.status, EvidenceUploadStatus.pausedOffline);

        // Mạng quay trở lại -> auto-resume lên trạng thái UPLOADED_WORM 100%.
        final uploadedCount = await manager.resumePendingUploads(
          bookingId: 'bk_basement_01',
          isBasementOfflineMode: false,
        );
        expect(uploadedCount, 1);

        final draftsAfter = await store.listDrafts('bk_basement_01');
        expect(
          draftsAfter.first.uploadStatus,
          EvidenceUploadStatus.uploadedWorm,
        );
        expect(draftsAfter.first.remoteMediaId, isNotNull);

        final queueAfter = await store.listUploadQueue('bk_basement_01');
        expect(queueAfter.first.status, EvidenceUploadStatus.uploadedWorm);
        expect(queueAfter.first.progress, 1.0);
      });
    },
  );

  group('PoC 4 — Sandbox TGTT Payment State Machine (Return URL ≠ CONFIRMED)', () {
    test('Deep Link quay về tuyệt đối không chốt CONFIRMED; chỉ IPN xác thực HMAC mới chốt', () async {
      final machine = PaymentPocMachine(apiClient: _offlineClient());
      final config = SystemConfigState(
        dto: SystemConfigRepository.parseOfflineSandboxPreview(),
        source: SystemConfigSource.offlineSandboxPreview,
        serverTimeOffset: Duration.zero,
      );

      // 1. Tạo đơn PENDING_PAYMENT + VietQR
      final created = await machine.createTestBookingAndIntent(
        config: config,
        sampleVehicleDailyRateVnd: 900000,
      );
      expect(created.bookingStatus, BookingStatus.pendingPayment);
      expect(created.paymentIntent, isNotNull);
      expect(created.paymentIntent!.vietQrPayload, isNotEmpty);

      // 2. Quay về qua Deep Link drivo://payment/return?orderId=...
      final afterReturnLink = machine.handleReturnDeepLink(
        created,
        Uri.parse(created.paymentIntent!.returnDeepLink),
      );
      expect(
        afterReturnLink.stage,
        PaymentPocUiStage.returnedViaDeepLinkAwaitingIpn,
      );
      expect(
        afterReturnLink.statusBanner,
        'Đang chờ xác nhận đối soát từ TGTT',
      );
      // BẤT BIẾN CỐT LÕI: Return Deep Link KHÔNG BAO GIỜ chuyển sang CONFIRMED!
      expect(afterReturnLink.bookingStatus, BookingStatus.pendingPayment);
      expect(afterReturnLink.ledgerJournalId, isNull);

      // 3. Kích hoạt IPN Server-to-Server có ký HMAC -> CONFIRMED + Sổ cái kép cân bằng!
      final afterIpn = await machine.triggerVerifiedServerIpn(afterReturnLink);
      expect(afterIpn.bookingStatus, BookingStatus.confirmed);
      expect(afterIpn.stage, PaymentPocUiStage.confirmedViaVerifiedIpn);
      expect(afterIpn.ledgerJournalId, isNotNull);
      expect(afterIpn.isLedgerBalanced, isTrue);

      // 4. Kiểm tra parser WebSocket realtime event.
      final wsEvent = jsonEncode(<String, Object?>{
        'bookingId': created.bookingId,
        'bookingStatus': 'CONFIRMED',
        'ledgerJournalId': 'jrn_ws_999',
      });
      final fromWs = machine.handleWebSocketPayload(afterReturnLink, wsEvent);
      expect(fromWs, isNotNull);
      expect(fromWs!.bookingStatus, BookingStatus.confirmed);
      expect(fromWs.ledgerJournalId, 'jrn_ws_999');
    });

    testWidgets(
      'luồng UI PoC 4: bật secure screen, Deep Link giữ PENDING_PAYMENT, IPN mới chốt CONFIRMED',
      (tester) async {
        final fakeSecure = _FakeSecureScreen();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appEnvProvider.overrideWithValue(devEnv),
              drivoApiClientProvider.overrideWithValue(_offlineClient()),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: Poc4PaymentTab(
                  secureScreen: fakeSecure,
                  enablePlatformStreams: false,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(fakeSecure.toggledStates, contains(true));

        await tester.tap(find.byKey(const Key('poc4_create_booking_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Trạng thái: PENDING_PAYMENT'), findsOneWidget);

        await tester.tap(find.byKey(const Key('poc4_simulate_deeplink_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Đang chờ xác nhận đối soát từ TGTT'), findsOneWidget);
        expect(find.text('Trạng thái: PENDING_PAYMENT'), findsOneWidget);
        expect(find.text('Trạng thái: CONFIRMED'), findsNothing);

        await tester.tap(find.byKey(const Key('poc4_trigger_ipn_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Trạng thái: CONFIRMED'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Cân bằng Debit = Credit'),
          200,
        );
        expect(find.text('Cân bằng Debit = Credit'), findsOneWidget);
      },
    );
  });
}
