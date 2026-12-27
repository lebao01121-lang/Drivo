import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import '../../../core/storage/handover_store_provider.dart';
import '../../../shared/domain/session_state.dart';
import '../data/repositories/chat_repository_impl.dart';
import '../domain/entities/chat_entities.dart';
import '../domain/repositories/chat_repository.dart';
import '../domain/usecases/chat_content_precheck.dart';

/// Khóa cô lập hội thoại Chat theo `(bookingId, activeRole)` chống rò rỉ ngữ cảnh 2 vai trò.
typedef ChatThreadKey = ({String bookingId, UserRole activeRole});

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepositoryImpl(
    apiClient: ref.watch(drivoApiClientProvider),
    outboxStore: ref.watch(chatOutboxStoreProvider),
    readSystemConfig: () => ref.read(systemConfigProvider),
  );
});

@immutable
final class ChatUiState {
  const ChatUiState({
    required this.bookingId,
    required this.activeRole,
    required this.messages,
    required this.isOfflineMode,
    this.preCheckWarningVi,
    this.imageModerationFeedback,
    this.virtualCallSession,
    this.isLoading = false,
    this.isSending = false,
    this.isFlushingOutbox = false,
    this.isRequestingCall = false,
    this.errorMessage,
    this.statusBanner,
  });

  final String bookingId;
  final ChatParticipantRole activeRole;
  final List<ChatMessageEntity> messages;
  final bool isOfflineMode;
  final String? preCheckWarningVi;
  final ChatImageModerationResult? imageModerationFeedback;
  final VirtualCallSessionEntity? virtualCallSession;
  final bool isLoading;
  final bool isSending;
  final bool isFlushingOutbox;
  final bool isRequestingCall;
  final String? errorMessage;
  final String? statusBanner;

  int get pendingOutboxCount => messages
      .where((m) => m.deliveryStatus == ChatDeliveryStatus.queuedOffline)
      .length;

  int get blockedMessageCount => messages
      .where((m) => m.deliveryStatus == ChatDeliveryStatus.moderatedBlocked)
      .length;

  ChatUiState copyWith({
    List<ChatMessageEntity>? messages,
    bool? isOfflineMode,
    String? preCheckWarningVi,
    bool clearPreCheck = false,
    ChatImageModerationResult? imageModerationFeedback,
    bool clearImageModerationFeedback = false,
    VirtualCallSessionEntity? virtualCallSession,
    bool? isLoading,
    bool? isSending,
    bool? isFlushingOutbox,
    bool? isRequestingCall,
    String? errorMessage,
    bool clearError = false,
    String? statusBanner,
  }) {
    return ChatUiState(
      bookingId: bookingId,
      activeRole: activeRole,
      messages: messages ?? this.messages,
      isOfflineMode: isOfflineMode ?? this.isOfflineMode,
      preCheckWarningVi: clearPreCheck
          ? null
          : (preCheckWarningVi ?? this.preCheckWarningVi),
      imageModerationFeedback: clearImageModerationFeedback
          ? null
          : (imageModerationFeedback ?? this.imageModerationFeedback),
      virtualCallSession: virtualCallSession ?? this.virtualCallSession,
      isLoading: isLoading ?? this.isLoading,
      isSending: isSending ?? this.isSending,
      isFlushingOutbox: isFlushingOutbox ?? this.isFlushingOutbox,
      isRequestingCall: isRequestingCall ?? this.isRequestingCall,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      statusBanner: statusBanner ?? this.statusBanner,
    );
  }
}

/// Điều phối Chat có cấu trúc, `drift` outbox offline, cảnh báo regex & Gọi số ảo (`BR-09`).
final class ChatController extends Notifier<ChatUiState> {
  ChatController(this.arg);

  final ChatThreadKey arg;
  final ChatContentPreCheck _preCheck = const ChatContentPreCheck();

  @override
  ChatUiState build() {
    final role = arg.activeRole == UserRole.owner
        ? ChatParticipantRole.owner
        : ChatParticipantRole.renter;
    return ChatUiState(
      bookingId: arg.bookingId,
      activeRole: role,
      messages: const <ChatMessageEntity>[],
      isOfflineMode: false,
    );
  }

  Future<void> loadThread() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final repo = ref.read(chatRepositoryProvider);
    final res = await repo.loadMessages(
      bookingId: state.bookingId,
      activeRole: state.activeRole,
    );
    res.when(
      success: (items) {
        state = state.copyWith(
          messages: items,
          isLoading: false,
          clearError: true,
        );
      },
      failure: (err) {
        state = state.copyWith(isLoading: false, errorMessage: err.message);
      },
    );
  }

  void inspectDraft(String text) {
    final result = _preCheck.inspect(text);
    state = state.copyWith(
      preCheckWarningVi: result.warningMessageVi,
      clearPreCheck: !result.mayTriggerServerModeration,
    );
  }

  void toggleOfflineMode(bool offline) {
    state = state.copyWith(
      isOfflineMode: offline,
      statusBanner: offline
          ? 'Đang ở chế độ mất sóng — tin nhắn mới sẽ lưu vào hàng đợi Drift outbox.'
          : 'Đã kết nối lại mạng — sẵn sàng đồng bộ hàng đợi outbox.',
    );
  }

  Future<bool> sendTextMessage(
    String body, {
    String? structuredPromptCode,
  }) async {
    state = state.copyWith(isSending: true, clearError: true);
    final repo = ref.read(chatRepositoryProvider);
    final session = ref.read(sessionProvider);
    final res = await repo.sendMessage(
      bookingId: state.bookingId,
      senderId: session.userId ?? 'user_${state.activeRole.name}',
      senderRole: state.activeRole,
      body: body,
      isOfflineMode: state.isOfflineMode,
      structuredPromptCode: structuredPromptCode,
    );
    return res.when(
      success: (sent) {
        final nextList = List<ChatMessageEntity>.unmodifiable(
          <ChatMessageEntity>[...state.messages, sent],
        );
        state = state.copyWith(
          messages: nextList,
          isSending: false,
          clearPreCheck: true,
          clearError: true,
          statusBanner: switch (sent.deliveryStatus) {
            ChatDeliveryStatus.queuedOffline =>
              'Tin nhắn đã lưu vào Drift outbox và sẽ tự gửi khi có mạng.',
            ChatDeliveryStatus.moderatedBlocked => sent.moderationNoticeVi ?? 'Tin nhắn đã bị máy chủ chặn do chứa SĐT hoặc liên kết ngoài sàn.',
            _ => 'Đã gửi tin nhắn an toàn qua máy chủ kiểm duyệt.',
          },
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isSending: false, errorMessage: err.message);
        return false;
      },
    );
  }

  Future<int> flushOutbox() async {
    state = state.copyWith(isFlushingOutbox: true, clearError: true);
    final repo = ref.read(chatRepositoryProvider);
    final res = await repo.flushOfflineOutbox(
      bookingId: state.bookingId,
      activeRole: state.activeRole,
    );
    return res.when(
      success: (count) async {
        await loadThread();
        state = state.copyWith(
          isFlushingOutbox: false,
          isOfflineMode: false,
          statusBanner:
              'Đã đồng bộ $count tin nhắn từ Drift outbox lên máy chủ.',
        );
        return count;
      },
      failure: (err) {
        state = state.copyWith(
          isFlushingOutbox: false,
          errorMessage: err.message,
        );
        return 0;
      },
    );
  }

  Future<bool> requestVirtualCall() async {
    state = state.copyWith(isRequestingCall: true, clearError: true);
    final repo = ref.read(chatRepositoryProvider);
    final res = await repo.requestVirtualCallSession(
      bookingId: state.bookingId,
      callerRole: state.activeRole,
    );
    return res.when(
      success: (callSession) {
        state = state.copyWith(
          virtualCallSession: callSession,
          isRequestingCall: false,
          clearError: true,
          statusBanner:
              'Đã cấp số tổng đài ảo ${callSession.virtualHotlineNumber} (nhánh ${callSession.extensionPin}) — SĐT thật luôn được bảo mật.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(
          isRequestingCall: false,
          errorMessage: err.message,
        );
        return false;
      },
    );
  }

  /// WS 4: Kiểm duyệt AI/OCR ảnh đính kèm (chặn QR Zalo, QR ngân hàng & ảnh chứa SĐT trước khi phát).
  Future<bool> sendImageAttachment({
    required String fileName,
    String? detectedQrPayload,
    String? detectedOcrText,
  }) async {
    state = state.copyWith(isSending: true, clearError: true);
    final repo = ref.read(chatRepositoryProvider);
    final session = ref.read(sessionProvider);
    final res = await repo.sendImageAttachment(
      bookingId: state.bookingId,
      senderId: session.userId ?? 'user_${state.activeRole.name}',
      senderRole: state.activeRole,
      fileName: fileName,
      isOfflineMode: state.isOfflineMode,
      detectedQrPayload: detectedQrPayload,
      detectedOcrText: detectedOcrText,
    );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (sent) {
        final blocked =
            sent.deliveryStatus == ChatDeliveryStatus.moderatedBlocked;
        final feedback = ChatImageModerationResult(
          blocked: blocked,
          detectedType:
              sent.imageModerationType ?? ChatImageModerationType.clean,
          attachmentFileName: fileName,
          noticeVi: sent.moderationNoticeVi,
        );
        state = state.copyWith(
          messages: List<ChatMessageEntity>.unmodifiable(<ChatMessageEntity>[
            ...state.messages,
            sent,
          ]),
          imageModerationFeedback: feedback,
          isSending: false,
          clearError: true,
          statusBanner: blocked
              ? (sent.moderationNoticeVi ??
                    'Ảnh đính kèm đã bị chặn bởi kiểm duyệt AI/OCR trước khi phát.')
              : 'Đã kiểm duyệt AI/OCR & gửi ảnh đính kèm an toàn.',
        );
        return !blocked;
      },
      failure: (err) {
        state = state.copyWith(isSending: false, errorMessage: err.message);
        return false;
      },
    );
  }
}

final chatControllerProvider = NotifierProvider.autoDispose
    .family<ChatController, ChatUiState, ChatThreadKey>(ChatController.new);
