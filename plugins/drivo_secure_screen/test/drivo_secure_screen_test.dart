import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MessageCodec<Object?> codec = SecureScreenHostApi.pigeonChannelCodec;

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_secure_screen.SecureScreenHostApi.setSecureModeEnabled',
            codec,
          ),
          null,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_secure_screen.SecureScreenHostApi.setDynamicWatermark',
            codec,
          ),
          null,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_secure_screen.SecureScreenHostApi.getStatus',
            codec,
          ),
          null,
        );
  });

  test('DrivoSecureScreen toggles secure mode, dynamic iOS watermark, and parses screenshot events', () async {
    bool enabledState = false;
    String? activeWatermark;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_secure_screen.SecureScreenHostApi.setSecureModeEnabled',
            codec,
          ),
          (Object? message) async {
            final List<Object?> args = message! as List<Object?>;
            enabledState = args[0]! as bool;
            if (!enabledState) {
              activeWatermark = null;
            }
            return <Object?>[null];
          },
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_secure_screen.SecureScreenHostApi.setDynamicWatermark',
            codec,
          ),
          (Object? message) async {
            final List<Object?> args = message! as List<Object?>;
            final SecureScreenWatermarkConfig? cfg =
                args[0] as SecureScreenWatermarkConfig?;
            activeWatermark = cfg == null
                ? null
                : '${cfg.userLabel} · ${cfg.screenCode} · ${cfg.sessionTag}';
            return <Object?>[null];
          },
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_secure_screen.SecureScreenHostApi.getStatus',
            codec,
          ),
          (Object? message) async {
            return <Object?>[
              SecureScreenStatus(
                isSecureModeEnabled: enabledState,
                isScreenCaptured: false,
                platformMechanism:
                    'iOS App Switcher Privacy Blur + Dynamic Watermark',
                activeWatermarkText: activeWatermark,
              ),
            ];
          },
        );

    final DrivoSecureScreen plugin = DrivoSecureScreen();
    await plugin.enableWithWatermark(
      SecureScreenWatermarkConfig(
        userLabel: 'USR-***8912',
        screenCode: 'PAYMENT_QR',
        sessionTag: 'SES-01',
        timestampIso: '2026-12-13T10:00:00Z',
      ),
    );
    final SecureScreenStatus status = await plugin.getStatus();
    expect(status.isSecureModeEnabled, isTrue);
    expect(status.activeWatermarkText, 'USR-***8912 · PAYMENT_QR · SES-01');

    await plugin.disable();
    final SecureScreenStatus afterDisable = await plugin.getStatus();
    expect(afterDisable.isSecureModeEnabled, isFalse);
    expect(afterDisable.activeWatermarkText, isNull);

    final SecureScreenEvent event = SecureScreenEvent.fromMap(
      <Object?, Object?>{
        'type': 'screenshotTaken',
        'isScreenCaptured': false,
        'isSecureModeEnabled': true,
        'platform': 'ios',
        'timestampEpochMs': 1700000002000,
        'activeWatermarkText': 'USR-***8912 · PAYMENT_QR · SES-01',
      },
    );
    expect(event.type, equals(SecureScreenEventType.screenshotTaken));
    expect(event.activeWatermarkText, contains('PAYMENT_QR'));

    final SecureScreenEvent watermarkEvent = SecureScreenEvent.fromMap(
      <Object?, Object?>{
        'type': 'watermarkUpdated',
        'isScreenCaptured': false,
        'isSecureModeEnabled': true,
        'platform': 'ios',
        'timestampEpochMs': 1700000002050,
        'activeWatermarkText': 'USR-***8912 · DIGITAL_KEY_BLE',
      },
    );
    expect(watermarkEvent.type, equals(SecureScreenEventType.watermarkUpdated));
    expect(
      kDrivoSecureScreenEventsChannel,
      equals('vn.drivo.plugins/drivo_secure_screen/events'),
    );
  });
}
