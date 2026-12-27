import 'package:drivo_app/core/config/system_config_provider.dart';
import 'package:drivo_app/features/ev/application/ev_settlement_controller.dart';
import 'package:drivo_app/features/ev/domain/entities/ev_settlement_entities.dart';
import 'package:drivo_app/features/ev/domain/usecases/ev_soc_settlement_calculator.dart';
import 'package:drivo_app/features/ev/presentation/ev_soc_settlement_widget.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const calculator = EvSocSettlementCalculator();
  const policy = EvSettlementPolicyConfig(
    socTolerancePercent: 3,
    kwhUnitPriceVnd: Money.vnd(3858),
  );

  group('EvSocSettlementCalculator (BR-13)', () {
    test('returns 0 VND when |SoC_In - SoC_Out| <= tolerance (3%)', () {
      final res = calculator.calculate(
        const EvBatterySettlementInput(
          bookingId: 'bk_ev_01',
          vehicleName: 'VinFast VF 8',
          isVinFastWhitePlate: true,
          batteryCapacityKwh: 87.7,
          socInPercent: 80,
          socOutPercent: 77,
          policy: policy,
        ),
      );

      expect(res.isSuccess, isTrue);
      final value = (res as Success<EvBatterySettlementResult>).value;
      expect(value.withinTolerance, isTrue);
      expect(value.evBatteryFee, equals(Money.zero));
      expect(value.chargeableDeltaSocPercent, equals(0));
    });

    test('returns 0 VND when returned SoC is higher than Check-in SoC', () {
      final res = calculator.calculate(
        const EvBatterySettlementInput(
          bookingId: 'bk_ev_02',
          vehicleName: 'VinFast VF 7',
          isVinFastWhitePlate: true,
          batteryCapacityKwh: 75.3,
          socInPercent: 60,
          socOutPercent: 85,
          policy: policy,
        ),
      );

      expect(res.isSuccess, isTrue);
      final value = (res as Success<EvBatterySettlementResult>).value;
      expect(value.withinTolerance, isFalse);
      expect(value.evBatteryFee, equals(Money.zero));
    });

    test('calculates exact integer VND fee when deficit exceeds tolerance', () {
      // Delta = 85 - 70 = 15% of 87.7 kWh = 13.155 kWh * 3858 = 50751.99 -> 50752 VND
      final res = calculator.calculate(
        const EvBatterySettlementInput(
          bookingId: 'bk_ev_03',
          vehicleName: 'VinFast VF 8 Plus',
          isVinFastWhitePlate: true,
          batteryCapacityKwh: 87.7,
          socInPercent: 85,
          socOutPercent: 70,
          policy: policy,
        ),
      );

      expect(res.isSuccess, isTrue);
      final value = (res as Success<EvBatterySettlementResult>).value;
      expect(value.withinTolerance, isFalse);
      expect(value.chargeableDeltaSocPercent, equals(15));
      expect(value.evBatteryFee, equals(const Money.vnd(50752)));
    });

    test('validates capacity, SoC bounds, tolerance, and kWh price', () {
      expect(
        calculator
            .calculate(
              const EvBatterySettlementInput(
                bookingId: 'bk',
                vehicleName: 'EV',
                isVinFastWhitePlate: false,
                batteryCapacityKwh: 0,
                socInPercent: 80,
                socOutPercent: 70,
                policy: policy,
              ),
            )
            .isFailure,
        isTrue,
      );
      expect(
        calculator
            .calculate(
              const EvBatterySettlementInput(
                bookingId: 'bk',
                vehicleName: 'EV',
                isVinFastWhitePlate: false,
                batteryCapacityKwh: 60,
                socInPercent: 105,
                socOutPercent: 70,
                policy: policy,
              ),
            )
            .isFailure,
        isTrue,
      );
      expect(
        calculator
            .calculate(
              const EvBatterySettlementInput(
                bookingId: 'bk',
                vehicleName: 'EV',
                isVinFastWhitePlate: false,
                batteryCapacityKwh: 60,
                socInPercent: 80,
                socOutPercent: 70,
                policy: EvSettlementPolicyConfig(
                  socTolerancePercent: -1,
                  kwhUnitPriceVnd: Money.vnd(3858),
                ),
              ),
            )
            .isFailure,
        isTrue,
      );
      expect(
        calculator
            .calculate(
              const EvBatterySettlementInput(
                bookingId: 'bk',
                vehicleName: 'EV',
                isVinFastWhitePlate: false,
                batteryCapacityKwh: 60,
                socInPercent: 80,
                socOutPercent: 70,
                policy: EvSettlementPolicyConfig(
                  socTolerancePercent: 3,
                  kwhUnitPriceVnd: Money.vnd(-100),
                ),
              ),
            )
            .isFailure,
        isTrue,
      );
    });

    test('V-Green notice enforces no free charging badge invariant', () {
      expect(EvVGreenComplianceNotice.allowVGreenFreeChargingBadge, isFalse);
      final vinFastNotice = calculator.buildVGreenNotice(
        isVinFastWhitePlate: true,
      );
      final otherNotice = calculator.buildVGreenNotice(
        isVinFastWhitePlate: false,
      );
      expect(vinFastNotice.requiresOwnerAcknowledgement, isTrue);
      expect(otherNotice.requiresOwnerAcknowledgement, isFalse);
      expect(vinFastNotice.bulletPointsVi, isNotEmpty);
    });
  });

  group('EvSettlementController & Widgets', () {
    test(
      'controller uses dynamic SystemConfig & isolates state by role',
      () async {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        const renterKey = (
          bookingId: 'bk_ev_ctrl',
          activeRole: UserRole.renter,
        );
        const ownerKey = (bookingId: 'bk_ev_ctrl', activeRole: UserRole.owner);

        final initial = container.read(
          evSettlementControllerProvider(renterKey),
        );
        final config = container.read(systemConfigProvider);
        expect(
          initial.policy.kwhUnitPriceVnd.amount,
          equals(config.evKwhRateVnd),
        );
        expect(
          initial.policy.socTolerancePercent,
          equals(config.evSocTolerancePercent.toDouble()),
        );

        await container
            .read(evSettlementControllerProvider(renterKey).notifier)
            .recalculate(socInPercent: 90, socOutPercent: 88);
        expect(
          container
              .read(evSettlementControllerProvider(renterKey))
              .result
              ?.evBatteryFee,
          equals(Money.zero),
        );
        // Owner role state stays isolated.
        expect(
          container.read(evSettlementControllerProvider(ownerKey)).socInPercent,
          equals(85),
        );

        await container
            .read(evSettlementControllerProvider(renterKey).notifier)
            .recalculate(batteryCapacityKwh: -5);
        expect(
          container
              .read(evSettlementControllerProvider(renterKey))
              .errorMessage,
          isNotNull,
        );

        await container
            .read(evSettlementControllerProvider(renterKey).notifier)
            .acknowledgeVGreenLegalNotice();
        expect(
          container
              .read(evSettlementControllerProvider(renterKey))
              .vGreenAcknowledged,
          isTrue,
        );
      },
    );

    testWidgets(
      'EvSettlementScreen recalculates ΔSoC and shows V-Green dialog',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(home: EvSettlementScreen(bookingId: 'bk_ev_ui')),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Sạc miễn phí V-Green'), findsNothing);
        expect(find.byKey(const Key('ev_fee_result_text')), findsOneWidget);

        await tester.enterText(find.byKey(const Key('ev_soc_out_field')), '83');
        await tester.tap(find.byKey(const Key('ev_recalculate_button')));
        await tester.pumpAndSettle();
        expect(find.text('0đ'), findsOneWidget);

        await tester.tap(find.byKey(const Key('ev_open_vgreen_notice_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ev_vgreen_compliance_dialog')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('ev_vgreen_acknowledge_button')));
        await tester.pumpAndSettle();
        expect(find.text('Đã xem lưu ý V-Green'), findsOneWidget);

        // WS 6 EV Advanced Criteria card renders range, AC/DC port, kWh & policy without free V-Green badge
        final scroll = find.byType(Scrollable).first;
        final criteriaCard = find.byKey(const Key('ev_advanced_criteria_card'));
        await tester.scrollUntilVisible(criteriaCard, 200, scrollable: scroll);
        expect(criteriaCard, findsOneWidget);
        expect(find.textContaining('471 km'), findsOneWidget);
        expect(find.textContaining('AC Type 2 + DC CCS2'), findsOneWidget);
      },
    );

    test('WS 6 EvAdvancedSpec validates range/kWh and blocks forbidden V-Green free charging claims', () {
      expect(EvAdvancedSpec.allowVGreenFreeChargingBadge, isFalse);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      const key = (bookingId: 'bk_ev_spec', activeRole: UserRole.owner);
      final sub = container.listen(
        evSettlementControllerProvider(key),
        (_, _) {},
      );
      addTearDown(sub.close);
      final ctrl = container.read(evSettlementControllerProvider(key).notifier);

      // Rejects forbidden V-Green free charging claim
      final rejected = ctrl.updateEvAdvancedSpec(
        const EvAdvancedSpec(
          vehicleName: 'VinFast VF 7',
          wltpRangeKm: 431,
          chargingPortType: EvChargingPortType.ccs2DcFast,
          batteryCapacityKwh: 75.3,
          fastCharge10To80Minutes: 28,
          ownerChargingPolicyVi: 'Tặng gói miễn phí sạc tại trạm V-Green.',
          isVinFastWhitePlate: true,
        ),
      );
      expect(rejected, isFalse);

      // Accepts compliant EV advanced spec
      final accepted = ctrl.updateEvAdvancedSpec(
        const EvAdvancedSpec(
          vehicleName: 'VinFast VF 7 Plus',
          wltpRangeKm: 431,
          chargingPortType: EvChargingPortType.ccs2DcFast,
          batteryCapacityKwh: 75.3,
          fastCharge10To80Minutes: 28,
          ownerChargingPolicyVi: 'Khách thuê thanh toán phí sạc thực tế và đối soát ΔSoC theo cấu hình.',
          isVinFastWhitePlate: true,
        ),
      );
      expect(accepted, isTrue);
      expect(
        container.read(evSettlementControllerProvider(key)).evSpec.wltpRangeKm,
        equals(431),
      );
    });
  });
}
