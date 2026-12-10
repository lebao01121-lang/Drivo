import 'package:drivo_analytics/drivo_analytics.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'package:drivo_core/drivo_core.dart' show AppEnv, AppEnvironment;

/// Provider cấu hình môi trường công khai nạp từ `--dart-define-from-file`.
final appEnvProvider = Provider<AppEnv>((ref) => AppEnv.fromCompileTime());

/// Provider ghi nhận sự kiện/lỗi (bắt buộc che PII qua `drivo_analytics`).
final analyticsTrackerProvider = Provider<DrivoAnalyticsTracker>(
  (ref) => const NoopAnalyticsTracker(),
);
