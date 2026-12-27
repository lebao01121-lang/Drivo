import 'package:drivo_analytics/drivo_analytics.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'package:drivo_core/drivo_core.dart' show AppEnv, AppEnvironment;

/// Provider cấu hình môi trường công khai nạp từ `--dart-define-from-file`.
final appEnvProvider = Provider<AppEnv>((ref) => AppEnv.fromCompileTime());

/// Provider ghi nhận sự kiện/lỗi (bắt buộc che PII qua `PiiRedactor` & tắt console ở `kReleaseMode`).
final analyticsTrackerProvider = Provider<DrivoAnalyticsTracker>(
  (ref) => RedactingAnalyticsTracker(isReleaseMode: kReleaseMode),
);

/// Provider ghi log tập trung đi qua `PiiRedactor` và tự tắt hoàn toàn ở `kReleaseMode`.
final safeLoggerProvider = Provider<DrivoSafeLogger>(
  (ref) => DrivoSafeLogger(tag: 'DrivoApp', isReleaseMode: kReleaseMode),
);
