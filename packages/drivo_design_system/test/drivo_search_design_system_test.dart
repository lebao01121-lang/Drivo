import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('DrivoSearchTokens', () {
    test('khớp chính xác toàn bộ 25 mã màu Danh sách Tìm kiếm xe DRIVO', () {
      expect(DrivoSearchTokens.electricTeal, const Color(0xFF00A9C6));
      expect(DrivoSearchTokens.electricTealDark, const Color(0xFF008BA3));
      expect(DrivoSearchTokens.deepNavy, const Color(0xFF0F2336));
      expect(DrivoSearchTokens.emeraldGreen, const Color(0xFF10B981));
      expect(DrivoSearchTokens.emeraldDark, const Color(0xFF059669));
      expect(DrivoSearchTokens.evBadgeBg, const Color(0xFFDCFCE7));
      expect(DrivoSearchTokens.evBadgeText, const Color(0xFF047857));
      expect(DrivoSearchTokens.zeroDepositBadgeBg, const Color(0xFFFEF3C7));
      expect(DrivoSearchTokens.zeroDepositBadgeText, const Color(0xFF92400E));
      expect(DrivoSearchTokens.iceFuelBadgeBg, const Color(0xFFF1F5F9));
      expect(DrivoSearchTokens.iceFuelBadgeText, const Color(0xFF334155));
      expect(DrivoSearchTokens.iceFuelTagText, const Color(0xFF1E293B));
      expect(DrivoSearchTokens.insuranceBadgeBg, const Color(0xFFE0F2FE));
      expect(DrivoSearchTokens.insuranceBadgeText, const Color(0xFF0369A1));
      expect(DrivoSearchTokens.segmentedTrackBg, const Color(0xFFF4F7F9));
      expect(DrivoSearchTokens.activeChipBg, const Color(0xFFE0F4F8));
      expect(DrivoSearchTokens.searchPillBg, const Color(0xFFF8FAFC));
      expect(DrivoSearchTokens.cardBorder, const Color(0xFFE2E8F0));
      expect(DrivoSearchTokens.outlineBorder, const Color(0xFFCBD5E1));
      expect(DrivoSearchTokens.bodyDark, const Color(0xFF1E293B));
      expect(DrivoSearchTokens.bodySlate, const Color(0xFF475569));
      expect(DrivoSearchTokens.mutedGray, const Color(0xFF64748B));
      expect(DrivoSearchTokens.starAmber, const Color(0xFFF59E0B));
      expect(DrivoSearchTokens.distanceOverlayBg, const Color(0xEBFFFFFF));
      expect(DrivoSearchTokens.surfaceWhite, const Color(0xFFFFFFFF));
    });

    test(
      'đồng bộ chặt chẽ các token thương hiệu với Auth, Home và Detail tokens',
      () {
        expect(DrivoSearchTokens.electricTeal, DrivoAuthTokens.electricTeal);
        expect(
          DrivoSearchTokens.electricTealDark,
          DrivoAuthTokens.electricTealDark,
        );
        expect(DrivoSearchTokens.deepNavy, DrivoAuthTokens.deepNavy);
        expect(DrivoSearchTokens.emeraldGreen, DrivoHomeTokens.emeraldGreen);
        expect(DrivoSearchTokens.emeraldDark, DrivoHomeTokens.emeraldDark);
        expect(DrivoSearchTokens.evBadgeBg, DrivoHomeTokens.evTagBg);
        expect(DrivoSearchTokens.evBadgeText, DrivoHomeTokens.evTagText);
        expect(
          DrivoSearchTokens.zeroDepositBadgeBg,
          DrivoDetailTokens.warningAmberBg,
        );
        expect(
          DrivoSearchTokens.zeroDepositBadgeText,
          DrivoDetailTokens.warningAmberText,
        );
        expect(DrivoSearchTokens.iceFuelBadgeBg, DrivoHomeTokens.gasTagBg);
        expect(DrivoSearchTokens.iceFuelBadgeText, DrivoHomeTokens.gasTagText);
        expect(DrivoSearchTokens.iceFuelTagText, DrivoAuthTokens.bodyDark);
        expect(
          DrivoSearchTokens.segmentedTrackBg,
          DrivoAuthTokens.segmentedTrackBg,
        );
        expect(DrivoSearchTokens.activeChipBg, DrivoHomeTokens.activeChipFill);
        expect(DrivoSearchTokens.searchPillBg, DrivoDetailTokens.chipSurface);
        expect(DrivoSearchTokens.cardBorder, DrivoDetailTokens.cardBorder);
        expect(
          DrivoSearchTokens.outlineBorder,
          DrivoDetailTokens.outlineBorder,
        );
        expect(DrivoSearchTokens.bodyDark, DrivoAuthTokens.bodyDark);
        expect(DrivoSearchTokens.bodySlate, DrivoAuthTokens.bodySlate);
        expect(DrivoSearchTokens.mutedGray, DrivoAuthTokens.mutedGray);
        expect(DrivoSearchTokens.starAmber, DrivoHomeTokens.starAmber);
        expect(DrivoSearchTokens.surfaceWhite, DrivoAuthTokens.surfaceWhite);
      },
    );
  });

  group('DrivoVehicleGalleryArtwork — Wide Search Card Hero', () {
    testWidgets(
      'render sắc nét cả 3 mẫu xe ở tỷ lệ thẻ rộng 380x156 và 328x156 không ngoại lệ',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final double cardWidth in const <double>[380, 328])
                      for (final DrivoCarIllustrationKind kind
                          in DrivoCarIllustrationKind.values)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SizedBox(
                            width: cardWidth,
                            child: DrivoVehicleGalleryArtwork(
                              carKind: kind,
                              angle: DrivoVehicleGalleryAngle.frontThreeQuarter,
                              width: double.infinity,
                              height: 156,
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
        );

        final Finder artworks = find.byType(DrivoVehicleGalleryArtwork);
        expect(artworks, findsNWidgets(6));
        expect(
          find.descendant(of: artworks, matching: find.byType(Image)),
          findsNWidgets(6),
        );
        expect(
          find.descendant(of: artworks, matching: find.byType(ClipRRect)),
          findsNothing,
        );

        for (int i = 0; i < 3; i++) {
          expect(tester.getSize(artworks.at(i)), const Size(380, 156));
        }
        for (int i = 3; i < 6; i++) {
          expect(tester.getSize(artworks.at(i)), const Size(328, 156));
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'hỗ trợ tùy chọn borderRadius với ảnh mạng BoxFit.cover và fallback vector trên thẻ rộng',
      (WidgetTester tester) async {
        const BorderRadius topCardRadius = BorderRadius.vertical(
          top: Radius.circular(16),
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: <Widget>[
                    SizedBox(
                      width: 380,
                      child: DrivoVehicleGalleryArtwork(
                        carKind: DrivoCarIllustrationKind.vf6BlueSuv,
                        angle: DrivoVehicleGalleryAngle.frontThreeQuarter,
                        imageUrl:
                            'https://cdn.drivo.example/search/vf6-wide.jpg',
                        borderRadius: topCardRadius,
                        width: double.infinity,
                        height: 156,
                      ),
                    ),
                    SizedBox(height: 12),
                    SizedBox(
                      width: 328,
                      child: DrivoVehicleGalleryArtwork(
                        carKind: DrivoCarIllustrationKind.cx5WhiteCrossover,
                        angle: DrivoVehicleGalleryAngle.frontThreeQuarter,
                        borderRadius: topCardRadius,
                        width: double.infinity,
                        height: 156,
                      ),
                    ),
                    SizedBox(height: 12),
                    DrivoVehicleGalleryArtwork(
                      carKind: DrivoCarIllustrationKind.vf3YellowMiniSuv,
                      angle: DrivoVehicleGalleryAngle.frontThreeQuarter,
                      borderRadius: topCardRadius,
                      width: 0,
                      height: 0,
                    ),
                  ],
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

        final Finder artworks = find.byType(DrivoVehicleGalleryArtwork);
        expect(artworks, findsNWidgets(3));
        expect(
          find.descendant(of: artworks, matching: find.byType(Image)),
          findsWidgets,
        );
        final Finder clips = find.descendant(
          of: artworks,
          matching: find.byType(ClipRRect),
        );
        expect(clips, findsNWidgets(3));
        for (int i = 0; i < 3; i++) {
          expect(
            tester.widget<ClipRRect>(clips.at(i)).borderRadius,
            topCardRadius,
          );
        }

        expect(tester.getSize(artworks.at(0)), const Size(380, 156));
        expect(tester.getSize(artworks.at(1)), const Size(328, 156));
        expect(tester.getSize(artworks.at(2)), Size.zero);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
