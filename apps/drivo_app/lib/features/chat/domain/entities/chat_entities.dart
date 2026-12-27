/// Vai trò gửi tin nhắn trong hội thoại chuyến đi (tách state theo `activeRole`).
enum ChatParticipantRole {
  renter,
  owner,
  system;

  String get labelVi => switch (this) {
    ChatParticipantRole.renter => 'Khách thuê',
    ChatParticipantRole.owner => 'Chủ xe',
    ChatParticipantRole.system => 'Hệ thống Drivo',
  };
}

/// Trạng thái gửi tin nhắn (hỗ trợ outbox offline `drift` và kiểm duyệt regex phía server).
enum ChatDeliveryStatus {
  queuedOffline,
  sending,
  sent,
  moderatedBlocked;

  String get labelVi => switch (this) {
    ChatDeliveryStatus.queuedOffline => 'Chờ mạng (Outbox offline)',
    ChatDeliveryStatus.sending => 'Đang gửi',
    ChatDeliveryStatus.sent => 'Đã gửi',
    ChatDeliveryStatus.moderatedBlocked => 'Bị chặn bởi kiểm duyệt máy chủ',
  };
}

/// Gợi ý câu hỏi nhanh có cấu trúc trước khi đặt cọc và trong chuyến (`BR-09`).
final class StructuredChatPrompt {
  const StructuredChatPrompt({
    required this.code,
    required this.labelVi,
    required this.messageTemplateVi,
    required this.availableBeforeDeposit,
  });

  final String code;
  final String labelVi;
  final String messageTemplateVi;
  final bool availableBeforeDeposit;

  static const List<StructuredChatPrompt> defaults = <StructuredChatPrompt>[
    StructuredChatPrompt(
      code: 'PICKUP_POINT',
      labelVi: 'Điểm nhận xe',
      messageTemplateVi: 'Xin hỏi điểm bàn giao xe thuận tiện ở khu vực nào (sau khi đặt cọc sẽ mở địa chỉ chi tiết)?',
      availableBeforeDeposit: true,
    ),
    StructuredChatPrompt(
      code: 'DELIVERY_TIME',
      labelVi: 'Giờ giao nhận',
      messageTemplateVi: 'Mình dự kiến nhận xe đúng giờ đặt, chủ xe có hỗ trợ giao xe tận nơi theo khung giờ này không?',
      availableBeforeDeposit: true,
    ),
    StructuredChatPrompt(
      code: 'VEHICLE_CONDITION',
      labelVi: 'Tình trạng xe',
      messageTemplateVi: 'Nhờ chủ xe xác nhận tình trạng lốp, điều hòa, mức nhiên liệu/%pin và giấy tờ bản sao công chứng trên xe.',
      availableBeforeDeposit: true,
    ),
    StructuredChatPrompt(
      code: 'ETC_AND_ACCESSORIES',
      labelVi: 'ETC & Phụ kiện',
      messageTemplateVi: 'Xe có sẵn thẻ thu phí không dừng VETC/ePass, camera hành trình hoặc ghế trẻ em không?',
      availableBeforeDeposit: true,
    ),
    StructuredChatPrompt(
      code: 'HANDOVER_ARRIVAL',
      labelVi: 'Đã tới điểm giao',
      messageTemplateVi: 'Mình đã đến khu vực bàn giao xe và sẵn sàng thực hiện kiểm tra 16+ điểm trên ứng dụng.',
      availableBeforeDeposit: false,
    ),
  ];
}

/// Phân loại kiểm duyệt AI/OCR cho ảnh đính kèm trong Chat (WS 4 — BR-09).
enum ChatImageModerationType {
  clean('CLEAN', 'Ảnh hợp lệ'),
  zaloQr('ZALO_QR', 'Mã QR Zalo / Liên kết ngoài sàn'),
  bankQr('BANK_QR', 'Mã QR chuyển khoản ngân hàng'),
  phoneNumberImage('PHONE_NUMBER_IMAGE', 'Ảnh chứa số điện thoại cá nhân');

  const ChatImageModerationType(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Kết quả kiểm duyệt AI/OCR cho tệp ảnh trước khi phát sang bên còn lại.
final class ChatImageModerationResult {
  const ChatImageModerationResult({
    required this.blocked,
    required this.detectedType,
    required this.attachmentFileName,
    this.noticeVi,
  });

  final bool blocked;
  final ChatImageModerationType detectedType;
  final String attachmentFileName;
  final String? noticeVi;
}

/// Một tin nhắn trong phòng chat chuyến đi.
final class ChatMessageEntity {
  const ChatMessageEntity({
    required this.messageId,
    required this.bookingId,
    required this.senderId,
    required this.senderRole,
    required this.body,
    required this.deliveryStatus,
    required this.createdAtUtc,
    this.structuredPromptCode,
    this.moderationNoticeVi,
    this.attachmentFileName,
    this.imageModerationType,
    this.embeddedOfferId,
    this.embeddedMicroClaimId,
  });

  final String messageId;
  final String bookingId;
  final String senderId;
  final ChatParticipantRole senderRole;
  final String body;
  final ChatDeliveryStatus deliveryStatus;
  final DateTime createdAtUtc;
  final String? structuredPromptCode;
  final String? moderationNoticeVi;
  final String? attachmentFileName;
  final ChatImageModerationType? imageModerationType;
  final String? embeddedOfferId;
  final String? embeddedMicroClaimId;

  ChatMessageEntity copyWith({
    ChatDeliveryStatus? deliveryStatus,
    String? moderationNoticeVi,
    String? attachmentFileName,
    ChatImageModerationType? imageModerationType,
    String? embeddedOfferId,
    String? embeddedMicroClaimId,
  }) {
    return ChatMessageEntity(
      messageId: messageId,
      bookingId: bookingId,
      senderId: senderId,
      senderRole: senderRole,
      body: body,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
      createdAtUtc: createdAtUtc,
      structuredPromptCode: structuredPromptCode,
      moderationNoticeVi: moderationNoticeVi ?? this.moderationNoticeVi,
      attachmentFileName: attachmentFileName ?? this.attachmentFileName,
      imageModerationType: imageModerationType ?? this.imageModerationType,
      embeddedOfferId: embeddedOfferId ?? this.embeddedOfferId,
      embeddedMicroClaimId: embeddedMicroClaimId ?? this.embeddedMicroClaimId,
    );
  }
}

/// Phiên gọi điện qua tổng đài số ảo / gọi trong ứng dụng (`BR-09`).
///
/// Bất biến: Số điện thoại thật KHÔNG bao giờ tự hiển thị kể cả sau khi thanh toán.
final class VirtualCallSessionEntity {
  const VirtualCallSessionEntity({
    required this.sessionId,
    required this.bookingId,
    required this.virtualHotlineNumber,
    required this.extensionPin,
    required this.expiresAtUtc,
    required this.calleeDisplayName,
    this.realPhoneHidden = true,
  });

  final String sessionId;
  final String bookingId;
  final String virtualHotlineNumber;
  final String extensionPin;
  final DateTime expiresAtUtc;
  final String calleeDisplayName;

  /// Bất biến `BR-09`: Số điện thoại thật luôn được che.
  final bool realPhoneHidden;
}

/// Kết quả kiểm tra sớm phía client (server regex vẫn là nguồn quyết định chính thức).
final class ChatPreCheckResult {
  const ChatPreCheckResult({
    required this.mayTriggerServerModeration,
    this.reasonCode,
    this.warningMessageVi,
  });

  final bool mayTriggerServerModeration;
  final String? reasonCode;
  final String? warningMessageVi;
}
