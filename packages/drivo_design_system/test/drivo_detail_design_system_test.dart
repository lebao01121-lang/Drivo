import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('DrivoDetailTokens', () {
    test(
      'khớp chính xác toàn bộ bảng màu và CTA gradient Chi tiết xe DRIVO',
      () {
        expect(DrivoDetailTokens.electricTeal, const Color(0xFF00A9C6));
        expect(DrivoDetailTokens.electricTealDark, const Color(0xFF008BA3));
        expect(DrivoDetailTokens.deepNavy, const Color(0xFF0F2336));
        expect(DrivoDetailTokens.emeraldGreen, const Color(0xFF10B981));
        expect(DrivoDetailTokens.emeraldDark, const Color(0xFF059669));
        expect(DrivoDetailTokens.emeraldSoftBg, const Color(0xFFF2FBF7));
        expect(DrivoDetailTokens.emeraldSoftBorder, const Color(0xFFC6EFE0));

        expect(DrivoDetailTokens.ctaGradient.begin, Alignment.centerLeft);
        expect(DrivoDetailTokens.ctaGradient.end, Alignment.centerRight);
        expect(DrivoDetailTokens.ctaGradient.colors, const <Color>[
          Color(0xFF00A9C6),
          Color(0xFF10B981),
        ]);

        expect(DrivoDetailTokens.chipSurface, const Color(0xFFF8FAFC));
        expect(DrivoDetailTokens.cardBorder, const Color(0xFFE2E8F0));
        expect(DrivoDetailTokens.outlineBorder, const Color(0xFFCBD5E1));
        expect(DrivoDetailTokens.warningAmberBg, const Color(0xFFFEF3C7));
        expect(DrivoDetailTokens.warningAmberBorder, const Color(0xFFFCD34D));
        expect(DrivoDetailTokens.warningAmberText, const Color(0xFF92400E));
        expect(DrivoDetailTokens.bodySlate, const Color(0xFF475569));
        expect(DrivoDetailTokens.mutedGray, const Color(0xFF64748B));
        expect(DrivoDetailTokens.bodyDark, const Color(0xFF1E293B));
        expect(DrivoDetailTokens.starAmber, const Color(0xFFF59E0B));
        expect(DrivoDetailTokens.overlayWhitePill, const Color(0xF2FFFFFF));
        expect(DrivoDetailTokens.overlayCounterDark, const Color(0xA6000000));
        expect(DrivoDetailTokens.surfaceWhite, const Color(0xFFFFFFFF));
      },
    );

    test('đồng bộ chặt chẽ các token thương hiệu với DrivoAuthTokens và DrivoHomeTokens', () {
      expect(DrivoDetailTokens.electricTeal, DrivoAuthTokens.electricTeal);
      expect(
        DrivoDetailTokens.electricTealDark,
        DrivoAuthTokens.electricTealDark,
      );
      expect(DrivoDetailTokens.deepNavy, DrivoAuthTokens.deepNavy);
      expect(DrivoDetailTokens.emeraldGreen, DrivoHomeTokens.emeraldGreen);
      expect(DrivoDetailTokens.emeraldDark, DrivoHomeTokens.emeraldDark);
      expect(DrivoDetailTokens.cardBorder, DrivoHomeTokens.cardBorder);
      expect(DrivoDetailTokens.outlineBorder, DrivoAuthTokens.outlineBorder);
      expect(DrivoDetailTokens.bodySlate, DrivoAuthTokens.bodySlate);
      expect(DrivoDetailTokens.mutedGray, DrivoAuthTokens.mutedGray);
      expect(DrivoDetailTokens.bodyDark, DrivoAuthTokens.bodyDark);
      expect(DrivoDetailTokens.starAmber, DrivoHomeTokens.starAmber);
      expect(DrivoDetailTokens.surfaceWhite, DrivoAuthTokens.surfaceWhite);
    });
  });

  group('DrivoVehicleGalleryArtwork', () {
    test('cung cấp đủ 6 góc ảnh phân tách theo đúng thứ tự trình diễn', () {
      expect(DrivoVehicleGalleryAngle.values, const <DrivoVehicleGalleryAngle>[
        DrivoVehicleGalleryAngle.frontThreeQuarter,
        DrivoVehicleGalleryAngle.sideProfile,
        DrivoVehicleGalleryAngle.rearThreeQuarter,
        DrivoVehicleGalleryAngle.evCockpitInterior,
        DrivoVehicleGalleryAngle.chargingPortOrFuel,
        DrivoVehicleGalleryAngle.spaciousTrunk,
      ]);
    });

    testWidgets(
      'render mượt mà toàn bộ 6 góc ảnh sản phẩm thật cho cả 3 dòng xe không ngoại lệ',
      (WidgetTester tester) async {
        final List<Widget> artworks = <Widget>[
          for (final DrivoCarIllustrationKind kind
              in DrivoCarIllustrationKind.values)
            for (final DrivoVehicleGalleryAngle angle
                in DrivoVehicleGalleryAngle.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: DrivoVehicleGalleryArtwork(
                  carKind: kind,
                  angle: angle,
                  imageUrl: angle == DrivoVehicleGalleryAngle.sideProfile
                      ? ''
                      : angle == DrivoVehicleGalleryAngle.spaciousTrunk
                      ? '   '
                      : null,
                  width: 360,
                  height: 220,
                ),
              ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: Column(children: artworks)),
            ),
          ),
        );

        expect(find.byType(DrivoVehicleGalleryArtwork), findsNWidgets(18));
        expect(
          find.descendant(
            of: find.byType(DrivoVehicleGalleryArtwork),
            matching: find.byType(Image),
          ),
          findsNWidgets(18),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'tải ảnh mạng BoxFit.cover và chuyển mượt về ảnh sản phẩm thật cục bộ khi gặp lỗi mạng',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: DrivoVehicleGalleryArtwork(
                  carKind: DrivoCarIllustrationKind.vf6BlueSuv,
                  angle: DrivoVehicleGalleryAngle.frontThreeQuarter,
                  imageUrl: 'https://cdn.drivo.example/gallery/vf6-front.jpg',
                  width: 360,
                  height: 224,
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
            of: find.byType(DrivoVehicleGalleryArtwork),
            matching: find.byType(Image),
          ),
          findsWidgets,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'hỗ trợ đổi góc nhìn, đổi dòng xe và kích thước 0 an toàn không ngoại lệ',
      (WidgetTester tester) async {
        DrivoCarIllustrationKind activeKind =
            DrivoCarIllustrationKind.vf6BlueSuv;
        DrivoVehicleGalleryAngle activeAngle =
            DrivoVehicleGalleryAngle.frontThreeQuarter;
        late StateSetter rebuild;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) {
                  rebuild = setState;
                  return Column(
                    children: <Widget>[
                      DrivoVehicleGalleryArtwork(
                        carKind: activeKind,
                        angle: activeAngle,
                        width: 340,
                        height: 210,
                      ),
                      const DrivoVehicleGalleryArtwork(
                        carKind: DrivoCarIllustrationKind.vf3YellowMiniSuv,
                        angle: DrivoVehicleGalleryAngle.chargingPortOrFuel,
                        width: 0,
                        height: 0,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );

        expect(
          tester.getSize(find.byType(DrivoVehicleGalleryArtwork).first),
          const Size(340, 210),
        );

        rebuild(() {
          activeKind = DrivoCarIllustrationKind.cx5WhiteCrossover;
          activeAngle = DrivoVehicleGalleryAngle.evCockpitInterior;
        });
        await tester.pump();

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoP2pBlurMiniMap', () {
    testWidgets(
      'render bản đồ thu nhỏ riêng tư P2P Thảo Điền chuẩn kích thước mặc định và tùy biến',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  DrivoP2pBlurMiniMap(),
                  SizedBox(height: 12),
                  DrivoP2pBlurMiniMap(size: 72, borderRadius: 16),
                  SizedBox(height: 12),
                  DrivoP2pBlurMiniMap(size: 0, borderRadius: 8),
                ],
              ),
            ),
          ),
        );

        expect(find.byType(DrivoP2pBlurMiniMap), findsNWidgets(3));
        expect(
          find.descendant(
            of: find.byType(DrivoP2pBlurMiniMap),
            matching: find.byType(CustomPaint),
          ),
          findsNWidgets(3),
        );
        expect(
          tester.getSize(find.byType(DrivoP2pBlurMiniMap).at(0)),
          const Size(54, 54),
        );
        expect(
          tester.getSize(find.byType(DrivoP2pBlurMiniMap).at(1)),
          const Size(72, 72),
        );
        expect(
          tester.getSize(find.byType(DrivoP2pBlurMiniMap).at(2)),
          Size.zero,
        );

        final ClipRRect defaultClip = tester.widget<ClipRRect>(
          find
              .descendant(
                of: find.byType(DrivoP2pBlurMiniMap).at(0),
                matching: find.byType(ClipRRect),
              )
              .first,
        );
        expect(defaultClip.borderRadius, BorderRadius.circular(12));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
