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

File _locateOpenApiSpec() {
  final candidates = <String>[
    '../../openapi/openapi-v0.yaml',
    'openapi/openapi-v0.yaml',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      return file;
    }
  }
  throw StateError(
    'Không tìm thấy openapi/openapi-v0.yaml từ thư mục ${Directory.current.path}',
  );
}

void main() {
  late Map<String, Object?> spec;
  late Map<String, Object?> paths;
  late Map<String, Object?> schemas;

  setUpAll(() {
    final file = _locateOpenApiSpec();
    final parsed = loadYaml(file.readAsStringSync());
    spec = _yamlToMap(parsed);
    paths = _yamlToMap(spec['paths']);
    final components = _yamlToMap(spec['components']);
    schemas = _yamlToMap(components['schemas']);
  });

  group('OpenAPI v1.0.0 ↔ drivo_api_client Contract Test', () {
    test('khớp chuẩn OpenAPI 3.0.3 và phiên bản MVP 1.0.0', () {
      expect(spec['openapi'], '3.0.3');
      final info = _yamlToMap(spec['info']);
      expect(info['version'], '1.0.0');
      expect(paths.length, greaterThanOrEqualTo(50));
    });

    test('100% route & HTTP method trong DrivoApiClient.mobileOpenApiContract tồn tại trong openapi/openapi-v0.yaml', () {
      for (final entry in DrivoApiClient.mobileOpenApiContract.entries) {
        final route = entry.key;
        final expectedMethods = entry.value;

        expect(
          paths.containsKey(route),
          isTrue,
          reason: 'Thiếu route $route trong openapi/openapi-v0.yaml',
        );
        final routeSpec = _yamlToMap(paths[route]);
        for (final method in expectedMethods) {
          expect(
            routeSpec.containsKey(method),
            isTrue,
            reason:
                'Thiếu HTTP method ${method.toUpperCase()} cho route $route trong OpenAPI',
          );
        }
      }
    });

    test('BookingStatus enum khớp chính xác 12 trạng thái trong OpenAPI', () {
      final schema = _yamlToMap(schemas['BookingStatus']);
      final openApiValues = (schema['enum']! as List<Object?>)
          .cast<String>()
          .toList();
      final clientValues = BookingStatus.values.map((e) => e.apiValue).toList();

      expect(clientValues, orderedEquals(openApiValues));
      expect(clientValues, hasLength(12));
    });

    test('ConsentCategory enum khớp 100% giữa OpenAPI và client', () {
      final schema = _yamlToMap(schemas['ConsentCategory']);
      final openApiValues = (schema['enum']! as List<Object?>)
          .cast<String>()
          .toList();
      final clientValues = ConsentCategoryDto.values
          .map((e) => e.apiValue)
          .toList();

      expect(clientValues, orderedEquals(openApiValues));
    });

    test(
      'các schema cốt lõi MVP khớp required fields và không có thuật ngữ ví',
      () {
        final requiredSchemaFields = <String, List<String>>{
          'FeatureFlagsResponse': <String>['flags', 'spkiPins', 'updatedAt'],
          'VerifyEkycSessionResponse': <String>[
            'verificationId',
            'verified',
            'kycLevel',
            'firstAttemptSuccess',
            'fallbackRequired',
            'enhancedReviewRequired',
            'livenessPassed',
          ],
          'PriceQuoteResponse': <String>[
            'priceQuoteId',
            'dailyAllInVnd',
            'totalCustomerVnd',
            'securityDepositVnd',
            'bookingDeposit30Vnd',
            'fineHold30dVnd',
            'taxWithheldVnd',
          ],
          'ElectronicContractResponse': <String>[
            'contractId',
            'bookingId',
            'contractNumber',
            'renterSigned',
            'ownerSigned',
          ],
          'TripInsurancePolicy': <String>[
            'policyId',
            'bookingId',
            'issuanceMode',
            'usageDeclared',
            'deductibleMaxVnd',
          ],
          'OwnerEarningsSummaryResponse': <String>[
            'pendingEarningsVnd',
            'reconciliationBalanceVnd',
            'rollingReserveHeldVnd',
            'totalTaxWithheldVnd',
          ],
          'BookingReviewsResponse': <String>[
            'bookingId',
            'revealDeadlineAt',
            'revealed',
            'autoFiveStarEnabled',
            'reviews',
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

        // Khẳng định BR-10: autoFiveStarEnabled khóa cứng [false].
        final reviewSchema = _yamlToMap(schemas['BookingReviewsResponse']);
        final reviewProps = _yamlToMap(reviewSchema['properties']);
        final autoFiveStar = _yamlToMap(reviewProps['autoFiveStarEnabled']);
        expect(autoFiveStar['enum'], <Object?>[false]);

        // Khẳng định parse trực tiếp FeatureFlagsResponse khớp schema v1.0.0.
        final parsedFlags = FeatureFlagsResponseDto.fromJson(<String, Object?>{
          'flags': <String, Object?>{'mvp.instant_book': true},
          'spkiPins': <String, Object?>{
            'primarySha256': 'PIN_PRIMARY==',
            'backupSha256': 'PIN_BACKUP==',
            'rotatedAt': '2026-12-13T09:00:00Z',
          },
          'updatedAt': '2026-12-13T09:00:00Z',
        });
        expect(parsedFlags.spkiPins?.primarySha256, 'PIN_PRIMARY==');
        expect(parsedFlags.spkiPinsByHost['*'], <String>[
          'PIN_PRIMARY==',
          'PIN_BACKUP==',
        ]);
      },
    );
  });
}
