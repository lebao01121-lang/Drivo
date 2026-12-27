import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:test/test.dart';

typedef _AdapterHandler = Future<ResponseBody> Function(
  RequestOptions options,
  int callIndex,
);

final class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this._handler);

  final _AdapterHandler _handler;
  final List<RequestOptions> capturedRequests = <RequestOptions>[];
  int _callCount = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (cancelFuture != null) {
      var cancelled = false;
      unawaited(cancelFuture.then((_) => cancelled = true));
      if (cancelled) {
        throw DioException.requestCancelled(
          requestOptions: options,
          reason: 'cancelled',
        );
      }
    }
    capturedRequests.add(options);
    _callCount++;
    return _handler(options, _callCount);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(
  Map<String, Object?> payload, {
  int statusCode = 200,
}) {
  return ResponseBody.fromString(
    jsonEncode(payload),
    statusCode,
    headers: const <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

void main() {
  group('AuthRefreshInterceptor', () {
    test('gom hàng đợi khi nhiều request song song gặp 401 và chỉ gọi refresh đúng 1 lần', () async {
      final store = InMemoryAuthTokenStore(
        initial: const AuthSessionTokens(
          accessToken: 'expired-access-token',
          refreshToken: 'valid-refresh-token',
        ),
      );

      final adapter = _FakeHttpClientAdapter((options, _) async {
        final auth = options.headers['Authorization'] as String?;
        if (auth == 'Bearer fresh-access-token') {
          return _jsonResponse(<String, Object?>{
            'ok': true,
            'path': options.path,
          });
        }
        return _jsonResponse(<String, Object?>{
          'code': 'TOKEN_EXPIRED',
          'message': 'Expired',
        }, statusCode: 401);
      });

      final dio = Dio(BaseOptions(baseUrl: 'https://api-dev.drivo.vn/v1'))
        ..httpClientAdapter = adapter;

      var refreshExecutions = 0;
      final client = DrivoApiClient(
        config: const DrivoApiConfig(baseUrl: 'https://api-dev.drivo.vn/v1'),
        dio: dio,
        tokenStore: store,
        enableLogging: false,
        onRefreshToken: (refreshToken) async {
          refreshExecutions++;
          expect(refreshToken, 'valid-refresh-token');
          await Future<void>.delayed(const Duration(milliseconds: 40));
          return const AuthSessionTokens(
            accessToken: 'fresh-access-token',
            refreshToken: 'rotated-refresh-token',
          );
        },
      );

      final responses = await Future.wait<Response<Object?>>(
        List<Future<Response<Object?>>>.generate(
          5,
          (index) => client.dio.get<Object?>('/bookings/bk_$index'),
        ),
      );

      expect(refreshExecutions, 1);
      expect(client.authRefreshInterceptor.refreshCallsCount, 1);
      expect(responses, hasLength(5));
      for (final response in responses) {
        expect(response.statusCode, 200);
        final data = response.data! as Map<String, Object?>;
        expect(data['ok'], isTrue);
      }
      expect(await store.readAccessToken(), 'fresh-access-token');
      expect(await store.readRefreshToken(), 'rotated-refresh-token');
    });

    test(
      'xóa phiên và trả lỗi sạch cho mọi request đang chờ khi refresh thất bại',
      () async {
        final store = InMemoryAuthTokenStore(
          initial: const AuthSessionTokens(
            accessToken: 'expired-access-token',
            refreshToken: 'revoked-refresh-token',
          ),
        );

        final adapter = _FakeHttpClientAdapter((options, _) async {
          return _jsonResponse(<String, Object?>{
            'code': 'UNAUTHORIZED',
            'message': 'Session expired',
          }, statusCode: 401);
        });

        final dio = Dio(BaseOptions(baseUrl: 'https://api-dev.drivo.vn/v1'))
          ..httpClientAdapter = adapter;

        var refreshFailedCount = 0;
        final client = DrivoApiClient(
          config: const DrivoApiConfig(baseUrl: 'https://api-dev.drivo.vn/v1'),
          dio: dio,
          tokenStore: store,
          enableLogging: false,
          onRefreshToken: (_) async {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            return null;
          },
          onRefreshFailed: () async {
            refreshFailedCount++;
          },
        );

        final results = await Future.wait<Result<BookingResponseDto>>(
          <Future<Result<BookingResponseDto>>>[
            client.getBooking('bk_1'),
            client.getBooking('bk_2'),
            client.getBooking('bk_3'),
          ],
        );

        expect(client.authRefreshInterceptor.refreshCallsCount, 1);
        expect(refreshFailedCount, 1);
        expect(await store.readAccessToken(), isNull);
        for (final result in results) {
          expect(result.isFailure, isTrue);
          final failure = (result as FailureResult<BookingResponseDto>).error;
          expect(failure, isA<UnauthorizedFailure>());
        }
      },
    );
  });

  group('IdempotencyKeyInterceptor', () {
    test('tự động gắn UUID v4 Idempotency-Key cho POST/PUT/PATCH/DELETE và không gắn cho GET', () async {
      final adapter = _FakeHttpClientAdapter(
        (options, _) async => _jsonResponse(<String, Object?>{'ok': true}),
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://api-dev.drivo.vn/v1'))
        ..httpClientAdapter = adapter;

      final generatedKeys = <String>[
        '11111111-1111-4111-8111-111111111111',
        '22222222-2222-4222-8222-222222222222',
        '33333333-3333-4333-8333-333333333333',
        '44444444-4444-4444-8444-444444444444',
      ];
      var nextIndex = 0;

      final client = DrivoApiClient(
        config: const DrivoApiConfig(baseUrl: 'https://api-dev.drivo.vn/v1'),
        dio: dio,
        enableLogging: false,
        idempotencyKeyGenerator: () => generatedKeys[nextIndex++],
      );

      await client.dio.get<Object?>('/system-configs');
      await client.dio.post<Object?>('/bookings');
      await client.dio.put<Object?>('/users/me/consents');
      await client.dio.patch<Object?>('/vehicles/v1');
      await client.dio.delete<Object?>('/users/me');
      await client.dio.post<Object?>(
        '/payments/intents',
        options: Options(
          headers: const <String, Object?>{
            'idempotency-key': 'caller-supplied-key-001',
          },
        ),
      );

      expect(
        adapter.capturedRequests[0].headers[DrivoApiConfig
            .idempotencyKeyHeader],
        isNull,
      );
      expect(
        adapter.capturedRequests[1].headers[DrivoApiConfig
            .idempotencyKeyHeader],
        generatedKeys[0],
      );
      expect(
        adapter.capturedRequests[2].headers[DrivoApiConfig
            .idempotencyKeyHeader],
        generatedKeys[1],
      );
      expect(
        adapter.capturedRequests[3].headers[DrivoApiConfig
            .idempotencyKeyHeader],
        generatedKeys[2],
      );
      expect(
        adapter.capturedRequests[4].headers[DrivoApiConfig
            .idempotencyKeyHeader],
        generatedKeys[3],
      );
      expect(
        adapter.capturedRequests[5].headers['idempotency-key'],
        'caller-supplied-key-001',
      );
      expect(
        adapter.capturedRequests[5].headers[DrivoApiConfig
            .idempotencyKeyHeader],
        'caller-supplied-key-001',
      );
      expect(nextIndex, 4);
    });
  });

  group('SpkiPinningConfigurator', () {
    test('chấp nhận pin chính/dự phòng, từ chối pin lạ và hỗ trợ xoay vòng Remote Config', () {
      final events = <String>[];
      final configurator = SpkiPinningConfigurator(
        initialPinsByHost: <String, SpkiPinSet>{
          'api.drivo.vn': const SpkiPinSet(
            primaryPinSha256: 'PRIMARY_PIN_SHA256_BASE64==',
            backupPinsSha256: <String>['BACKUP_PIN_SHA256_BASE64=='],
            version: 'rc-2026-12-v1',
          ),
        },
        onPinEvaluated: (host, matched, version) {
          events.add('$host:$matched:$version');
        },
      );

      expect(
        configurator.verifyPin('api.drivo.vn', 'PRIMARY_PIN_SHA256_BASE64=='),
        isTrue,
      );
      expect(
        configurator.verifyPin('api.drivo.vn', 'BACKUP_PIN_SHA256_BASE64=='),
        isTrue,
      );
      expect(
        configurator.verifyPin('api.drivo.vn', 'ROGUE_MITM_PIN=='),
        isFalse,
      );
      expect(configurator.verifyPin('10.0.2.2', 'ANY_DEV_CERT'), isTrue);

      // Xoay vòng pin qua Remote Config mà không cần phát hành bản cập nhật app.
      configurator.applyRemoteConfigRotation(<String, SpkiPinSet>{
        'api.drivo.vn': const SpkiPinSet(
          primaryPinSha256: 'BACKUP_PIN_SHA256_BASE64==',
          backupPinsSha256: <String>['NEXT_ROTATED_PIN_2027=='],
          version: 'rc-2026-12-v2',
        ),
      });

      expect(
        configurator.verifyPin('api.drivo.vn', 'PRIMARY_PIN_SHA256_BASE64=='),
        isFalse,
      );
      expect(
        configurator.verifyPin('api.drivo.vn', 'NEXT_ROTATED_PIN_2027=='),
        isTrue,
      );
      expect(events.last, 'api.drivo.vn:true:rc-2026-12-v2');
    });
  });

  group('RedactedLoggingInterceptor', () {
    test('che toàn bộ PII (CCCD, SĐT, email, token, header xác thực) qua PiiRedactor', () async {
      final logs = <String>[];
      final adapter = _FakeHttpClientAdapter(
        (options, _) async => _jsonResponse(<String, Object?>{
          'status': 'ok',
          'phone': '0901234567',
          'cccd': '079200012345',
          'note': 'Khách minh.nguyen@drivo.vn gọi 0901234567',
        }),
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://api-dev.drivo.vn/v1'))
        ..httpClientAdapter = adapter;

      final client = DrivoApiClient(
        config: const DrivoApiConfig(baseUrl: 'https://api-dev.drivo.vn/v1'),
        dio: dio,
        tokenStore: InMemoryAuthTokenStore(
          initial: const AuthSessionTokens(
            accessToken: 'super-sensitive-jwt-token',
            refreshToken: 'refresh-value',
          ),
        ),
        enableLogging: true,
        logSink: logs.add,
      );

      await client.dio.post<Object?>(
        '/ekyc/verify-session',
        data: <String, Object?>{
          'cccd': '079200012345',
          'phone_number': '0901234567',
          'bank_account': '0071001234567',
          'contact': 'khach@example.com',
        },
      );

      final combined = logs.join('\n');
      expect(logs, isNotEmpty);
      expect(combined, isNot(contains('079200012345')));
      expect(combined, isNot(contains('0901234567')));
      expect(combined, isNot(contains('0071001234567')));
      expect(combined, isNot(contains('khach@example.com')));
      expect(combined, isNot(contains('minh.nguyen@drivo.vn')));
      expect(combined, isNot(contains('super-sensitive-jwt-token')));
      expect(combined, contains('[REDACTED]'));
      expect(combined, contains('[REDACTED_EMAIL]'));
      expect(combined, contains('[REDACTED_NUMBER]'));
    });

    test(
      'tắt hoàn toàn ghi log khi enabled = false (chế độ release)',
      () async {
        final logs = <String>[];
        final adapter = _FakeHttpClientAdapter(
          (options, _) async =>
              _jsonResponse(<String, Object?>{'status': 'ok'}),
        );
        final dio = Dio(BaseOptions(baseUrl: 'https://api.drivo.vn/v1'))
          ..httpClientAdapter = adapter;

        final client = DrivoApiClient(
          config: const DrivoApiConfig(baseUrl: 'https://api.drivo.vn/v1'),
          dio: dio,
          enableLogging: false,
          logSink: logs.add,
        );

        await client.dio.get<Object?>('/health');
        expect(logs, isEmpty);
      },
    );
  });

  group('Typed OpenAPI v0 endpoints', () {
    test('parse đúng DTO cho system-configs, eKYC, quote, booking, payment & handover', () async {
      final nowIso = DateTime.utc(2026, 12, 13, 9, 0, 0).toIso8601String();
      final adapter = _FakeHttpClientAdapter((options, _) async {
        return switch (options.path) {
          '/system-configs' => _jsonResponse(<String, Object?>{
            'version': '2026.12.13',
            'updatedAt': nowIso,
            'configs': <String, Object?>{
              'tax_rate_total': 0.10,
              'booking_hold_ttl_minutes': 15,
            },
          }),
          '/ekyc/verify-session' => _jsonResponse(<String, Object?>{
            'verificationId': 'ver_001',
            'verified': true,
            'kycLevel': 'NFC_VERIFIED',
            'firstAttemptSuccess': true,
            'fallbackRequired': false,
            'livenessPassed': true,
            'maskedCccd': '079***8912',
            'serverTimestamp': nowIso,
          }),
          '/bookings' => _jsonResponse(<String, Object?>{
            'id': 'bk_001',
            'vehicleId': 'veh_001',
            'renterId': 'usr_r1',
            'ownerId': 'usr_o1',
            'status': 'PENDING_PAYMENT',
            'instantBook': true,
            'startAt': nowIso,
            'endAt': nowIso,
            'bufferedStartAt': nowIso,
            'bufferedEndAt': nowIso,
            'totalCustomerVnd': 2970000,
            'securityDepositVnd': 5000000,
            'paidRentalVnd': 0,
            'paidDepositVnd': 0,
            'holdExpiresAt': nowIso,
            'auditLogs': <Object?>[
              <String, Object?>{
                'id': 'aud_1',
                'fromStatus': null,
                'toStatus': 'PENDING_PAYMENT',
                'actorType': 'RENTER',
                'reason': 'Booking created',
                'createdAt': nowIso,
              },
            ],
          }, statusCode: 201),
          '/payments/intents' => _jsonResponse(<String, Object?>{
            'intentId': 'pi_001',
            'bookingId': 'bk_001',
            'paymentStep': 'BOOKING_DEPOSIT_30',
            'channel': 'VIETQR',
            'amountVnd': 891000,
            'status': 'PENDING_IPN',
            'vietQrPayload': '000201010212DRIVO_SANDBOX_QR',
            'returnDeepLink': 'drivo://payment/return?orderId=bk_001',
            'expiresAt': nowIso,
          }, statusCode: 201),
          '/payments/sandbox/trigger-ipn' => _jsonResponse(<String, Object?>{
            'accepted': true,
            'duplicate': false,
            'bookingId': 'bk_001',
            'bookingStatus': 'CONFIRMED',
            'ledgerJournalId': 'jrn_001',
          }),
          '/media/presigned-upload' => _jsonResponse(<String, Object?>{
            'mediaId': 'med_001',
            'bucket': 'drivo-evidence-worm',
            'objectKey': 'bk_001/FRONT.jpg',
            'uploadUrl':
                'http://localhost:9000/drivo-evidence-worm/bk_001/FRONT.jpg',
            'wormRetentionEnabled': true,
            'serverTimestamp': nowIso,
            'sha256Hash': 'abc123',
            'isMockedGps': false,
          }, statusCode: 201),
          _ => _jsonResponse(<String, Object?>{
            'error': 'not found',
          }, statusCode: 404),
        };
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3001/v1'))
        ..httpClientAdapter = adapter;
      final client = DrivoApiClient(
        config: const DrivoApiConfig(baseUrl: 'http://localhost:3001/v1'),
        dio: dio,
        enableLogging: false,
      );

      final cfgResult = await client.getSystemConfigs();
      expect(cfgResult.isSuccess, isTrue);
      final cfg = (cfgResult as Success<PublicSystemConfigResponseDto>).value;
      expect(cfg.readDouble(const <String>['tax_rate_total']), 0.10);
      expect(cfg.readInt(const <String>['booking_hold_ttl_minutes']), 15);

      final ekycResult = await client.verifyEkycSession(
        const VerifyEkycSessionRequestDto(
          vendorSessionToken: 'drivo_sandbox_nfc_ok_001',
          attemptNumber: 1,
          hardwareHasNfc: true,
          deviceModel: 'Samsung Galaxy A55',
          livenessScore: 0.98,
        ),
      );
      expect(ekycResult.isSuccess, isTrue);
      final ekyc = (ekycResult as Success<VerifyEkycSessionResponseDto>).value;
      expect(ekyc.kycLevel, 'NFC_VERIFIED');

      final bkResult = await client.createBooking(
        CreateBookingRequestDto(
          vehicleId: 'veh_001',
          priceQuoteId: 'qt_001',
          startAt: DateTime.utc(2026, 12, 20),
          endAt: DateTime.utc(2026, 12, 23),
          acceptedInsuranceExclusions: true,
        ),
      );
      expect(bkResult.isSuccess, isTrue);
      final booking = (bkResult as Success<BookingResponseDto>).value;
      expect(booking.status, BookingStatus.pendingPayment);
      expect(booking.auditLogs, hasLength(1));

      final intentResult = await client.createPaymentIntent(
        const CreatePaymentIntentRequestDto(
          bookingId: 'bk_001',
          paymentStep: 'BOOKING_DEPOSIT_30',
        ),
      );
      expect(intentResult.isSuccess, isTrue);
      final intent = (intentResult as Success<PaymentIntentResponseDto>).value;
      expect(intent.returnDeepLink, 'drivo://payment/return?orderId=bk_001');

      final ipnResult = await client.triggerSandboxIpn(
        const SandboxTriggerIpnRequestDto(
          intentId: 'pi_001',
          bookingId: 'bk_001',
          amountVnd: 891000,
        ),
      );
      expect(ipnResult.isSuccess, isTrue);
      final ipn = (ipnResult as Success<PspIpnResponseDto>).value;
      expect(ipn.bookingStatus, BookingStatus.confirmed);
      expect(ipn.ledgerJournalId, 'jrn_001');

      final uploadResult = await client.createPresignedUpload(
        const PresignedUploadRequestDto(
          bookingId: 'bk_001',
          checkpointCode: 'FRONT',
          contentType: 'image/jpeg',
          sha256Hash: 'abc123',
          isMockedGps: false,
        ),
      );
      expect(uploadResult.isSuccess, isTrue);
      final upload =
          (uploadResult as Success<PresignedUploadResponseDto>).value;
      expect(upload.wormRetentionEnabled, isTrue);
    });
  });
}
