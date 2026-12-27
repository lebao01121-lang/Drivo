import 'package:drivo_app/core/security/security_guard.dart';
import 'package:drivo_app/features/chauffeur/presentation/chauffeur_driver_dispatch_screen.dart';
import 'package:drivo_app/features/owner/calendar/data/owner_calendar_drift_store.dart';
import 'package:drivo_app/features/owner/fleet/application/fleet_controller.dart';
import 'package:drivo_app/features/owner/fleet/domain/fleet_role.dart';
import 'package:drivo_app/features/owner/onboarding_vneid/data/onboarding_repository_impl.dart';
import 'package:drivo_app/features/owner/onboarding_vneid/domain/onboarding_entities.dart';
import 'package:drivo_app/features/owner/onboarding_vneid/domain/onboarding_repository.dart';
import 'package:drivo_app/features/owner/owner_feature_exports.dart';
import 'package:drivo_app/features/owner/tracking/presentation/widgets/owner_dual_gps_health_panel.dart';
import 'package:drivo_app/features/owner/tracking/presentation/widgets/owner_tracking_map_canvas.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

const List<String> _bannedUiTerms = <String>[
  'ZOTO',
  'Ví Chủ xe',
  'Ví khách',
  'Nạp ví',
  'Ví Drivo',
  'giá cuối',
  '100%',
  'tuyệt đối',
  'triệt để',
  '0 rủi ro',
  'chuyển giao trách nhiệm phạt nguội',
];

void _expectComplianceClean(WidgetTester tester) {
  final allTexts = tester
      .widgetList<Text>(find.byType(Text))
      .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '')
      .join('\n');
  final lower = allTexts.toLowerCase();
  for (final term in _bannedUiTerms) {
    expect(
      lower,
      isNot(contains(term.toLowerCase())),
      reason: 'Phát hiện cụm từ bị cấm "$term" trong cây UI Chủ xe.',
    );
  }
  expect(
    RegExp(r'\bví\b', caseSensitive: false).hasMatch(allTexts),
    isFalse,
    reason: 'Không được hiển thị từ "Ví" trên các màn hình Chủ xe DRIVO.',
  );
  // Kiểm tra không có nút hành động ngắt máy xe từ xa
  expect(find.textContaining('Ngắt máy ngay'), findsNothing);
  expect(find.textContaining('Tắt máy ngay'), findsNothing);
  expect(find.textContaining('Kill switch'), findsNothing);
}

class _SpySecurityGuard implements SecurityGuard {
  final List<bool> secureModeCalls = <bool>[];

  @override
  RuntimeSecurityStatus get currentStatus => const RuntimeSecurityStatus(
    initialized: true,
    attestationProvider: 'c4-ops-spy',
    detectedThreats: <RuntimeThreatType>{},
    secureScreenActive: false,
  );

  @override
  Future<void> initialize(AppEnv env) async {}

  @override
  Future<String?> requestAppIntegrityToken() async => 'c4-ops-token';

  @override
  Future<void> setSensitiveScreenProtected(bool enabled) async {
    secureModeCalls.add(enabled);
  }
}

class _MockBiometricGateway extends Mock implements BiometricReauthGateway {}

final class _FixedFleetRoleNotifier extends OwnerActiveFleetRoleNotifier {
  _FixedFleetRoleNotifier(this._fixedRole);

  final FleetMemberRole _fixedRole;

  @override
  FleetMemberRole build() => _fixedRole;
}

Widget _wrapOwnerOps(
  Widget child, {
  Key? scopeKey,
  _SpySecurityGuard? spyGuard,
  BiometricReauthGateway? biometricGateway,
  FleetMemberRole? forceFleetRole,
}) {
  return ProviderScope(
    key: scopeKey ?? UniqueKey(),
    overrides: [
      ownerCalendarLocalStoreProvider.overrideWithValue(
        InMemoryOwnerCalendarStore(),
      ),
      if (spyGuard != null) securityGuardProvider.overrideWithValue(spyGuard),
      if (biometricGateway != null)
        biometricReauthGatewayProvider.overrideWithValue(biometricGateway),
      if (forceFleetRole != null)
        ownerActiveFleetRoleProvider.overrideWith(
          () => _FixedFleetRoleNotifier(forceFleetRole),
        ),
    ],
    child: MaterialApp(
      locale: DrivoLocales.vi,
      theme: DrivoTheme.forRole(DrivoUiRole.owner),
      supportedLocales: DrivoLocales.supported,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        DrivoL10n.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: child,
    ),
  );
}

Future<void> _scrollMainListTo(WidgetTester tester, Finder target) async {
  final listScrollable = find
      .descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.scrollUntilVisible(target, 240, scrollable: listScrollable);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Cluster 4 Owner Ops UI Redesign (8 Secondary Operations Screens)', () {
    testWidgets(
      '1. OwnerOnboardingVneidScreen: DrivoSecureScreenBadge, Law 122/2025 banner, 72h lock warning & biometric bank change',
      (tester) async {
        final spyGuard = _SpySecurityGuard();
        final mockBio = _MockBiometricGateway();
        when(
          () => mockBio.authenticateForBankChange(
            localizedReason: any(named: 'localizedReason'),
          ),
        ).thenAnswer(
          (_) async => const BiometricReauthResult(
            authenticated: true,
            proofToken: 'c4_bio_ok',
          ),
        );

        await tester.pumpWidget(
          _wrapOwnerOps(
            const OwnerOnboardingVneidScreen(),
            spyGuard: spyGuard,
            biometricGateway: mockBio,
          ),
        );
        await tester.pumpAndSettle();

        expect(spyGuard.secureModeCalls, contains(true));
        expect(find.byType(DrivoSecureScreenBadge), findsOneWidget);
        expect(
          find.byKey(const Key('onboarding_law122_trust_banner')),
          findsOneWidget,
        );
        expect(find.byType(DrivoGradientPillButton), findsWidgets);
        _expectComplianceClean(tester);

        final bankLockWarning = find.byKey(
          const Key('bank_change_72h_policy_warning'),
        );
        await _scrollMainListTo(tester, bankLockWarning);
        expect(bankLockWarning, findsOneWidget);

        final accountField = find.byKey(const Key('bank_account_number_field'));
        await _scrollMainListTo(tester, accountField);
        await tester.enterText(accountField, '19036888999');

        final changeBtn = find.byKey(const Key('change_bank_biometric_btn'));
        await _scrollMainListTo(tester, changeBtn);
        await tester.tap(changeBtn);
        await tester.pumpAndSettle();

        await tester.drag(find.byType(ListView).first, const Offset(0, 1200));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('payout_lock_72h_banner')), findsOneWidget);
        _expectComplianceClean(tester);

        await tester.pumpWidget(const SizedBox.shrink());
        expect(spyGuard.secureModeCalls.last, isFalse);
      },
    );

    testWidgets(
      '2. OwnerPricingScreen: branded preset cards, BR-03 surcharge caps summary & Dynamic Pricing one-tap apply',
      (tester) async {
        await tester.pumpWidget(
          _wrapOwnerOps(
            const OwnerPricingScreen(),
            forceFleetRole: FleetMemberRole.fleetOwner,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DrivoSectionCard), findsWidgets);
        final capsSummary = find.byKey(
          const Key('pricing_surcharge_caps_summary'),
        );
        await _scrollMainListTo(tester, capsSummary);
        expect(capsSummary, findsOneWidget);

        final dynamicCard = find.byKey(
          const Key('dynamic_pricing_suggestion_card'),
        );
        await _scrollMainListTo(tester, dynamicCard);
        expect(dynamicCard, findsOneWidget);
        expect(
          find.byKey(const Key('dynamic_pricing_clamped_rate_text')),
          findsOneWidget,
        );

        final applyBtn = find.byKey(const Key('apply_dynamic_pricing_btn'));
        await _scrollMainListTo(tester, applyBtn);
        await tester.tap(applyBtn);
        await tester.pumpAndSettle();

        expect(find.textContaining('Đã áp dụng giá gợi ý'), findsWidgets);
        _expectComplianceClean(tester);
      },
    );

    testWidgets(
      '3. OwnerHolidayDepositScreen: branded Tet/Holiday hero card, dynamic deposit tier pills & TGTT VietQR commitment flow',
      (tester) async {
        await tester.pumpWidget(
          _wrapOwnerOps(
            const OwnerHolidayDepositScreen(),
            forceFleetRole: FleetMemberRole.fleetOwner,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('holiday_deposit_hero_card')),
          findsOneWidget,
        );
        expect(find.byType(DrivoOwnerHeroBalanceCard), findsOneWidget);
        expect(find.byType(DrivoOwnerKpiTile), findsWidgets);
        _expectComplianceClean(tester);

        final initBtn = find.byKey(
          const Key('initiate_holiday_deposit_hd-tet-2027'),
        );
        await _scrollMainListTo(tester, initBtn);
        await tester.tap(initBtn);
        await tester.pumpAndSettle();

        final confirmIpnBtn = find.byKey(
          const Key('confirm_holiday_ipn_hd-tet-2027'),
        );
        await _scrollMainListTo(tester, confirmIpnBtn);
        await tester.tap(confirmIpnBtn);
        await tester.pumpAndSettle();

        final toggle = find.byKey(
          const Key('holiday_calendar_switch_hd-tet-2027'),
        );
        await _scrollMainListTo(tester, toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        await tester.drag(find.byType(ListView).first, const Offset(0, 1400));
        await tester.pumpAndSettle();
        expect(find.textContaining('Đã mở lịch cho thuê'), findsOneWidget);
        _expectComplianceClean(tester);
      },
    );

    testWidgets(
      '4. OwnerFinesCenterScreen: CSGT [start_at, end_at] cards, Fine_Hold_30d pills & watermarked dossier preview sheet',
      (tester) async {
        await tester.pumpWidget(
          _wrapOwnerOps(
            const OwnerFinesCenterScreen(),
            forceFleetRole: FleetMemberRole.fleetOwner,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('fines_nd168_compliance_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('fine_support_pilot_card')),
          findsOneWidget,
        );
        _expectComplianceClean(tester);

        final previewBtn = find.byKey(
          const Key('preview_csgt_dossier_fine-2026-001'),
        );
        await _scrollMainListTo(tester, previewBtn);
        await tester.tap(previewBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('csgt_dossier_preview_sheet_title')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('csgt_dossier_watermark_box')),
          findsOneWidget,
        );
        expect(find.byType(DrivoOfficialSealArtwork), findsOneWidget);
        _expectComplianceClean(tester);

        await tester.tap(find.byKey(const Key('csgt_dossier_sheet_close_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('csgt_dossier_preview_sheet_title')),
          findsNothing,
        );
      },
    );

    testWidgets(
      '5. OwnerTeamScreen: branded branch cards, FLEET_OWNER / FLEET_STAFF (financial locked) pills, GPS handoff & Audit Log',
      (tester) async {
        await tester.pumpWidget(_wrapOwnerOps(const OwnerTeamScreen()));
        await tester.pumpAndSettle();

        expect(find.text('FLEET_OWNER'), findsWidgets);
        final staffBadge = find.text('FLEET_STAFF').first;
        await _scrollMainListTo(tester, staffBadge);
        expect(find.text('FLEET_STAFF'), findsWidgets);
        expect(find.text('Khóa tài chính'), findsWidgets);
        _expectComplianceClean(tester);

        // Cuộn lên đầu để chuyển sang HANDOVER_STAFF -> hiện huy hiệu khóa tài chính đang kích hoạt
        await tester.drag(find.byType(ListView).first, const Offset(0, 1800));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('team_role_chip_HANDOVER_STAFF')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('team_active_financial_locked_badge')),
          findsOneWidget,
        );

        // Chuyển lại OWNER -> kiểm tra Giao ca GPS & Audit Log
        await tester.tap(find.byKey(const Key('team_role_chip_OWNER')));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Giao ca GPS'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Foreground-only'), findsOneWidget);
        _expectComplianceClean(tester);

        await tester.tap(find.text('Audit Log'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Nhật ký kiểm toán bất biến'),
          findsOneWidget,
        );
        expect(find.textContaining('SHA-256:'), findsWidgets);
        _expectComplianceClean(tester);
      },
    );

    testWidgets(
      '6. OwnerPnlSaasScreen: framed untouched OwnerPnlDashboardCard, DPA off-platform entry & Zero-Deposit (BR-11)',
      (tester) async {
        await tester.pumpWidget(_wrapOwnerOps(const OwnerPnlSaasScreen()));
        await tester.pumpAndSettle();

        expect(find.byType(DrivoSecureScreenBadge), findsOneWidget);
        expect(find.byKey(const Key('pnl_fleet_hero_card')), findsOneWidget);
        expect(find.byType(DrivoOwnerHeroBalanceCard), findsOneWidget);
        expect(find.byType(DrivoOwnerKpiTile), findsNWidgets(2));
        expect(find.byType(OwnerPnlDashboardCard), findsWidgets);
        _expectComplianceClean(tester);

        // DPA & Khách riêng
        await tester.tap(find.text('DPA & Khách riêng'));
        await tester.pumpAndSettle();
        expect(find.byType(DrivoCalendarHealthMeter), findsOneWidget);
        expect(
          find.byKey(const Key('pnl_dpa_private_order_card')),
          findsOneWidget,
        );
        _expectComplianceClean(tester);

        // Miễn cọc (BR-11)
        await tester.tap(find.text('Miễn cọc (BR-11)'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('zero_deposit_br11_banner')),
          findsOneWidget,
        );
        _expectComplianceClean(tester);
      },
    );

    testWidgets(
      '7. OwnerTrackingScreen: SOC Dual-GPS header, explicit no-engine-cutoff banner, framed untouched OwnerGpsTrackingCard & Dual-GPS panel',
      (tester) async {
        await tester.pumpWidget(_wrapOwnerOps(const OwnerTrackingScreen()));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('tracking_soc_security_header')),
          findsOneWidget,
        );
        expect(find.byType(OwnerTrackingMapCanvas), findsOneWidget);
        expect(find.byType(OwnerGpsTrackingCard), findsOneWidget);
        expect(
          find.byKey(const Key('tracking_gps_card_frame')),
          findsOneWidget,
        );

        final noCutoffBanner = find.byKey(
          const Key('tracking_no_engine_cutoff_banner'),
        );
        await _scrollMainListTo(tester, noCutoffBanner);
        expect(noCutoffBanner, findsOneWidget);
        expect(
          find.text('Không hỗ trợ ngắt máy xe từ xa khi đang di chuyển'),
          findsOneWidget,
        );
        _expectComplianceClean(tester);

        final wireCutBtn = find.byKey(
          const Key('tracking_sim_dual_gps_wirecut_btn'),
        );
        await _scrollMainListTo(tester, wireCutBtn);
        expect(find.byType(OwnerDualGpsHealthPanel), findsOneWidget);
        await tester.tap(wireCutBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        final socCard = find.byKey(const Key('soc_l4_sla_tracker_card'));
        await _scrollMainListTo(tester, socCard);
        expect(socCard, findsOneWidget);
        expect(find.byType(DrivoSlaCountdownBadge), findsOneWidget);
        _expectComplianceClean(tester);
      },
    );

    testWidgets(
      '8. ChauffeurDriverDispatchScreen: ND 158/2024 yellow-plate banner, 4h/10h rest meters & DrivoGradientPillButton',
      (tester) async {
        await tester.pumpWidget(
          _wrapOwnerOps(const ChauffeurDriverDispatchScreen()),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dispatch_nd158_yellow_plate_banner')),
          findsOneWidget,
        );
        expect(find.byType(DrivoOwnerKpiTile), findsNWidgets(2));
        expect(find.byType(LinearProgressIndicator), findsWidgets);
        expect(find.byType(DrivoGradientPillButton), findsWidgets);
        _expectComplianceClean(tester);

        // Chạy hết vòng đời chuyến hợp lệ
        for (final nextApi in const <String>[
          'ACCEPTED',
          'ARRIVED_PICKUP',
          'IN_TRIP',
          'COMPLETED',
        ]) {
          final btn = find.byKey(Key('dispatch_action_dsp-2026-101_$nextApi'));
          await _scrollMainListTo(tester, btn);
          await tester.tap(btn);
          await tester.pumpAndSettle();
        }
        expect(find.text('Chuyến đã hoàn thành'), findsOneWidget);
        _expectComplianceClean(tester);
      },
    );

    for (final viewport in const <Size>[Size(360, 800), Size(412, 915)]) {
      testWidgets(
        'ZERO RenderFlex overflow across all 8 Owner Ops screens at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          final capturedErrors = <FlutterErrorDetails>[];
          final FlutterExceptionHandler? originalOnError = FlutterError.onError;
          FlutterError.onError = capturedErrors.add;

          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            FlutterError.onError = originalOnError;
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          try {
            // 1. OwnerOnboardingVneidScreen
            await tester.pumpWidget(
              _wrapOwnerOps(const OwnerOnboardingVneidScreen()),
            );
            await tester.pumpAndSettle();
            await tester.drag(
              find.byType(ListView).first,
              const Offset(0, -500),
            );
            await tester.pumpAndSettle();
            _expectComplianceClean(tester);

            // 2. OwnerPricingScreen
            await tester.pumpWidget(
              _wrapOwnerOps(
                const OwnerPricingScreen(),
                forceFleetRole: FleetMemberRole.fleetOwner,
              ),
            );
            await tester.pumpAndSettle();
            await tester.drag(
              find.byType(ListView).first,
              const Offset(0, -700),
            );
            await tester.pumpAndSettle();
            _expectComplianceClean(tester);

            // 3. OwnerHolidayDepositScreen
            await tester.pumpWidget(
              _wrapOwnerOps(
                const OwnerHolidayDepositScreen(),
                forceFleetRole: FleetMemberRole.fleetOwner,
              ),
            );
            await tester.pumpAndSettle();
            await tester.drag(
              find.byType(ListView).first,
              const Offset(0, -500),
            );
            await tester.pumpAndSettle();
            _expectComplianceClean(tester);

            // 4. OwnerFinesCenterScreen (+ CSGT dossier preview sheet)
            await tester.pumpWidget(
              _wrapOwnerOps(
                const OwnerFinesCenterScreen(),
                forceFleetRole: FleetMemberRole.fleetOwner,
              ),
            );
            await tester.pumpAndSettle();
            final previewBtn = find.byKey(
              const Key('preview_csgt_dossier_fine-2026-001'),
            );
            await _scrollMainListTo(tester, previewBtn);
            await tester.tap(previewBtn);
            await tester.pumpAndSettle();
            _expectComplianceClean(tester);
            await tester.tap(
              find.byKey(const Key('csgt_dossier_sheet_close_btn')),
            );
            await tester.pumpAndSettle();

            // 5. OwnerTeamScreen (all 3 segments)
            await tester.pumpWidget(_wrapOwnerOps(const OwnerTeamScreen()));
            await tester.pumpAndSettle();
            _expectComplianceClean(tester);
            await tester.tap(find.text('Giao ca GPS'));
            await tester.pumpAndSettle();
            _expectComplianceClean(tester);
            await tester.tap(find.text('Audit Log'));
            await tester.pumpAndSettle();
            _expectComplianceClean(tester);

            // 6. OwnerPnlSaasScreen (all 3 segments)
            await tester.pumpWidget(_wrapOwnerOps(const OwnerPnlSaasScreen()));
            await tester.pumpAndSettle();
            _expectComplianceClean(tester);
            await tester.tap(find.text('DPA & Khách riêng'));
            await tester.pumpAndSettle();
            _expectComplianceClean(tester);
            await tester.tap(find.text('Miễn cọc (BR-11)'));
            await tester.pumpAndSettle();
            _expectComplianceClean(tester);

            // 7. OwnerTrackingScreen (+ Dual-GPS SOC L4 card)
            await tester.pumpWidget(_wrapOwnerOps(const OwnerTrackingScreen()));
            await tester.pumpAndSettle();
            final wireCutBtn = find.byKey(
              const Key('tracking_sim_dual_gps_wirecut_btn'),
            );
            await _scrollMainListTo(tester, wireCutBtn);
            await tester.tap(wireCutBtn);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 200));
            _expectComplianceClean(tester);

            // 8. ChauffeurDriverDispatchScreen
            await tester.pumpWidget(
              _wrapOwnerOps(const ChauffeurDriverDispatchScreen()),
            );
            await tester.pumpAndSettle();
            await tester.drag(
              find.byType(ListView).first,
              const Offset(0, -400),
            );
            await tester.pumpAndSettle();
            _expectComplianceClean(tester);
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(
            capturedErrors,
            isEmpty,
            reason:
                'Phát hiện lỗi bố cục/overflow tại ${viewport.width.toInt()}x${viewport.height.toInt()}: '
                '${capturedErrors.map((e) => e.exceptionAsString()).join(' | ')}',
          );
        },
      );
    }
  });
}
