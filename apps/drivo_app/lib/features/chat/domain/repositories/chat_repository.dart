import 'package:drivo_core/drivo_core.dart';

import '../entities/chat_entities.dart';

/// Hợp đồng truy xuất hội thoại, hàng đợi outbox offline và phiên gọi số ảo (`BR-09`).
abstract interface class ChatRepository {
  Future<Result<List<ChatMessageEntity>>> loadMessages({
    required String bookingId,
    required ChatParticipantRole activeRole,
  });

  Future<Result<ChatMessageEntity>> sendMessage({
    required String bookingId,
    required String senderId,
    required ChatParticipantRole senderRole,
    required String body,
    required bool isOfflineMode,
    String? structuredPromptCode,
  });

  Future<Result<int>> flushOfflineOutbox({
    required String bookingId,
    required ChatParticipantRole activeRole,
  });

  Future<Result<VirtualCallSessionEntity>> requestVirtualCallSession({
    required String bookingId,
    required ChatParticipantRole callerRole,
  });

  /// WS 4: Kiểm duyệt AI/OCR & QR cho ảnh đính kèm trước khi gửi.
  Future<Result<ChatMessageEntity>> sendImageAttachment({
    required String bookingId,
    required String senderId,
    required ChatParticipantRole senderRole,
    required String fileName,
    required bool isOfflineMode,
    String? detectedQrPayload,
    String? detectedOcrText,
  });
}
