import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/storage/drivo_local_database.dart';
import 'package:drivo_app/core/storage/handover_store_provider.dart';
import 'package:drivo_app/features/chat/application/chat_controller.dart';
import 'package:drivo_app/features/chat/domain/entities/chat_entities.dart';
import 'package:drivo_app/features/chat/domain/usecases/chat_content_precheck.dart';
import 'package:drivo_app/features/chat/presentation/trip_chat_screen.dart';
import 'package:drivo_app/features/micro_claim/domain/entities/micro_claim_entities.dart';
import 'package:drivo_app/features/offer/domain/entities/offer_entities.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  const preCheck = ChatContentPreCheck();

  group('ChatContentPreCheck (BR-09)', () {
    test(
      'detects phone numbers, spaced digits, Vietnamese words & social links',
      () {
        expect(
          preCheck
              .inspect('Gọi mình số 0901234567 nhé')
              .mayTriggerServerModeration,
          isTrue,
        );
        expect(
          preCheck
              .inspect('Liên hệ +84 912 345 678')
              .mayTriggerServerModeration,
          isTrue,
        );
        expect(
          preCheck
              .inspect('không chín một hai ba bốn năm')
              .mayTriggerServerModeration,
          isTrue,
        );
        expect(
          preCheck
              .inspect('Add zalo.me/drivo hoặc fb.com/test')
              .mayTriggerServerModeration,
          isTrue,
        );
        expect(
          preCheck
              .inspect('Xin hỏi điểm giao xe Quận 7 lúc 8h sáng?')
              .mayTriggerServerModeration,
          isFalse,
        );
      },
    );
  });

  group('ChatController offline Drift outbox, moderation & virtual call', () {
    test(
      'isolates renter vs owner threads, queues offline & flushes outbox',
      () async {
        final memoryStore = InMemoryHandoverLocalStore();
        final container = ProviderContainer(
          overrides: [
            drivoApiClientProvider.overrideWithValue(
              createOfflineTestApiClient(),
            ),
            chatOutboxStoreProvider.overrideWithValue(memoryStore),
          ],
        );
        addTearDown(container.dispose);

        const renterKey = (
          bookingId: 'bk_chat_01',
          activeRole: UserRole.renter,
        );
        const ownerKey = (bookingId: 'bk_chat_01', activeRole: UserRole.owner);
        final renterSub = container.listen(
          chatControllerProvider(renterKey),
          (_, _) {},
        );
        final ownerSub = container.listen(
          chatControllerProvider(ownerKey),
          (_, _) {},
        );
        addTearDown(renterSub.close);
        addTearDown(ownerSub.close);

        final renterCtrl = container.read(
          chatControllerProvider(renterKey).notifier,
        );
        await renterCtrl.loadThread();

        // Offline mode -> saves into Drift outbox
        renterCtrl.toggleOfflineMode(true);
        final queuedOk = await renterCtrl.sendTextMessage(
          'Mình đang dưới hầm gửi xe B2.',
        );
        expect(queuedOk, isTrue);
        expect(
          container.read(chatControllerProvider(renterKey)).pendingOutboxCount,
          equals(1),
        );

        // Owner thread has 0 outbox items (strict activeRole key isolation!)
        final ownerCtrl = container.read(
          chatControllerProvider(ownerKey).notifier,
        );
        await ownerCtrl.loadThread();
        expect(
          container.read(chatControllerProvider(ownerKey)).pendingOutboxCount,
          equals(0),
        );

        // Flush offline outbox when network returns
        final flushed = await renterCtrl.flushOutbox();
        expect(flushed, equals(1));
        expect(
          container.read(chatControllerProvider(renterKey)).pendingOutboxCount,
          equals(0),
        );

        // Phone number message gets flagged/blocked
        renterCtrl.inspectDraft('Số mình 0909888777');
        expect(
          container.read(chatControllerProvider(renterKey)).preCheckWarningVi,
          isNotNull,
        );
        await renterCtrl.sendTextMessage('Số mình 0909888777');
        expect(
          container.read(chatControllerProvider(renterKey)).blockedMessageCount,
          greaterThanOrEqualTo(1),
        );

        // Virtual call hides real phone number (BR-09)
        final callOk = await renterCtrl.requestVirtualCall();
        expect(callOk, isTrue);
        final call = container
            .read(chatControllerProvider(renterKey))
            .virtualCallSession;
        expect(call, isNotNull);
        expect(call!.realPhoneHidden, isTrue);
        expect(call.virtualHotlineNumber, isNotEmpty);
      },
    );

    testWidgets(
      'TripChatScreen shows structured prompts, warning & virtual call',
      (tester) async {
        final memoryStore = InMemoryHandoverLocalStore();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
              chatOutboxStoreProvider.overrideWithValue(memoryStore),
            ],
            child: const MaterialApp(
              home: TripChatScreen(bookingId: 'bk_chat_ui'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap quick structured prompt
        await tester.tap(find.byKey(const Key('chat_prompt_PICKUP_POINT')));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('điểm bàn giao xe'),
          findsAtLeastNWidgets(1),
        );

        // Enter phone -> live moderation pre-check banner appears
        await tester.enterText(
          find.byKey(const Key('chat_message_input')),
          'Nhắn qua zalo.me/12345 nhé',
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('chat_moderation_warning_banner')),
          findsOneWidget,
        );

        // Tap virtual call button -> bottom sheet with masked virtual hotline
        await tester.tap(find.byKey(const Key('chat_virtual_call_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('virtual_call_number_text')),
          findsOneWidget,
        );
      },
    );

    test('WS 4 AI/OCR moderation detects obfuscated Vietnamese phone-words & blocks Zalo/Bank QR images', () async {
      // Obfuscated phone words & leet digits
      expect(
        preCheck
            .inspect('Gọi mình o9o 123 4567 nhé')
            .mayTriggerServerModeration,
        isTrue,
      );
      expect(
        preCheck.inspect('chín tám bảy sáu năm bốn').reasonCode,
        equals('MODERATION_OBFUSCATED_PHONE_WORD'),
      );
      expect(
        preCheck
            .inspect('Kết bạn z@lo hoặc z a l o nhé')
            .mayTriggerServerModeration,
        isTrue,
      );

      // Image QR / OCR moderation
      final zaloQr = preCheck.inspectImageAttachment(
        fileName: 'contact_zalo.png',
        detectedQrPayload: 'https://zalo.me/0901234567',
      );
      expect(zaloQr.blocked, isTrue);
      expect(zaloQr.detectedType, equals(ChatImageModerationType.zaloQr));

      final bankQr = preCheck.inspectImageAttachment(
        fileName: 'vietqr_pay.png',
        detectedQrPayload: '00020101021138570010A000000727',
      );
      expect(bankQr.blocked, isTrue);
      expect(bankQr.detectedType, equals(ChatImageModerationType.bankQr));

      final phoneImg = preCheck.inspectImageAttachment(
        fileName: 'card.jpg',
        detectedOcrText: 'Lien he 0987654321 gap',
      );
      expect(phoneImg.blocked, isTrue);
      expect(
        phoneImg.detectedType,
        equals(ChatImageModerationType.phoneNumberImage),
      );

      final cleanImg = preCheck.inspectImageAttachment(
        fileName: 'parking_lot.jpg',
        detectedOcrText: 'Ham B2 toa nha Landmark',
      );
      expect(cleanImg.blocked, isFalse);

      // Controller blocks QR image & allows clean image
      final memoryStore = InMemoryHandoverLocalStore();
      final container = ProviderContainer(
        overrides: [
          drivoApiClientProvider.overrideWithValue(
            createOfflineTestApiClient(),
          ),
          chatOutboxStoreProvider.overrideWithValue(memoryStore),
        ],
      );
      addTearDown(container.dispose);

      const key = (bookingId: 'bk_chat_ocr', activeRole: UserRole.renter);
      final sub = container.listen(chatControllerProvider(key), (_, _) {});
      addTearDown(sub.close);
      final ctrl = container.read(chatControllerProvider(key).notifier);

      final qrAllowed = await ctrl.sendImageAttachment(
        fileName: 'zalo_qr.png',
        detectedQrPayload: 'https://zalo.me/drivo',
      );
      expect(qrAllowed, isFalse);
      expect(
        container
            .read(chatControllerProvider(key))
            .imageModerationFeedback
            ?.blocked,
        isTrue,
      );

      final cleanAllowed = await ctrl.sendImageAttachment(
        fileName: 'car_parked.jpg',
        detectedOcrText: 'Bai xe cong A',
      );
      expect(cleanAllowed, isTrue);
    });

    testWidgets(
      'TripChatScreen shows AI/OCR image block banner & renders embedded OfferChatCard and MicroClaimChatCard',
      (tester) async {
        final memoryStore = InMemoryHandoverLocalStore();
        final now = DateTime.utc(2026, 12, 13, 10);
        final offer = MakeOfferEntity(
          offerId: 'ofr_embed_1',
          bookingId: 'bk_embed',
          vehicleId: 'veh_1',
          vehicleName: 'VinFast VF 8',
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
        final claim = MicroClaimCaseEntity(
          claimId: 'mc_embed_1',
          bookingId: 'bk_embed',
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

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              drivoApiClientProvider.overrideWithValue(
                createOfflineTestApiClient(),
              ),
              chatOutboxStoreProvider.overrideWithValue(memoryStore),
            ],
            child: MaterialApp(
              home: TripChatScreen(
                bookingId: 'bk_embed',
                embeddedOffer: offer,
                embeddedMicroClaim: claim,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('offer_chat_card_ofr_embed_1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('micro_claim_chat_card_mc_embed_1')),
          findsOneWidget,
        );

        // Attach Zalo QR -> AI/OCR blocks before delivery & displays feedback banner
        await tester.tap(find.byKey(const Key('chat_attach_image_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('chat_attach_zalo_qr_option')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('chat_image_moderation_banner')),
          findsOneWidget,
        );
      },
    );
  });
}
