import 'dart:convert';

import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/features/payment/application/payment_controller.dart';
import 'package:drivo_app/features/payment/domain/entities/payment_entities.dart';
import 'package:drivo_app/features/payment/domain/usecases/payment_and_cancellation_usecases.dart';
import 'package:drivo_app/features/payment/presentation/cancellation_screen.dart';
import 'package:drivo_app/features/payment/presentation/electronic_contract_screen.dart';
import 'package:drivo_app/features/payment/presentation/insurance_certificate_screen.dart';
import 'package:drivo_app/features/payment/presentation/payment_checkout_screen.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import 'test_helpers.dart';

final class _MockSecureScreen extends Mock implements DrivoSecureScreen {}

void main() {
  const policy = PaymentPolicyConfig(
    bookingDepositRatio: 0.30,
    bookingHoldTtlMinutes: 15,
    finalPaymentReminderHoursBeforePickup: 26,
    finalPaymentDueHoursBeforePickup: 24,
    finalPaymentAutoCancelHoursBeforePickup: 12,
    shortNoticeFullPaymentThresholdHours: 24,
    gracePeriodMinutes: 60,
    graceMinHoursBeforePickupRegular: 24,
    graceMinHoursBeforePickupHoliday: 72,
    graceMonthlyCap: 2,
    regularCancelFeeOver7DaysRate: 0.10,
    regularCancelFeeWithin7DaysRate: 0.40,
    regularCancelFeeUnder24HoursRate: 1.0,
    holidayCancelFeeOver14DaysRate: 0.30,
    holidayCancelFeeWithin14DaysRate: 0.70,
    holidayCancelFeeUnder72HoursRate: 1.0,
    ownerCancelPenaltyRate: 1.0,
    ownerCancelPenaltyCapVnd: Money.vnd(5000000),
    insuranceMaxDeductibleVnd: Money.vnd(2000000),
    fineHold30dVnd: Money.vnd(2000000),
    fineHoldDays: 30,
  );

  group('PaymentScheduleEvaluator & CancellationFeeCalculator (BR-02, BR-05)', () {
    const scheduleEval = PaymentScheduleEvaluator();
    const cancelCalc = CancellationFeeCalculator();
    final now = DateTime.utc(2026, 12, 13, 8);

    test('computes 2-step schedule (>=24h) vs full upfront (<24h) & gates Check-in strictly on READY_FOR_HANDOVER', () {
      final twoStep = scheduleEval.evaluate(
        bookingId: 'bk_pay_1',
        bookingPhase: TripBookingPhase.confirmed,
        createdAtUtc: now,
        pickupAtUtc: now.add(const Duration(days: 3)),
        totalRentalCustomer: const Money.vnd(3000000),
        securityDeposit: const Money.vnd(15000000),
        paidRental: const Money.vnd(900000),
        paidDeposit: Money.zero,
        policy: policy,
      );
      expect(twoStep.isShortNoticeFullUpfront, isFalse);
      expect(twoStep.step1BookingDeposit, equals(const Money.vnd(900000)));
      expect(twoStep.step2RemainingRental, equals(const Money.vnd(2100000)));
      expect(twoStep.step2TotalDue, equals(const Money.vnd(17100000)));
      expect(twoStep.canUnlockCheckIn, isFalse);
      expect(
        twoStep.nextRequiredStep,
        PaymentStepType.finalBalance70AndDeposit,
      );

      // Short notice (<24h): full upfront
      final shortNotice = scheduleEval.evaluate(
        bookingId: 'bk_pay_2',
        bookingPhase: TripBookingPhase.pendingPayment,
        createdAtUtc: now,
        pickupAtUtc: now.add(const Duration(hours: 12)),
        totalRentalCustomer: const Money.vnd(3000000),
        securityDeposit: const Money.vnd(15000000),
        paidRental: Money.zero,
        paidDeposit: Money.zero,
        policy: policy,
      );
      expect(shortNotice.isShortNoticeFullUpfront, isTrue);
      expect(
        shortNotice.nextRequiredStep,
        PaymentStepType.shortNoticeFullUpfront,
      );
      expect(shortNotice.canUnlockCheckIn, isFalse);

      // READY_FOR_HANDOVER unlocks Check-in!
      final ready = scheduleEval.evaluate(
        bookingId: 'bk_pay_3',
        bookingPhase: TripBookingPhase.readyForHandover,
        createdAtUtc: now,
        pickupAtUtc: now.add(const Duration(days: 1)),
        totalRentalCustomer: const Money.vnd(3000000),
        securityDeposit: const Money.vnd(15000000),
        paidRental: const Money.vnd(3000000),
        paidDeposit: const Money.vnd(15000000),
        policy: policy,
      );
      expect(ready.canUnlockCheckIn, isTrue);

      // Deep link matcher
      expect(
        scheduleEval.matchesPaymentReturnLink(
          uri: Uri.parse('drivo://payment/return?orderId=bk_pay_1'),
          expectedBookingId: 'bk_pay_1',
        ),
        isTrue,
      );
      expect(
        scheduleEval.matchesPaymentReturnLink(
          uri: Uri.parse('drivo://payment/return?orderId=other'),
          expectedBookingId: 'bk_pay_1',
        ),
        isFalse,
      );
    });

    test('CancellationFeeCalculator handles 1h grace, monthly cap, regular/holiday tiers & owner penalty', () {
      // Grace period eligible (30m after booking, >24h before pickup, 0/2 used)
      final grace = cancelCalc.calculatePreview(
        bookingId: 'bk_c1',
        initiator: CancellationInitiator.renter,
        isHolidayTrip: false,
        bookedAtUtc: now,
        pickupAtUtc: now.add(const Duration(hours: 48)),
        cancelledAtUtc: now.add(const Duration(minutes: 30)),
        renterGraceCancelsUsedThisMonth: 0,
        bookingDepositPaid: const Money.vnd(1000000),
        remainingAndSecurityPaid: Money.zero,
        policy: policy,
      );
      final graceVal = (grace as Success<CancellationPreviewEntity>).value;
      expect(graceVal.isGracePeriodEligible, isTrue);
      expect(graceVal.forfeitedAmount, equals(Money.zero));
      expect(graceVal.refundAmountToRenter, equals(const Money.vnd(1000000)));

      // Monthly grace cap reached (2/2) -> falls back to regular <=7d tier (40%)
      final capped = cancelCalc.calculatePreview(
        bookingId: 'bk_c2',
        initiator: CancellationInitiator.renter,
        isHolidayTrip: false,
        bookedAtUtc: now,
        pickupAtUtc: now.add(const Duration(days: 3)),
        cancelledAtUtc: now.add(const Duration(minutes: 20)),
        renterGraceCancelsUsedThisMonth: 2,
        bookingDepositPaid: const Money.vnd(1000000),
        remainingAndSecurityPaid: const Money.vnd(15000000),
        policy: policy,
      );
      final cappedVal = (capped as Success<CancellationPreviewEntity>).value;
      expect(cappedVal.isGracePeriodEligible, isFalse);
      expect(cappedVal.forfeitedAmount, equals(const Money.vnd(400000)));
      expect(cappedVal.refundAmountToRenter, equals(const Money.vnd(15600000)));

      // Holiday <=14d & >=72h -> 70% forfeit on deposit
      final holiday = cancelCalc.calculatePreview(
        bookingId: 'bk_c3',
        initiator: CancellationInitiator.renter,
        isHolidayTrip: true,
        bookedAtUtc: now.subtract(const Duration(days: 2)),
        pickupAtUtc: now.add(const Duration(days: 5)),
        cancelledAtUtc: now,
        renterGraceCancelsUsedThisMonth: 0,
        bookingDepositPaid: const Money.vnd(1000000),
        remainingAndSecurityPaid: Money.zero,
        policy: policy,
      );
      final holidayVal = (holiday as Success<CancellationPreviewEntity>).value;
      expect(holidayVal.forfeitedAmount, equals(const Money.vnd(700000)));

      // Owner cancel -> full refund to renter + owner penalty capped + calendar blocked + replacement car
      final ownerCancel = cancelCalc.calculatePreview(
        bookingId: 'bk_c4',
        initiator: CancellationInitiator.owner,
        isHolidayTrip: true,
        bookedAtUtc: now.subtract(const Duration(days: 1)),
        pickupAtUtc: now.add(const Duration(days: 2)),
        cancelledAtUtc: now,
        renterGraceCancelsUsedThisMonth: 0,
        bookingDepositPaid: const Money.vnd(6000000),
        remainingAndSecurityPaid: const Money.vnd(15000000),
        policy: policy,
      );
      final ownerVal =
          (ownerCancel as Success<CancellationPreviewEntity>).value;
      expect(ownerVal.refundAmountToRenter, equals(const Money.vnd(21000000)));
      expect(ownerVal.ownerPenaltyAmount, equals(const Money.vnd(5000000)));
      expect(ownerVal.ownerCalendarBlocked, isTrue);
      expect(ownerVal.replacementCarEligible, isTrue);
    });
  });

  group('PaymentController & Screens', () {
    test('INVARIANT: deep link NEVER confirms booking; only server IPN/WS transitions & unlocks Check-in', () async {
      final container = ProviderContainer(
        overrides: [
          drivoApiClientProvider.overrideWithValue(
            createOfflineTestApiClient(),
          ),
        ],
      );
      addTearDown(container.dispose);

      const key = (bookingId: 'bk_pay_ctrl', activeRole: UserRole.renter);
      final sub = container.listen(paymentControllerProvider(key), (_, _) {});
      addTearDown(sub.close);
      final ctrl = container.read(paymentControllerProvider(key).notifier);
      await ctrl.loadAll();
      ctrl.selectChannel(PaymentChannelType.vietQr);

      final createdStep1 = await ctrl.initiatePaymentStep(
        PaymentStepType.bookingDeposit30,
      );
      expect(createdStep1, isTrue);
      expect(
        container.read(paymentControllerProvider(key)).schedule?.bookingPhase,
        TripBookingPhase.pendingPayment,
      );

      // Deep link return MUST NOT confirm!
      final link = container
          .read(paymentControllerProvider(key))
          .activeIntent!
          .returnDeepLink;
      ctrl.handleAppLinksReturn(Uri.parse(link));
      final afterLink = container.read(paymentControllerProvider(key));
      expect(afterLink.ipnStage, PaymentIpnStage.returnedViaDeepLinkWaitingIpn);
      expect(afterLink.schedule?.bookingPhase, TripBookingPhase.pendingPayment);
      expect(afterLink.canUnlockCheckIn, isFalse);

      // Server IPN for Step 1 -> CONFIRMED (still Check-in locked!)
      await ctrl.triggerDevSandboxIpn();
      final afterStep1Ipn = container.read(paymentControllerProvider(key));
      expect(afterStep1Ipn.schedule?.bookingPhase, TripBookingPhase.confirmed);
      expect(afterStep1Ipn.canUnlockCheckIn, isFalse);

      // Step 2 (70% + deposit) -> Server IPN -> READY_FOR_HANDOVER -> Check-in unlocked!
      await ctrl.initiatePaymentStep(PaymentStepType.finalBalance70AndDeposit);
      await ctrl.triggerDevSandboxIpn();
      final afterStep2Ipn = container.read(paymentControllerProvider(key));
      expect(
        afterStep2Ipn.schedule?.bookingPhase,
        TripBookingPhase.readyForHandover,
      );
      expect(afterStep2Ipn.canUnlockCheckIn, isTrue);

      // WebSocket update & contract OTP signing & insurance ack
      await ctrl.handleServerWebSocketEvent(
        jsonEncode(<String, Object?>{
          'bookingId': 'bk_pay_ctrl',
          'status': 'READY_FOR_HANDOVER',
        }),
      );
      expect(await ctrl.signContractWithOtp('123'), isFalse);
      expect(await ctrl.signContractWithOtp('123456'), isTrue);
      expect(
        container.read(paymentControllerProvider(key)).contract?.isFullySigned,
        isTrue,
      );
      expect(await ctrl.acknowledgeInsuranceExclusions(), isTrue);
      expect(
        container
            .read(paymentControllerProvider(key))
            .insuranceCertificate
            ?.exclusionsAcknowledged,
        isTrue,
      );

      // Poll IPN status & Cancellation flow
      await ctrl.pollServerIpnStatus();
      final now = DateTime.now().toUtc();
      await ctrl.loadCancellationPreview(
        initiator: CancellationInitiator.renter,
        isHolidayTrip: false,
        bookedAtUtc: now.subtract(const Duration(minutes: 10)),
        pickupAtUtc: now.add(const Duration(days: 3)),
        graceUsedThisMonth: 0,
        bookingDepositPaid: const Money.vnd(900000),
        remainingAndSecurityPaid: const Money.vnd(15000000),
      );
      expect(
        container.read(paymentControllerProvider(key)).cancellationPreview,
        isNotNull,
      );
      expect(
        await ctrl.confirmCancellation(
          initiator: CancellationInitiator.renter,
          reason: 'Thay đổi kế hoạch công tác',
        ),
        isTrue,
      );
    });

    testWidgets(
      'PaymentCheckoutScreen & ElectronicContractScreen enable drivo_secure_screen',
      (tester) async {
        final mockSecure = _MockSecureScreen();
        when(() => mockSecure.setSecureModeEnabled(any()))
            .thenAnswer((_) async {});

        const devEnv = AppEnv(
          environment: AppEnvironment.dev,
          appName: 'Drivo DEV',
          apiBaseUrl: 'https://api-dev.drivo.vn/v1',
          wsUrl: 'wss://ws-dev.drivo.vn/v1',
          mapStyleUrl: 'https://maps-dev.drivo.vn/style.json',
          supportHotline: '1900-636-899',
          enableDebugBanner: false,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              appEnvProvider.overrideWithValue(devEnv),
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
            ],
            child: MaterialApp(
              home: PaymentCheckoutScreen(
                bookingId: 'bk_pay_ui',
                secureScreen: mockSecure,
                enablePlatformStreams: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        verify(() => mockSecure.setSecureModeEnabled(true))
            .called(greaterThanOrEqualTo(1));
        expect(
          find.byKey(const Key('payment_secure_screen_badge')),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.byKey(const Key('payment_create_step1_button')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(
          find.byKey(const Key('payment_create_step1_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('payment_create_step1_button')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('payment_vietqr_image')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byKey(const Key('payment_vietqr_image')), findsOneWidget);

        // Contract screen enables secure screen & signs with OTP
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
            ],
            child: MaterialApp(
              home: ElectronicContractScreen(
                bookingId: 'bk_pay_ui',
                secureScreen: mockSecure,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('contract_secure_screen_badge')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('contract_otp_field')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(
          find.byKey(const Key('contract_otp_field')),
          '654321',
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('contract_sign_button')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(
          find.byKey(const Key('contract_sign_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('contract_sign_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('contract_ca_hash_text')), findsOneWidget);

        // Insurance certificate verifies [start, end] & BR-04 exclusions
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
            ],
            child: const MaterialApp(
              home: InsuranceCertificateScreen(bookingId: 'bk_pay_ui'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('insurance_window_verification_text')),
          findsOneWidget,
        );
        expect(find.textContaining('2.000.000đ/vụ'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(const Key('insurance_ack_exclusions_button')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(
          find.byKey(const Key('insurance_ack_exclusions_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('insurance_ack_exclusions_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Đã xác nhận danh sách loại trừ'), findsOneWidget);

        // Cancellation screen renders BR-02 preview
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
            ],
            child: const MaterialApp(
              home: CancellationScreen(bookingId: 'bk_pay_ui'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('cancel_preview_card')), findsOneWidget);
      },
    );
  });
}
