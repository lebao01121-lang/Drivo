import 'pii_redactor.dart';

/// Giao diện ghi nhận sự kiện và lỗi ứng dụng (tách rời khỏi SDK Firebase/Sentry cụ thể).
abstract interface class DrivoAnalyticsTracker {
  void trackEvent(String name, {Map<String, Object?> parameters = const {}});
  void recordError(Object error, StackTrace stackTrace, {String? reason});
}

/// Bản cài đặt không gửi dữ liệu ra ngoài (dùng cho test và môi trường chưa cấu hình Firebase).
final class NoopAnalyticsTracker implements DrivoAnalyticsTracker {
  const NoopAnalyticsTracker();

  @override
  void trackEvent(String name, {Map<String, Object?> parameters = const {}}) {
    // Vẫn chạy sanitize để đảm bảo không lỗi kiểu dữ liệu khi gắn Firebase thật.
    PiiRedactor.sanitizeMap(parameters);
  }

  @override
  void recordError(Object error, StackTrace stackTrace, {String? reason}) {}
}
