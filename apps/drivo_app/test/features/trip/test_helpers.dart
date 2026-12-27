import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/core/security/security_guard.dart';
import 'package:local_auth/local_auth.dart';
import 'package:mocktail/mocktail.dart';

/// Adapter HTTP ngoại tuyến tức thì (0ms, không mở socket thật) dùng cho unit/widget test.
final class OfflineInstantHttpAdapter implements HttpClientAdapter {
  const OfflineInstantHttpAdapter();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Offline deterministic test adapter',
    );
  }

  @override
  void close({bool force = false}) {}
}

DrivoApiClient createOfflineTestApiClient() {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://offline.drivo.test/v1',
      connectTimeout: const Duration(milliseconds: 50),
      receiveTimeout: const Duration(milliseconds: 50),
    ),
  )..httpClientAdapter = const OfflineInstantHttpAdapter();

  return DrivoApiClient(
    config: const DrivoApiConfig(
      baseUrl: 'https://offline.drivo.test/v1',
      connectTimeout: Duration(milliseconds: 50),
      receiveTimeout: Duration(milliseconds: 50),
    ),
    dio: dio,
  );
}

final class _MockLocalAuthentication extends Mock
    implements LocalAuthentication {}

/// Tạo `BiometricReauthService` xác định tức thì cho unit & widget test (không treo MethodChannel).
BiometricReauthService createTestBiometricReauthService({
  bool authenticated = true,
}) {
  registerFallbackValue(const AuthenticationOptions());
  final mockAuth = _MockLocalAuthentication();
  when(() => mockAuth.canCheckBiometrics).thenAnswer((_) async => true);
  when(() => mockAuth.isDeviceSupported()).thenAnswer((_) async => true);
  when(
    () => mockAuth.authenticate(
      localizedReason: any(named: 'localizedReason'),
      options: any(named: 'options'),
    ),
  ).thenAnswer((_) async => authenticated);
  return BiometricReauthService(localAuth: mockAuth);
}
