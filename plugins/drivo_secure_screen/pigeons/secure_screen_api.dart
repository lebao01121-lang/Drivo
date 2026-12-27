import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'drivo_secure_screen',
    dartOut: 'lib/src/secure_screen_api.g.dart',
    kotlinOut: 'android/src/main/kotlin/vn/drivo/plugins/securescreen/SecureScreenApi.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'vn.drivo.plugins.securescreen',
      errorClassName: 'DrivoSecureScreenFlutterError',
    ),
    swiftOut: 'ios/drivo_secure_screen/Sources/drivo_secure_screen/SecureScreenApi.g.swift',
    swiftOptions: SwiftOptions(errorClassName: 'DrivoSecureScreenPigeonError'),
  ),
)
class SecureScreenWatermarkConfig {
  SecureScreenWatermarkConfig({
    required this.userLabel,
    required this.screenCode,
    required this.sessionTag,
    required this.timestampIso,
    this.opacity = 0.16,
  });

  final String userLabel;
  final String screenCode;
  final String sessionTag;
  final String timestampIso;
  final double opacity;
}

class SecureScreenStatus {
  SecureScreenStatus({
    required this.isSecureModeEnabled,
    required this.isScreenCaptured,
    required this.platformMechanism,
    this.activeWatermarkText,
  });

  final bool isSecureModeEnabled;
  final bool isScreenCaptured;
  final String platformMechanism;
  final String? activeWatermarkText;
}

@HostApi()
abstract class SecureScreenHostApi {
  void setSecureModeEnabled(bool enabled);

  void setDynamicWatermark(SecureScreenWatermarkConfig? config);

  bool isSecureModeEnabled();

  bool isScreenCaptured();

  SecureScreenStatus getStatus();
}
