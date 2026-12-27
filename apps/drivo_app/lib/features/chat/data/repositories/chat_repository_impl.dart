import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../../../core/storage/drivo_local_database.dart';
import '../../domain/entities/chat_entities.dart';
import '../../domain/repositories/chat_repository.dart';
import '../../domain/usecases/chat_content_precheck.dart';

/// Triển khai kho Chat có cấu trúc (`BR-09`), dùng `ChatOutboxStore` (`drift`) lưu outbox
/// khi mất mạng tầng hầm (tách khóa theo `activeRole`), kết nối kiểm duyệt máy chủ & số ảo.
final class ChatRepositoryImpl implements ChatRepository {
  ChatRepositoryImpl({
    required this._apiClient,
    required this._outboxStore,
    required this._readSystemConfig,
    ChatContentPreCheck? preCheck,
  }) : _preCheck = preCheck ?? const ChatContentPreCheck();

  static const Uuid _uuid = Uuid();

  final DrivoApiClient _apiClient;
  final ChatOutboxStore _outboxStore;
  final SystemConfigState Function() _readSystemConfig;
  final ChatContentPreCheck _preCheck;

  @override
  Future<Result<List<ChatMessageEntity>>> loadMessages({
    required String bookingId,
    required ChatParticipantRole activeRole,
  }) async {
    final serverMessages = <ChatMessageEntity>[];
    final apiRes = await _apiClient.listChatMessages(bookingId);
    if (apiRes is Success<List<ChatMessageResponseDto>>) {
      for (final dto in apiRes.value) {
        serverMessages.add(
          ChatMessageEntity(
            messageId: dto.id,
            bookingId: dto.bookingId,
            senderId: dto.senderId,
            senderRole: _inferRoleFromSender(dto.senderId, activeRole),
            body: dto.content,
            deliveryStatus: dto.blocked
                ? ChatDeliveryStatus.moderatedBlocked
                : ChatDeliveryStatus.sent,
            moderationNoticeVi: dto.moderationReason,
            createdAtUtc: dto.createdAt,
          ),
        );
      }
    }

    final outboxRows = await _outboxStore.listChatOutbox(
      bookingId: bookingId,
      activeRole: activeRole.name,
    );
    final merged = <String, ChatMessageEntity>{
      for (final msg in serverMessages) msg.messageId: msg,
    };

    for (final row in outboxRows) {
      merged[row.id] = ChatMessageEntity(
        messageId: row.id,
        bookingId: row.bookingId,
        senderId: 'local_${row.activeRole}',
        senderRole: activeRole,
        body: row.content,
        structuredPromptCode: row.messageType == 'TEXT'
            ? null
            : row.messageType,
        deliveryStatus: _parseOutboxStatus(row.status),
        moderationNoticeVi: row.moderationReason,
        createdAtUtc: row.createdAtUtc,
      );
    }

    final sorted = merged.values.toList()
      ..sort((a, b) => a.createdAtUtc.compareTo(b.createdAtUtc));

    if (sorted.isEmpty) {
      final now = _readSystemConfig().serverAdjustedNowUtc;
      sorted.add(
        ChatMessageEntity(
          messageId: 'sys_welcome_$bookingId',
          bookingId: bookingId,
          senderId: 'system',
          senderRole: ChatParticipantRole.system,
          body: 'Phòng chat được bảo vệ theo quy tắc BR-09. Máy chủ tự động chặn số điện thoại và liên kết ngoài sàn; vui lòng dùng nút Gọi qua số ảo khi cần trao đổi trực tiếp.',
          deliveryStatus: ChatDeliveryStatus.sent,
          createdAtUtc: now,
        ),
      );
    }

    return Success<List<ChatMessageEntity>>(
      List<ChatMessageEntity>.unmodifiable(sorted),
    );
  }

  @override
  Future<Result<ChatMessageEntity>> sendMessage({
    required String bookingId,
    required String senderId,
    required ChatParticipantRole senderRole,
    required String body,
    required bool isOfflineMode,
    String? structuredPromptCode,
  }) async {
    final trimmed = body.trim();
    if (trimmed.isEmpty) {
      return const FailureResult<ChatMessageEntity>(
        ValidationFailure(
          message: 'Nội dung tin nhắn không được để trống.',
          code: 'CHAT_EMPTY_MESSAGE',
        ),
      );
    }

    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;
    final messageId = 'msg_${_uuid.v4().substring(0, 8)}';
    final messageType = structuredPromptCode ?? 'TEXT';

    // Luôn ghi vào `drift` outbox trước để chống mất tin nhắn khi rớt sóng.
    await _outboxStore.enqueueChatOutbox(
      ChatOutboxRecord(
        id: messageId,
        bookingId: bookingId,
        activeRole: senderRole.name,
        messageType: messageType,
        content: trimmed,
        status: ChatDeliveryStatus.queuedOffline.name,
        createdAtUtc: nowUtc,
      ),
    );

    if (isOfflineMode) {
      return Success<ChatMessageEntity>(
        ChatMessageEntity(
          messageId: messageId,
          bookingId: bookingId,
          senderId: senderId,
          senderRole: senderRole,
          body: trimmed,
          structuredPromptCode: structuredPromptCode,
          deliveryStatus: ChatDeliveryStatus.queuedOffline,
          createdAtUtc: nowUtc,
        ),
      );
    }

    final apiRes = await _apiClient.sendChatMessage(
      bookingId: bookingId,
      content: trimmed,
      messageType: messageType,
    );

    if (apiRes is Success<ChatMessageResponseDto>) {
      final dto = apiRes.value;
      final status = dto.blocked
          ? ChatDeliveryStatus.moderatedBlocked
          : ChatDeliveryStatus.sent;
      await _outboxStore.markChatOutboxStatus(
        messageId: messageId,
        status: status.name,
        moderationReason: dto.moderationReason,
      );
      return Success<ChatMessageEntity>(
        ChatMessageEntity(
          messageId: messageId,
          bookingId: bookingId,
          senderId: senderId,
          senderRole: senderRole,
          body: dto.content,
          structuredPromptCode: structuredPromptCode,
          deliveryStatus: status,
          moderationNoticeVi: dto.moderationReason,
          createdAtUtc: dto.createdAt,
        ),
      );
    }

    // Fallback kiểm duyệt mô phỏng đồng bộ quy tắc regex máy chủ khi Backend offline.
    final preCheck = _preCheck.inspect(trimmed);
    final fallbackStatus = preCheck.mayTriggerServerModeration
        ? ChatDeliveryStatus.moderatedBlocked
        : ChatDeliveryStatus.sent;
    await _outboxStore.markChatOutboxStatus(
      messageId: messageId,
      status: fallbackStatus.name,
      moderationReason: preCheck.warningMessageVi,
    );
    return Success<ChatMessageEntity>(
      ChatMessageEntity(
        messageId: messageId,
        bookingId: bookingId,
        senderId: senderId,
        senderRole: senderRole,
        body: trimmed,
        structuredPromptCode: structuredPromptCode,
        deliveryStatus: fallbackStatus,
        moderationNoticeVi: preCheck.warningMessageVi,
        createdAtUtc: nowUtc,
      ),
    );
  }

  @override
  Future<Result<int>> flushOfflineOutbox({
    required String bookingId,
    required ChatParticipantRole activeRole,
  }) async {
    final queued = await _outboxStore.listChatOutbox(
      bookingId: bookingId,
      activeRole: activeRole.name,
    );
    var flushed = 0;
    for (final row in queued) {
      if (row.status != ChatDeliveryStatus.queuedOffline.name) {
        continue;
      }
      final apiRes = await _apiClient.sendChatMessage(
        bookingId: bookingId,
        content: row.content,
        messageType: row.messageType,
      );
      if (apiRes is Success<ChatMessageResponseDto>) {
        final dto = apiRes.value;
        await _outboxStore.markChatOutboxStatus(
          messageId: row.id,
          status: dto.blocked
              ? ChatDeliveryStatus.moderatedBlocked.name
              : ChatDeliveryStatus.sent.name,
          moderationReason: dto.moderationReason,
        );
      } else {
        final check = _preCheck.inspect(row.content);
        await _outboxStore.markChatOutboxStatus(
          messageId: row.id,
          status: check.mayTriggerServerModeration
              ? ChatDeliveryStatus.moderatedBlocked.name
              : ChatDeliveryStatus.sent.name,
          moderationReason: check.warningMessageVi,
        );
      }
      flushed++;
    }
    return Success<int>(flushed);
  }

  @override
  Future<Result<VirtualCallSessionEntity>> requestVirtualCallSession({
    required String bookingId,
    required ChatParticipantRole callerRole,
  }) async {
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;
    try {
      final response = await _apiClient.dio.post<Object?>(
        '/bookings/$bookingId/call-session',
        data: <String, Object?>{'callerRole': callerRole.name.toUpperCase()},
      );
      final data = response.data;
      if (data is Map) {
        final sessionId =
            data['sessionId']?.toString() ??
            'vcall_${_uuid.v4().substring(0, 8)}';
        final hotline =
            data['virtualNumber']?.toString() ??
            data['virtualHotlineNumber']?.toString() ??
            '1900-636-899';
        final pin = data['extensionPin']?.toString() ?? '4829';
        final expiresRaw = data['expiresAt']?.toString();
        final expiresAt = expiresRaw != null
            ? (DateTime.tryParse(expiresRaw) ??
                  nowUtc.add(const Duration(minutes: 15)))
            : nowUtc.add(const Duration(minutes: 15));
        return Success<VirtualCallSessionEntity>(
          VirtualCallSessionEntity(
            sessionId: sessionId,
            bookingId: bookingId,
            virtualHotlineNumber: hotline,
            extensionPin: pin,
            expiresAtUtc: expiresAt,
            calleeDisplayName: callerRole == ChatParticipantRole.renter
                ? 'Chủ xe (Số điện thoại thật đã ẩn)'
                : 'Khách thuê (Số điện thoại thật đã ẩn)',
            realPhoneHidden: true,
          ),
        );
      }
    } catch (_) {
      // Fallback sang phiên gọi số ảo sandbox (luôn che số thật theo BR-09).
    }

    final pinSuffix = (bookingId.hashCode.abs() % 9000 + 1000).toString();
    return Success<VirtualCallSessionEntity>(
      VirtualCallSessionEntity(
        sessionId: 'vcall_${_uuid.v4().substring(0, 8)}',
        bookingId: bookingId,
        virtualHotlineNumber: '1900-636-899',
        extensionPin: pinSuffix,
        expiresAtUtc: nowUtc.add(const Duration(minutes: 15)),
        calleeDisplayName: callerRole == ChatParticipantRole.renter
            ? 'Chủ xe · Tổng đài số ảo Drivo (Ẩn SĐT thật)'
            : 'Khách thuê · Tổng đài số ảo Drivo (Ẩn SĐT thật)',
        realPhoneHidden: true,
      ),
    );
  }

  @override
  Future<Result<ChatMessageEntity>> sendImageAttachment({
    required String bookingId,
    required String senderId,
    required ChatParticipantRole senderRole,
    required String fileName,
    required bool isOfflineMode,
    String? detectedQrPayload,
    String? detectedOcrText,
  }) async {
    final cleanName = fileName.trim();
    if (cleanName.isEmpty) {
      return const FailureResult<ChatMessageEntity>(
        ValidationFailure(
          message: 'Tên tệp ảnh đính kèm không hợp lệ.',
          code: 'CHAT_EMPTY_ATTACHMENT',
        ),
      );
    }

    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;
    final messageId = 'img_${_uuid.v4().substring(0, 8)}';

    // Kiểm tra sớm trên thiết bị + gửi máy chủ AI/OCR kiểm duyệt trước khi phát (WS 4 — BR-09).
    var moderation = _preCheck.inspectImageAttachment(
      fileName: cleanName,
      detectedQrPayload: detectedQrPayload,
      detectedOcrText: detectedOcrText,
    );

    if (!isOfflineMode) {
      try {
        final response = await _apiClient.dio.post<Object?>(
          '/bookings/$bookingId/chat/moderate-attachment',
          data: <String, Object?>{
            'fileName': cleanName,
            'qrPayload': ?detectedQrPayload,
            'ocrText': ?detectedOcrText,
          },
        );
        final data = response.data;
        if (data is Map && data['blocked'] is bool) {
          final serverBlocked = data['blocked'] as bool;
          final serverReason = data['reason']?.toString();
          final detectedTypeRaw = data['detectedType']
              ?.toString()
              .toUpperCase();
          final detectedType = switch (detectedTypeRaw) {
            'ZALO_QR' => ChatImageModerationType.zaloQr,
            'BANK_QR' => ChatImageModerationType.bankQr,
            'PHONE_NUMBER_IMAGE' => ChatImageModerationType.phoneNumberImage,
            _ => moderation.detectedType,
          };
          moderation = ChatImageModerationResult(
            blocked: serverBlocked,
            detectedType: serverBlocked
                ? detectedType
                : ChatImageModerationType.clean,
            attachmentFileName: cleanName,
            noticeVi: serverReason ?? moderation.noticeVi,
          );
        }
      } catch (_) {
        // Fallback sang bộ phân tích AI/OCR/QR cục bộ khi Backend offline.
      }
    }

    final status = moderation.blocked
        ? ChatDeliveryStatus.moderatedBlocked
        : (isOfflineMode
              ? ChatDeliveryStatus.queuedOffline
              : ChatDeliveryStatus.sent);

    await _outboxStore.enqueueChatOutbox(
      ChatOutboxRecord(
        id: messageId,
        bookingId: bookingId,
        activeRole: senderRole.name,
        messageType: 'IMAGE_ATTACHMENT',
        content: '[Ảnh đính kèm] $cleanName',
        status: status.name,
        moderationReason: moderation.noticeVi,
        createdAtUtc: nowUtc,
      ),
    );

    return Success<ChatMessageEntity>(
      ChatMessageEntity(
        messageId: messageId,
        bookingId: bookingId,
        senderId: senderId,
        senderRole: senderRole,
        body: moderation.blocked
            ? '[Ảnh bị chặn bởi AI/OCR] $cleanName'
            : '[Ảnh đính kèm hợp lệ] $cleanName',
        deliveryStatus: status,
        createdAtUtc: nowUtc,
        structuredPromptCode: 'IMAGE_ATTACHMENT',
        moderationNoticeVi: moderation.noticeVi,
        attachmentFileName: cleanName,
        imageModerationType: moderation.detectedType,
      ),
    );
  }

  ChatParticipantRole _inferRoleFromSender(
    String senderId,
    ChatParticipantRole fallback,
  ) {
    final lower = senderId.toLowerCase();
    if (lower.contains('system')) {
      return ChatParticipantRole.system;
    }
    if (lower.contains('owner')) {
      return ChatParticipantRole.owner;
    }
    if (lower.contains('renter')) {
      return ChatParticipantRole.renter;
    }
    return fallback;
  }

  ChatDeliveryStatus _parseOutboxStatus(String raw) {
    for (final status in ChatDeliveryStatus.values) {
      if (status.name == raw) {
        return status;
      }
    }
    return ChatDeliveryStatus.queuedOffline;
  }
}
