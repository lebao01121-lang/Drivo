import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/app/app.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/app/router/app_router.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/security/security_guard.dart';
import 'package:drivo_app/features/auth/application/register_controller.dart';
import 'package:drivo_app/features/auth/domain/auth_entities.dart';
import 'package:drivo_app/features/auth/presentation/auth_screen.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

const AppEnv _testDevEnv = AppEnv(
  environment: AppEnvironment.dev,
  appName: 'Drivo DEV',
  apiBaseUrl: 'https://api-dev.drivo.vn/v1',
  wsUrl: 'wss://ws-dev.drivo.vn/v1',
  mapStyleUrl: 'https://maps-dev.drivo.vn/style.json',
  supportHotline: '1900-0000-00',
  enableDebugBanner: false,
);

final class _OfflineAuthHttpAdapter implements HttpClientAdapter {
  const _OfflineAuthHttpAdapter();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Offline auth widget test',
    );
  }

  @override
  void close({bool force = false}) {}
}

final class _MockLocalAuthentication extends Mock
    implements LocalAuthentication {}

BiometricReauthService _fakeBiometricReauthService() {
  final mockAuth = _MockLocalAuthentication();
  when(() => mockAuth.canCheckBiometrics).thenAnswer((_) async => true);
  when(mockAuth.isDeviceSupported).thenAnswer((_) async => true);
  when(
    () => mockAuth.authenticate(
      localizedReason: any(named: 'localizedReason'),
      options: any(named: 'options'),
    ),
  ).thenAnswer((_) async => true);
  return BiometricReauthService(localAuth: mockAuth);
}

DrivoApiClient _offlineApiClient() {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3001/v1'))
    ..httpClientAdapter = const _OfflineAuthHttpAdapter();
  return DrivoApiClient(
    config: const DrivoApiConfig(baseUrl: 'http://localhost:3001/v1'),
    dio: dio,
    enableLogging: false,
  );
}

Widget _wrapScreen(
  Widget child, {
  ProviderContainer? container,
  EdgeInsets viewInsets = EdgeInsets.zero,
}) {
  final app = MaterialApp(
    locale: DrivoLocales.vi,
    supportedLocales: DrivoLocales.supported,
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      DrivoL10n.delegate,
      DrivoAppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: Builder(
      builder: (context) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(viewInsets: viewInsets),
          child: child,
        );
      },
    ),
  );

  if (container != null) {
    return UncontrolledProviderScope(container: container, child: app);
  }

  return ProviderScope(
    overrides: [
      appEnvProvider.overrideWithValue(_testDevEnv),
      authTokenStoreProvider.overrideWithValue(InMemoryAuthTokenStore()),
      drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
    ],
    child: app,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(const AuthenticationOptions());
  });

  group('Auth Domain UseCases — Phone Formatting & Validation', () {
    test('định dạng SĐT Việt Nam theo nhóm xxxx xxx xxx và chuẩn hóa +84', () {
      expect(
        AuthUseCases.formatVietnamPhoneDisplay('0909123456'),
        '0909 123 456',
      );
      expect(AuthUseCases.formatVietnamPhoneDisplay('090912'), '0909 12');
      expect(
        AuthUseCases.normalizeVietnamPhone('0909 123 456'),
        '+84909123456',
      );
      expect(AuthUseCases.normalizeVietnamPhone('909 123 456'), '+84909123456');
      expect(AuthUseCases.normalizeVietnamPhone('12345'), isNull);
    });
  });

  group('Screen 1 — ĐĂNG NHẬP (/auth/login) UI & Interactions', () {
    testWidgets(
      'hiển thị đầy đủ 100% thành phần UI, vector custom painter và nhãn tiếng Việt chuẩn',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(_wrapScreen(const LoginScreen()));
        await tester.pumpAndSettle();

        expect(find.byType(IceWaveHeaderBackdrop), findsOneWidget);
        expect(find.byType(DrivoLogoMark), findsOneWidget);
        expect(find.byType(VietnamFlagIcon), findsOneWidget);
        expect(find.byType(ZaloLogoIcon), findsOneWidget);
        expect(find.byType(GoogleGIcon), findsOneWidget);

        expect(find.text('DRIVO'), findsOneWidget);
        expect(
          find.text('Thuê xe tự lái & xe điện • Zero Cọc'),
          findsOneWidget,
        );
        expect(find.text('Đăng nhập'), findsOneWidget);
        expect(find.text('Đăng ký'), findsOneWidget);
        expect(find.text('Chào mừng trở lại!'), findsOneWidget);
        expect(
          find.text('Đặt xe nhanh, miễn thế chấp tiền mặt'),
          findsOneWidget,
        );
        expect(find.text('Số điện thoại'), findsOneWidget);
        expect(find.text('+84'), findsOneWidget);
        expect(find.text('Mật khẩu'), findsOneWidget);
        expect(find.text('Đăng nhập bằng OTP'), findsOneWidget);
        expect(find.text('Quên mật khẩu?'), findsOneWidget);
        expect(find.text('ĐĂNG NHẬP'), findsOneWidget);
        expect(find.byKey(const Key('auth_biometric_btn')), findsOneWidget);
        expect(find.text('Hoặc tiếp tục với'), findsOneWidget);
        expect(find.text('Zalo'), findsOneWidget);
        expect(find.text('Google'), findsOneWidget);
        expect(find.text('Chưa có tài khoản? '), findsOneWidget);
        expect(find.text('Đăng ký ngay'), findsOneWidget);
        // Trên Android mặc định: khớp 1:1 mockup (chỉ hiện Zalo & Google).
        expect(find.byKey(const Key('auth_apple_btn')), findsNothing);
      },
    );

    testWidgets(
      'bảo toàn Sign in with Apple trên iOS theo App Store Guideline 4.8',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);

        await tester.pumpWidget(_wrapScreen(const LoginScreen()));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('auth_zalo_btn')), findsOneWidget);
        expect(find.byKey(const Key('auth_google_btn')), findsOneWidget);
        expect(find.byKey(const Key('auth_apple_btn')), findsOneWidget);
      },
    );

    testWidgets(
      'định dạng SĐT xxxx xxx xxx, bật/tắt ẩn mật khẩu, mở Quên mật khẩu & đăng nhập OTP/vân tay',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = ProviderContainer(
          overrides: [
            appEnvProvider.overrideWithValue(_testDevEnv),
            authTokenStoreProvider.overrideWithValue(InMemoryAuthTokenStore()),
            drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
            biometricReauthServiceProvider.overrideWithValue(
              _fakeBiometricReauthService(),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(sessionProvider.notifier).signOut();

        await tester.pumpWidget(
          _wrapScreen(const LoginScreen(), container: container),
        );
        await tester.pumpAndSettle();

        // 1. Gõ SĐT -> tự định dạng `0909 123 456`
        await tester.enterText(
          find.byKey(const Key('auth_phone_input')),
          '0909123456',
        );
        await tester.pump();
        final phoneField = tester.widget<TextField>(
          find.descendant(
            of: find.byKey(const Key('auth_phone_input')),
            matching: find.byType(TextField),
          ),
        );
        expect(phoneField.controller?.text, '0909 123 456');

        // 2. Bật/tắt mắt hiển thị mật khẩu
        TextField readPasswordField() => tester.widget<TextField>(
          find.descendant(
            of: find.byKey(const Key('auth_password_input')),
            matching: find.byType(TextField),
          ),
        );
        expect(readPasswordField().obscureText, isTrue);
        await tester.tap(
          find.byKey(const Key('auth_password_visibility_toggle')),
        );
        await tester.pump();
        expect(readPasswordField().obscureText, isFalse);
        await tester.tap(
          find.byKey(const Key('auth_password_visibility_toggle')),
        );
        await tester.pump();
        expect(readPasswordField().obscureText, isTrue);

        // 3. Mở sheet Quên mật khẩu? và gửi yêu cầu khôi phục
        await tester.tap(find.byKey(const Key('auth_forgot_password_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('forgot_password_sheet_title')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('forgot_password_submit_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('forgot_password_status_text')),
          findsOneWidget,
        );
        Navigator.of(
          tester.element(find.byKey(const Key('forgot_password_sheet_title'))),
        ).pop();
        await tester.pumpAndSettle();

        // 4. Chuyển nhanh sang chế độ Đăng nhập bằng OTP và quay lại mật khẩu
        await tester.tap(find.byKey(const Key('auth_otp_mode_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('auth_send_otp_btn')), findsOneWidget);
        await tester.tap(find.byKey(const Key('auth_otp_mode_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('auth_password_input')), findsOneWidget);

        // 5. Đăng nhập bằng sinh trắc học (sandbox fallback trong widget test)
        await tester.ensureVisible(find.byKey(const Key('auth_biometric_btn')));
        await tester.tap(find.byKey(const Key('auth_biometric_btn')));
        await tester.pumpAndSettle();
        expect(container.read(sessionProvider).isAuthenticated, isTrue);
      },
    );
  });

  group('Screen 2 — ĐĂNG KÝ (/auth/register) UI, OTP 6 ô & Consent Luật 91/2025', () {
    testWidgets(
      'hiển thị đúng 100% nhãn tiếng Việt, đổi vai trò kép & ẩn/hiện mật khẩu',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = ProviderContainer(
          overrides: [
            appEnvProvider.overrideWithValue(_testDevEnv),
            authTokenStoreProvider.overrideWithValue(InMemoryAuthTokenStore()),
            drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
            biometricReauthServiceProvider.overrideWithValue(
              _fakeBiometricReauthService(),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapScreen(const RegisterScreen(), container: container),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tạo tài khoản DRIVO'), findsOneWidget);
        expect(
          find.text('Định danh eKYC 3 phút • Nhận đặc quyền Zero Cọc'),
          findsOneWidget,
        );
        expect(find.text('Khách thuê xe'), findsOneWidget);
        expect(find.text('Chủ xe / Đối tác'), findsOneWidget);
        expect(find.text('Họ và tên (Theo CCCD / GPLX)'), findsOneWidget);
        expect(find.text('Số điện thoại'), findsOneWidget);
        expect(find.text('Gửi OTP'), findsOneWidget);
        expect(find.text('Mã xác thực OTP (6 số)'), findsOneWidget);
        expect(find.text('Tạo mật khẩu'), findsOneWidget);
        expect(find.text('Điều khoản & Chính sách bảo mật'), findsOneWidget);
        expect(find.text('ĐĂNG KÝ & ĐỊNH DANH eKYC'), findsOneWidget);
        expect(find.text('Đã có tài khoản? '), findsOneWidget);
        expect(find.text('Đăng nhập'), findsOneWidget);

        // Mặc định chọn Khách thuê xe -> nhấn đổi sang Chủ xe / Đối tác -> đổi ngược lại
        expect(
          container.read(registerControllerProvider).selectedRole,
          UserRole.renter,
        );
        await tester.tap(find.byKey(const Key('register_role_owner_chip')));
        await tester.pumpAndSettle();
        expect(
          container.read(registerControllerProvider).selectedRole,
          UserRole.owner,
        );
        await tester.tap(find.byKey(const Key('register_role_renter_chip')));
        await tester.pumpAndSettle();
        expect(
          container.read(registerControllerProvider).selectedRole,
          UserRole.renter,
        );

        // Bật/tắt mắt hiển thị Tạo mật khẩu
        TextField readPwdField() => tester.widget<TextField>(
          find.descendant(
            of: find.byKey(const Key('register_password_input')),
            matching: find.byType(TextField),
          ),
        );
        expect(readPwdField().obscureText, isTrue);
        await tester.tap(
          find.byKey(const Key('register_password_visibility_toggle')),
        );
        await tester.pump();
        expect(readPwdField().obscureText, isFalse);
      },
    );

    testWidgets(
      '6 ô OTP hỗ trợ tự tiến ô, lùi Backspace, dán 6 chữ số & bộ đếm 60s -> Gửi lại mã OTP',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = ProviderContainer(
          overrides: [
            appEnvProvider.overrideWithValue(_testDevEnv),
            authTokenStoreProvider.overrideWithValue(InMemoryAuthTokenStore()),
            drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
            biometricReauthServiceProvider.overrideWithValue(
              _fakeBiometricReauthService(),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapScreen(const RegisterScreen(), container: container),
        );
        await tester.pumpAndSettle();

        // 1. Nhập SĐT và nhấn Gửi OTP -> đếm ngược bắt đầu từ 60s
        await tester.enterText(
          find.byKey(const Key('register_phone_input')),
          '0909123456',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('register_send_otp_btn')));
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('Gửi lại sau 60s'), findsOneWidget);

        // Sau 6 giây -> hiển thị `Gửi lại sau 54s` khớp chuẩn mockup!
        await tester.pump(const Duration(seconds: 6));
        expect(find.text('Gửi lại sau 54s'), findsOneWidget);

        // Sau 54 giây nữa (về 0s) -> chuyển thành liên kết `Gửi lại mã OTP`
        await tester.pump(const Duration(seconds: 54));
        expect(find.text('Gửi lại mã OTP'), findsOneWidget);

        // 2. Gõ từng chữ số vào ô 0 -> tự động tiến focus sang ô 1
        await tester.tap(find.byKey(const Key('register_otp_box_0')));
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('register_otp_box_0')),
          '4',
        );
        await tester.pump();
        final box1Field = tester.widget<TextField>(
          find.byKey(const Key('register_otp_box_1')),
        );
        expect(box1Field.focusNode?.hasFocus, isTrue);

        // 3. Nhấn Backspace khi ô 1 đang trống -> lùi focus về ô 0 và xóa ô 0
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        final box0FieldAfterBackspace = tester.widget<TextField>(
          find.byKey(const Key('register_otp_box_0')),
        );
        expect(box0FieldAfterBackspace.focusNode?.hasFocus, isTrue);
        expect(box0FieldAfterBackspace.controller?.text, isEmpty);

        // 4. Dán đồng loạt chuỗi 6 chữ số `482915` -> tự điền đều 6 ô
        await tester.enterText(
          find.byKey(const Key('register_otp_box_0')),
          '482915',
        );
        await tester.pump();
        const expectedDigits = <String>['4', '8', '2', '9', '1', '5'];
        for (var i = 0; i < 6; i++) {
          final box = tester.widget<TextField>(
            find.byKey(Key('register_otp_box_$i')),
          );
          expect(box.controller?.text, expectedDigits[i]);
        }
        expect(container.read(registerControllerProvider).otpCode, '482915');
      },
    );

    testWidgets(
      'checkbox điều khoản & liên kết mở Granular Consent BottomSheet 4 công tắc độc lập Luật 91/2025',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = ProviderContainer(
          overrides: [
            appEnvProvider.overrideWithValue(_testDevEnv),
            authTokenStoreProvider.overrideWithValue(InMemoryAuthTokenStore()),
            drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
            biometricReauthServiceProvider.overrideWithValue(
              _fakeBiometricReauthService(),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapScreen(const RegisterScreen(), container: container),
        );
        await tester.pumpAndSettle();

        // Bật/tắt checkbox trực tiếp
        expect(
          container.read(registerControllerProvider).termsAccepted,
          isFalse,
        );
        await tester.tap(find.byKey(const Key('register_terms_checkbox')));
        await tester.pump();
        expect(
          container.read(registerControllerProvider).termsAccepted,
          isTrue,
        );
        await tester.tap(find.byKey(const Key('register_terms_checkbox')));
        await tester.pump();
        expect(
          container.read(registerControllerProvider).termsAccepted,
          isFalse,
        );

        // Nhấn liên kết "Điều khoản & Chính sách bảo mật" -> mở BottomSheet 4 công tắc độc lập
        await tester.tap(find.byKey(const Key('register_terms_link')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('register_consent_sheet_title')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('register_consent_switch_basic')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('register_consent_switch_biometric')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('register_consent_switch_telematics')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('register_consent_switch_marketing')),
          findsOneWidget,
        );

        // Tiếp thị bắt buộc mặc định TẮT theo Luật 91/2025
        final marketingTile = tester.widget<SwitchListTile>(
          find.byKey(const Key('register_consent_switch_marketing')),
        );
        expect(marketingTile.value, isFalse);

        // Bật mục (3) độc lập và xác nhận
        await tester.tap(
          find.byKey(const Key('register_consent_switch_telematics')),
        );
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('register_consent_confirm_btn')),
        );
        await tester.tap(find.byKey(const Key('register_consent_confirm_btn')));
        await tester.pumpAndSettle();

        final stateAfter = container.read(registerControllerProvider);
        expect(stateAfter.termsAccepted, isTrue);
        expect(stateAfter.consents.basicContract, isTrue);
        expect(stateAfter.consents.biometricAndId, isTrue);
        expect(stateAfter.consents.vehicleTelematics, isTrue);
        expect(stateAfter.consents.marketingPromotions, isFalse);
      },
    );
  });

  group(
    'GoRouter Navigation — /auth -> /auth/login ⇄ /auth/register & Submit eKYC',
    () {
      testWidgets(
        'điều hướng mượt /auth -> /auth/login ⇄ /auth/register qua segmented pill, footer & nút Back',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final container = ProviderContainer(
            overrides: [
              appEnvProvider.overrideWithValue(_testDevEnv),
              authTokenStoreProvider.overrideWithValue(
                InMemoryAuthTokenStore(),
              ),
              drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
            ],
          );
          addTearDown(container.dispose);
          container.read(sessionProvider.notifier).signOut();

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: const DrivoApp(),
            ),
          );
          await tester.pumpAndSettle();

          final router = container.read(appRouterProvider);
          expect(
            router.routerDelegate.currentConfiguration.uri.path,
            '/auth/login',
          );

          // 1. Segmented pill "Đăng ký" -> /auth/register
          await tester.tap(find.byKey(const Key('auth_tab_register')));
          await tester.pumpAndSettle();
          expect(
            router.routerDelegate.currentConfiguration.uri.path,
            '/auth/register',
          );
          expect(find.text('Tạo tài khoản DRIVO'), findsOneWidget);

          // 2. Nút chevron_left AppBar -> quay về /auth/login
          await tester.tap(find.byKey(const Key('register_back_btn')));
          await tester.pumpAndSettle();
          expect(
            router.routerDelegate.currentConfiguration.uri.path,
            '/auth/login',
          );

          // 3. Footer "Đăng ký ngay" -> /auth/register
          await tester.tap(find.byKey(const Key('auth_goto_register_link')));
          await tester.pumpAndSettle();
          expect(
            router.routerDelegate.currentConfiguration.uri.path,
            '/auth/register',
          );

          // 4. Footer "Đăng nhập" -> /auth/login
          await tester.tap(find.byKey(const Key('register_goto_login_link')));
          await tester.pumpAndSettle();
          expect(
            router.routerDelegate.currentConfiguration.uri.path,
            '/auth/login',
          );

          // 5. Alias /auth -> tự chuyển hướng sang /auth/login
          router.go('/auth');
          await tester.pumpAndSettle();
          expect(
            router.routerDelegate.currentConfiguration.uri.path,
            '/auth/login',
          );

          // 6. Hoàn tất form Đăng ký -> chuyển vào /ekyc
          router.go('/auth/register');
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const Key('register_fullname_input')),
            'Nguyễn Văn Duy',
          );
          await tester.enterText(
            find.byKey(const Key('register_phone_input')),
            '0909123456',
          );
          await tester.enterText(
            find.byKey(const Key('register_otp_box_0')),
            '482915',
          );
          await tester.enterText(
            find.byKey(const Key('register_password_input')),
            'Drivo2026!',
          );
          await tester.tap(find.byKey(const Key('register_terms_checkbox')));
          await tester.pump();
          await tester.tap(find.byKey(const Key('register_submit_btn')));
          await tester.pumpAndSettle();

          expect(container.read(sessionProvider).isAuthenticated, isTrue);
          expect(container.read(sessionProvider).displayName, 'Nguyễn Văn Duy');
          expect(router.routerDelegate.currentConfiguration.uri.path, '/ekyc');
        },
      );
    },
  );

  group('Zero RenderFlex Overflow Matrix — 360x800 & 412x915 (Normal + Keyboard Open)', () {
    Future<void> verifyNoOverflow(
      WidgetTester tester, {
      required Widget screen,
      required Size viewport,
      required EdgeInsets viewInsets,
      TargetPlatform? platformOverride,
    }) async {
      final capturedErrors = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        capturedErrors.add(details);
      };
      if (platformOverride != null) {
        debugDefaultTargetPlatformOverride = platformOverride;
      }

      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;

      try {
        await tester.pumpWidget(_wrapScreen(screen, viewInsets: viewInsets));
        await tester.pumpAndSettle();

        // Cuộn thử xuống cuối để xác nhận cuộn mượt khi bàn phím ảo mở.
        final scrollables = find.byType(Scrollable);
        if (scrollables.evaluate().isNotEmpty) {
          await tester.drag(scrollables.first, const Offset(0, -250));
          await tester.pumpAndSettle();
        }
      } finally {
        FlutterError.onError = previousOnError;
        debugDefaultTargetPlatformOverride = null;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }

      expect(
        capturedErrors,
        isEmpty,
        reason:
            'Phát hiện lỗi layout/overflow tại $viewport (viewInsets=$viewInsets): '
            '${capturedErrors.map((e) => e.exceptionAsString()).join('\n')}',
      );
    }

    testWidgets(
      'LoginScreen: 0 overflow trên 360x800 (bình thường & bàn phím mở 300dp)',
      (tester) async {
        await verifyNoOverflow(
          tester,
          screen: const LoginScreen(),
          viewport: const Size(360, 800),
          viewInsets: EdgeInsets.zero,
        );
        await verifyNoOverflow(
          tester,
          screen: const LoginScreen(),
          viewport: const Size(360, 800),
          viewInsets: const EdgeInsets.only(bottom: 300),
        );
        await verifyNoOverflow(
          tester,
          screen: const LoginScreen(),
          viewport: const Size(360, 800),
          viewInsets: const EdgeInsets.only(bottom: 300),
          platformOverride: TargetPlatform.iOS,
        );
      },
    );

    testWidgets(
      'LoginScreen: 0 overflow trên 412x915 (bình thường & bàn phím mở 300dp)',
      (tester) async {
        await verifyNoOverflow(
          tester,
          screen: const LoginScreen(),
          viewport: const Size(412, 915),
          viewInsets: EdgeInsets.zero,
        );
        await verifyNoOverflow(
          tester,
          screen: const LoginScreen(),
          viewport: const Size(412, 915),
          viewInsets: const EdgeInsets.only(bottom: 300),
        );
      },
    );

    testWidgets(
      'RegisterScreen: 0 overflow trên 360x800 (bình thường & bàn phím mở 300dp)',
      (tester) async {
        await verifyNoOverflow(
          tester,
          screen: const RegisterScreen(),
          viewport: const Size(360, 800),
          viewInsets: EdgeInsets.zero,
        );
        await verifyNoOverflow(
          tester,
          screen: const RegisterScreen(),
          viewport: const Size(360, 800),
          viewInsets: const EdgeInsets.only(bottom: 300),
        );
      },
    );

    testWidgets(
      'RegisterScreen: 0 overflow trên 412x915 (bình thường & bàn phím mở 300dp)',
      (tester) async {
        await verifyNoOverflow(
          tester,
          screen: const RegisterScreen(),
          viewport: const Size(412, 915),
          viewInsets: EdgeInsets.zero,
        );
        await verifyNoOverflow(
          tester,
          screen: const RegisterScreen(),
          viewport: const Size(412, 915),
          viewInsets: const EdgeInsets.only(bottom: 300),
        );
      },
    );
  });
}
