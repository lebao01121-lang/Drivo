import 'package:drivo_app/core/config/system_config_provider.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/features/disputes/application/dispute_controller.dart';
import 'package:drivo_app/features/disputes/data/repositories/dispute_repository_impl.dart';
import 'package:drivo_app/features/disputes/domain/entities/dispute_entities.dart';
import 'package:drivo_app/features/disputes/domain/usecases/dispute_usecases.dart';
import 'package:drivo_app/features/disputes/presentation/dispute_center_screen.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  const policy = DisputePolicyConfig(
    hiddenDamageWindowHours: 24,
    appealSlaHours: 48,
    maxAppealCount: 1,
    lossOfUseDailyRatio: 0.5,
    lossOfUseMaxDaysCap: 5,
    lossOfUseMaxDepositPercentCap: 0.5,
  );

  final sampleEvidence = <DisputeEvidenceItem>[
    DisputeEvidenceItem(
      mediaId: 'worm_01',
      mediaType: DisputeEvidenceMediaType.photo,
      sha256Hash:
          '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08',
      serverTimestampUtc: DateTime.utc(2026, 12, 13, 8),
      caption: 'Vết trầy gầm xe',
    ),
  ];

  group(
    'DisputeWindowValidator & LossOfUseCalculator (BR-04, BR-06, BR-07)',
    () {
      const validator = DisputeWindowValidator();
      const louCalc = LossOfUseCalculator();
      final checkoutAt = DateTime.utc(2026, 12, 13, 6);

      test(
        'validates 24h hidden-damage window, status, description & evidence',
        () {
          expect(
            validator
                .validateFiling(
                  bookingStatusApi: 'COMPLETED',
                  checkoutCompletedAtUtc: checkoutAt,
                  nowUtc: checkoutAt.add(const Duration(hours: 2)),
                  policy: policy,
                  description: 'Hư hỏng kín dưới gầm cản trước phải',
                  evidenceItems: sampleEvidence,
                )
                .isFailure,
            isTrue,
          );

          // Expired > 24h
          expect(
            validator
                .validateFiling(
                  bookingStatusApi: 'SETTLEMENT_WINDOW_24H',
                  checkoutCompletedAtUtc: checkoutAt,
                  nowUtc: checkoutAt.add(const Duration(hours: 25)),
                  policy: policy,
                  description: 'Hư hỏng kín dưới gầm cản trước phải',
                  evidenceItems: sampleEvidence,
                )
                .isFailure,
            isTrue,
          );

          // Description too short
          expect(
            validator
                .validateFiling(
                  bookingStatusApi: 'SETTLEMENT_WINDOW_24H',
                  checkoutCompletedAtUtc: checkoutAt,
                  nowUtc: checkoutAt.add(const Duration(hours: 5)),
                  policy: policy,
                  description: 'Xước nhẹ',
                  evidenceItems: sampleEvidence,
                )
                .isFailure,
            isTrue,
          );

          // Missing WORM evidence
          expect(
            validator
                .validateFiling(
                  bookingStatusApi: 'SETTLEMENT_WINDOW_24H',
                  checkoutCompletedAtUtc: checkoutAt,
                  nowUtc: checkoutAt.add(const Duration(hours: 5)),
                  policy: policy,
                  description:
                      'Hư hỏng kín dưới gầm cản trước phải có ảnh đối chiếu',
                  evidenceItems: const <DisputeEvidenceItem>[],
                )
                .isFailure,
            isTrue,
          );

          // Valid within 24h
          expect(
            validator
                .validateFiling(
                  bookingStatusApi: 'SETTLEMENT_WINDOW_24H',
                  checkoutCompletedAtUtc: checkoutAt,
                  nowUtc: checkoutAt.add(const Duration(hours: 12)),
                  policy: policy,
                  description:
                      'Phát hiện nứt cản gầm sau khi nâng cầu kiểm tra',
                  evidenceItems: sampleEvidence,
                )
                .isSuccess,
            isTrue,
          );
        },
      );

      test('validates 1-time appeal within SLA & blocks 2nd appeal', () {
        final now = DateTime.utc(2026, 12, 14, 10);
        final resolved = DisputeCaseEntity(
          disputeId: 'dsp_1',
          bookingId: 'bk_1',
          filedByRole: 'owner',
          category: DisputeCategory.hiddenUnderbodyDamage,
          status: DisputeCaseStatus.resolved,
          description: 'Móp gầm dưới cửa phải',
          frozenDeposit: const Money.vnd(15000000),
          filedWithinWindow: true,
          createdAtUtc: checkoutAt,
          checkoutCompletedAtUtc: checkoutAt,
          evidenceItems: sampleEvidence,
          appealCount: 0,
          maxAppealCount: 1,
          resolution: DisputeResolutionEntity(
            resolvedByAdminId: 'admin_1',
            resolvedAtUtc: now.subtract(const Duration(hours: 2)),
            renterLiability: const Money.vnd(3000000),
            ownerAward: const Money.vnd(3000000),
            depositRefundToRenter: const Money.vnd(12000000),
            rationaleVi: 'Đối chiếu ảnh WORM xác nhận vết mới.',
            appealDeadlineUtc: now.add(const Duration(hours: 46)),
          ),
        );

        // Valid 1st appeal
        expect(
          validator
              .validateOneTimeAppeal(
                dispute: resolved,
                nowUtc: now,
                appealReason:
                    'Đề nghị đối chiếu lại video Check-in góc cản phải',
              )
              .isSuccess,
          isTrue,
        );

        // Blocks 2nd appeal
        expect(
          validator
              .validateOneTimeAppeal(
                dispute: resolved.copyWith(appealCount: 1),
                nowUtc: now,
                appealReason: 'Kháng nghị lần thứ 2 không hợp lệ',
              )
              .isFailure,
          isTrue,
        );

        // Blocks after SLA expired
        expect(
          validator
              .validateOneTimeAppeal(
                dispute: resolved,
                nowUtc: now.add(const Duration(hours: 50)),
                appealReason: 'Kháng nghị sau khi hết SLA 48 giờ',
              )
              .isFailure,
          isTrue,
        );
      });

      test(
        'LossOfUseCalculator enforces max days cap & deposit percent cap',
        () {
          // 10 days requested -> capped at 5 days * 1,000,000 * 0.5 = 2,500,000
          // deposit cap = 50% of 4,000,000 = 2,000,000 -> final = 2,000,000!
          final res = louCalc.calculate(
            repairDays: 10,
            dailyBaseRate: const Money.vnd(1000000),
            depositGuarantee: const Money.vnd(4000000),
            policy: policy,
          );
          expect(res.isSuccess, isTrue);
          final value = (res as Success<LossOfUseBreakdown>).value;
          expect(value.cappedRepairDays, equals(5));
          expect(value.rawLossOfUse, equals(const Money.vnd(2500000)));
          expect(value.finalCappedLossOfUse, equals(const Money.vnd(2000000)));

          expect(
            louCalc
                .calculate(
                  repairDays: -1,
                  dailyBaseRate: const Money.vnd(1000000),
                  depositGuarantee: const Money.vnd(15000000),
                  policy: policy,
                )
                .isFailure,
            isTrue,
          );
        },
      );
    },
  );

  group('DisputeController & DisputeCenterScreen', () {
    test(
      'files 24h dispute, freezes deposit & processes 1-time appeal',
      () async {
        final apiClient = createOfflineTestApiClient();
        late DisputeRepositoryImpl repo;
        final container = ProviderContainer(
          overrides: [
            disputeRepositoryProvider.overrideWith((ref) {
              repo = DisputeRepositoryImpl(
                apiClient: apiClient,
                readSystemConfig: () => ref.read(systemConfigProvider),
              );
              return repo;
            }),
          ],
        );
        addTearDown(container.dispose);

        const key = (bookingId: 'bk_dsp_01', activeRole: UserRole.owner);
        final sub = container.listen(disputeControllerProvider(key), (_, _) {});
        addTearDown(sub.close);
        final ctrl = container.read(disputeControllerProvider(key).notifier);
        await ctrl.initialize(
          dailyBaseRate: const Money.vnd(900000),
          depositGuarantee: const Money.vnd(15000000),
        );

        ctrl.selectCategory(DisputeCategory.hiddenUnderbodyDamage);
        ctrl.updateRepairDays(
          days: 3,
          dailyBaseRate: const Money.vnd(900000),
          depositGuarantee: const Money.vnd(15000000),
        );
        ctrl.attachWormEvidence(sampleEvidence.first);

        final filed = await ctrl.fileHiddenDamageDispute(
          bookingStatusApi: 'SETTLEMENT_WINDOW_24H',
          description: 'Nứt tấm chắn gầm động cơ phát hiện trong cửa sổ 24h',
          frozenDeposit: const Money.vnd(15000000),
          checkoutCompletedAtUtc: DateTime.now().toUtc().subtract(
            const Duration(hours: 2),
          ),
          dailyBaseRate: const Money.vnd(900000),
        );
        expect(filed, isTrue);
        final currentCase = container
            .read(disputeControllerProvider(key))
            .disputeCase!;
        expect(currentCase.isDepositFrozen, isTrue);

        // Simulate Admin resolution then submit 1-time appeal
        final now = DateTime.now().toUtc();
        final resolved = currentCase.copyWith(
          status: DisputeCaseStatus.resolved,
          resolution: DisputeResolutionEntity(
            resolvedByAdminId: 'admin_ops_1',
            resolvedAtUtc: now,
            renterLiability: const Money.vnd(1800000),
            ownerAward: const Money.vnd(1800000),
            depositRefundToRenter: const Money.vnd(13200000),
            rationaleVi:
                'Phân bổ chi phí thay tấm chắn gầm theo chứng cứ WORM.',
            appealDeadlineUtc: now.add(const Duration(hours: 48)),
            lossOfUse: container
                .read(disputeControllerProvider(key))
                .lossOfUsePreview,
          ),
        );
        repo.cacheAdminResolutionForPreview(
          bookingId: 'bk_dsp_01',
          resolvedCase: resolved,
        );
        await ctrl.initialize(
          dailyBaseRate: const Money.vnd(900000),
          depositGuarantee: const Money.vnd(15000000),
        );

        final appealed = await ctrl.submitAppeal(
          appealReason: 'Bổ sung báo giá xưởng chính hãng và ảnh WORM gầm xe',
        );
        expect(appealed, isTrue);
        expect(
          container
              .read(disputeControllerProvider(key))
              .disputeCase
              ?.appealCount,
          equals(1),
        );
      },
    );

    testWidgets(
      'DisputeCenterScreen attaches WORM evidence and submits dispute',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
            ],
            child: const MaterialApp(
              home: DisputeCenterScreen(bookingId: 'bk_dsp_ui'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final listScrollable = find.byType(Scrollable).first;
        expect(
          find.byKey(const Key('dispute_frozen_deposit_banner')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('dispute_description_field')),
          'Phát hiện móp gầm trước phải khi kiểm tra trong cửa sổ 24h',
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('dispute_add_photo_evidence_button')),
          200,
          scrollable: listScrollable,
        );
        await tester.tap(
          find.byKey(const Key('dispute_add_photo_evidence_button')),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('dispute_loss_of_use_card')),
          200,
          scrollable: listScrollable,
        );
        expect(
          find.byKey(const Key('dispute_loss_of_use_card')),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.byKey(const Key('dispute_submit_button')),
          -200,
          scrollable: listScrollable,
        );
        await tester.tap(find.byKey(const Key('dispute_submit_button')));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('dispute_case_detail_card')),
          -200,
          scrollable: listScrollable,
        );
        expect(
          find.byKey(const Key('dispute_case_detail_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('dispute_sla_timeline_card')),
          findsOneWidget,
        );
      },
    );

    test('DisputeSlaEvaluator computes per-stage countdown & auto-executes deposit split / Pre-auth capture on expiry', () async {
      const slaEval = DisputeSlaEvaluator();
      final checkoutAt = DateTime.utc(2026, 12, 13, 6);
      final createdAt = checkoutAt.add(const Duration(hours: 2));
      final resolvedAt = createdAt.add(const Duration(hours: 30));
      final appealDeadline = resolvedAt.add(const Duration(hours: 48));

      final baseCase = DisputeCaseEntity(
        disputeId: 'dsp_sla_1',
        bookingId: 'bk_sla_1',
        filedByRole: 'owner',
        category: DisputeCategory.exteriorScratch,
        status: DisputeCaseStatus.resolved,
        description: 'Trầy xước nặng cản trước phải sau khi trả xe',
        frozenDeposit: const Money.vnd(10000000),
        filedWithinWindow: true,
        createdAtUtc: createdAt,
        checkoutCompletedAtUtc: checkoutAt,
        evidenceItems: sampleEvidence,
        appealCount: 0,
        maxAppealCount: 1,
        isPreAuthGuarantee: true,
        resolution: DisputeResolutionEntity(
          resolvedByAdminId: 'admin_sla',
          resolvedAtUtc: resolvedAt,
          renterLiability: const Money.vnd(3500000),
          ownerAward: const Money.vnd(3500000),
          depositRefundToRenter: const Money.vnd(6500000),
          rationaleVi: 'Phân bổ chi phí theo ảnh WORM.',
          appealDeadlineUtc: appealDeadline,
        ),
      );

      // Before appeal SLA expiry -> active oneTimeAppeal with positive countdown
      final active = slaEval.evaluate(
        dispute: baseCase,
        policy: policy,
        nowUtc: resolvedAt.add(const Duration(hours: 12)),
      );
      expect(active.currentStage, equals(DisputeSlaStage.oneTimeAppeal));
      expect(active.autoExecuteTriggered, isFalse);
      expect(active.activeRemaining, equals(const Duration(hours: 36)));
      expect(active.stages.length, equals(5));

      // After appeal SLA expiry -> auto-executes Pre-auth capture & release!
      final expired = slaEval.evaluate(
        dispute: baseCase,
        policy: policy,
        nowUtc: appealDeadline.add(const Duration(minutes: 5)),
      );
      expect(
        expired.currentStage,
        equals(DisputeSlaStage.autoExecuteSettlement),
      );
      expect(expired.autoExecuteTriggered, isTrue);
      expect(
        expired.autoExecuteMode,
        equals(DisputeAutoExecuteMode.preAuthCaptureAndRelease),
      );
      expect(expired.autoExecuteSummaryVi, contains('Pre-auth'));

      // Controller refreshSlaTimeline marks autoExecutedAtUtc when expired
      final container = ProviderContainer(
        overrides: [
          drivoApiClientProvider.overrideWithValue(
            createOfflineTestApiClient(),
          ),
        ],
      );
      addTearDown(container.dispose);
      const key = (bookingId: 'bk_sla_ctrl', activeRole: UserRole.owner);
      final sub = container.listen(disputeControllerProvider(key), (_, _) {});
      addTearDown(sub.close);
      final ctrl = container.read(disputeControllerProvider(key).notifier);
      await ctrl.initialize(
        dailyBaseRate: const Money.vnd(900000),
        depositGuarantee: const Money.vnd(15000000),
      );
      ctrl.setPreAuthGuaranteeMode(true);
      ctrl.attachWormEvidence(sampleEvidence.first);
      await ctrl.fileHiddenDamageDispute(
        bookingStatusApi: 'SETTLEMENT_WINDOW_24H',
        description: 'Trầy xước cản trước và cần kích hoạt SLA tự động',
        frozenDeposit: const Money.vnd(15000000),
        checkoutCompletedAtUtc: DateTime.now().toUtc().subtract(
          const Duration(hours: 2),
        ),
        dailyBaseRate: const Money.vnd(900000),
      );
      ctrl.refreshSlaTimeline();
      final st = container.read(disputeControllerProvider(key));
      expect(st.slaTimeline, isNotNull);
      expect(st.isPreAuthGuarantee, isTrue);
    });
  });
}
