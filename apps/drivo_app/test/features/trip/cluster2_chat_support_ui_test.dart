import 'package:drivo_app/core/config/system_config_provider.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/storage/drivo_local_database.dart';
import 'package:drivo_app/core/storage/handover_store_provider.dart';
import 'package:drivo_app/features/chat/presentation/trip_chat_screen.dart';
import 'package:drivo_app/features/micro_claim/domain/entities/micro_claim_entities.dart';
import 'package:drivo_app/features/micro_claim/presentation/micro_claim_chat_card.dart';
import 'package:drivo_app/features/offer/domain/entities/offer_entities.dart';
import 'package:drivo_app/features/offer/presentation/offer_chat_card.dart';
import 'package:drivo_app/features/trip_support/application/trip_support_controller.dart';
import 'package:drivo_app/features/trip_support/data/repositories/trip_support_repository_impl.dart';
import 'package:drivo_app/features/trip_support/domain/entities/trip_support_entities.dart';
import 'package:drivo_app/features/trip_support/presentation/early_return_screen.dart';
import 'package:drivo_app/features/trip_support/presentation/renter_gps_privacy_card.dart';
import 'package:drivo_app/features/trip_support/presentation/trip_extension_screen.dart';
import 'package:drivo_app/features/trip_support/presentation/trip_sos_screen.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

Widget _wrapScreen(Widget child, {InMemoryHandoverLocalStore? chatStore}) {
  final store = chatStore ?? InMemoryHandoverLocalStore();
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      drivoApiClientProvider.overrideWithValue(createOfflineTestApiClient()),
      chatOutboxStoreProvider.overrideWithValue(store),
      tripSupportRepositoryProvider.overrideWith(
        (ref) => TripSupportRepositoryImpl(
          apiClient: createOfflineTestApiClient(),
          readSystemConfig: () => ref.read(systemConfigProvider),
          supportHotline: '1900-636-899',
          readForegroundGps: () async => const ForegroundSosGpsReading(
            latitude: 10.77689,
            longitude: 106.70090,
            isMocked: false,
          ),
        ),
      ),
    ],
    child: MaterialApp(
      theme: DrivoTheme.forRole(DrivoUiRole.renter),
      locale: DrivoLocales.vi,
      supportedLocales: DrivoLocales.supported,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        DrivoL10n.delegate,
        DrivoAppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: child,
    ),
  );
}

void _expectNoBannedTerms(WidgetTester tester) {
  final allTexts = <String>[];
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    if (widget.data != null) {
      allTexts.add(widget.data!);
    } else if (widget.textSpan != null) {
      allTexts.add(widget.textSpan!.toPlainText());
    }
  }
  final joined = allTexts.join('\n').toLowerCase();
  const bannedTerms = <String>[
    'zoto',
    'ví chủ xe',
    'ví khách',
    'nạp ví',
    'ví drivo',
    'giá cuối',
    '100%',
    'tuyệt đối',
    'triệt để',
    '0 rủi ro',
  ];
  for (final term in bannedTerms) {
    expect(
      joined.contains(term),
      isFalse,
      reason: 'Phát hiện từ cấm "$term" trong giao diện đang hiển thị.',
    );
  }
}

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    220,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

MakeOfferEntity _sampleOffer() {
  final now = DateTime.utc(2026, 12, 13, 10);
  return MakeOfferEntity(
    offerId: 'ofr_c2_01',
    bookingId: 'bk_c2_chat',
    vehicleId: 'veh_1',
    vehicleName: 'VinFast VF 8 Plus',
    startAtUtc: DateTime.utc(2026, 12, 14, 2),
    endAtUtc: DateTime.utc(2026, 12, 18, 2),
    rentalDays: 4,
    isWeekdayOnly: true,
    isHolidayOrPeak: false,
    listedDailyRate: const Money.vnd(1100000),
    proposedDailyRate: const Money.vnd(950000),
    status: OfferStatus.offerSent,
    counterRound: 0,
    createdAtUtc: now,
    expiresAtUtc: now.add(const Duration(hours: 1)),
  );
}

MicroClaimCaseEntity _sampleMicroClaim() {
  final now = DateTime.utc(2026, 12, 13, 10);
  return MicroClaimCaseEntity(
    claimId: 'mc_c2_01',
    bookingId: 'bk_c2_chat',
    bookingStatusApi: 'SETTLEMENT_WINDOW_24H',
    selectedItem: const MicroClaimReferenceItem(
      code: 'BUMPER_LIGHT_SCUFF',
      labelVi: 'Xước nhẹ cản trước (< 10 cm)',
      labelEn: 'Light bumper scuff',
      fixedPrice: Money.vnd(450000),
      descriptionVi: 'Xước nhẹ lớp sơn.',
    ),
    exclusionFactorsChecked: const <MicroClaimExclusionFactor>{},
    step: MicroClaimStep.step1InstantReference,
    status: MicroClaimStatus.proposedStep1,
    depositOrPreAuthAvailable: const Money.vnd(15000000),
    maxCapApplied: const Money.vnd(2000000),
    garageHoldHours: 72,
    evidencePhotoSha256: 'a' * 64,
    createdAtUtc: now,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Cluster 2 — TripChatScreen UI, BR-09 Moderation & Virtual Call', () {
    testWidgets(
      'hiển thị chuẩn DRIVO, BR-09 notice, bong bóng chat, chặn SĐT/QR, gọi số ảo và 0 từ cấm',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapScreen(
            TripChatScreen(
              bookingId: 'bk_c2_chat',
              embeddedOffer: _sampleOffer(),
              embeddedMicroClaim: _sampleMicroClaim(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('chat_br09_notice_banner')),
          findsOneWidget,
        );
        expect(find.byType(DrivoTrustNoticeBanner), findsAtLeastNWidgets(1));
        expect(find.byType(DrivoTripStatusPill), findsAtLeastNWidgets(1));
        expect(find.byType(OfferChatCard), findsOneWidget);
        expect(find.byType(MicroClaimChatCard), findsOneWidget);

        // Gửi câu hỏi nhanh có cấu trúc -> tạo bong bóng outgoing màu thương hiệu
        await tester.tap(find.byKey(const Key('chat_prompt_PICKUP_POINT')));
        await tester.pumpAndSettle();
        final chatScroll = find.descendant(
          of: find.byKey(const Key('chat_message_list')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.textContaining('điểm bàn giao xe'),
          220,
          scrollable: chatScroll,
        );
        expect(
          find.textContaining('điểm bàn giao xe'),
          findsAtLeastNWidgets(1),
        );

        // Bật chế độ mất sóng -> gửi tin vào Drift outbox -> bấm Đồng bộ
        await tester.tap(find.byKey(const Key('chat_offline_mode_switch')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('chat_message_input')),
          'Xe đang ở hầm B2 chuẩn bị giao nhận.',
        );
        await tester.tap(find.byKey(const Key('chat_send_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('chat_flush_outbox_button')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('chat_flush_outbox_button')));
        await tester.pumpAndSettle();

        // Nhập SĐT lách -> hiện cảnh báo kiểm duyệt BR-09 & chặn tin khi gửi
        await tester.enterText(
          find.byKey(const Key('chat_message_input')),
          'Gọi mình số 0909123456 nhé',
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('chat_moderation_warning_banner')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('chat_send_button')));
        await tester.pumpAndSettle();
        expect(find.textContaining('BR-09'), findsAtLeastNWidgets(1));

        // Kiểm duyệt AI/OCR ảnh QR Zalo -> hiện banner chặn ảnh
        await tester.tap(find.byKey(const Key('chat_attach_image_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('chat_attach_zalo_qr_option')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('chat_image_moderation_banner')),
          findsOneWidget,
        );

        // Bấm gọi qua tổng đài số ảo (ẩn SĐT thật theo BR-09)
        await tester.tap(find.byKey(const Key('chat_virtual_call_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('virtual_call_number_text')),
          findsOneWidget,
        );
        expect(find.textContaining('SĐT thật được ẩn'), findsOneWidget);

        _expectNoBannedTerms(tester);
      },
    );
  });

  group('Cluster 2 — TripSosScreen & RenterGpsPrivacySection', () {
    testWidgets(
      'hiển thị Emergency Hero Card, Hotline 24/7, không ngắt máy, GPS privacy 0 vị trí nền & báo động giả 1 chạm',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapScreen(const TripSosScreen(bookingId: 'bk_c2_sos')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('sos_emergency_hero_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('sos_no_remote_cutoff_notice')),
          findsOneWidget,
        );
        expect(SosAlertEntity.remoteEngineCutoffSupported, isFalse);
        expect(
          RenterGpsDisclosureConsent.backgroundLocationPermissionAllowed,
          isFalse,
        );
        expect(RenterGpsDisclosureConsent.remoteEngineCutoffSupported, isFalse);

        // Bấm Hotline 24/7 -> hiện SnackBar kết nối tổng đài
        await tester.tap(find.byKey(const Key('sos_hotline_button')));
        await tester.pumpAndSettle();
        expect(find.textContaining('1900-636-899'), findsAtLeastNWidgets(1));

        // Chọn loại sự cố + kiểm tra thẻ hướng dẫn an toàn hiện trường + nhập mô tả + đính kèm ảnh + kích hoạt SOS
        await _scrollAndTap(
          tester,
          find.byKey(const Key('sos_incident_POLICE_IMPOUND')),
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('sos_safety_guidance_card')),
          220,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.byKey(const Key('sos_safety_guidance_card')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('sos_description_field')),
          220,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(
          find.byKey(const Key('sos_description_field')),
          'Cần hỗ trợ biên bản hiện trường tại Quận 7.',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const Key('sos_attach_photo_button')),
        );
        expect(find.textContaining('Ảnh hiện trường #1'), findsOneWidget);

        await _scrollAndTap(
          tester,
          find.byKey(const Key('sos_trigger_button')),
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('sos_alert_confirmation_card')),
          220,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.byKey(const Key('sos_alert_confirmation_card')),
          findsOneWidget,
        );

        // Kiểm tra RenterGpsPrivacySection: 0 vị trí nền, 0 ngắt máy từ xa, đồng ý công bố & phản hồi 1 chạm
        await tester.scrollUntilVisible(
          find.byKey(const Key('gps_disclosure_consent_card')),
          220,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byType(RenterGpsPrivacySection), findsOneWidget);
        expect(find.text('Không xin quyền vị trí nền'), findsOneWidget);
        expect(find.text('Không ngắt động cơ từ xa'), findsOneWidget);

        await _scrollAndTap(
          tester,
          find.byKey(const Key('gps_disclosure_consent_switch')),
        );
        await _scrollAndTap(
          tester,
          find.byKey(const Key('gps_false_alarm_PARKED_IN_BASEMENT')),
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('gps_false_alarm_audit_confirmation')),
          220,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.byKey(const Key('gps_false_alarm_audit_confirmation')),
          findsOneWidget,
        );

        _expectNoBannedTerms(tester);
      },
    );
  });

  group('Cluster 2 — TripExtensionScreen UI & Flow', () {
    testWidgets(
      'chọn thời lượng chip (+2h/+6h/+2 ngày), nhập ghi chú, kiểm tra lịch & xác nhận thanh toán bổ sung TGTT',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapScreen(const TripExtensionScreen(bookingId: 'bk_c2_ext')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('extension_policy_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('extension_availability_pill')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('extension_duration_2h')), findsOneWidget);
        expect(find.byKey(const Key('extension_duration_6h')), findsOneWidget);
        expect(find.byKey(const Key('extension_duration_1d')), findsOneWidget);
        expect(find.byType(DrivoGradientPillButton), findsOneWidget);

        // Chọn +2 ngày & nhập ghi chú gia hạn
        await tester.tap(find.byKey(const Key('extension_duration_2d')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('extension_note_field')),
          'Gia hạn thêm 2 ngày công tác.',
        );

        // Kiểm tra lịch & tính báo giá
        await tester.tap(find.byKey(const Key('extension_preview_button')));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('extension_quote_card')),
          220,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byKey(const Key('extension_quote_card')), findsOneWidget);
        expect(find.textContaining('Lịch xe trống'), findsAtLeastNWidgets(1));

        // Xác nhận thanh toán bổ sung TGTT & đồng bộ Bảo hiểm
        await _scrollAndTap(
          tester,
          find.byKey(const Key('extension_confirm_payment_button')),
        );
        expect(find.text('Đã gia hạn & đồng bộ Bảo hiểm'), findsOneWidget);

        _expectNoBannedTerms(tester);
      },
    );
  });

  group('Cluster 2 — EarlyReturnScreen UI & Refund Breakdown', () {
    testWidgets(
      'chọn trả sớm, nhập lý do, tính đối soát hoàn tiền TGTT với dải nhấn emerald và 0 từ cấm',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapScreen(const EarlyReturnScreen(bookingId: 'bk_c2_early')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('early_return_policy_banner')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('early_return_hours_12')), findsOneWidget);
        expect(find.byKey(const Key('early_return_hours_36')), findsOneWidget);
        expect(find.byKey(const Key('early_return_hours_52')), findsOneWidget);
        expect(find.byType(DrivoGradientPillButton), findsOneWidget);

        // Chọn Sớm 52h & nhập lý do trả sớm
        await tester.tap(find.byKey(const Key('early_return_hours_52')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('early_return_reason_field')),
          'Kết thúc lịch công tác sớm 2 ngày.',
        );

        await _scrollAndTap(
          tester,
          find.byKey(const Key('early_return_submit_button')),
        );

        await tester.scrollUntilVisible(
          find.byKey(const Key('early_return_breakdown_card')),
          220,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.byKey(const Key('early_return_breakdown_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('early_return_refund_highlight')),
          findsOneWidget,
        );
        expect(find.textContaining('2 ngày'), findsAtLeastNWidgets(1));

        _expectNoBannedTerms(tester);
      },
    );
  });

  group('Zero RenderFlex Overflow Matrix — 360x800 & 412x915 (All 4 Cluster 2 Screens)', () {
    Future<void> verifyZeroOverflow(
      WidgetTester tester, {
      required Size viewport,
      required String label,
      required Widget screen,
      required Future<void> Function(WidgetTester tester) exercise,
    }) async {
      final capturedErrors = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = capturedErrors.add;

      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;

      try {
        await tester.pumpWidget(_wrapScreen(screen));
        await tester.pumpAndSettle();
        await exercise(tester);
      } finally {
        FlutterError.onError = previousOnError;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }

      expect(
        capturedErrors,
        isEmpty,
        reason:
            'Phát hiện lỗi layout/overflow trên $label tại $viewport:\n'
            '${capturedErrors.map((e) => e.exceptionAsString()).join('\n')}',
      );
    }

    for (final viewport in const <Size>[Size(360, 800), Size(412, 915)]) {
      final vpTag = '${viewport.width.toInt()}x${viewport.height.toInt()}';

      testWidgets('TripChatScreen: 0 RenderFlex overflow tại $vpTag', (
        tester,
      ) async {
        await verifyZeroOverflow(
          tester,
          viewport: viewport,
          label: 'TripChatScreen',
          screen: TripChatScreen(
            bookingId: 'bk_ov_chat_$vpTag',
            embeddedOffer: _sampleOffer(),
            embeddedMicroClaim: _sampleMicroClaim(),
          ),
          exercise: (t) async {
            await t.tap(find.byKey(const Key('chat_offline_mode_switch')));
            await t.pumpAndSettle();
            await t.enterText(
              find.byKey(const Key('chat_message_input')),
              'Tin nhắn chờ đồng bộ từ tầng hầm B2.',
            );
            await t.tap(find.byKey(const Key('chat_send_button')));
            await t.pumpAndSettle();

            await t.enterText(
              find.byKey(const Key('chat_message_input')),
              'Số mình 0909123456',
            );
            await t.pumpAndSettle();

            await t.tap(find.byKey(const Key('chat_virtual_call_button')));
            await t.pumpAndSettle();
          },
        );
      });

      testWidgets('TripSosScreen: 0 RenderFlex overflow tại $vpTag', (
        tester,
      ) async {
        await verifyZeroOverflow(
          tester,
          viewport: viewport,
          label: 'TripSosScreen',
          screen: TripSosScreen(bookingId: 'bk_ov_sos_$vpTag'),
          exercise: (t) async {
            await _scrollAndTap(
              t,
              find.byKey(const Key('sos_attach_photo_button')),
            );
            await _scrollAndTap(t, find.byKey(const Key('sos_trigger_button')));
            await t.scrollUntilVisible(
              find.byKey(const Key('gps_false_alarm_PARKED_IN_BASEMENT')),
              220,
              scrollable: find.byType(Scrollable).first,
            );
            await t.pumpAndSettle();
          },
        );
      });

      testWidgets('TripExtensionScreen: 0 RenderFlex overflow tại $vpTag', (
        tester,
      ) async {
        await verifyZeroOverflow(
          tester,
          viewport: viewport,
          label: 'TripExtensionScreen',
          screen: TripExtensionScreen(bookingId: 'bk_ov_ext_$vpTag'),
          exercise: (t) async {
            await _scrollAndTap(
              t,
              find.byKey(const Key('extension_duration_6h')),
            );
            await _scrollAndTap(
              t,
              find.byKey(const Key('extension_preview_button')),
            );
            await t.scrollUntilVisible(
              find.byKey(const Key('extension_confirm_payment_button')),
              220,
              scrollable: find.byType(Scrollable).first,
            );
            await t.pumpAndSettle();
          },
        );
      });

      testWidgets('EarlyReturnScreen: 0 RenderFlex overflow tại $vpTag', (
        tester,
      ) async {
        await verifyZeroOverflow(
          tester,
          viewport: viewport,
          label: 'EarlyReturnScreen',
          screen: EarlyReturnScreen(bookingId: 'bk_ov_early_$vpTag'),
          exercise: (t) async {
            await _scrollAndTap(
              t,
              find.byKey(const Key('early_return_submit_button')),
            );
            await t.scrollUntilVisible(
              find.byKey(const Key('early_return_breakdown_card')),
              220,
              scrollable: find.byType(Scrollable).first,
            );
            await t.pumpAndSettle();
          },
        );
      });
    }
  });
}
