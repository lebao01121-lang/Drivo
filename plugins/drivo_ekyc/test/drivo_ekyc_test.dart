import 'package:drivo_ekyc/drivo_ekyc.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MessageCodec<Object?> codec = EkycHostApi.pigeonChannelCodec;

  const List<String> channels = <String>[
    'dev.flutter.pigeon.drivo_ekyc.EkycHostApi.checkNfcAvailability',
    'dev.flutter.pigeon.drivo_ekyc.EkycHostApi.startCccdNfcAndLiveness',
    'dev.flutter.pigeon.drivo_ekyc.EkycHostApi.startPassportIcaoNfcAndLiveness',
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

  test('EkycHostApi codec encodes and decodes NfcHardwareStatus and EkycSessionResult', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_ekyc.EkycHostApi.checkNfcAvailability',
            codec,
          ),
          (Object? message) async {
            return <Object?>[
              NfcHardwareStatus(
                hardwareHasNfc: true,
                isNfcEnabled: true,
                platformSummary: 'Test NFC Ready',
              ),
            ];
          },
        );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.drivo_ekyc.EkycHostApi.startCccdNfcAndLiveness',
            codec,
          ),
          (Object? message) async {
            final List<Object?> args = message! as List<Object?>;
            final EkycStartRequest req = args[0]! as EkycStartRequest;
            return <Object?>[
              EkycSessionResult(
                sessionId: req.sessionId,
                success: true,
                vendorSessionToken: 'drivo_ekyc_sbx_${req.sessionId}_abc',
                attemptNumber: req.attemptNumber,
                firstAttemptSuccess: req.attemptNumber == 1,
                hardwareHasNfc: true,
                chipMaskedId: '079***0198',
                livenessPassed: req.enableLiveness,
                livenessConfidence: 0.985,
                passiveAuthVerified: true,
                vendorProvider: req.vendorProvider,
                completedAtEpochMs: 1700000000000,
              ),
            ];
          },
        );

    final DrivoEkyc plugin = DrivoEkyc();
    final NfcHardwareStatus nfc = await plugin.checkNfcAvailability();
    expect(nfc.hardwareHasNfc, isTrue);
    expect(nfc.isNfcEnabled, isTrue);

    final EkycSessionResult result = await plugin.startCccdNfcAndLiveness(
      EkycStartRequest(
        sessionId: 'sess-001',
        vendorProvider: EkycVendorProvider.sandboxSimulator,
      ),
    );
    expect(result.success, isTrue);
    expect(result.firstAttemptSuccess, isTrue);
    expect(result.vendorSessionToken, contains('sess-001'));
    expect(result.chipMaskedId, equals('079***0198'));
  });

  test(
    'V2.0 ICAO 9303 e-Passport startPassportIcaoNfcAndLiveness codec roundtrip',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            const BasicMessageChannel<Object?>(
              'dev.flutter.pigeon.drivo_ekyc.EkycHostApi.startPassportIcaoNfcAndLiveness',
              codec,
            ),
            (Object? message) async {
              final List<Object?> args = message! as List<Object?>;
              final PassportIcaoStartRequest req =
                  args[0]! as PassportIcaoStartRequest;
              return <Object?>[
                PassportIcaoSessionResult(
                  success: true,
                  vendorSessionToken:
                      'drivo_passport_icao9303_sbx_${req.sessionId}_deadbeef',
                  passportMaskedNumber: 'C89***421',
                  nationalityIso3: 'USA',
                  fullName: 'ALEXANDER MICHAEL CARTER',
                  passiveAuthPassed: true,
                  livenessScore: 0.986,
                  hardwareHasNfc: true,
                  attemptNumber: 1,
                ),
              ];
            },
          );

      final DrivoEkyc plugin = DrivoEkyc();
      final PassportIcaoSessionResult passport = await plugin
          .startPassportIcaoNfcAndLiveness(
            PassportIcaoStartRequest(
              sessionId: 'pass-v20-01',
              mrzDocumentNumber: 'C89012421',
              dateOfBirthYymmdd: '920415',
              expiryDateYymmdd: '320820',
              vendorProvider: EkycVendorProvider.sandboxSimulator,
              useSandboxSimulator: true,
            ),
          );

      expect(passport.success, isTrue);
      expect(passport.vendorSessionToken, contains('pass-v20-01'));
      expect(passport.passportMaskedNumber, equals('C89***421'));
      expect(passport.nationalityIso3, equals('USA'));
      expect(passport.fullName, equals('ALEXANDER MICHAEL CARTER'));
      expect(passport.passiveAuthPassed, isTrue);
      expect(passport.livenessScore, greaterThan(0.95));
      expect(passport.hardwareHasNfc, isTrue);
      expect(passport.attemptNumber, equals(1));
      expect(passport.errorCode, isNull);
    },
  );

  test('EkycProgressEvent parses CCCD and ICAO 9303 bilingual EventChannel payloads', () {
    final EkycProgressEvent cccdEvent = EkycProgressEvent.fromMap(
      <Object?, Object?>{
        'sessionId': 'sess-001',
        'progressPercent': 60,
        'stageIndex': EkycStage.readingDg1Dg2.index,
        'messageVi': 'Đang đọc dữ liệu DG1/DG2',
        'timestampEpochMs': 1700000001234,
      },
    );

    expect(cccdEvent.progressPercent, equals(60));
    expect(cccdEvent.stage, equals(EkycStage.readingDg1Dg2));
    expect(cccdEvent.messageEn, isEmpty);
    expect(
      kDrivoEkycProgressChannel,
      equals('vn.drivo.plugins/drivo_ekyc/progress'),
    );

    final EkycProgressEvent passportMrzEvent = EkycProgressEvent.fromMap(
      <Object?, Object?>{
        'sessionId': 'pass-v20-01',
        'progressPercent': 20,
        'stageIndex': EkycStage.mrzValidating.index,
        'messageVi': 'Đang xác thực mã MRZ & sinh khóa truy cập BAC/PACE...',
        'messageEn':
            'Validating MRZ check digits & deriving BAC/PACE session key...',
        'timestampEpochMs': 1700000002345,
      },
    );

    expect(passportMrzEvent.progressPercent, equals(20));
    expect(passportMrzEvent.stage, equals(EkycStage.mrzValidating));
    expect(passportMrzEvent.messageEn, contains('BAC/PACE'));
  });
}
