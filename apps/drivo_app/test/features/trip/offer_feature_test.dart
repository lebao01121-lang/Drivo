import 'package:drivo_app/core/config/feature_flags_provider.dart';
import 'package:drivo_app/core/config/system_config_provider.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/security/security_guard.dart';
import 'package:drivo_app/features/offer/application/offer_controller.dart';
import 'package:drivo_app/features/offer/domain/entities/offer_entities.dart';
import 'package:drivo_app/features/offer/domain/usecases/offer_guardrails_evaluator.dart';
import 'package:drivo_app/features/offer/presentation/offer_chat_card.dart';
import 'package:drivo_app/features/offer/presentation/offer_screen.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  const policy = OfferPolicyConfig(
    minRentalDays: 4,
    weekdaysOnly: true,
    blockHolidaysAndPeakDates: true,
    offerTtlMinutes: 60,
    maxCounterRounds: 2,
    renterServiceFeeRate: 0.06,
    dailyInsuranceRateVnd: Money.vnd(90000),
  );

  // Mon 2026-12-14 09:00 VN (02:00 UTC) -> Fri 2026-12-18 09:00 VN (02:00 UTC) = 4 weekdays.
  final monStart = DateTime.utc(2026, 12, 14, 2);
  final friEnd = DateTime.utc(2026, 12, 18, 2);

  group('OfferGuardrailsEvaluator (WS 4 — Make an Offer)', () {
    const evaluator = OfferGuardrailsEvaluator();

    test(
      'allows >= 4 weekdays and blocks <4 days, weekends & holiday/peak dates',
      () {
        final ok = evaluator.evaluateEligibility(
          startAtUtc: monStart,
          endAtUtc: friEnd,
          isHolidayOrPeak: false,
          policy: policy,
        );
        expect(ok.isAllowed, isTrue);
        expect(ok.rentalDays, equals(4));
        expect(ok.isWeekdayOnly, isTrue);

        // < 4 days (3 weekdays Mon -> Thu)
        final tooShort = evaluator.evaluateEligibility(
          startAtUtc: monStart,
          endAtUtc: DateTime.utc(2026, 12, 17, 2),
          isHolidayOrPeak: false,
          policy: policy,
        );
        expect(tooShort.isAllowed, isFalse);
        expect(tooShort.blockCode, equals('OFFER_MIN_DAYS_NOT_MET'));

        // Includes weekend (Thu -> Mon = 4 days crossing Sat/Sun)
        final weekend = evaluator.evaluateEligibility(
          startAtUtc: DateTime.utc(2026, 12, 17, 2),
          endAtUtc: DateTime.utc(2026, 12, 21, 2),
          isHolidayOrPeak: false,
          policy: policy,
        );
        expect(weekend.isAllowed, isFalse);
        expect(weekend.blockCode, equals('OFFER_WEEKDAYS_ONLY'));

        // Holiday / peak dates blocked even on 4 weekdays
        final holiday = evaluator.evaluateEligibility(
          startAtUtc: monStart,
          endAtUtc: friEnd,
          isHolidayOrPeak: true,
          policy: policy,
        );
        expect(holiday.isAllowed, isFalse);
        expect(holiday.blockCode, equals('OFFER_HOLIDAY_PEAK_BLOCKED'));

        // Invalid range
        final invalid = evaluator.evaluateEligibility(
          startAtUtc: friEnd,
          endAtUtc: monStart,
          isHolidayOrPeak: false,
          policy: policy,
        );
        expect(invalid.isAllowed, isFalse);
      },
    );

    test('validates proposal rates, state machine transitions & All-in quote regeneration', () {
      final ok = evaluator.evaluateEligibility(
        startAtUtc: monStart,
        endAtUtc: friEnd,
        isHolidayOrPeak: false,
        policy: policy,
      );
      expect(
        evaluator
            .validateProposal(
              eligibility: ok,
              listedDailyRate: const Money.vnd(1100000),
              proposedDailyRate: const Money.vnd(1100000),
            )
            .isFailure,
        isTrue,
      );
      expect(
        evaluator
            .validateProposal(
              eligibility: ok,
              listedDailyRate: const Money.vnd(1100000),
              proposedDailyRate: const Money.vnd(0),
            )
            .isFailure,
        isTrue,
      );
      expect(
        evaluator
            .validateProposal(
              eligibility: ok,
              listedDailyRate: const Money.vnd(1100000),
              proposedDailyRate: const Money.vnd(950000),
            )
            .isSuccess,
        isTrue,
      );

      final now = DateTime.utc(2026, 12, 13, 10);
      final sentOffer = MakeOfferEntity(
        offerId: 'ofr_1',
        bookingId: 'bk_ofr_1',
        vehicleId: 'veh_1',
        vehicleName: 'VinFast VF 8',
        startAtUtc: monStart,
        endAtUtc: friEnd,
        rentalDays: 4,
        isWeekdayOnly: true,
        isHolidayOrPeak: false,
        listedDailyRate: const Money.vnd(1100000),
        proposedDailyRate: const Money.vnd(950000),
        status: OfferStatus.offerSent,
        counterRound: 0,
        createdAtUtc: now,
        expiresAtUtc: now.add(const Duration(minutes: 60)),
      );

      expect(
        evaluator
            .validateTransition(
              offer: sentOffer,
              nextStatus: OfferStatus.countered,
              nowUtc: now.add(const Duration(minutes: 10)),
              policy: policy,
            )
            .isSuccess,
        isTrue,
      );
      // Expired
      expect(
        evaluator
            .validateTransition(
              offer: sentOffer,
              nextStatus: OfferStatus.accepted,
              nowUtc: now.add(const Duration(minutes: 90)),
              policy: policy,
            )
            .isFailure,
        isTrue,
      );
      // Terminal cannot transition
      expect(
        evaluator
            .validateTransition(
              offer: sentOffer.copyWith(status: OfferStatus.rejected),
              nextStatus: OfferStatus.accepted,
              nowUtc: now.add(const Duration(minutes: 5)),
              policy: policy,
            )
            .isFailure,
        isTrue,
      );

      // Regenerated All-in quote: 4 * 1,000,000 = 4,000,000; 6% fee = 240,000; 4 * 90,000 ins = 360,000 -> 4,600,000
      final regenerated = evaluator.buildRegeneratedAllInQuote(
        priceQuoteId: 'pq_new_01',
        rentalDays: 4,
        agreedDailyRate: const Money.vnd(1000000),
        policy: policy,
      );
      expect(regenerated.priceQuoteId, equals('pq_new_01'));
      expect(regenerated.rentalSubtotal, equals(const Money.vnd(4000000)));
      expect(regenerated.renterServiceFee, equals(const Money.vnd(240000)));
      expect(regenerated.tripInsuranceFee, equals(const Money.vnd(360000)));
      expect(
        regenerated.totalCustomerPayable,
        equals(const Money.vnd(4600000)),
      );
    });
  });

  group('OfferController & OfferChatCard / OfferScreen', () {
    test('executes submit -> counter -> biometric 1-tap accept -> regenerated price_quote_id', () async {
      final container = ProviderContainer(
        overrides: [
          drivoApiClientProvider.overrideWithValue(
            createOfflineTestApiClient(),
          ),
          biometricReauthServiceProvider.overrideWithValue(
            createTestBiometricReauthService(),
          ),
        ],
      );
      addTearDown(container.dispose);

      const renterKey = (bookingId: 'bk_ofr_ctrl', activeRole: UserRole.renter);
      final sub = container.listen(
        offerControllerProvider(renterKey),
        (_, _) {},
      );
      addTearDown(sub.close);

      final ctrl = container.read(offerControllerProvider(renterKey).notifier);
      await ctrl.initialize(
        startAtUtc: monStart,
        endAtUtc: friEnd,
        isHolidayOrPeak: false,
      );

      final sysConfig = container.read(systemConfigProvider);
      expect(
        container
            .read(offerControllerProvider(renterKey))
            .policy
            ?.minRentalDays,
        equals(sysConfig.makeAnOfferMinDays),
      );

      final submitted = await ctrl.submitOffer(
        vehicleId: 'veh_vf8',
        vehicleName: 'VinFast VF 8 Plus',
        startAtUtc: monStart,
        endAtUtc: friEnd,
        isHolidayOrPeak: false,
        listedDailyRate: const Money.vnd(1100000),
        proposedDailyRate: const Money.vnd(950000),
        noteVi: 'Đi công tác 4 ngày trong tuần.',
      );
      expect(submitted, isTrue);
      expect(
        container.read(offerControllerProvider(renterKey)).offer?.status,
        equals(OfferStatus.offerSent),
      );

      // Counter offer
      final countered = await ctrl.counterOffer(
        counterDailyRate: const Money.vnd(1000000),
        noteVi: 'Hỗ trợ 1 triệu/ngày cho lịch thứ 2 đến thứ 6.',
      );
      expect(countered, isTrue);
      expect(
        container.read(offerControllerProvider(renterKey)).offer?.status,
        equals(OfferStatus.countered),
      );

      // 1-tap Biometric accept -> regenerated All-in price_quote_id
      final accepted = await ctrl.acceptOfferWithBiometric();
      expect(accepted, isTrue);
      final acceptedOffer = container
          .read(offerControllerProvider(renterKey))
          .offer!;
      expect(acceptedOffer.status, equals(OfferStatus.accepted));
      expect(acceptedOffer.biometricProofToken, isNotNull);
      expect(acceptedOffer.regeneratedQuote, isNotNull);
      expect(
        acceptedOffer.regeneratedQuote!.priceQuoteId,
        startsWith('pq_ofr_'),
      );

      // Feature flag disabled blocks new submission
      container
          .read(featureFlagsProvider.notifier)
          .setFlagOverride(DrivoFeatureFlagKeys.v15MakeAnOffer, false);
      const blockedKey = (
        bookingId: 'bk_ofr_flag_off',
        activeRole: UserRole.renter,
      );
      final blockedSub = container.listen(
        offerControllerProvider(blockedKey),
        (_, _) {},
      );
      addTearDown(blockedSub.close);
      final blockedResult = await container
          .read(offerControllerProvider(blockedKey).notifier)
          .submitOffer(
            vehicleId: 'veh_vf8',
            vehicleName: 'VinFast VF 8',
            startAtUtc: monStart,
            endAtUtc: friEnd,
            isHolidayOrPeak: false,
            listedDailyRate: const Money.vnd(1100000),
            proposedDailyRate: const Money.vnd(950000),
          );
      expect(blockedResult, isFalse);
    });

    test('supports rejectOffer and syncExpirationIfNeeded', () async {
      final container = ProviderContainer(
        overrides: [
          drivoApiClientProvider.overrideWithValue(
            createOfflineTestApiClient(),
          ),
          biometricReauthServiceProvider.overrideWithValue(
            createTestBiometricReauthService(),
          ),
        ],
      );
      addTearDown(container.dispose);

      const key = (bookingId: 'bk_ofr_rej', activeRole: UserRole.owner);
      final sub = container.listen(offerControllerProvider(key), (_, _) {});
      addTearDown(sub.close);
      final ctrl = container.read(offerControllerProvider(key).notifier);
      await ctrl.initialize(
        startAtUtc: monStart,
        endAtUtc: friEnd,
        isHolidayOrPeak: false,
      );
      await ctrl.submitOffer(
        vehicleId: 'veh_1',
        vehicleName: 'VF 8',
        startAtUtc: monStart,
        endAtUtc: friEnd,
        isHolidayOrPeak: false,
        listedDailyRate: const Money.vnd(1100000),
        proposedDailyRate: const Money.vnd(920000),
      );
      expect(await ctrl.rejectOffer(reasonVi: 'Giữ nguyên giá'), isTrue);
      expect(
        container.read(offerControllerProvider(key)).offer?.status,
        equals(OfferStatus.rejected),
      );

      // Expiration test
      const expKey = (bookingId: 'bk_ofr_exp', activeRole: UserRole.renter);
      final expSub = container.listen(
        offerControllerProvider(expKey),
        (_, _) {},
      );
      addTearDown(expSub.close);
      final expCtrl = container.read(offerControllerProvider(expKey).notifier);
      await expCtrl.submitOffer(
        vehicleId: 'veh_1',
        vehicleName: 'VF 8',
        startAtUtc: monStart,
        endAtUtc: friEnd,
        isHolidayOrPeak: false,
        listedDailyRate: const Money.vnd(1100000),
        proposedDailyRate: const Money.vnd(920000),
      );
      expCtrl.syncExpirationIfNeeded(
        nowUtc: DateTime.now().toUtc().add(const Duration(hours: 3)),
      );
      expect(
        container.read(offerControllerProvider(expKey)).offer?.status,
        equals(OfferStatus.expired),
      );
    });

    testWidgets(
      'OfferChatCard renders cleanly in vi/en & OfferScreen blocks holidays and submits weekdays',
      (tester) async {
        final sampleAccepted = MakeOfferEntity(
          offerId: 'ofr_gold_1',
          bookingId: 'bk_gold_1',
          vehicleId: 'veh_vf8',
          vehicleName: 'VinFast VF 8 Plus',
          startAtUtc: monStart,
          endAtUtc: friEnd,
          rentalDays: 4,
          isWeekdayOnly: true,
          isHolidayOrPeak: false,
          listedDailyRate: const Money.vnd(1100000),
          proposedDailyRate: const Money.vnd(950000),
          counterDailyRate: const Money.vnd(1000000),
          status: OfferStatus.accepted,
          counterRound: 1,
          createdAtUtc: DateTime.utc(2026, 12, 13, 8),
          expiresAtUtc: DateTime.utc(2026, 12, 13, 9),
          biometricProofToken: 'bio_ok',
          regeneratedQuote: const RegeneratedOfferQuoteBreakdown(
            priceQuoteId: 'pq_ofr_gold_01',
            rentalDays: 4,
            agreedDailyRate: Money.vnd(1000000),
            rentalSubtotal: Money.vnd(4000000),
            renterServiceFee: Money.vnd(240000),
            tripInsuranceFee: Money.vnd(360000),
            totalCustomerPayable: Money.vnd(4600000),
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: <Widget>[
                    OfferChatCard(offer: sampleAccepted, localeCode: 'vi'),
                    OfferChatCard(offer: sampleAccepted, localeCode: 'en'),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('pq_ofr_gold_01'), findsNWidgets(2));
        expect(find.textContaining('Đề xuất giá dài ngày'), findsOneWidget);
        expect(find.textContaining('Make an Offer'), findsOneWidget);

        // OfferScreen on holiday blocks submission form
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
            ],
            child: MaterialApp(
              home: OfferScreen(
                bookingId: 'bk_ofr_holiday',
                startAtUtc: monStart,
                endAtUtc: friEnd,
                isHolidayOrPeak: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('offer_submit_form_card')), findsNothing);

        // OfferScreen on 4 weekdays submits and displays OfferChatCard
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
            ],
            child: MaterialApp(
              home: OfferScreen(
                bookingId: 'bk_ofr_ui',
                startAtUtc: monStart,
                endAtUtc: friEnd,
                isHolidayOrPeak: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('offer_submit_button')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Đề xuất giá dài ngày'), findsWidgets);
      },
    );
  });
}
