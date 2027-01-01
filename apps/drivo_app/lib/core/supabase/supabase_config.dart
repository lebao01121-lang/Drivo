import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Cấu hình công khai cho Supabase (nạp từ `--dart-define-from-file`).
/// Chỉ sử dụng Publishable Key (bảo vệ bởi RLS), tuyệt đối không nhúng Secret/Service Role Key.
final class SupabaseConfig {
  const SupabaseConfig({required this.url, required this.publishableKey});

  factory SupabaseConfig.fromCompileTime() => const SupabaseConfig(
    url: String.fromEnvironment(
      'SUPABASE_URL',
      defaultValue: 'https://hphoyaabbhcjdihuynqf.supabase.co',
    ),
    publishableKey: String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: 'sb_publishable_y4ANCKZl4LD5Ic27se2myg_WnhL0Odi',
    ),
  );

  final String url;
  final String publishableKey;

  bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;
}

/// Wrapper an toàn quanh `Supabase.instance.client` để không lỗi trong unit/widget test
/// khi `Supabase.initialize()` chưa được gọi.
final class SupabaseRuntime {
  SupabaseRuntime._();

  static bool _initialized = false;

  static bool get isInitialized => _initialized;

  static SupabaseClient? get clientOrNull {
    if (!_initialized) {
      return null;
    }
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> initialize(SupabaseConfig config) async {
    if (_initialized) {
      return true;
    }
    if (!config.isConfigured) {
      return false;
    }
    try {
      await Supabase.initialize(
        url: config.url,
        publishableKey: config.publishableKey,
      );
      _initialized = true;
      return true;
    } catch (err) {
      if (kDebugMode) {
        debugPrint('[SupabaseRuntime] init failed: $err');
      }
      return false;
    }
  }
}
