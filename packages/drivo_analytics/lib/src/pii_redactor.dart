/// Tiện ích che dữ liệu cá nhân nhạy cảm (CCCD, Hộ chiếu, GPLX, SĐT, email, biển số, token, PIN)
/// trước khi ghi log, Analytics hoặc Crashlytics (tuân thủ Luật BVDLCN 91/2025).
abstract final class PiiRedactor {
  static final RegExp _jwtPattern = RegExp(
    r'eyJ[A-Za-z0-9_-]{6,}\.[A-Za-z0-9_-]{6,}\.[A-Za-z0-9_-]{6,}',
  );
  static final RegExp _bearerPattern = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _emailPattern = RegExp(
    r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',
  );
  static final RegExp _vnLicensePlatePattern = RegExp(
    r'\b\d{2}[A-Z]{1,2}[-.\s]?\d{3}\.?\d{2}\b',
  );
  static final RegExp _vnPhoneOrIdPattern = RegExp(r'(?<!\d)\d{9,12}(?!\d)');

  static const Set<String> _sensitiveKeys = <String>{
    'cccd',
    'citizen_id',
    'id_number',
    'passport',
    'passport_number',
    'mrz',
    'phone',
    'phone_number',
    'email',
    'license_plate',
    'gplx',
    'driver_license',
    'license_number',
    'tax_id',
    'mst',
    'vneid',
    'vneid_token',
    'token',
    'id_token',
    'access_token',
    'refresh_token',
    'vendor_session_token',
    'bank_account',
    'account_number',
    'card_number',
    'cvv',
    'pin',
    'one_time_pin',
    'otp',
    'otp_code',
    'password',
    'secret',
    'authorization',
    'cookie',
    'set-cookie',
  };

  /// Trả về bản sao map đã che đệ quy toàn bộ các khóa và giá trị nhạy cảm.
  static Map<String, Object?> sanitizeMap(Map<String, Object?> input) {
    final sanitized = <String, Object?>{};
    for (final entry in input.entries) {
      final lowerKey = entry.key.trim().toLowerCase();
      if (_sensitiveKeys.contains(lowerKey)) {
        sanitized[entry.key] = '[REDACTED]';
      } else {
        sanitized[entry.key] = sanitizeObject(entry.value);
      }
    }
    return sanitized;
  }

  /// Che đệ quy dữ liệu nhạy cảm cho mọi kiểu `String`, `Map`, `List`.
  static Object? sanitizeObject(Object? value) {
    if (value == null) {
      return null;
    }
    if (value is String) {
      return sanitizeText(value);
    }
    if (value is Map) {
      final normalized = <String, Object?>{};
      for (final entry in value.entries) {
        normalized[entry.key.toString()] = entry.value;
      }
      return sanitizeMap(normalized);
    }
    if (value is List) {
      return value.map<Object?>(sanitizeObject).toList(growable: false);
    }
    return value;
  }

  static String sanitizeText(String raw) {
    return raw
        .replaceAll(_jwtPattern, '[REDACTED_TOKEN]')
        .replaceAll(_bearerPattern, 'Bearer [REDACTED_TOKEN]')
        .replaceAll(_emailPattern, '[REDACTED_EMAIL]')
        .replaceAll(_vnLicensePlatePattern, '[REDACTED_PLATE]')
        .replaceAll(_vnPhoneOrIdPattern, '[REDACTED_NUMBER]');
  }
}
