import 'package:dio/dio.dart';
import 'package:drivo_core/drivo_core.dart';

import 'api_config.dart';
import 'interceptors/auth_refresh_interceptor.dart';
import 'interceptors/idempotency_key_interceptor.dart';
import 'interceptors/redacted_logging_interceptor.dart';
import 'models/drivo_api_models.dart';
import 'models/drivo_mvp_models.dart';
import 'models/drivo_v15_models.dart';
import 'models/drivo_v20_models.dart';
import 'security/spki_pinning_configurator.dart';

/// Client HTTP sản xuất của Drivo khớp đặc tả `openapi/openapi-v0.yaml`,
/// tích hợp đủ Auth Refresh Queue, Idempotency-Key, SPKI Pinning và log che PII.
final class DrivoApiClient {
  DrivoApiClient({
    required this.config,
    Dio? dio,
    AuthTokenStore? tokenStore,
    AuthTokenRefresher? onRefreshToken,
    VoidAsyncCallback? onRefreshFailed,
    SpkiPinningConfigurator? spkiPinningConfigurator,
    String Function()? idempotencyKeyGenerator,
    void Function(String line)? logSink,
    bool? enableLogging,
  }) : tokenStore = tokenStore ?? InMemoryAuthTokenStore(),
       spkiPinningConfigurator = spkiPinningConfigurator {
    final baseOptions = BaseOptions(
      baseUrl: config.baseUrl,
      connectTimeout: config.connectTimeout,
      receiveTimeout: config.receiveTimeout,
      sendTimeout: config.sendTimeout,
      headers: const <String, Object?>{
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    );

    _dio = dio ?? Dio(baseOptions);
    _retryDio = Dio(baseOptions);
    if (dio != null) {
      _retryDio.httpClientAdapter = dio.httpClientAdapter;
    } else if (spkiPinningConfigurator != null) {
      final adapter = spkiPinningConfigurator.createPinnedAdapter();
      _dio.httpClientAdapter = adapter;
      _retryDio.httpClientAdapter = adapter;
    }

    final refreshHandler =
        onRefreshToken ??
        ((refreshToken) => _defaultRefreshToken(refreshToken));

    authRefreshInterceptor = AuthRefreshInterceptor(
      retryDio: _retryDio,
      tokenStore: this.tokenStore,
      onRefresh: refreshHandler,
      onRefreshFailed: onRefreshFailed,
    );
    idempotencyKeyInterceptor = IdempotencyKeyInterceptor(
      keyGenerator: idempotencyKeyGenerator,
    );
    loggingInterceptor = RedactedLoggingInterceptor(
      enabled: enableLogging ?? config.enableRedactedLogging,
      logSink: logSink,
    );

    _dio.interceptors.addAll(<Interceptor>[
      idempotencyKeyInterceptor,
      authRefreshInterceptor,
      loggingInterceptor,
    ]);
  }

  final DrivoApiConfig config;
  final AuthTokenStore tokenStore;
  final SpkiPinningConfigurator? spkiPinningConfigurator;

  late final Dio _dio;
  late final Dio _retryDio;
  late final AuthRefreshInterceptor authRefreshInterceptor;
  late final IdempotencyKeyInterceptor idempotencyKeyInterceptor;
  late final RedactedLoggingInterceptor loggingInterceptor;

  Dio get dio => _dio;

  Future<AuthSessionTokens?> _defaultRefreshToken(String refreshToken) async {
    final response = await _retryDio.post<Object?>(
      '/auth/refresh',
      data: <String, Object?>{'refreshToken': refreshToken},
      options: Options(
        extra: const <String, Object?>{
          AuthRefreshInterceptor.skipAuthExtraKey: true,
        },
      ),
    );
    final map = _asJsonMap(response.data);
    final nextAccess = map['accessToken'];
    final nextRefresh = map['refreshToken'];
    if (nextAccess is String && nextAccess.isNotEmpty) {
      return AuthSessionTokens(
        accessToken: nextAccess,
        refreshToken: nextRefresh is String && nextRefresh.isNotEmpty
            ? nextRefresh
            : refreshToken,
      );
    }
    return null;
  }

  /// `GET /v1/health` — Kiểm tra tình trạng Backend và lấy server UTC timestamp.
  Future<Result<HealthResponseDto>> getHealth({CancelToken? cancelToken}) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/health',
        cancelToken: cancelToken,
        options: Options(
          extra: const <String, Object?>{
            AuthRefreshInterceptor.skipAuthExtraKey: true,
          },
        ),
      );
      return HealthResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/system-configs` — Tải toàn bộ tham số động từ Backend.
  Future<Result<PublicSystemConfigResponseDto>> getSystemConfigs({
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/system-configs',
        cancelToken: cancelToken,
        options: Options(
          extra: const <String, Object?>{
            AuthRefreshInterceptor.skipAuthExtraKey: true,
          },
        ),
      );
      return PublicSystemConfigResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/ekyc/verify-session` — Xác minh token phiên eKYC NFC + Liveness phía server.
  Future<Result<VerifyEkycSessionResponseDto>> verifyEkycSession(
    VerifyEkycSessionRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/ekyc/verify-session',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return VerifyEkycSessionResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/ekyc/metrics` — Tỷ lệ đọc NFC thành công lần đầu lũy kế (mục tiêu PoC 1 >= 85%).
  Future<Result<EkycMetricsResponseDto>> getEkycMetrics({
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/ekyc/metrics',
        cancelToken: cancelToken,
      );
      return EkycMetricsResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/vehicles/search` — Tìm xe theo tọa độ/bán kính/thành phố & bộ lọc EV V1.5.
  Future<Result<VehicleSearchResponseDto>> searchVehicles({
    double? lat,
    double? lng,
    int? radiusMeters,
    String? cityCode,
    DateTime? startAt,
    DateTime? endAt,
    String? transmission,
    String? fuelType,
    int? seats,
    bool? instantBookOnly,
    int? minRangeKm,
    String? chargingPort,
    double? minBatteryKwh,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final query = <String, Object?>{
        'lat': ?lat,
        'lng': ?lng,
        'radiusMeters': ?radiusMeters,
        'cityCode': ?cityCode,
        if (startAt != null) 'startAt': startAt.toUtc().toIso8601String(),
        if (endAt != null) 'endAt': endAt.toUtc().toIso8601String(),
        'transmission': ?transmission,
        'fuelType': ?fuelType,
        'seats': ?seats,
        'instantBookOnly': ?instantBookOnly,
        'minRangeKm': ?minRangeKm,
        'chargingPort': ?chargingPort,
        'minBatteryKwh': ?minBatteryKwh,
      };
      final response = await _dio.get<Object?>(
        '/vehicles/search',
        queryParameters: query,
        cancelToken: cancelToken,
      );
      return VehicleSearchResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/pricing/quotes` — Tính giá All-in 2 lớp phía server và cấp `priceQuoteId`.
  Future<Result<PriceQuoteResponseDto>> createPriceQuote(
    PriceQuoteRequestDto request, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/pricing/quotes',
        data: request.toJson(),
        cancelToken: cancelToken,
      );
      return PriceQuoteResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/bookings` — Tạo đơn đặt xe ở trạng thái `PENDING_PAYMENT` (giữ lịch 15p).
  Future<Result<BookingResponseDto>> createBooking(
    CreateBookingRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/bookings',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return BookingResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/bookings/{bookingId}` — Lấy trạng thái đơn và audit log bất biến.
  Future<Result<BookingResponseDto>> getBooking(
    String bookingId, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/bookings/$bookingId',
        cancelToken: cancelToken,
      );
      return BookingResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/payments/intents` — Tạo giao dịch thanh toán qua TGTT (VietQR / Ví / Thẻ).
  Future<Result<PaymentIntentResponseDto>> createPaymentIntent(
    CreatePaymentIntentRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/payments/intents',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return PaymentIntentResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/payments/sandbox/trigger-ipn` — Kích hoạt IPN có ký HMAC ở môi trường sandbox (PoC 4).
  Future<Result<PspIpnResponseDto>> triggerSandboxIpn(
    SandboxTriggerIpnRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/payments/sandbox/trigger-ipn',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return PspIpnResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/media/presigned-upload` — Xin presigned URL tải ảnh/video lên bucket WORM.
  Future<Result<PresignedUploadResponseDto>> createPresignedUpload(
    PresignedUploadRequestDto request, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/media/presigned-upload',
        data: request.toJson(),
        cancelToken: cancelToken,
      );
      return PresignedUploadResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/handovers` — Nộp biên bản bàn giao 16+ điểm Check-in/Check-out.
  Future<Result<HandoverResponseDto>> submitHandover(
    CreateHandoverRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/handovers',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return HandoverResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/owner/earnings` — Lấy Thu nhập chờ thanh toán & Số dư đối soát của Chủ xe.
  Future<Result<OwnerEarningsSummaryDto>> getOwnerEarnings({
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/owner/earnings',
        cancelToken: cancelToken,
      );
      return OwnerEarningsSummaryDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/auth/otp/request` — Yêu cầu gửi OTP SMS hoặc Zalo.
  Future<Result<OtpChallengeResponseDto>> requestOtp({
    required String phoneNumber,
    String channel = 'SMS',
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/auth/otp/request',
        data: <String, Object?>{'phoneNumber': phoneNumber, 'channel': channel},
        cancelToken: cancelToken,
        options: Options(
          extra: const <String, Object?>{
            AuthRefreshInterceptor.skipAuthExtraKey: true,
          },
        ),
      );
      return OtpChallengeResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/auth/otp/verify` — Xác thực mã OTP và nhận JWT session.
  Future<Result<AuthSessionResponseDto>> verifyOtp({
    required String challengeId,
    required String otpCode,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/auth/otp/verify',
        data: <String, Object?>{'challengeId': challengeId, 'otpCode': otpCode},
        cancelToken: cancelToken,
        options: Options(
          extra: const <String, Object?>{
            AuthRefreshInterceptor.skipAuthExtraKey: true,
          },
        ),
      );
      return AuthSessionResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/users/me/consents` — Danh sách đồng ý dữ liệu cá nhân (Luật 91/2025).
  Future<Result<List<UserConsentItemDto>>> getMyConsents({
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/users/me/consents',
        cancelToken: cancelToken,
      );
      return _asJsonList(response.data)
          .map(UserConsentItemDto.fromJson)
          .toList(growable: false);
    });
  }

  /// `PUT /v1/users/me/consents` — Cập nhật đồng ý dữ liệu tách lớp (4 nhóm độc lập).
  Future<Result<List<UserConsentItemDto>>> updateMyConsents(
    List<ConsentUpdateEntryDto> consents, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.put<Object?>(
        '/users/me/consents',
        data: <String, Object?>{
          'consents': consents.map((e) => e.toJson()).toList(growable: false),
        },
        cancelToken: cancelToken,
      );
      return _asJsonList(response.data)
          .map(UserConsentItemDto.fromJson)
          .toList(growable: false);
    });
  }

  /// `PUT /v1/users/me/bank-account` — Cập nhật tài khoản ngân hàng chính chủ (khóa chi trả 72h).
  Future<Result<PrimaryBankAccountUpdateResponseDto>> updatePrimaryBankAccount({
    required String bankCode,
    required String accountNumber,
    required String accountHolderName,
    required String biometricReauthProof,
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.put<Object?>(
        '/users/me/bank-account',
        data: <String, Object?>{
          'bankCode': bankCode,
          'accountNumber': accountNumber,
          'accountHolderName': accountHolderName,
          'biometricReauthProof': biometricReauthProof,
        },
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return PrimaryBankAccountUpdateResponseDto.fromJson(
        _asJsonMap(response.data),
      );
    });
  }

  /// `DELETE /v1/users/me` — Yêu cầu xóa tài khoản trong app (Luật 91/2025 & App Store).
  Future<Result<DeleteAccountResponseDto>> deleteMyAccount({
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.delete<Object?>(
        '/users/me',
        cancelToken: cancelToken,
      );
      return DeleteAccountResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/ekyc/driver-licenses` — Nộp ảnh OCR GPLX vào hàng đợi hậu kiểm.
  Future<Result<DriverLicenseRecordDto>> submitDriverLicense(
    SubmitDriverLicenseRequestDto request, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/ekyc/driver-licenses',
        data: request.toJson(),
        cancelToken: cancelToken,
      );
      return DriverLicenseRecordDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/ekyc/vneid-seller` — Xác thực người bán qua VNeID + MST + TK chính chủ (Luật TMĐT 122/2025).
  Future<Result<VneidSellerResponseDto>> verifyVneidSeller(
    VneidSellerRequestDto request, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/ekyc/vneid-seller',
        data: request.toJson(),
        cancelToken: cancelToken,
      );
      return VneidSellerResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/vehicles/{vehicleId}/eligibility` — Kiểm tra điều kiện GPLX & eKYC BR-01.
  Future<Result<LicenseEligibilityResultDto>> checkVehicleEligibility({
    required String vehicleId,
    required DateTime expectedReturnAt,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/vehicles/$vehicleId/eligibility',
        queryParameters: <String, Object?>{
          'expectedReturnAt': expectedReturnAt.toUtc().toIso8601String(),
        },
        cancelToken: cancelToken,
      );
      return LicenseEligibilityResultDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/vehicles/{vehicleId}/calendar-blocks` — Khóa lịch ngoài sàn 2 chạm (BR-12).
  Future<Result<CalendarBlockResponseDto>> createCalendarBlock({
    required String vehicleId,
    required DateTime startAt,
    required DateTime endAt,
    String reason = 'OFF_PLATFORM_BOOKING',
    String? note,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/vehicles/$vehicleId/calendar-blocks',
        data: <String, Object?>{
          'startAt': startAt.toUtc().toIso8601String(),
          'endAt': endAt.toUtc().toIso8601String(),
          'reason': reason,
          'note': ?note,
        },
        cancelToken: cancelToken,
      );
      return CalendarBlockResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/bookings/{bookingId}/approve` — Chủ xe duyệt Request-to-Book.
  Future<Result<BookingResponseDto>> approveBooking(
    String bookingId, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/bookings/$bookingId/approve',
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return BookingResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/bookings/{bookingId}/cancel` — Hủy chuyến theo ma trận BR-02.
  Future<Result<CancelBookingResponseDto>> cancelBooking(
    String bookingId,
    CancelBookingRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/bookings/$bookingId/cancel',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return CancelBookingResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/bookings/{bookingId}/sos` — Gửi cảnh báo SOS khẩn cấp 24/7.
  Future<Result<SosAlertResponseDto>> triggerBookingSos({
    required String bookingId,
    required String incidentType,
    required double latitude,
    required double longitude,
    String? notes,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/bookings/$bookingId/sos',
        data: <String, Object?>{
          'incidentType': incidentType,
          'latitude': latitude,
          'longitude': longitude,
          'notes': ?notes,
        },
        cancelToken: cancelToken,
      );
      return SosAlertResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/bookings/{bookingId}/chat/messages` — Tải lịch sử chat đã kiểm duyệt.
  Future<Result<List<ChatMessageResponseDto>>> listChatMessages(
    String bookingId, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/bookings/$bookingId/chat/messages',
        cancelToken: cancelToken,
      );
      return _asJsonList(response.data)
          .map(ChatMessageResponseDto.fromJson)
          .toList(growable: false);
    });
  }

  /// `POST /v1/bookings/{bookingId}/chat/messages` — Gửi tin nhắn có cấu trúc (chặn SĐT/MXH ở server).
  Future<Result<ChatMessageResponseDto>> sendChatMessage({
    required String bookingId,
    required String content,
    String messageType = 'TEXT',
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/bookings/$bookingId/chat/messages',
        data: <String, Object?>{'content': content, 'messageType': messageType},
        cancelToken: cancelToken,
      );
      return ChatMessageResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/owner/fines` — Danh sách thông báo phạt nguội của Chủ xe (BR-08).
  Future<Result<List<TrafficFineResponseDto>>> listOwnerTrafficFines({
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/owner/fines',
        cancelToken: cancelToken,
      );
      return _asJsonList(response.data)
          .map(TrafficFineResponseDto.fromJson)
          .toList(growable: false);
    });
  }

  /// `POST /v1/owner/fines` — Nộp thông báo VNeTraffic/VNeID để tự khớp hợp đồng & sinh PDF giải trình.
  Future<Result<TrafficFineResponseDto>> createTrafficFineNotice(
    CreateTrafficFineRequestDto request, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/owner/fines',
        data: request.toJson(),
        cancelToken: cancelToken,
      );
      return TrafficFineResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/bookings/{bookingId}/reviews` — Đánh giá 2 chiều ẩn đồng thời (cấm auto 5 sao).
  Future<Result<BookingReviewsResponseDto>> getBookingReviews(
    String bookingId, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/bookings/$bookingId/reviews',
        cancelToken: cancelToken,
      );
      return BookingReviewsResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/bookings/{bookingId}/reviews` — Gửi đánh giá trong cửa sổ 7 ngày.
  Future<Result<BookingReviewsResponseDto>> submitBookingReview({
    required String bookingId,
    required String reviewerRole,
    required int rating,
    String? comment,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/bookings/$bookingId/reviews',
        data: <String, Object?>{
          'reviewerRole': reviewerRole,
          'rating': rating,
          'comment': ?comment,
        },
        cancelToken: cancelToken,
      );
      return BookingReviewsResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/feature-flags` — Lấy cờ tính năng & cấu hình xoay vòng SPKI Pin.
  Future<Result<FeatureFlagsResponseDto>> getFeatureFlags({
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/feature-flags',
        cancelToken: cancelToken,
        options: Options(
          extra: const <String, Object?>{
            AuthRefreshInterceptor.skipAuthExtraKey: true,
          },
        ),
      );
      return FeatureFlagsResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/auth/oauth` — Đăng nhập Google / Sign in with Apple.
  Future<Result<AuthSessionResponseDto>> signInWithOAuth({
    required String provider,
    required String idToken,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/auth/oauth',
        data: <String, Object?>{'provider': provider, 'idToken': idToken},
        cancelToken: cancelToken,
        options: Options(
          extra: const <String, Object?>{
            AuthRefreshInterceptor.skipAuthExtraKey: true,
          },
        ),
      );
      return AuthSessionResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/auth/logout` — Thu hồi phiên refresh token hiện tại.
  Future<Result<void>> logout({
    required String refreshToken,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      await _dio.post<Object?>(
        '/auth/logout',
        data: <String, Object?>{'refreshToken': refreshToken},
        cancelToken: cancelToken,
      );
    });
  }

  /// `GET /v1/users/me/consents/audit` — Nhật ký bất biến đồng ý/rút đồng ý (Luật 91/2025).
  Future<Result<List<ConsentAuditRecordDto>>> getConsentAudit({
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/users/me/consents/audit',
        cancelToken: cancelToken,
      );
      return _asJsonList(response.data)
          .map(ConsentAuditRecordDto.fromJson)
          .toList(growable: false);
    });
  }

  /// `GET /v1/bookings/{bookingId}/authorized-drivers` — Danh sách người lái chính & phụ.
  Future<Result<List<AuthorizedDriverDto>>> listAuthorizedDrivers(
    String bookingId, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/bookings/$bookingId/authorized-drivers',
        cancelToken: cancelToken,
      );
      return _asJsonList(response.data)
          .map(AuthorizedDriverDto.fromJson)
          .toList(growable: false);
    });
  }

  /// `POST /v1/bookings/{bookingId}/authorized-drivers` — Thêm 1–2 người lái phụ đã eKYC+GPLX.
  Future<Result<AuthorizedDriverDto>> addSecondaryDriver({
    required String bookingId,
    required String driverUserId,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/bookings/$bookingId/authorized-drivers',
        data: <String, Object?>{'driverUserId': driverUserId},
        cancelToken: cancelToken,
      );
      return AuthorizedDriverDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/bookings/{bookingId}/reject` — Chủ xe từ chối Request-to-Book.
  Future<Result<BookingResponseDto>> rejectBooking(
    String bookingId, {
    String? reason,
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/bookings/$bookingId/reject',
        data: <String, Object?>{'reason': ?reason},
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return BookingResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/bookings/{bookingId}/contract` — Lấy hợp đồng điện tử (CA Luật GDĐT 2023).
  Future<Result<ElectronicContractResponseDto>> getBookingContract(
    String bookingId, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/bookings/$bookingId/contract',
        cancelToken: cancelToken,
      );
      return ElectronicContractResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/bookings/{bookingId}/contract/sign` — Ký hợp đồng điện tử qua OTP CA.
  Future<Result<ElectronicContractResponseDto>> signBookingContract({
    required String bookingId,
    required String signerRole,
    required String otpCode,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/bookings/$bookingId/contract/sign',
        data: <String, Object?>{'signerRole': signerRole, 'otpCode': otpCode},
        cancelToken: cancelToken,
      );
      return ElectronicContractResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/bookings/{bookingId}/insurance` — Chứng nhận bảo hiểm vật chất theo chuyến.
  Future<Result<TripInsurancePolicyDto>> getBookingInsurance(
    String bookingId, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/bookings/$bookingId/insurance',
        cancelToken: cancelToken,
      );
      return TripInsurancePolicyDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/bookings/{bookingId}/extend` — Gia hạn chuyến kèm kiểm lịch & gia hạn bảo hiểm.
  Future<Result<ExtendBookingResponseDto>> extendBooking({
    required String bookingId,
    required DateTime newEndAt,
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/bookings/$bookingId/extend',
        data: <String, Object?>{'newEndAt': newEndAt.toUtc().toIso8601String()},
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return ExtendBookingResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/bookings/{bookingId}/early-return` — Báo trả xe sớm & tính hoàn tiền tham số.
  Future<Result<EarlyReturnResponseDto>> earlyReturnBooking({
    required String bookingId,
    required DateTime actualReturnAt,
    DateTime? notifiedAt,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/bookings/$bookingId/early-return',
        data: <String, Object?>{
          'actualReturnAt': actualReturnAt.toUtc().toIso8601String(),
          if (notifiedAt != null)
            'notifiedAt': notifiedAt.toUtc().toIso8601String(),
        },
        cancelToken: cancelToken,
      );
      return EarlyReturnResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/bookings/{bookingId}/call-session` — Khởi tạo cuộc gọi qua số ảo (ẩn SĐT thật).
  Future<Result<VirtualCallSessionDto>> createVirtualCallSession(
    String bookingId, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/bookings/$bookingId/call-session',
        cancelToken: cancelToken,
      );
      return VirtualCallSessionDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/media/presigned-video-upload` — Xin URL tải video bàn giao 30–60s lên WORM.
  Future<Result<PresignedUploadResponseDto>> createPresignedVideoUpload({
    required String bookingId,
    required String sha256Hash,
    required int durationSeconds,
    required bool isMockedGps,
    double? latitude,
    double? longitude,
    int? fileSizeBytes,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/media/presigned-video-upload',
        data: <String, Object?>{
          'bookingId': bookingId,
          'sha256Hash': sha256Hash,
          'durationSeconds': durationSeconds,
          'isMockedGps': isMockedGps,
          'latitude': ?latitude,
          'longitude': ?longitude,
          'fileSizeBytes': ?fileSizeBytes,
        },
        cancelToken: cancelToken,
      );
      return PresignedUploadResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// Danh sách đường dẫn hợp đồng OpenAPI v1.0.0 được client Mobile sử dụng
  /// (được đối chiếu tự động trong `test/openapi_contract_test.dart`).
  static const Map<String, List<String>> mobileOpenApiContract =
      <String, List<String>>{
        '/health': <String>['get'],
        '/system-configs': <String>['get'],
        '/feature-flags': <String>['get'],
        '/notifications': <String>['get'],
        '/auth/otp/request': <String>['post'],
        '/auth/otp/verify': <String>['post'],
        '/auth/oauth': <String>['post'],
        '/auth/refresh': <String>['post'],
        '/auth/logout': <String>['post'],
        '/users/me/consents': <String>['get', 'put'],
        '/users/me/consents/audit': <String>['get'],
        '/users/me/bank-account': <String>['put'],
        '/users/me': <String>['delete'],
        '/ekyc/verify-session': <String>['post'],
        '/ekyc/metrics': <String>['get'],
        '/ekyc/driver-licenses': <String>['post'],
        '/ekyc/vneid-seller': <String>['post'],
        '/vehicles/search': <String>['get'],
        '/vehicles/{vehicleId}': <String>['get'],
        '/vehicles/{vehicleId}/eligibility': <String>['get'],
        '/vehicles/{vehicleId}/calendar': <String>['get'],
        '/vehicles/{vehicleId}/calendar-blocks': <String>['post'],
        '/vehicles/{vehicleId}/pricing-presets': <String>['put'],
        '/pricing/quotes': <String>['post'],
        '/pricing/delivery-fee': <String>['post'],
        '/bookings': <String>['post'],
        '/bookings/{bookingId}': <String>['get'],
        '/bookings/{bookingId}/authorized-drivers': <String>['get', 'post'],
        '/bookings/{bookingId}/approve': <String>['post'],
        '/bookings/{bookingId}/reject': <String>['post'],
        '/bookings/{bookingId}/cancel': <String>['post'],
        '/bookings/{bookingId}/contract': <String>['get'],
        '/bookings/{bookingId}/contract/sign': <String>['post'],
        '/bookings/{bookingId}/insurance': <String>['get'],
        '/bookings/{bookingId}/extend': <String>['post'],
        '/bookings/{bookingId}/early-return': <String>['post'],
        '/bookings/{bookingId}/sos': <String>['post'],
        '/bookings/{bookingId}/call-session': <String>['post'],
        '/payments/intents': <String>['post'],
        '/payments/sandbox/trigger-ipn': <String>['post'],
        '/media/presigned-upload': <String>['post'],
        '/media/presigned-video-upload': <String>['post'],
        '/handovers': <String>['post'],
        '/bookings/{bookingId}/chat/messages': <String>['get', 'post'],
        '/owner/earnings': <String>['get'],
        '/owner/holiday-deposits': <String>['get', 'post'],
        '/owner/fines': <String>['get', 'post'],
        '/owner/fines/{fineId}/explanation-pack': <String>['get'],
        '/disputes/{disputeId}/appeal': <String>['post'],
        '/bookings/{bookingId}/reviews': <String>['get', 'post'],
        '/leads/long-term-rental': <String>['post'],
      };

  // === V1.5 API METHODS (khớp 100% openapi/openapi-v1.5.yaml v1.5.0) ===

  /// `GET /v1/guarantees/options` — Phương án bảo đảm chuyến theo Hạng Tín nhiệm (BR-11).
  Future<Result<GuaranteeOptionsResponseDto>> getGuaranteeOptions({
    required String vehicleId,
    int? rentalDays,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/guarantees/options',
        queryParameters: <String, Object?>{
          'vehicleId': vehicleId,
          'rentalDays': ?rentalDays,
        },
        cancelToken: cancelToken,
      );
      return GuaranteeOptionsResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/guarantees/preauth/sessions` — Khởi tạo phiên Hosted 3DS2 Pre-auth (PCI SAQ-A).
  Future<Result<PreauthSessionResponseDto>> createPreauthSession(
    CreatePreauthSessionRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/guarantees/preauth/sessions',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return PreauthSessionResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/guarantees/preauth/{preauthId}` — Tra cứu trạng thái lệnh phong tỏa thẻ.
  Future<Result<PreauthSessionResponseDto>> getPreauthSession(
    String preauthId, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/guarantees/preauth/$preauthId',
        cancelToken: cancelToken,
      );
      return PreauthSessionResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/guarantees/mit-consents` — Ghi nhận đồng ý MIT tách riêng.
  Future<Result<MitConsentRecordDto>> createMitConsent({
    required String cardTokenRef,
    required String scope,
    required String signatureProof,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/guarantees/mit-consents',
        data: <String, Object?>{
          'cardTokenRef': cardTokenRef,
          'scope': scope,
          'signatureProof': signatureProof,
        },
        cancelToken: cancelToken,
      );
      return MitConsentRecordDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/trust-score/me` — Hồ sơ Điểm Tín nhiệm minh bạch (Luật 91/2025).
  Future<Result<TrustScoreProfileDto>> getMyTrustScore({
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/trust-score/me',
        cancelToken: cancelToken,
      );
      return TrustScoreProfileDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/trust-score/appeals` — Gửi yêu cầu giải thích & soát xét thủ công (Luật 91/2025).
  Future<Result<TrustScoreAppealDto>> submitTrustScoreAppeal({
    required String reason,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/trust-score/appeals',
        data: <String, Object?>{'reason': reason},
        cancelToken: cancelToken,
      );
      return TrustScoreAppealDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/cities` — Danh sách thành phố mở triển khai (`SGN`, `HAN`).
  Future<Result<List<CityConfigItemDto>>> listCities({
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/cities',
        cancelToken: cancelToken,
      );
      return _asJsonList(response.data)
          .map(CityConfigItemDto.fromJson)
          .toList(growable: false);
    });
  }

  /// `GET /v1/growth/vouchers` — Danh sách Kho ưu đãi / Mã giảm giá.
  Future<Result<List<VoucherItemDto>>> listVouchers({
    String? cityCode,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/growth/vouchers',
        queryParameters: <String, Object?>{'cityCode': ?cityCode},
        cancelToken: cancelToken,
      );
      return _asJsonList(response.data)
          .map(VoucherItemDto.fromJson)
          .toList(growable: false);
    });
  }

  /// `POST /v1/growth/vouchers/validate` — Xác thực mã giảm giá qua CM2 Guard & Anti-Fraud Graph.
  Future<Result<ValidateVoucherResponseDto>> validateVoucher(
    ValidateVoucherRequestDto request, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/growth/vouchers/validate',
        data: request.toJson(),
        cancelToken: cancelToken,
      );
      return ValidateVoucherResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/growth/referrals/me` — Mã giới thiệu 2 chiều & tiến độ mở khóa.
  Future<Result<ReferralSummaryResponseDto>> getMyReferrals({
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/growth/referrals/me',
        cancelToken: cancelToken,
      );
      return ReferralSummaryResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/offers` — Đề xuất giá Make an Offer (`>= 4 ngày`, ngày thường).
  Future<Result<OfferRecordDto>> createOffer(
    CreateOfferRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/offers',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return OfferRecordDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/micro-claims` — Mở Quick Micro-Claim 2 bước (`< 2.000.000đ` + Ma trận loại trừ).
  Future<Result<MicroClaimRecordDto>> createMicroClaim(
    CreateMicroClaimRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/micro-claims',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return MicroClaimRecordDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/bookings/{bookingId}/gps-tracking` — Giám sát GPS (15–30p thô `< L3`, realtime `>= L3`).
  Future<Result<GpsTrackingStatusDto>> getBookingGpsTracking(
    String bookingId, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/bookings/$bookingId/gps-tracking',
        cancelToken: cancelToken,
      );
      return GpsTrackingStatusDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/key-access/tier1/pin` — Cấp mã PIN 1 lần hộp khóa Tier-1 sau khi đủ 4 điều kiện.
  Future<Result<Tier1KeyboxPinResponseDto>> requestTier1KeyboxPin({
    required String bookingId,
    required bool biometricVerified,
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/key-access/tier1/pin',
        data: <String, Object?>{
          'bookingId': bookingId,
          'biometricVerified': biometricVerified,
        },
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return Tier1KeyboxPinResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// Bản đồ tuyến đường V1.5 cho `openapi_v15_contract_test.dart` xác minh khớp 100%
  /// với `openapi/openapi-v1.5.yaml` (`info.version: 1.5.0`).
  static const Map<String, List<String>> mobileV15OpenApiContract =
      <String, List<String>>{
        '/guarantees/options': <String>['get'],
        '/guarantees/preauth/sessions': <String>['post'],
        '/guarantees/preauth/{preauthId}': <String>['get'],
        '/guarantees/preauth/{preauthId}/capture': <String>['post'],
        '/guarantees/preauth/{preauthId}/void': <String>['post'],
        '/guarantees/mit-consents': <String>['post'],
        '/guarantees/mit-charges': <String>['post'],
        '/trust-score/me': <String>['get'],
        '/trust-score/appeals': <String>['post'],
        '/vehicles/{vehicleId}/deposit-policy': <String>['put'],
        '/cities': <String>['get'],
        '/ekyc/web-handoff': <String>['post'],
        '/ekyc/web-handoff/{sessionId}': <String>['get'],
        '/growth/vouchers': <String>['get'],
        '/growth/vouchers/validate': <String>['post'],
        '/growth/referrals/me': <String>['get'],
        '/growth/referrals/redeem': <String>['post'],
        '/growth/repeat-discount': <String>['get'],
        '/fleet/{orgId}/branches': <String>['get', 'post'],
        '/fleet/{orgId}/rbac-members': <String>['post'],
        '/fleet/{orgId}/audit-logs': <String>['get'],
        '/fleet/{orgId}/assignments': <String>['get', 'post'],
        '/fleet/assignments/{assignmentId}/checkin-gps': <String>['post'],
        '/fleet/{orgId}/pnl': <String>['get'],
        '/fleet/{orgId}/dpa/sign': <String>['post'],
        '/fleet/{orgId}/private-orders': <String>['post'],
        '/offers': <String>['post'],
        '/offers/{offerId}/respond': <String>['post'],
        '/micro-claims': <String>['post'],
        '/micro-claims/{claimId}/respond': <String>['post'],
        '/micro-claims/{claimId}/garage-invoice': <String>['post'],
        '/bookings/multi-rtb': <String>['post'],
        '/bookings/multi-rtb/{groupId}/approve/{bookingId}': <String>['post'],
        '/pricing/packages': <String>['post'],
        '/bookings/{bookingId}/chat/moderate-attachment': <String>['post'],
        '/fines/support-pilot/claim': <String>['post'],
        '/bookings/{bookingId}/gps-tracking': <String>['get'],
        '/bookings/{bookingId}/gps-false-alarm-response': <String>['post'],
        '/key-access/tier1/pin': <String>['post'],
        '/dev/ble-spike/offline-token': <String>['post'],
        '/dev/ble-spike/challenge-verify': <String>['post'],
      };

  // === V2.0 API METHODS (khớp 100% openapi/openapi-v2.0.yaml v2.0.0) ===

  /// `POST /v1/key-access/tier2/tokens/issue` — Cấp OfflineAccessToken Ed25519 gắn khóa phần cứng thiết bị.
  Future<Result<Tier2OfflineAccessTokenDto>> issueTier2OfflineToken(
    IssueTier2TokenRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/key-access/tier2/tokens/issue',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return Tier2OfflineAccessTokenDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/key-access/tier2/fallback` — Kích hoạt Dự phòng 3 tầng (L1 BLE/4G -> L2 Keypad OTP -> L3 Key-box + <=5p Tech).
  Future<Result<KeylessFallbackResponseDto>> triggerTier2KeylessFallback(
    KeylessFallbackRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/key-access/tier2/fallback',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return KeylessFallbackResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/key-access/tier2/telemetry` — Gửi đo lường mở khóa & điện áp ắc quy xe.
  Future<Result<KeylessTelemetrySummaryDto>> recordTier2KeylessTelemetry(
    KeylessTelemetryRequestDto request, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/key-access/tier2/telemetry',
        data: request.toJson(),
        cancelToken: cancelToken,
      );
      return KeylessTelemetrySummaryDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/hourly/quotes` — Tính báo giá gói 4h/6h/8h (chỉ xe Tier-2 Keyless ổn định & CM1 > 0).
  Future<Result<HourlyQuoteResponseDto>> createHourlyQuote(
    HourlyQuoteRequestDto request, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/hourly/quotes',
        data: request.toJson(),
        cancelToken: cancelToken,
      );
      return HourlyQuoteResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/hourly/bookings` — Tạo đơn thuê tự lái theo giờ (4h/6h/8h).
  Future<Result<HourlyBookingRecordDto>> createHourlyBooking({
    required String hourlyQuoteId,
    required bool acceptedInsuranceExclusions,
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/hourly/bookings',
        data: <String, Object?>{
          'hourlyQuoteId': hourlyQuoteId,
          'acceptedInsuranceExclusions': acceptedInsuranceExclusions,
        },
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return HourlyBookingRecordDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/handovers/offline-basement-sync` — Đồng bộ gói trả xe tầng hầm ký phần cứng lên WORM.
  Future<Result<OfflineBasementSyncResponseDto>> syncOfflineBasementHandover(
    OfflineBasementSyncRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/handovers/offline-basement-sync',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return OfflineBasementSyncResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/vehicles/{vehicleId}/dual-gps/health` — Sức khỏe Dual-GPS (chỉ Chủ xe/SOC; cấm ngắt máy từ xa).
  Future<Result<DualGpsHealthReportDto>> getVehicleDualGpsHealth(
    String vehicleId, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/vehicles/$vehicleId/dual-gps/health',
        cancelToken: cancelToken,
      );
      return DualGpsHealthReportDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/transport/vehicles` — Danh sách xe Biển vàng có tài xế (NĐ 158/2024).
  Future<Result<List<YellowPlateVehicleDto>>> listYellowPlateVehicles({
    String? cityCode,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/transport/vehicles',
        queryParameters: <String, Object?>{'cityCode': ?cityCode},
        cancelToken: cancelToken,
      );
      return _asJsonList(response.data)
          .map(YellowPlateVehicleDto.fromJson)
          .toList(growable: false);
    });
  }

  /// `POST /v1/transport/drivers/{driverId}/driving-hours-check` — Kiểm tra giới hạn 4h/10h Luật TTATGTĐB 2024.
  Future<Result<DrivingHoursCheckResponseDto>> checkDriverDrivingHours({
    required String driverId,
    required int proposedTripDurationMinutes,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/transport/drivers/$driverId/driving-hours-check',
        data: <String, Object?>{
          'proposedTripDurationMinutes': proposedTripDurationMinutes,
        },
        cancelToken: cancelToken,
      );
      return DrivingHoursCheckResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/transport/chauffeur/bookings` — Tạo đơn Xe có tài xế Biển vàng kèm Danh sách hành khách.
  Future<Result<ChauffeurBookingRecordDto>> createChauffeurBooking(
    CreateChauffeurBookingRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/transport/chauffeur/bookings',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return ChauffeurBookingRecordDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/transport/chauffeur/bookings/{bookingId}/dispatch-status` — Cập nhật trạng thái điều phối tài xế.
  Future<Result<ChauffeurBookingRecordDto>> updateChauffeurDispatchStatus({
    required String bookingId,
    required String status,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/transport/chauffeur/bookings/$bookingId/dispatch-status',
        data: <String, Object?>{'status': status},
        cancelToken: cancelToken,
      );
      return ChauffeurBookingRecordDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/transport/empty-legs` — Danh sách chuyến Empty-Leg (CHỈ bao trọn xe).
  Future<Result<List<EmptyLegListingDto>>> listEmptyLegs({
    String? originCityCode,
    String? destinationCityCode,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/transport/empty-legs',
        queryParameters: <String, Object?>{
          'originCityCode': ?originCityCode,
          'destinationCityCode': ?destinationCityCode,
        },
        cancelToken: cancelToken,
      );
      return _asJsonList(response.data)
          .map(EmptyLegListingDto.fromJson)
          .toList(growable: false);
    });
  }

  /// `POST /v1/transport/empty-legs/{emptyLegId}/book` — Đặt trọn xe Empty-Leg (`WHOLE_VEHICLE_CHARTER_ONLY`).
  Future<Result<EmptyLegBookingRecordDto>> bookEmptyLeg({
    required String emptyLegId,
    required BookEmptyLegRequestDto request,
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/transport/empty-legs/$emptyLegId/book',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return EmptyLegBookingRecordDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/transport/rfqs` — Danh sách yêu cầu báo giá sự kiện / đa chặng (RFQ).
  Future<Result<List<RfqRecordDto>>> listRfqs({CancelToken? cancelToken}) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/transport/rfqs',
        cancelToken: cancelToken,
      );
      return _asJsonList(response.data)
          .map(RfqRecordDto.fromJson)
          .toList(growable: false);
    });
  }

  /// `POST /v1/transport/rfqs` — Gửi yêu cầu báo giá đa chặng / cưới hỏi / sự kiện.
  Future<Result<RfqRecordDto>> createRfq(
    CreateRfqRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/transport/rfqs',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return RfqRecordDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/transport/rfqs/{rfqId}/bids/{bidId}/select` — Chọn 1 báo giá thắng thầu.
  Future<Result<RfqAwardResponseDto>> selectRfqBid({
    required String rfqId,
    required String bidId,
    required List<Map<String, Object?>> passengerManifest,
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/transport/rfqs/$rfqId/bids/$bidId/select',
        data: <String, Object?>{'passengerManifest': passengerManifest},
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return RfqAwardResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/b2b/invitations/{invitationId}/accept` — Tài xế nhân sự chấp nhận lời mời doanh nghiệp B2B.
  Future<Result<B2bEmployeeRecordDto>> acceptB2bInvitation({
    required String invitationId,
    required String userId,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/b2b/invitations/$invitationId/accept',
        data: <String, Object?>{'userId': userId},
        cancelToken: cancelToken,
      );
      return B2bEmployeeRecordDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/b2b/accounts/{corporateId}/bookings` — Danh sách chuyến công tác được phân công cho tài xế B2B.
  Future<Result<List<B2bBookingRecordDto>>> listCorporateBookings(
    String corporateId, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/b2b/accounts/$corporateId/bookings',
        cancelToken: cancelToken,
      );
      return _asJsonList(response.data)
          .map(B2bBookingRecordDto.fromJson)
          .toList(growable: false);
    });
  }

  /// `GET /v1/trust-score/ml/me` — Hồ sơ Điểm Tín nhiệm ML v2 (Champion-Challenger + Top 3 Reason Codes).
  Future<Result<TrustScoreMlProfileDto>> getMyTrustScoreMl({
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/trust-score/ml/me',
        cancelToken: cancelToken,
      );
      return TrustScoreMlProfileDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/pricing/dynamic-suggestions/{vehicleId}` — Giá gợi ý tối ưu doanh thu cho Chủ xe.
  Future<Result<DynamicPricingSuggestionDto>> getDynamicPricingSuggestion(
    String vehicleId, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/pricing/dynamic-suggestions/$vehicleId',
        cancelToken: cancelToken,
      );
      return DynamicPricingSuggestionDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/pricing/dynamic-suggestions/{vehicleId}/apply` — Áp dụng giá gợi ý kẹp trong trần/sàn chủ xe.
  Future<Result<DynamicPricingApplyResponseDto>> applyDynamicPricingSuggestion({
    required String vehicleId,
    required ApplyDynamicPricingRequestDto request,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/pricing/dynamic-suggestions/$vehicleId/apply',
        data: request.toJson(),
        cancelToken: cancelToken,
      );
      return DynamicPricingApplyResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/ev/oem/connect` — Kết nối OAuth2 Telemetry OEM xe điện theo đồng ý của Chủ xe.
  Future<Result<EvOemConnectionRecordDto>> connectEvOem(
    ConnectEvOemRequestDto request, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/ev/oem/connect',
        data: request.toJson(),
        cancelToken: cancelToken,
      );
      return EvOemConnectionRecordDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/ev/oem/{vehicleId}/telemetry` — Đọc trực tiếp `%SoC`, Range, trạng thái sạc (fallback OCR).
  Future<Result<EvOemTelemetryResponseDto>> getEvOemTelemetry(
    String vehicleId, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/ev/oem/$vehicleId/telemetry',
        cancelToken: cancelToken,
      );
      return EvOemTelemetryResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/ev/oem/{vehicleId}/charging-invoices/sync` — Đồng bộ hóa đơn trạm sạc đối tác EV.
  Future<Result<EvChargingInvoiceRecordDto>> syncEvChargingInvoice({
    required String vehicleId,
    required SyncEvChargingInvoiceRequestDto request,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/ev/oem/$vehicleId/charging-invoices/sync',
        data: request.toJson(),
        cancelToken: cancelToken,
      );
      return EvChargingInvoiceRecordDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/ekyc/passport-icao/verify` — Xác minh Hộ chiếu điện tử ICAO 9303 NFC + Liveness.
  Future<Result<PassportIcaoVerifyResponseDto>> verifyPassportIcao(
    PassportIcaoVerifyRequestDto request, {
    String? idempotencyKey,
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/ekyc/passport-icao/verify',
        data: request.toJson(),
        cancelToken: cancelToken,
        options: _optionsWithIdempotency(idempotencyKey),
      );
      return PassportIcaoVerifyResponseDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `POST /v1/ekyc/international-license/check` — Kiểm tra bằng lái quốc tế BR-01 (Vienna 1968 OK, Geneva 1949 chặn tự lái).
  Future<Result<InternationalLicenseCheckResponseDto>>
  checkInternationalLicense(
    InternationalLicenseCheckRequestDto request, {
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.post<Object?>(
        '/ekyc/international-license/check',
        data: request.toJson(),
        cancelToken: cancelToken,
      );
      return InternationalLicenseCheckResponseDto.fromJson(
        _asJsonMap(response.data),
      );
    });
  }

  /// `GET /v1/documents/bilingual/{bookingId}` — Tải bộ Hợp đồng, Biên bản 16+ điểm & Loại trừ bảo hiểm song ngữ `vi`/`en`.
  Future<Result<BilingualDocumentsBundleDto>> getBilingualDocuments({
    required String bookingId,
    String locale = 'vi',
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/documents/bilingual/$bookingId',
        queryParameters: <String, Object?>{'locale': locale},
        cancelToken: cancelToken,
      );
      return BilingualDocumentsBundleDto.fromJson(_asJsonMap(response.data));
    });
  }

  /// `GET /v1/cities/v2` — Danh mục 5 thành phố triển khai V2.0 (`SGN`, `HAN`, `DAD`, `CXR`, `PQC`).
  Future<Result<List<CityV2ScaleConfigDto>>> listCitiesV2({
    CancelToken? cancelToken,
  }) {
    return _guard(() async {
      final response = await _dio.get<Object?>(
        '/cities/v2',
        cancelToken: cancelToken,
      );
      return _asJsonList(response.data)
          .map(CityV2ScaleConfigDto.fromJson)
          .toList(growable: false);
    });
  }

  /// Bản đồ tuyến đường V2.0 cho `openapi_v20_contract_test.dart` xác minh khớp 100%
  /// với `openapi/openapi-v2.0.yaml` (`info.version: 2.0.0`).
  static const Map<String, List<String>> mobileV20OpenApiContract =
      <String, List<String>>{
        '/key-access/tier2/tokens/issue': <String>['post'],
        '/key-access/tier2/tokens/verify': <String>['post'],
        '/key-access/tier2/tokens/{tokenSerial}/revoke': <String>['post'],
        '/key-access/tier2/revocations': <String>['get'],
        '/key-access/tier2/fallback': <String>['post'],
        '/key-access/tier2/telemetry': <String>['post'],
        '/key-access/tier2/telemetry/summary': <String>['get'],
        '/hourly/quotes': <String>['post'],
        '/hourly/bookings': <String>['post'],
        '/handovers/offline-basement-sync': <String>['post'],
        '/iot/dual-gps/devices': <String>['post'],
        '/iot/dual-gps/correlate': <String>['post'],
        '/vehicles/{vehicleId}/dual-gps/health': <String>['get'],
        '/transport/enterprises': <String>['get', 'post'],
        '/transport/vehicles': <String>['get', 'post'],
        '/transport/drivers': <String>['get', 'post'],
        '/transport/drivers/{driverId}/driving-hours-check': <String>['post'],
        '/transport/chauffeur/bookings': <String>['get', 'post'],
        '/transport/chauffeur/bookings/{bookingId}/dispatch-status': <String>[
          'post',
        ],
        '/transport/empty-legs': <String>['get', 'post'],
        '/transport/empty-legs/{emptyLegId}/book': <String>['post'],
        '/transport/rfqs': <String>['get', 'post'],
        '/transport/rfqs/{rfqId}/bids': <String>['post'],
        '/transport/rfqs/{rfqId}/bids/{bidId}/select': <String>['post'],
        '/b2b/accounts': <String>['get', 'post'],
        '/b2b/accounts/{corporateId}': <String>['get'],
        '/b2b/invitations/{invitationId}/accept': <String>['post'],
        '/b2b/vehicles/vat-ready': <String>['get'],
        '/b2b/accounts/{corporateId}/bookings': <String>['get', 'post'],
        '/trust-score/ml/me': <String>['get'],
        '/pricing/dynamic-suggestions/{vehicleId}': <String>['get'],
        '/pricing/dynamic-suggestions/{vehicleId}/apply': <String>['post'],
        '/ev/oem/connect': <String>['post'],
        '/ev/oem/{vehicleId}/telemetry': <String>['get'],
        '/ev/oem/{vehicleId}/charging-invoices/sync': <String>['post'],
        '/ekyc/passport-icao/verify': <String>['post'],
        '/ekyc/international-license/check': <String>['post'],
        '/documents/bilingual/{bookingId}': <String>['get'],
        '/cities/v2': <String>['get'],
      };

  Options? _optionsWithIdempotency(String? idempotencyKey) {
    if (idempotencyKey == null || idempotencyKey.trim().isEmpty) {
      return null;
    }
    return Options(
      headers: <String, Object?>{
        DrivoApiConfig.idempotencyKeyHeader: idempotencyKey.trim(),
      },
    );
  }

  Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      final value = await action();
      return Success<T>(value);
    } on DioException catch (error) {
      return FailureResult<T>(_mapDioError(error));
    } catch (error) {
      return FailureResult<T>(
        UnexpectedFailure(message: error.toString(), cause: error),
      );
    }
  }

  AppFailure _mapDioError(DioException error) {
    if (error.type == DioExceptionType.cancel) {
      return NetworkFailure(
        message: 'Yêu cầu đã bị hủy do khung nhìn mới.',
        code: 'REQUEST_CANCELLED',
        cause: error,
      );
    }
    final statusCode = error.response?.statusCode;
    final body = _asJsonMap(error.response?.data);
    final serverMessage = body['message'] is String
        ? body['message']! as String
        : null;
    final serverCode = body['code'] is String ? body['code']! as String : null;

    if (statusCode == 401) {
      return UnauthorizedFailure(
        message:
            serverMessage ??
            'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        code: serverCode ?? 'UNAUTHORIZED',
        cause: error,
      );
    }
    if (statusCode != null && statusCode >= 400 && statusCode < 500) {
      return ValidationFailure(
        message: serverMessage ?? 'Dữ liệu yêu cầu không hợp lệ ($statusCode).',
        code: serverCode ?? 'HTTP_$statusCode',
        cause: error,
      );
    }
    if (statusCode != null && statusCode >= 500) {
      return ServerFailure(
        message: serverMessage ?? 'Máy chủ đang bận ($statusCode).',
        statusCode: statusCode,
        code: serverCode ?? 'HTTP_$statusCode',
        cause: error,
      );
    }
    return NetworkFailure(
      message:
          serverMessage ??
          'Không thể kết nối máy chủ Backend. Vui lòng kiểm tra mạng.',
      code: 'NETWORK_ERROR',
      cause: error,
    );
  }

  Map<String, Object?> _asJsonMap(Object? raw) {
    if (raw is Map<String, Object?>) {
      return raw;
    }
    if (raw is Map) {
      final result = <String, Object?>{};
      for (final entry in raw.entries) {
        result[entry.key.toString()] = entry.value;
      }
      return result;
    }
    return const <String, Object?>{};
  }

  List<Map<String, Object?>> _asJsonList(Object? raw) {
    if (raw is List) {
      return raw.map<Map<String, Object?>>(_asJsonMap).toList(growable: false);
    }
    return const <Map<String, Object?>>[];
  }
}
