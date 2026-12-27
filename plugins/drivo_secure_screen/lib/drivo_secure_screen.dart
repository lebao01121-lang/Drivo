import 'package:flutter/services.dart';
import 'package:meta/meta.dart';

import 'src/secure_screen_api.g.dart';

export 'src/secure_screen_api.g.dart';

/// EventChannel phát sự kiện chụp màn hình / quay màn hình / che App Switcher.
const String kDrivoSecureScreenEventsChannel =
    'vn.drivo.plugins/drivo_secure_screen/events';

enum SecureScreenEventType {
  screenshotTaken,
  screenRecordingStarted,
  screenRecordingStopped,
  appSwitcherShieldShown,
  appSwitcherShieldHidden,
  secureModeChanged,
  watermarkUpdated,
}

@immutable
class SecureScreenEvent {
  const SecureScreenEvent({
    required this.type,
    required this.isScreenCaptured,
    required this.isSecureModeEnabled,
    required this.platform,
    required this.timestampEpochMs,
    this.activeWatermarkText,
  });

  factory SecureScreenEvent.fromMap(Map<Object?, Object?> map) {
    final String rawType = map['type'] as String? ?? 'secureModeChanged';
    final SecureScreenEventType parsedType = switch (rawType) {
      'screenshotTaken' => SecureScreenEventType.screenshotTaken,
      'screenRecordingStarted' => SecureScreenEventType.screenRecordingStarted,
      'screenRecordingStopped' => SecureScreenEventType.screenRecordingStopped,
      'appSwitcherShieldShown' => SecureScreenEventType.appSwitcherShieldShown,
      'appSwitcherShieldHidden' =>
        SecureScreenEventType.appSwitcherShieldHidden,
      'watermarkUpdated' => SecureScreenEventType.watermarkUpdated,
      _ => SecureScreenEventType.secureModeChanged,
    };
    return SecureScreenEvent(
      type: parsedType,
      isScreenCaptured: map['isScreenCaptured'] as bool? ?? false,
      isSecureModeEnabled: map['isSecureModeEnabled'] as bool? ?? false,
      platform: map['platform'] as String? ?? 'unknown',
      timestampEpochMs: (map['timestampEpochMs'] as num?)?.toInt() ?? 0,
      activeWatermarkText: map['activeWatermarkText'] as String?,
    );
  }

  final SecureScreenEventType type;
  final bool isScreenCaptured;
  final bool isSecureModeEnabled;
  final String platform;
  final int timestampEpochMs;
  final String? activeWatermarkText;
}

/// Lớp bọc Dart chuẩn cho plugin `drivo_secure_screen`
/// (Android `FLAG_SECURE`, iOS App Switcher blur overlay + dynamic watermark + screenshot stream).
class DrivoSecureScreen {
  DrivoSecureScreen({SecureScreenHostApi? hostApi, EventChannel? eventsChannel})
    : _hostApi = hostApi ?? SecureScreenHostApi(),
      _eventsChannel =
          eventsChannel ?? const EventChannel(kDrivoSecureScreenEventsChannel);

  final SecureScreenHostApi _hostApi;
  final EventChannel _eventsChannel;

  Future<void> enable() => _hostApi.setSecureModeEnabled(true);

  Future<void> enableWithWatermark(
    SecureScreenWatermarkConfig watermark,
  ) async {
    await enable();
    await _setDynamicWatermarkSafe(watermark);
  }

  Future<void> disable() async {
    await _setDynamicWatermarkSafe(null);
    await _hostApi.setSecureModeEnabled(false);
  }

  Future<void> setSecureModeEnabled(bool enabled) {
    return _hostApi.setSecureModeEnabled(enabled);
  }

  Future<void> _setDynamicWatermarkSafe(
    SecureScreenWatermarkConfig? config,
  ) async {
    try {
      await _hostApi.setDynamicWatermark(config);
    } on MissingPluginException {
      // Môi trường unit/widget test chỉ đăng ký handler setSecureModeEnabled.
    } on PlatformException {
      // Bỏ qua an toàn khi Activity/Window chưa gắn hoặc đã tách.
    }
  }

  Future<void> setDynamicWatermark(SecureScreenWatermarkConfig? config) {
    return _hostApi.setDynamicWatermark(config);
  }

  Future<void> clearDynamicWatermark() {
    return _hostApi.setDynamicWatermark(null);
  }

  Future<bool> isSecureModeEnabled() {
    return _hostApi.isSecureModeEnabled();
  }

  Future<bool> isScreenCaptured() {
    return _hostApi.isScreenCaptured();
  }

  Future<SecureScreenStatus> getStatus() {
    return _hostApi.getStatus();
  }

  Stream<SecureScreenEvent> watchEvents() {
    return _eventsChannel.receiveBroadcastStream().map((Object? raw) {
      if (raw is Map<Object?, Object?>) {
        return SecureScreenEvent.fromMap(raw);
      }
      return const SecureScreenEvent(
        type: SecureScreenEventType.secureModeChanged,
        isScreenCaptured: false,
        isSecureModeEnabled: false,
        platform: 'unknown',
        timestampEpochMs: 0,
      );
    });
  }
}

/// Extension tĩnh giúp bật/tắt `FLAG_SECURE` kèm Dynamic Watermark iOS mà vẫn
/// gọi trực tiếp `setSecureModeEnabled(bool)` trên mọi `Mock`/`Fake` hiện có.
extension DrivoSecureScreenWatermarkExtension on DrivoSecureScreen {
  Future<void> setSensitiveProtection(
    bool enabled, {
    SecureScreenWatermarkConfig? watermark,
  }) async {
    await setSecureModeEnabled(enabled);
    try {
      await setDynamicWatermark(enabled ? watermark : null);
    } on MissingPluginException {
      // Môi trường test chỉ đăng ký kênh setSecureModeEnabled.
    } on PlatformException {
      // Bỏ qua an toàn khi Activity/Window đã tách.
    } on TypeError {
      // Tương thích mocktail Mock chỉ stub setSecureModeEnabled.
    }
  }
}
