import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/security/security_guard.dart';
import 'package:drivo_app/features/disputes/presentation/dispute_center_screen.dart';
import 'package:drivo_app/features/ev/domain/entities/ev_settlement_entities.dart';
import 'package:drivo_app/features/ev/presentation/ev_soc_settlement_widget.dart';
import 'package:drivo_app/features/micro_claim/presentation/micro_claim_chat_card.dart';
import 'package:drivo_app/features/micro_claim/presentation/micro_claim_screen.dart';
import 'package:drivo_app/features/reviews/application/review_controller.dart';
import 'package:drivo_app/features/reviews/domain/entities/review_entities.dart';
import 'package:drivo_app/features/reviews/domain/repositories/review_repository.dart';
import 'package:drivo_app/features/reviews/presentation/trip_review_screen.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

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
  'Sạc miễn phí V-Green',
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

final class _FakeCluster2ReviewRepository implements ReviewRepository {
  TripReviewEntity? _mine;
  final DateTime _completed = DateTime.now().toUtc().subtract(
    const Duration(hours: 6),
  );

  @override
  Future<Result<DoubleBlindReviewSession>> loadReviewSession({
    required String bookingId,
    required ReviewActorRole viewerRole,
  }) async {
    return Success<DoubleBlindReviewSession>(
      DoubleBlindReviewSession(
        bookingId: bookingId,
        completedAtUtc: _completed,
        windowDays: 7,
        viewerRole: viewerRole,
        myReview: _mine,
      ),
    );
  }

  @override
  Future<Result<DoubleBlindReviewSession>> submitReview({
    required String bookingId,
    required ReviewActorRole reviewerRole,
    required int rating,
    required String comment,
    required List<String> tags,
  }) async {
    _mine = TripReviewEntity(
      reviewId: 'rev_c2_mine',
      bookingId: bookingId,
      reviewerRole: reviewerRole,
      rating: rating,
      comment: comment,
      tags: tags,
      submittedAtUtc: _completed.add(const Duration(hours: 3)),
    );
    return loadReviewSession(bookingId: bookingId, viewerRole: reviewerRole);
  }
}

Widget _buildScopedApp(Widget home, {ReviewRepository? reviewRepo}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      drivoApiClientProvider.overrideWithValue(createOfflineTestApiClient()),
      biometricReauthServiceProvider.overrideWithValue(
        createTestBiometricReauthService(),
      ),
      if (reviewRepo != null)
        reviewRepositoryProvider.overrideWithValue(reviewRepo),
    ],
    child: MaterialApp(home: home),
  );
}

void main() {
  group('Cluster 2 After-Trip & Settlement UI Redesign', () {
    testWidgets(
      'DisputeCenterScreen: 24h banner, WORM SHA-256 pill, category chips, floating inputs, status pill & gradient CTA',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _buildScopedApp(
            const DisputeCenterScreen(bookingId: 'bk_c2_dispute'),
          ),
        );
        await tester.pumpAndSettle();

        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(
          appBar.backgroundColor,
          equals(DrivoCheckoutTokens.surfaceWhite),
        );
        expect(appBar.elevation, equals(0));

        expect(
          find.byKey(const Key('dispute_frozen_deposit_banner')),
          findsOneWidget,
        );
        expect(find.byType(DrivoTrustNoticeBanner), findsAtLeastNWidgets(1));
        expect(find.byKey(const Key('dispute_status_pill')), findsOneWidget);
        expect(
          find.byKey(const Key('dispute_worm_sha256_pill')),
          findsOneWidget,
        );
        expect(find.textContaining('SHA-256'), findsWidgets);
        expect(find.byType(DrivoTripStatusPill), findsAtLeastNWidgets(2));
        expect(find.byType(DrivoSectionCard), findsAtLeastNWidgets(1));
        expect(find.byType(DrivoGradientPillButton), findsOneWidget);
        expect(
          tester.widget<FilledButton>(
            find.byKey(const Key('dispute_submit_button')),
          ),
          isNotNull,
        );
        _expectNoBannedTerms(tester);

        // Chuyển nhóm hư hỏng, chọn 5 ngày nằm xưởng, nhập mô tả & đính kèm bằng chứng WORM
        await tester.tap(
          find.byKey(const Key('dispute_category_chip_EXTERIOR_SCRATCH')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('dispute_description_field')),
          'Phát hiện vết trầy sâu dưới cản trước phải trong cửa sổ 24h',
        );
        await tester.tap(find.byKey(const Key('dispute_repair_days_5')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('dispute_add_photo_evidence_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('dispute_add_photo_evidence_button')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('WORM Locked'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('dispute_submit_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('dispute_submit_button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dispute_case_detail_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('dispute_sla_timeline_card')),
          findsOneWidget,
        );
        final disputeScroll = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.byKey(const Key('dispute_frozen_deposit_banner')),
          -200,
          scrollable: disputeScroll,
        );
        expect(
          find.textContaining('Cọc bảo đảm đang tạm đóng băng tại TGTT'),
          findsOneWidget,
        );
        _expectNoBannedTerms(tester);
      },
    );

    testWidgets(
      'MicroClaimScreen: 2-step header, ADAS warning banner, exclusion guard, reference pills & framed untouched MicroClaimChatCard',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        var escalatedToDispute = false;
        await tester.pumpWidget(
          _buildScopedApp(
            MicroClaimScreen(
              bookingId: 'bk_c2_micro',
              onNavigateToDisputeCenter: () => escalatedToDispute = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(
          appBar.backgroundColor,
          equals(DrivoCheckoutTokens.surfaceWhite),
        );
        expect(appBar.elevation, equals(0));

        expect(
          find.byKey(const Key('micro_claim_two_step_header')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Bước 1: Giá tham chiếu < 2tr'),
          findsOneWidget,
        );
        expect(find.textContaining('Bước 2: Tạm giữ 72h Gara'), findsOneWidget);

        final adasBanner = tester.widget<DrivoTrustNoticeBanner>(
          find.byKey(const Key('micro_claim_adas_guard_banner')),
        );
        expect(adasBanner.tone, equals(DrivoNoticeTone.warning));
        _expectNoBannedTerms(tester);

        // Kích hoạt Ma trận Loại trừ ADAS -> chặn nút tạo đề xuất và điều hướng sang Dispute Center
        final scroll = find.byType(Scrollable).first;
        final adasCheck = find.byKey(
          const Key('micro_claim_exclusion_ADAS_SENSOR_CAMERA_RADAR_ZONE'),
        );
        await tester.scrollUntilVisible(adasCheck, 200, scrollable: scroll);
        await tester.ensureVisible(adasCheck);
        await tester.pumpAndSettle();
        await tester.tap(adasCheck);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('micro_claim_exclusion_blocked_banner')),
          findsOneWidget,
        );
        final createBtnBlocked = find.byKey(
          const Key('micro_claim_create_proposal_button'),
        );
        await tester.scrollUntilVisible(
          createBtnBlocked,
          200,
          scrollable: scroll,
        );
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(createBtnBlocked).onPressed, isNull);

        final escalateBtn = find.byKey(
          const Key('micro_claim_escalate_to_dispute_button'),
        );
        await tester.scrollUntilVisible(escalateBtn, -200, scrollable: scroll);
        await tester.ensureVisible(escalateBtn);
        await tester.pumpAndSettle();
        await tester.tap(escalateBtn);
        await tester.pumpAndSettle();
        expect(escalatedToDispute, isTrue);

        // Bỏ chọn loại trừ -> tạo đề xuất Bước 1 -> hiển thị MicroClaimChatCard nguyên vẹn trong khung DRIVO
        await tester.scrollUntilVisible(adasCheck, -200, scrollable: scroll);
        await tester.ensureVisible(adasCheck);
        await tester.pumpAndSettle();
        await tester.tap(adasCheck);
        await tester.pumpAndSettle();

        final createBtn = find.byKey(
          const Key('micro_claim_create_proposal_button'),
        );
        await tester.scrollUntilVisible(createBtn, 200, scrollable: scroll);
        await tester.ensureVisible(createBtn);
        await tester.pumpAndSettle();
        await tester.tap(createBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('micro_claim_framed_chat_card')),
          findsOneWidget,
        );
        expect(find.byType(MicroClaimChatCard), findsOneWidget);

        // Từ chối Bước 1 -> chuyển sang Bước 2 giữ 72h & nộp hóa đơn garage
        final declineBtn = find.byKey(
          const Key('micro_claim_decline_step2_button'),
        );
        await tester.scrollUntilVisible(declineBtn, -200, scrollable: scroll);
        await tester.ensureVisible(declineBtn);
        await tester.pumpAndSettle();
        await tester.tap(declineBtn);
        await tester.pumpAndSettle();

        final invoiceCard = find.byKey(
          const Key('micro_claim_garage_invoice_card'),
        );
        await tester.scrollUntilVisible(invoiceCard, 200, scrollable: scroll);
        expect(invoiceCard, findsOneWidget);
        final submitInvoiceBtn = find.byKey(
          const Key('micro_claim_submit_invoice_button'),
        );
        await tester.scrollUntilVisible(
          submitInvoiceBtn,
          200,
          scrollable: scroll,
        );
        await tester.ensureVisible(submitInvoiceBtn);
        await tester.pumpAndSettle();
        await tester.tap(submitInvoiceBtn);
        await tester.pumpAndSettle();

        expect(find.textContaining('Đã quyết toán'), findsWidgets);
        _expectNoBannedTerms(tester);
      },
    );

    testWidgets(
      'TripReviewScreen: 7-day blind reveal banner (ZERO auto-5-star), tactile #F59E0B stars, tags, floating comment & submit',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        expect(DoubleBlindReviewSession.autoFiveStarEnabled, isFalse);

        final fakeRepo = _FakeCluster2ReviewRepository();
        await tester.pumpWidget(
          _buildScopedApp(
            const TripReviewScreen(bookingId: 'bk_c2_review'),
            reviewRepo: fakeRepo,
          ),
        );
        await tester.pumpAndSettle();

        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(
          appBar.backgroundColor,
          equals(DrivoCheckoutTokens.surfaceWhite),
        );
        expect(appBar.elevation, equals(0));

        final blindBanner = tester.widget<DrivoTrustNoticeBanner>(
          find.byKey(const Key('review_blind_trust_banner')),
        );
        expect(blindBanner.tone, equals(DrivoNoticeTone.info));
        expect(
          find.byKey(const Key('review_double_blind_policy_note')),
          findsOneWidget,
        );
        expect(find.textContaining('KHÔNG tự động chấm 5 sao'), findsOneWidget);
        expect(
          find.byKey(const Key('review_window_status_pill')),
          findsOneWidget,
        );
        expect(find.byType(DrivoGradientPillButton), findsOneWidget);

        // Kiểm tra màu sao vàng #F59E0B & thao tác chọn 4 sao trực tiếp
        await tester.tap(find.byKey(const Key('review_star_4')));
        await tester.pumpAndSettle();
        final star4Icon = tester.widget<Icon>(
          find.descendant(
            of: find.byKey(const Key('review_star_4')),
            matching: find.byType(Icon),
          ),
        );
        expect(star4Icon.color, equals(const Color(0xFFF59E0B)));
        expect(find.textContaining('4 ★ · Hài lòng'), findsOneWidget);

        await tester.tap(find.text('Xe sạch sẽ'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('review_comment_field')),
          'Xe sạch sẽ, quy trình bàn giao minh bạch và đúng giờ.',
        );

        await tester.ensureVisible(
          find.byKey(const Key('review_submit_button')),
        );
        await tester.tap(find.byKey(const Key('review_submit_button')));
        await tester.pumpAndSettle();

        expect(find.textContaining('Đánh giá bạn đã nộp: 4 ★'), findsOneWidget);
        expect(
          find.byKey(const Key('review_peer_visibility_card')),
          findsOneWidget,
        );
        expect(find.textContaining('quy tắc BR-10'), findsOneWidget);
        _expectNoBannedTerms(tester);
      },
    );

    testWidgets(
      'EvSettlementScreen: DrivoEvBatteryGauge, ML Kit OCR pill, transparent VND ΔSoC table & neutral BR-13 V-Green banner',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        expect(EvVGreenComplianceNotice.allowVGreenFreeChargingBadge, isFalse);
        expect(EvAdvancedSpec.allowVGreenFreeChargingBadge, isFalse);
        expect(EvOemTelemetrySnapshot.allowFreeChargingPromoBadge, isFalse);

        await tester.pumpWidget(
          _buildScopedApp(const EvSettlementScreen(bookingId: 'bk_c2_ev')),
        );
        await tester.pumpAndSettle();

        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(
          appBar.backgroundColor,
          equals(DrivoCheckoutTokens.surfaceWhite),
        );
        expect(appBar.elevation, equals(0));

        expect(find.byType(DrivoEvBatteryGauge), findsOneWidget);
        expect(find.byKey(const Key('ev_battery_gauge')), findsOneWidget);
        expect(
          find.byKey(const Key('ev_settlement_breakdown_table')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('ev_fee_result_text')), findsOneWidget);
        expect(find.byType(DrivoGradientPillButton), findsOneWidget);
        _expectNoBannedTerms(tester);

        // Tính lại trong ngưỡng dung sai 3% (85% -> 83%) => phí 0đ & gauge cập nhật trong ngưỡng
        await tester.enterText(find.byKey(const Key('ev_soc_out_field')), '83');
        await tester.ensureVisible(
          find.byKey(const Key('ev_recalculate_button')),
        );
        await tester.tap(find.byKey(const Key('ev_recalculate_button')));
        await tester.pumpAndSettle();

        expect(find.text('0đ'), findsOneWidget);
        final gauge = tester.widget<DrivoEvBatteryGauge>(
          find.byKey(const Key('ev_battery_gauge')),
        );
        expect(gauge.startSocPercent, equals(85.0));
        expect(gauge.endSocPercent, equals(83.0));
        expect(find.textContaining('Trong ngưỡng ±3%'), findsOneWidget);

        // Kiểm tra pill ML Kit OCR táp-lô & nút dự phòng OCR / đồng bộ hóa đơn trạm đối tác
        final ocrPill = find.byKey(const Key('ev_mlkit_ocr_pill'));
        await tester.scrollUntilVisible(
          ocrPill,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(ocrPill, findsOneWidget);
        expect(find.textContaining('ML Kit OCR'), findsWidgets);

        await tester.ensureVisible(
          find.byKey(const Key('ev_oem_fallback_ocr_btn')),
        );
        await tester.tap(find.byKey(const Key('ev_oem_fallback_ocr_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('ev_oem_source_chip')), findsOneWidget);

        // Cuộn kiểm tra banner pháp lý BR-13 V-Green trung lập
        final vgreenBanner = find.byKey(
          const Key('ev_br13_vgreen_compliance_banner'),
        );
        await tester.scrollUntilVisible(
          vgreenBanner,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(vgreenBanner, findsOneWidget);
        _expectNoBannedTerms(tester);
      },
    );

    for (final viewport in const <Size>[Size(360, 800), Size(412, 915)]) {
      testWidgets(
        'ZERO RenderFlex overflow across all 4 After-Trip screens at ${viewport.width.toInt()}x${viewport.height.toInt()}',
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
            // 1. DisputeCenterScreen (trước & sau khi mở hồ sơ tranh chấp + SLA timeline)
            await tester.pumpWidget(
              _buildScopedApp(
                const DisputeCenterScreen(
                  bookingId: 'bk_ovf_2026_long_dispute_id',
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.enterText(
              find.byKey(const Key('dispute_description_field')),
              'Hư hỏng kín dưới gầm cản trước phải đối chiếu ảnh Check-in',
            );
            final dspScroll = find.byType(Scrollable).first;
            final dspPhotoBtn = find.byKey(
              const Key('dispute_add_photo_evidence_button'),
            );
            await tester.scrollUntilVisible(
              dspPhotoBtn,
              200,
              scrollable: dspScroll,
            );
            await tester.ensureVisible(dspPhotoBtn);
            await tester.pumpAndSettle();
            await tester.tap(dspPhotoBtn);
            await tester.pumpAndSettle();
            final dspSubmitBtn = find.byKey(const Key('dispute_submit_button'));
            await tester.scrollUntilVisible(
              dspSubmitBtn,
              200,
              scrollable: dspScroll,
            );
            await tester.ensureVisible(dspSubmitBtn);
            await tester.pumpAndSettle();
            await tester.tap(dspSubmitBtn);
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester);

            // 2. MicroClaimScreen (Ma trận loại trừ + MicroClaimChatCard + Bước 2 hóa đơn garage)
            await tester.pumpWidget(
              _buildScopedApp(
                MicroClaimScreen(
                  bookingId: 'bk_ovf_2026_long_micro_id',
                  onNavigateToDisputeCenter: () {},
                ),
              ),
            );
            await tester.pumpAndSettle();
            final mcScroll = find.byType(Scrollable).first;
            final adas = find.byKey(
              const Key('micro_claim_exclusion_ADAS_SENSOR_CAMERA_RADAR_ZONE'),
            );
            await tester.scrollUntilVisible(adas, 200, scrollable: mcScroll);
            await tester.ensureVisible(adas);
            await tester.pumpAndSettle();
            await tester.tap(adas);
            await tester.pumpAndSettle();
            await tester.ensureVisible(adas);
            await tester.pumpAndSettle();
            await tester.tap(adas);
            await tester.pumpAndSettle();
            final mcCreateBtn = find.byKey(
              const Key('micro_claim_create_proposal_button'),
            );
            await tester.scrollUntilVisible(
              mcCreateBtn,
              200,
              scrollable: mcScroll,
            );
            await tester.ensureVisible(mcCreateBtn);
            await tester.pumpAndSettle();
            await tester.tap(mcCreateBtn);
            await tester.pumpAndSettle();
            final mcDeclineBtn = find.byKey(
              const Key('micro_claim_decline_step2_button'),
            );
            await tester.scrollUntilVisible(
              mcDeclineBtn,
              -200,
              scrollable: mcScroll,
            );
            await tester.ensureVisible(mcDeclineBtn);
            await tester.pumpAndSettle();
            await tester.tap(mcDeclineBtn);
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester);

            // 3. TripReviewScreen (soạn & nộp đánh giá 2 chiều)
            await tester.pumpWidget(
              _buildScopedApp(
                const TripReviewScreen(bookingId: 'bk_ovf_2026_long_review_id'),
                reviewRepo: _FakeCluster2ReviewRepository(),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const Key('review_star_4')));
            await tester.pumpAndSettle();
            final revSubmitBtn = find.byKey(const Key('review_submit_button'));
            await tester.scrollUntilVisible(
              revSubmitBtn,
              200,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.ensureVisible(revSubmitBtn);
            await tester.pumpAndSettle();
            await tester.tap(revSubmitBtn);
            await tester.pumpAndSettle();
            _expectNoBannedTerms(tester);

            // 4. EvSettlementScreen (DrivoEvBatteryGauge + OEM/OCR + Advanced Criteria + BR-13)
            await tester.pumpWidget(
              _buildScopedApp(
                const EvSettlementScreen(bookingId: 'bk_ovf_2026_long_ev_id'),
              ),
            );
            await tester.pumpAndSettle();
            final evScroll = find.byType(Scrollable).first;
            final evSwitch = find.byKey(const Key('ev_oem_consent_switch'));
            await tester.scrollUntilVisible(
              evSwitch,
              200,
              scrollable: evScroll,
            );
            await tester.ensureVisible(evSwitch);
            await tester.pumpAndSettle();
            await tester.tap(evSwitch);
            await tester.pumpAndSettle();
            final evConnectBtn = find.byKey(const Key('ev_oem_connect_btn'));
            await tester.ensureVisible(evConnectBtn);
            await tester.pumpAndSettle();
            await tester.tap(evConnectBtn);
            await tester.pumpAndSettle();
            final evSyncBtn = find.byKey(const Key('ev_oem_sync_invoice_btn'));
            await tester.ensureVisible(evSyncBtn);
            await tester.pumpAndSettle();
            await tester.tap(evSyncBtn);
            await tester.pumpAndSettle();
            await tester.scrollUntilVisible(
              find.byKey(const Key('ev_br13_vgreen_compliance_banner')),
              200,
              scrollable: evScroll,
            );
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
