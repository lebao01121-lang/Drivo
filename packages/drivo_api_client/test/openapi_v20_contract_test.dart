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

File _locateOpenApiV20Spec() {
  final candidates = <String>[
    '../../openapi/openapi-v2.0.yaml',
    'openapi/openapi-v2.0.yaml',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      return file;
    }
  }
  throw StateError(
    'Không tìm thấy openapi/openapi-v2.0.yaml từ thư mục ${Directory.current.path}',
  );
}

void main() {
  late Map<String, Object?> spec;
  late Map<String, Object?> paths;
  late Map<String, Object?> schemas;

  setUpAll(() {
    final file = _locateOpenApiV20Spec();
    final parsed = loadYaml(file.readAsStringSync());
    spec = _yamlToMap(parsed);
    paths = _yamlToMap(spec['paths']);
    final components = _yamlToMap(spec['components']);
    schemas = _yamlToMap(components['schemas']);
  });

  group('OpenAPI v2.0.0 ↔ drivo_api_client Contract Test', () {
    test(
      'khớp chuẩn OpenAPI 3.0.3 và phiên bản V2.0 (2.0.0, superset MVP + V1.5)',
      () {
        expect(spec['openapi'], '3.0.3');
        final info = _yamlToMap(spec['info']);
        expect(info['version'], '2.0.0');
        expect(paths.length, greaterThanOrEqualTo(185));
      },
    );

    test('100% route MVP + V1.5 + V2.0 trong DrivoApiClient tồn tại trong openapi/openapi-v2.0.yaml', () {
      final combined = <String, List<String>>{
        ...DrivoApiClient.mobileOpenApiContract,
        ...DrivoApiClient.mobileV15OpenApiContract,
        ...DrivoApiClient.mobileV20OpenApiContract,
      };

      for (final entry in combined.entries) {
        final route = entry.key;
        final expectedMethods = entry.value;

        expect(
          paths.containsKey(route),
          isTrue,
          reason: 'Thiếu route $route trong openapi/openapi-v2.0.yaml',
        );
        final routeSpec = _yamlToMap(paths[route]);
        for (final method in expectedMethods) {
          expect(
            routeSpec.containsKey(method),
            isTrue,
            reason:
                'Thiếu HTTP method ${method.toUpperCase()} cho route $route trong OpenAPI v2.0.0',
          );
        }
      }
    });

    test('các schema V2.0 cốt lõi khớp required fields và bảo toàn bất biến an toàn/pháp lý', () {
      final requiredSchemaFields = <String, List<String>>{
        'Tier2OfflineAccessToken': <String>[
          'tokenSerial',
          'bookingId',
          'devicePublicKeyFingerprint',
          'iotBoxId',
          'ed25519SignatureHex',
          'remoteEngineCutoffAllowed',
        ],
        'KeylessFallbackResponse': <String>[
          'fallbackId',
          'bookingId',
          'nextTier',
          'techSupportTicketId',
          'techSlaMinutes',
        ],
        'OfflineBasementSyncRequest': <String>[
          'bookingId',
          'photoMediaIds',
          'odoKm',
          'payloadSha256',
          'monotonicTimestampMs',
          'hardwareSignatureBase64',
          'boxAckSignatureBase64',
        ],
        'DualGpsHealthReport': <String>[
          'vehicleId',
          'trackingMode',
          'refreshIntervalMinutes',
          'hiddenLocationRedacted',
          'remoteEngineCutoffAllowed',
        ],
        'ChauffeurBookingRecord': <String>[
          'chauffeurBookingId',
          'transportVehicleId',
          'driverId',
          'plateColor',
          'passengerManifest',
          'electronicTransportContractRef',
          'allInTotalVnd',
        ],
        'EmptyLegListing': <String>[
          'emptyLegId',
          'bookingMode',
          'matchingMode',
          'charterPriceVnd',
        ],
        'TrustScoreMlProfile': <String>[
          'userId',
          'mode',
          'topReasonCodes',
          'labeledCompletedTripsCount',
          'minLabeledTripsRequired',
          'usesExternalCreditData',
          'usesBhxhData',
        ],
        'DynamicPricingSuggestion': <String>[
          'vehicleId',
          'suggestedDailyRateVnd',
          'ownerMinFloorVnd',
          'ownerMaxCeilingVnd',
          'clampedToOwnerBounds',
          'frozenOnBooking',
        ],
        'EvOemTelemetryResponse': <String>[
          'vehicleId',
          'source',
          'socPercent',
          'estimatedRangeKm',
          'chargingStatus',
          'freeChargingPromoBadgeAllowed',
        ],
        'PassportIcaoVerifyResponse': <String>[
          'verificationId',
          'passportMaskedNumber',
          'nationalityIso3',
          'icao9303Verified',
          'passiveAuthPassed',
        ],
        'InternationalLicenseCheckResponse': <String>[
          'selfDriveEligible',
          'licenseType',
          'reasonCode',
          'explanationEn',
          'explanationVi',
          'chauffeurRedirectCta',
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

      // Bất biến an toàn: KHÔNG có bất kỳ đường dẫn ngắt máy từ xa nào.
      for (final route in paths.keys) {
        final lower = route.toLowerCase();
        expect(lower.contains('cutoff'), isFalse);
        expect(lower.contains('kill-switch'), isFalse);
        expect(lower.contains('immobilize'), isFalse);
      }

      // Bất biến EV: freeChargingPromoBadgeAllowed == false.
      final evProps = _yamlToMap(
        _yamlToMap(schemas['EvOemTelemetryResponse'])['properties'],
      );
      expect(
        _yamlToMap(evProps['freeChargingPromoBadgeAllowed'])['enum'],
        <Object?>[false],
      );

      // Bất biến Trust Score ML: KHÔNG dùng CIC / BHXH.
      final mlProps = _yamlToMap(
        _yamlToMap(schemas['TrustScoreMlProfile'])['properties'],
      );
      expect(_yamlToMap(mlProps['usesExternalCreditData'])['enum'], <Object?>[
        false,
      ]);
      expect(_yamlToMap(mlProps['usesBhxhData'])['enum'], <Object?>[false]);
    });

    test('DTO V2.0 parse chính xác payload chuẩn OpenAPI v2.0.0', () {
      final token = Tier2OfflineAccessTokenDto.fromJson(<String, Object?>{
        'tokenSerial': 'tkn_v20_001',
        'bookingId': 'bk_v20_001',
        'userId': 'usr_renter_1',
        'devicePublicKeyFingerprint': 'sha256_fp_abc',
        'vehicleId': 'veh_sgn_vf8',
        'iotBoxId': 'iot_box_01',
        'validFrom': '2026-12-13T08:00:00Z',
        'validUntil': '2026-12-15T08:00:00Z',
        'permissions': <String>['UNLOCK', 'LOCK', 'STATUS'],
        'payloadCanonical': '{"serial":"tkn_v20_001"}',
        'ed25519SignatureHex': 'deadbeef001122',
        'serverPublicKeyPem': '-----BEGIN PUBLIC KEY-----',
        'revoked': false,
        'remoteEngineCutoffAllowed': false,
      });
      expect(token.tokenSerial, 'tkn_v20_001');
      expect(token.remoteEngineCutoffAllowed, isFalse);

      final idp = InternationalLicenseCheckResponseDto.fromJson(
        <String, Object?>{
          'selfDriveEligible': false,
          'licenseType': 'GENEVA_1949_IDP',
          'reasonCode': 'GENEVA_1949_NOT_RECOGNIZED_IN_VIETNAM',
          'explanationEn': 'Only Vienna 1968 IDP is recognized in Vietnam.',
          'explanationVi': 'Việt Nam chỉ công nhận IDP Công ước Vienna 1968.',
          'chauffeurRedirectCta': <String, Object?>{
            'route': '/r/chauffeur',
            'labelEn': 'Book Chauffeur Service',
          },
        },
      );
      expect(idp.selfDriveEligible, isFalse);
      expect(idp.chauffeurRedirectCta['route'], '/r/chauffeur');

      final ml = TrustScoreMlProfileDto.fromJson(<String, Object?>{
        'userId': 'usr_1',
        'mode': 'CHAMPION_CHALLENGER_SHADOW',
        'riskProbability': 0.08,
        'mlNormalizedScore': 88,
        'mlTier': 'A',
        'ruleBasedV1Score': 85,
        'ruleBasedV1Tier': 'A',
        'effectiveScore': 85,
        'effectiveTier': 'A',
        'topReasonCodes': <Map<String, Object?>>[
          <String, Object?>{
            'code': 'ON_TIME_HISTORY',
            'impactDirection': 'POSITIVE',
            'weightContribution': 0.34,
            'labelVi': 'Lịch sử trả xe đúng giờ cao',
            'labelEn': 'Strong on-time return record',
          },
        ],
        'labeledCompletedTripsCount': 6420,
        'minLabeledTripsRequired': 10000,
        'usesExternalCreditData': false,
        'usesBhxhData': false,
        'law91AppealEndpoint': '/v1/trust-score/appeals',
      });
      expect(ml.topReasonCodes.length, 1);
      expect(ml.usesExternalCreditData, isFalse);
    });
  });
}
