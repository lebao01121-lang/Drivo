/// Tiện ích che dữ liệu cá nhân nhạy cảm (CCCD, SĐT, biển số, token) trước khi ghi log/analytics.
abstract final class PiiRedactor {
  static final RegExp _vnPhoneOrIdPattern = RegExp(r'\b\d{9,12}\b');
  static final RegExp _emailPattern = RegExp(
    r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',
  );

  static const Set<String> _sensitiveKeys = <String>{
    'cccd',
    'id_number',
    'phone',
    'phone_number',
    'license_plate',
    'gplx',
    'token',
    'access_token',
    'refresh_token',
    'bank_account',
  };

  /// Trả về bản sao map đã che các khóa và giá trị nhạy cảm.
  static Map<String, Object?> sanitizeMap(Map<String, Object?> input) {
    final sanitized = <String, Object?>{};
    for (final entry in input.entries) {
      final lowerKey = entry.key.toLowerCase();
      if (_sensitiveKeys.contains(lowerKey)) {
        sanitized[entry.key] = '[REDACTED]';
      } else if (entry.value is String) {
        sanitized[entry.key] = sanitizeText(entry.value! as String);
      } else {
        sanitized[entry.key] = entry.value;
      }
    }
    return sanitized;
  }

  static String sanitizeText(String raw) {
    return raw
        .replaceAll(_emailPattern, '[REDACTED_EMAIL]')
        .replaceAll(_vnPhoneOrIdPattern, '[REDACTED_NUMBER]');
  }
}
