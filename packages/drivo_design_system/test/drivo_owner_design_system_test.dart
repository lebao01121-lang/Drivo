import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('DrivoOwnerTokens', () {
    test(
      'khớp chính xác toàn bộ mã màu thương hiệu và gradient cho Cluster 4',
      () {
        expect(DrivoOwnerTokens.deepNavy, const Color(0xFF0F2336));
        expect(DrivoOwnerTokens.ownerNavyLight, const Color(0xFF1B3654));
        expect(DrivoOwnerTokens.electricTeal, const Color(0xFF00A9C6));
        expect(DrivoOwnerTokens.electricTealDark, const Color(0xFF008BA3));
        expect(DrivoOwnerTokens.emeraldGreen, const Color(0xFF10B981));
        expect(DrivoOwnerTokens.emeraldDark, const Color(0xFF059669));
        expect(DrivoOwnerTokens.emeraldSoftBg, const Color(0xFFF2FBF7));
        expect(DrivoOwnerTokens.emeraldSoftBorder, const Color(0xFFC6EFE0));
        expect(DrivoOwnerTokens.iceTintBg, const Color(0xFFE0F4F8));
        expect(DrivoOwnerTokens.warningAmberBg, const Color(0xFFFEF3C7));
        expect(DrivoOwnerTokens.warningAmberBorder, const Color(0xFFFCD34D));
        expect(DrivoOwnerTokens.warningAmberText, const Color(0xFF92400E));
        expect(DrivoOwnerTokens.dangerRed, const Color(0xFFDC2626));
        expect(DrivoOwnerTokens.dangerSoftBg, const Color(0xFFFEF2F2));
        expect(DrivoOwnerTokens.dangerSoftBorder, const Color(0xFFFECACA));
        expect(DrivoOwnerTokens.surfaceWhite, const Color(0xFFFFFFFF));
        expect(DrivoOwnerTokens.surfaceMuted, const Color(0xFFF8FAFC));
        expect(DrivoOwnerTokens.cardBorder, const Color(0xFFE2E8F0));
        expect(DrivoOwnerTokens.outlineBorder, const Color(0xFFCBD5E1));
        expect(DrivoOwnerTokens.bodyDark, const Color(0xFF1E293B));
        expect(DrivoOwnerTokens.bodySlate, const Color(0xFF475569));
        expect(DrivoOwnerTokens.mutedGray, const Color(0xFF64748B));

        expect(DrivoOwnerTokens.ownerHeroGradient.begin, Alignment.centerLeft);
        expect(DrivoOwnerTokens.ownerHeroGradient.end, Alignment.centerRight);
        expect(DrivoOwnerTokens.ownerHeroGradient.colors, const <Color>[
          Color(0xFF083A4F),
          Color(0xFF007991),
        ]);
      },
    );

    test(
      'đồng bộ chặt chẽ với bảng màu hiện hành và giữ nguyên DrivoTheme chủ xe',
      () {
        expect(DrivoOwnerTokens.deepNavy, DrivoAuthTokens.deepNavy);
        expect(DrivoOwnerTokens.electricTeal, DrivoAuthTokens.electricTeal);
        expect(
          DrivoOwnerTokens.electricTealDark,
          DrivoAuthTokens.electricTealDark,
        );
        expect(DrivoOwnerTokens.emeraldGreen, DrivoCheckoutTokens.emeraldGreen);
        expect(DrivoOwnerTokens.emeraldDark, DrivoCheckoutTokens.emeraldDark);
        expect(
          DrivoOwnerTokens.emeraldSoftBg,
          DrivoCheckoutTokens.emeraldSoftBg,
        );
        expect(
          DrivoOwnerTokens.emeraldSoftBorder,
          DrivoCheckoutTokens.emeraldSoftBorder,
        );
        expect(DrivoOwnerTokens.iceTintBg, DrivoHomeTokens.activeChipFill);
        expect(
          DrivoOwnerTokens.warningAmberBg,
          DrivoDetailTokens.warningAmberBg,
        );
        expect(
          DrivoOwnerTokens.warningAmberBorder,
          DrivoDetailTokens.warningAmberBorder,
        );
        expect(
          DrivoOwnerTokens.warningAmberText,
          DrivoDetailTokens.warningAmberText,
        );
        expect(DrivoOwnerTokens.dangerRed, DrivoCheckoutTokens.dangerRed);
        expect(DrivoOwnerTokens.dangerSoftBg, DrivoCheckoutTokens.dangerSoftBg);
        expect(
          DrivoOwnerTokens.dangerSoftBorder,
          DrivoCheckoutTokens.dangerSoftBorder,
        );
        expect(DrivoOwnerTokens.surfaceWhite, DrivoAuthTokens.surfaceWhite);
        expect(DrivoOwnerTokens.surfaceMuted, DrivoDetailTokens.chipSurface);
        expect(DrivoOwnerTokens.cardBorder, DrivoCheckoutTokens.cardBorder);
        expect(
          DrivoOwnerTokens.outlineBorder,
          DrivoCheckoutTokens.outlineBorder,
        );
        expect(DrivoOwnerTokens.bodyDark, DrivoAuthTokens.bodyDark);
        expect(DrivoOwnerTokens.bodySlate, DrivoAuthTokens.bodySlate);
        expect(DrivoOwnerTokens.mutedGray, DrivoAuthTokens.mutedGray);
        expect(
          DrivoOwnerTokens.ownerHeroGradient.colors,
          DrivoHomeTokens.bannerGradient.colors,
        );

        final ThemeData ownerTheme = DrivoTheme.forRole(DrivoUiRole.owner);
        expect(DrivoColors.ownerSeed, const Color(0xFF1D4ED8));
        expect(ownerTheme.useMaterial3, isTrue);
      },
    );
  });

  group('DrivoOwnerHeroBalanceCard', () {
    testWidgets(
      'render dải chuyển sắc chuẩn thương hiệu đầy đủ thông tin và không tràn viền ở 320dp',
      (WidgetTester tester) async {
        int trailingTaps = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.owner),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 320,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: <Widget>[
                        DrivoOwnerHeroBalanceCard(
                          key: const Key('hero_full'),
                          title: 'Thu nhập chờ thanh toán (Số dư đối soát)',
                          amountLabel: '128.450.000đ',
                          subtitle: 'Giải ngân tự động T+1 qua đối tác TGTT về tài khoản ngân hàng chính chủ.',
                          secondaryLabel: 'Khoản dự phòng (Rolling reserve)',
                          secondaryValue: '4.500.000đ',
                          trailing: TextButton(
                            key: const Key('hero_trailing_btn'),
                            style: TextButton.styleFrom(
                              foregroundColor: DrivoOwnerTokens.surfaceWhite,
                              backgroundColor: DrivoOwnerTokens.surfaceWhite
                                  .withValues(alpha: 0.16),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () => trailingTaps++,
                            child: const Text('Chi tiết'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const DrivoOwnerHeroBalanceCard(
                          key: Key('hero_minimal'),
                          title: 'Số dư đối soát kỳ này',
                          amountLabel: '0đ',
                          subtitle: 'Chưa phát sinh chuyến hoàn tất trong kỳ.',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        expect(
          find.text('Thu nhập chờ thanh toán (Số dư đối soát)'),
          findsOneWidget,
        );
        expect(find.text('128.450.000đ'), findsOneWidget);
        expect(find.text('Khoản dự phòng (Rolling reserve)'), findsOneWidget);
        expect(find.text('4.500.000đ'), findsOneWidget);
        expect(find.text('Số dư đối soát kỳ này'), findsOneWidget);
        expect(find.text('0đ'), findsOneWidget);

        final DecoratedBox heroBox = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: find.byKey(const Key('hero_full')),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        final BoxDecoration decoration = heroBox.decoration as BoxDecoration;
        expect(decoration.gradient, DrivoOwnerTokens.ownerHeroGradient);

        await tester.tap(find.byKey(const Key('hero_trailing_btn')));
        await tester.pump();
        expect(trailingTaps, 1);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoOwnerKpiTile', () {
    testWidgets(
      'render chuẩn bo góc 14dp, viền #E2E8F0, không tràn viền ở độ rộng 150dp và lưới 320dp',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.owner),
            home: const Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: <Widget>[
                    SizedBox(
                      width: 150,
                      child: DrivoOwnerKpiTile(
                        key: Key('kpi_single_150'),
                        label: 'Calendar Health (BR-12)',
                        value: '92/100',
                        subtitle: '3/3 xe đạt chuẩn Instant Book',
                        icon: Icons.favorite_outline,
                      ),
                    ),
                    SizedBox(height: 12),
                    SizedBox(
                      width: 320,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: DrivoOwnerKpiTile(
                                key: Key('kpi_grid_left'),
                                label: 'Yêu cầu SLA 15 phút',
                                value: '4 chờ duyệt',
                                subtitle: '1 đơn cần xử lý ngay',
                                icon: Icons.timer_outlined,
                                accentColor: DrivoOwnerTokens.dangerRed,
                              ),
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: DrivoOwnerKpiTile(
                                key: Key('kpi_grid_right'),
                                label: 'Doanh thu đối soát',
                                value: '86.250.000đ',
                                icon: Icons.payments_outlined,
                                accentColor: DrivoOwnerTokens.emeraldGreen,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.text('Calendar Health (BR-12)'), findsOneWidget);
        expect(find.text('92/100'), findsOneWidget);
        expect(find.text('3/3 xe đạt chuẩn Instant Book'), findsOneWidget);
        expect(find.text('4 chờ duyệt'), findsOneWidget);
        expect(find.text('86.250.000đ'), findsOneWidget);

        final DecoratedBox tileBox = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: find.byKey(const Key('kpi_single_150')),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        final BoxDecoration decoration = tileBox.decoration as BoxDecoration;
        expect(decoration.color, DrivoOwnerTokens.surfaceWhite);
        expect(decoration.borderRadius, BorderRadius.circular(14));
        expect(
          (decoration.border! as Border).top.color,
          DrivoOwnerTokens.cardBorder,
        );

        final Icon defaultAccentIcon = tester.widget<Icon>(
          find.descendant(
            of: find.byKey(const Key('kpi_single_150')),
            matching: find.byIcon(Icons.favorite_outline),
          ),
        );
        expect(defaultAccentIcon.color, DrivoOwnerTokens.electricTeal);

        final Icon dangerAccentIcon = tester.widget<Icon>(
          find.descendant(
            of: find.byKey(const Key('kpi_grid_left')),
            matching: find.byIcon(Icons.timer_outlined),
          ),
        );
        expect(dangerAccentIcon.color, DrivoOwnerTokens.dangerRed);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoSlaCountdownBadge', () {
    testWidgets(
      'chuyển đúng bảng màu bình thường / khẩn cấp / hết hạn và không tràn ở 320dp',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    DrivoSlaCountdownBadge(
                      key: Key('sla_normal'),
                      remainingMinutes: 12,
                    ),
                    SizedBox(height: 8),
                    DrivoSlaCountdownBadge(
                      key: Key('sla_urgent_boundary'),
                      remainingMinutes: 5,
                    ),
                    SizedBox(height: 8),
                    DrivoSlaCountdownBadge(
                      key: Key('sla_urgent_custom'),
                      remainingMinutes: 8,
                      urgentThresholdMinutes: 10,
                    ),
                    SizedBox(height: 8),
                    DrivoSlaCountdownBadge(
                      key: Key('sla_expired'),
                      remainingMinutes: 0,
                    ),
                    SizedBox(height: 8),
                    DrivoSlaCountdownBadge(
                      key: Key('sla_hours'),
                      remainingMinutes: 75,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.text('SLA còn 12 phút'), findsOneWidget);
        expect(find.text('SLA còn 5 phút'), findsOneWidget);
        expect(find.text('SLA còn 8 phút'), findsOneWidget);
        expect(find.text('Hết hạn SLA'), findsOneWidget);
        expect(find.text('SLA còn 1g 15p'), findsOneWidget);

        final DecoratedBox normalBox = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byKey(const Key('sla_normal')),
            matching: find.byType(DecoratedBox),
          ),
        );
        final ShapeDecoration normalDeco =
            normalBox.decoration as ShapeDecoration;
        expect(normalDeco.color, DrivoOwnerTokens.iceTintBg);
        expect(normalDeco.shape, isA<StadiumBorder>());

        final Text normalText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('sla_normal')),
            matching: find.byType(Text),
          ),
        );
        expect(normalText.style?.color, DrivoOwnerTokens.electricTealDark);

        final DecoratedBox urgentBox = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byKey(const Key('sla_urgent_boundary')),
            matching: find.byType(DecoratedBox),
          ),
        );
        final ShapeDecoration urgentDeco =
            urgentBox.decoration as ShapeDecoration;
        expect(urgentDeco.color, DrivoOwnerTokens.warningAmberBg);
        expect(urgentDeco.shape, isA<StadiumBorder>());

        final Text urgentText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('sla_urgent_boundary')),
            matching: find.byType(Text),
          ),
        );
        expect(urgentText.style?.color, DrivoOwnerTokens.warningAmberText);

        final DecoratedBox customUrgentBox = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byKey(const Key('sla_urgent_custom')),
            matching: find.byType(DecoratedBox),
          ),
        );
        expect(
          (customUrgentBox.decoration as ShapeDecoration).color,
          DrivoOwnerTokens.warningAmberBg,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoCalendarHealthMeter', () {
    testWidgets(
      'render thước đo CustomPainter cho trạng thái đạt chuẩn, cảnh báo, thấp và an toàn ở 320dp',
      (WidgetTester tester) async {
        double dynamicScore = 92.0;
        late StateSetter rebuild;

        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.owner),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 320,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: StatefulBuilder(
                      builder: (BuildContext context, StateSetter setState) {
                        rebuild = setState;
                        return Column(
                          children: <Widget>[
                            DrivoSectionCard(
                              title: 'Sức khỏe lịch (BR-12)',
                              child: DrivoCalendarHealthMeter(
                                key: const Key('meter_dynamic'),
                                scorePercent: dynamicScore,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const DrivoCalendarHealthMeter(
                              key: Key('meter_warning'),
                              scorePercent: 76.5,
                            ),
                            const SizedBox(height: 12),
                            const DrivoCalendarHealthMeter(
                              key: Key('meter_low'),
                              scorePercent: 48.0,
                              minInstantBookPercent: 90.0,
                            ),
                            const SizedBox(height: 12),
                            const DrivoCalendarHealthMeter(
                              key: Key('meter_clamped'),
                              scorePercent: -10.0,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.byType(DrivoCalendarHealthMeter), findsNWidgets(4));
        expect(
          find.descendant(
            of: find.byType(DrivoCalendarHealthMeter),
            matching: find.byType(CustomPaint),
          ),
          findsNWidgets(4),
        );
        expect(find.byType(Image), findsNothing);
        expect(find.text('92%'), findsOneWidget);
        expect(find.text('Đạt Instant Book'), findsOneWidget);
        expect(find.text('76.5%'), findsOneWidget);
        expect(find.text('48%'), findsOneWidget);
        expect(find.text('0%'), findsOneWidget);
        expect(find.text('Chưa đạt Instant Book'), findsNWidgets(3));
        expect(
          find.text('Ngưỡng Instant Book (BR-12): ≥ 85%'),
          findsNWidgets(3),
        );
        expect(find.text('Ngưỡng Instant Book (BR-12): ≥ 90%'), findsOneWidget);

        // Kiểm tra cập nhật trạng thái động xuống dưới ngưỡng BR-12.
        rebuild(() {
          dynamicScore = 80.0;
        });
        await tester.pump();

        expect(find.text('80%'), findsOneWidget);
        expect(find.text('Đạt Instant Book'), findsNothing);
        expect(find.text('Chưa đạt Instant Book'), findsNWidgets(4));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
