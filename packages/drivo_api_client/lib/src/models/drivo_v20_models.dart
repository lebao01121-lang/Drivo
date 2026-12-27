import 'package:meta/meta.dart';

Map<String, Object?> _v20Map(Object? raw) {
  if (raw is Map<String, Object?>) {
    return raw;
  }
  if (raw is Map) {
    return raw.map<String, Object?>((k, v) => MapEntry(k.toString(), v));
  }
  return const <String, Object?>{};
}

List<Map<String, Object?>> _v20MapList(Object? raw) {
  if (raw is List) {
    return raw.map<Map<String, Object?>>(_v20Map).toList(growable: false);
  }
  return const <Map<String, Object?>>[];
}

List<String> _v20StrList(Object? raw) {
  if (raw is List) {
    return raw.map((e) => e.toString()).toList(growable: false);
  }
  return const <String>[];
}

String _v20Str(Map<String, Object?> json, String key, [String fallback = '']) {
  final value = json[key];
  return value is String ? value : fallback;
}

String? _v20NullableStr(Map<String, Object?> json, String key) {
  final value = json[key];
  return value is String ? value : null;
}

int _v20Int(Map<String, Object?> json, String key, [int fallback = 0]) {
  final value = json[key];
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.round();
  }
  if (value is String) {
    return int.tryParse(value) ?? fallback;
  }
  return fallback;
}

double _v20Double(
  Map<String, Object?> json,
  String key, [
  double fallback = 0,
]) {
  final value = json[key];
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value) ?? fallback;
  }
  return fallback;
}

bool _v20Bool(Map<String, Object?> json, String key, [bool fallback = false]) {
  final value = json[key];
  return value is bool ? value : fallback;
}

// === WS 1: TIER-2 DIGITAL KEY, HOURLY 4H-8H & OFFLINE BASEMENT RETURN ===

@immutable
final class IssueTier2TokenRequestDto {
  const IssueTier2TokenRequestDto({
    required this.bookingId,
    required this.devicePublicKeyFingerprint,
    required this.iotBoxId,
    this.permissions = const <String>['UNLOCK', 'LOCK', 'STATUS'],
  });

  final String bookingId;
  final String devicePublicKeyFingerprint;
  final String iotBoxId;
  final List<String> permissions;

  Map<String, Object?> toJson() => <String, Object?>{
    'bookingId': bookingId,
    'devicePublicKeyFingerprint': devicePublicKeyFingerprint,
    'iotBoxId': iotBoxId,
    'permissions': permissions,
  };
}

@immutable
final class Tier2OfflineAccessTokenDto {
  const Tier2OfflineAccessTokenDto({
    required this.tokenSerial,
    required this.bookingId,
    required this.userId,
    required this.devicePublicKeyFingerprint,
    required this.vehicleId,
    required this.iotBoxId,
    required this.validFrom,
    required this.validUntil,
    required this.permissions,
    required this.payloadCanonical,
    required this.ed25519SignatureHex,
    required this.serverPublicKeyPem,
    required this.revoked,
    required this.remoteEngineCutoffAllowed,
  });

  factory Tier2OfflineAccessTokenDto.fromJson(Map<String, Object?> json) {
    return Tier2OfflineAccessTokenDto(
      tokenSerial: _v20Str(json, 'tokenSerial'),
      bookingId: _v20Str(json, 'bookingId'),
      userId: _v20Str(json, 'userId'),
      devicePublicKeyFingerprint: _v20Str(json, 'devicePublicKeyFingerprint'),
      vehicleId: _v20Str(json, 'vehicleId'),
      iotBoxId: _v20Str(json, 'iotBoxId'),
      validFrom: _v20Str(json, 'validFrom'),
      validUntil: _v20Str(json, 'validUntil'),
      permissions: _v20StrList(json['permissions']),
      payloadCanonical: _v20Str(json, 'payloadCanonical'),
      ed25519SignatureHex: _v20Str(json, 'ed25519SignatureHex'),
      serverPublicKeyPem: _v20Str(json, 'serverPublicKeyPem'),
      revoked: _v20Bool(json, 'revoked'),
      remoteEngineCutoffAllowed: _v20Bool(json, 'remoteEngineCutoffAllowed'),
    );
  }

  final String tokenSerial;
  final String bookingId;
  final String userId;
  final String devicePublicKeyFingerprint;
  final String vehicleId;
  final String iotBoxId;
  final String validFrom;
  final String validUntil;
  final List<String> permissions;
  final String payloadCanonical;
  final String ed25519SignatureHex;
  final String serverPublicKeyPem;
  final bool revoked;
  final bool remoteEngineCutoffAllowed;
}

@immutable
final class KeylessFallbackRequestDto {
  const KeylessFallbackRequestDto({
    required this.bookingId,
    required this.failedTier,
    required this.failureReason,
    this.biometricReauthProof,
  });

  final String bookingId;
  final String failedTier;
  final String failureReason;
  final String? biometricReauthProof;

  Map<String, Object?> toJson() => <String, Object?>{
    'bookingId': bookingId,
    'failedTier': failedTier,
    'failureReason': failureReason,
    'biometricReauthProof': ?biometricReauthProof,
  };
}

@immutable
final class KeylessFallbackResponseDto {
  const KeylessFallbackResponseDto({
    required this.fallbackId,
    required this.bookingId,
    required this.nextTier,
    required this.instructionsVi,
    required this.instructionsEn,
    required this.techSupportTicketId,
    required this.techSlaMinutes,
    this.oneTimeKeypadOtp,
    this.emergencyKeyboxPin,
    this.expiresAt,
  });

  factory KeylessFallbackResponseDto.fromJson(Map<String, Object?> json) {
    return KeylessFallbackResponseDto(
      fallbackId: _v20Str(json, 'fallbackId'),
      bookingId: _v20Str(json, 'bookingId'),
      nextTier: _v20Str(json, 'nextTier', 'L2_KEYPAD_OTP'),
      instructionsVi: _v20Str(json, 'instructionsVi'),
      instructionsEn: _v20Str(json, 'instructionsEn'),
      techSupportTicketId: _v20Str(json, 'techSupportTicketId'),
      techSlaMinutes: _v20Int(json, 'techSlaMinutes', 5),
      oneTimeKeypadOtp: _v20NullableStr(json, 'oneTimeKeypadOtp'),
      emergencyKeyboxPin: _v20NullableStr(json, 'emergencyKeyboxPin'),
      expiresAt: _v20NullableStr(json, 'expiresAt'),
    );
  }

  final String fallbackId;
  final String bookingId;
  final String nextTier;
  final String instructionsVi;
  final String instructionsEn;
  final String techSupportTicketId;
  final int techSlaMinutes;
  final String? oneTimeKeypadOtp;
  final String? emergencyKeyboxPin;
  final String? expiresAt;
}

@immutable
final class KeylessTelemetryRequestDto {
  const KeylessTelemetryRequestDto({
    required this.bookingId,
    required this.vehicleId,
    required this.iotBoxId,
    required this.channel,
    required this.success,
    required this.latencyMs,
    required this.batteryVolts,
    this.errorCode,
  });

  final String bookingId;
  final String vehicleId;
  final String iotBoxId;
  final String channel;
  final bool success;
  final int latencyMs;
  final double batteryVolts;
  final String? errorCode;

  Map<String, Object?> toJson() => <String, Object?>{
    'bookingId': bookingId,
    'vehicleId': vehicleId,
    'iotBoxId': iotBoxId,
    'channel': channel,
    'success': success,
    'latencyMs': latencyMs,
    'batteryVolts': batteryVolts,
    'errorCode': ?errorCode,
  };
}

@immutable
final class KeylessTelemetrySummaryDto {
  const KeylessTelemetrySummaryDto({
    required this.totalAttempts,
    required this.successfulAttempts,
    required this.unlockSuccessRate,
    required this.slaTargetRate,
    required this.slaBreached,
    required this.lowBatteryAlerts,
  });

  factory KeylessTelemetrySummaryDto.fromJson(Map<String, Object?> json) {
    return KeylessTelemetrySummaryDto(
      totalAttempts: _v20Int(json, 'totalAttempts'),
      successfulAttempts: _v20Int(json, 'successfulAttempts'),
      unlockSuccessRate: _v20Double(json, 'unlockSuccessRate', 1.0),
      slaTargetRate: _v20Double(json, 'slaTargetRate', 0.995),
      slaBreached: _v20Bool(json, 'slaBreached'),
      lowBatteryAlerts: _v20Int(json, 'lowBatteryAlerts'),
    );
  }

  final int totalAttempts;
  final int successfulAttempts;
  final double unlockSuccessRate;
  final double slaTargetRate;
  final bool slaBreached;
  final int lowBatteryAlerts;
}

@immutable
final class HourlyQuoteRequestDto {
  const HourlyQuoteRequestDto({
    required this.vehicleId,
    required this.durationHours,
    required this.startAt,
  });

  final String vehicleId;
  final int durationHours;
  final DateTime startAt;

  Map<String, Object?> toJson() => <String, Object?>{
    'vehicleId': vehicleId,
    'durationHours': durationHours,
    'startAt': startAt.toUtc().toIso8601String(),
  };
}

@immutable
final class HourlyQuoteResponseDto {
  const HourlyQuoteResponseDto({
    required this.hourlyQuoteId,
    required this.vehicleId,
    required this.durationHours,
    required this.startAt,
    required this.endAt,
    required this.bufferedEndAt,
    required this.turnaroundBufferMinutes,
    required this.rentalBaseVnd,
    required this.renterServiceFeeVnd,
    required this.insuranceFeeVnd,
    required this.totalCustomerVnd,
    required this.estimatedCm1Vnd,
    required this.tier2KeylessVerified,
    required this.expiresAt,
  });

  factory HourlyQuoteResponseDto.fromJson(Map<String, Object?> json) {
    return HourlyQuoteResponseDto(
      hourlyQuoteId: _v20Str(json, 'hourlyQuoteId'),
      vehicleId: _v20Str(json, 'vehicleId'),
      durationHours: _v20Int(json, 'durationHours', 4),
      startAt: _v20Str(json, 'startAt'),
      endAt: _v20Str(json, 'endAt'),
      bufferedEndAt: _v20Str(json, 'bufferedEndAt'),
      turnaroundBufferMinutes: _v20Int(json, 'turnaroundBufferMinutes', 60),
      rentalBaseVnd: _v20Int(json, 'rentalBaseVnd'),
      renterServiceFeeVnd: _v20Int(json, 'renterServiceFeeVnd'),
      insuranceFeeVnd: _v20Int(json, 'insuranceFeeVnd'),
      totalCustomerVnd: _v20Int(json, 'totalCustomerVnd'),
      estimatedCm1Vnd: _v20Int(json, 'estimatedCm1Vnd'),
      tier2KeylessVerified: _v20Bool(json, 'tier2KeylessVerified'),
      expiresAt: _v20Str(json, 'expiresAt'),
    );
  }

  final String hourlyQuoteId;
  final String vehicleId;
  final int durationHours;
  final String startAt;
  final String endAt;
  final String bufferedEndAt;
  final int turnaroundBufferMinutes;
  final int rentalBaseVnd;
  final int renterServiceFeeVnd;
  final int insuranceFeeVnd;
  final int totalCustomerVnd;
  final int estimatedCm1Vnd;
  final bool tier2KeylessVerified;
  final String expiresAt;
}

@immutable
final class HourlyBookingRecordDto {
  const HourlyBookingRecordDto({
    required this.bookingId,
    required this.vehicleId,
    required this.renterId,
    required this.durationHours,
    required this.startAt,
    required this.endAt,
    required this.bufferedEndAt,
    required this.totalCustomerVnd,
    required this.estimatedCm1Vnd,
    required this.status,
  });

  factory HourlyBookingRecordDto.fromJson(Map<String, Object?> json) {
    return HourlyBookingRecordDto(
      bookingId: _v20Str(json, 'bookingId'),
      vehicleId: _v20Str(json, 'vehicleId'),
      renterId: _v20Str(json, 'renterId'),
      durationHours: _v20Int(json, 'durationHours', 4),
      startAt: _v20Str(json, 'startAt'),
      endAt: _v20Str(json, 'endAt'),
      bufferedEndAt: _v20Str(json, 'bufferedEndAt'),
      totalCustomerVnd: _v20Int(json, 'totalCustomerVnd'),
      estimatedCm1Vnd: _v20Int(json, 'estimatedCm1Vnd'),
      status: _v20Str(json, 'status', 'PENDING_PAYMENT'),
    );
  }

  final String bookingId;
  final String vehicleId;
  final String renterId;
  final int durationHours;
  final String startAt;
  final String endAt;
  final String bufferedEndAt;
  final int totalCustomerVnd;
  final int estimatedCm1Vnd;
  final String status;
}

@immutable
final class OfflineBasementSyncRequestDto {
  const OfflineBasementSyncRequestDto({
    required this.bookingId,
    required this.photoMediaIds,
    required this.odoKm,
    required this.payloadSha256,
    required this.monotonicTimestampMs,
    required this.hardwareSignatureBase64,
    required this.devicePublicKeyPem,
    required this.boxAckSignatureBase64,
    this.evSocPercent,
    this.fuelLevelPercent,
    this.doorsLockedConfirmed = true,
  });

  final String bookingId;
  final List<String> photoMediaIds;
  final int odoKm;
  final double? evSocPercent;
  final int? fuelLevelPercent;
  final String payloadSha256;
  final int monotonicTimestampMs;
  final String hardwareSignatureBase64;
  final String devicePublicKeyPem;
  final String boxAckSignatureBase64;
  final bool doorsLockedConfirmed;

  Map<String, Object?> toJson() => <String, Object?>{
    'bookingId': bookingId,
    'photoMediaIds': photoMediaIds,
    'odoKm': odoKm,
    'evSocPercent': ?evSocPercent,
    'fuelLevelPercent': ?fuelLevelPercent,
    'payloadSha256': payloadSha256,
    'monotonicTimestampMs': monotonicTimestampMs,
    'hardwareSignatureBase64': hardwareSignatureBase64,
    'devicePublicKeyPem': devicePublicKeyPem,
    'boxAckSignatureBase64': boxAckSignatureBase64,
    'doorsLockedConfirmed': doorsLockedConfirmed,
  };
}

@immutable
final class OfflineBasementSyncResponseDto {
  const OfflineBasementSyncResponseDto({
    required this.syncId,
    required this.bookingId,
    required this.hardwareSignatureVerified,
    required this.monotonicTimestampAccepted,
    required this.doorLockAckVerified,
    required this.bookingStatus,
    required this.wormSyncedAt,
  });

  factory OfflineBasementSyncResponseDto.fromJson(Map<String, Object?> json) {
    return OfflineBasementSyncResponseDto(
      syncId: _v20Str(json, 'syncId'),
      bookingId: _v20Str(json, 'bookingId'),
      hardwareSignatureVerified: _v20Bool(json, 'hardwareSignatureVerified'),
      monotonicTimestampAccepted: _v20Bool(json, 'monotonicTimestampAccepted'),
      doorLockAckVerified: _v20Bool(json, 'doorLockAckVerified'),
      bookingStatus: _v20Str(json, 'bookingStatus', 'SETTLEMENT_WINDOW_24H'),
      wormSyncedAt: _v20Str(json, 'wormSyncedAt'),
    );
  }

  final String syncId;
  final String bookingId;
  final bool hardwareSignatureVerified;
  final bool monotonicTimestampAccepted;
  final bool doorLockAckVerified;
  final String bookingStatus;
  final String wormSyncedAt;
}

// === WS 2: DUAL-GPS & SOC 24/7 ===

@immutable
final class DualGpsDeviceRecordDto {
  const DualGpsDeviceRecordDto({
    required this.deviceId,
    required this.vehicleId,
    required this.deviceRole,
    required this.trackingMode,
    required this.batteryPercent,
    required this.powerConnected,
    required this.registeredAt,
  });

  factory DualGpsDeviceRecordDto.fromJson(Map<String, Object?> json) {
    return DualGpsDeviceRecordDto(
      deviceId: _v20Str(json, 'deviceId'),
      vehicleId: _v20Str(json, 'vehicleId'),
      deviceRole: _v20Str(json, 'deviceRole', 'PRIMARY_WIRED'),
      trackingMode: _v20Str(json, 'trackingMode', 'COARSE_15_30M'),
      batteryPercent: _v20Int(json, 'batteryPercent', 100),
      powerConnected: _v20Bool(json, 'powerConnected', true),
      registeredAt: _v20Str(json, 'registeredAt'),
    );
  }

  final String deviceId;
  final String vehicleId;
  final String deviceRole;
  final String trackingMode;
  final int batteryPercent;
  final bool powerConnected;
  final String registeredAt;
}

@immutable
final class SecurityIncidentTicketDto {
  const SecurityIncidentTicketDto({
    required this.ticketId,
    required this.vehicleId,
    required this.level,
    required this.anomalies,
    required this.status,
    required this.slaMinutes,
    required this.slaDeadlineAt,
    required this.withinSla,
    required this.remoteEngineCutoffAllowed,
    required this.createdAt,
    this.bookingId,
    this.acknowledgedAt,
    this.responseLatencyMs,
    this.operatorNote,
  });

  factory SecurityIncidentTicketDto.fromJson(Map<String, Object?> json) {
    return SecurityIncidentTicketDto(
      ticketId: _v20Str(json, 'ticketId'),
      vehicleId: _v20Str(json, 'vehicleId'),
      bookingId: _v20NullableStr(json, 'bookingId'),
      level: _v20Str(json, 'level', 'L4'),
      anomalies: _v20StrList(json['anomalies']),
      status: _v20Str(json, 'status', 'OPEN'),
      slaMinutes: _v20Int(json, 'slaMinutes', 10),
      slaDeadlineAt: _v20Str(json, 'slaDeadlineAt'),
      acknowledgedAt: _v20NullableStr(json, 'acknowledgedAt'),
      responseLatencyMs: json['responseLatencyMs'] is num
          ? (json['responseLatencyMs']! as num).round()
          : null,
      withinSla: _v20Bool(json, 'withinSla', true),
      operatorNote: _v20NullableStr(json, 'operatorNote'),
      remoteEngineCutoffAllowed: _v20Bool(json, 'remoteEngineCutoffAllowed'),
      createdAt: _v20Str(json, 'createdAt'),
    );
  }

  final String ticketId;
  final String vehicleId;
  final String? bookingId;
  final String level;
  final List<String> anomalies;
  final String status;
  final int slaMinutes;
  final String slaDeadlineAt;
  final String? acknowledgedAt;
  final int? responseLatencyMs;
  final bool withinSla;
  final String? operatorNote;
  final bool remoteEngineCutoffAllowed;
  final String createdAt;
}

@immutable
final class DualGpsHealthReportDto {
  const DualGpsHealthReportDto({
    required this.vehicleId,
    required this.trackingMode,
    required this.refreshIntervalMinutes,
    required this.hiddenLocationRedacted,
    required this.remoteEngineCutoffAllowed,
    this.primaryDevice,
    this.secondaryDevice,
    this.activeSocIncident,
  });

  factory DualGpsHealthReportDto.fromJson(Map<String, Object?> json) {
    final primaryRaw = _v20Map(json['primaryDevice']);
    final secondaryRaw = _v20Map(json['secondaryDevice']);
    final incidentRaw = _v20Map(json['activeSocIncident']);
    return DualGpsHealthReportDto(
      vehicleId: _v20Str(json, 'vehicleId'),
      trackingMode: _v20Str(json, 'trackingMode', 'COARSE_15_30M'),
      refreshIntervalMinutes: _v20Int(json, 'refreshIntervalMinutes', 15),
      primaryDevice: primaryRaw.isEmpty
          ? null
          : DualGpsDeviceRecordDto.fromJson(primaryRaw),
      secondaryDevice: secondaryRaw.isEmpty
          ? null
          : DualGpsDeviceRecordDto.fromJson(secondaryRaw),
      activeSocIncident: incidentRaw.isEmpty
          ? null
          : SecurityIncidentTicketDto.fromJson(incidentRaw),
      hiddenLocationRedacted: _v20Bool(json, 'hiddenLocationRedacted', true),
      remoteEngineCutoffAllowed: _v20Bool(json, 'remoteEngineCutoffAllowed'),
    );
  }

  final String vehicleId;
  final String trackingMode;
  final int refreshIntervalMinutes;
  final DualGpsDeviceRecordDto? primaryDevice;
  final DualGpsDeviceRecordDto? secondaryDevice;
  final SecurityIncidentTicketDto? activeSocIncident;
  final bool hiddenLocationRedacted;
  final bool remoteEngineCutoffAllowed;
}

// === WS 3: YELLOW-PLATE CHAUFFEUR, EMPTY-LEG & RFQ ===

@immutable
final class YellowPlateVehicleDto {
  const YellowPlateVehicleDto({
    required this.vehicleId,
    required this.enterpriseId,
    required this.title,
    required this.licensePlate,
    required this.plateColor,
    required this.seats,
    required this.cityCode,
    required this.contractBadgeNumber,
    required this.contractBadgeExpiresAt,
    required this.commercialInspectionExpiresAt,
    required this.passengerInsuranceExpiresAt,
    required this.dailyChauffeurRateVnd,
    required this.status,
  });

  factory YellowPlateVehicleDto.fromJson(Map<String, Object?> json) {
    return YellowPlateVehicleDto(
      vehicleId: _v20Str(json, 'vehicleId'),
      enterpriseId: _v20Str(json, 'enterpriseId'),
      title: _v20Str(json, 'title'),
      licensePlate: _v20Str(json, 'licensePlate'),
      plateColor: _v20Str(json, 'plateColor', 'YELLOW'),
      seats: _v20Int(json, 'seats', 7),
      cityCode: _v20Str(json, 'cityCode', 'SGN'),
      contractBadgeNumber: _v20Str(json, 'contractBadgeNumber'),
      contractBadgeExpiresAt: _v20Str(json, 'contractBadgeExpiresAt'),
      commercialInspectionExpiresAt: _v20Str(
        json,
        'commercialInspectionExpiresAt',
      ),
      passengerInsuranceExpiresAt: _v20Str(json, 'passengerInsuranceExpiresAt'),
      dailyChauffeurRateVnd: _v20Int(json, 'dailyChauffeurRateVnd'),
      status: _v20Str(json, 'status', 'ACTIVE'),
    );
  }

  final String vehicleId;
  final String enterpriseId;
  final String title;
  final String licensePlate;
  final String plateColor;
  final int seats;
  final String cityCode;
  final String contractBadgeNumber;
  final String contractBadgeExpiresAt;
  final String commercialInspectionExpiresAt;
  final String passengerInsuranceExpiresAt;
  final int dailyChauffeurRateVnd;
  final String status;
}

@immutable
final class TransportDriverProfileDto {
  const TransportDriverProfileDto({
    required this.driverId,
    required this.enterpriseId,
    required this.fullName,
    required this.licenseClass,
    required this.continuousDrivingMinutesToday,
    required this.totalDrivingMinutesToday,
    required this.compliantLaw2024,
  });

  factory TransportDriverProfileDto.fromJson(Map<String, Object?> json) {
    return TransportDriverProfileDto(
      driverId: _v20Str(json, 'driverId'),
      enterpriseId: _v20Str(json, 'enterpriseId'),
      fullName: _v20Str(json, 'fullName'),
      licenseClass: _v20Str(json, 'licenseClass', 'D'),
      continuousDrivingMinutesToday: _v20Int(
        json,
        'continuousDrivingMinutesToday',
      ),
      totalDrivingMinutesToday: _v20Int(json, 'totalDrivingMinutesToday'),
      compliantLaw2024: _v20Bool(json, 'compliantLaw2024', true),
    );
  }

  final String driverId;
  final String enterpriseId;
  final String fullName;
  final String licenseClass;
  final int continuousDrivingMinutesToday;
  final int totalDrivingMinutesToday;
  final bool compliantLaw2024;
}

@immutable
final class DrivingHoursCheckResponseDto {
  const DrivingHoursCheckResponseDto({
    required this.driverId,
    required this.allowed,
    required this.projectedContinuousMinutes,
    required this.maxContinuousMinutes,
    required this.projectedDailyMinutes,
    required this.maxDailyMinutes,
    required this.reason,
  });

  factory DrivingHoursCheckResponseDto.fromJson(Map<String, Object?> json) {
    return DrivingHoursCheckResponseDto(
      driverId: _v20Str(json, 'driverId'),
      allowed: _v20Bool(json, 'allowed'),
      projectedContinuousMinutes: _v20Int(json, 'projectedContinuousMinutes'),
      maxContinuousMinutes: _v20Int(json, 'maxContinuousMinutes', 240),
      projectedDailyMinutes: _v20Int(json, 'projectedDailyMinutes'),
      maxDailyMinutes: _v20Int(json, 'maxDailyMinutes', 600),
      reason: _v20Str(json, 'reason'),
    );
  }

  final String driverId;
  final bool allowed;
  final int projectedContinuousMinutes;
  final int maxContinuousMinutes;
  final int projectedDailyMinutes;
  final int maxDailyMinutes;
  final String reason;
}

@immutable
final class CreateChauffeurBookingRequestDto {
  const CreateChauffeurBookingRequestDto({
    required this.transportVehicleId,
    required this.driverId,
    required this.pickupLocation,
    required this.dropoffLocation,
    required this.startAt,
    required this.estimatedDurationMinutes,
    required this.passengerManifest,
  });

  final String transportVehicleId;
  final String driverId;
  final String pickupLocation;
  final String dropoffLocation;
  final DateTime startAt;
  final int estimatedDurationMinutes;
  final List<Map<String, Object?>> passengerManifest;

  Map<String, Object?> toJson() => <String, Object?>{
    'transportVehicleId': transportVehicleId,
    'driverId': driverId,
    'pickupLocation': pickupLocation,
    'dropoffLocation': dropoffLocation,
    'startAt': startAt.toUtc().toIso8601String(),
    'estimatedDurationMinutes': estimatedDurationMinutes,
    'passengerManifest': passengerManifest,
  };
}

@immutable
final class ChauffeurBookingRecordDto {
  const ChauffeurBookingRecordDto({
    required this.chauffeurBookingId,
    required this.transportVehicleId,
    required this.enterpriseId,
    required this.driverId,
    required this.plateColor,
    required this.passengerManifest,
    required this.electronicTransportContractRef,
    required this.allInTotalVnd,
    required this.dispatchStatus,
    required this.createdAt,
    this.pickupLocation,
    this.dropoffLocation,
  });

  factory ChauffeurBookingRecordDto.fromJson(Map<String, Object?> json) {
    return ChauffeurBookingRecordDto(
      chauffeurBookingId: _v20Str(json, 'chauffeurBookingId'),
      transportVehicleId: _v20Str(json, 'transportVehicleId'),
      enterpriseId: _v20Str(json, 'enterpriseId'),
      driverId: _v20Str(json, 'driverId'),
      plateColor: _v20Str(json, 'plateColor', 'YELLOW'),
      pickupLocation: _v20NullableStr(json, 'pickupLocation'),
      dropoffLocation: _v20NullableStr(json, 'dropoffLocation'),
      passengerManifest: _v20MapList(json['passengerManifest']),
      electronicTransportContractRef: _v20Str(
        json,
        'electronicTransportContractRef',
      ),
      allInTotalVnd: _v20Int(json, 'allInTotalVnd'),
      dispatchStatus: _v20Str(json, 'dispatchStatus', 'ASSIGNED'),
      createdAt: _v20Str(json, 'createdAt'),
    );
  }

  final String chauffeurBookingId;
  final String transportVehicleId;
  final String enterpriseId;
  final String driverId;
  final String plateColor;
  final String? pickupLocation;
  final String? dropoffLocation;
  final List<Map<String, Object?>> passengerManifest;
  final String electronicTransportContractRef;
  final int allInTotalVnd;
  final String dispatchStatus;
  final String createdAt;
}

@immutable
final class EmptyLegListingDto {
  const EmptyLegListingDto({
    required this.emptyLegId,
    required this.transportVehicleId,
    required this.driverId,
    required this.originCityCode,
    required this.destinationCityCode,
    required this.departureAt,
    required this.bookingMode,
    required this.matchingMode,
    required this.standardOutboundFareVnd,
    required this.charterPriceVnd,
    required this.discountPercent,
    required this.status,
  });

  factory EmptyLegListingDto.fromJson(Map<String, Object?> json) {
    return EmptyLegListingDto(
      emptyLegId: _v20Str(json, 'emptyLegId'),
      transportVehicleId: _v20Str(json, 'transportVehicleId'),
      driverId: _v20Str(json, 'driverId'),
      originCityCode: _v20Str(json, 'originCityCode'),
      destinationCityCode: _v20Str(json, 'destinationCityCode'),
      departureAt: _v20Str(json, 'departureAt'),
      bookingMode: _v20Str(json, 'bookingMode', 'WHOLE_VEHICLE_CHARTER_ONLY'),
      matchingMode: _v20Str(json, 'matchingMode', 'MANUAL_CONCIERGE_PILOT'),
      standardOutboundFareVnd: _v20Int(json, 'standardOutboundFareVnd'),
      charterPriceVnd: _v20Int(json, 'charterPriceVnd'),
      discountPercent: _v20Double(json, 'discountPercent'),
      status: _v20Str(json, 'status', 'OPEN'),
    );
  }

  final String emptyLegId;
  final String transportVehicleId;
  final String driverId;
  final String originCityCode;
  final String destinationCityCode;
  final String departureAt;
  final String bookingMode;
  final String matchingMode;
  final int standardOutboundFareVnd;
  final int charterPriceVnd;
  final double discountPercent;
  final String status;
}

@immutable
final class BookEmptyLegRequestDto {
  const BookEmptyLegRequestDto({
    required this.passengerManifest,
    this.bookingMode = 'WHOLE_VEHICLE_CHARTER_ONLY',
    this.pooledWithOtherRenters = false,
    this.selfDriveDropOffAtDestinationLot = false,
  });

  final String bookingMode;
  final bool pooledWithOtherRenters;
  final bool selfDriveDropOffAtDestinationLot;
  final List<Map<String, Object?>> passengerManifest;

  Map<String, Object?> toJson() => <String, Object?>{
    'bookingMode': bookingMode,
    'pooledWithOtherRenters': pooledWithOtherRenters,
    'selfDriveDropOffAtDestinationLot': selfDriveDropOffAtDestinationLot,
    'passengerManifest': passengerManifest,
  };
}

@immutable
final class EmptyLegBookingRecordDto {
  const EmptyLegBookingRecordDto({
    required this.emptyLegBookingId,
    required this.emptyLegId,
    required this.bookingMode,
    required this.matchingMode,
    required this.status,
    required this.charterPriceVnd,
    required this.electronicTransportContractRef,
  });

  factory EmptyLegBookingRecordDto.fromJson(Map<String, Object?> json) {
    return EmptyLegBookingRecordDto(
      emptyLegBookingId: _v20Str(json, 'emptyLegBookingId'),
      emptyLegId: _v20Str(json, 'emptyLegId'),
      bookingMode: _v20Str(json, 'bookingMode', 'WHOLE_VEHICLE_CHARTER_ONLY'),
      matchingMode: _v20Str(json, 'matchingMode', 'MANUAL_CONCIERGE_PILOT'),
      status: _v20Str(json, 'status', 'CONFIRMED'),
      charterPriceVnd: _v20Int(json, 'charterPriceVnd'),
      electronicTransportContractRef: _v20Str(
        json,
        'electronicTransportContractRef',
      ),
    );
  }

  final String emptyLegBookingId;
  final String emptyLegId;
  final String bookingMode;
  final String matchingMode;
  final String status;
  final int charterPriceVnd;
  final String electronicTransportContractRef;
}

@immutable
final class CreateRfqRequestDto {
  const CreateRfqRequestDto({
    required this.eventType,
    required this.cityCode,
    required this.itineraryStops,
    required this.startAt,
    required this.endAt,
    required this.passengerCount,
    this.notes,
  });

  final String eventType;
  final String cityCode;
  final List<String> itineraryStops;
  final DateTime startAt;
  final DateTime endAt;
  final int passengerCount;
  final String? notes;

  Map<String, Object?> toJson() => <String, Object?>{
    'eventType': eventType,
    'cityCode': cityCode,
    'itineraryStops': itineraryStops,
    'startAt': startAt.toUtc().toIso8601String(),
    'endAt': endAt.toUtc().toIso8601String(),
    'passengerCount': passengerCount,
    'notes': ?notes,
  };
}

@immutable
final class RfqBidRecordDto {
  const RfqBidRecordDto({
    required this.bidId,
    required this.rfqId,
    required this.enterpriseId,
    required this.transportVehicleId,
    required this.driverId,
    required this.allInQuoteVnd,
    required this.expiresAt,
    required this.status,
  });

  factory RfqBidRecordDto.fromJson(Map<String, Object?> json) {
    return RfqBidRecordDto(
      bidId: _v20Str(json, 'bidId'),
      rfqId: _v20Str(json, 'rfqId'),
      enterpriseId: _v20Str(json, 'enterpriseId'),
      transportVehicleId: _v20Str(json, 'transportVehicleId'),
      driverId: _v20Str(json, 'driverId'),
      allInQuoteVnd: _v20Int(json, 'allInQuoteVnd'),
      expiresAt: _v20Str(json, 'expiresAt'),
      status: _v20Str(json, 'status', 'OPEN'),
    );
  }

  final String bidId;
  final String rfqId;
  final String enterpriseId;
  final String transportVehicleId;
  final String driverId;
  final int allInQuoteVnd;
  final String expiresAt;
  final String status;
}

@immutable
final class RfqRecordDto {
  const RfqRecordDto({
    required this.rfqId,
    required this.eventType,
    required this.cityCode,
    required this.itineraryStops,
    required this.passengerCount,
    required this.status,
    required this.bids,
    this.winningBidId,
  });

  factory RfqRecordDto.fromJson(Map<String, Object?> json) {
    return RfqRecordDto(
      rfqId: _v20Str(json, 'rfqId'),
      eventType: _v20Str(json, 'eventType'),
      cityCode: _v20Str(json, 'cityCode'),
      itineraryStops: _v20StrList(json['itineraryStops']),
      passengerCount: _v20Int(json, 'passengerCount'),
      status: _v20Str(json, 'status', 'OPEN'),
      winningBidId: _v20NullableStr(json, 'winningBidId'),
      bids: _v20MapList(json['bids'])
          .map(RfqBidRecordDto.fromJson)
          .toList(growable: false),
    );
  }

  final String rfqId;
  final String eventType;
  final String cityCode;
  final List<String> itineraryStops;
  final int passengerCount;
  final String status;
  final String? winningBidId;
  final List<RfqBidRecordDto> bids;
}

@immutable
final class RfqAwardResponseDto {
  const RfqAwardResponseDto({
    required this.rfqId,
    required this.winningBidId,
    required this.chauffeurBooking,
    required this.closedCompetingBidIds,
  });

  factory RfqAwardResponseDto.fromJson(Map<String, Object?> json) {
    return RfqAwardResponseDto(
      rfqId: _v20Str(json, 'rfqId'),
      winningBidId: _v20Str(json, 'winningBidId'),
      chauffeurBooking: ChauffeurBookingRecordDto.fromJson(
        _v20Map(json['chauffeurBooking']),
      ),
      closedCompetingBidIds: _v20StrList(json['closedCompetingBidIds']),
    );
  }

  final String rfqId;
  final String winningBidId;
  final ChauffeurBookingRecordDto chauffeurBooking;
  final List<String> closedCompetingBidIds;
}

// === WS 4: B2B CORPORATE DRIVER ===

@immutable
final class B2bEmployeeRecordDto {
  const B2bEmployeeRecordDto({
    required this.invitationId,
    required this.corporateId,
    required this.email,
    required this.fullName,
    required this.role,
    required this.costCenterId,
    required this.status,
    required this.personalEkycVerified,
    required this.personalGplxVerified,
    this.userId,
  });

  factory B2bEmployeeRecordDto.fromJson(Map<String, Object?> json) {
    return B2bEmployeeRecordDto(
      invitationId: _v20Str(json, 'invitationId'),
      corporateId: _v20Str(json, 'corporateId'),
      userId: _v20NullableStr(json, 'userId'),
      email: _v20Str(json, 'email'),
      fullName: _v20Str(json, 'fullName'),
      role: _v20Str(json, 'role', 'AUTHORIZED_EMPLOYEE'),
      costCenterId: _v20Str(json, 'costCenterId'),
      status: _v20Str(json, 'status', 'INVITED'),
      personalEkycVerified: _v20Bool(json, 'personalEkycVerified'),
      personalGplxVerified: _v20Bool(json, 'personalGplxVerified'),
    );
  }

  final String invitationId;
  final String corporateId;
  final String? userId;
  final String email;
  final String fullName;
  final String role;
  final String costCenterId;
  final String status;
  final bool personalEkycVerified;
  final bool personalGplxVerified;
}

@immutable
final class B2bVatReadyVehicleDto {
  const B2bVatReadyVehicleDto({
    required this.vehicleId,
    required this.title,
    required this.cityCode,
    required this.dailyBaseRateVnd,
    required this.isB2bVatReady,
    required this.vatEligibilityModel,
  });

  factory B2bVatReadyVehicleDto.fromJson(Map<String, Object?> json) {
    return B2bVatReadyVehicleDto(
      vehicleId: _v20Str(json, 'vehicleId'),
      title: _v20Str(json, 'title'),
      cityCode: _v20Str(json, 'cityCode', 'SGN'),
      dailyBaseRateVnd: _v20Int(json, 'dailyBaseRateVnd'),
      isB2bVatReady: _v20Bool(json, 'isB2bVatReady'),
      vatEligibilityModel: _v20Str(
        json,
        'vatEligibilityModel',
        'LEGAL_ENTITY_FLEET',
      ),
    );
  }

  final String vehicleId;
  final String title;
  final String cityCode;
  final int dailyBaseRateVnd;
  final bool isB2bVatReady;
  final String vatEligibilityModel;
}

@immutable
final class B2bBookingRecordDto {
  const B2bBookingRecordDto({
    required this.b2bBookingId,
    required this.corporateId,
    required this.costCenterId,
    required this.vehicleId,
    required this.authorizedDriverUserId,
    required this.serviceType,
    required this.requireVatInvoice,
    required this.vatEligibilityModel,
    required this.totalAmountVnd,
    required this.approvalStatus,
    required this.ledgerJournalId,
  });

  factory B2bBookingRecordDto.fromJson(Map<String, Object?> json) {
    return B2bBookingRecordDto(
      b2bBookingId: _v20Str(json, 'b2bBookingId'),
      corporateId: _v20Str(json, 'corporateId'),
      costCenterId: _v20Str(json, 'costCenterId'),
      vehicleId: _v20Str(json, 'vehicleId'),
      authorizedDriverUserId: _v20Str(json, 'authorizedDriverUserId'),
      serviceType: _v20Str(json, 'serviceType', 'SELF_DRIVE'),
      requireVatInvoice: _v20Bool(json, 'requireVatInvoice', true),
      vatEligibilityModel: _v20Str(json, 'vatEligibilityModel'),
      totalAmountVnd: _v20Int(json, 'totalAmountVnd'),
      approvalStatus: _v20Str(json, 'approvalStatus', 'APPROVED'),
      ledgerJournalId: _v20Str(json, 'ledgerJournalId'),
    );
  }

  final String b2bBookingId;
  final String corporateId;
  final String costCenterId;
  final String vehicleId;
  final String authorizedDriverUserId;
  final String serviceType;
  final bool requireVatInvoice;
  final String vatEligibilityModel;
  final int totalAmountVnd;
  final String approvalStatus;
  final String ledgerJournalId;
}

// === WS 5: TRUST SCORE ML V2, DYNAMIC PRICING & EV OEM ===

@immutable
final class TrustScoreMlReasonCodeDto {
  const TrustScoreMlReasonCodeDto({
    required this.code,
    required this.impactDirection,
    required this.weightContribution,
    required this.labelVi,
    required this.labelEn,
  });

  factory TrustScoreMlReasonCodeDto.fromJson(Map<String, Object?> json) {
    return TrustScoreMlReasonCodeDto(
      code: _v20Str(json, 'code'),
      impactDirection: _v20Str(json, 'impactDirection', 'POSITIVE'),
      weightContribution: _v20Double(json, 'weightContribution'),
      labelVi: _v20Str(json, 'labelVi'),
      labelEn: _v20Str(json, 'labelEn'),
    );
  }

  final String code;
  final String impactDirection;
  final double weightContribution;
  final String labelVi;
  final String labelEn;
}

@immutable
final class TrustScoreMlProfileDto {
  const TrustScoreMlProfileDto({
    required this.userId,
    required this.mode,
    required this.riskProbability,
    required this.mlNormalizedScore,
    required this.mlTier,
    required this.ruleBasedV1Score,
    required this.ruleBasedV1Tier,
    required this.effectiveScore,
    required this.effectiveTier,
    required this.topReasonCodes,
    required this.labeledCompletedTripsCount,
    required this.minLabeledTripsRequired,
    required this.usesExternalCreditData,
    required this.usesBhxhData,
    required this.law91AppealEndpoint,
  });

  factory TrustScoreMlProfileDto.fromJson(Map<String, Object?> json) {
    return TrustScoreMlProfileDto(
      userId: _v20Str(json, 'userId'),
      mode: _v20Str(json, 'mode', 'CHAMPION_CHALLENGER_SHADOW'),
      riskProbability: _v20Double(json, 'riskProbability'),
      mlNormalizedScore: _v20Int(json, 'mlNormalizedScore'),
      mlTier: _v20Str(json, 'mlTier', 'A'),
      ruleBasedV1Score: _v20Int(json, 'ruleBasedV1Score'),
      ruleBasedV1Tier: _v20Str(json, 'ruleBasedV1Tier', 'A'),
      effectiveScore: _v20Int(json, 'effectiveScore'),
      effectiveTier: _v20Str(json, 'effectiveTier', 'A'),
      topReasonCodes: _v20MapList(json['topReasonCodes'])
          .map(TrustScoreMlReasonCodeDto.fromJson)
          .toList(growable: false),
      labeledCompletedTripsCount: _v20Int(json, 'labeledCompletedTripsCount'),
      minLabeledTripsRequired: _v20Int(json, 'minLabeledTripsRequired', 10000),
      usesExternalCreditData: _v20Bool(json, 'usesExternalCreditData'),
      usesBhxhData: _v20Bool(json, 'usesBhxhData'),
      law91AppealEndpoint: _v20Str(
        json,
        'law91AppealEndpoint',
        '/v1/trust-score/appeals',
      ),
    );
  }

  final String userId;
  final String mode;
  final double riskProbability;
  final int mlNormalizedScore;
  final String mlTier;
  final int ruleBasedV1Score;
  final String ruleBasedV1Tier;
  final int effectiveScore;
  final String effectiveTier;
  final List<TrustScoreMlReasonCodeDto> topReasonCodes;
  final int labeledCompletedTripsCount;
  final int minLabeledTripsRequired;
  final bool usesExternalCreditData;
  final bool usesBhxhData;
  final String law91AppealEndpoint;
}

@immutable
final class DynamicPricingSuggestionDto {
  const DynamicPricingSuggestionDto({
    required this.vehicleId,
    required this.cityCode,
    required this.currentDailyRateVnd,
    required this.suggestedDailyRateVnd,
    required this.ownerMinFloorVnd,
    required this.ownerMaxCeilingVnd,
    required this.demandMultiplier,
    required this.occupancyRate,
    required this.clampedToOwnerBounds,
    required this.frozenOnBooking,
    required this.rationaleVi,
    required this.rationaleEn,
  });

  factory DynamicPricingSuggestionDto.fromJson(Map<String, Object?> json) {
    return DynamicPricingSuggestionDto(
      vehicleId: _v20Str(json, 'vehicleId'),
      cityCode: _v20Str(json, 'cityCode', 'SGN'),
      currentDailyRateVnd: _v20Int(json, 'currentDailyRateVnd'),
      suggestedDailyRateVnd: _v20Int(json, 'suggestedDailyRateVnd'),
      ownerMinFloorVnd: _v20Int(json, 'ownerMinFloorVnd'),
      ownerMaxCeilingVnd: _v20Int(json, 'ownerMaxCeilingVnd'),
      demandMultiplier: _v20Double(json, 'demandMultiplier', 1.0),
      occupancyRate: _v20Double(json, 'occupancyRate'),
      clampedToOwnerBounds: _v20Bool(json, 'clampedToOwnerBounds', true),
      frozenOnBooking: _v20Bool(json, 'frozenOnBooking', true),
      rationaleVi: _v20Str(json, 'rationaleVi'),
      rationaleEn: _v20Str(json, 'rationaleEn'),
    );
  }

  final String vehicleId;
  final String cityCode;
  final int currentDailyRateVnd;
  final int suggestedDailyRateVnd;
  final int ownerMinFloorVnd;
  final int ownerMaxCeilingVnd;
  final double demandMultiplier;
  final double occupancyRate;
  final bool clampedToOwnerBounds;
  final bool frozenOnBooking;
  final String rationaleVi;
  final String rationaleEn;
}

@immutable
final class ApplyDynamicPricingRequestDto {
  const ApplyDynamicPricingRequestDto({
    required this.applySuggestedRateVnd,
    this.ownerMinFloorVnd,
    this.ownerMaxCeilingVnd,
    this.autoAdjustEnabled,
  });

  final int applySuggestedRateVnd;
  final int? ownerMinFloorVnd;
  final int? ownerMaxCeilingVnd;
  final bool? autoAdjustEnabled;

  Map<String, Object?> toJson() => <String, Object?>{
    'applySuggestedRateVnd': applySuggestedRateVnd,
    'ownerMinFloorVnd': ?ownerMinFloorVnd,
    'ownerMaxCeilingVnd': ?ownerMaxCeilingVnd,
    'autoAdjustEnabled': ?autoAdjustEnabled,
  };
}

@immutable
final class DynamicPricingApplyResponseDto {
  const DynamicPricingApplyResponseDto({
    required this.vehicleId,
    required this.appliedDailyRateVnd,
    required this.ownerMinFloorVnd,
    required this.ownerMaxCeilingVnd,
    required this.frozenOnExistingBookings,
  });

  factory DynamicPricingApplyResponseDto.fromJson(Map<String, Object?> json) {
    return DynamicPricingApplyResponseDto(
      vehicleId: _v20Str(json, 'vehicleId'),
      appliedDailyRateVnd: _v20Int(json, 'appliedDailyRateVnd'),
      ownerMinFloorVnd: _v20Int(json, 'ownerMinFloorVnd'),
      ownerMaxCeilingVnd: _v20Int(json, 'ownerMaxCeilingVnd'),
      frozenOnExistingBookings: _v20Bool(
        json,
        'frozenOnExistingBookings',
        true,
      ),
    );
  }

  final String vehicleId;
  final int appliedDailyRateVnd;
  final int ownerMinFloorVnd;
  final int ownerMaxCeilingVnd;
  final bool frozenOnExistingBookings;
}

@immutable
final class ConnectEvOemRequestDto {
  const ConnectEvOemRequestDto({
    required this.vehicleId,
    required this.oemProvider,
    required this.oauthConsentCode,
    required this.ownerConsentGranted,
  });

  final String vehicleId;
  final String oemProvider;
  final String oauthConsentCode;
  final bool ownerConsentGranted;

  Map<String, Object?> toJson() => <String, Object?>{
    'vehicleId': vehicleId,
    'oemProvider': oemProvider,
    'oauthConsentCode': oauthConsentCode,
    'ownerConsentGranted': ownerConsentGranted,
  };
}

@immutable
final class EvOemConnectionRecordDto {
  const EvOemConnectionRecordDto({
    required this.connectionId,
    required this.vehicleId,
    required this.oemProvider,
    required this.status,
    required this.connectedAt,
  });

  factory EvOemConnectionRecordDto.fromJson(Map<String, Object?> json) {
    return EvOemConnectionRecordDto(
      connectionId: _v20Str(json, 'connectionId'),
      vehicleId: _v20Str(json, 'vehicleId'),
      oemProvider: _v20Str(json, 'oemProvider'),
      status: _v20Str(json, 'status', 'CONNECTED'),
      connectedAt: _v20Str(json, 'connectedAt'),
    );
  }

  final String connectionId;
  final String vehicleId;
  final String oemProvider;
  final String status;
  final String connectedAt;
}

@immutable
final class EvOemTelemetryResponseDto {
  const EvOemTelemetryResponseDto({
    required this.vehicleId,
    required this.source,
    required this.socPercent,
    required this.estimatedRangeKm,
    required this.chargingStatus,
    required this.vinfastWhitePlateComplianceNote,
    required this.freeChargingPromoBadgeAllowed,
  });

  factory EvOemTelemetryResponseDto.fromJson(Map<String, Object?> json) {
    return EvOemTelemetryResponseDto(
      vehicleId: _v20Str(json, 'vehicleId'),
      source: _v20Str(json, 'source', 'OCR_FALLBACK'),
      socPercent: _v20Double(json, 'socPercent'),
      estimatedRangeKm: _v20Int(json, 'estimatedRangeKm'),
      chargingStatus: _v20Str(json, 'chargingStatus', 'IDLE'),
      vinfastWhitePlateComplianceNote: _v20Str(
        json,
        'vinfastWhitePlateComplianceNote',
      ),
      freeChargingPromoBadgeAllowed: _v20Bool(
        json,
        'freeChargingPromoBadgeAllowed',
      ),
    );
  }

  final String vehicleId;
  final String source;
  final double socPercent;
  final int estimatedRangeKm;
  final String chargingStatus;
  final String vinfastWhitePlateComplianceNote;
  final bool freeChargingPromoBadgeAllowed;
}

@immutable
final class SyncEvChargingInvoiceRequestDto {
  const SyncEvChargingInvoiceRequestDto({
    required this.partnerStationNetwork,
    required this.kwhDelivered,
    required this.sessionId,
    this.bookingId,
  });

  final String partnerStationNetwork;
  final double kwhDelivered;
  final String sessionId;
  final String? bookingId;

  Map<String, Object?> toJson() => <String, Object?>{
    'partnerStationNetwork': partnerStationNetwork,
    'kwhDelivered': kwhDelivered,
    'sessionId': sessionId,
    'bookingId': ?bookingId,
  };
}

@immutable
final class EvChargingInvoiceRecordDto {
  const EvChargingInvoiceRecordDto({
    required this.chargingInvoiceId,
    required this.vehicleId,
    required this.partnerStationNetwork,
    required this.kwhDelivered,
    required this.unitPriceVnd,
    required this.totalVnd,
    required this.vinfastWhitePlateComplianceNote,
  });

  factory EvChargingInvoiceRecordDto.fromJson(Map<String, Object?> json) {
    return EvChargingInvoiceRecordDto(
      chargingInvoiceId: _v20Str(json, 'chargingInvoiceId'),
      vehicleId: _v20Str(json, 'vehicleId'),
      partnerStationNetwork: _v20Str(json, 'partnerStationNetwork'),
      kwhDelivered: _v20Double(json, 'kwhDelivered'),
      unitPriceVnd: _v20Int(json, 'unitPriceVnd'),
      totalVnd: _v20Int(json, 'totalVnd'),
      vinfastWhitePlateComplianceNote: _v20Str(
        json,
        'vinfastWhitePlateComplianceNote',
      ),
    );
  }

  final String chargingInvoiceId;
  final String vehicleId;
  final String partnerStationNetwork;
  final double kwhDelivered;
  final int unitPriceVnd;
  final int totalVnd;
  final String vinfastWhitePlateComplianceNote;
}

// === WS 6: PASSPORT ICAO 9303, IDP BR-01, BILINGUAL DOCS & 5-CITY SCALE ===

@immutable
final class PassportIcaoVerifyRequestDto {
  const PassportIcaoVerifyRequestDto({
    required this.mrzDocumentNumber,
    required this.nationalityIso3,
    required this.fullName,
    required this.dateOfBirth,
    required this.expiryDate,
    required this.bacPaceVerified,
    required this.passiveAuthPassed,
    required this.livenessScore,
    required this.vendorSessionToken,
  });

  final String mrzDocumentNumber;
  final String nationalityIso3;
  final String fullName;
  final String dateOfBirth;
  final String expiryDate;
  final bool bacPaceVerified;
  final bool passiveAuthPassed;
  final double livenessScore;
  final String vendorSessionToken;

  Map<String, Object?> toJson() => <String, Object?>{
    'mrzDocumentNumber': mrzDocumentNumber,
    'nationalityIso3': nationalityIso3,
    'fullName': fullName,
    'dateOfBirth': dateOfBirth,
    'expiryDate': expiryDate,
    'bacPaceVerified': bacPaceVerified,
    'passiveAuthPassed': passiveAuthPassed,
    'livenessScore': livenessScore,
    'vendorSessionToken': vendorSessionToken,
  };
}

@immutable
final class PassportIcaoVerifyResponseDto {
  const PassportIcaoVerifyResponseDto({
    required this.verificationId,
    required this.userId,
    required this.passportMaskedNumber,
    required this.nationalityIso3,
    required this.icao9303Verified,
    required this.passiveAuthPassed,
    required this.livenessScore,
    required this.verifiedAt,
  });

  factory PassportIcaoVerifyResponseDto.fromJson(Map<String, Object?> json) {
    return PassportIcaoVerifyResponseDto(
      verificationId: _v20Str(json, 'verificationId'),
      userId: _v20Str(json, 'userId'),
      passportMaskedNumber: _v20Str(json, 'passportMaskedNumber'),
      nationalityIso3: _v20Str(json, 'nationalityIso3'),
      icao9303Verified: _v20Bool(json, 'icao9303Verified'),
      passiveAuthPassed: _v20Bool(json, 'passiveAuthPassed'),
      livenessScore: _v20Double(json, 'livenessScore'),
      verifiedAt: _v20Str(json, 'verifiedAt'),
    );
  }

  final String verificationId;
  final String userId;
  final String passportMaskedNumber;
  final String nationalityIso3;
  final bool icao9303Verified;
  final bool passiveAuthPassed;
  final double livenessScore;
  final String verifiedAt;
}

@immutable
final class InternationalLicenseCheckRequestDto {
  const InternationalLicenseCheckRequestDto({
    required this.licenseType,
    required this.homeLicenseValid,
    required this.licenseExpiresAt,
    required this.expectedReturnAt,
    this.issuingCountryIso3,
  });

  final String licenseType;
  final bool homeLicenseValid;
  final String? issuingCountryIso3;
  final DateTime licenseExpiresAt;
  final DateTime expectedReturnAt;

  Map<String, Object?> toJson() => <String, Object?>{
    'licenseType': licenseType,
    'homeLicenseValid': homeLicenseValid,
    'issuingCountryIso3': ?issuingCountryIso3,
    'licenseExpiresAt': licenseExpiresAt.toUtc().toIso8601String(),
    'expectedReturnAt': expectedReturnAt.toUtc().toIso8601String(),
  };
}

@immutable
final class InternationalLicenseCheckResponseDto {
  const InternationalLicenseCheckResponseDto({
    required this.selfDriveEligible,
    required this.licenseType,
    required this.reasonCode,
    required this.explanationEn,
    required this.explanationVi,
    required this.chauffeurRedirectCta,
  });

  factory InternationalLicenseCheckResponseDto.fromJson(
    Map<String, Object?> json,
  ) {
    return InternationalLicenseCheckResponseDto(
      selfDriveEligible: _v20Bool(json, 'selfDriveEligible'),
      licenseType: _v20Str(json, 'licenseType'),
      reasonCode: _v20Str(json, 'reasonCode'),
      explanationEn: _v20Str(json, 'explanationEn'),
      explanationVi: _v20Str(json, 'explanationVi'),
      chauffeurRedirectCta: _v20Map(json['chauffeurRedirectCta']),
    );
  }

  final bool selfDriveEligible;
  final String licenseType;
  final String reasonCode;
  final String explanationEn;
  final String explanationVi;
  final Map<String, Object?> chauffeurRedirectCta;
}

@immutable
final class BilingualDocumentsBundleDto {
  const BilingualDocumentsBundleDto({
    required this.bookingId,
    required this.locale,
    required this.electronicContract,
    required this.handoverReportTemplate,
    required this.insuranceExclusions,
  });

  factory BilingualDocumentsBundleDto.fromJson(Map<String, Object?> json) {
    return BilingualDocumentsBundleDto(
      bookingId: _v20Str(json, 'bookingId'),
      locale: _v20Str(json, 'locale', 'vi'),
      electronicContract: _v20Map(json['electronicContract']),
      handoverReportTemplate: _v20Map(json['handoverReportTemplate']),
      insuranceExclusions: _v20Map(json['insuranceExclusions']),
    );
  }

  final String bookingId;
  final String locale;
  final Map<String, Object?> electronicContract;
  final Map<String, Object?> handoverReportTemplate;
  final Map<String, Object?> insuranceExclusions;
}

@immutable
final class CityV2ScaleConfigDto {
  const CityV2ScaleConfigDto({
    required this.cityCode,
    required this.nameVi,
    required this.nameEn,
    required this.active,
    required this.centerLat,
    required this.centerLng,
    required this.dynamicPricingEnabled,
    required this.rescuePartners24x7,
  });

  factory CityV2ScaleConfigDto.fromJson(Map<String, Object?> json) {
    return CityV2ScaleConfigDto(
      cityCode: _v20Str(json, 'cityCode', 'SGN'),
      nameVi: _v20Str(json, 'nameVi'),
      nameEn: _v20Str(json, 'nameEn'),
      active: _v20Bool(json, 'active', true),
      centerLat: _v20Double(json, 'centerLat'),
      centerLng: _v20Double(json, 'centerLng'),
      dynamicPricingEnabled: _v20Bool(json, 'dynamicPricingEnabled', true),
      rescuePartners24x7: _v20MapList(json['rescuePartners24x7']),
    );
  }

  final String cityCode;
  final String nameVi;
  final String nameEn;
  final bool active;
  final double centerLat;
  final double centerLng;
  final bool dynamicPricingEnabled;
  final List<Map<String, Object?>> rescuePartners24x7;
}
