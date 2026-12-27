import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/features/payment/presentation/cancellation_screen.dart';
import 'package:drivo_app/features/payment/presentation/electronic_contract_screen.dart';
import 'package:drivo_app/features/payment/presentation/insurance_certificate_screen.dart';
import 'package:drivo_app/features/payment/presentation/payment_checkout_screen.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'test_helpers.dart';

final class _MockSecureScreen extends Mock implements DrivoSecureScreen {}

const AppEnv _cluster1DevEnv = AppEnv(
  environment: AppEnvironment.dev,
  appName: 'Drivo DEV',
  apiBaseUrl: 'https://api-dev.drivo.vn/v1',
  wsUrl: 'wss://ws-dev.drivo.vn/v1',
  mapStyleUrl: 'https://maps-dev.drivo.vn/style.json',
  supportHotline: '1900-636-899',
  enableDebugBanner: false,
);

const List<String> _bannedUiTerms = <String>[
  'Ví Chủ xe',
  'Ví khách',
  'Nạp ví',
  'Ví Drivo',
  'giá cuối',
  '100%',
  'tuyệt đối',
  'triệt để',
  '0 rủi ro',
  'ZOTO',
];

void _expectNoBannedTerms(WidgetTester tester) {
  final allTexts = tester
      .widgetList<Text>(find.byType(Text))
      .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '')
      .join('\n');
  final lower = allTexts.toLowerCase();
  for (final term in _bannedUiTerms) {
    expect(
      lower,
      isNot(contains(term.toLowerCase())),
      reason: 'Phát hiện cụm từ bị cấm "$term" trong cây UI hiển thị.',
    );
  }
}

Widget _buildScopedApp(Widget home) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      appEnvProvider.overrideWithValue(_cluster1DevEnv),
      drivoApiClientProvider.overrideWithValue(createOfflineTestApiClient()),
    ],
    child: MaterialApp(home: home),
  );
}

_MockSecureScreen _createMockSecureScreen() {
  final mock = _MockSecureScreen();
  when(() => mock.setSecureModeEnabled(any())).thenAnswer((_) async {});
  return mock;
}

void main() {
  group('Cluster 1 UI Redesign — Payment, Contract, Insurance & Cancellation', () {
    testWidgets(
      'PaymentCheckoutScreen: branded stepper, secure badge, channel selection, VietQR, Deep Link -> IPN -> Check-in unlock & quick links',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final mockSecure = _createMockSecureScreen();
        var checkInTapped = false;
        var contractTapped = false;
        var insuranceTapped = false;

        await tester.pumpWidget(
          _buildScopedApp(
            PaymentCheckoutScreen(
              bookingId: 'bk_c1_pay',
              secureScreen: mockSecure,
              enablePlatformStreams: false,
              onOpenCheckIn: () => checkInTapped = true,
              onOpenContract: () => contractTapped = true,
              onOpenInsurance: () => insuranceTapped = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DrivoCheckoutStepper), findsOneWidget);
        expect(find.byType(DrivoSecureScreenBadge), findsOneWidget);
        expect(
          find.byKey(const Key('payment_secure_screen_badge')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('payment_schedule_card')), findsOneWidget);
        expect(
          find.byKey(const Key('payment_booking_phase_chip')),
          findsOneWidget,
        );
        expect(find.text('PENDING_PAYMENT'), findsOneWidget);
        expect(
          find.byKey(const Key('payment_checkin_gate_text')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('payment_proceed_checkin_button')),
          findsNothing,
        );
        expect(
          tester.widget<FilledButton>(
            find.byKey(const Key('payment_create_step1_button')),
          ),
          isNotNull,
        );
        _expectNoBannedTerms(tester);

        // Chọn kênh khác rồi tạo mã thanh toán Nhịp 1
        await tester.ensureVisible(
          find.text('Thẻ ATM / Tài khoản ngân hàng nội địa (Napas)'),
        );
        await tester.tap(
          find.text('Thẻ ATM / Tài khoản ngân hàng nội địa (Napas)'),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('payment_create_step1_button')),
        );
        await tester.tap(find.byKey(const Key('payment_create_step1_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('payment_vietqr_card')), findsOneWidget);
        expect(find.byKey(const Key('payment_vietqr_image')), findsOneWidget);
        expect(find.byType(QrImageView), findsOneWidget);

        // Mô phỏng Return Deep Link -> CHỈ chờ IPN, KHÔNG mở khóa Check-in
        await tester.ensureVisible(
          find.byKey(const Key('payment_sim_deeplink_button')),
        );
        await tester.tap(find.byKey(const Key('payment_sim_deeplink_button')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Đang chờ IPN / WebSocket'), findsOneWidget);
        expect(
          find.byKey(const Key('payment_proceed_checkin_button')),
          findsNothing,
        );

        // Kích hoạt Sandbox IPN Nhịp 1 -> CONFIRMED (vẫn khóa Check-in)
        await tester.ensureVisible(
          find.byKey(const Key('payment_trigger_sandbox_ipn_button')),
        );
        await tester.tap(
          find.byKey(const Key('payment_trigger_sandbox_ipn_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('CONFIRMED'), findsOneWidget);
        expect(
          find.byKey(const Key('payment_proceed_checkin_button')),
          findsNothing,
        );

        // Tạo Nhịp 2 + Sandbox IPN -> READY_FOR_HANDOVER -> mở khóa Check-in
        await tester.ensureVisible(
          find.byKey(const Key('payment_create_step2_button')),
        );
        await tester.tap(find.byKey(const Key('payment_create_step2_button')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('payment_trigger_sandbox_ipn_button')),
        );
        await tester.tap(
          find.byKey(const Key('payment_trigger_sandbox_ipn_button')),
        );
        await tester.pumpAndSettle();

        expect(find.text('READY_FOR_HANDOVER'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const Key('payment_proceed_checkin_button')),
        );
        await tester.tap(
          find.byKey(const Key('payment_proceed_checkin_button')),
        );
        await tester.pumpAndSettle();
        expect(checkInTapped, isTrue);

        // Quick access cards
        await tester.ensureVisible(find.text('Hợp đồng điện tử (CA)'));
        await tester.tap(find.text('Hợp đồng điện tử (CA)'));
        await tester.pumpAndSettle();
        expect(contractTapped, isTrue);

        await tester.ensureVisible(find.text('Chứng nhận Bảo hiểm chuyến'));
        await tester.tap(find.text('Chứng nhận Bảo hiểm chuyến'));
        await tester.pumpAndSettle();
        expect(insuranceTapped, isTrue);

        _expectNoBannedTerms(tester);
      },
    );

    testWidgets(
      'ElectronicContractScreen: stepper, secure badge, official seal, full-contract preview modal & OTP CA signing',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final mockSecure = _createMockSecureScreen();
        await tester.pumpWidget(
          _buildScopedApp(
            ElectronicContractScreen(
              bookingId: 'bk_c1_contract',
              secureScreen: mockSecure,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DrivoCheckoutStepper), findsOneWidget);
        expect(find.byType(DrivoSecureScreenBadge), findsOneWidget);
        expect(find.byType(DrivoOfficialSealArtwork), findsOneWidget);
        expect(find.byKey(const Key('contract_summary_card')), findsOneWidget);
        expect(find.byKey(const Key('contract_otp_sign_card')), findsOneWidget);
        expect(find.text('Xem bản đầy đủ'), findsOneWidget);
        _expectNoBannedTerms(tester);

        // Mở BottomSheet xem bản đầy đủ hợp đồng CA
        await tester.ensureVisible(
          find.byKey(const Key('contract_full_preview_button')),
        );
        await tester.tap(find.byKey(const Key('contract_full_preview_button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('contract_full_preview_title')),
          findsOneWidget,
        );
        _expectNoBannedTerms(tester);

        await tester.tap(
          find.byKey(const Key('contract_full_preview_close_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('contract_full_preview_title')),
          findsNothing,
        );

        // Nhập OTP sai độ dài -> hiện banner cảnh báo lỗi
        await tester.ensureVisible(find.byKey(const Key('contract_otp_field')));
        await tester.enterText(
          find.byKey(const Key('contract_otp_field')),
          '123',
        );
        await tester.ensureVisible(
          find.byKey(const Key('contract_sign_button')),
        );
        await tester.tap(find.byKey(const Key('contract_sign_button')));
        await tester.pumpAndSettle();
        expect(find.textContaining('6 chữ số'), findsWidgets);

        // Nhập OTP 6 chữ số hợp lệ -> ký thành công & hiển thị SHA-256 CA
        await tester.enterText(
          find.byKey(const Key('contract_otp_field')),
          '654321',
        );
        await tester.tap(find.byKey(const Key('contract_sign_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('contract_ca_hash_text')), findsOneWidget);
        expect(
          find.text('Hợp đồng đã được hai bên ký xác thực điện tử'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('contract_otp_field')), findsNothing);
        _expectNoBannedTerms(tester);
      },
    );

    testWidgets(
      'InsuranceCertificateScreen: MIC official seal, [start_at, end_at] verification, BR-04 deductible & exclusions acknowledgment',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _buildScopedApp(
            const InsuranceCertificateScreen(bookingId: 'bk_c1_ins'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DrivoOfficialSealArtwork), findsOneWidget);
        expect(
          find.byKey(const Key('insurance_certificate_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('insurance_window_verification_text')),
          findsOneWidget,
        );
        expect(
          find.text('Khớp khung giờ chuyến [start_at, end_at]: ĐẠT'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('insurance_deductible_wording_text')),
          findsOneWidget,
        );
        expect(find.textContaining('2.000.000đ/vụ'), findsOneWidget);
        expect(find.byType(DrivoGradientPillButton), findsOneWidget);
        _expectNoBannedTerms(tester);

        await tester.ensureVisible(
          find.byKey(const Key('insurance_ack_exclusions_button')),
        );
        await tester.tap(
          find.byKey(const Key('insurance_ack_exclusions_button')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Đã xác nhận danh sách loại trừ'), findsOneWidget);
        final ackBtn = tester.widget<FilledButton>(
          find.byKey(const Key('insurance_ack_exclusions_button')),
        );
        expect(ackBtn.onPressed, isNull);
        _expectNoBannedTerms(tester);
      },
    );

    testWidgets(
      'CancellationScreen: BR-02 visual breakdown across renter grace, regular, holiday, owner penalty & confirm flow',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _buildScopedApp(const CancellationScreen(bookingId: 'bk_c1_cancel')),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('cancel_preview_card')), findsOneWidget);
        expect(
          find.byKey(const Key('cancel_refund_progress_bar')),
          findsOneWidget,
        );
        expect(find.textContaining('Ân hạn'), findsOneWidget);
        expect(
          find.byKey(const Key('cancel_owner_penalty_callout')),
          findsNothing,
        );
        _expectNoBannedTerms(tester);

        // Tắt ân hạn 60 phút -> áp dụng biểu phí ngày thường
        await tester.tap(find.byKey(const Key('cancel_grace_switch')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Ngày thường'), findsOneWidget);

        // Bật Lễ Tết -> áp dụng biểu phí Lễ Tết
        await tester.tap(find.byKey(const Key('cancel_holiday_switch')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Dịp Lễ Tết'), findsOneWidget);

        // Chuyển sang Chủ xe hủy -> hiển thị chế tài Điều 328 BLDS & khóa lịch
        await tester.tap(find.text('Chủ xe hủy'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('cancel_owner_penalty_callout')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Chế tài chủ xe hủy (Điều 328 BLDS, có trần)'),
          findsOneWidget,
        );
        expect(find.textContaining('Tự động khóa lịch xe'), findsOneWidget);

        // Nhập lý do & xác nhận hủy chuyến
        await tester.ensureVisible(
          find.byKey(const Key('cancel_reason_field')),
        );
        await tester.enterText(
          find.byKey(const Key('cancel_reason_field')),
          'Xe cần bảo dưỡng đột xuất',
        );
        await tester.ensureVisible(
          find.byKey(const Key('cancel_confirm_button')),
        );
        await tester.tap(find.byKey(const Key('cancel_confirm_button')));
        await tester.pumpAndSettle();

        expect(find.text('Đã ghi nhận yêu cầu hủy chuyến'), findsOneWidget);
        _expectNoBannedTerms(tester);
      },
    );

    for (final viewport in const <Size>[Size(360, 800), Size(412, 915)]) {
      testWidgets(
        'ZERO RenderFlex overflow across all 4 screens at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          final List<FlutterErrorDetails> capturedErrors =
              <FlutterErrorDetails>[];
          final FlutterExceptionHandler? originalOnError = FlutterError.onError;
          FlutterError.onError = (FlutterErrorDetails details) {
            capturedErrors.add(details);
          };

          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            FlutterError.onError = originalOnError;
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          try {
            final mockSecure = _createMockSecureScreen();

            // 1. PaymentCheckoutScreen (bao gồm VietQR + các nút hành động)
            await tester.pumpWidget(
              _buildScopedApp(
                PaymentCheckoutScreen(
                  bookingId: 'bk_ovf_2026_long_id',
                  secureScreen: mockSecure,
                  enablePlatformStreams: false,
                  onOpenCheckIn: () {},
                  onOpenContract: () {},
                  onOpenInsurance: () {},
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.ensureVisible(
              find.byKey(const Key('payment_create_step1_button')),
            );
            await tester.tap(
              find.byKey(const Key('payment_create_step1_button')),
            );
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester);

            // 2. ElectronicContractScreen (kèm mở bản đầy đủ BottomSheet)
            await tester.pumpWidget(
              _buildScopedApp(
                ElectronicContractScreen(
                  bookingId: 'bk_ovf_2026_long_id',
                  secureScreen: mockSecure,
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.ensureVisible(
              find.byKey(const Key('contract_full_preview_button')),
            );
            await tester.tap(
              find.byKey(const Key('contract_full_preview_button')),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const Key('contract_full_preview_close_button')),
            );
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester);

            // 3. InsuranceCertificateScreen (trước & sau xác nhận BR-04)
            await tester.pumpWidget(
              _buildScopedApp(
                const InsuranceCertificateScreen(
                  bookingId: 'bk_ovf_2026_long_id',
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.ensureVisible(
              find.byKey(const Key('insurance_ack_exclusions_button')),
            );
            await tester.tap(
              find.byKey(const Key('insurance_ack_exclusions_button')),
            );
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester);

            // 4. CancellationScreen (Khách thuê & Chủ xe hủy)
            await tester.pumpWidget(
              _buildScopedApp(
                const CancellationScreen(bookingId: 'bk_ovf_2026_long_id'),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text('Chủ xe hủy'));
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester);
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
