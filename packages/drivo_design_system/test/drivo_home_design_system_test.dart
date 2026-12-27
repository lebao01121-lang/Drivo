import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('DrivoHomeTokens', () {
    test('khớp chính xác toàn bộ bảng màu và gradient Trang chủ DRIVO', () {
      expect(DrivoHomeTokens.electricTeal, const Color(0xFF00A9C6));
      expect(DrivoHomeTokens.electricTealDark, const Color(0xFF008BA3));
      expect(DrivoHomeTokens.deepNavy, const Color(0xFF0F2336));
      expect(DrivoHomeTokens.bannerGradientStart, const Color(0xFF083A4F));
      expect(DrivoHomeTokens.bannerGradientEnd, const Color(0xFF007991));

      expect(DrivoHomeTokens.bannerGradient.begin, Alignment.centerLeft);
      expect(DrivoHomeTokens.bannerGradient.end, Alignment.centerRight);
      expect(DrivoHomeTokens.bannerGradient.colors, const <Color>[
        Color(0xFF083A4F),
        Color(0xFF007991),
      ]);

      expect(DrivoHomeTokens.emeraldGreen, const Color(0xFF10B981));
      expect(DrivoHomeTokens.emeraldDark, const Color(0xFF059669));
      expect(DrivoHomeTokens.hotBadgeOrange, const Color(0xFFF97316));
      expect(DrivoHomeTokens.goldTagBg, const Color(0xFFFEF3C7));
      expect(DrivoHomeTokens.goldTagText, const Color(0xFFB45309));
      expect(DrivoHomeTokens.evTagBg, const Color(0xFFDCFCE7));
      expect(DrivoHomeTokens.evTagText, const Color(0xFF047857));
      expect(DrivoHomeTokens.gasTagBg, const Color(0xFFF1F5F9));
      expect(DrivoHomeTokens.gasTagText, const Color(0xFF334155));

      expect(DrivoHomeTokens.headerIceBg.begin, Alignment.topCenter);
      expect(DrivoHomeTokens.headerIceBg.end, Alignment.bottomCenter);
      expect(DrivoHomeTokens.headerIceBg.colors, const <Color>[
        Color(0xFFE4F5F8),
        Color(0xFFF6FAFB),
        Color(0xFFFFFFFF),
      ]);

      expect(DrivoHomeTokens.quickIconCircleBg, const Color(0xFFEDF4F7));
      expect(DrivoHomeTokens.activeChipFill, const Color(0xFFE0F4F8));
      expect(DrivoHomeTokens.navIndicatorIce, const Color(0xFFDDF4F8));
      expect(DrivoHomeTokens.starAmber, const Color(0xFFF59E0B));
      expect(DrivoHomeTokens.cardBorder, const Color(0xFFE2E8F0));
      expect(DrivoHomeTokens.chipBorder, const Color(0xFFCBD5E1));
      expect(DrivoHomeTokens.bodySlate, const Color(0xFF475569));
      expect(DrivoHomeTokens.mutedGray, const Color(0xFF64748B));
    });

    test(
      'đồng bộ chặt chẽ các token thương hiệu chung với DrivoAuthTokens',
      () {
        expect(DrivoHomeTokens.electricTeal, DrivoAuthTokens.electricTeal);
        expect(
          DrivoHomeTokens.electricTealDark,
          DrivoAuthTokens.electricTealDark,
        );
        expect(DrivoHomeTokens.deepNavy, DrivoAuthTokens.deepNavy);
        expect(
          DrivoHomeTokens.emeraldGreen,
          DrivoAuthTokens.emeraldTrustBright,
        );
        expect(DrivoHomeTokens.emeraldDark, DrivoAuthTokens.emeraldTrust);
        expect(DrivoHomeTokens.bodySlate, DrivoAuthTokens.bodySlate);
        expect(DrivoHomeTokens.mutedGray, DrivoAuthTokens.mutedGray);
        expect(
          DrivoHomeTokens.cardBorder,
          DrivoAuthTokens.segmentedTrackBorder,
        );
        expect(DrivoHomeTokens.chipBorder, DrivoAuthTokens.outlineBorder);
      },
    );
  });

  group('DrivoVehicleIllustration', () {
    testWidgets(
      'render mượt mà ảnh sản phẩm thật cả 3 mẫu xe khi imageUrl null hoặc rỗng',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: <Widget>[
                    SizedBox(
                      width: 168,
                      height: 104,
                      child: DrivoVehicleIllustration(
                        kind: DrivoCarIllustrationKind.vf6BlueSuv,
                      ),
                    ),
                    SizedBox(height: 12),
                    SizedBox(
                      width: 168,
                      height: 104,
                      child: DrivoVehicleIllustration(
                        kind: DrivoCarIllustrationKind.vf3YellowMiniSuv,
                        imageUrl: '',
                      ),
                    ),
                    SizedBox(height: 12),
                    SizedBox(
                      width: 168,
                      height: 104,
                      child: DrivoVehicleIllustration(
                        kind: DrivoCarIllustrationKind.cx5WhiteCrossover,
                        imageUrl: '   ',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.byType(DrivoVehicleIllustration), findsNWidgets(3));
        expect(
          find.descendant(
            of: find.byType(DrivoVehicleIllustration),
            matching: find.byType(Image),
          ),
          findsNWidgets(3),
        );

        final Image firstImg = tester.widget<Image>(find.byType(Image).first);
        expect(firstImg.fit, BoxFit.cover);
        expect(firstImg.image, isA<AssetImage>());
        expect(
          (firstImg.image as AssetImage).assetName,
          DrivoVehiclePhotoAssets.vf6Front,
        );

        final ClipRRect firstClip = tester.widget<ClipRRect>(
          find.byType(ClipRRect).first,
        );
        expect(
          firstClip.borderRadius,
          const BorderRadius.vertical(top: Radius.circular(14)),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'chuyển về ảnh sản phẩm thật đóng gói cục bộ khi ảnh mạng thất bại trong môi trường test',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 168,
                  height: 104,
                  child: DrivoVehicleIllustration(
                    kind: DrivoCarIllustrationKind.vf6BlueSuv,
                    imageUrl: 'https://cdn.drivo.example/vehicles/vf6-plus.jpg',
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.byType(Image), findsWidgets);
        final Image networkImage = tester.widget<Image>(
          find.byType(Image).first,
        );
        expect(networkImage.fit, BoxFit.cover);

        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byType(DrivoVehicleIllustration),
            matching: find.byType(Image),
          ),
          findsWidgets,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'hỗ trợ kích thước tùy biến, bo góc riêng, đổi mẫu xe và kích thước 0 an toàn',
      (WidgetTester tester) async {
        DrivoCarIllustrationKind activeKind =
            DrivoCarIllustrationKind.vf6BlueSuv;
        late StateSetter rebuild;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) {
                  rebuild = setState;
                  return Column(
                    children: <Widget>[
                      DrivoVehicleIllustration(
                        kind: activeKind,
                        width: 200,
                        height: 112,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      const SizedBox(
                        width: 0,
                        height: 0,
                        child: DrivoVehicleIllustration(
                          kind: DrivoCarIllustrationKind.vf3YellowMiniSuv,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );

        expect(
          tester.getSize(find.byType(DrivoVehicleIllustration).first),
          const Size(200, 112),
        );
        final ClipRRect customClip = tester.widget<ClipRRect>(
          find.byType(ClipRRect).first,
        );
        expect(customClip.borderRadius, BorderRadius.circular(16));

        rebuild(() {
          activeKind = DrivoCarIllustrationKind.cx5WhiteCrossover;
        });
        await tester.pump();

        expect(tester.takeException(), isNull);
      },
    );
  });
}
