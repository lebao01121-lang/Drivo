import 'pii_redactor.dart';
import 'safe_logger.dart';

/// Giao diện ghi nhận sự kiện và lỗi ứng dụng (tách rời khỏi SDK Firebase/Sentry cụ thể).
abstract interface class DrivoAnalyticsTracker {
  void trackEvent(String name, {Map<String, Object?> parameters = const {}});
  void recordError(Object error, StackTrace stackTrace, {String? reason});
}

/// Sự kiện Analytics đã được che toàn bộ PII qua [PiiRedactor].
final class RedactedAnalyticsEvent {
  const RedactedAnalyticsEvent({
    required this.name,
    required this.parameters,
    required this.recordedAtUtc,
  });

  final String name;
  final Map<String, Object?> parameters;
  final DateTime recordedAtUtc;
}

/// Báo cáo lỗi Crashlytics đã được che toàn bộ PII qua [PiiRedactor].
final class RedactedErrorReport {
  const RedactedErrorReport({
    required this.errorMessage,
    required this.stackTrace,
    required this.recordedAtUtc,
    this.reason,
  });

  final String errorMessage;
  final String stackTrace;
  final String? reason;
  final DateTime recordedAtUtc;
}

/// Bản cài đặt chuẩn Phase 4:
/// - Luôn định tuyến 100% sự kiện Analytics & lỗi Crashlytics qua [PiiRedactor].
/// - Xếp hàng bất đồng bộ để xả sau khung hình đầu tiên (`flushPendingReports()`), tránh nghẽn cold-start.
/// - Tuyệt đối tắt console output khi `isReleaseMode == true` (`kReleaseMode`).
final class RedactingAnalyticsTracker implements DrivoAnalyticsTracker {
  RedactingAnalyticsTracker({
    bool? isReleaseMode,
    DrivoSafeLogger? logger,
    this.onEventDispatched,
    this.onErrorDispatched,
    this.maxQueuedItems = 100,
  }) : isReleaseMode =
           isReleaseMode ?? const bool.fromEnvironment('dart.vm.product'),
       _logger =
           logger ??
           DrivoSafeLogger(tag: 'DrivoAnalytics', isReleaseMode: isReleaseMode);

  final bool isReleaseMode;
  final DrivoSafeLogger _logger;
  final void Function(RedactedAnalyticsEvent event)? onEventDispatched;
  final void Function(RedactedErrorReport report)? onErrorDispatched;
  final int maxQueuedItems;

  final List<RedactedAnalyticsEvent> _pendingEvents =
      <RedactedAnalyticsEvent>[];
  final List<RedactedErrorReport> _pendingErrors = <RedactedErrorReport>[];
  bool _initialized = false;

  bool get isInitialized => _initialized;
  List<RedactedAnalyticsEvent> get pendingEvents =>
      List<RedactedAnalyticsEvent>.unmodifiable(_pendingEvents);
  List<RedactedErrorReport> get pendingErrors =>
      List<RedactedErrorReport>.unmodifiable(_pendingErrors);

  @override
  void trackEvent(String name, {Map<String, Object?> parameters = const {}}) {
    final safeName = PiiRedactor.sanitizeText(name);
    final safeParams = Map<String, Object?>.unmodifiable(
      PiiRedactor.sanitizeMap(parameters),
    );
    final event = RedactedAnalyticsEvent(
      name: safeName,
      parameters: safeParams,
      recordedAtUtc: DateTime.now().toUtc(),
    );

    if (!_initialized) {
      if (_pendingEvents.length >= maxQueuedItems) {
        _pendingEvents.removeAt(0);
      }
      _pendingEvents.add(event);
    } else {
      onEventDispatched?.call(event);
    }

    _logger.debug('event=$safeName', context: safeParams);
  }

  @override
  void recordError(Object error, StackTrace stackTrace, {String? reason}) {
    final safeError = PiiRedactor.sanitizeText(error.toString());
    final safeStack = PiiRedactor.sanitizeText(stackTrace.toString());
    final safeReason = reason == null ? null : PiiRedactor.sanitizeText(reason);
    final report = RedactedErrorReport(
      errorMessage: safeError,
      stackTrace: safeStack,
      reason: safeReason,
      recordedAtUtc: DateTime.now().toUtc(),
    );

    if (!_initialized) {
      if (_pendingErrors.length >= maxQueuedItems) {
        _pendingErrors.removeAt(0);
      }
      _pendingErrors.add(report);
    } else {
      onErrorDispatched?.call(report);
    }

    _logger.error(
      'crashlytics_error${safeReason != null ? ' ($safeReason)' : ''}: $safeError',
    );
  }

  /// Xả hàng đợi Analytics/Crashlytics sau khung hình đầu tiên (`addPostFrameCallback`).
  Future<int> flushPendingReports() async {
    _initialized = true;
    var flushed = 0;
    for (final event in List<RedactedAnalyticsEvent>.of(_pendingEvents)) {
      onEventDispatched?.call(event);
      flushed++;
    }
    _pendingEvents.clear();
    for (final report in List<RedactedErrorReport>.of(_pendingErrors)) {
      onErrorDispatched?.call(report);
      flushed++;
    }
    _pendingErrors.clear();
    return flushed;
  }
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
  void recordError(Object error, StackTrace stackTrace, {String? reason}) {
    PiiRedactor.sanitizeText(error.toString());
    if (reason != null) {
      PiiRedactor.sanitizeText(reason);
    }
  }
}
