import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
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

File _locateCanonicalOpenApiSpec() {
  final candidates = <String>[
    '../../openapi/openapi.yaml',
    'openapi/openapi.yaml',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      return file;
    }
  }
  throw StateError(
    'Không tìm thấy openapi/openapi.yaml từ thư mục ${Directory.current.path}',
  );
}

Uint8List _derElement(int tag, List<int> content) {
  final len = content.length;
  final header = <int>[tag];
  if (len < 0x80) {
    header.add(len);
  } else if (len <= 0xFF) {
    header.addAll(<int>[0x81, len]);
  } else {
    header.addAll(<int>[0x82, (len >> 8) & 0xFF, len & 0xFF]);
  }
  return Uint8List.fromList(<int>[...header, ...content]);
}

/// Tạo bản DER X.509 tối giản chuẩn cấu trúc RFC 5280 để kiểm thử trích xuất ASN.1 SPKI.
Uint8List _buildSyntheticX509WithSpki(Uint8List spkiDer) {
  final version = _derElement(0xA0, _derElement(0x02, <int>[0x02]));
  final serial = _derElement(0x02, <int>[0x01, 0x02, 0x03]);
  final signatureAlg = _derElement(0x30, <int>[0x06, 0x03, 0x55, 0x04, 0x03]);
  final issuer = _derElement(0x30, <int>[0x31, 0x00]);
  final validity = _derElement(0x30, <int>[0x05, 0x00]);
  final subject = _derElement(0x30, <int>[0x31, 0x00]);
  final tbs = _derElement(0x30, <int>[
    ...version,
    ...serial,
    ...signatureAlg,
    ...issuer,
    ...validity,
    ...subject,
    ...spkiDer,
  ]);
  final sigValue = _derElement(0x03, <int>[0x00, 0xAA, 0xBB]);
  return _derElement(0x30, <int>[...tbs, ...signatureAlg, ...sigValue]);
}

void main() {
  late Map<String, Object?> spec;
  late Map<String, Object?> paths;
  late Map<String, Object?> schemas;

  setUpAll(() {
    final file = _locateCanonicalOpenApiSpec();
    final parsed = loadYaml(file.readAsStringSync());
    spec = _yamlToMap(parsed);
    paths = _yamlToMap(spec['paths']);
    final components = _yamlToMap(spec['components']);
    schemas = _yamlToMap(components['schemas']);
  });

  group('Canonical OpenAPI (openapi/openapi.yaml) ↔ drivo_api_client Contract Test', () {
    test('khớp chuẩn OpenAPI 3.0.3, info.version 2.0.0 và hợp nhất toàn bộ MVP + V1.5 + V2.0 + Phase 4', () {
      expect(spec['openapi'], '3.0.3');
      final info = _yamlToMap(spec['info']);
      expect(info['version'], '2.0.0');
      expect(paths.length, greaterThanOrEqualTo(198));
      expect(schemas.length, greaterThanOrEqualTo(190));
    });

    test('100% route MVP + V1.5 + V2.0 trong DrivoApiClient tồn tại với đúng HTTP method trong openapi/openapi.yaml', () {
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
          reason: 'Thiếu route $route trong canonical openapi/openapi.yaml',
        );
        final routeSpec = _yamlToMap(paths[route]);
        for (final method in expectedMethods) {
          expect(
            routeSpec.containsKey(method),
            isTrue,
            reason:
                'Thiếu HTTP method ${method.toUpperCase()} cho route $route trong canonical openapi/openapi.yaml',
          );
        }
      }
    });

    test('bao phủ đầy đủ các tuyến đường & schema Phase 4 (SRE Probes, 6 Invariants, JIT PII, Append-only Audit)', () {
      const phase4Routes = <String, List<String>>{
        '/health/live': <String>['get'],
        '/health/ready': <String>['get'],
        '/metrics': <String>['get'],
        '/admin/observability/invariants': <String>['get'],
        '/admin/observability/verify-invariants': <String>['post'],
        '/admin/pii-reveal': <String>['post'],
        '/admin/bookings/{bookingId}/emergency-phone-reveal': <String>['post'],
        '/admin/pii-reveal/audit-logs/{auditId}': <String>['delete'],
      };

      for (final entry in phase4Routes.entries) {
        expect(
          paths.containsKey(entry.key),
          isTrue,
          reason: 'Thiếu tuyến Phase 4 ${entry.key} trong openapi/openapi.yaml',
        );
        final routeSpec = _yamlToMap(paths[entry.key]);
        for (final method in entry.value) {
          expect(
            routeSpec.containsKey(method),
            isTrue,
            reason:
                'Thiếu method ${method.toUpperCase()} cho ${entry.key} trong openapi/openapi.yaml',
          );
        }
      }

      // Xác minh đủ 6 mã Continuous Invariant Verifier.
      final invariantEnum =
          (_yamlToMap(schemas['InvariantCode'])['enum']! as List<Object?>)
              .cast<String>();
      expect(
        invariantEnum,
        containsAll(<String>[
          'LEDGER_IMBALANCE',
          'PSP_RECONCILIATION_DRIFT',
          'TAX_ENGINE_DRIFT',
          'IOT_KEYLESS_SLA_BREACH',
          'SOC_L4_SLA_BREACH',
          'FINE_SUPPORT_CIRCUIT_TRIP',
        ]),
      );

      // Xác minh required fields trên HealthProbeResponse, ReadinessProbeResponse & EmergencyPhoneReveal.
      for (final entry in const <String, List<String>>{
        'HealthProbeResponse': <String>[
          'status',
          'service',
          'uptimeSeconds',
          'serverTimestamp',
        ],
        'ReadinessProbeResponse': <String>[
          'status',
          'checks',
          'serverTimestamp',
        ],
        'ObservabilityInvariantsReport': <String>[
          'overallHealthy',
          'checkedAt',
          'breachCount',
          'invariants',
          'alerts',
        ],
        'EmergencyPhoneRevealRequest': <String>[
          'reasonCode',
          'ticketId',
          'reason',
          'targetParty',
        ],
        'EmergencyPhoneRevealResponse': <String>[
          'auditId',
          'bookingId',
          'targetParty',
          'phoneNumber',
          'expiresInSeconds',
          'expiresAt',
          'loggedAt',
        ],
      }.entries) {
        final schema = _yamlToMap(schemas[entry.key]);
        final requiredFields = (schema['required']! as List<Object?>)
            .cast<String>();
        expect(requiredFields, containsAll(entry.value));
      }

      // Bảo toàn bất biến pháp lý & an toàn trong đặc tả canonical.
      for (final route in paths.keys) {
        final lower = route.toLowerCase();
        expect(lower.contains('cutoff'), isFalse);
        expect(lower.contains('kill-switch'), isFalse);
        expect(lower.contains('immobilize'), isFalse);
      }
      final reviewProps = _yamlToMap(
        _yamlToMap(schemas['BookingReviewsResponse'])['properties'],
      );
      expect(_yamlToMap(reviewProps['autoFiveStarEnabled'])['enum'], <Object?>[
        false,
      ]);
    });
  });

  group('SpkiPinningConfigurator Phase 4 ASN.1 SPKI & Rotation', () {
    test('trích xuất đúng SubjectPublicKeyInfo (SPKI) từ X.509 DER và tính SHA-256 base64', () {
      final spkiPayload = _derElement(0x30, <int>[
        0x30, 0x05, 0x06, 0x03, 0x2B, 0x65, 0x70, // OID Ed25519
        0x03, 0x05, 0x00, 0x11, 0x22, 0x33, 0x44, // Public key bit string
      ]);
      final certDer = _buildSyntheticX509WithSpki(spkiPayload);

      final extracted = SpkiPinningConfigurator.tryExtractSpkiDerBytes(certDer);
      expect(extracted, isNotNull);
      expect(extracted, orderedEquals(spkiPayload));

      final expectedPin = base64Encode(sha256.convert(spkiPayload).bytes);
      expect(
        SpkiPinningConfigurator.computeSpkiPinFromDer(certDer),
        expectedPin,
      );

      // Thông báo rotation listener khi Remote Config xoay vòng pin.
      var listenerInvoked = 0;
      final configurator = SpkiPinningConfigurator(
        initialPinsByHost: <String, SpkiPinSet>{
          'api.drivo.vn': SpkiPinSet(primaryPinSha256: expectedPin),
        },
      )..addRotationListener((_) => listenerInvoked++);

      expect(configurator.verifyPin('api.drivo.vn', expectedPin), isTrue);
      configurator.rotatePinsForHost(
        'ws.drivo.vn',
        SpkiPinSet(primaryPinSha256: expectedPin, version: 'rc-ws-v2'),
      );
      expect(listenerInvoked, 1);
      expect(configurator.rotationCount, 1);
      expect(configurator.verifyPin('ws.drivo.vn', expectedPin), isTrue);
    });
  });
}
