import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/storage/drivo_local_database.dart';
import 'package:drivo_app/core/storage/handover_store_provider.dart';
import 'package:drivo_app/features/handover/application/handover_controller.dart';
import 'package:drivo_app/features/handover/data/datasources/isolate_image_watermark_processor.dart';
import 'package:drivo_app/features/handover/domain/entities/handover_entities.dart';
import 'package:drivo_app/features/handover/domain/usecases/handover_usecases.dart';
import 'package:drivo_app/features/handover/presentation/handover_check_in_screen.dart';
import 'package:drivo_app/features/handover/presentation/handover_check_out_screen.dart';
import 'package:drivo_app/features/handover/presentation/handover_report_card.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  const surchargeConfig = CheckoutSurchargeConfig(
    freeLateMinutes: 30,
    fullDayLateThresholdHours: 5,
    hourlyLateRate: Money.vnd(150000),
    dailyBaseRate: Money.vnd(900000),
    kmLimitPerDay: 350,
    overKmRate: Money.vnd(5000),
    maxCleaningFee: Money.vnd(500000),
    fuelMissingUnitPricePerTenth: Money.vnd(125000),
    evSocTolerancePercent: 3,
    evKwhUnitPrice: Money.vnd(3858),
    fineHold30d: Money.vnd(2000000),
    minShortVideoSeconds: 30,
    maxShortVideoSeconds: 60,
  );

  group('HandoverCompletenessValidator & CheckoutSettlementCalculator (BR-03, BR-06, BR-13)', () {
    const validator = HandoverCompletenessValidator();
    const settlementCalc = CheckoutSettlementCalculator();

    List<HandoverPhotoEvidence> build16Photos(HandoverType type) {
      final now = DateTime.utc(2026, 12, 13, 8);
      return HandoverCheckpoint.required16Points
          .map(
            (cp) => HandoverPhotoEvidence(
              draftId: 'd_${cp.code}',
              bookingId: 'bk_ho_1',
              handoverType: type,
              checkpointCode: cp.code,
              localFilePath: 'memory://${cp.code}.jpg',
              sha256Hash: 'a' * 64,
              capturedAtUtc: now,
              serverAdjustedUtc: now,
              isMockedGps: false,
              watermarkDurationMs: 42,
              width: 2048,
              height: 1365,
              fileSizeBytes: 120000,
              uploadState: HandoverUploadState.uploadedWorm,
            ),
          )
          .toList(growable: false);
    }

    test('enforces camera-only gallery block, READY_FOR_HANDOVER gate, Face-check, 16 pts & docs', () {
      expect(HandoverCheckpoint.gallerySelectionAllowed, isFalse);
      expect(HandoverCheckpoint.required16Points.length, equals(16));

      final fullDocs = HandoverDocumentItem.defaultChecklist
          .map((d) => d.copyWith(checked: true))
          .toList(growable: false);
      final faceOk = FaceCheckVerification(
        qrTripCode: 'QR-1',
        matched: true,
        livenessScore: 0.97,
        verifiedAtUtc: DateTime.utc(2026, 12, 13, 8),
      );
      final photos = build16Photos(HandoverType.checkIn);

      // Blocked when not READY_FOR_HANDOVER
      expect(
        validator
            .validateCheckInSubmission(
              bookingStatusApi: 'CONFIRMED',
              faceCheck: faceOk,
              photos: photos,
              documents: fullDocs,
              odoKm: 10000,
              otpCode: '123456',
            )
            .isFailure,
        isTrue,
      );

      // Blocked when missing Face-check or points or OTP
      expect(
        validator
            .validateCheckInSubmission(
              bookingStatusApi: 'READY_FOR_HANDOVER',
              faceCheck: null,
              photos: photos,
              documents: fullDocs,
              odoKm: 10000,
              otpCode: '123456',
            )
            .isFailure,
        isTrue,
      );
      expect(
        validator
            .validateCheckInSubmission(
              bookingStatusApi: 'READY_FOR_HANDOVER',
              faceCheck: faceOk,
              photos: photos.take(15).toList(),
              documents: fullDocs,
              odoKm: 10000,
              otpCode: '123456',
            )
            .isFailure,
        isTrue,
      );

      // Valid Check-in
      expect(
        validator
            .validateCheckInSubmission(
              bookingStatusApi: 'READY_FOR_HANDOVER',
              faceCheck: faceOk,
              photos: photos,
              documents: fullDocs,
              odoKm: 10000,
              otpCode: '123456',
            )
            .isSuccess,
        isTrue,
      );

      // Sprint 8 short video duration check (30..60s)
      expect(
        validator
            .validateShortVideoDuration(
              durationSeconds: 15,
              minSeconds: 30,
              maxSeconds: 60,
            )
            .isFailure,
        isTrue,
      );
      expect(
        validator
            .validateShortVideoDuration(
              durationSeconds: 45,
              minSeconds: 30,
              maxSeconds: 60,
            )
            .isSuccess,
        isTrue,
      );
    });

    test('CheckoutSettlementCalculator computes BR-03 surcharges, EV ΔSoC & Deposit_Refund_Now', () {
      final scheduled = DateTime.utc(2026, 12, 13, 10);

      // 3 days (1050 km allowance), actual 1100 km -> 50 km * 5000 = 250,000
      // Late 2h -> 2 * 150,000 = 300,000
      // EV 85% -> 70% on 87.7 kWh -> 50,752 VND
      // Cleaning requested 800,000 -> capped at 500,000
      // ETC 120,000
      // Total_Surcharge = 1,220,752; Deposit = 15,000,000; Fine_Hold_30d = 2,000,000
      // Deposit_Refund_Now = 15,000,000 - 1,220,752 - 2,000,000 = 11,779,248
      final res = settlementCalc.calculate(
        CheckoutSettlementInput(
          bookingId: 'bk_co_1',
          rentalDays: 3,
          scheduledReturnAtUtc: scheduled,
          actualReturnAtUtc: scheduled.add(const Duration(hours: 2)),
          checkInOdoKm: 20000,
          checkOutOdoKm: 21100,
          isElectricVehicle: true,
          evBatteryCapacityKwh: 87.7,
          checkInEvSocPercent: 85,
          checkOutEvSocPercent: 70,
          depositGuarantee: const Money.vnd(15000000),
          config: surchargeConfig,
          requestedCleaningFee: const Money.vnd(800000),
          etcTolls: const Money.vnd(120000),
          hasSurchargeEvidence: true,
        ),
      );
      expect(res.isSuccess, isTrue);
      final value = (res as Success<CheckoutSettlementResult>).value;
      expect(value.overKmFee, equals(const Money.vnd(250000)));
      expect(value.lateFee, equals(const Money.vnd(300000)));
      expect(value.fuelOrEvFee, equals(const Money.vnd(50752)));
      expect(value.cleaningFeeCapped, equals(const Money.vnd(500000)));
      expect(value.totalSurcharge, equals(const Money.vnd(1220752)));
      expect(value.depositRefundNow, equals(const Money.vnd(11779248)));
      expect(value.resultingBookingStatusApi, equals('SETTLEMENT_WINDOW_24H'));

      // >5h late charges full daily rate; DISPUTED freezes deposit refund (= 0)
      final disputedRes = settlementCalc.calculate(
        CheckoutSettlementInput(
          bookingId: 'bk_co_2',
          rentalDays: 1,
          scheduledReturnAtUtc: scheduled,
          actualReturnAtUtc: scheduled.add(const Duration(hours: 6)),
          checkInOdoKm: 10000,
          checkOutOdoKm: 10100,
          isElectricVehicle: false,
          checkInFuelPercent: 90,
          checkOutFuelPercent: 70,
          depositGuarantee: const Money.vnd(15000000),
          config: surchargeConfig,
          hasDispute: true,
          disputeReason: 'Phát hiện vết móp mới ở cản sau bên trái',
        ),
      );
      final disputedVal =
          (disputedRes as Success<CheckoutSettlementResult>).value;
      expect(disputedVal.lateFee, equals(const Money.vnd(900000)));
      expect(disputedVal.fuelOrEvFee, equals(const Money.vnd(250000)));
      expect(disputedVal.depositRefundNow, equals(Money.zero));
      expect(disputedVal.resultingBookingStatusApi, equals('DISPUTED'));
    });

    test('IsolateImageWatermarkProcessor resizes >2048px & computes SHA-256 off UI thread', () async {
      const processor = IsolateImageWatermarkProcessor();
      final raw = await processor.generateSyntheticCameraFrame(
        checkpointCode: 'FRONT',
        width: 2400,
        height: 1600,
      );
      final output = await processor.process(
        HandoverImageWatermarkInput(
          sourceBytes: raw,
          contractOrBookingId: 'HD-TEST-01',
          checkpointCode: 'FRONT',
          serverAdjustedUtc: DateTime.utc(2026, 12, 13, 8, 30),
          latitude: 10.77689,
          longitude: 106.70090,
          isMockedGps: true,
        ),
      );

      expect(output.width, lessThanOrEqualTo(2048));
      expect(output.height, lessThanOrEqualTo(2048));
      expect(output.sha256Hash.length, equals(64));
      expect(output.overlayLine1, contains('HD-TEST-01'));
      expect(output.overlayLine2, contains('[MOCK GPS]'));
    });
  });

  group('HandoverController (offline Drift + Sprint 8 video) & Widgets', () {
    test('captures offline basement drafts, resumes WORM upload & watermarks 45s native video', () async {
      final memoryStore = InMemoryHandoverLocalStore();
      final container = ProviderContainer(
        overrides: [
          drivoApiClientProvider.overrideWithValue(
            createOfflineTestApiClient(),
          ),
          handoverLocalStoreProvider.overrideWithValue(memoryStore),
        ],
      );
      addTearDown(container.dispose);

      const key = (
        bookingId: 'bk_ho_ctrl',
        handoverType: HandoverType.checkIn,
        activeRole: UserRole.owner,
      );
      final sub = container.listen(handoverControllerProvider(key), (_, _) {});
      addTearDown(sub.close);
      final ctrl = container.read(handoverControllerProvider(key).notifier);
      await ctrl.initialize(
        vehicleId: 'veh_1',
        dailyBaseRate: const Money.vnd(900000),
      );

      // Basement offline mode -> capture stays PAUSED_OFFLINE in Drift
      await ctrl.setBasementOfflineMode(true);
      final tinyRaw = await const IsolateImageWatermarkProcessor()
          .generateSyntheticCameraFrame(
            checkpointCode: 'FRONT',
            width: 320,
            height: 200,
          );
      final captured = await ctrl.capturePoint(
        checkpointCode: 'FRONT',
        rawCameraBytes: tinyRaw,
      );
      expect(captured, isTrue);
      expect(
        container.read(handoverControllerProvider(key)).uploadedWormCount,
        equals(0),
      );

      // Network restored -> auto-resume uploads to WORM
      await ctrl.setBasementOfflineMode(false);
      expect(
        container.read(handoverControllerProvider(key)).uploadedWormCount,
        equals(1),
      );

      // Face-check & Sprint 8 native video watermark
      expect(await ctrl.verifyQrFaceCheck('QR-BK-HO'), isTrue);
      final videoOk = await ctrl.processShortVideo(
        inputVideoPath: 'camera://walkaround.mp4',
        durationSeconds: 45,
      );
      expect(videoOk, isTrue);
      final video = container.read(handoverControllerProvider(key)).shortVideo!;
      expect(video.sha256Hash.length, equals(64));
      expect(video.durationSeconds, equals(45));

      // Capture remaining 15 checkpoints, toggle documents & submit Check-in -> IN_PROGRESS
      for (final point in HandoverCheckpoint.required16Points) {
        if (point.code == 'FRONT') {
          continue;
        }
        await ctrl.capturePoint(
          checkpointCode: point.code,
          rawCameraBytes: tinyRaw,
        );
      }
      for (final doc
          in container.read(handoverControllerProvider(key)).documents) {
        ctrl.toggleDocumentChecked(doc.code);
      }
      final stateBeforeSubmit = container.read(handoverControllerProvider(key));
      expect(stateBeforeSubmit.allRequired16PointsCaptured, isTrue);
      expect(stateBeforeSubmit.latestPhotoFor('FRONT'), isNotNull);
      expect(stateBeforeSubmit.damagesFor('FRONT_RIGHT_CORNER'), isNotEmpty);
      expect(
        stateBeforeSubmit
            .latestPhotoFor('FRONT')!
            .copyWith(retryCount: 2)
            .retryCount,
        equals(2),
      );

      // Invalid OTP rejected first, then valid 6-digit OTP transitions to IN_PROGRESS
      expect(
        await ctrl.submitCheckIn(
          odoKm: 24500,
          fuelPercent: 85,
          evSocPercent: null,
          otpCode: '123',
        ),
        isFalse,
      );
      expect(
        await ctrl.submitCheckIn(
          odoKm: 24500,
          fuelPercent: 85,
          evSocPercent: null,
          otpCode: '123456',
        ),
        isTrue,
      );
      expect(
        container
            .read(handoverControllerProvider(key))
            .submittedBookingStatusApi,
        equals('IN_PROGRESS'),
      );

      // Check-out controller: capture 16 pts, preview settlement & submitCheckOut -> SETTLEMENT_WINDOW_24H
      const outKey = (
        bookingId: 'bk_ho_ctrl',
        handoverType: HandoverType.checkOut,
        activeRole: UserRole.owner,
      );
      final outSub = container.listen(
        handoverControllerProvider(outKey),
        (_, _) {},
      );
      addTearDown(outSub.close);
      final outCtrl = container.read(
        handoverControllerProvider(outKey).notifier,
      );
      await outCtrl.initialize(
        vehicleId: 'veh_1',
        dailyBaseRate: const Money.vnd(900000),
      );
      expect(
        container
            .read(handoverControllerProvider(outKey))
            .checkInReferenceFor('FRONT'),
        isNotNull,
      );
      for (final point in HandoverCheckpoint.required16Points) {
        await outCtrl.capturePoint(
          checkpointCode: point.code,
          rawCameraBytes: tinyRaw,
        );
      }
      final cfg = container
          .read(handoverControllerProvider(outKey))
          .surchargeConfig!;
      final nowUtc = DateTime.now().toUtc();
      final checkoutInput = CheckoutSettlementInput(
        bookingId: 'bk_ho_ctrl',
        rentalDays: 3,
        scheduledReturnAtUtc: nowUtc,
        actualReturnAtUtc: nowUtc,
        checkInOdoKm: 24500,
        checkOutOdoKm: 25100,
        isElectricVehicle: false,
        checkInFuelPercent: 85,
        checkOutFuelPercent: 85,
        depositGuarantee: const Money.vnd(15000000),
        config: cfg,
        requestedCleaningFee: const Money.vnd(100000),
        etcTolls: const Money.vnd(50000),
        hasSurchargeEvidence: true,
      );
      outCtrl.previewCheckOutSettlement(checkoutInput);
      expect(
        container.read(handoverControllerProvider(outKey)).settlementPreview,
        isNotNull,
      );
      // Missing evidence rejected
      expect(
        await outCtrl.submitCheckOut(
          input: CheckoutSettlementInput(
            bookingId: 'bk_ho_ctrl',
            rentalDays: 3,
            scheduledReturnAtUtc: nowUtc,
            actualReturnAtUtc: nowUtc,
            checkInOdoKm: 24500,
            checkOutOdoKm: 25100,
            isElectricVehicle: false,
            depositGuarantee: const Money.vnd(15000000),
            config: cfg,
            requestedCleaningFee: const Money.vnd(100000),
            hasSurchargeEvidence: false,
          ),
          otpCode: '123456',
        ),
        isFalse,
      );
      // Valid Check-out succeeds -> SETTLEMENT_WINDOW_24H
      expect(
        await outCtrl.submitCheckOut(input: checkoutInput, otpCode: '123456'),
        isTrue,
      );
      expect(
        container
            .read(handoverControllerProvider(outKey))
            .submittedBookingStatusApi,
        equals('SETTLEMENT_WINDOW_24H'),
      );
    });

    testWidgets(
      'HandoverReportCard renders cleanly in vi & en; Check-in/Check-out screens render',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  HandoverReportCard(
                    bookingCode: 'DRV-001',
                    handoverType: HandoverType.checkIn,
                    capturedPoints: 16,
                    odoKm: 24500,
                    energyLabel: '85% SoC',
                    sha256Preview: '9f86d081884c7d...',
                    serverTimestampLabel: '2026-12-13 15:00 UTC+7',
                    isMockedGps: false,
                    fineHold30d: Money.vnd(2000000),
                    videoSha256Preview: 'e3b0c44298fc1c...',
                    localeCode: 'vi',
                  ),
                  HandoverReportCard(
                    bookingCode: 'DRV-001',
                    handoverType: HandoverType.checkOut,
                    capturedPoints: 16,
                    odoKm: 25450,
                    energyLabel: '70% SoC',
                    sha256Preview: 'a1b2c3d4e5f607...',
                    serverTimestampLabel: '2026-12-16 15:00 UTC+7',
                    isMockedGps: false,
                    totalSurcharge: Money.vnd(350000),
                    depositRefundNow: Money.vnd(12650000),
                    localeCode: 'en',
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Biên bản bàn giao'), findsOneWidget);
        expect(find.textContaining('Handover Report'), findsOneWidget);

        final memoryStore = InMemoryHandoverLocalStore();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
              handoverLocalStoreProvider.overrideWithValue(memoryStore),
            ],
            child: const MaterialApp(
              home: HandoverCheckInScreen(bookingId: 'bk_ho_ui'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('handover_camera_only_notice')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('checkin_face_check_card')),
          findsOneWidget,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
              handoverLocalStoreProvider.overrideWithValue(memoryStore),
            ],
            child: const MaterialApp(
              home: HandoverCheckOutScreen(
                bookingId: 'bk_ho_ui',
                isElectricVehicle: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Đối chiếu song song 16+ điểm'),
          findsOneWidget,
        );
      },
    );

    test('WS 6 On-device Dashboard OCR extracts %SoC, Range (km), ODO (km) & validates 1-tap user confirmation', () async {
      const ocrValidator = DashboardOcrConfirmationValidator();
      final memoryStore = InMemoryHandoverLocalStore();
      final container = ProviderContainer(
        overrides: [
          drivoApiClientProvider.overrideWithValue(
            createOfflineTestApiClient(),
          ),
          handoverLocalStoreProvider.overrideWithValue(memoryStore),
        ],
      );
      addTearDown(container.dispose);

      const key = (
        bookingId: 'bk_ho_ocr',
        handoverType: HandoverType.checkIn,
        activeRole: UserRole.owner,
      );
      final sub = container.listen(handoverControllerProvider(key), (_, _) {});
      addTearDown(sub.close);
      final ctrl = container.read(handoverControllerProvider(key).notifier);

      final suggestion = await ctrl.runDashboardOcr(
        isElectricVehicle: true,
        recognizedTextHint: 'ODO 31250 km · SoC 82.5% · Range 345 km',
      );
      expect(suggestion, isNotNull);
      expect(suggestion!.suggestedOdoKm, equals(31250));
      expect(suggestion.suggestedEvSocPercent, equals(82.5));
      expect(suggestion.suggestedRangeKm, equals(345));
      expect(suggestion.userConfirmed, isFalse);

      // Invalid %SoC rejected
      expect(
        ocrValidator
            .confirmSuggestion(
              suggestion: suggestion,
              odoKm: 31250,
              isElectricVehicle: true,
              evSocPercent: 120,
            )
            .isFailure,
        isTrue,
      );

      // User edits & confirms 1-tap before locking handover
      final confirmedOk = ctrl.confirmDashboardOcrValues(
        odoKm: 31255,
        isElectricVehicle: true,
        evSocPercent: 83,
        rangeKm: 348,
      );
      expect(confirmedOk, isTrue);
      final saved = container
          .read(handoverControllerProvider(key))
          .dashboardOcrSuggestion!;
      expect(saved.userConfirmed, isTrue);
      expect(saved.confirmedOdoKm, equals(31255));
      expect(saved.confirmedEvSocPercent, equals(83));
      expect(saved.confirmedRangeKm, equals(348));
    });

    testWidgets(
      'HandoverCheckInScreen runs on-device Dashboard OCR and applies 1-tap confirmation',
      (tester) async {
        final memoryStore = InMemoryHandoverLocalStore();
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
              handoverLocalStoreProvider.overrideWithValue(memoryStore),
            ],
            child: const MaterialApp(
              home: HandoverCheckInScreen(
                bookingId: 'bk_ho_ocr_ui',
                isElectricVehicle: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final scroll = find.byType(Scrollable).first;
        final runOcrBtn = find.byKey(
          const Key('checkin_run_dashboard_ocr_button'),
        );
        await tester.scrollUntilVisible(runOcrBtn, 300, scrollable: scroll);
        await tester.ensureVisible(runOcrBtn);
        await tester.pumpAndSettle();
        await tester.tap(runOcrBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('checkin_ocr_suggestion_text')),
          findsOneWidget,
        );
        final confirmBtn = find.byKey(const Key('checkin_confirm_ocr_button'));
        await tester.ensureVisible(confirmBtn);
        await tester.pumpAndSettle();
        await tester.tap(confirmBtn);
        await tester.pumpAndSettle();
        expect(find.text('Đã xác nhận chỉ số OCR'), findsOneWidget);
      },
    );
  });
}
