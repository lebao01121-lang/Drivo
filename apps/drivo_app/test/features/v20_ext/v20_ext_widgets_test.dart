import 'package:drivo_app/features/b2b_driver/b2b_driver_feature_exports.dart';
import 'package:drivo_app/features/chauffeur/chauffeur_feature_exports.dart';
import 'package:drivo_app/features/owner/pricing/presentation/owner_pricing_screen.dart';
import 'package:drivo_app/features/owner/tracking/presentation/owner_tracking_screen.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrapApp(
  Widget child, {
  DrivoUiRole role = DrivoUiRole.renter,
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  Locale locale = DrivoLocales.vi,
}) {
  return ProviderScope(
    child: MaterialApp(
      locale: locale,
      supportedLocales: DrivoLocales.supported,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        DrivoL10n.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: DrivoTheme.forRole(role, brightness: brightness),
      builder: (context, inner) {
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: inner ?? const SizedBox.shrink(),
        );
      },
      home: child,
    ),
  );
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  final listScrollable = find
      .descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.scrollUntilVisible(target, 220, scrollable: listScrollable);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void main() {
  group('Alchemist-Ready V2.0 Golden Export Cards (VI/EN · Light/Dark · 1.35x · 344px)', () {
    testWidgets(
      'ChauffeurEmptyLegCard renders overflow-safe across VI/EN Light/Dark 1.35x at 344px',
      (tester) async {
        for (final scenario
            in <
              ({
                String locale,
                Brightness brightness,
                double scale,
                EmptyLegMatchMode mode,
              })
            >[
              (
                locale: 'vi',
                brightness: Brightness.light,
                scale: 1.0,
                mode: EmptyLegMatchMode.manualConciergePilot,
              ),
              (
                locale: 'en',
                brightness: Brightness.dark,
                scale: 1.0,
                mode: EmptyLegMatchMode.autoMatch,
              ),
              (
                locale: 'vi',
                brightness: Brightness.light,
                scale: 1.35,
                mode: EmptyLegMatchMode.manualConciergePilot,
              ),
              (
                locale: 'en',
                brightness: Brightness.dark,
                scale: 1.35,
                mode: EmptyLegMatchMode.autoMatch,
              ),
            ]) {
          await tester.pumpWidget(
            _wrapApp(
              Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(
                    width: 344,
                    child: ChauffeurEmptyLegCard(
                      routeTitle: scenario.locale == 'en'
                          ? 'Vung Tau → Ho Chi Minh City (SGN)'
                          : 'Vũng Tàu → TP.HCM (SGN)',
                      dropoffSubtitle: scenario.locale == 'en'
                          ? 'District 1 / Tan Son Nhat Airport'
                          : 'Quận 1 / Sân bay Tân Sơn Nhất',
                      vehicleTitle: 'Kia Carnival Signature 7 chỗ',
                      licensePlate: '51B-238.91',
                      enterpriseName: 'Vận tải Hành khách Sài Gòn Xanh',
                      gpkdNumber: 'GPKD-VT-79-2025-0881',
                      contractBadgeCode: 'PH-HD-79-8821',
                      driverName: 'Nguyễn Thành Công',
                      driverContinuousMinutes: 95,
                      driverDailyMinutes: 260,
                      outboundStandardFare: const Money.vnd(2600000),
                      emptyLegCharterFare: const Money.vnd(1350000),
                      matchMode: scenario.mode,
                      seatsCapacity: 7,
                      departureWindowLabel: '13/12/2026 14:00',
                      localeCode: scenario.locale,
                      onBookCharter: () {},
                    ),
                  ),
                ),
              ),
              brightness: scenario.brightness,
              textScale: scenario.scale,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('51B-238.91'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'B2bDriverTripCard renders overflow-safe across VI/EN Light/Dark 1.35x at 344px',
      (tester) async {
        for (final scenario
            in <({String locale, Brightness brightness, double scale})>[
              (locale: 'vi', brightness: Brightness.light, scale: 1.0),
              (locale: 'en', brightness: Brightness.dark, scale: 1.0),
              (locale: 'vi', brightness: Brightness.light, scale: 1.35),
              (locale: 'en', brightness: Brightness.dark, scale: 1.35),
            ]) {
          await tester.pumpWidget(
            _wrapApp(
              Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(
                    width: 344,
                    child: B2bDriverTripCard(
                      bookingCode: 'B2B-2026-4410',
                      companyName: 'Công ty Cổ phần Công nghệ Hoàng Long',
                      companyTaxCode: '0315228899',
                      costCenterCode: 'CC-SALES-SGN',
                      costCenterName: 'Khối Kinh doanh Miền Nam',
                      vehicleTitle: 'VinFast VF 8 Plus 2025',
                      licensePlate: '51K-882.19',
                      vatReadinessTier: B2bVatReadinessTier.legalEntityFleet,
                      tripStatus: B2bTripStatus.readyForHandover,
                      scheduleLabel: '13/12/2026 – 15/12/2026',
                      pickupLocation: 'Tòa nhà Bitexco, Quận 1',
                      corporateBilledAmount: const Money.vnd(3240000),
                      personalExcessAmount: const Money.vnd(250000),
                      creditAvailableAmount: const Money.vnd(167600000),
                      creditLimitAmount: const Money.vnd(250000000),
                      personalKycVerified: true,
                      hasTier2DigitalKey: true,
                      handoverPointsCaptured: 16,
                      localeCode: scenario.locale,
                      onStartHandover: () {},
                      onOpenDigitalKey: () {},
                    ),
                  ),
                ),
              ),
              brightness: scenario.brightness,
              textScale: scenario.scale,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('CC-SALES-SGN'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group(
    'WS 3 — Chauffeur, Empty-Leg, RFQ & Driver Dispatch Screen Widget Tests',
    () {
      testWidgets(
        'ChauffeurBookingScreen edits passenger manifest, previews VI/EN contract & books TGTT',
        (tester) async {
          await tester.pumpWidget(_wrapApp(const ChauffeurBookingScreen()));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('chauffeur_nd158_banner')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('chauffeur_yellow_plate_badge')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('chauffeur_driver_hours_indicator')),
            findsOneWidget,
          );

          // Add a passenger to mandatory manifest
          final nameField = find.byKey(const Key('manifest_pax_name_field'));
          await _scrollTo(tester, nameField);
          await tester.enterText(nameField, 'Phạm Thu Trang');
          await tester.enterText(
            find.byKey(const Key('manifest_pax_doc_field')),
            '0790***5544',
          );
          final addBtn = find.byKey(const Key('manifest_add_pax_btn'));
          await _scrollTo(tester, addBtn);
          await tester.tap(addBtn);
          await tester.pumpAndSettle();
          expect(find.text('Phạm Thu Trang'), findsOneWidget);

          // Toggle bilingual contract to EN
          final langToggle = find.byKey(const Key('contract_lang_toggle_chip'));
          await _scrollTo(tester, langToggle);
          await tester.tap(langToggle);
          await tester.pumpAndSettle();
          expect(
            find.textContaining('Electronic Passenger Transport Contract'),
            findsWidgets,
          );

          // Submit yellow-plate TGTT booking
          final submitBtn = find.byKey(
            const Key('chauffeur_submit_booking_btn'),
          );
          await _scrollTo(tester, submitBtn);
          await tester.tap(submitBtn);
          await tester.pumpAndSettle();

          await tester.drag(find.byType(ListView).first, const Offset(0, 1400));
          await tester.pumpAndSettle();
          expect(
            find.textContaining('Đã khởi tạo đơn Có tài xế'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'EmptyLegScreen enforces WHOLE_VEHICLE_CHARTER_ONLY, filters provinces & books charter',
        (tester) async {
          await tester.pumpWidget(_wrapApp(const EmptyLegScreen()));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('empty_leg_whole_vehicle_guard_banner')),
            findsOneWidget,
          );
          expect(find.byType(ChauffeurEmptyLegCard), findsWidgets);

          await tester.tap(find.byKey(const Key('empty_leg_city_HAN')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('empty_leg_card_el-han-halong-02')),
            findsOneWidget,
          );

          // Book whole vehicle charter
          final charterBtn = find.text('Đặt nguyên xe').first;
          await _scrollTo(tester, charterBtn);
          await tester.tap(charterBtn);
          await tester.pumpAndSettle();
          expect(find.text('Đã đặt nguyên xe'), findsOneWidget);
        },
      );

      testWidgets(
        'RfqEventsScreen submits multi-stop RFQ and awards 1 yellow-plate bid -> TGTT',
        (tester) async {
          await tester.pumpWidget(_wrapApp(const RfqEventsScreen()));
          await tester.pumpAndSettle();

          await tester.enterText(
            find.byKey(const Key('rfq_title_field')),
            'Đoàn hội thảo đối tác Quận 1',
          );
          final submitBtn = find.byKey(const Key('rfq_submit_btn'));
          await _scrollTo(tester, submitBtn);
          await tester.tap(submitBtn);
          await tester.pumpAndSettle();

          final selectBidBtn = find.byKey(
            const Key('select_rfq_bid_bid-sgn-01'),
          );
          await _scrollTo(tester, selectBidBtn);
          await tester.tap(selectBidBtn);
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('rfq_converted_rfq-2026-001')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'ChauffeurDriverDispatchScreen enforces 4h/10h guard and completes Pickup -> Start -> Complete',
        (tester) async {
          await tester.pumpWidget(
            _wrapApp(
              const ChauffeurDriverDispatchScreen(),
              role: DrivoUiRole.owner,
            ),
          );
          await tester.pumpAndSettle();

          // Try accepting order 2 (driver over 4h limit) -> blocked!
          final overLimitBtn = find.byKey(
            const Key('dispatch_action_dsp-2026-102_ACCEPTED'),
          );
          await _scrollTo(tester, overLimitBtn);
          await tester.tap(overLimitBtn);
          await tester.pumpAndSettle();
          await tester.drag(find.byType(ListView).first, const Offset(0, 800));
          await tester.pumpAndSettle();
          expect(
            find.textContaining('vượt giới hạn lái xe liên tục'),
            findsWidgets,
          );

          // Advance order 1 through full lifecycle
          for (final nextApi in const <String>[
            'ACCEPTED',
            'ARRIVED_PICKUP',
            'IN_TRIP',
            'COMPLETED',
          ]) {
            final btn = find.byKey(
              Key('dispatch_action_dsp-2026-101_$nextApi'),
            );
            await _scrollTo(tester, btn);
            await tester.tap(btn);
            await tester.pumpAndSettle();
          }
          expect(find.text('Chuyến đã hoàn thành'), findsOneWidget);
        },
      );
    },
  );

  group('WS 4 — B2bDriverHubScreen Widget Tests', () {
    testWidgets(
      'B2bDriverHubScreen accepts invite, completes personal BR-01 KYC & runs 16+ pt Handover + Key handoff',
      (tester) async {
        final handoverNavs = <String>[];
        final keyNavs = <String>[];
        await tester.pumpWidget(
          _wrapApp(
            B2bDriverHubScreen(
              onNavigateHandover: handoverNavs.add,
              onNavigateDigitalKey: keyNavs.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Accept corporate invitation
        final acceptBtn = find.byKey(
          const Key('b2b_accept_invite_b2b-inv-2026-01'),
        );
        await _scrollTo(tester, acceptBtn);
        await tester.tap(acceptBtn);
        await tester.pumpAndSettle();

        // 2. Complete personal NFC CCCD + Liveness + GPLX (BR-01)
        final kycBtn = find.byKey(const Key('b2b_complete_personal_kyc_btn'));
        await _scrollTo(tester, kycBtn);
        await tester.tap(kycBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('b2b_kyc_verified_text')), findsOneWidget);

        // Verify corporate credit limit card renders
        final creditCard = find.byKey(const Key('b2b_credit_limit_card'));
        await _scrollTo(tester, creditCard);
        expect(creditCard, findsOneWidget);

        // 3. Launch Tier-2 Digital Key handoff & 16+ pt Check-in
        final keyBtn = find.text('Mở Chìa khóa số').first;
        await _scrollTo(tester, keyBtn);
        await tester.tap(keyBtn);
        await tester.pumpAndSettle();
        expect(keyNavs, contains('bk-b2b-2026-01'));

        final checkInBtn = find.text('Check-in 16+ điểm').first;
        await _scrollTo(tester, checkInBtn);
        await tester.tap(checkInBtn);
        await tester.pumpAndSettle();
        expect(handoverNavs, contains('bk-b2b-2026-01'));
      },
    );
  });

  group(
    'WS 5 & WS 2 — Upgraded Owner Pricing & Tracking Screen Widget Tests',
    () {
      testWidgets(
        'OwnerPricingScreen renders Giá gợi ý tối ưu doanh thu card, toggles auto-adjust & applies 1-tap',
        (tester) async {
          await tester.pumpWidget(
            _wrapApp(const OwnerPricingScreen(), role: DrivoUiRole.owner),
          );
          await tester.pumpAndSettle();

          final dynamicCard = find.byKey(
            const Key('dynamic_pricing_suggestion_card'),
          );
          await _scrollTo(tester, dynamicCard);
          expect(dynamicCard, findsOneWidget);
          expect(
            find.byKey(const Key('dynamic_pricing_freeze_notice')),
            findsOneWidget,
          );

          final autoSwitch = find.byKey(
            const Key('dynamic_pricing_auto_adjust_switch'),
          );
          await _scrollTo(tester, autoSwitch);
          await tester.tap(autoSwitch);
          await tester.pumpAndSettle();

          final applyBtn = find.byKey(const Key('apply_dynamic_pricing_btn'));
          await _scrollTo(tester, applyBtn);
          await tester.tap(applyBtn);
          await tester.pumpAndSettle();
          expect(find.textContaining('Đã áp dụng giá gợi ý'), findsWidgets);
        },
      );

      testWidgets(
        'OwnerTrackingScreen renders Dual-GPS Health Panel, simulates wire-cut -> SOC L4 <10m SLA & Police Pack',
        (tester) async {
          await tester.pumpWidget(
            _wrapApp(const OwnerTrackingScreen(), role: DrivoUiRole.owner),
          );
          await tester.pumpAndSettle();

          final dualPanel = find.byKey(
            const Key('owner_dual_gps_health_panel'),
          );
          await _scrollTo(tester, dualPanel);
          expect(dualPanel, findsOneWidget);
          expect(
            find.byKey(const Key('dual_gps_primary_wired_row')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('dual_gps_secondary_hidden_row')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('dual_gps_hidden_privacy_notice')),
            findsOneWidget,
          );

          final wireCutBtn = find.byKey(
            const Key('tracking_sim_dual_gps_wirecut_btn'),
          );
          await _scrollTo(tester, wireCutBtn);
          await tester.tap(wireCutBtn);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));

          final socCard = find.byKey(const Key('soc_l4_sla_tracker_card'));
          await _scrollTo(tester, socCard);
          expect(socCard, findsOneWidget);

          final ackBtn = find.byKey(const Key('soc_l4_ack_btn'));
          await _scrollTo(tester, ackBtn);
          await tester.tap(ackBtn);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));

          final packBtn = find.byKey(
            const Key('soc_l4_export_police_pack_btn'),
          );
          await _scrollTo(tester, packBtn);
          await tester.tap(packBtn);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.text('Đã xuất Hồ sơ Công an'), findsOneWidget);
        },
      );
    },
  );
}
