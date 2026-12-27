import '../entities/chat_entities.dart';

/// Kiểm tra sớm tin nhắn phía client để cảnh báo người dùng trước khi gửi (`BR-09`).
///
/// Lưu ý kiến trúc: Kiểm duyệt thực sự luôn được thực thi bằng regex ở Backend
/// trước khi phát tin nhắn; lớp client chỉ giúp cảnh báo sớm để tránh bị chặn.
final class ChatContentPreCheck {
  const ChatContentPreCheck();

  static final RegExp _phoneDigitPattern = RegExp(
    r'(?:\+?84|0)[\s\.\-_]*(?:[35789])(?:[\s\.\-_]*\d){8}',
    caseSensitive: false,
  );

  static final RegExp _spacedDigitSequence = RegExp(r'(?:\d[\s\.\-_]*){9,11}');

  static final RegExp _socialLinkPattern = RegExp(
    r'(?:zalo\.me|fb\.com|facebook\.com|m\.me|t\.me|telegram|whatsapp|viber|instagram\.com)',
    caseSensitive: false,
  );

  static final RegExp _spelledOutPhonePattern = RegExp(
    r'(?:không|khong|ko|o)\s+(?:chín|chin|tám|tam|bảy|bay|năm|nam|ba)\s+(?:một|mot|hai|ba|bốn|bon|năm|nam|sáu|sau|bảy|bay|tám|tam|chín|chin|không|khong|\d)',
    caseSensitive: false,
  );

  /// Nhận diện chuỗi chữ số tiếng Việt viết lách (VD: "chín tám bảy sáu năm" hoặc trộn chữ-số "o9o 123 4567").
  static final RegExp _vnDigitWordToken = RegExp(
    r'\b(?:không|khong|linh|một|mot|hai|ba|bốn|bon|tư|tu|năm|nam|lăm|lam|sáu|sau|bảy|bay|tám|tam|chín|chin)\b',
    caseSensitive: false,
  );

  static final RegExp _leetObfuscatedPhonePattern = RegExp(
    r'(?:[0oO])[\s\.\-_]*(?:[35789])(?:[\s\.\-_]*[\doOlI]){8}',
  );

  static final RegExp _obfuscatedSocialPattern = RegExp(
    r'(?:z[\s\.\-_@*]*a[\s\.\-_@*]*l[\s\.\-_@*]*o|z@lo|add\s+zl|kết\s*bạn\s+zl|f[\s\.\-_@*]*b\b|tele\s*gram|nhắn\s+riêng\s+ngoài)',
    caseSensitive: false,
  );

  static final RegExp _zaloQrPattern = RegExp(
    r'(?:zalo\.me|zaloapp|qr[\s_\-]*zalo|zalo[\s_\-]*qr)',
    caseSensitive: false,
  );

  static final RegExp _bankQrPattern = RegExp(
    r'(?:00020101|vietqr|napas|bank[\s_\-]*qr|qr[\s_\-]*bank|qr[\s_\-]*ngan[\s_\-]*hang|stk[\s:=]*\d{6,})',
    caseSensitive: false,
  );

  ChatPreCheckResult inspect(String rawText) {
    final text = rawText.trim();
    if (text.isEmpty) {
      return const ChatPreCheckResult(mayTriggerServerModeration: false);
    }

    if (_phoneDigitPattern.hasMatch(text) ||
        _spacedDigitSequence.hasMatch(text)) {
      return const ChatPreCheckResult(
        mayTriggerServerModeration: true,
        reasonCode: 'MODERATION_PHONE_DETECTED',
        warningMessageVi: 'Hệ thống kiểm duyệt máy chủ chặn chia sẻ số điện thoại cá nhân. Vui lòng dùng Chat trong ứng dụng hoặc Gọi qua số ảo.',
      );
    }

    final vnDigitWordHits = _vnDigitWordToken.allMatches(text).length;
    if (_spelledOutPhonePattern.hasMatch(text) ||
        _leetObfuscatedPhonePattern.hasMatch(text) ||
        vnDigitWordHits >= 4) {
      return const ChatPreCheckResult(
        mayTriggerServerModeration: true,
        reasonCode: 'MODERATION_OBFUSCATED_PHONE_WORD',
        warningMessageVi: 'Phát hiện cách viết lách số điện thoại bằng chữ hoặc ký tự thay thế (VD: o9o, không chín...). Kiểm duyệt AI/Regex máy chủ sẽ chặn để bảo vệ hợp đồng & bảo hiểm.',
      );
    }

    if (_socialLinkPattern.hasMatch(text) ||
        _obfuscatedSocialPattern.hasMatch(text)) {
      return const ChatPreCheckResult(
        mayTriggerServerModeration: true,
        reasonCode: 'MODERATION_SOCIAL_LINK_DETECTED',
        warningMessageVi: 'Hệ thống kiểm duyệt máy chủ chặn liên kết hoặc tài khoản mạng xã hội ngoài sàn (Zalo, Facebook, Telegram...) để bảo vệ quyền lợi bảo hiểm và cọc.',
      );
    }

    return const ChatPreCheckResult(mayTriggerServerModeration: false);
  }

  /// Kiểm duyệt AI/OCR & nhận diện QR cho ảnh đính kèm trước khi phát (WS 4 — BR-09).
  ChatImageModerationResult inspectImageAttachment({
    required String fileName,
    String? detectedQrPayload,
    String? detectedOcrText,
  }) {
    final combined = <String>[
      fileName,
      ?detectedQrPayload,
      ?detectedOcrText,
    ].join(' ');

    if (_zaloQrPattern.hasMatch(combined)) {
      return ChatImageModerationResult(
        blocked: true,
        detectedType: ChatImageModerationType.zaloQr,
        attachmentFileName: fileName,
        noticeVi:
            'AI/OCR đã chặn ảnh "$fileName" trước khi gửi: phát hiện mã QR Zalo / liên hệ ngoài sàn (BR-09).',
      );
    }

    if (_bankQrPattern.hasMatch(combined)) {
      return ChatImageModerationResult(
        blocked: true,
        detectedType: ChatImageModerationType.bankQr,
        attachmentFileName: fileName,
        noticeVi:
            'AI/OCR đã chặn ảnh "$fileName" trước khi gửi: phát hiện mã QR chuyển khoản / STK ngoài luồng thanh toán TGTT.',
      );
    }

    if (detectedOcrText != null &&
        inspect(detectedOcrText).mayTriggerServerModeration) {
      return ChatImageModerationResult(
        blocked: true,
        detectedType: ChatImageModerationType.phoneNumberImage,
        attachmentFileName: fileName,
        noticeVi:
            'AI/OCR đã chặn ảnh "$fileName" trước khi gửi: phát hiện số điện thoại hoặc liên kết ngoài sàn trong ảnh.',
      );
    }

    return ChatImageModerationResult(
      blocked: false,
      detectedType: ChatImageModerationType.clean,
      attachmentFileName: fileName,
    );
  }
}
