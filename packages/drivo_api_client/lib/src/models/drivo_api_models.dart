import 'package:meta/meta.dart';

/// 12 trạng thái chuẩn trong Booking State Machine (`lotrinh.md` §6.1 & OpenAPI v0).
enum BookingStatus {
  pendingPayment('PENDING_PAYMENT', 'Chờ thanh toán (giữ lịch 15p)'),
  pendingApproval('PENDING_APPROVAL', 'Chờ chủ xe duyệt'),
  confirmed('CONFIRMED', 'Đã xác nhận'),
  awaitingFinalPayment('AWAITING_FINAL_PAYMENT', 'Chờ thanh toán 70% + cọc'),
  readyForHandover('READY_FOR_HANDOVER', 'Sẵn sàng bàn giao'),
  inProgress('IN_PROGRESS', 'Đang trong chuyến'),
  overdue('OVERDUE', 'Quá giờ trả xe'),
  accidentImpounded('ACCIDENT_IMPOUNDED', 'Sự cố / Tạm giữ xe'),
  settlementWindow24h('SETTLEMENT_WINDOW_24H', 'Cửa sổ đối soát 24h'),
  disputed('DISPUTED', 'Đang tranh chấp'),
  completed('COMPLETED', 'Hoàn tất'),
  cancelled('CANCELLED', 'Đã hủy');

  const BookingStatus(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;

  static BookingStatus fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final status in BookingStatus.values) {
      if (status.apiValue == normalized) {
        return status;
      }
    }
    return BookingStatus.pendingPayment;
  }
}

/// Kiểm tra sức khỏe máy chủ & mốc thời gian UTC từ server (phục vụ tính offset đồng hồ).
@immutable
final class HealthResponseDto {
  const HealthResponseDto({
    required this.status,
    required this.service,
    required this.serverTimestamp,
    required this.environment,
  });

  factory HealthResponseDto.fromJson(Map<String, Object?> json) {
    return HealthResponseDto(
      status: _readString(json, 'status', fallback: 'ok'),
      service: _readString(json, 'service', fallback: 'drivo-backend'),
      serverTimestamp: _readDateTime(json, 'serverTimestamp'),
      environment: _readString(json, 'environment', fallback: 'development'),
    );
  }

  final String status;
  final String service;
  final DateTime serverTimestamp;
  final String environment;
}

/// Tham số cấu hình hệ thống động từ Backend (`GET /v1/system-configs`).
/// App tuyệt đối không hard-code tỷ lệ thuế, hoa hồng, cọc, trần phụ phí hay TTL.
@immutable
final class PublicSystemConfigResponseDto {
  const PublicSystemConfigResponseDto({
    required this.version,
    required this.updatedAt,
    required this.configs,
  });

  factory PublicSystemConfigResponseDto.fromJson(Map<String, Object?> json) {
    final rawConfigs = _readMap(json, 'configs');
    return PublicSystemConfigResponseDto(
      version: _readString(json, 'version', fallback: 'v0'),
      updatedAt: _readDateTime(json, 'updatedAt'),
      configs: Map<String, Object?>.unmodifiable(rawConfigs),
    );
  }

  final String version;
  final DateTime updatedAt;
  final Map<String, Object?> configs;

  /// Đọc số thực theo danh sách khóa ưu tiên (đồng bộ với `system_configs` Backend).
  double? readDouble(List<String> keys) {
    for (final key in keys) {
      final raw = configs[key];
      if (raw is num) {
        return raw.toDouble();
      }
      if (raw is String) {
        final parsed = double.tryParse(raw);
        if (parsed != null) {
          return parsed;
        }
      }
    }
    return null;
  }

  /// Đọc số nguyên (VD: VND, phút TTL, bán kính mét) theo danh sách khóa ưu tiên.
  int? readInt(List<String> keys) {
    for (final key in keys) {
      final raw = configs[key];
      if (raw is int) {
        return raw;
      }
      if (raw is num) {
        return raw.round();
      }
      if (raw is String) {
        final parsed = int.tryParse(raw);
        if (parsed != null) {
          return parsed;
        }
      }
    }
    return null;
  }

  /// Đọc chuỗi theo danh sách khóa ưu tiên.
  String? readString(List<String> keys) {
    for (final key in keys) {
      final raw = configs[key];
      if (raw is String && raw.isNotEmpty) {
        return raw;
      }
    }
    return null;
  }
}

/// Yêu cầu xác minh phiên eKYC NFC CCCD + Liveness gửi về `POST /v1/ekyc/verify-session`.
@immutable
final class VerifyEkycSessionRequestDto {
  const VerifyEkycSessionRequestDto({
    required this.vendorSessionToken,
    required this.attemptNumber,
    required this.hardwareHasNfc,
    this.deviceModel,
    this.livenessScore,
    this.chipMaskedId,
  });

  final String vendorSessionToken;
  final int attemptNumber;
  final bool hardwareHasNfc;
  final String? deviceModel;
  final double? livenessScore;
  final String? chipMaskedId;

  Map<String, Object?> toJson() => <String, Object?>{
    'vendorSessionToken': vendorSessionToken,
    'attemptNumber': attemptNumber,
    'hardwareHasNfc': hardwareHasNfc,
    'deviceModel': ?deviceModel,
    'livenessScore': ?livenessScore,
    'chipMaskedId': ?chipMaskedId,
  };
}

/// Kết quả xác minh phiên eKYC từ Backend.
@immutable
final class VerifyEkycSessionResponseDto {
  const VerifyEkycSessionResponseDto({
    required this.verificationId,
    required this.verified,
    required this.kycLevel,
    required this.firstAttemptSuccess,
    required this.fallbackRequired,
    required this.livenessPassed,
    required this.serverTimestamp,
    this.enhancedReviewRequired = false,
    this.vehicleValueCapVnd,
    this.fallbackInstruction,
    this.maskedCccd,
  });

  factory VerifyEkycSessionResponseDto.fromJson(Map<String, Object?> json) {
    final rawCap = json['vehicleValueCapVnd'];
    return VerifyEkycSessionResponseDto(
      verificationId: _readString(json, 'verificationId'),
      verified: _readBool(json, 'verified'),
      kycLevel: _readString(json, 'kycLevel', fallback: 'NONE'),
      firstAttemptSuccess: _readBool(json, 'firstAttemptSuccess'),
      fallbackRequired: _readBool(json, 'fallbackRequired'),
      enhancedReviewRequired: _readBool(json, 'enhancedReviewRequired'),
      vehicleValueCapVnd: rawCap is num ? rawCap.round() : null,
      fallbackInstruction: _readNullableString(json, 'fallbackInstruction'),
      livenessPassed: _readBool(json, 'livenessPassed'),
      maskedCccd: _readNullableString(json, 'maskedCccd'),
      serverTimestamp: _readDateTime(json, 'serverTimestamp'),
    );
  }

  final String verificationId;
  final bool verified;
  final String kycLevel;
  final bool firstAttemptSuccess;
  final bool fallbackRequired;
  final bool enhancedReviewRequired;
  final int? vehicleValueCapVnd;
  final String? fallbackInstruction;
  final bool livenessPassed;
  final String? maskedCccd;
  final DateTime serverTimestamp;
}

/// Chỉ số lũy kế tỷ lệ đọc NFC thành công lần đầu (`GET /v1/ekyc/metrics`).
@immutable
final class EkycMetricsResponseDto {
  const EkycMetricsResponseDto({
    required this.totalSessions,
    required this.firstAttemptSuccessCount,
    required this.firstAttemptSuccessRate,
    required this.targetRate,
    required this.meetsPocTarget,
  });

  factory EkycMetricsResponseDto.fromJson(Map<String, Object?> json) {
    return EkycMetricsResponseDto(
      totalSessions: _readInt(json, 'totalSessions'),
      firstAttemptSuccessCount: _readInt(json, 'firstAttemptSuccessCount'),
      firstAttemptSuccessRate: _readDouble(json, 'firstAttemptSuccessRate'),
      targetRate: _readDouble(json, 'targetRate', fallback: 0.85),
      meetsPocTarget: _readBool(json, 'meetsPocTarget'),
    );
  }

  final int totalSessions;
  final int firstAttemptSuccessCount;
  final double firstAttemptSuccessRate;
  final double targetRate;
  final bool meetsPocTarget;
}

/// Một mục xe trong kết quả tìm kiếm bản đồ (`GET /v1/vehicles/search`).
@immutable
final class VehicleSearchItemDto {
  const VehicleSearchItemDto({
    required this.id,
    required this.title,
    required this.transmission,
    required this.fuelType,
    required this.seats,
    required this.segment,
    required this.displayLatitude,
    required this.displayLongitude,
    required this.locationBlurRadiusMeters,
    required this.isP2pBlurred,
    required this.dailyBaseRateVnd,
    required this.dailyAllInVnd,
    required this.standardTripTotalVnd,
    required this.instantBookEnabled,
    required this.calendarHealthScore,
    this.batteryCapacityKwh,
    this.deliveryAvailable = false,
  });

  factory VehicleSearchItemDto.fromJson(Map<String, Object?> json) {
    return VehicleSearchItemDto(
      id: _readString(json, 'id'),
      title: _readString(json, 'title'),
      transmission: _readString(json, 'transmission', fallback: 'AT'),
      fuelType: _readString(json, 'fuelType', fallback: 'GASOLINE'),
      seats: _readInt(json, 'seats', fallback: 5),
      segment: _readString(json, 'segment', fallback: 'STANDARD'),
      batteryCapacityKwh: _readNullableDouble(json, 'batteryCapacityKwh'),
      displayLatitude: _readDouble(json, 'displayLatitude'),
      displayLongitude: _readDouble(json, 'displayLongitude'),
      locationBlurRadiusMeters: _readInt(json, 'locationBlurRadiusMeters'),
      isP2pBlurred: _readBool(json, 'isP2pBlurred'),
      dailyBaseRateVnd: _readInt(json, 'dailyBaseRateVnd'),
      dailyAllInVnd: _readInt(json, 'dailyAllInVnd'),
      standardTripTotalVnd: _readInt(json, 'standardTripTotalVnd'),
      instantBookEnabled: _readBool(json, 'instantBookEnabled'),
      calendarHealthScore: _readDouble(json, 'calendarHealthScore'),
      deliveryAvailable: _readBool(json, 'deliveryAvailable'),
    );
  }

  final String id;
  final String title;
  final String transmission;
  final String fuelType;
  final int seats;
  final String segment;
  final double? batteryCapacityKwh;
  final double displayLatitude;
  final double displayLongitude;
  final int locationBlurRadiusMeters;
  final bool isP2pBlurred;
  final int dailyBaseRateVnd;
  final int dailyAllInVnd;
  final int standardTripTotalVnd;
  final bool instantBookEnabled;
  final double calendarHealthScore;
  final bool deliveryAvailable;
}

@immutable
final class VehicleSearchResponseDto {
  const VehicleSearchResponseDto({required this.items, required this.total});

  factory VehicleSearchResponseDto.fromJson(Map<String, Object?> json) {
    final rawItems = _readList(json, 'items');
    final parsed = <VehicleSearchItemDto>[];
    for (final entry in rawItems) {
      if (entry is Map<String, Object?>) {
        parsed.add(VehicleSearchItemDto.fromJson(entry));
      } else if (entry is Map) {
        parsed.add(VehicleSearchItemDto.fromJson(_castStringKeyMap(entry)));
      }
    }
    return VehicleSearchResponseDto(
      items: List<VehicleSearchItemDto>.unmodifiable(parsed),
      total: _readInt(json, 'total', fallback: parsed.length),
    );
  }

  final List<VehicleSearchItemDto> items;
  final int total;
}

/// Yêu cầu báo giá All-in 2 lớp (`POST /v1/pricing/quotes`).
@immutable
final class PriceQuoteRequestDto {
  const PriceQuoteRequestDto({
    required this.vehicleId,
    required this.startAt,
    required this.endAt,
    this.deliveryFeeVnd = 0,
    this.voucherDiscountVnd = 0,
    this.ownerIsTrusted = false,
  });

  final String vehicleId;
  final DateTime startAt;
  final DateTime endAt;
  final int deliveryFeeVnd;
  final int voucherDiscountVnd;
  final bool ownerIsTrusted;

  Map<String, Object?> toJson() => <String, Object?>{
    'vehicleId': vehicleId,
    'startAt': startAt.toUtc().toIso8601String(),
    'endAt': endAt.toUtc().toIso8601String(),
    'deliveryFeeVnd': deliveryFeeVnd,
    'voucherDiscountVnd': voucherDiscountVnd,
    'ownerIsTrusted': ownerIsTrusted,
  };
}

/// Cây giá All-in 2 lớp tính hoàn toàn ở Backend (`POST /v1/pricing/quotes`).
@immutable
final class PriceQuoteResponseDto {
  const PriceQuoteResponseDto({
    required this.priceQuoteId,
    required this.vehicleId,
    required this.rentalDays,
    required this.dailyBaseRateVnd,
    required this.dailyAllInVnd,
    required this.rentalBaseVnd,
    required this.deliveryFeeVnd,
    required this.renterServiceFeeVnd,
    required this.insuranceFeeVnd,
    required this.voucherDiscountVnd,
    required this.totalCustomerVnd,
    required this.securityDepositVnd,
    required this.bookingDeposit30Vnd,
    required this.remainingRental70Vnd,
    required this.isShortNoticeFullPayment,
    required this.fineHold30dVnd,
    required this.ownerGrossVnd,
    required this.taxWithheldVnd,
    required this.taxRateApplied,
    required this.ownerCommissionVnd,
    required this.rollingReserveHoldVnd,
    required this.ownerEstimatedNetVnd,
    required this.surchargeCaps,
    required this.insuranceExclusions,
    required this.expiresAt,
  });

  factory PriceQuoteResponseDto.fromJson(Map<String, Object?> json) {
    final capsMap = <String, int>{};
    for (final entry in _readMap(json, 'surchargeCaps').entries) {
      final val = entry.value;
      if (val is num) {
        capsMap[entry.key] = val.round();
      }
    }
    final exclusions = _readList(
      json,
      'insuranceExclusions',
    ).whereType<String>().toList(growable: false);

    return PriceQuoteResponseDto(
      priceQuoteId: _readString(json, 'priceQuoteId'),
      vehicleId: _readString(json, 'vehicleId'),
      rentalDays: _readInt(json, 'rentalDays', fallback: 1),
      dailyBaseRateVnd: _readInt(json, 'dailyBaseRateVnd'),
      dailyAllInVnd: _readInt(json, 'dailyAllInVnd'),
      rentalBaseVnd: _readInt(json, 'rentalBaseVnd'),
      deliveryFeeVnd: _readInt(json, 'deliveryFeeVnd'),
      renterServiceFeeVnd: _readInt(json, 'renterServiceFeeVnd'),
      insuranceFeeVnd: _readInt(json, 'insuranceFeeVnd'),
      voucherDiscountVnd: _readInt(json, 'voucherDiscountVnd'),
      totalCustomerVnd: _readInt(json, 'totalCustomerVnd'),
      securityDepositVnd: _readInt(json, 'securityDepositVnd'),
      bookingDeposit30Vnd: _readInt(json, 'bookingDeposit30Vnd'),
      remainingRental70Vnd: _readInt(json, 'remainingRental70Vnd'),
      isShortNoticeFullPayment: _readBool(json, 'isShortNoticeFullPayment'),
      fineHold30dVnd: _readInt(json, 'fineHold30dVnd'),
      ownerGrossVnd: _readInt(json, 'ownerGrossVnd'),
      taxWithheldVnd: _readInt(json, 'taxWithheldVnd'),
      taxRateApplied: _readDouble(json, 'taxRateApplied'),
      ownerCommissionVnd: _readInt(json, 'ownerCommissionVnd'),
      rollingReserveHoldVnd: _readInt(json, 'rollingReserveHoldVnd'),
      ownerEstimatedNetVnd: _readInt(json, 'ownerEstimatedNetVnd'),
      surchargeCaps: Map<String, int>.unmodifiable(capsMap),
      insuranceExclusions: List<String>.unmodifiable(exclusions),
      expiresAt: _readDateTime(json, 'expiresAt'),
    );
  }

  final String priceQuoteId;
  final String vehicleId;
  final int rentalDays;
  final int dailyBaseRateVnd;
  final int dailyAllInVnd;
  final int rentalBaseVnd;
  final int deliveryFeeVnd;
  final int renterServiceFeeVnd;
  final int insuranceFeeVnd;
  final int voucherDiscountVnd;
  final int totalCustomerVnd;
  final int securityDepositVnd;
  final int bookingDeposit30Vnd;
  final int remainingRental70Vnd;
  final bool isShortNoticeFullPayment;
  final int fineHold30dVnd;
  final int ownerGrossVnd;
  final int taxWithheldVnd;
  final double taxRateApplied;
  final int ownerCommissionVnd;
  final int rollingReserveHoldVnd;
  final int ownerEstimatedNetVnd;
  final Map<String, int> surchargeCaps;
  final List<String> insuranceExclusions;
  final DateTime expiresAt;
}

/// Yêu cầu tạo đơn đặt xe (`POST /v1/bookings`).
@immutable
final class CreateBookingRequestDto {
  const CreateBookingRequestDto({
    required this.vehicleId,
    required this.priceQuoteId,
    required this.startAt,
    required this.endAt,
    required this.acceptedInsuranceExclusions,
    this.instantBook = true,
    this.secondaryDriverIds = const <String>[],
  });

  final String vehicleId;
  final String priceQuoteId;
  final DateTime startAt;
  final DateTime endAt;
  final bool instantBook;
  final bool acceptedInsuranceExclusions;
  final List<String> secondaryDriverIds;

  Map<String, Object?> toJson() => <String, Object?>{
    'vehicleId': vehicleId,
    'priceQuoteId': priceQuoteId,
    'startAt': startAt.toUtc().toIso8601String(),
    'endAt': endAt.toUtc().toIso8601String(),
    'instantBook': instantBook,
    'acceptedInsuranceExclusions': acceptedInsuranceExclusions,
    if (secondaryDriverIds.isNotEmpty) 'secondaryDriverIds': secondaryDriverIds,
  };
}

/// Mục nhật ký chuyển trạng thái bất biến của đơn đặt xe.
@immutable
final class BookingAuditLogEntryDto {
  const BookingAuditLogEntryDto({
    required this.id,
    required this.toStatus,
    required this.actorType,
    required this.reason,
    required this.createdAt,
    this.fromStatus,
  });

  factory BookingAuditLogEntryDto.fromJson(Map<String, Object?> json) {
    return BookingAuditLogEntryDto(
      id: _readString(json, 'id'),
      fromStatus: _readNullableString(json, 'fromStatus'),
      toStatus: BookingStatus.fromApiValue(_readString(json, 'toStatus')),
      actorType: _readString(json, 'actorType'),
      reason: _readString(json, 'reason'),
      createdAt: _readDateTime(json, 'createdAt'),
    );
  }

  final String id;
  final String? fromStatus;
  final BookingStatus toStatus;
  final String actorType;
  final String reason;
  final DateTime createdAt;
}

/// Dữ liệu chi tiết đơn đặt xe (`POST /v1/bookings`, `GET /v1/bookings/{id}`).
@immutable
final class BookingResponseDto {
  const BookingResponseDto({
    required this.id,
    required this.vehicleId,
    required this.renterId,
    required this.ownerId,
    required this.status,
    required this.instantBook,
    required this.startAt,
    required this.endAt,
    required this.bufferedStartAt,
    required this.bufferedEndAt,
    required this.totalCustomerVnd,
    required this.securityDepositVnd,
    required this.paidRentalVnd,
    required this.paidDepositVnd,
    required this.holdExpiresAt,
    required this.auditLogs,
  });

  factory BookingResponseDto.fromJson(Map<String, Object?> json) {
    final logs = <BookingAuditLogEntryDto>[];
    for (final entry in _readList(json, 'auditLogs')) {
      if (entry is Map) {
        logs.add(BookingAuditLogEntryDto.fromJson(_castStringKeyMap(entry)));
      }
    }
    return BookingResponseDto(
      id: _readString(json, 'id'),
      vehicleId: _readString(json, 'vehicleId'),
      renterId: _readString(json, 'renterId'),
      ownerId: _readString(json, 'ownerId'),
      status: BookingStatus.fromApiValue(_readString(json, 'status')),
      instantBook: _readBool(json, 'instantBook', fallback: true),
      startAt: _readDateTime(json, 'startAt'),
      endAt: _readDateTime(json, 'endAt'),
      bufferedStartAt: _readDateTime(json, 'bufferedStartAt'),
      bufferedEndAt: _readDateTime(json, 'bufferedEndAt'),
      totalCustomerVnd: _readInt(json, 'totalCustomerVnd'),
      securityDepositVnd: _readInt(json, 'securityDepositVnd'),
      paidRentalVnd: _readInt(json, 'paidRentalVnd'),
      paidDepositVnd: _readInt(json, 'paidDepositVnd'),
      holdExpiresAt: _readDateTime(json, 'holdExpiresAt'),
      auditLogs: List<BookingAuditLogEntryDto>.unmodifiable(logs),
    );
  }

  final String id;
  final String vehicleId;
  final String renterId;
  final String ownerId;
  final BookingStatus status;
  final bool instantBook;
  final DateTime startAt;
  final DateTime endAt;
  final DateTime bufferedStartAt;
  final DateTime bufferedEndAt;
  final int totalCustomerVnd;
  final int securityDepositVnd;
  final int paidRentalVnd;
  final int paidDepositVnd;
  final DateTime holdExpiresAt;
  final List<BookingAuditLogEntryDto> auditLogs;
}

/// Yêu cầu tạo Payment Intent qua TGTT (`POST /v1/payments/intents`).
@immutable
final class CreatePaymentIntentRequestDto {
  const CreatePaymentIntentRequestDto({
    required this.bookingId,
    required this.paymentStep,
    this.channel = 'VIETQR',
  });

  final String bookingId;
  final String paymentStep;
  final String channel;

  Map<String, Object?> toJson() => <String, Object?>{
    'bookingId': bookingId,
    'paymentStep': paymentStep,
    'channel': channel,
  };
}

/// Payment Intent trả về từ TGTT kèm payload VietQR & deep link quay về app.
@immutable
final class PaymentIntentResponseDto {
  const PaymentIntentResponseDto({
    required this.intentId,
    required this.bookingId,
    required this.paymentStep,
    required this.channel,
    required this.amountVnd,
    required this.status,
    required this.vietQrPayload,
    required this.returnDeepLink,
    required this.expiresAt,
  });

  factory PaymentIntentResponseDto.fromJson(Map<String, Object?> json) {
    return PaymentIntentResponseDto(
      intentId: _readString(json, 'intentId'),
      bookingId: _readString(json, 'bookingId'),
      paymentStep: _readString(json, 'paymentStep'),
      channel: _readString(json, 'channel', fallback: 'VIETQR'),
      amountVnd: _readInt(json, 'amountVnd'),
      status: _readString(json, 'status', fallback: 'PENDING_IPN'),
      vietQrPayload: _readString(json, 'vietQrPayload'),
      returnDeepLink: _readString(json, 'returnDeepLink'),
      expiresAt: _readDateTime(json, 'expiresAt'),
    );
  }

  final String intentId;
  final String bookingId;
  final String paymentStep;
  final String channel;
  final int amountVnd;
  final String status;
  final String vietQrPayload;
  final String returnDeepLink;
  final DateTime expiresAt;
}

/// Yêu cầu kích hoạt giả lập IPN có ký HMAC-SHA256 ở môi trường sandbox (`POST /v1/payments/sandbox/trigger-ipn`).
@immutable
final class SandboxTriggerIpnRequestDto {
  const SandboxTriggerIpnRequestDto({
    required this.intentId,
    required this.bookingId,
    required this.amountVnd,
    this.status = 'SUCCEEDED',
  });

  final String intentId;
  final String bookingId;
  final int amountVnd;
  final String status;

  Map<String, Object?> toJson() => <String, Object?>{
    'intentId': intentId,
    'bookingId': bookingId,
    'amountVnd': amountVnd,
    'status': status,
  };
}

/// Phản hồi xử lý IPN server-to-server kèm mã bút toán sổ cái kép (`PspIpnResponse`).
@immutable
final class PspIpnResponseDto {
  const PspIpnResponseDto({
    required this.accepted,
    required this.duplicate,
    required this.bookingId,
    required this.bookingStatus,
    this.ledgerJournalId,
  });

  factory PspIpnResponseDto.fromJson(Map<String, Object?> json) {
    return PspIpnResponseDto(
      accepted: _readBool(json, 'accepted'),
      duplicate: _readBool(json, 'duplicate'),
      bookingId: _readString(json, 'bookingId'),
      bookingStatus: BookingStatus.fromApiValue(
        _readString(json, 'bookingStatus'),
      ),
      ledgerJournalId: _readNullableString(json, 'ledgerJournalId'),
    );
  }

  final bool accepted;
  final bool duplicate;
  final String bookingId;
  final BookingStatus bookingStatus;
  final String? ledgerJournalId;
}

/// Yêu cầu cấp Presigned Upload URL vào bucket WORM (`POST /v1/media/presigned-upload`).
@immutable
final class PresignedUploadRequestDto {
  const PresignedUploadRequestDto({
    required this.bookingId,
    required this.checkpointCode,
    required this.contentType,
    required this.sha256Hash,
    required this.isMockedGps,
    this.latitude,
    this.longitude,
    this.fileSizeBytes,
  });

  final String bookingId;
  final String checkpointCode;
  final String contentType;
  final String sha256Hash;
  final bool isMockedGps;
  final double? latitude;
  final double? longitude;
  final int? fileSizeBytes;

  Map<String, Object?> toJson() => <String, Object?>{
    'bookingId': bookingId,
    'checkpointCode': checkpointCode,
    'contentType': contentType,
    'sha256Hash': sha256Hash,
    'isMockedGps': isMockedGps,
    'latitude': ?latitude,
    'longitude': ?longitude,
    'fileSizeBytes': ?fileSizeBytes,
  };
}

/// Metadata tải lên bất biến WORM nhận từ Backend.
@immutable
final class PresignedUploadResponseDto {
  const PresignedUploadResponseDto({
    required this.mediaId,
    required this.bucket,
    required this.objectKey,
    required this.uploadUrl,
    required this.wormRetentionEnabled,
    required this.serverTimestamp,
    required this.sha256Hash,
    required this.isMockedGps,
  });

  factory PresignedUploadResponseDto.fromJson(Map<String, Object?> json) {
    return PresignedUploadResponseDto(
      mediaId: _readString(json, 'mediaId'),
      bucket: _readString(json, 'bucket', fallback: 'drivo-evidence-worm'),
      objectKey: _readString(json, 'objectKey'),
      uploadUrl: _readString(json, 'uploadUrl'),
      wormRetentionEnabled: _readBool(json, 'wormRetentionEnabled'),
      serverTimestamp: _readDateTime(json, 'serverTimestamp'),
      sha256Hash: _readString(json, 'sha256Hash'),
      isMockedGps: _readBool(json, 'isMockedGps'),
    );
  }

  final String mediaId;
  final String bucket;
  final String objectKey;
  final String uploadUrl;
  final bool wormRetentionEnabled;
  final DateTime serverTimestamp;
  final String sha256Hash;
  final bool isMockedGps;
}

/// Yêu cầu nộp biên bản bàn giao 16+ điểm (`POST /v1/handovers`).
@immutable
final class CreateHandoverRequestDto {
  const CreateHandoverRequestDto({
    required this.bookingId,
    required this.handoverType,
    required this.photoMediaIds,
    required this.odoKm,
    required this.faceCheckPassed,
    this.fuelLevelPercent,
    this.evSocPercent,
    this.actualReturnAt,
    this.cleaningFeeVnd = 0,
    this.etcTollsVnd = 0,
    this.hasDispute = false,
    this.disputeReason,
  });

  final String bookingId;
  final String handoverType;
  final List<String> photoMediaIds;
  final int odoKm;
  final int? fuelLevelPercent;
  final double? evSocPercent;
  final bool faceCheckPassed;
  final DateTime? actualReturnAt;
  final int cleaningFeeVnd;
  final int etcTollsVnd;
  final bool hasDispute;
  final String? disputeReason;

  Map<String, Object?> toJson() => <String, Object?>{
    'bookingId': bookingId,
    'handoverType': handoverType,
    'photoMediaIds': photoMediaIds,
    'odoKm': odoKm,
    'faceCheckPassed': faceCheckPassed,
    'fuelLevelPercent': ?fuelLevelPercent,
    'evSocPercent': ?evSocPercent,
    if (actualReturnAt != null)
      'actualReturnAt': actualReturnAt!.toUtc().toIso8601String(),
    'cleaningFeeVnd': cleaningFeeVnd,
    'etcTollsVnd': etcTollsVnd,
    'hasDispute': hasDispute,
    'disputeReason': ?disputeReason,
  };
}

/// Phản hồi ghi nhận biên bản bàn giao từ Backend.
@immutable
final class HandoverResponseDto {
  const HandoverResponseDto({
    required this.handoverId,
    required this.bookingId,
    required this.handoverType,
    required this.bookingStatus,
    required this.pointCount,
    required this.serverTimestamp,
    this.overKmFeeVnd = 0,
    this.lateFeeVnd = 0,
    this.evBatteryFeeVnd = 0,
    this.totalSurchargeVnd = 0,
    this.depositRefundNowVnd = 0,
    this.fineHold30dVnd = 0,
  });

  factory HandoverResponseDto.fromJson(Map<String, Object?> json) {
    return HandoverResponseDto(
      handoverId: _readString(json, 'handoverId'),
      bookingId: _readString(json, 'bookingId'),
      handoverType: _readString(json, 'handoverType', fallback: 'CHECK_IN'),
      bookingStatus: BookingStatus.fromApiValue(
        _readString(json, 'bookingStatus'),
      ),
      pointCount: _readInt(json, 'pointCount'),
      overKmFeeVnd: _readInt(json, 'overKmFeeVnd'),
      lateFeeVnd: _readInt(json, 'lateFeeVnd'),
      evBatteryFeeVnd: _readInt(json, 'evBatteryFeeVnd'),
      totalSurchargeVnd: _readInt(json, 'totalSurchargeVnd'),
      depositRefundNowVnd: _readInt(json, 'depositRefundNowVnd'),
      fineHold30dVnd: _readInt(json, 'fineHold30dVnd'),
      serverTimestamp: _readDateTime(json, 'serverTimestamp'),
    );
  }

  final String handoverId;
  final String bookingId;
  final String handoverType;
  final BookingStatus bookingStatus;
  final int pointCount;
  final int overKmFeeVnd;
  final int lateFeeVnd;
  final int evBatteryFeeVnd;
  final int totalSurchargeVnd;
  final int depositRefundNowVnd;
  final int fineHold30dVnd;
  final DateTime serverTimestamp;
}

/// Tóm tắt Thu nhập chờ thanh toán & Số dư đối soát của Chủ xe (`GET /v1/owner/earnings`).
@immutable
final class OwnerEarningsSummaryDto {
  const OwnerEarningsSummaryDto({
    required this.ownerId,
    required this.pendingEarningsVnd,
    required this.reconciliationBalanceVnd,
    required this.negativeBalanceVnd,
    required this.rollingReserveHeldVnd,
    required this.totalTaxWithheldVnd,
    required this.payoutCycle,
    this.holidayDepositHeldVnd = 0,
    this.payoutLockedUntil,
  });

  factory OwnerEarningsSummaryDto.fromJson(Map<String, Object?> json) {
    return OwnerEarningsSummaryDto(
      ownerId: _readString(json, 'ownerId'),
      pendingEarningsVnd: _readInt(json, 'pendingEarningsVnd'),
      reconciliationBalanceVnd: _readInt(json, 'reconciliationBalanceVnd'),
      negativeBalanceVnd: _readInt(json, 'negativeBalanceVnd'),
      rollingReserveHeldVnd: _readInt(json, 'rollingReserveHeldVnd'),
      totalTaxWithheldVnd: _readInt(json, 'totalTaxWithheldVnd'),
      holidayDepositHeldVnd: _readInt(json, 'holidayDepositHeldVnd'),
      payoutCycle: _readString(
        json,
        'payoutCycle',
        fallback: 'T+1_AFTER_24H_WINDOW',
      ),
      payoutLockedUntil: _readNullableDateTime(json, 'payoutLockedUntil'),
    );
  }

  final String ownerId;
  final int pendingEarningsVnd;
  final int reconciliationBalanceVnd;
  final int negativeBalanceVnd;
  final int rollingReserveHeldVnd;
  final int totalTaxWithheldVnd;
  final int holidayDepositHeldVnd;
  final String payoutCycle;
  final DateTime? payoutLockedUntil;
}

Map<String, Object?> _castStringKeyMap(Map<Object?, Object?> raw) {
  final result = <String, Object?>{};
  for (final entry in raw.entries) {
    result[entry.key.toString()] = entry.value;
  }
  return result;
}

Map<String, Object?> _readMap(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw is Map<String, Object?>) {
    return raw;
  }
  if (raw is Map) {
    return _castStringKeyMap(raw);
  }
  return const <String, Object?>{};
}

List<Object?> _readList(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw is List<Object?>) {
    return raw;
  }
  if (raw is List) {
    return raw.cast<Object?>();
  }
  return const <Object?>[];
}

String _readString(
  Map<String, Object?> json,
  String key, {
  String fallback = '',
}) {
  final raw = json[key];
  if (raw is String) {
    return raw;
  }
  return fallback;
}

String? _readNullableString(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw is String) {
    return raw;
  }
  return null;
}

int _readInt(Map<String, Object?> json, String key, {int fallback = 0}) {
  final raw = json[key];
  if (raw is int) {
    return raw;
  }
  if (raw is num) {
    return raw.round();
  }
  if (raw is String) {
    return int.tryParse(raw) ?? fallback;
  }
  return fallback;
}

double _readDouble(
  Map<String, Object?> json,
  String key, {
  double fallback = 0,
}) {
  final raw = json[key];
  if (raw is num) {
    return raw.toDouble();
  }
  if (raw is String) {
    return double.tryParse(raw) ?? fallback;
  }
  return fallback;
}

double? _readNullableDouble(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw is num) {
    return raw.toDouble();
  }
  if (raw is String) {
    return double.tryParse(raw);
  }
  return null;
}

bool _readBool(Map<String, Object?> json, String key, {bool fallback = false}) {
  final raw = json[key];
  if (raw is bool) {
    return raw;
  }
  return fallback;
}

DateTime _readDateTime(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw is String) {
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) {
      return parsed;
    }
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}

DateTime? _readNullableDateTime(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw is String) {
    return DateTime.tryParse(raw);
  }
  return null;
}
