import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('DrivoTrustScoreDial', () {
    for (final ({int score, String tier}) item
        in const <({int score, String tier})>[
          (score: 0, tier: 'Khởi đầu'),
          (score: 50, tier: 'Tiêu chuẩn'),
          (score: 98, tier: 'Tin cậy cao'),
          (score: 100, tier: 'Zero Cọc'),
        ]) {
      testWidgets(
        'render điểm ${item.score}/100 với CustomPainter thuần và không tràn viền tại 320dp',
        (WidgetTester tester) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: DrivoTheme.forRole(DrivoUiRole.renter),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 320,
                    child: Center(
                      child: DrivoTrustScoreDial(
                        key: const Key('trust_dial'),
                        score: item.score,
                        maxScore: 100,
                        tierLabel: item.tier,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

          expect(find.byType(DrivoTrustScoreDial), findsOneWidget);
          expect(
            find.descendant(
              of: find.byKey(const Key('trust_dial')),
              matching: find.byType(CustomPaint),
            ),
            findsOneWidget,
          );
          expect(find.byType(Image), findsNothing);
          expect(find.text('${item.score}/100'), findsOneWidget);
          expect(find.text(item.tier), findsOneWidget);
          expect(
            tester.getSize(find.byKey(const Key('trust_dial'))),
            const Size(128, 128),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'cập nhật động điểm số, kích thước tùy biến, maxScore = 0 và size = 0 an toàn',
      (WidgetTester tester) async {
        int currentScore = 0;
        String currentTier = 'Khởi đầu';
        late StateSetter rebuild;

        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.renter),
            home: Scaffold(
              body: SizedBox(
                width: 320,
                child: StatefulBuilder(
                  builder: (BuildContext context, StateSetter setState) {
                    rebuild = setState;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        DrivoTrustScoreDial(
                          key: const Key('dial_dynamic'),
                          score: currentScore,
                          maxScore: 100,
                          tierLabel: currentTier,
                          size: 112,
                        ),
                        const SizedBox(height: 8),
                        const DrivoTrustScoreDial(
                          key: Key('dial_zero_max'),
                          score: 10,
                          maxScore: 0,
                          tierLabel: 'Chưa xếp hạng với tên hạng rất dài',
                          size: 84,
                        ),
                        const DrivoTrustScoreDial(
                          key: Key('dial_zero_size'),
                          score: 98,
                          maxScore: 100,
                          tierLabel: 'Tin cậy',
                          size: 0,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );

        expect(
          tester.getSize(find.byKey(const Key('dial_dynamic'))),
          const Size(112, 112),
        );
        expect(
          tester.getSize(find.byKey(const Key('dial_zero_max'))),
          const Size(84, 84),
        );
        expect(
          tester.getSize(find.byKey(const Key('dial_zero_size'))),
          Size.zero,
        );
        expect(find.text('0/100'), findsOneWidget);
        expect(find.text('10/0'), findsOneWidget);

        rebuild(() {
          currentScore = 98;
          currentTier = 'Zero Cọc';
        });
        await tester.pump();

        expect(find.text('98/100'), findsOneWidget);
        expect(find.text('Zero Cọc'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoNfcScanGuideArtwork', () {
    testWidgets(
      'render trạng thái chờ và đang quét NFC bằng CustomPainter thuần không tràn viền tại 320dp',
      (WidgetTester tester) async {
        bool scanning = false;
        late StateSetter rebuild;

        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.renter),
            home: Scaffold(
              body: SingleChildScrollView(
                child: SizedBox(
                  width: 320,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: StatefulBuilder(
                      builder: (BuildContext context, StateSetter setState) {
                        rebuild = setState;
                        return Column(
                          children: <Widget>[
                            DrivoNfcScanGuideArtwork(
                              key: const Key('nfc_dynamic'),
                              isScanning: scanning,
                            ),
                            const SizedBox(height: 10),
                            const DrivoNfcScanGuideArtwork(
                              key: Key('nfc_custom'),
                              isScanning: true,
                              caption: 'Giữ cố định Hộ chiếu gắn chip ICAO ở mặt lưng trên thiết bị',
                              height: 104,
                            ),
                            const SizedBox(height: 10),
                            const DrivoNfcScanGuideArtwork(
                              key: Key('nfc_no_caption'),
                              isScanning: false,
                              caption: '',
                              height: 96,
                            ),
                            const DrivoNfcScanGuideArtwork(
                              key: Key('nfc_zero'),
                              isScanning: false,
                              height: 0,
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

        expect(find.byType(DrivoNfcScanGuideArtwork), findsNWidgets(4));
        expect(
          find.descendant(
            of: find.byType(DrivoNfcScanGuideArtwork),
            matching: find.byType(CustomPaint),
          ),
          findsNWidgets(3),
        );
        expect(find.byType(Image), findsNothing);
        expect(
          find.text('Áp mặt sau CCCD / Hộ chiếu sát ăng-ten NFC'),
          findsOneWidget,
        );
        expect(
          find.text(
            'Giữ cố định Hộ chiếu gắn chip ICAO ở mặt lưng trên thiết bị',
          ),
          findsOneWidget,
        );
        expect(tester.getSize(find.byKey(const Key('nfc_zero'))), Size.zero);

        final DecoratedBox idleBox = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: find.byKey(const Key('nfc_dynamic')),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        expect(
          ((idleBox.decoration as BoxDecoration).border! as Border).top.color,
          DrivoCheckoutTokens.cardBorder,
        );

        rebuild(() => scanning = true);
        await tester.pump();

        final DecoratedBox activeBox = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: find.byKey(const Key('nfc_dynamic')),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        expect(
          ((activeBox.decoration as BoxDecoration).border! as Border).top.color,
          DrivoCheckoutTokens.electricTeal,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoVoucherTicketCard', () {
    testWidgets(
      'hiển thị thẻ vé ưu đãi chưa áp dụng vs đã áp dụng, dải nhấn #00A9C6, tương tác CTA và 0 tràn tại 320dp',
      (WidgetTester tester) async {
        int applyCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.renter),
            home: Scaffold(
              body: SingleChildScrollView(
                child: SizedBox(
                  width: 320,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: <Widget>[
                        DrivoVoucherTicketCard(
                          key: const Key('voucher_available'),
                          code: 'DRIVO150K',
                          title: 'Ưu đãi chuyến thuê đầu tiên tại TP.HCM',
                          subtitle: 'Áp dụng đơn từ 2 ngày, thanh toán qua đối tác TGTT',
                          badgeText: 'Giảm 150K',
                          onApply: () => applyCount++,
                          actionKey: const Key('voucher_apply_btn'),
                        ),
                        const SizedBox(height: 10),
                        const DrivoVoucherTicketCard(
                          key: Key('voucher_applied'),
                          code: 'EVGREEN200',
                          title: 'Ưu đãi xe điện thân thiện môi trường cho hành trình dài ngày',
                          subtitle: 'Đã tự động ghép với Kho mã ưu đãi khu vực Đà Nẵng & Hà Nội',
                          badgeText: 'Khách quay lại',
                          isApplied: true,
                          actionKey: Key('voucher_applied_btn'),
                        ),
                        const SizedBox(height: 10),
                        const DrivoSectionCard(
                          title: 'Kho mã ưu đãi',
                          child: DrivoVoucherTicketCard(
                            key: Key('voucher_nested_narrow'),
                            code: 'DRIVOLONGWEEKEND2026',
                            title: 'Tiêu đề chương trình ưu đãi rất dài để kiểm tra an toàn bố cục bên trong thẻ ở chiều rộng 320dp',
                            subtitle: 'Mô tả điều kiện dài nhiều dòng để xác nhận không tràn viền ngang',
                            badgeText: 'Ưu đãi cuối tuần',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.text('DRIVO150K'), findsOneWidget);
        expect(find.text('Giảm 150K'), findsOneWidget);
        expect(find.text('EVGREEN200'), findsOneWidget);
        expect(find.text('Khách quay lại'), findsOneWidget);
        expect(find.text('Áp dụng'), findsNWidgets(2));
        expect(find.text('Đã áp dụng'), findsOneWidget);
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);

        // Kiểm tra nền trắng #FFFFFF của thẻ và dải nhấn trái #00A9C6.
        final DecoratedBox cardBox = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: find.byKey(const Key('voucher_available')),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        expect(
          (cardBox.decoration as BoxDecoration).color,
          DrivoCheckoutTokens.surfaceWhite,
        );

        final Container leftAccentStrip = tester.widget<Container>(
          find
              .descendant(
                of: find.byKey(const Key('voucher_available')),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(leftAccentStrip.color, DrivoCheckoutTokens.electricTeal);

        // Kiểm tra đường phân cách dọc nét đứt vẽ bằng CustomPaint có painter.
        expect(
          find.descendant(
            of: find.byKey(const Key('voucher_available')),
            matching: find.byWidgetPredicate(
              (Widget widget) =>
                  widget is CustomPaint &&
                  widget.painter != null &&
                  widget.child == null,
            ),
          ),
          findsOneWidget,
        );

        // Kiểm tra nút CTA dạng StadiumBorder và callback onApply.
        final FilledButton applyButton = tester.widget<FilledButton>(
          find.byKey(const Key('voucher_apply_btn')),
        );
        expect(applyButton.onPressed, isNotNull);
        expect(
          applyButton.style?.shape?.resolve(<WidgetState>{}),
          isA<StadiumBorder>(),
        );

        final FilledButton appliedButton = tester.widget<FilledButton>(
          find.byKey(const Key('voucher_applied_btn')),
        );
        expect(appliedButton.onPressed, isNull);
        expect(
          appliedButton.style?.shape?.resolve(<WidgetState>{}),
          isA<StadiumBorder>(),
        );

        await tester.tap(find.byKey(const Key('voucher_apply_btn')));
        await tester.pump();
        expect(applyCount, 1);

        await tester.tap(find.byKey(const Key('voucher_applied_btn')));
        await tester.pump();
        expect(applyCount, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'chuyển trạng thái động từ chưa áp dụng sang đã áp dụng mượt mà',
      (WidgetTester tester) async {
        bool applied = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.renter),
            home: Scaffold(
              body: SizedBox(
                width: 320,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: StatefulBuilder(
                    builder: (BuildContext context, StateSetter setState) {
                      return DrivoVoucherTicketCard(
                        code: 'DRIVO200K',
                        title: 'Ưu đãi chuyến dài ngày',
                        subtitle: 'Đặt tối thiểu 3 ngày cuối tuần',
                        badgeText: 'Giảm 200K',
                        isApplied: applied,
                        actionKey: const Key('toggle_voucher_btn'),
                        onApply: applied
                            ? null
                            : () => setState(() => applied = true),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.text('Áp dụng'), findsOneWidget);
        expect(find.text('Đã áp dụng'), findsNothing);

        await tester.tap(find.byKey(const Key('toggle_voucher_btn')));
        await tester.pump();

        expect(find.text('Đã áp dụng'), findsOneWidget);
        expect(find.text('Áp dụng'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoSettingsMenuTile', () {
    testWidgets(
      'render ô biểu tượng 36x36, đủ 4 tông huy hiệu, kích hoạt onTap và 0 tràn tại 320dp',
      (WidgetTester tester) async {
        int tapCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.renter),
            home: Scaffold(
              body: SingleChildScrollView(
                child: SizedBox(
                  width: 320,
                  child: Column(
                    children: <Widget>[
                      DrivoSettingsMenuTile(
                        key: const Key('tile_ekyc'),
                        icon: Icons.badge_outlined,
                        title: 'Định danh CCCD & GPLX',
                        subtitle: 'Xác thực chip NFC và đối chiếu sinh trắc',
                        badgeText: 'Đã xác thực',
                        badgeTone: DrivoNoticeTone.emerald,
                        onTap: () => tapCount++,
                      ),
                      const DrivoSettingsMenuTile(
                        key: Key('tile_passport'),
                        icon: Icons.public_rounded,
                        title:
                            'Hộ chiếu & IDP quốc tế dành cho khách nước ngoài',
                        subtitle:
                            'Hỗ trợ ICAO 9303 và giấy phép lái xe quốc tế',
                        badgeText: 'Cần bổ sung hồ sơ mới',
                        badgeTone: DrivoNoticeTone.warning,
                        iconColor: DrivoCheckoutTokens.warningAmberText,
                      ),
                      const DrivoSettingsMenuTile(
                        key: Key('tile_info'),
                        icon: Icons.translate_rounded,
                        title: 'Ngôn ngữ hiển thị',
                        badgeText: 'Tiếng Việt',
                        badgeTone: DrivoNoticeTone.info,
                      ),
                      const DrivoSettingsMenuTile(
                        key: Key('tile_danger'),
                        icon: Icons.delete_outline_rounded,
                        title: 'Xóa tài khoản trong ứng dụng',
                        badgeText: 'Thận trọng',
                        badgeTone: DrivoNoticeTone.danger,
                        iconColor: DrivoCheckoutTokens.dangerRed,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.text('Định danh CCCD & GPLX'), findsOneWidget);
        expect(
          find.text('Xác thực chip NFC và đối chiếu sinh trắc'),
          findsOneWidget,
        );
        expect(find.text('Đã xác thực'), findsOneWidget);
        expect(find.text('Tiếng Việt'), findsOneWidget);
        expect(find.text('Thận trọng'), findsOneWidget);
        expect(find.byIcon(Icons.chevron_right_rounded), findsNWidgets(4));

        // Kiểm tra ô biểu tượng chuẩn 36x36dp.
        final Size iconBadgeSize = tester.getSize(
          find
              .descendant(
                of: find.byKey(const Key('tile_ekyc')),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(iconBadgeSize, const Size(36, 36));

        // Kiểm tra nhấn dòng cài đặt kích hoạt onTap.
        await tester.tap(find.byKey(const Key('tile_ekyc')));
        await tester.pump();
        expect(tapCount, 1);

        // Chạm dòng không có onTap không gây ngoại lệ.
        await tester.tap(find.byKey(const Key('tile_info')));
        await tester.pump();
        expect(tapCount, 1);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoEmptyStateCard', () {
    testWidgets(
      'render vòng tròn biểu tượng #E0F4F8, tiêu đề, thông điệp, CTA kích hoạt onAction và 0 tràn tại 320dp',
      (WidgetTester tester) async {
        int actionTaps = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.renter),
            home: Scaffold(
              body: SingleChildScrollView(
                child: SizedBox(
                  width: 320,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: <Widget>[
                        DrivoEmptyStateCard(
                          key: const Key('empty_with_cta'),
                          icon: Icons.favorite_border_rounded,
                          title: 'Chưa có xe đã lưu',
                          message: 'Nhấn biểu tượng trái tim trên xe bạn quan tâm để theo dõi nhanh giá thuê.',
                          actionLabel: 'Khám phá xe ngay',
                          onAction: () => actionTaps++,
                          actionKey: const Key('empty_cta_btn'),
                        ),
                        const SizedBox(height: 12),
                        const DrivoEmptyStateCard(
                          key: Key('empty_no_cta'),
                          icon: Icons.chat_bubble_outline_rounded,
                          title: 'Chưa có hội thoại chuyến đi',
                          message: 'Các tin nhắn trao đổi bàn giao với Chủ xe sẽ hiển thị tại đây.',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.text('Chưa có xe đã lưu'), findsOneWidget);
        expect(find.text('Khám phá xe ngay'), findsOneWidget);
        expect(find.text('Chưa có hội thoại chuyến đi'), findsOneWidget);
        expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
        expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsOneWidget);

        // Kiểm tra vòng tròn nền xanh băng #E0F4F8.
        final Container iconCircle = tester.widget<Container>(
          find
              .descendant(
                of: find.byKey(const Key('empty_with_cta')),
                matching: find.byType(Container),
              )
              .first,
        );
        final BoxDecoration circleDeco =
            iconCircle.decoration! as BoxDecoration;
        expect(circleDeco.shape, BoxShape.circle);
        expect(circleDeco.color, DrivoCheckoutTokens.iceTintBg);
        expect(circleDeco.color, const Color(0xFFE0F4F8));

        // Kiểm tra nút CTA StadiumBorder bên trong thẻ có actionLabel và ẩn khi không truyền.
        expect(find.byKey(const Key('empty_cta_btn')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('empty_no_cta')),
            matching: find.byType(FilledButton),
          ),
          findsNothing,
        );

        await tester.tap(find.byKey(const Key('empty_cta_btn')));
        await tester.pump();
        expect(actionTaps, 1);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
