import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('DrivoTripStatusPill', () {
    testWidgets(
      'render đầy đủ 4 tông màu ngữ nghĩa, có/không có icon và không tràn viền tại 320dp',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.renter),
            home: const Scaffold(
              body: SizedBox(
                width: 320,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    DrivoTripStatusPill(
                      key: Key('pill_emerald'),
                      label: 'Sẵn sàng nhận xe',
                      tone: DrivoNoticeTone.emerald,
                      icon: Icons.verified_outlined,
                    ),
                    SizedBox(height: 6),
                    DrivoTripStatusPill(
                      key: Key('pill_info'),
                      label: 'Đang vận hành hành trình an toàn với mô tả rất dài để kiểm thử cắt chữ tại 320dp',
                      tone: DrivoNoticeTone.info,
                    ),
                    SizedBox(height: 6),
                    DrivoTripStatusPill(
                      key: Key('pill_warning'),
                      label: 'Quá giờ trả xe',
                      tone: DrivoNoticeTone.warning,
                      icon: Icons.schedule_rounded,
                    ),
                    SizedBox(height: 6),
                    DrivoTripStatusPill(
                      key: Key('pill_danger'),
                      label: 'Đang khiếu nại',
                      tone: DrivoNoticeTone.danger,
                      icon: Icons.gavel_rounded,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final Map<String, Color> expectedBgByKey = <String, Color>{
          'pill_emerald': DrivoCheckoutTokens.emeraldBadgeBg,
          'pill_info': DrivoCheckoutTokens.infoBlueBg,
          'pill_warning': DrivoCheckoutTokens.warningAmberBg,
          'pill_danger': DrivoCheckoutTokens.dangerSoftBg,
        };

        for (final MapEntry<String, Color> entry in expectedBgByKey.entries) {
          final DecoratedBox box = tester.widget<DecoratedBox>(
            find
                .descendant(
                  of: find.byKey(Key(entry.key)),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          );
          final ShapeDecoration deco = box.decoration as ShapeDecoration;
          expect(deco.shape, isA<StadiumBorder>());
          expect(deco.color, entry.value);
        }

        expect(find.byIcon(Icons.verified_outlined), findsOneWidget);
        expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
        expect(find.byIcon(Icons.gavel_rounded), findsOneWidget);
        expect(find.text('Sẵn sàng nhận xe'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoLifecycleTimeline12', () {
    const List<String> all12Statuses = <String>[
      'PENDING_PAYMENT',
      'PENDING_APPROVAL',
      'CONFIRMED',
      'AWAITING_FINAL_PAYMENT',
      'READY_FOR_HANDOVER',
      'IN_PROGRESS',
      'OVERDUE',
      'ACCIDENT_IMPOUNDED',
      'SETTLEMENT_WINDOW_24H',
      'DISPUTED',
      'COMPLETED',
      'CANCELLED',
    ];

    const Map<String, String> exceptionCalloutByStatus = <String, String>{
      'OVERDUE': 'Quá giờ trả xe',
      'ACCIDENT_IMPOUNDED': 'Sự cố / Tạm giữ xe',
      'DISPUTED': 'Đang khiếu nại',
      'CANCELLED': 'Đã hủy chuyến',
    };

    for (final String status in all12Statuses) {
      testWidgets(
        'ánh xạ chuẩn trạng thái $status thành 6 mốc và không tràn viền tại 320dp',
        (WidgetTester tester) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: DrivoTheme.forRole(DrivoUiRole.renter),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Center(
                    child: SizedBox(
                      width: 320,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: DrivoSectionCard(
                          title: 'Hành trình 12 trạng thái',
                          child: DrivoLifecycleTimeline12(
                            currentStatusApi: status,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

          expect(find.text('Đặt cọc & Xác nhận'), findsOneWidget);
          expect(find.text('Thanh toán đủ T-24h'), findsOneWidget);
          expect(find.text('Sẵn sàng nhận xe'), findsOneWidget);
          expect(find.text('Đang vận hành'), findsOneWidget);
          expect(find.text('Đối soát 24h'), findsOneWidget);
          expect(find.text('Hoàn tất'), findsOneWidget);

          final String? expectedException = exceptionCalloutByStatus[status];
          if (expectedException != null) {
            expect(find.text(expectedException), findsOneWidget);
            expect(find.byType(DrivoTripStatusPill), findsNWidgets(2));
          } else {
            expect(find.byType(DrivoTripStatusPill), findsOneWidget);
          }

          if (status == 'COMPLETED') {
            expect(find.byIcon(Icons.check_rounded), findsNWidgets(6));
          }

          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'xử lý an toàn trạng thái viết thường có khoảng trắng và giá trị lạ',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: SizedBox(
                  width: 320,
                  child: Column(
                    children: <Widget>[
                      DrivoLifecycleTimeline12(
                        currentStatusApi: '  in_progress  ',
                      ),
                      SizedBox(height: 12),
                      DrivoLifecycleTimeline12(
                        currentStatusApi: 'CUSTOM_UNKNOWN_STATE',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.text('Đang chạy'), findsOneWidget);
        expect(find.text('Đang xử lý'), findsOneWidget);
        expect(
          find.text('Trạng thái hiện tại: CUSTOM_UNKNOWN_STATE'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoHandoverChecklistProgress', () {
    testWidgets(
      'hiển thị thanh tiến độ teal-emerald, bộ đếm điểm và không tràn viền tại 320dp',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.renter),
            home: const Scaffold(
              body: SizedBox(
                width: 320,
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Column(
                    children: <Widget>[
                      DrivoHandoverChecklistProgress(
                        key: Key('progress_partial'),
                        capturedPoints: 9,
                        requiredPoints: 16,
                        subtitle:
                            'Lưu cục bộ WORM SHA-256 kèm dấu thời gian GPS',
                      ),
                      SizedBox(height: 10),
                      DrivoHandoverChecklistProgress(
                        key: Key('progress_complete'),
                        capturedPoints: 16,
                        requiredPoints: 16,
                      ),
                      SizedBox(height: 10),
                      DrivoHandoverChecklistProgress(
                        key: Key('progress_edge_zero'),
                        capturedPoints: -2,
                        requiredPoints: 0,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.text('9 / 16 điểm'), findsOneWidget);
        expect(find.text('16 / 16 điểm'), findsOneWidget);
        expect(find.text('0 / 0 điểm'), findsOneWidget);
        expect(
          find.text('Lưu cục bộ WORM SHA-256 kèm dấu thời gian GPS'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.camera_alt_outlined), findsNWidgets(2));
        expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

        final FractionallySizedBox partialBar = tester
            .widget<FractionallySizedBox>(
              find.descendant(
                of: find.byKey(const Key('progress_partial')),
                matching: find.byType(FractionallySizedBox),
              ),
            );
        expect(partialBar.widthFactor, closeTo(9 / 16, 0.001));

        final FractionallySizedBox completeBar = tester
            .widget<FractionallySizedBox>(
              find.descendant(
                of: find.byKey(const Key('progress_complete')),
                matching: find.byType(FractionallySizedBox),
              ),
            );
        expect(completeBar.widthFactor, 1.0);

        final FractionallySizedBox zeroBar = tester
            .widget<FractionallySizedBox>(
              find.descendant(
                of: find.byKey(const Key('progress_edge_zero')),
                matching: find.byType(FractionallySizedBox),
              ),
            );
        expect(zeroBar.widthFactor, 0.0);

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoVehicleDamageMapArtwork', () {
    testWidgets(
      'render sơ đồ kiểm tra CustomPainter thuần với đủ 6 vùng, rỗng, cập nhật động và chiều cao 0dp',
      (WidgetTester tester) async {
        Set<String> activeZones = const <String>{'front', 'left'};
        late StateSetter rebuild;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                child: StatefulBuilder(
                  builder: (BuildContext context, StateSetter setState) {
                    rebuild = setState;
                    return Column(
                      children: <Widget>[
                        DrivoVehicleDamageMapArtwork(
                          key: const Key('damage_map_dynamic'),
                          highlightedZones: activeZones,
                        ),
                        const SizedBox(height: 8),
                        const DrivoVehicleDamageMapArtwork(
                          key: Key('damage_map_empty'),
                          height: 110,
                        ),
                        const DrivoVehicleDamageMapArtwork(
                          key: Key('damage_map_zero'),
                          height: 0,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );

        expect(find.byType(DrivoVehicleDamageMapArtwork), findsNWidgets(3));
        expect(
          find.descendant(
            of: find.byType(DrivoVehicleDamageMapArtwork),
            matching: find.byType(CustomPaint),
          ),
          findsNWidgets(2),
        );
        expect(find.byType(Image), findsNothing);
        expect(
          tester.getSize(find.byKey(const Key('damage_map_dynamic'))).height,
          132,
        );
        expect(
          tester.getSize(find.byKey(const Key('damage_map_empty'))).height,
          110,
        );
        expect(
          tester.getSize(find.byKey(const Key('damage_map_zero'))),
          Size.zero,
        );

        rebuild(() {
          activeZones = const <String>{
            'FRONT',
            'rear',
            'left',
            'right',
            'roof',
            'interior',
          };
        });
        await tester.pump();

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoDigitalKeyRingArtwork', () {
    testWidgets(
      'render đủ 4 tổ hợp khóa/mở khóa và kết nối BLE/4G bằng CustomPainter thuần',
      (WidgetTester tester) async {
        bool locked = true;
        bool connected = true;
        late StateSetter rebuild;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) {
                  rebuild = setState;
                  return Column(
                    children: <Widget>[
                      DrivoDigitalKeyRingArtwork(
                        key: const Key('key_ring_dynamic'),
                        isLocked: locked,
                        isConnected: connected,
                      ),
                      const DrivoDigitalKeyRingArtwork(
                        key: Key('key_ring_custom'),
                        isLocked: false,
                        isConnected: false,
                        size: 88,
                      ),
                      const DrivoDigitalKeyRingArtwork(
                        key: Key('key_ring_zero'),
                        isLocked: true,
                        isConnected: false,
                        size: 0,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );

        expect(find.byType(DrivoDigitalKeyRingArtwork), findsNWidgets(3));
        expect(
          find.descendant(
            of: find.byType(DrivoDigitalKeyRingArtwork),
            matching: find.byType(CustomPaint),
          ),
          findsNWidgets(3),
        );
        expect(find.byType(Image), findsNothing);
        expect(
          tester.getSize(find.byKey(const Key('key_ring_dynamic'))),
          const Size(104, 104),
        );
        expect(
          tester.getSize(find.byKey(const Key('key_ring_custom'))),
          const Size(88, 88),
        );
        expect(
          tester.getSize(find.byKey(const Key('key_ring_zero'))),
          Size.zero,
        );

        // Chuyển sang mở khóa + đang kết nối
        rebuild(() {
          locked = false;
          connected = true;
        });
        await tester.pump();

        // Chuyển sang khóa + mất kết nối
        rebuild(() {
          locked = true;
          connected = false;
        });
        await tester.pump();

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('DrivoEvBatteryGauge', () {
    testWidgets(
      'hiển thị trong ngưỡng dung sai, thiếu ngoài ngưỡng, dư pin và biên 0..100 không tràn tại 320dp',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: DrivoTheme.forRole(DrivoUiRole.renter),
            home: const Scaffold(
              body: SingleChildScrollView(
                child: Center(
                  child: SizedBox(
                    width: 320,
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Column(
                        children: <Widget>[
                          DrivoSectionCard(
                            key: Key('ev_within_tol'),
                            child: DrivoEvBatteryGauge(
                              startSocPercent: 82,
                              endSocPercent: 80,
                            ),
                          ),
                          SizedBox(height: 10),
                          DrivoSectionCard(
                            key: Key('ev_deficit'),
                            child: DrivoEvBatteryGauge(
                              startSocPercent: 85,
                              endSocPercent: 68.5,
                              tolerancePercent: 3.0,
                            ),
                          ),
                          SizedBox(height: 10),
                          DrivoSectionCard(
                            key: Key('ev_surplus'),
                            child: DrivoEvBatteryGauge(
                              startSocPercent: 60,
                              endSocPercent: 78,
                            ),
                          ),
                          SizedBox(height: 10),
                          DrivoSectionCard(
                            key: Key('ev_clamped_edges'),
                            child: DrivoEvBatteryGauge(
                              startSocPercent: 105,
                              endSocPercent: -4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.byType(DrivoEvBatteryGauge), findsNWidgets(4));
        expect(
          find.descendant(
            of: find.byType(DrivoEvBatteryGauge),
            matching: find.byType(CustomPaint),
          ),
          findsNWidgets(4),
        );
        expect(find.text('Trong ngưỡng ±3%'), findsOneWidget);
        expect(find.text('Thiếu ngoài ±3%'), findsNWidgets(2));
        expect(find.text('Dư pin +18%'), findsOneWidget);
        expect(find.text('82%'), findsOneWidget);
        expect(find.text('80%'), findsOneWidget);
        expect(find.text('-2%'), findsOneWidget);
        expect(find.text('68.5%'), findsOneWidget);
        expect(find.text('-16.5%'), findsOneWidget);
        expect(find.text('+18%'), findsOneWidget);
        expect(find.text('0%'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
