import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('DrivoCheckoutTokens', () {
    test(
      'khớp chính xác toàn bộ mã màu thương hiệu và gradient cho Cluster 1',
      () {
        expect(DrivoCheckoutTokens.electricTeal, const Color(0xFF00A9C6));
        expect(DrivoCheckoutTokens.electricTealDark, const Color(0xFF008BA3));
        expect(DrivoCheckoutTokens.deepNavy, const Color(0xFF0F2336));
        expect(DrivoCheckoutTokens.emeraldGreen, const Color(0xFF10B981));
        expect(DrivoCheckoutTokens.emeraldDark, const Color(0xFF059669));
        expect(DrivoCheckoutTokens.emeraldSoftBg, const Color(0xFFF2FBF7));
        expect(DrivoCheckoutTokens.emeraldSoftBorder, const Color(0xFFC6EFE0));
        expect(DrivoCheckoutTokens.emeraldBadgeBg, const Color(0xFFE6F6F0));
        expect(DrivoCheckoutTokens.iceTintBg, const Color(0xFFE0F4F8));
        expect(DrivoCheckoutTokens.infoBlueBg, const Color(0xFFE0F2FE));
        expect(DrivoCheckoutTokens.infoBlueText, const Color(0xFF0369A1));
        expect(DrivoCheckoutTokens.warningAmberBg, const Color(0xFFFEF3C7));
        expect(DrivoCheckoutTokens.warningAmberBorder, const Color(0xFFFCD34D));
        expect(DrivoCheckoutTokens.warningAmberText, const Color(0xFF92400E));
        expect(DrivoCheckoutTokens.dangerRed, const Color(0xFFDC2626));
        expect(DrivoCheckoutTokens.dangerSoftBg, const Color(0xFFFEF2F2));
        expect(DrivoCheckoutTokens.dangerSoftBorder, const Color(0xFFFECACA));
        expect(DrivoCheckoutTokens.surfaceWhite, const Color(0xFFFFFFFF));
        expect(DrivoCheckoutTokens.surfaceMuted, const Color(0xFFF8FAFC));
        expect(DrivoCheckoutTokens.segmentedTrackBg, const Color(0xFFF4F7F9));
        expect(DrivoCheckoutTokens.cardBorder, const Color(0xFFE2E8F0));
        expect(DrivoCheckoutTokens.outlineBorder, const Color(0xFFCBD5E1));
        expect(DrivoCheckoutTokens.bodyDark, const Color(0xFF1E293B));
        expect(DrivoCheckoutTokens.bodySlate, const Color(0xFF475569));
        expect(DrivoCheckoutTokens.mutedGray, const Color(0xFF64748B));

        expect(DrivoCheckoutTokens.ctaGradient.begin, Alignment.centerLeft);
        expect(DrivoCheckoutTokens.ctaGradient.end, Alignment.centerRight);
        expect(DrivoCheckoutTokens.ctaGradient.colors, const <Color>[
          Color(0xFF00A9C6),
          Color(0xFF10B981),
        ]);

        expect(
          DrivoCheckoutTokens.iceHeaderGradient.begin,
          Alignment.topCenter,
        );
        expect(
          DrivoCheckoutTokens.iceHeaderGradient.end,
          Alignment.bottomCenter,
        );
        expect(DrivoCheckoutTokens.iceHeaderGradient.colors, const <Color>[
          Color(0xFFE4F5F8),
          Color(0xFFFFFFFF),
        ]);
      },
    );

    test('đồng bộ token với DrivoAuthTokens, DrivoHomeTokens, DrivoSearchTokens và DrivoDetailTokens', () {
      expect(DrivoCheckoutTokens.electricTeal, DrivoAuthTokens.electricTeal);
      expect(
        DrivoCheckoutTokens.electricTealDark,
        DrivoAuthTokens.electricTealDark,
      );
      expect(DrivoCheckoutTokens.deepNavy, DrivoAuthTokens.deepNavy);
      expect(DrivoCheckoutTokens.emeraldGreen, DrivoDetailTokens.emeraldGreen);
      expect(DrivoCheckoutTokens.emeraldDark, DrivoDetailTokens.emeraldDark);
      expect(
        DrivoCheckoutTokens.emeraldSoftBg,
        DrivoDetailTokens.emeraldSoftBg,
      );
      expect(
        DrivoCheckoutTokens.emeraldSoftBorder,
        DrivoDetailTokens.emeraldSoftBorder,
      );
      expect(
        DrivoCheckoutTokens.emeraldBadgeBg,
        DrivoAuthTokens.emeraldBadgeBg,
      );
      expect(DrivoCheckoutTokens.iceTintBg, DrivoHomeTokens.activeChipFill);
      expect(
        DrivoCheckoutTokens.infoBlueBg,
        DrivoSearchTokens.insuranceBadgeBg,
      );
      expect(
        DrivoCheckoutTokens.infoBlueText,
        DrivoSearchTokens.insuranceBadgeText,
      );
      expect(
        DrivoCheckoutTokens.warningAmberBg,
        DrivoDetailTokens.warningAmberBg,
      );
      expect(
        DrivoCheckoutTokens.warningAmberBorder,
        DrivoDetailTokens.warningAmberBorder,
      );
      expect(
        DrivoCheckoutTokens.warningAmberText,
        DrivoDetailTokens.warningAmberText,
      );
      expect(DrivoCheckoutTokens.surfaceWhite, DrivoAuthTokens.surfaceWhite);
      expect(DrivoCheckoutTokens.surfaceMuted, DrivoDetailTokens.chipSurface);
      expect(
        DrivoCheckoutTokens.segmentedTrackBg,
        DrivoAuthTokens.segmentedTrackBg,
      );
      expect(DrivoCheckoutTokens.cardBorder, DrivoDetailTokens.cardBorder);
      expect(DrivoCheckoutTokens.outlineBorder, DrivoAuthTokens.outlineBorder);
      expect(DrivoCheckoutTokens.bodyDark, DrivoAuthTokens.bodyDark);
      expect(DrivoCheckoutTokens.bodySlate, DrivoAuthTokens.bodySlate);
      expect(DrivoCheckoutTokens.mutedGray, DrivoAuthTokens.mutedGray);
    });

    test('floatingInputDecoration thiết lập viền M3 bo góc 10dp, nhãn nổi và padding ngang 16dp', () {
      final InputDecoration decoration =
          DrivoCheckoutTokens.floatingInputDecoration(
            labelText: 'Mã OTP ký hợp đồng',
            hintText: 'Nhập 6 chữ số',
            prefixIcon: const Icon(Icons.pin_outlined),
            suffixIcon: const Icon(Icons.verified_outlined),
          );

      expect(decoration.labelText, 'Mã OTP ký hợp đồng');
      expect(decoration.hintText, 'Nhập 6 chữ số');
      expect(decoration.floatingLabelBehavior, FloatingLabelBehavior.always);
      expect(decoration.filled, isTrue);
      expect(decoration.fillColor, DrivoCheckoutTokens.surfaceWhite);

      final EdgeInsets padding = decoration.contentPadding! as EdgeInsets;
      expect(padding.left, 16);
      expect(padding.right, 16);

      final OutlineInputBorder enabled =
          decoration.enabledBorder! as OutlineInputBorder;
      expect(enabled.borderRadius, BorderRadius.circular(10));
      expect(enabled.borderSide.color, DrivoCheckoutTokens.outlineBorder);
      expect(enabled.borderSide.width, 1.0);

      final OutlineInputBorder focused =
          decoration.focusedBorder! as OutlineInputBorder;
      expect(focused.borderRadius, BorderRadius.circular(10));
      expect(focused.borderSide.color, DrivoCheckoutTokens.electricTeal);
      expect(focused.borderSide.width, 1.6);

      final OutlineInputBorder error =
          decoration.errorBorder! as OutlineInputBorder;
      expect(error.borderRadius, BorderRadius.circular(10));
      expect(error.borderSide.color, DrivoCheckoutTokens.dangerRed);

      final WidgetStateTextStyle floatingStyle =
          decoration.floatingLabelStyle! as WidgetStateTextStyle;
      expect(
        floatingStyle.resolve(<WidgetState>{}).color,
        DrivoCheckoutTokens.bodySlate,
      );
      expect(
        floatingStyle.resolve(<WidgetState>{WidgetState.focused}).color,
        DrivoCheckoutTokens.electricTeal,
      );
      expect(
        floatingStyle.resolve(<WidgetState>{WidgetState.error}).color,
        DrivoCheckoutTokens.dangerRed,
      );
    });

    testWidgets('render TextField với floatingInputDecoration không lỗi', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: DrivoTheme.forRole(DrivoUiRole.renter),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                decoration: DrivoCheckoutTokens.floatingInputDecoration(
                  labelText: 'Giá đề xuất theo ngày',
                  hintText: '850.000',
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Giá đề xuất theo ngày'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('DrivoCheckoutStepper', () {
    for (final int step in const <int>[0, 1, 2]) {
      testWidgets(
        'render bước $step mượt mà không tràn viền tại chiều rộng hẹp 320dp',
        (WidgetTester tester) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: DrivoTheme.forRole(DrivoUiRole.renter),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 320,
                    child: DrivoCheckoutStepper(currentStep: step),
                  ),
                ),
              ),
            ),
          );

          expect(find.byType(DrivoCheckoutStepper), findsOneWidget);
          expect(find.text('Đặt xe'), findsOneWidget);
          expect(find.text('Thanh toán'), findsOneWidget);
          expect(find.text('Hợp đồng'), findsOneWidget);
          expect(find.byIcon(Icons.check_rounded), findsNWidgets(step));
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'xử lý an toàn danh sách bước rỗng và danh sách bước tùy chỉnh',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                child: Column(
                  children: <Widget>[
                    DrivoCheckoutStepper(currentStep: 0, steps: <String>[]),
                    DrivoCheckoutStepper(
                      currentStep: 1,
                      steps: <String>['Bước 1', 'Bước 2'],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.text('Bước 1'), findsOneWidget);
        expect(find.text('Bước 2'), findsOneWidget);
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoSecureScreenBadge', () {
    testWidgets(
      'hiển thị huy hiệu xanh ngọc khi kích hoạt và trạng thái chờ khi tắt',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.renter),
            home: Scaffold(
              appBar: AppBar(
                title: const Text('Thanh toán TGTT'),
                actions: const <Widget>[
                  Padding(
                    padding: EdgeInsets.only(right: 12),
                    child: DrivoSecureScreenBadge(
                      key: Key('badge_active'),
                      isActive: true,
                    ),
                  ),
                ],
              ),
              body: const Column(
                children: <Widget>[
                  DrivoSecureScreenBadge(
                    key: Key('badge_inactive'),
                    isActive: false,
                    label: 'Đang bảo vệ',
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('FLAG_SECURE'), findsOneWidget);
        expect(find.text('Đang bảo vệ'), findsOneWidget);
        expect(find.byIcon(Icons.verified_user_rounded), findsOneWidget);
        expect(find.byIcon(Icons.shield_outlined), findsOneWidget);

        final DecoratedBox activeBox = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byKey(const Key('badge_active')),
            matching: find.byType(DecoratedBox),
          ),
        );
        final ShapeDecoration activeDeco =
            activeBox.decoration as ShapeDecoration;
        expect(activeDeco.color, DrivoCheckoutTokens.emeraldBadgeBg);
        expect(activeDeco.shape, isA<StadiumBorder>());

        final DecoratedBox inactiveBox = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byKey(const Key('badge_inactive')),
            matching: find.byType(DecoratedBox),
          ),
        );
        final ShapeDecoration inactiveDeco =
            inactiveBox.decoration as ShapeDecoration;
        expect(inactiveDeco.color, DrivoCheckoutTokens.surfaceMuted);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoSectionCard', () {
    testWidgets('render thẻ trắng bo góc 16dp có và không có phần đầu', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: Column(
                children: <Widget>[
                  DrivoSectionCard(
                    key: Key('card_with_header'),
                    title: 'Phương thức thanh toán',
                    subtitle: 'Trực tuyến qua đối tác TGTT',
                    icon: Icons.account_balance_outlined,
                    trailing: Text('BR-05'),
                    child: Text('Nội dung thẻ 1'),
                  ),
                  SizedBox(height: 12),
                  DrivoSectionCard(
                    key: Key('card_plain'),
                    padding: EdgeInsets.all(18),
                    child: Text('Nội dung thẻ 2'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Phương thức thanh toán'), findsOneWidget);
      expect(find.text('Trực tuyến qua đối tác TGTT'), findsOneWidget);
      expect(find.byIcon(Icons.account_balance_outlined), findsOneWidget);
      expect(find.text('BR-05'), findsOneWidget);
      expect(find.text('Nội dung thẻ 1'), findsOneWidget);
      expect(find.text('Nội dung thẻ 2'), findsOneWidget);

      final DecoratedBox cardBox = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byKey(const Key('card_with_header')),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final BoxDecoration deco = cardBox.decoration as BoxDecoration;
      expect(deco.color, DrivoCheckoutTokens.surfaceWhite);
      expect(deco.borderRadius, BorderRadius.circular(16));
      expect(
        (deco.border! as Border).top.color,
        DrivoCheckoutTokens.cardBorder,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'hỗ trợ SwitchListTile và CheckboxListTile bên trong không dính lỗi debug Material',
      (WidgetTester tester) async {
        bool deliveryEnabled = false;
        bool termsAccepted = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.renter),
            home: Scaffold(
              body: StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) {
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: DrivoSectionCard(
                      title: 'Tùy chọn giao nhận',
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          SwitchListTile(
                            key: const Key('section_card_switch_tile'),
                            title: const Text('Giao xe tận nơi'),
                            value: deliveryEnabled,
                            onChanged: (bool value) =>
                                setState(() => deliveryEnabled = value),
                          ),
                          CheckboxListTile(
                            key: const Key('section_card_checkbox_tile'),
                            title: const Text('Xác nhận điều khoản'),
                            value: termsAccepted,
                            onChanged: (bool? value) =>
                                setState(() => termsAccepted = value ?? false),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('section_card_switch_tile')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('section_card_checkbox_tile')));
        await tester.pumpAndSettle();

        expect(deliveryEnabled, isTrue);
        expect(termsAccepted, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoTrustNoticeBanner', () {
    testWidgets(
      'render đầy đủ 4 tông màu ngữ nghĩa không tràn viền tại 320dp',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: SizedBox(
                  width: 320,
                  child: Column(
                    children: <Widget>[
                      DrivoTrustNoticeBanner(
                        key: Key('banner_emerald'),
                        tone: DrivoNoticeTone.emerald,
                        title: 'Dòng tiền bảo đảm qua TGTT',
                        message:
                            'Không lưu thông tin thẻ thanh toán trên máy chủ.',
                      ),
                      SizedBox(height: 8),
                      DrivoTrustNoticeBanner(
                        key: Key('banner_info'),
                        tone: DrivoNoticeTone.info,
                        title: 'Quy chuẩn bảo hiểm MIC',
                        message: 'Khấu trừ tiêu chuẩn công bố minh bạch.',
                      ),
                      SizedBox(height: 8),
                      DrivoTrustNoticeBanner(
                        key: Key('banner_warning'),
                        tone: DrivoNoticeTone.warning,
                        title: 'Lưu ý điều kiện GPLX',
                      ),
                      SizedBox(height: 8),
                      DrivoTrustNoticeBanner(
                        key: Key('banner_danger'),
                        tone: DrivoNoticeTone.danger,
                        title: 'Không thể gửi đề xuất',
                        titleKey: Key('banner_danger_title'),
                        message: 'Chỉ mở cho chuyến thuê từ 7 ngày trở lên.',
                        messageKey: Key('banner_danger_msg'),
                        icon: Icons.gpp_bad_outlined,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        final Map<String, Color> expectedBgByKey = <String, Color>{
          'banner_emerald': DrivoCheckoutTokens.emeraldSoftBg,
          'banner_info': DrivoCheckoutTokens.infoBlueBg,
          'banner_warning': DrivoCheckoutTokens.warningAmberBg,
          'banner_danger': DrivoCheckoutTokens.dangerSoftBg,
        };

        for (final MapEntry<String, Color> entry in expectedBgByKey.entries) {
          final Container container = tester.widget<Container>(
            find
                .descendant(
                  of: find.byKey(Key(entry.key)),
                  matching: find.byType(Container),
                )
                .first,
          );
          final BoxDecoration deco = container.decoration! as BoxDecoration;
          expect(deco.color, entry.value);
          expect(deco.borderRadius, BorderRadius.circular(12));
        }

        expect(find.byKey(const Key('banner_danger_title')), findsOneWidget);
        expect(find.byKey(const Key('banner_danger_msg')), findsOneWidget);
        expect(find.byIcon(Icons.verified_user_rounded), findsOneWidget);
        expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);
        expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
        expect(find.byIcon(Icons.gpp_bad_outlined), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoGradientPillButton', () {
    testWidgets(
      'tương thích FilledButton finder, bật gradient khi kích hoạt và xám khi vô hiệu hóa',
      (WidgetTester tester) async {
        int tapCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.renter),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: <Widget>[
                    DrivoGradientPillButton(
                      key: const Key('enabled_pill_wrap'),
                      buttonKey: const Key('enabled_filled_btn'),
                      label: 'Ký Hợp đồng điện tử',
                      icon: Icons.draw_outlined,
                      onPressed: () => tapCount++,
                    ),
                    const SizedBox(height: 12),
                    const DrivoGradientPillButton(
                      key: Key('disabled_pill_wrap'),
                      buttonKey: Key('disabled_filled_btn'),
                      label: 'Đang xử lý...',
                      onPressed: null,
                      height: 46,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final FilledButton enabledButton = tester.widget<FilledButton>(
          find.byKey(const Key('enabled_filled_btn')),
        );
        expect(enabledButton.onPressed, isNotNull);
        expect(enabledButton.style?.elevation?.resolve(<WidgetState>{}), 0);
        expect(
          enabledButton.style?.shape?.resolve(<WidgetState>{}),
          isA<StadiumBorder>(),
        );
        expect(
          tester.getSize(find.byKey(const Key('enabled_filled_btn'))).height,
          50,
        );

        final DecoratedBox enabledSurface = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: find.byKey(const Key('enabled_pill_wrap')),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        final ShapeDecoration enabledDeco =
            enabledSurface.decoration as ShapeDecoration;
        expect(enabledDeco.shape, isA<StadiumBorder>());
        expect(enabledDeco.gradient, DrivoCheckoutTokens.ctaGradient);
        expect(enabledDeco.color, isNull);

        await tester.tap(find.byKey(const Key('enabled_filled_btn')));
        await tester.pump();
        expect(tapCount, 1);

        final FilledButton disabledButton = tester.widget<FilledButton>(
          find.byKey(const Key('disabled_filled_btn')),
        );
        expect(disabledButton.onPressed, isNull);
        expect(
          tester.getSize(find.byKey(const Key('disabled_filled_btn'))).height,
          46,
        );

        final DecoratedBox disabledSurface = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: find.byKey(const Key('disabled_pill_wrap')),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        final ShapeDecoration disabledDeco =
            disabledSurface.decoration as ShapeDecoration;
        expect(disabledDeco.shape, isA<StadiumBorder>());
        expect(disabledDeco.gradient, isNull);
        expect(disabledDeco.color, isNotNull);

        await tester.tap(find.byKey(const Key('disabled_filled_btn')));
        await tester.pump();
        expect(tapCount, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'an toàn trong Row không giới hạn chiều rộng và nhãn dài tại 320dp',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.renter),
            home: Scaffold(
              body: SizedBox(
                width: 320,
                child: Column(
                  children: <Widget>[
                    DrivoGradientPillButton(
                      buttonKey: const Key('long_label_btn'),
                      label: 'Tạo đơn PENDING_PAYMENT & Sang Thanh toán TGTT',
                      icon: Icons.lock_clock_outlined,
                      onPressed: () {},
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        const Expanded(child: Text('850.000đ')),
                        const SizedBox(width: 8),
                        DrivoGradientPillButton(
                          buttonKey: const Key('row_unbounded_btn'),
                          label: 'Đặt ngay',
                          onPressed: () {},
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: <Widget>[
                        DrivoGradientPillButton(
                          buttonKey: const Key('wrap_compact_btn'),
                          label: 'Nhịp 1',
                          expand: false,
                          onPressed: () {},
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.byKey(const Key('long_label_btn')), findsOneWidget);
        expect(find.byKey(const Key('row_unbounded_btn')), findsOneWidget);
        expect(find.byKey(const Key('wrap_compact_btn')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoOfficialSealArtwork', () {
    testWidgets(
      'render con dấu vector chuẩn kích thước mặc định, tùy biến và an toàn ở 0dp',
      (WidgetTester tester) async {
        Color activeAccent = DrivoCheckoutTokens.emeraldGreen;
        late StateSetter rebuild;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) {
                  rebuild = setState;
                  return Column(
                    children: <Widget>[
                      const DrivoOfficialSealArtwork(key: Key('seal_default')),
                      DrivoOfficialSealArtwork(
                        key: const Key('seal_custom'),
                        size: 56,
                        accentColor: activeAccent,
                      ),
                      const DrivoOfficialSealArtwork(
                        key: Key('seal_zero'),
                        size: 0,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );

        expect(find.byType(DrivoOfficialSealArtwork), findsNWidgets(3));
        expect(
          find.descendant(
            of: find.byType(DrivoOfficialSealArtwork),
            matching: find.byType(CustomPaint),
          ),
          findsNWidgets(3),
        );
        expect(find.byType(Image), findsNothing);
        expect(
          tester.getSize(find.byKey(const Key('seal_default'))),
          const Size(44, 44),
        );
        expect(
          tester.getSize(find.byKey(const Key('seal_custom'))),
          const Size(56, 56),
        );
        expect(tester.getSize(find.byKey(const Key('seal_zero'))), Size.zero);

        rebuild(() {
          activeAccent = DrivoCheckoutTokens.electricTeal;
        });
        await tester.pump();

        expect(tester.takeException(), isNull);
      },
    );
  });
}
