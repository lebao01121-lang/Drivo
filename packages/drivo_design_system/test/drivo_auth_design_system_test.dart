import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('DrivoAuthTokens', () {
    test('khớp chính xác toàn bộ mã màu thương hiệu và gradient hero', () {
      expect(DrivoAuthTokens.electricTeal, const Color(0xFF00A9C6));
      expect(DrivoAuthTokens.electricTealDark, const Color(0xFF008BA3));
      expect(DrivoAuthTokens.deepNavy, const Color(0xFF0F2336));
      expect(DrivoAuthTokens.bodySlate, const Color(0xFF475569));
      expect(DrivoAuthTokens.mutedGray, const Color(0xFF64748B));
      expect(DrivoAuthTokens.bodyDark, const Color(0xFF1E293B));
      expect(DrivoAuthTokens.bodyTerms, const Color(0xFF334155));
      expect(DrivoAuthTokens.outlineBorder, const Color(0xFFCBD5E1));
      expect(DrivoAuthTokens.otpBorder, const Color(0xFF94A3B8));
      expect(DrivoAuthTokens.segmentedTrackBg, const Color(0xFFF4F7F9));
      expect(DrivoAuthTokens.segmentedTrackBorder, const Color(0xFFE2E8F0));
      expect(DrivoAuthTokens.emeraldBadgeBg, const Color(0xFFE6F6F0));
      expect(DrivoAuthTokens.emeraldTrust, const Color(0xFF059669));
      expect(DrivoAuthTokens.emeraldTrustBright, const Color(0xFF10B981));
      expect(DrivoAuthTokens.iceHeaderTop, const Color(0xFFE4F5F8));
      expect(DrivoAuthTokens.surfaceWhite, const Color(0xFFFFFFFF));

      expect(DrivoAuthTokens.iceHeaderGradient.begin, Alignment.topCenter);
      expect(DrivoAuthTokens.iceHeaderGradient.end, Alignment.bottomCenter);
      expect(DrivoAuthTokens.iceHeaderGradient.colors, const <Color>[
        Color(0xFFE4F5F8),
        Color(0xFFF3FBFD),
        Color(0xFFFFFFFF),
      ]);
    });

    test(
      'authInputDecoration thiết lập viền M3, bo góc 10 và nhãn luôn nổi',
      () {
        const BoxConstraints prefixConstraints = BoxConstraints(minWidth: 72);
        const BoxConstraints suffixConstraints = BoxConstraints(minWidth: 44);

        final InputDecoration decoration = DrivoAuthTokens.authInputDecoration(
          labelText: 'Số điện thoại',
          hintText: '0909 123 456',
          prefixIcon: const VietnamFlagIcon(),
          suffixIcon: const Icon(Icons.visibility_outlined),
          prefixIconConstraints: prefixConstraints,
          suffixIconConstraints: suffixConstraints,
        );

        expect(decoration.labelText, 'Số điện thoại');
        expect(decoration.hintText, '0909 123 456');
        expect(decoration.floatingLabelBehavior, FloatingLabelBehavior.always);
        expect(decoration.filled, isTrue);
        expect(decoration.fillColor, DrivoAuthTokens.surfaceWhite);
        expect(decoration.prefixIconConstraints, prefixConstraints);
        expect(decoration.suffixIconConstraints, suffixConstraints);

        final OutlineInputBorder enabled =
            decoration.enabledBorder! as OutlineInputBorder;
        expect(enabled.borderRadius, BorderRadius.circular(10));
        expect(enabled.borderSide.color, DrivoAuthTokens.outlineBorder);
        expect(enabled.borderSide.width, 1.0);

        final OutlineInputBorder focused =
            decoration.focusedBorder! as OutlineInputBorder;
        expect(focused.borderRadius, BorderRadius.circular(10));
        expect(focused.borderSide.color, DrivoAuthTokens.electricTeal);
        expect(focused.borderSide.width, 1.6);

        final WidgetStateTextStyle floatingStyle =
            decoration.floatingLabelStyle! as WidgetStateTextStyle;
        expect(
          floatingStyle.resolve(<WidgetState>{}).color,
          DrivoAuthTokens.bodySlate,
        );
        expect(
          floatingStyle.resolve(<WidgetState>{WidgetState.focused}).color,
          DrivoAuthTokens.electricTeal,
        );
      },
    );

    test('primaryPillButtonStyle cấu hình StadiumBorder phẳng #00A9C6', () {
      final ButtonStyle defaultStyle = DrivoAuthTokens.primaryPillButtonStyle();
      expect(
        defaultStyle.shape?.resolve(<WidgetState>{}),
        isA<StadiumBorder>(),
      );
      expect(
        defaultStyle.backgroundColor?.resolve(<WidgetState>{}),
        DrivoAuthTokens.electricTeal,
      );
      expect(
        defaultStyle.foregroundColor?.resolve(<WidgetState>{}),
        DrivoAuthTokens.surfaceWhite,
      );
      expect(defaultStyle.elevation?.resolve(<WidgetState>{}), 0);
      expect(defaultStyle.minimumSize?.resolve(<WidgetState>{})?.height, 50);

      final TextStyle? textStyle = defaultStyle.textStyle?.resolve(
        <WidgetState>{},
      );
      expect(textStyle?.fontSize, 15);
      expect(textStyle?.fontWeight, FontWeight.w700);

      final ButtonStyle tallStyle = DrivoAuthTokens.primaryPillButtonStyle(
        minHeight: 52,
      );
      expect(tallStyle.minimumSize?.resolve(<WidgetState>{})?.height, 52);
    });

    testWidgets('render TextFormField và FilledButton dùng helper mượt mà', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: DrivoTheme.forRole(DrivoUiRole.renter),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: <Widget>[
                  TextFormField(
                    decoration: DrivoAuthTokens.authInputDecoration(
                      labelText: 'Số điện thoại',
                      hintText: '0909 123 456',
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: DrivoAuthTokens.primaryPillButtonStyle(),
                      onPressed: () {},
                      child: const Text('ĐĂNG NHẬP'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Số điện thoại'), findsOneWidget);
      expect(find.text('ĐĂNG NHẬP'), findsOneWidget);
      expect(tester.getSize(find.byType(FilledButton)).height, 50);
      expect(
        tester.getSize(find.byType(TextFormField)).height,
        inInclusiveRange(50, 60),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Drivo brand CustomPainter vectors', () {
    testWidgets(
      'render đầy đủ 5 vector widget với kích thước mặc định không lỗi',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: <Widget>[
                    IceWaveHeaderBackdrop(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Column(
                          children: <Widget>[
                            DrivoLogoMark(),
                            SizedBox(height: 8),
                            Text('DRIVO'),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        VietnamFlagIcon(),
                        SizedBox(width: 12),
                        GoogleGIcon(),
                        SizedBox(width: 12),
                        ZaloLogoIcon(),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.byType(IceWaveHeaderBackdrop), findsOneWidget);
        expect(find.byType(DrivoLogoMark), findsOneWidget);
        expect(find.byType(VietnamFlagIcon), findsOneWidget);
        expect(find.byType(GoogleGIcon), findsOneWidget);
        expect(find.byType(ZaloLogoIcon), findsOneWidget);
        expect(find.text('DRIVO'), findsOneWidget);

        expect(tester.getSize(find.byType(DrivoLogoMark)), const Size(64, 64));
        expect(
          tester.getSize(find.byType(VietnamFlagIcon)),
          const Size(20, 14),
        );
        expect(tester.getSize(find.byType(GoogleGIcon)), const Size(20, 20));
        expect(tester.getSize(find.byType(ZaloLogoIcon)), const Size(22, 22));
        expect(tester.getSize(find.byType(IceWaveHeaderBackdrop)).width, 800);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'hỗ trợ kích thước tùy chỉnh và kích thước 0 an toàn không ngoại lệ',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  DrivoLogoMark(size: 80),
                  VietnamFlagIcon(width: 30, height: 21),
                  GoogleGIcon(size: 28),
                  ZaloLogoIcon(size: 32),
                  DrivoLogoMark(size: 0),
                  VietnamFlagIcon(width: 0, height: 0),
                  GoogleGIcon(size: 0),
                  ZaloLogoIcon(size: 0),
                  SizedBox(
                    width: 0,
                    height: 0,
                    child: IceWaveHeaderBackdrop(child: SizedBox.shrink()),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(
          tester.getSize(find.byType(DrivoLogoMark).first),
          const Size(80, 80),
        );
        expect(
          tester.getSize(find.byType(VietnamFlagIcon).first),
          const Size(30, 21),
        );
        expect(
          tester.getSize(find.byType(GoogleGIcon).first),
          const Size(28, 28),
        );
        expect(
          tester.getSize(find.byType(ZaloLogoIcon).first),
          const Size(32, 32),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
