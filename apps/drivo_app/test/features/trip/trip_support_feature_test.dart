import 'package:drivo_app/core/config/system_config_provider.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/features/trip_support/application/trip_support_controller.dart';
import 'package:drivo_app/features/trip_support/data/repositories/trip_support_repository_impl.dart';
import 'package:drivo_app/features/trip_support/domain/entities/trip_support_entities.dart';
import 'package:drivo_app/features/trip_support/domain/usecases/trip_support_usecases.dart';
import 'package:drivo_app/features/trip_support/presentation/early_return_screen.dart';
import 'package:drivo_app/features/trip_support/presentation/trip_extension_screen.dart';
import 'package:drivo_app/features/trip_support/presentation/trip_sos_screen.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  const policy = TripSupportPolicyConfig(
    minExtensionNoticeHours: 2,
    earlyReturnNoticeHours: 24,
    earlyReturnUnusedDayRefundRate: 0.5,
    renterServiceFeeRate: 0.06,
    dailyInsuranceRate: 0.10,
    hotline247Number: '1900-636-899',
  );

  group('TripSupport domain usecases (BR-03 & SOS)', () {
    const extensionEval = TripExtensionEvaluator();
    const earlyCalc = EarlyReturnRefundCalculator();
    const sosGuard = SosPolicyGuard();
    final now = DateTime.utc(2026, 12, 13, 10);

    test('rejects extension if not IN_PROGRESS or <2h before return or calendar busy', () {
      expect(
        extensionEval
            .evaluate(
              bookingId: 'bk_1',
              bookingStatusApi: 'CONFIRMED',
              nowUtc: now,
              currentEndAtUtc: now.add(const Duration(hours: 6)),
              requestedEndAtUtc: now.add(const Duration(hours: 30)),
              dailyBaseRate: const Money.vnd(900000),
              isCalendarAvailable: true,
              policy: policy,
            )
            .isFailure,
        isTrue,
      );

      // < 2h notice -> ineligible
      final lateNotice = extensionEval.evaluate(
        bookingId: 'bk_1',
        bookingStatusApi: 'IN_PROGRESS',
        nowUtc: now,
        currentEndAtUtc: now.add(const Duration(minutes: 90)),
        requestedEndAtUtc: now.add(const Duration(hours: 26)),
        dailyBaseRate: const Money.vnd(900000),
        isCalendarAvailable: true,
        policy: policy,
      );
      expect(
        (lateNotice as Success<TripExtensionQuoteEntity>).value.eligible,
        isFalse,
      );

      // Calendar busy -> ineligible
      final busy = extensionEval.evaluate(
        bookingId: 'bk_1',
        bookingStatusApi: 'IN_PROGRESS',
        nowUtc: now,
        currentEndAtUtc: now.add(const Duration(hours: 5)),
        requestedEndAtUtc: now.add(const Duration(hours: 29)),
        dailyBaseRate: const Money.vnd(900000),
        isCalendarAvailable: false,
        policy: policy,
      );
      expect(
        (busy as Success<TripExtensionQuoteEntity>).value.eligible,
        isFalse,
      );

      // Eligible 2-day extension -> rental + service + synced insurance + addendum
      final ok = extensionEval.evaluate(
        bookingId: 'bk_1',
        bookingStatusApi: 'IN_PROGRESS',
        nowUtc: now,
        currentEndAtUtc: now.add(const Duration(hours: 5)),
        requestedEndAtUtc: now.add(const Duration(hours: 53)),
        dailyBaseRate: const Money.vnd(1000000),
        isCalendarAvailable: true,
        policy: policy,
      );
      final quote = (ok as Success<TripExtensionQuoteEntity>).value;
      expect(quote.eligible, isTrue);
      expect(quote.extraDays, equals(2));
      expect(quote.extraRentalFee, equals(const Money.vnd(2000000)));
      expect(quote.extraServiceFee, equals(const Money.vnd(120000)));
      expect(quote.extraInsuranceFee, equals(const Money.vnd(200000)));
      expect(quote.totalExtraPayment, equals(const Money.vnd(2320000)));
    });

    test('EarlyReturnRefundCalculator applies parameterized rules', () {
      // Not early
      expect(
        earlyCalc
            .calculate(
              bookingId: 'bk_2',
              originalEndAtUtc: now,
              actualCheckoutAtUtc: now.add(const Duration(hours: 1)),
              noticedAtUtc: now.subtract(const Duration(hours: 25)),
              dailyBaseRate: const Money.vnd(900000),
              policy: policy,
            )
            .isFailure,
        isTrue,
      );

      // < 24h unused -> 0 full days -> 0 refund
      final partialDay = earlyCalc.calculate(
        bookingId: 'bk_2',
        originalEndAtUtc: now.add(const Duration(hours: 12)),
        actualCheckoutAtUtc: now,
        noticedAtUtc: now.subtract(const Duration(hours: 25)),
        dailyBaseRate: const Money.vnd(900000),
        policy: policy,
      );
      expect(
        (partialDay as Success<EarlyReturnBreakdownEntity>)
            .value
            .refundableAmount,
        equals(Money.zero),
      );

      // 2 full unused days + notified >=24h -> 50% refund = 900,000 VND
      final validEarly = earlyCalc.calculate(
        bookingId: 'bk_2',
        originalEndAtUtc: now.add(const Duration(hours: 52)),
        actualCheckoutAtUtc: now,
        noticedAtUtc: now.subtract(const Duration(hours: 26)),
        dailyBaseRate: const Money.vnd(900000),
        policy: policy,
      );
      final breakdown =
          (validEarly as Success<EarlyReturnBreakdownEntity>).value;
      expect(breakdown.unusedFullDays, equals(2));
      expect(breakdown.refundableAmount, equals(const Money.vnd(900000)));
    });

    test('SosPolicyGuard blocks non-active trips & confirms NO remote engine cutoff', () {
      expect(SosAlertEntity.remoteEngineCutoffSupported, isFalse);
      expect(
        sosGuard
            .validateTrigger(
              bookingStatusApi: 'CONFIRMED',
              latitude: 10.77,
              longitude: 106.7,
            )
            .isFailure,
        isTrue,
      );
      expect(
        sosGuard
            .validateTrigger(
              bookingStatusApi: 'IN_PROGRESS',
              latitude: null,
              longitude: 106.7,
            )
            .isFailure,
        isTrue,
      );
      expect(
        sosGuard
            .validateTrigger(
              bookingStatusApi: 'IN_PROGRESS',
              latitude: 10.77,
              longitude: 106.7,
            )
            .isSuccess,
        isTrue,
      );
    });
  });

  group('TripSupportController & Widgets', () {
    test(
      'controller handles SOS impound escalation, extension & early return',
      () async {
        final container = ProviderContainer(
          overrides: [
            drivoApiClientProvider.overrideWithValue(
              createOfflineTestApiClient(),
            ),
          ],
        );
        addTearDown(container.dispose);

        const key = (bookingId: 'bk_sup_01', activeRole: UserRole.renter);
        final sub = container.listen(
          tripSupportControllerProvider(key),
          (_, _) {},
        );
        addTearDown(sub.close);
        final ctrl = container.read(
          tripSupportControllerProvider(key).notifier,
        );
        await ctrl.loadPolicy();
        ctrl.selectIncidentType(SosIncidentType.policeImpound);
        ctrl.attachScenePhoto('camera://scene_1.jpg');

        final sosOk = await ctrl.triggerSos(
          bookingStatusApi: 'IN_PROGRESS',
          description: 'CSGT tạm giữ xe để kiểm tra hiện trường',
        );
        expect(sosOk, isTrue);
        expect(
          container
              .read(tripSupportControllerProvider(key))
              .lastSosAlert
              ?.resultingBookingStatusApi,
          equals('ACCIDENT_IMPOUNDED'),
        );

        final now = DateTime.now().toUtc();
        final extOk = await ctrl.previewExtension(
          bookingStatusApi: 'IN_PROGRESS',
          currentEndAtUtc: now.add(const Duration(hours: 6)),
          requestedEndAtUtc: now.add(const Duration(hours: 30)),
          dailyBaseRate: const Money.vnd(900000),
        );
        expect(extOk, isTrue);
        final payOk = await ctrl.confirmExtensionPayment();
        expect(payOk, isTrue);
        expect(
          container
              .read(tripSupportControllerProvider(key))
              .extensionQuote
              ?.paymentConfirmedViaIpn,
          isTrue,
        );

        final earlyOk = await ctrl.submitEarlyReturn(
          originalEndAtUtc: now.add(const Duration(hours: 50)),
          actualCheckoutAtUtc: now,
          noticedAtUtc: now.subtract(const Duration(hours: 26)),
          dailyBaseRate: const Money.vnd(900000),
        );
        expect(earlyOk, isTrue);
        expect(
          container
              .read(tripSupportControllerProvider(key))
              .earlyReturnBreakdown
              ?.recordedOnServer,
          isTrue,
        );
      },
    );

    testWidgets(
      'TripSosScreen, TripExtensionScreen & EarlyReturnScreen render flows',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              tripSupportRepositoryProvider.overrideWith(
                (ref) => TripSupportRepositoryImpl(
                  apiClient: createOfflineTestApiClient(),
                  readSystemConfig: () => ref.read(systemConfigProvider),
                  supportHotline: '1900-636-899',
                  readForegroundGps: () async => const ForegroundSosGpsReading(
                    latitude: 10.77689,
                    longitude: 106.70090,
                    isMocked: false,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: TripSosScreen(bookingId: 'bk_sos_ui'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final sosScroll = find.byType(Scrollable).first;
        expect(
          find.byKey(const Key('sos_no_remote_cutoff_notice')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('sos_attach_photo_button')),
          200,
          scrollable: sosScroll,
        );
        await tester.ensureVisible(
          find.byKey(const Key('sos_attach_photo_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('sos_attach_photo_button')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('sos_trigger_button')),
          200,
          scrollable: sosScroll,
        );
        await tester.ensureVisible(find.byKey(const Key('sos_trigger_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('sos_trigger_button')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('sos_alert_confirmation_card')),
          200,
          scrollable: sosScroll,
        );
        expect(
          find.byKey(const Key('sos_alert_confirmation_card')),
          findsOneWidget,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
            ],
            child: const MaterialApp(
              home: TripExtensionScreen(bookingId: 'bk_ext_ui'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('extension_preview_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('extension_quote_card')), findsOneWidget);

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
            ],
            child: const MaterialApp(
              home: EarlyReturnScreen(bookingId: 'bk_early_ui'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('early_return_submit_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('early_return_breakdown_card')),
          findsOneWidget,
        );
      },
    );

    test('WS 5 RenterGpsPrivacyGuard & controller enforce GPS disclosure consent & 1-tap false-alarm suppression', () async {
      expect(
        RenterGpsDisclosureConsent.backgroundLocationPermissionAllowed,
        isFalse,
      );
      expect(RenterGpsDisclosureConsent.remoteEngineCutoffSupported, isFalse);

      const guard = RenterGpsPrivacyGuard();
      expect(
        guard
            .validatePreTripDisclosure(
              const RenterGpsDisclosureConsent(
                bookingId: 'bk_gps_1',
                vehicleHasHardwareGps: true,
                consentAccepted: false,
                disclosureSummaryVi: 'GPS hardware',
              ),
            )
            .isFailure,
        isTrue,
      );
      expect(
        guard
            .validatePreTripDisclosure(
              const RenterGpsDisclosureConsent(
                bookingId: 'bk_gps_1',
                vehicleHasHardwareGps: true,
                consentAccepted: true,
                disclosureSummaryVi: 'GPS hardware',
              ),
            )
            .isSuccess,
        isTrue,
      );

      final container = ProviderContainer(
        overrides: [
          drivoApiClientProvider.overrideWithValue(
            createOfflineTestApiClient(),
          ),
        ],
      );
      addTearDown(container.dispose);

      const key = (bookingId: 'bk_gps_ctrl', activeRole: UserRole.renter);
      final sub = container.listen(
        tripSupportControllerProvider(key),
        (_, _) {},
      );
      addTearDown(sub.close);
      final ctrl = container.read(tripSupportControllerProvider(key).notifier);

      await ctrl.loadGpsPrivacyState();
      expect(
        container
            .read(tripSupportControllerProvider(key))
            .activeSignalLossNotice,
        isNotNull,
      );

      final consentOk = await ctrl.toggleGpsDisclosureConsent(true);
      expect(consentOk, isTrue);
      expect(
        container
            .read(tripSupportControllerProvider(key))
            .gpsDisclosureConsent
            ?.consentAccepted,
        isTrue,
      );

      final suppressedOk = await ctrl.respondToFalseAlarm(
        RenterFalseAlarmPreset.parkedInBasement,
      );
      expect(suppressedOk, isTrue);
      final updatedNotice = container
          .read(tripSupportControllerProvider(key))
          .activeSignalLossNotice!;
      expect(updatedNotice.suppressed, isTrue);
      expect(updatedNotice.auditRecord?.auditId, startsWith('aud_gps_'));
      expect(
        updatedNotice.auditRecord?.preset,
        equals(RenterFalseAlarmPreset.parkedInBasement),
      );

      // Second response on already suppressed notice is blocked
      expect(
        await ctrl.respondToFalseAlarm(
          RenterFalseAlarmPreset.carWashOrMaintenance,
        ),
        isFalse,
      );
    });

    testWidgets(
      'TripSosScreen renders GPS disclosure toggle & 1-tap Renter False-Alarm Response Card',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
            ],
            child: const MaterialApp(
              home: TripSosScreen(bookingId: 'bk_gps_ui'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final scroll = find.byType(Scrollable).first;
        final consentSwitch = find.byKey(
          const Key('gps_disclosure_consent_switch'),
        );
        await tester.scrollUntilVisible(consentSwitch, 200, scrollable: scroll);
        await tester.ensureVisible(consentSwitch);
        await tester.pumpAndSettle();
        await tester.tap(consentSwitch);
        await tester.pumpAndSettle();

        final basementBtn = find.byKey(
          const Key('gps_false_alarm_PARKED_IN_BASEMENT'),
        );
        await tester.scrollUntilVisible(basementBtn, 200, scrollable: scroll);
        await tester.ensureVisible(basementBtn);
        await tester.pumpAndSettle();
        await tester.tap(basementBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('gps_false_alarm_audit_confirmation')),
          findsOneWidget,
        );
      },
    );
  });
}
