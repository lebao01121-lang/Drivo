import 'package:drivo_app/core/config/system_config_provider.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/security/security_guard.dart';
import 'package:drivo_app/features/micro_claim/application/micro_claim_controller.dart';
import 'package:drivo_app/features/micro_claim/domain/entities/micro_claim_entities.dart';
import 'package:drivo_app/features/micro_claim/domain/usecases/micro_claim_evaluator.dart';
import 'package:drivo_app/features/micro_claim/presentation/micro_claim_chat_card.dart';
import 'package:drivo_app/features/micro_claim/presentation/micro_claim_screen.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  const policy = MicroClaimPolicyConfig(
    maxCapVnd: Money.vnd(2000000),
    garageHoldHours: 72,
    fineHold30d: Money.vnd(2000000),
  );

  const sampleItem = MicroClaimReferenceItem(
    code: 'DOOR_SHALLOW_SCRATCH',
    labelVi: 'Xước nông cánh cửa (< 15 cm)',
    labelEn: 'Shallow door scratch (< 15 cm)',
    fixedPrice: Money.vnd(650000),
    descriptionVi: 'Sơn dặm tiêu chuẩn.',
  );

  group('MicroClaimEvaluator (WS 4 — BR-07 Quick Micro-Claim 2-Step)', () {
    const evaluator = MicroClaimEvaluator();

    test('blocks Micro-Claim & routes to Insurance/Dispute when ANY exclusion matrix item is checked or >= cap', () {
      // Invalid booking status
      final wrongStatus = evaluator.evaluateEligibility(
        bookingStatusApi: 'COMPLETED',
        proposedAmount: const Money.vnd(650000),
        checkedExclusions: const <MicroClaimExclusionFactor>{},
        policy: policy,
      );
      expect(wrongStatus.eligible, isFalse);
      expect(wrongStatus.routeToInsuranceOrDispute, isFalse);

      // Every single exclusion factor blocks & escalates
      for (final factor in MicroClaimExclusionFactor.values) {
        final excluded = evaluator.evaluateEligibility(
          bookingStatusApi: 'SETTLEMENT_WINDOW_24H',
          proposedAmount: const Money.vnd(650000),
          checkedExclusions: <MicroClaimExclusionFactor>{factor},
          policy: policy,
        );
        expect(excluded.eligible, isFalse);
        expect(excluded.routeToInsuranceOrDispute, isTrue);
        expect(excluded.blockCode, equals('MICRO_CLAIM_EXCLUSION_TRIGGERED'));
      }

      // >= 2,000,000 VND cap escalates to Insurance / Dispute Center
      final overCap = evaluator.evaluateEligibility(
        bookingStatusApi: 'IN_PROGRESS',
        proposedAmount: const Money.vnd(2000000),
        checkedExclusions: const <MicroClaimExclusionFactor>{},
        policy: policy,
      );
      expect(overCap.eligible, isFalse);
      expect(overCap.routeToInsuranceOrDispute, isTrue);
      expect(overCap.blockCode, equals('MICRO_CLAIM_EXCEEDS_CAP'));

      // Valid minor scratch < 2M & 0 exclusions
      final valid = evaluator.evaluateEligibility(
        bookingStatusApi: 'SETTLEMENT_WINDOW_24H',
        proposedAmount: const Money.vnd(650000),
        checkedExclusions: const <MicroClaimExclusionFactor>{},
        policy: policy,
      );
      expect(valid.eligible, isTrue);
      expect(valid.routeToInsuranceOrDispute, isFalse);
    });

    test('Step 1 settles fixed price instantly; Step 2 holds max cap for 72h & auto-settles garage invoice up to cap', () {
      final now = DateTime.utc(2026, 12, 13, 10);
      final proposed = MicroClaimCaseEntity(
        claimId: 'mc_1',
        bookingId: 'bk_mc_1',
        bookingStatusApi: 'SETTLEMENT_WINDOW_24H',
        selectedItem: sampleItem,
        exclusionFactorsChecked: const <MicroClaimExclusionFactor>{},
        step: MicroClaimStep.step1InstantReference,
        status: MicroClaimStatus.proposedStep1,
        depositOrPreAuthAvailable: const Money.vnd(15000000),
        maxCapApplied: policy.maxCapVnd,
        garageHoldHours: policy.garageHoldHours,
        evidencePhotoSha256: 'a' * 64,
        createdAtUtc: now,
      );

      // Step 1 requires biometric proof
      expect(
        evaluator
            .applyStep1InstantSettlement(
              claimCase: proposed,
              policy: policy,
              biometricProofToken: '',
            )
            .isFailure,
        isTrue,
      );

      final step1Res = evaluator.applyStep1InstantSettlement(
        claimCase: proposed,
        policy: policy,
        biometricProofToken: 'bio_verified_1',
      );
      expect(step1Res.isSuccess, isTrue);
      final step1 = (step1Res as Success<MicroClaimCaseEntity>).value;
      expect(step1.status, equals(MicroClaimStatus.settledStep1Instant));
      expect(step1.settledAmount, equals(const Money.vnd(650000)));
      expect(step1.releasedDepositAmount, equals(const Money.vnd(14350000)));

      // Step 2: Renter declines -> hold max 2,000,000 VND for 72h, release 13,000,000 immediately
      final step2HoldRes = evaluator.applyStep2Hold72h(
        claimCase: proposed,
        policy: policy,
        nowUtc: now,
        biometricProofToken: 'bio_verified_2',
      );
      expect(step2HoldRes.isSuccess, isTrue);
      final holding = (step2HoldRes as Success<MicroClaimCaseEntity>).value;
      expect(holding.status, equals(MicroClaimStatus.holding72hForGarageQuote));
      expect(holding.heldAmountForGarage, equals(const Money.vnd(2000000)));
      expect(holding.releasedDepositAmount, equals(const Money.vnd(13000000)));
      expect(
        holding.holdExpiresAtUtc,
        equals(now.add(const Duration(hours: 72))),
      );

      // Garage invoice 1,350,000 within 72h -> settles 1,350,000 & refunds remaining 650,000 (total released 13,650,000)
      final settledUnderCap = evaluator.applyStep2GarageInvoiceSettlement(
        claimCase: holding,
        invoice: GarageInvoiceEvidence(
          invoiceCode: 'INV-01',
          garageName: 'Garage Q7',
          invoiceAmount: const Money.vnd(1350000),
          submittedAtUtc: now.add(const Duration(hours: 20)),
          wormEvidenceSha256: 'b' * 64,
        ),
        nowUtc: now.add(const Duration(hours: 20)),
      );
      final settled1 = (settledUnderCap as Success<MicroClaimCaseEntity>).value;
      expect(settled1.settledAmount, equals(const Money.vnd(1350000)));
      expect(settled1.releasedDepositAmount, equals(const Money.vnd(13650000)));

      // Garage invoice 2,600,000 -> auto-capped at 2,000,000 hold
      final settledCapped = evaluator.applyStep2GarageInvoiceSettlement(
        claimCase: holding,
        invoice: GarageInvoiceEvidence(
          invoiceCode: 'INV-02',
          garageName: 'Garage Q7',
          invoiceAmount: const Money.vnd(2600000),
          submittedAtUtc: now.add(const Duration(hours: 30)),
          wormEvidenceSha256: 'c' * 64,
        ),
        nowUtc: now.add(const Duration(hours: 30)),
      );
      final settled2 = (settledCapped as Success<MicroClaimCaseEntity>).value;
      expect(settled2.settledAmount, equals(const Money.vnd(2000000)));
      expect(settled2.releasedDepositAmount, equals(const Money.vnd(13000000)));

      // After 72h expired -> auto-releases full hold back to renter (15,000,000 total)
      final expiredRelease = evaluator.applyStep2GarageInvoiceSettlement(
        claimCase: holding,
        invoice: GarageInvoiceEvidence(
          invoiceCode: 'INV-LATE',
          garageName: 'Garage Q7',
          invoiceAmount: const Money.vnd(1000000),
          submittedAtUtc: now.add(const Duration(hours: 80)),
          wormEvidenceSha256: 'd' * 64,
        ),
        nowUtc: now.add(const Duration(hours: 80)),
      );
      final expiredVal =
          (expiredRelease as Success<MicroClaimCaseEntity>).value;
      expect(expiredVal.settledAmount, equals(Money.zero));
      expect(
        expiredVal.releasedDepositAmount,
        equals(const Money.vnd(15000000)),
      );
    });
  });

  group('MicroClaimController & MicroClaimChatCard / MicroClaimScreen', () {
    test('controller executes Step 1 biometric flow & Step 2 72h hold + garage invoice auto-settle', () async {
      final container = ProviderContainer(
        overrides: [
          drivoApiClientProvider.overrideWithValue(
            createOfflineTestApiClient(),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Flow A: Step 1 Instant settlement with dynamic SystemConfig
      const key1 = (bookingId: 'bk_mc_step1', activeRole: UserRole.renter);
      final sub1 = container.listen(
        microClaimControllerProvider(key1),
        (_, _) {},
      );
      addTearDown(sub1.close);
      final ctrl1 = container.read(microClaimControllerProvider(key1).notifier);
      await ctrl1.initialize(bookingStatusApi: 'SETTLEMENT_WINDOW_24H');

      final cfg = container.read(systemConfigProvider);
      expect(
        container
            .read(microClaimControllerProvider(key1))
            .policy
            ?.maxCapVnd
            .amount,
        equals(cfg.microClaimMaxAmountVnd),
      );
      expect(
        container
            .read(microClaimControllerProvider(key1))
            .policy
            ?.garageHoldHours,
        equals(cfg.microClaimGarageHoldHours),
      );

      ctrl1.attachWormPhotoSha256('9' * 64);
      final created1 = await ctrl1.submitProposal(
        bookingStatusApi: 'SETTLEMENT_WINDOW_24H',
        depositOrPreAuthAvailable: const Money.vnd(15000000),
      );
      expect(created1, isTrue);
      final confirmed1 = await ctrl1.confirmStep1WithBiometric();
      expect(confirmed1, isTrue);
      expect(
        container.read(microClaimControllerProvider(key1)).claimCase?.status,
        equals(MicroClaimStatus.settledStep1Instant),
      );

      // Flow B: Step 2 decline -> 72h hold -> garage invoice settle
      const key2 = (bookingId: 'bk_mc_step2', activeRole: UserRole.renter);
      final sub2 = container.listen(
        microClaimControllerProvider(key2),
        (_, _) {},
      );
      addTearDown(sub2.close);
      final ctrl2 = container.read(microClaimControllerProvider(key2).notifier);
      await ctrl2.initialize(bookingStatusApi: 'IN_PROGRESS');
      await ctrl2.submitProposal(
        bookingStatusApi: 'IN_PROGRESS',
        depositOrPreAuthAvailable: const Money.vnd(10000000),
      );
      expect(await ctrl2.declineToStep2Hold72hWithBiometric(), isTrue);
      expect(
        container.read(microClaimControllerProvider(key2)).claimCase?.status,
        equals(MicroClaimStatus.holding72hForGarageQuote),
      );
      final invOk = await ctrl2.submitGarageInvoice(
        invoiceCode: 'INV-2026',
        garageName: 'Garage Q2',
        invoiceAmount: const Money.vnd(1400000),
        wormEvidenceSha256: 'e' * 64,
      );
      expect(invOk, isTrue);
      final settledCase = container
          .read(microClaimControllerProvider(key2))
          .claimCase!;
      expect(
        settledCase.status,
        equals(MicroClaimStatus.settledStep2GarageInvoice),
      );
      expect(settledCase.settledAmount, equals(const Money.vnd(1400000)));
      expect(
        settledCase.releasedDepositAmount,
        equals(const Money.vnd(8600000)),
      );
    });

    testWidgets(
      'MicroClaimChatCard renders in vi/en & MicroClaimScreen blocks on Exclusion Matrix and runs Step 2',
      (tester) async {
        final sampleCase = MicroClaimCaseEntity(
          claimId: 'mc_gold_1',
          bookingId: 'bk_gold_mc',
          bookingStatusApi: 'SETTLEMENT_WINDOW_24H',
          selectedItem: sampleItem,
          exclusionFactorsChecked: const <MicroClaimExclusionFactor>{},
          step: MicroClaimStep.step2GarageHold72h,
          status: MicroClaimStatus.holding72hForGarageQuote,
          depositOrPreAuthAvailable: const Money.vnd(15000000),
          maxCapApplied: const Money.vnd(2000000),
          garageHoldHours: 72,
          evidencePhotoSha256: 'a' * 64,
          createdAtUtc: DateTime.utc(2026, 12, 13, 10),
          heldAmountForGarage: const Money.vnd(2000000),
          releasedDepositAmount: const Money.vnd(13000000),
          biometricProofToken: 'bio_ok',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: <Widget>[
                    MicroClaimChatCard(claimCase: sampleCase, localeCode: 'vi'),
                    MicroClaimChatCard(claimCase: sampleCase, localeCode: 'en'),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Quick Micro-Claim 2 bước'), findsOneWidget);
        expect(
          find.textContaining('Quick Micro-Claim (2-Step)'),
          findsOneWidget,
        );

        // MicroClaimScreen Exclusion Matrix -> triggers block & routes to Dispute Center
        var routedToDispute = false;
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
              biometricReauthServiceProvider.overrideWithValue(
                createTestBiometricReauthService(),
              ),
            ],
            child: MaterialApp(
              home: MicroClaimScreen(
                bookingId: 'bk_mc_ui',
                onNavigateToDisputeCenter: () => routedToDispute = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final scroll = find.byType(Scrollable).first;
        final adasCheck = find.byKey(
          const Key('micro_claim_exclusion_ADAS_SENSOR_CAMERA_RADAR_ZONE'),
        );
        await tester.scrollUntilVisible(adasCheck, 200, scrollable: scroll);
        await tester.ensureVisible(adasCheck);
        await tester.pumpAndSettle();
        await tester.tap(adasCheck);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('micro_claim_exclusion_blocked_banner')),
          findsOneWidget,
        );
        final escalateBtn = find.byKey(
          const Key('micro_claim_escalate_to_dispute_button'),
        );
        await tester.ensureVisible(escalateBtn);
        await tester.pumpAndSettle();
        await tester.tap(escalateBtn);
        await tester.pumpAndSettle();
        expect(routedToDispute, isTrue);

        // Uncheck exclusion -> create proposal -> decline to Step 2 72h hold
        await tester.scrollUntilVisible(adasCheck, -200, scrollable: scroll);
        await tester.ensureVisible(adasCheck);
        await tester.pumpAndSettle();
        await tester.tap(adasCheck);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('micro_claim_exclusion_blocked_banner')),
          findsNothing,
        );
        final createBtn = find.byKey(
          const Key('micro_claim_create_proposal_button'),
        );
        await tester.scrollUntilVisible(createBtn, 200, scrollable: scroll);
        await tester.ensureVisible(createBtn);
        await tester.pumpAndSettle();
        await tester.tap(createBtn);
        await tester.pumpAndSettle();

        final declineBtn = find.byKey(
          const Key('micro_claim_decline_step2_button'),
        );
        await tester.scrollUntilVisible(declineBtn, -200, scrollable: scroll);
        await tester.ensureVisible(declineBtn);
        await tester.pumpAndSettle();
        await tester.tap(declineBtn);
        await tester.pumpAndSettle();

        final invoiceCard = find.byKey(
          const Key('micro_claim_garage_invoice_card'),
        );
        await tester.scrollUntilVisible(invoiceCard, 200, scrollable: scroll);
        expect(invoiceCard, findsOneWidget);
      },
    );
  });
}
