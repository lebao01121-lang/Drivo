import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../../micro_claim/application/micro_claim_controller.dart';
import '../../micro_claim/domain/entities/micro_claim_entities.dart';
import '../../micro_claim/presentation/micro_claim_chat_card.dart';
import '../../offer/application/offer_controller.dart';
import '../../offer/domain/entities/offer_entities.dart';
import '../../offer/presentation/offer_chat_card.dart';
import '../application/chat_controller.dart';
import '../domain/entities/chat_entities.dart';

/// Màn hình Chat có cấu trúc trước cọc & trong chuyến (`BR-09`, Sprint 6 & WS 4 V1.5).
///
/// - Cô lập trạng thái theo `(bookingId, activeRole)`.
/// - Outbox offline dùng `drift` khi mất sóng tầng hầm.
/// - Kiểm duyệt regex/AI/OCR chặn SĐT (kể cả viết lách chữ-số), link MXH & ảnh QR Zalo/Ngân hàng trước khi phát.
/// - Nhúng trực tiếp thẻ có cấu trúc `OfferChatCard` & `MicroClaimChatCard` gắn State Machine máy chủ.
/// - Gọi qua tổng đài số ảo (ẩn SĐT thật kể cả sau khi thanh toán).
class TripChatScreen extends ConsumerStatefulWidget {
  const TripChatScreen({
    required this.bookingId,
    this.isPostDeposit = true,
    this.embeddedOffer,
    this.embeddedMicroClaim,
    super.key,
  });

  final String bookingId;
  final bool isPostDeposit;
  final MakeOfferEntity? embeddedOffer;
  final MicroClaimCaseEntity? embeddedMicroClaim;

  @override
  ConsumerState<TripChatScreen> createState() => _TripChatScreenState();
}

class _TripChatScreenState extends ConsumerState<TripChatScreen> {
  final TextEditingController _inputCtrl = TextEditingController();

  static const Color _incomingBubbleBg = Color(0xFFF4F7F9);
  static const Color _composerFieldBg = Color(0xFFF8FAFC);
  static const Color _moderationAmberBg = Color(0xFFFEF3C7);
  static const Color _moderationAmberBorder = Color(0xFFFDE68A);
  static const Color _moderationAmberText = Color(0xFF92400E);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final activeRole = ref.read(sessionProvider).activeRole;
      unawaited(
        ref
            .read(
              chatControllerProvider((
                bookingId: widget.bookingId,
                activeRole: activeRole,
              )).notifier,
            )
            .loadThread(),
      );
    });
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _send(ChatThreadKey key, {String? promptCode}) async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) {
      return;
    }
    final sent = await ref
        .read(chatControllerProvider(key).notifier)
        .sendTextMessage(text, structuredPromptCode: promptCode);
    if (sent && mounted) {
      _inputCtrl.clear();
    }
  }

  Future<void> _handleVirtualCall(
    BuildContext context,
    ChatThreadKey key,
    ChatController controller,
  ) async {
    final ok = await controller.requestVirtualCall();
    if (!ok || !context.mounted) {
      return;
    }
    final call = ref.read(chatControllerProvider(key)).virtualCallSession;
    if (call == null) {
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: DrivoCheckoutTokens.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: DrivoCheckoutTokens.outlineBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: DrivoCheckoutTokens.iceTintBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.phone_locked_outlined,
                      size: 20,
                      color: DrivoCheckoutTokens.electricTealDark,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Gọi qua tổng đài số ảo Drivo',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: DrivoCheckoutTokens.deepNavy,
                      ),
                    ),
                  ),
                  const DrivoTripStatusPill(
                    label: 'BR-09',
                    tone: DrivoNoticeTone.emerald,
                    icon: Icons.verified_user_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                call.calleeDisplayName,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: DrivoCheckoutTokens.bodySlate,
                ),
              ),
              const SizedBox(height: 12),
              DrivoSectionCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: DrivoCheckoutTokens.emeraldBadgeBg,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.phone_in_talk_rounded,
                        size: 20,
                        color: DrivoCheckoutTokens.emeraldDark,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            call.virtualHotlineNumber,
                            key: const Key('virtual_call_number_text'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: DrivoCheckoutTokens.deepNavy,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Mã nhánh tạm thời: ${call.extensionPin} · SĐT thật được ẩn theo BR-09',
                            style: const TextStyle(
                              fontSize: 12,
                              color: DrivoCheckoutTokens.bodySlate,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DrivoGradientPillButton(
                label: 'Đóng',
                height: 46,
                onPressed: () => Navigator.of(sheetCtx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: widget.bookingId, activeRole: activeRole);
    final state = ref.watch(chatControllerProvider(key));
    final controller = ref.read(chatControllerProvider(key).notifier);
    final offerKey = (bookingId: widget.bookingId, activeRole: activeRole);
    final offerState = ref.watch(offerControllerProvider(offerKey));
    final offerController = ref.read(
      offerControllerProvider(offerKey).notifier,
    );
    final microClaimState = ref.watch(microClaimControllerProvider(offerKey));
    final microClaimController = ref.read(
      microClaimControllerProvider(offerKey).notifier,
    );

    final activeOffer = widget.embeddedOffer ?? offerState.offer;
    final activeMicroClaim =
        widget.embeddedMicroClaim ?? microClaimState.claimCase;
    final imageModeration = state.imageModerationFeedback;

    final prompts = StructuredChatPrompt.defaults
        .where((p) => widget.isPostDeposit || p.availableBeforeDeposit)
        .toList(growable: false);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        appBar: AppBar(
          backgroundColor: DrivoCheckoutTokens.surfaceWhite,
          foregroundColor: DrivoCheckoutTokens.deepNavy,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          iconTheme: const IconThemeData(color: DrivoCheckoutTokens.deepNavy),
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(
              height: 1,
              thickness: 1,
              color: DrivoCheckoutTokens.cardBorder,
            ),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Tin nhắn · ${widget.bookingId}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: DrivoCheckoutTokens.deepNavy,
                ),
              ),
              Text(
                'Vai trò: ${state.activeRole.labelVi} · Ẩn SĐT thật (BR-09)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: DrivoCheckoutTokens.bodySlate,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Tooltip(
                message: 'Gọi qua tổng đài số ảo (ẩn SĐT thật)',
                child: FilledButton.tonalIcon(
                  key: const Key('chat_virtual_call_button'),
                  onPressed: state.isRequestingCall
                      ? null
                      : () => _handleVirtualCall(context, key, controller),
                  style: FilledButton.styleFrom(
                    backgroundColor: DrivoCheckoutTokens.iceTintBg,
                    foregroundColor: DrivoCheckoutTokens.electricTealDark,
                    disabledBackgroundColor: DrivoCheckoutTokens.surfaceMuted,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 34),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: const StadiumBorder(
                      side: BorderSide(color: Color(0xFFBAE6FD)),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: const Icon(Icons.phone_locked_outlined, size: 16),
                  label: const Text('Số ảo'),
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: DrivoTrustNoticeBanner(
                key: Key('chat_br09_notice_banner'),
                tone: DrivoNoticeTone.info,
                icon: Icons.verified_user_outlined,
                title: 'Kiểm duyệt chống giao dịch ngoài sàn (BR-09)',
                message: 'Hệ thống tự động chặn SĐT, chữ số lách, link MXH & ảnh QR để bảo vệ cọc và bảo hiểm chuyến.',
              ),
            ),
            _buildOutboxStatusBar(state, controller),
            if (state.preCheckWarningVi != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                child: DrivoTrustNoticeBanner(
                  key: const Key('chat_moderation_warning_banner'),
                  tone: DrivoNoticeTone.warning,
                  icon: Icons.warning_amber_rounded,
                  title: 'Cảnh báo kiểm duyệt nội dung (BR-09)',
                  message: state.preCheckWarningVi!,
                ),
              ),
            if (imageModeration != null && imageModeration.blocked)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                child: DrivoTrustNoticeBanner(
                  key: const Key('chat_image_moderation_banner'),
                  tone: DrivoNoticeTone.danger,
                  icon: Icons.qr_code_scanner_outlined,
                  title: 'AI/OCR đã chặn ảnh vi phạm BR-09',
                  message: imageModeration.noticeVi ?? 'AI/OCR đã chặn ảnh chứa mã QR Zalo/ngân hàng hoặc số điện thoại trước khi phát.',
                ),
              ),
            if (state.statusBanner != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: DrivoCheckoutTokens.iceTintBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    state.statusBanner!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: DrivoCheckoutTokens.electricTealDark,
                    ),
                  ),
                ),
              ),
            SizedBox(
              height: 48,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                scrollDirection: Axis.horizontal,
                itemCount: prompts.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final prompt = prompts[index];
                  return ActionChip(
                    key: Key('chat_prompt_${prompt.code}'),
                    backgroundColor: _incomingBubbleBg,
                    side: const BorderSide(
                      color: DrivoCheckoutTokens.cardBorder,
                    ),
                    shape: const StadiumBorder(),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 0,
                    ),
                    labelStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: DrivoCheckoutTokens.deepNavy,
                    ),
                    avatar: const Icon(
                      Icons.bolt_rounded,
                      size: 15,
                      color: DrivoCheckoutTokens.electricTeal,
                    ),
                    label: Text(prompt.labelVi),
                    onPressed: () {
                      unawaited(
                        controller.sendTextMessage(
                          prompt.messageTemplateVi,
                          structuredPromptCode: prompt.code,
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            const Divider(
              height: 1,
              thickness: 1,
              color: DrivoCheckoutTokens.cardBorder,
            ),
            Expanded(
              child: ListView(
                key: const Key('chat_message_list'),
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                children: <Widget>[
                  if (activeOffer != null)
                    _wrapStructuredCard(
                      theme: theme,
                      child: OfferChatCard(
                        offer: activeOffer,
                        viewerRole: activeRole,
                        isBusy: offerState.isBusy,
                        onAcceptWithBiometric: widget.embeddedOffer == null
                            ? () => unawaited(
                                offerController.acceptOfferWithBiometric(),
                              )
                            : null,
                        onReject: widget.embeddedOffer == null
                            ? () => unawaited(offerController.rejectOffer())
                            : null,
                      ),
                    ),
                  if (activeMicroClaim != null)
                    _wrapStructuredCard(
                      theme: theme,
                      child: MicroClaimChatCard(
                        claimCase: activeMicroClaim,
                        viewerRole: activeRole,
                        isBusy: microClaimState.isBusy,
                        onConfirmStep1WithBiometric:
                            widget.embeddedMicroClaim == null
                            ? () => unawaited(
                                microClaimController
                                    .confirmStep1WithBiometric(),
                              )
                            : null,
                        onDeclineToStep2Hold72h:
                            widget.embeddedMicroClaim == null
                            ? () => unawaited(
                                microClaimController
                                    .declineToStep2Hold72hWithBiometric(),
                              )
                            : null,
                      ),
                    ),
                  for (final msg in state.messages)
                    _buildMessageBubble(context, msg, state),
                ],
              ),
            ),
            _buildComposerBar(context, key, state, controller),
          ],
        ),
      ),
    );
  }

  Widget _buildOutboxStatusBar(ChatUiState state, ChatController controller) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _composerFieldBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DrivoTripStatusPill(
                  label: state.isOfflineMode
                      ? 'Mất sóng · Outbox Drift'
                      : 'Trực tuyến · Đồng bộ tức thì',
                  tone: state.isOfflineMode
                      ? DrivoNoticeTone.warning
                      : DrivoNoticeTone.emerald,
                  icon: state.isOfflineMode
                      ? Icons.cloud_off_outlined
                      : Icons.cloud_done_outlined,
                ),
                const SizedBox(height: 3),
                Text(
                  'Outbox chờ: ${state.pendingOutboxCount} tin · Chặn: ${state.blockedMessageCount}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: DrivoCheckoutTokens.bodySlate,
                  ),
                ),
              ],
            ),
          ),
          if (state.pendingOutboxCount > 0)
            TextButton(
              key: const Key('chat_flush_outbox_button'),
              style: TextButton.styleFrom(
                foregroundColor: DrivoCheckoutTokens.electricTealDark,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: state.isFlushingOutbox
                  ? null
                  : () => unawaited(controller.flushOutbox()),
              child: const Text(
                'Đồng bộ',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          const SizedBox(width: 4),
          Switch(
            key: const Key('chat_offline_mode_switch'),
            value: state.isOfflineMode,
            activeThumbColor: DrivoCheckoutTokens.electricTeal,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onChanged: controller.toggleOfflineMode,
          ),
        ],
      ),
    );
  }

  Widget _wrapStructuredCard({
    required ThemeData theme,
    required Widget child,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Theme(
        data: theme.copyWith(
          cardTheme: CardThemeData(
            color: DrivoCheckoutTokens.surfaceWhite,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: DrivoCheckoutTokens.cardBorder),
            ),
          ),
        ),
        child: child,
      ),
    );
  }

  Widget _buildComposerBar(
    BuildContext context,
    ChatThreadKey key,
    ChatUiState state,
    ChatController controller,
  ) {
    final OutlineInputBorder pillBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: const BorderSide(
        color: DrivoCheckoutTokens.cardBorder,
        width: 1,
      ),
    );
    final OutlineInputBorder focusedPillBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: const BorderSide(
        color: DrivoCheckoutTokens.electricTeal,
        width: 1.5,
      ),
    );

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: DrivoCheckoutTokens.surfaceWhite,
        border: Border(
          top: BorderSide(color: DrivoCheckoutTokens.cardBorder, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: Row(
            children: <Widget>[
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: _incomingBubbleBg,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  key: const Key('chat_attach_image_button'),
                  tooltip: 'Đính kèm ảnh (Kiểm duyệt AI/OCR & QR)',
                  onPressed: state.isSending
                      ? null
                      : () => _showImageAttachmentModerationSheet(
                          context,
                          controller,
                        ),
                  icon: const Icon(
                    Icons.image_outlined,
                    size: 20,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('chat_message_input'),
                  controller: _inputCtrl,
                  onChanged: controller.inspectDraft,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Nhập tin nhắn (chặn SĐT & link MXH)...',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: DrivoCheckoutTokens.mutedGray,
                    ),
                    filled: true,
                    fillColor: _composerFieldBg,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    border: pillBorder,
                    enabledBorder: pillBorder,
                    focusedBorder: focusedPillBorder,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 44,
                height: 44,
                child: FilledButton(
                  key: const Key('chat_send_button'),
                  onPressed: state.isSending ? null : () => _send(key),
                  style: FilledButton.styleFrom(
                    backgroundColor: DrivoCheckoutTokens.electricTeal,
                    disabledBackgroundColor: DrivoCheckoutTokens.outlineBorder,
                    foregroundColor: DrivoCheckoutTokens.surfaceWhite,
                    shape: const CircleBorder(),
                    padding: EdgeInsets.zero,
                    elevation: 0,
                  ),
                  child: const Icon(Icons.send_rounded, size: 19),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageBubble(
    BuildContext context,
    ChatMessageEntity msg,
    ChatUiState state,
  ) {
    final isMine = msg.senderRole == state.activeRole;
    final isSystem = msg.senderRole == ChatParticipantRole.system;
    final isBlocked = msg.deliveryStatus == ChatDeliveryStatus.moderatedBlocked;
    final isQueued = msg.deliveryStatus == ChatDeliveryStatus.queuedOffline;
    final maxBubbleWidth = (MediaQuery.sizeOf(context).width * 0.78).clamp(
      220.0,
      320.0,
    );

    if (isSystem && !isBlocked) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: _incomingBubbleBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DrivoCheckoutTokens.cardBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.shield_outlined,
                  size: 16,
                  color: DrivoCheckoutTokens.electricTealDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  msg.body,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: DrivoCheckoutTokens.deepNavy,
                    height: 1.38,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final Color bubbleColor;
    final Color textColor;
    final Color metaColor;
    final Border? bubbleBorder;

    if (isBlocked) {
      bubbleColor = _moderationAmberBg;
      textColor = _moderationAmberText;
      metaColor = _moderationAmberText;
      bubbleBorder = Border.all(color: _moderationAmberBorder);
    } else if (isMine) {
      bubbleColor = DrivoCheckoutTokens.electricTeal;
      textColor = DrivoCheckoutTokens.surfaceWhite;
      metaColor = DrivoCheckoutTokens.surfaceWhite.withValues(alpha: 0.85);
      bubbleBorder = null;
    } else {
      bubbleColor = _incomingBubbleBg;
      textColor = DrivoCheckoutTokens.deepNavy;
      metaColor = DrivoCheckoutTokens.bodySlate;
      bubbleBorder = null;
    }

    final BorderRadius bubbleRadius = isMine
        ? const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(4),
          )
        : const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomRight: Radius.circular(18),
            bottomLeft: Radius.circular(4),
          );

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: maxBubbleWidth),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: bubbleRadius,
          border: bubbleBorder,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (isBlocked) ...<Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _moderationAmberBorder.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.gpp_maybe_outlined,
                      size: 13,
                      color: _moderationAmberText,
                    ),
                    SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Đã ẩn / chặn kiểm duyệt BR-09',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: _moderationAmberText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
            ],
            Text(
              msg.body,
              style: TextStyle(
                fontSize: 13.8,
                fontWeight: FontWeight.w500,
                color: textColor,
                height: 1.38,
              ),
            ),
            const SizedBox(height: 5),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  isBlocked
                      ? Icons.block_outlined
                      : isQueued
                      ? Icons.schedule_rounded
                      : Icons.done_all_rounded,
                  size: 13,
                  color: metaColor,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    msg.deliveryStatus.labelVi,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: metaColor,
                    ),
                  ),
                ),
              ],
            ),
            if (msg.moderationNoticeVi != null) ...<Widget>[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: _moderationAmberBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _moderationAmberBorder),
                ),
                child: Text(
                  msg.moderationNoticeVi!,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _moderationAmberText,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showImageAttachmentModerationSheet(
    BuildContext context,
    ChatController controller,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: DrivoCheckoutTokens.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: DrivoCheckoutTokens.outlineBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Kiểm duyệt ảnh AI/OCR & QR trước khi gửi (BR-09)',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: DrivoCheckoutTokens.deepNavy,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                key: const Key('chat_attach_clean_photo_option'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: const CircleAvatar(
                  backgroundColor: DrivoCheckoutTokens.emeraldBadgeBg,
                  foregroundColor: DrivoCheckoutTokens.emeraldDark,
                  child: Icon(Icons.directions_car_outlined, size: 20),
                ),
                title: const Text(
                  'Ảnh vị trí bãi đỗ xe (Hợp lệ)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  unawaited(
                    controller.sendImageAttachment(
                      fileName: 'parking_gate_landmark.jpg',
                      detectedOcrText: 'Cong B bai do xe Vincom',
                    ),
                  );
                },
              ),
              ListTile(
                key: const Key('chat_attach_zalo_qr_option'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: const CircleAvatar(
                  backgroundColor: DrivoCheckoutTokens.dangerSoftBg,
                  foregroundColor: DrivoCheckoutTokens.dangerRed,
                  child: Icon(Icons.qr_code_2_rounded, size: 20),
                ),
                title: const Text(
                  'Ảnh mã QR Zalo (Bị AI/OCR chặn)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  unawaited(
                    controller.sendImageAttachment(
                      fileName: 'zalo_qr_contact.png',
                      detectedQrPayload: 'https://zalo.me/0909123456',
                    ),
                  );
                },
              ),
              ListTile(
                key: const Key('chat_attach_bank_qr_option'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: const CircleAvatar(
                  backgroundColor: DrivoCheckoutTokens.dangerSoftBg,
                  foregroundColor: DrivoCheckoutTokens.dangerRed,
                  child: Icon(Icons.account_balance_outlined, size: 20),
                ),
                title: const Text(
                  'Ảnh mã QR chuyển khoản (Bị AI/OCR chặn)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  unawaited(
                    controller.sendImageAttachment(
                      fileName: 'vietqr_bank_transfer.png',
                      detectedQrPayload: '00020101021138570010A000000727',
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
