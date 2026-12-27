import 'package:drivo_key_access/drivo_key_access.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MessageCodec<Object?> codec = KeyAccessHostApi.pigeonChannelCodec;

  const List<String> channels = <String>[
    'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.getKeyAccessCapability',
    'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.getCapability',
    'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.prepareKeyboxPinSession',
    'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.clearKeyboxSession',
    'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.generateHardwareKeyPair',
    'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.signBleChallenge',
    'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.runBleHandshakeSpike',
    'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.requestAccess',
    'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.exportDevicePublicKey',
    'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.executeTier2BleCommand',
    'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.signOfflineHandoverPayload',
  ];

  tearDown(() {
    for (final String name in channels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            BasicMessageChannel<Object?>(name, codec),
            null,
          );
    }
  });

  test(
    'V1.5 Tier-1 Smart Key-box capability & in-memory PIN session roundtrip',
    () async {
      bool cleared = false;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            const BasicMessageChannel<Object?>(
              'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.getKeyAccessCapability',
              codec,
            ),
            (Object? message) async {
              return <Object?>[
                KeyAccessCapability(
                  activeTier: KeyAccessTier.tier1KeyboxPinV15,
                  isTier1KeyboxReady: true,
                  isBleImplemented: false,
                  isDevBleSpikeAvailable: true,
                  supportsHardwareKeystore: true,
                  plannedRoadmapPhase: 'V1.5 Tier-1 Key-box / V2.0 BLE Spike',
                  notice: 'Prod Tier-1 Key-box ready; BLE spike is dev-only',
                ),
              ];
            },
          );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            const BasicMessageChannel<Object?>(
              'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.prepareKeyboxPinSession',
              codec,
            ),
            (Object? message) async {
              final List<Object?> args = message! as List<Object?>;
              final KeyboxPinSessionRequest req =
                  args[0]! as KeyboxPinSessionRequest;
              return <Object?>[
                KeyboxPinSessionResult(
                  active: req.biometricVerified && req.checkinCompleted,
                  bookingId: req.bookingId,
                  keyboxSerial: req.keyboxSerial,
                  maskedPinPreview: '••••79',
                  remainingSeconds: 1800,
                  inMemoryOnly: true,
                  requiresFlagSecure: true,
                ),
              ];
            },
          );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            const BasicMessageChannel<Object?>(
              'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.clearKeyboxSession',
              codec,
            ),
            (Object? message) async {
              cleared = true;
              return <Object?>[null];
            },
          );

      final KeyAccessProvider provider = DrivoKeyAccess();
      final KeyAccessCapability capability = await provider
          .getKeyAccessCapability();
      expect(capability.activeTier, equals(KeyAccessTier.tier1KeyboxPinV15));
      expect(capability.isTier1KeyboxReady, isTrue);
      expect(capability.isBleImplemented, isFalse);
      expect(capability.isDevBleSpikeAvailable, isTrue);

      final KeyboxPinSessionResult session = await provider
          .prepareKeyboxPinSession(
            KeyboxPinSessionRequest(
              bookingId: 'BK-V15-001',
              vehicleId: 'VEH-SGN-01',
              keyboxSerial: 'KBX-2026-009',
              oneTimePin: '482979',
              validFromEpochMs: 1700000000000,
              validUntilEpochMs: 1700003600000,
              biometricVerified: true,
              checkinCompleted: true,
            ),
          );
      expect(session.active, isTrue);
      expect(session.inMemoryOnly, isTrue);
      expect(session.requiresFlagSecure, isTrue);
      expect(session.maskedPinPreview, equals('••••79'));

      await provider.clearKeyboxSession();
      expect(cleared, isTrue);
    },
  );

  test('Dev-only BLE Keystore keypair, challenge signing, and handshake spike roundtrip', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.generateHardwareKeyPair',
            codec,
          ),
          (Object? message) async {
            final List<Object?> args = message! as List<Object?>;
            final String alias = args[0]! as String;
            return <Object?>[
              HardwareKeyPairResult(
                success: true,
                keyAlias: alias,
                algorithm: 'ECDSA_P256',
                publicKeySpkiBase64: 'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE',
                backedByStrongBoxOrSecureEnclave: true,
                storageBackend: 'AndroidKeyStore (StrongBox ECDSA P-256)',
              ),
            ];
          },
        );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.signBleChallenge',
            codec,
          ),
          (Object? message) async {
            final List<Object?> args = message! as List<Object?>;
            final BleChallengeSignRequest req =
                args[0]! as BleChallengeSignRequest;
            return <Object?>[
              BleChallengeSignResult(
                success: true,
                keyAlias: req.keyAlias,
                algorithm: 'SHA256withECDSA',
                signatureBase64: 'MEUCIQDSignature==',
                signedPayloadHashSha256: 'a' * 64,
                signedAtEpochMs: 1700000000500,
                backedByStrongBoxOrSecureEnclave: true,
              ),
            ];
          },
        );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.runBleHandshakeSpike',
            codec,
          ),
          (Object? message) async {
            final List<Object?> args = message! as List<Object?>;
            final BleHandshakeSpikeRequest req =
                args[0]! as BleHandshakeSpikeRequest;
            return <Object?>[
              BleHandshakeSpikeResult(
                success: req.devModeAuthorized,
                deviceId: req.deviceId,
                completedSteps: const <BleHandshakeStep>[
                  BleHandshakeStep.advertise,
                  BleHandshakeStep.connect,
                  BleHandshakeStep.verifyOfflineToken,
                  BleHandshakeStep.challengeResponse,
                  BleHandshakeStep.unlockAck,
                ],
                handshakeLatencyMs: 145,
                challengeSignatureBase64: 'MEUCIQDSignature==',
                bridgeEngineName:
                    'SandboxBleHandshakeSimulator (VendorBleSdkBridge)',
                sandboxSimulated: true,
              ),
            ];
          },
        );

    final DrivoKeyAccess plugin = DrivoKeyAccess();
    final HardwareKeyPairResult keyPair = await plugin.generateHardwareKeyPair(
      'drivo_ble_spike_dev',
    );
    expect(keyPair.success, isTrue);
    expect(keyPair.backedByStrongBoxOrSecureEnclave, isTrue);

    final BleChallengeSignResult sig = await plugin.signBleChallenge(
      BleChallengeSignRequest(
        keyAlias: 'drivo_ble_spike_dev',
        bookingId: 'BK-SPIKE-01',
        deviceId: 'IOT-BOX-01',
        vehicleId: 'VEH-SGN-09',
        validFromEpochMs: 1700000000000,
        validUntilEpochMs: 1700007200000,
        challengeNonceBase64: 'bm9uY2UtMTIz',
        offlineTokenJwt: 'header.payload.sig',
      ),
    );
    expect(sig.success, isTrue);
    expect(sig.signedPayloadHashSha256.length, equals(64));

    final BleHandshakeSpikeResult spike = await plugin.runBleHandshakeSpike(
      BleHandshakeSpikeRequest(
        keyAlias: 'drivo_ble_spike_dev',
        bookingId: 'BK-SPIKE-01',
        deviceId: 'IOT-BOX-01',
        vehicleId: 'VEH-SGN-09',
        validFromEpochMs: 1700000000000,
        validUntilEpochMs: 1700007200000,
        offlineTokenJwt: 'header.payload.sig',
        devModeAuthorized: true,
      ),
    );
    expect(spike.success, isTrue);
    expect(spike.completedSteps.length, equals(5));
    expect(spike.completedSteps.last, equals(BleHandshakeStep.unlockAck));
    expect(spike.handshakeLatencyMs, greaterThan(0));
  });

  test('V2.0 Tier-2 Digital Key exportDevicePublicKey, executeTier2BleCommand, and signOfflineHandoverPayload roundtrip', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.exportDevicePublicKey',
            codec,
          ),
          (Object? message) async {
            final List<Object?> args = message! as List<Object?>;
            final String alias = args[0]! as String;
            return <Object?>[
              DevicePublicKeyResult(
                success: true,
                keyAlias: alias,
                algorithm: 'ECDSA_P256',
                publicKeySpkiBase64:
                    'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEV20ProdKey==',
                publicKeyFingerprintSha256: 'f' * 64,
                backedByStrongBoxOrSecureEnclave: true,
                storageBackend: 'AndroidKeyStore (StrongBox ECDSA P-256)',
              ),
            ];
          },
        );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.executeTier2BleCommand',
            codec,
          ),
          (Object? message) async {
            final List<Object?> args = message! as List<Object?>;
            final Tier2BleCommandRequest req =
                args[0]! as Tier2BleCommandRequest;
            final bool doorLocked = req.command != Tier2BleCommand.unlock;
            return <Object?>[
              Tier2BleCommandResult(
                success: true,
                doorLocked: doorLocked,
                batteryVolts: 12.6,
                boxAckSignatureBase64: 'MEUCIQDBoxAckSignatureV20==',
                latencyMs: 84,
                usedFallbackMock: req.allowMockVehicleBox,
                monotonicTimestampMs: 9123456,
                adapterName: 'MockBleVehicleBox',
              ),
            ];
          },
        );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_key_access.KeyAccessHostApi.signOfflineHandoverPayload',
            codec,
          ),
          (Object? message) async {
            final List<Object?> args = message! as List<Object?>;
            final OfflineHandoverSignRequest req =
                args[0]! as OfflineHandoverSignRequest;
            return <Object?>[
              OfflineHandoverSignResult(
                success: true,
                bookingId: req.bookingId,
                keyAlias: req.keyAlias,
                algorithm: 'SHA256withECDSA',
                signatureBase64: 'MEUCIQDOfflineHandoverSig==',
                publicKeySpkiBase64:
                    'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEV20ProdKey==',
                publicKeyFingerprintSha256: 'f' * 64,
                signedPayloadHashSha256: 'b' * 64,
                monotonicTimestampMs: req.monotonicTimestampMs,
                backedByStrongBoxOrSecureEnclave: true,
              ),
            ];
          },
        );

    final KeyAccessProvider provider = DrivoKeyAccess();

    final DevicePublicKeyResult pubKey = await provider.exportDevicePublicKey(
      'drivo_tier2_device_key',
    );
    expect(pubKey.success, isTrue);
    expect(pubKey.publicKeyFingerprintSha256.length, equals(64));
    expect(pubKey.backedByStrongBoxOrSecureEnclave, isTrue);

    final Tier2BleCommandResult unlockRes = await provider
        .executeTier2BleCommand(
          Tier2BleCommandRequest(
            bookingId: 'BK-V20-001',
            vehicleId: 'VEH-SGN-V20',
            iotBoxId: 'IOT-T2-9001',
            command: Tier2BleCommand.unlock,
            offlineAccessToken: 'ed25519.payload.sig',
            keyAlias: 'drivo_tier2_device_key',
            allowMockVehicleBox: true,
          ),
        );
    expect(unlockRes.success, isTrue);
    expect(unlockRes.doorLocked, isFalse);
    expect(unlockRes.batteryVolts, closeTo(12.6, 0.01));
    expect(unlockRes.boxAckSignatureBase64, isNotEmpty);
    expect(unlockRes.usedFallbackMock, isTrue);
    expect(unlockRes.errorCode, isNull);

    final Tier2BleCommandResult lockRes = await provider.executeTier2BleCommand(
      Tier2BleCommandRequest(
        bookingId: 'BK-V20-001',
        vehicleId: 'VEH-SGN-V20',
        iotBoxId: 'IOT-T2-9001',
        command: Tier2BleCommand.lock,
        offlineAccessToken: 'ed25519.payload.sig',
        keyAlias: 'drivo_tier2_device_key',
        allowMockVehicleBox: true,
      ),
    );
    expect(lockRes.success, isTrue);
    expect(lockRes.doorLocked, isTrue);

    final OfflineHandoverSignResult handoverSig = await provider
        .signOfflineHandoverPayload(
          OfflineHandoverSignRequest(
            bookingId: 'BK-V20-001',
            keyAlias: 'drivo_tier2_device_key',
            payloadSha256: 'c' * 64,
            monotonicTimestampMs: 9123999,
          ),
        );
    expect(handoverSig.success, isTrue);
    expect(handoverSig.bookingId, equals('BK-V20-001'));
    expect(handoverSig.monotonicTimestampMs, equals(9123999));
    expect(handoverSig.signatureBase64, isNotEmpty);
    expect(handoverSig.publicKeyFingerprintSha256.length, equals(64));
    expect(handoverSig.backedByStrongBoxOrSecureEnclave, isTrue);
  });
}
