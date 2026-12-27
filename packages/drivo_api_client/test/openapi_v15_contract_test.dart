import 'dart:io';

import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

Map<String, Object?> _yamlToMap(Object? raw) {
  if (raw is YamlMap) {
    final result = <String, Object?>{};
    for (final entry in raw.entries) {
      result[entry.key.toString()] = _yamlToObject(entry.value);
    }
    return result;
  }
  if (raw is Map) {
    final result = <String, Object?>{};
    for (final entry in raw.entries) {
      result[entry.key.toString()] = _yamlToObject(entry.value);
    }
    return result;
  }
  return const <String, Object?>{};
}

Object? _yamlToObject(Object? raw) {
  if (raw is YamlMap) {
    return _yamlToMap(raw);
  }
  if (raw is YamlList) {
    return raw.map<Object?>(_yamlToObject).toList(growable: false);
  }
  return raw;
}

File _locateOpenApiV15Spec() {
  final candidates = <String>[
    '../../openapi/openapi-v1.5.yaml',
    'openapi/openapi-v1.5.yaml',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      return file;
    }
  }
  throw StateError(
    'Không tìm thấy openapi/openapi-v1.5.yaml từ thư mục ${Directory.current.path}',
  );
}

void main() {
  late Map<String, Object?> spec;
  late Map<String, Object?> paths;
  late Map<String, Object?> schemas;

  setUpAll(() {
    final file = _locateOpenApiV15Spec();
    final parsed = loadYaml(file.readAsStringSync());
    spec = _yamlToMap(parsed);
    paths = _yamlToMap(spec['paths']);
    final components = _yamlToMap(spec['components']);
    schemas = _yamlToMap(components['schemas']);
  });

  group('OpenAPI v1.5.0 ↔ drivo_api_client Contract Test', () {
    test(
      'khớp chuẩn OpenAPI 3.0.3 và phiên bản V1.5 (1.5.0, superset MVP)',
      () {
        expect(spec['openapi'], '3.0.3');
        final info = _yamlToMap(spec['info']);
        expect(info['version'], '1.5.0');
        expect(paths.length, greaterThanOrEqualTo(130));
      },
    );

    test('100% route MVP + V1.5 trong DrivoApiClient tồn tại trong openapi/openapi-v1.5.yaml', () {
      final combined = <String, List<String>>{
        ...DrivoApiClient.mobileOpenApiContract,
        ...DrivoApiClient.mobileV15OpenApiContract,
      };

      for (final entry in combined.entries) {
        final route = entry.key;
        final expectedMethods = entry.value;

        expect(
          paths.containsKey(route),
          isTrue,
          reason: 'Thiếu route $route trong openapi/openapi-v1.5.yaml',
        );
        final routeSpec = _yamlToMap(paths[route]);
        for (final method in expectedMethods) {
          expect(
            routeSpec.containsKey(method),
            isTrue,
            reason:
                'Thiếu HTTP method ${method.toUpperCase()} cho route $route trong OpenAPI v1.5.0',
          );
        }
      }
    });

    test('các schema V1.5 cốt lõi khớp required fields, tuân thủ PCI SAQ-A, Trust Score và cấm ngắt máy từ xa', () {
      final requiredSchemaFields = <String, List<String>>{
        'GuaranteeOptionsResponse': <String>[
          'vehicleId',
          'trustTier',
          'trustScoreMode',
          'bankDepositVnd',
          'preauthSupported',
          'preauthHoldAmountVnd',
          'preauthMaxHoldDays',
          'zeroDepositEligible',
          'fineHoldNote',
        ],
        'CreatePreauthSessionRequest': <String>[
          'bookingId',
          'holdAmountVnd',
          'purpose',
        ],
        'PreauthSessionResponse': <String>[
          'preauthId',
          'bookingId',
          'holdAmountVnd',
          'status',
          'hosted3ds2Url',
          'expiresAt',
          'maxHoldDays',
        ],
        'TrustScoreProfile': <String>[
          'userId',
          'score',
          'tier',
          'mode',
          'depositFactor',
          'maxVehicleValueVnd',
          'criteria',
          'usesExternalCreditData',
        ],
        'ValidateVoucherResponse': <String>[
          'valid',
          'discountVnd',
          'cm2GuardPassed',
          'fraudBlocked',
        ],
        'OfferRecord': <String>[
          'offerId',
          'vehicleId',
          'renterId',
          'status',
          'proposedDailyRateVnd',
          'rentalDays',
        ],
        'MicroClaimRecord': <String>[
          'claimId',
          'bookingId',
          'status',
          'claimedAmountVnd',
          'escalatedToDispute',
        ],
        'TheftRiskEvaluation': <String>[
          'vehicleId',
          'riskScore',
          'level',
          'remoteEngineCutoffAllowed',
          'smsFallbackTriggered',
          'processedAt',
        ],
      };

      for (final entry in requiredSchemaFields.entries) {
        final schema = _yamlToMap(schemas[entry.key]);
        final requiredList = (schema['required']! as List<Object?>)
            .cast<String>();
        for (final field in entry.value) {
          expect(
            requiredList,
            contains(field),
            reason: 'Schema ${entry.key} thiếu trường required "$field"',
          );
        }
      }

      // Bất biến PCI DSS SAQ-A: CreatePreauthSessionRequest không có trường pan/cardNumber/cvv.
      final preauthReqProps = _yamlToMap(
        _yamlToMap(schemas['CreatePreauthSessionRequest'])['properties'],
      );
      expect(preauthReqProps.containsKey('cardNumber'), isFalse);
      expect(preauthReqProps.containsKey('pan'), isFalse);
      expect(preauthReqProps.containsKey('cvv'), isFalse);

      // Bất biến Trust Score (BR-11): không dùng dữ liệu CIC/BHXH bên ngoài.
      final trustProps = _yamlToMap(
        _yamlToMap(schemas['TrustScoreProfile'])['properties'],
      );
      final extCredit = _yamlToMap(trustProps['usesExternalCreditData']);
      expect(extCredit['enum'], <Object?>[false]);

      // Bất biến An toàn (WS 5): cấm ngắt máy xe từ xa.
      final theftProps = _yamlToMap(
        _yamlToMap(schemas['TheftRiskEvaluation'])['properties'],
      );
      final remoteCutoff = _yamlToMap(theftProps['remoteEngineCutoffAllowed']);
      expect(remoteCutoff['enum'], <Object?>[false]);
    });

    test('DTO V1.5 parse đúng payload chuẩn OpenAPI v1.5.0', () {
      final options = GuaranteeOptionsResponseDto.fromJson(<String, Object?>{
        'vehicleId': 'veh_1',
        'trustTier': 'S',
        'trustScoreMode': 'LIVE_MODE',
        'bankDepositVnd': 0,
        'preauthSupported': true,
        'preauthHoldAmountVnd': 5000000,
        'preauthMaxHoldDays': 7,
        'zeroDepositEligible': true,
        'fineHoldNote': 'Cọc phạt nguội 30 ngày giữ riêng qua TGTT.',
      });
      expect(options.trustTier, 'S');
      expect(options.preauthMaxHoldDays, 7);
      expect(options.zeroDepositEligible, isTrue);

      final voucher = ValidateVoucherResponseDto.fromJson(<String, Object?>{
        'valid': true,
        'discountVnd': 150000,
        'cm2GuardPassed': true,
        'fraudBlocked': false,
      });
      expect(voucher.valid, isTrue);
      expect(voucher.discountVnd, 150000);
    });
  });
}
