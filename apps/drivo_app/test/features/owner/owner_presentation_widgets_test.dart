import 'package:drivo_app/core/security/security_guard.dart';
import 'package:drivo_app/features/owner/calendar/data/owner_calendar_drift_store.dart';
import 'package:drivo_app/features/owner/fleet/application/fleet_controller.dart';
import 'package:drivo_app/features/owner/fleet/domain/fleet_role.dart';
import 'package:drivo_app/features/owner/onboarding_vneid/data/onboarding_repository_impl.dart';
import 'package:drivo_app/features/owner/onboarding_vneid/domain/onboarding_entities.dart';
import 'package:drivo_app/features/owner/onboarding_vneid/domain/onboarding_repository.dart';
import 'package:drivo_app/features/owner/owner_feature_exports.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _SpySecurityGuard implements SecurityGuard {
  final List<bool> secureModeCalls = <bool>[];

  @override
  RuntimeSecurityStatus get currentStatus => const RuntimeSecurityStatus(
    initialized: true,
    attestationProvider: 'test-spy',
    detectedThreats: <RuntimeThreatType>{},
    secureScreenActive: false,
  );

  @override
  Future<void> initialize(AppEnv env) async {}

  @override
  Future<String?> requestAppIntegrityToken() async => 'spy-token';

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

Widget _wrapOwnerScreen(
  Widget child, {
  Key? scopeKey,
  _SpySecurityGuard? spyGuard,
  BiometricReauthGateway? biometricGateway,
  FleetMemberRole? forceFleetRole,
}) {
  return ProviderScope(
    key: scopeKey,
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
      localizationsDelegates: <LocalizationsDelegate<dynamic>>[
        DrivoL10n.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(body: child),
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
  await tester.scrollUntilVisible(target, 250, scrollable: listScrollable);
  await tester.pumpAndSettle();
}

void main() {
  group('Owner Presentation Widget Tests (all 9 Owner modules)', () {
    testWidgets(
      'OwnerDashboardScreen hiển thị đúng Thu nhập chờ thanh toán, Calendar Health, SLA và không dùng từ Ví',
      (tester) async {
        String? navigated;
        await tester.pumpWidget(
          _wrapOwnerScreen(
            OwnerDashboardScreen(onNavigateRoute: (path) => navigated = path),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tổng quan Chủ xe · Mini-SaaS'), findsOneWidget);
        expect(
          find.text('Thu nhập chờ thanh toán (Số dư đối soát)'),
          findsOneWidget,
        );
        expect(find.text('Calendar Health'), findsOneWidget);
        expect(find.text('Ví Chủ Xe'), findsNothing);

        final pricingChip = find.byKey(const Key('owner_nav_pricing'));
        await _scrollMainListTo(tester, pricingChip);
        await tester.tap(pricingChip);
        await tester.pumpAndSettle();
        expect(navigated, '/o/pricing');
      },
    );

    testWidgets(
      'OwnerOnboardingVneidScreen bật drivo_secure_screen & kích hoạt khóa 72h khi đổi TK ngân hàng',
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
            proofToken: 'biometric_ok',
          ),
        );

        await tester.pumpWidget(
          _wrapOwnerScreen(
            const OwnerOnboardingVneidScreen(),
            spyGuard: spyGuard,
            biometricGateway: mockBio,
          ),
        );
        await tester.pumpAndSettle();

        expect(spyGuard.secureModeCalls, contains(true));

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

        // Gỡ màn hình -> tắt FLAG_SECURE
        await tester.pumpWidget(const SizedBox.shrink());
        expect(spyGuard.secureModeCalls.last, isFalse);
      },
    );

    testWidgets(
      'OwnerFleetScreen hiển thị huy hiệu tự động ẩn xe hết hạn & quản lý tổ chức FLEET_STAFF',
      (tester) async {
        await tester.pumpWidget(_wrapOwnerScreen(const OwnerFleetScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Đội xe & Hồ sơ pháp lý'), findsOneWidget);
        expect(find.text('Sạc miễn phí V-Green'), findsNothing);

        final autoHideBadge = find.byKey(
          const Key('auto_hide_badge_veh-hcm-003'),
        );
        await _scrollMainListTo(tester, autoHideBadge);
        expect(autoHideBadge, findsOneWidget);

        await tester.drag(find.byType(ListView).first, const Offset(0, 1200));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Tổ chức & Nhân viên'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('fleet_role_switcher')), findsOneWidget);
      },
    );

    testWidgets(
      'OwnerRequestsScreen đếm ngược SLA 15p và duyệt đơn thành công',
      (tester) async {
        await tester.pumpWidget(_wrapOwnerScreen(const OwnerRequestsScreen()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));

        expect(
          find.textContaining('Yêu cầu đặt xe (SLA 15 phút)'),
          findsOneWidget,
        );
        final approveBtn = find.byKey(
          const Key('approve_request_bk-req-2026-01'),
        );
        if (approveBtn.evaluate().isEmpty) {
          await tester.drag(find.byType(ListView).first, const Offset(0, -250));
          await tester.pump(const Duration(milliseconds: 150));
        }
        await tester.ensureVisible(approveBtn);
        await tester.pump(const Duration(milliseconds: 100));
        expect(approveBtn, findsOneWidget);

        await tester.tap(approveBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Đã duyệt'), findsOneWidget);
      },
    );

    testWidgets(
      'OwnerCalendarScreen thực hiện khóa lịch ngoài sàn 2 chạm (Offline Drift)',
      (tester) async {
        await tester.pumpWidget(_wrapOwnerScreen(const OwnerCalendarScreen()));
        await tester.pumpAndSettle();

        expect(find.textContaining('Lịch xe (Mini-SaaS'), findsOneWidget);
        final tap1Day = find.byKey(const Key('two_tap_day_5'));
        await _scrollMainListTo(tester, tap1Day);
        await tester.tap(tap1Day);
        await tester.pumpAndSettle();

        final tap2Confirm = find.byKey(const Key('two_tap_confirm_block_btn'));
        await _scrollMainListTo(tester, tap2Confirm);
        await tester.tap(tap2Confirm);
        await tester.pumpAndSettle();

        expect(find.textContaining('Khách ngoài sàn (2 chạm)'), findsWidgets);
      },
    );

    testWidgets(
      'OwnerPricingScreen khóa truy cập FLEET_STAFF và chặn giá Lễ Tết vượt trần',
      (tester) async {
        await tester.pumpWidget(
          _wrapOwnerScreen(
            const OwnerPricingScreen(),
            scopeKey: const Key('pricing_staff_scope'),
            forceFleetRole: FleetMemberRole.fleetStaff,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Quyền truy cập bị giới hạn'),
          findsOneWidget,
        );

        await tester.pumpWidget(
          _wrapOwnerScreen(
            const OwnerPricingScreen(),
            scopeKey: const Key('pricing_owner_scope'),
            forceFleetRole: FleetMemberRole.fleetOwner,
          ),
        );
        await tester.pumpAndSettle();

        final holidayField = find.byKey(const Key('pricing_holiday_field'));
        await _scrollMainListTo(tester, holidayField);
        await tester.enterText(holidayField, '9000000');

        final saveBtn = find.byKey(const Key('save_preset_pricing_btn'));
        await _scrollMainListTo(tester, saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        await tester.drag(find.byType(ListView).first, const Offset(0, 1200));
        await tester.pumpAndSettle();
        expect(find.textContaining('vượt trần sàn quy định'), findsOneWidget);
      },
    );

    testWidgets(
      'OwnerEarningsTaxScreen bật FLAG_SECURE, khóa FLEET_STAFF và không dùng từ Ví',
      (tester) async {
        final spyGuard = _SpySecurityGuard();
        await tester.pumpWidget(
          _wrapOwnerScreen(
            const OwnerEarningsTaxScreen(),
            scopeKey: const Key('earnings_owner_scope'),
            spyGuard: spyGuard,
            forceFleetRole: FleetMemberRole.fleetOwner,
          ),
        );
        await tester.pumpAndSettle();

        expect(spyGuard.secureModeCalls, contains(true));
        expect(find.text('Thu nhập & Thuế khấu trừ'), findsOneWidget);
        expect(
          find.text('Thu nhập chờ thanh toán (Số dư đối soát)'),
          findsOneWidget,
        );
        expect(find.text('Ví Chủ Xe'), findsNothing);

        await tester.pumpWidget(
          _wrapOwnerScreen(
            const OwnerEarningsTaxScreen(),
            scopeKey: const Key('earnings_staff_scope'),
            forceFleetRole: FleetMemberRole.fleetStaff,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Quyền truy cập bị giới hạn'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'OwnerHolidayDepositScreen khởi tạo ký quỹ TGTT VietQR, xác nhận IPN và mở lịch Lễ Tết',
      (tester) async {
        await tester.pumpWidget(
          _wrapOwnerScreen(
            const OwnerHolidayDepositScreen(),
            forceFleetRole: FleetMemberRole.fleetOwner,
          ),
        );
        await tester.pumpAndSettle();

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

        await tester.drag(find.byType(ListView).first, const Offset(0, 1200));
        await tester.pumpAndSettle();
        expect(find.textContaining('Đã mở lịch cho thuê'), findsOneWidget);
      },
    );

    testWidgets(
      'OwnerFinesCenterScreen quét OCR, khớp hợp đồng, tải PDF CSGT và thông báo đối soát Fine_Hold_30d',
      (tester) async {
        await tester.pumpWidget(
          _wrapOwnerScreen(
            const OwnerFinesCenterScreen(),
            forceFleetRole: FleetMemberRole.fleetOwner,
          ),
        );
        await tester.pumpAndSettle();

        final ocrBtn = find.byKey(const Key('fines_ocr_scan_btn'));
        await _scrollMainListTo(tester, ocrBtn);
        await tester.tap(ocrBtn);
        await tester.pumpAndSettle();

        expect(find.textContaining('Tự động khớp hợp đồng'), findsOneWidget);

        final submitBtn = find.byKey(const Key('submit_traffic_fine_btn'));
        await _scrollMainListTo(tester, submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(find.textContaining('Hồ sơ giải trình CSGT'), findsWidgets);

        final notifyBtn = find.byKey(
          const Key('notify_renter_fine_fine-2026-001'),
        );
        await _scrollMainListTo(tester, notifyBtn);
        await tester.tap(notifyBtn);
        await tester.pumpAndSettle();

        expect(find.textContaining('Fine_Hold_30d'), findsWidgets);
      },
    );
  });
}
