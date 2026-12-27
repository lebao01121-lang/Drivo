import 'dart:developer' as developer;

import 'pii_redactor.dart';

/// Mức độ ghi log tập trung của Drivo.
enum DrivoLogLevel { debug, info, warning, error }

/// Bộ ghi log an toàn 100% đi qua [PiiRedactor] và **tắt hoàn toàn console output**
/// khi chạy ở bản phát hành release (`isReleaseMode == true`, tương ứng `kReleaseMode` / `dart.vm.product`).
final class DrivoSafeLogger {
  DrivoSafeLogger({this.tag = 'Drivo', bool? isReleaseMode, this.consoleSink})
    : isReleaseMode =
          isReleaseMode ?? const bool.fromEnvironment('dart.vm.product');

  final String tag;
  final bool isReleaseMode;
  final void Function(String formattedLine)? consoleSink;

  /// Chuẩn hóa chuỗi log đã che toàn bộ PII phục vụ gửi lên hệ thống giám sát/Crashlytics.
  String formatRedacted(
    DrivoLogLevel level,
    String message, {
    Map<String, Object?>? context,
    Object? error,
  }) {
    final safeMessage = PiiRedactor.sanitizeText(message);
    final buffer = StringBuffer(
      '[${level.name.toUpperCase()}][$tag] $safeMessage',
    );
    if (context != null && context.isNotEmpty) {
      buffer.write(' | context=${PiiRedactor.sanitizeMap(context)}');
    }
    if (error != null) {
      buffer.write(' | error=${PiiRedactor.sanitizeText(error.toString())}');
    }
    return buffer.toString();
  }

  void log(
    DrivoLogLevel level,
    String message, {
    Map<String, Object?>? context,
    Object? error,
    StackTrace? stackTrace,
  }) {
    // Tuyệt đối không in log ra console/logcat khi chạy bản phát hành release.
    if (isReleaseMode) {
      return;
    }
    final safeLine = formatRedacted(
      level,
      message,
      context: context,
      error: error,
    );
    final sink = consoleSink;
    if (sink != null) {
      sink(safeLine);
      return;
    }
    final safeStack = stackTrace == null
        ? null
        : StackTrace.fromString(
            PiiRedactor.sanitizeText(stackTrace.toString()),
          );
    developer.log(
      safeLine,
      name: tag,
      error: error == null ? null : PiiRedactor.sanitizeText(error.toString()),
      stackTrace: safeStack,
    );
  }

  void debug(String message, {Map<String, Object?>? context}) =>
      log(DrivoLogLevel.debug, message, context: context);

  void info(String message, {Map<String, Object?>? context}) =>
      log(DrivoLogLevel.info, message, context: context);

  void warning(
    String message, {
    Map<String, Object?>? context,
    Object? error,
  }) => log(DrivoLogLevel.warning, message, context: context, error: error);

  void error(
    String message, {
    Map<String, Object?>? context,
    Object? error,
    StackTrace? stackTrace,
  }) => log(
    DrivoLogLevel.error,
    message,
    context: context,
    error: error,
    stackTrace: stackTrace,
  );
}
