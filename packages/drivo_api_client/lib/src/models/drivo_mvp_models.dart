import 'package:meta/meta.dart';

import 'drivo_api_models.dart';

/// Các nhóm đồng ý dữ liệu cá nhân độc lập theo Luật BVDLCN 91/2025 + NĐ 356/2025.
enum ConsentCategoryDto {
  basic('BASIC'),
  biometric('BIOMETRIC'),
  location('LOCATION'),
  scoring('SCORING'),
  marketing('MARKETING');

  const ConsentCategoryDto(this.apiValue);

  final String apiValue;

  static ConsentCategoryDto fromApiValue(String raw) {
    final upper = raw.trim().toUpperCase();
    for (final value in ConsentCategoryDto.values) {
      if (value.apiValue == upper) {
        return value;
      }
    }
    return ConsentCategoryDto.basic;
  }
}

@immutable
final class OtpChallengeResponseDto {
  const OtpChallengeResponseDto({
    required this.challengeId,
    required this.expiresInSeconds,
  });

  factory OtpChallengeResponseDto.fromJson(Map<String, Object?> json) {
    return OtpChallengeResponseDto(
      challengeId: _str(json, 'challengeId'),
      expiresInSeconds: _int(json, 'expiresInSeconds', fallback: 180),
    );
  }

  final String challengeId;
  final int expiresInSeconds;
}

@immutable
final class AuthUserProfileDto {
  const AuthUserProfileDto({
    required this.id,
    required this.roles,
    required this.kycLevel,
    required this.ownerStatus,
  });

  factory AuthUserProfileDto.fromJson(Map<String, Object?> json) {
    return AuthUserProfileDto(
      id: _str(json, 'id'),
      roles: _strList(json, 'roles'),
      kycLevel: _str(json, 'kycLevel', fallback: 'NONE'),
      ownerStatus: _str(json, 'ownerStatus', fallback: 'NOT_REGISTERED'),
    );
  }

  final String id;
  final List<String> roles;
  final String kycLevel;
  final String ownerStatus;
}

@immutable
final class AuthSessionResponseDto {
  const AuthSessionResponseDto({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresInSeconds,
    required this.user,
  });

  factory AuthSessionResponseDto.fromJson(Map<String, Object?> json) {
    return AuthSessionResponseDto(
      accessToken: _str(json, 'accessToken'),
      refreshToken: _str(json, 'refreshToken'),
      expiresInSeconds: _int(json, 'expiresInSeconds', fallback: 900),
      user: AuthUserProfileDto.fromJson(_map(json, 'user')),
    );
  }

  final String accessToken;
  final String refreshToken;
  final int expiresInSeconds;
  final AuthUserProfileDto user;
}

@immutable
final class UserConsentItemDto {
  const UserConsentItemDto({
    required this.id,
    required this.userId,
    required this.category,
    required this.granted,
    required this.policyVersion,
    required this.updatedAt,
  });

  factory UserConsentItemDto.fromJson(Map<String, Object?> json) {
    return UserConsentItemDto(
      id: _str(json, 'id'),
      userId: _str(json, 'userId'),
      category: ConsentCategoryDto.fromApiValue(_str(json, 'category')),
      granted: _bool(json, 'granted'),
      policyVersion: _str(json, 'policyVersion', fallback: '2026-01'),
      updatedAt: _dateTime(json, 'updatedAt'),
    );
  }

  final String id;
  final String userId;
  final ConsentCategoryDto category;
  final bool granted;
  final String policyVersion;
  final DateTime updatedAt;
}

@immutable
final class ConsentUpdateEntryDto {
  const ConsentUpdateEntryDto({
    required this.category,
    required this.granted,
    this.policyVersion = '2026-01',
  });

  final ConsentCategoryDto category;
  final bool granted;
  final String policyVersion;

  Map<String, Object?> toJson() => <String, Object?>{
    'category': category.apiValue,
    'granted': granted,
    'policyVersion': policyVersion,
  };
}

@immutable
final class PrimaryBankAccountUpdateResponseDto {
  const PrimaryBankAccountUpdateResponseDto({
    required this.maskedAccountNumber,
    required this.accountHolderMatchedEkyc,
    this.payoutLockedUntil,
  });

  factory PrimaryBankAccountUpdateResponseDto.fromJson(
    Map<String, Object?> json,
  ) {
    return PrimaryBankAccountUpdateResponseDto(
      maskedAccountNumber: _str(json, 'maskedAccountNumber'),
      accountHolderMatchedEkyc: _bool(json, 'accountHolderMatchedEkyc'),
      payoutLockedUntil: _nullableDateTime(json, 'payoutLockedUntil'),
    );
  }

  final String maskedAccountNumber;
  final bool accountHolderMatchedEkyc;
  final DateTime? payoutLockedUntil;
}

@immutable
final class DeleteAccountResponseDto {
  const DeleteAccountResponseDto({
    required this.status,
    required this.archivedStatutoryRecords,
    this.blockingReason,
  });

  factory DeleteAccountResponseDto.fromJson(Map<String, Object?> json) {
    return DeleteAccountResponseDto(
      status: _str(json, 'status', fallback: 'ANONYMIZED'),
      archivedStatutoryRecords: _bool(json, 'archivedStatutoryRecords'),
      blockingReason: _nullableStr(json, 'blockingReason'),
    );
  }

  final String status;
  final bool archivedStatutoryRecords;
  final String? blockingReason;
}

@immutable
final class SubmitDriverLicenseRequestDto {
  const SubmitDriverLicenseRequestDto({
    required this.licenseNumber,
    required this.licenseClass,
    required this.isAutomaticOnly,
    required this.issuedAt,
    required this.expiresAt,
    required this.holderBirthDate,
  });

  final String licenseNumber;
  final String licenseClass;
  final bool isAutomaticOnly;
  final String issuedAt;
  final String expiresAt;
  final String holderBirthDate;

  Map<String, Object?> toJson() => <String, Object?>{
    'licenseNumber': licenseNumber,
    'licenseClass': licenseClass,
    'isAutomaticOnly': isAutomaticOnly,
    'issuedAt': issuedAt,
    'expiresAt': expiresAt,
    'holderBirthDate': holderBirthDate,
  };
}

@immutable
final class DriverLicenseRecordDto {
  const DriverLicenseRecordDto({
    required this.id,
    required this.maskedLicenseNumber,
    required this.licenseClass,
    required this.isAutomaticOnly,
    required this.issuedAt,
    required this.expiresAt,
    required this.status,
    this.reviewSlaDeadlineAt,
  });

  factory DriverLicenseRecordDto.fromJson(Map<String, Object?> json) {
    return DriverLicenseRecordDto(
      id: _str(json, 'id'),
      maskedLicenseNumber: _str(json, 'maskedLicenseNumber'),
      licenseClass: _str(json, 'licenseClass'),
      isAutomaticOnly: _bool(json, 'isAutomaticOnly'),
      issuedAt: _str(json, 'issuedAt'),
      expiresAt: _str(json, 'expiresAt'),
      status: _str(json, 'status', fallback: 'PENDING_MANUAL_REVIEW'),
      reviewSlaDeadlineAt: _nullableDateTime(json, 'reviewSlaDeadlineAt'),
    );
  }

  final String id;
  final String maskedLicenseNumber;
  final String licenseClass;
  final bool isAutomaticOnly;
  final String issuedAt;
  final String expiresAt;
  final String status;
  final DateTime? reviewSlaDeadlineAt;
}

@immutable
final class VneidSellerRequestDto {
  const VneidSellerRequestDto({
    required this.vneidSessionToken,
    required this.taxId,
    required this.bankCode,
    required this.bankAccountNumber,
    required this.bankAccountHolder,
  });

  final String vneidSessionToken;
  final String taxId;
  final String bankCode;
  final String bankAccountNumber;
  final String bankAccountHolder;

  Map<String, Object?> toJson() => <String, Object?>{
    'vneidSessionToken': vneidSessionToken,
    'taxId': taxId,
    'bankCode': bankCode,
    'bankAccountNumber': bankAccountNumber,
    'bankAccountHolder': bankAccountHolder,
  };
}

@immutable
final class VneidSellerResponseDto {
  const VneidSellerResponseDto({
    required this.ownerStatus,
    required this.vneidVerified,
  });

  factory VneidSellerResponseDto.fromJson(Map<String, Object?> json) {
    return VneidSellerResponseDto(
      ownerStatus: _str(json, 'ownerStatus', fallback: 'PENDING_REVIEW'),
      vneidVerified: _bool(json, 'vneidVerified'),
    );
  }

  final String ownerStatus;
  final bool vneidVerified;
}

@immutable
final class EligibilityReasonDto {
  const EligibilityReasonDto({required this.code, required this.message});

  factory EligibilityReasonDto.fromJson(Map<String, Object?> json) {
    return EligibilityReasonDto(
      code: _str(json, 'code'),
      message: _str(json, 'message'),
    );
  }

  final String code;
  final String message;
}

@immutable
final class LicenseEligibilityResultDto {
  const LicenseEligibilityResultDto({
    required this.eligible,
    required this.reasons,
  });

  factory LicenseEligibilityResultDto.fromJson(Map<String, Object?> json) {
    final reasons = <EligibilityReasonDto>[];
    for (final raw in _list(json, 'reasons')) {
      if (raw is Map) {
        reasons.add(EligibilityReasonDto.fromJson(_castMap(raw)));
      }
    }
    return LicenseEligibilityResultDto(
      eligible: _bool(json, 'eligible'),
      reasons: List<EligibilityReasonDto>.unmodifiable(reasons),
    );
  }

  final bool eligible;
  final List<EligibilityReasonDto> reasons;
}

@immutable
final class CalendarBlockResponseDto {
  const CalendarBlockResponseDto({
    required this.id,
    required this.vehicleId,
    required this.startAt,
    required this.endAt,
    required this.reason,
  });

  factory CalendarBlockResponseDto.fromJson(Map<String, Object?> json) {
    return CalendarBlockResponseDto(
      id: _str(json, 'id'),
      vehicleId: _str(json, 'vehicleId'),
      startAt: _dateTime(json, 'startAt'),
      endAt: _dateTime(json, 'endAt'),
      reason: _str(json, 'reason', fallback: 'OFF_PLATFORM_BOOKING'),
    );
  }

  final String id;
  final String vehicleId;
  final DateTime startAt;
  final DateTime endAt;
  final String reason;
}

@immutable
final class CancelBookingRequestDto {
  const CancelBookingRequestDto({
    required this.cancelledBy,
    required this.reason,
    this.isHolidayBooking = false,
    this.isNoShow = false,
  });

  final String cancelledBy;
  final String reason;
  final bool isHolidayBooking;
  final bool isNoShow;

  Map<String, Object?> toJson() => <String, Object?>{
    'cancelledBy': cancelledBy,
    'reason': reason,
    'isHolidayBooking': isHolidayBooking,
    'isNoShow': isNoShow,
  };
}

@immutable
final class CancelBookingResponseDto {
  const CancelBookingResponseDto({
    required this.bookingId,
    required this.status,
    required this.gracePeriodApplied,
    required this.penaltyVnd,
    required this.refundCustomerVnd,
    this.ownerPenaltyVnd = 0,
    this.taxAdjustmentJournalId,
  });

  factory CancelBookingResponseDto.fromJson(Map<String, Object?> json) {
    return CancelBookingResponseDto(
      bookingId: _str(json, 'bookingId'),
      status: BookingStatus.fromApiValue(_str(json, 'status')),
      gracePeriodApplied: _bool(json, 'gracePeriodApplied'),
      penaltyVnd: _int(json, 'penaltyVnd'),
      refundCustomerVnd: _int(json, 'refundCustomerVnd'),
      ownerPenaltyVnd: _int(json, 'ownerPenaltyVnd'),
      taxAdjustmentJournalId: _nullableStr(json, 'taxAdjustmentJournalId'),
    );
  }

  final String bookingId;
  final BookingStatus status;
  final bool gracePeriodApplied;
  final int penaltyVnd;
  final int refundCustomerVnd;
  final int ownerPenaltyVnd;
  final String? taxAdjustmentJournalId;
}

@immutable
final class SosAlertResponseDto {
  const SosAlertResponseDto({
    required this.alertId,
    required this.bookingId,
    required this.incidentType,
    required this.escalationLevel,
    required this.latitude,
    required this.longitude,
    required this.status,
    required this.createdAt,
  });

  factory SosAlertResponseDto.fromJson(Map<String, Object?> json) {
    return SosAlertResponseDto(
      alertId: _str(json, 'alertId'),
      bookingId: _str(json, 'bookingId'),
      incidentType: _str(json, 'incidentType'),
      escalationLevel: _str(json, 'escalationLevel', fallback: 'L1'),
      latitude: _double(json, 'latitude'),
      longitude: _double(json, 'longitude'),
      status: _str(json, 'status', fallback: 'OPEN'),
      createdAt: _dateTime(json, 'createdAt'),
    );
  }

  final String alertId;
  final String bookingId;
  final String incidentType;
  final String escalationLevel;
  final double latitude;
  final double longitude;
  final String status;
  final DateTime createdAt;
}

@immutable
final class ChatMessageResponseDto {
  const ChatMessageResponseDto({
    required this.id,
    required this.bookingId,
    required this.senderId,
    required this.content,
    required this.blocked,
    required this.createdAt,
    this.moderationReason,
  });

  factory ChatMessageResponseDto.fromJson(Map<String, Object?> json) {
    return ChatMessageResponseDto(
      id: _str(json, 'id'),
      bookingId: _str(json, 'bookingId'),
      senderId: _str(json, 'senderId'),
      content: _str(json, 'content'),
      blocked: _bool(json, 'blocked'),
      moderationReason: _nullableStr(json, 'moderationReason'),
      createdAt: _dateTime(json, 'createdAt'),
    );
  }

  final String id;
  final String bookingId;
  final String senderId;
  final String content;
  final bool blocked;
  final String? moderationReason;
  final DateTime createdAt;
}

@immutable
final class CreateTrafficFineRequestDto {
  const CreateTrafficFineRequestDto({
    required this.vehicleId,
    required this.licensePlate,
    required this.violationAt,
    required this.authorityNoticeCode,
    required this.fineAmountVnd,
    required this.noticeImageMediaId,
  });

  final String vehicleId;
  final String licensePlate;
  final DateTime violationAt;
  final String authorityNoticeCode;
  final int fineAmountVnd;
  final String noticeImageMediaId;

  Map<String, Object?> toJson() => <String, Object?>{
    'vehicleId': vehicleId,
    'licensePlate': licensePlate,
    'violationAt': violationAt.toUtc().toIso8601String(),
    'authorityNoticeCode': authorityNoticeCode,
    'fineAmountVnd': fineAmountVnd,
    'noticeImageMediaId': noticeImageMediaId,
  };
}

@immutable
final class TrafficFineResponseDto {
  const TrafficFineResponseDto({
    required this.id,
    required this.vehicleId,
    required this.violationAt,
    required this.fineAmountVnd,
    required this.status,
    required this.explanationPackageReady,
    this.matchedBookingId,
  });

  factory TrafficFineResponseDto.fromJson(Map<String, Object?> json) {
    return TrafficFineResponseDto(
      id: _str(json, 'id'),
      vehicleId: _str(json, 'vehicleId'),
      matchedBookingId: _nullableStr(json, 'matchedBookingId'),
      violationAt: _dateTime(json, 'violationAt'),
      fineAmountVnd: _int(json, 'fineAmountVnd'),
      status: _str(json, 'status', fallback: 'UNMATCHED'),
      explanationPackageReady: _bool(json, 'explanationPackageReady'),
    );
  }

  final String id;
  final String vehicleId;
  final String? matchedBookingId;
  final DateTime violationAt;
  final int fineAmountVnd;
  final String status;
  final bool explanationPackageReady;
}

@immutable
final class ReviewEntryDto {
  const ReviewEntryDto({
    required this.reviewerRole,
    required this.submitted,
    this.rating,
    this.comment,
  });

  factory ReviewEntryDto.fromJson(Map<String, Object?> json) {
    return ReviewEntryDto(
      reviewerRole: _str(json, 'reviewerRole'),
      submitted: _bool(json, 'submitted'),
      rating: _nullableInt(json, 'rating'),
      comment: _nullableStr(json, 'comment'),
    );
  }

  final String reviewerRole;
  final bool submitted;
  final int? rating;
  final String? comment;
}

@immutable
final class BookingReviewsResponseDto {
  const BookingReviewsResponseDto({
    required this.bookingId,
    required this.revealDeadlineAt,
    required this.revealed,
    required this.autoFiveStarEnabled,
    required this.reviews,
  });

  factory BookingReviewsResponseDto.fromJson(Map<String, Object?> json) {
    final items = <ReviewEntryDto>[];
    for (final raw in _list(json, 'reviews')) {
      if (raw is Map) {
        items.add(ReviewEntryDto.fromJson(_castMap(raw)));
      }
    }
    return BookingReviewsResponseDto(
      bookingId: _str(json, 'bookingId'),
      revealDeadlineAt: _dateTime(json, 'revealDeadlineAt'),
      revealed: _bool(json, 'revealed'),
      autoFiveStarEnabled: _bool(json, 'autoFiveStarEnabled'),
      reviews: List<ReviewEntryDto>.unmodifiable(items),
    );
  }

  final String bookingId;
  final DateTime revealDeadlineAt;
  final bool revealed;
  final bool autoFiveStarEnabled;
  final List<ReviewEntryDto> reviews;
}

@immutable
final class SpkiPinRotationPayloadDto {
  const SpkiPinRotationPayloadDto({
    required this.primarySha256,
    required this.backupSha256,
    required this.rotatedAt,
  });

  factory SpkiPinRotationPayloadDto.fromJson(Map<String, Object?> json) {
    return SpkiPinRotationPayloadDto(
      primarySha256: _str(json, 'primarySha256'),
      backupSha256: _str(json, 'backupSha256'),
      rotatedAt: _dateTime(json, 'rotatedAt'),
    );
  }

  final String primarySha256;
  final String backupSha256;
  final DateTime rotatedAt;
}

@immutable
final class FeatureFlagsResponseDto {
  const FeatureFlagsResponseDto({
    required this.version,
    required this.flags,
    required this.spkiPinsByHost,
    required this.updatedAt,
    this.spkiPins,
  });

  factory FeatureFlagsResponseDto.fromJson(Map<String, Object?> json) {
    final rawFlags = _map(json, 'flags');
    final flags = <String, bool>{};
    for (final entry in rawFlags.entries) {
      if (entry.value is bool) {
        flags[entry.key] = entry.value! as bool;
      }
    }
    final rawSpki = _map(json, 'spkiPins');
    final spkiPins = rawSpki.isNotEmpty
        ? SpkiPinRotationPayloadDto.fromJson(rawSpki)
        : null;

    final rawPins = _map(json, 'spkiPinsByHost');
    final pins = <String, List<String>>{};
    for (final entry in rawPins.entries) {
      if (entry.value is List) {
        pins[entry.key] = (entry.value! as List<Object?>)
            .whereType<String>()
            .toList(growable: false);
      }
    }
    if (pins.isEmpty && spkiPins != null && spkiPins.primarySha256.isNotEmpty) {
      pins['*'] = <String>[
        spkiPins.primarySha256,
        if (spkiPins.backupSha256.isNotEmpty) spkiPins.backupSha256,
      ];
    }

    return FeatureFlagsResponseDto(
      version: _str(json, 'version', fallback: 'v1.0.0'),
      flags: Map<String, bool>.unmodifiable(flags),
      spkiPinsByHost: Map<String, List<String>>.unmodifiable(pins),
      spkiPins: spkiPins,
      updatedAt: _dateTime(json, 'updatedAt'),
    );
  }

  final String version;
  final Map<String, bool> flags;
  final Map<String, List<String>> spkiPinsByHost;
  final SpkiPinRotationPayloadDto? spkiPins;
  final DateTime updatedAt;
}

@immutable
final class AuthorizedDriverDto {
  const AuthorizedDriverDto({
    required this.id,
    required this.bookingId,
    required this.userId,
    required this.driverRole,
    required this.kycLevelSnapshot,
    required this.licenseVerified,
  });

  factory AuthorizedDriverDto.fromJson(Map<String, Object?> json) {
    return AuthorizedDriverDto(
      id: _str(json, 'id'),
      bookingId: _str(json, 'bookingId'),
      userId: _str(json, 'userId'),
      driverRole: _str(json, 'driverRole', fallback: 'SECONDARY_DRIVER'),
      kycLevelSnapshot: _str(json, 'kycLevelSnapshot', fallback: 'NONE'),
      licenseVerified: _bool(json, 'licenseVerified'),
    );
  }

  final String id;
  final String bookingId;
  final String userId;
  final String driverRole;
  final String kycLevelSnapshot;
  final bool licenseVerified;
}

@immutable
final class ElectronicContractResponseDto {
  const ElectronicContractResponseDto({
    required this.contractId,
    required this.bookingId,
    required this.contractNumber,
    required this.caProvider,
    required this.renterSigned,
    required this.ownerSigned,
    required this.addendaCount,
    required this.createdAt,
    this.documentHashSha256,
  });

  factory ElectronicContractResponseDto.fromJson(Map<String, Object?> json) {
    return ElectronicContractResponseDto(
      contractId: _str(json, 'contractId'),
      bookingId: _str(json, 'bookingId'),
      contractNumber: _str(json, 'contractNumber'),
      caProvider: _str(json, 'caProvider'),
      renterSigned: _bool(json, 'renterSigned'),
      ownerSigned: _bool(json, 'ownerSigned'),
      addendaCount: _int(json, 'addendaCount'),
      documentHashSha256: _nullableStr(json, 'documentHashSha256'),
      createdAt: _dateTime(json, 'createdAt'),
    );
  }

  final String contractId;
  final String bookingId;
  final String contractNumber;
  final String caProvider;
  final bool renterSigned;
  final bool ownerSigned;
  final int addendaCount;
  final String? documentHashSha256;
  final DateTime createdAt;
}

@immutable
final class TripInsurancePolicyDto {
  const TripInsurancePolicyDto({
    required this.policyId,
    required this.bookingId,
    required this.policyNumber,
    required this.insurerCode,
    required this.issuanceMode,
    required this.usageDeclared,
    required this.coverageStartAt,
    required this.coverageEndAt,
    required this.status,
    required this.deductibleMaxVnd,
  });

  factory TripInsurancePolicyDto.fromJson(Map<String, Object?> json) {
    return TripInsurancePolicyDto(
      policyId: _str(json, 'policyId'),
      bookingId: _str(json, 'bookingId'),
      policyNumber: _str(json, 'policyNumber'),
      insurerCode: _str(json, 'insurerCode'),
      issuanceMode: _str(json, 'issuanceMode', fallback: 'REALTIME_API'),
      usageDeclared: _str(json, 'usageDeclared', fallback: 'SELF_DRIVE_RENTAL'),
      coverageStartAt: _dateTime(json, 'coverageStartAt'),
      coverageEndAt: _dateTime(json, 'coverageEndAt'),
      status: _str(json, 'status', fallback: 'ACTIVE'),
      deductibleMaxVnd: _int(json, 'deductibleMaxVnd'),
    );
  }

  final String policyId;
  final String bookingId;
  final String policyNumber;
  final String insurerCode;
  final String issuanceMode;
  final String usageDeclared;
  final DateTime coverageStartAt;
  final DateTime coverageEndAt;
  final String status;
  final int deductibleMaxVnd;
}

@immutable
final class ExtendBookingResponseDto {
  const ExtendBookingResponseDto({
    required this.bookingId,
    required this.previousEndAt,
    required this.newEndAt,
    required this.additionalDays,
    required this.extraCustomerVnd,
    required this.extraInsuranceVnd,
    required this.addendumId,
    required this.insuranceExtended,
  });

  factory ExtendBookingResponseDto.fromJson(Map<String, Object?> json) {
    return ExtendBookingResponseDto(
      bookingId: _str(json, 'bookingId'),
      previousEndAt: _dateTime(json, 'previousEndAt'),
      newEndAt: _dateTime(json, 'newEndAt'),
      additionalDays: _int(json, 'additionalDays'),
      extraCustomerVnd: _int(json, 'extraCustomerVnd'),
      extraInsuranceVnd: _int(json, 'extraInsuranceVnd'),
      addendumId: _str(json, 'addendumId'),
      insuranceExtended: _bool(json, 'insuranceExtended'),
    );
  }

  final String bookingId;
  final DateTime previousEndAt;
  final DateTime newEndAt;
  final int additionalDays;
  final int extraCustomerVnd;
  final int extraInsuranceVnd;
  final String addendumId;
  final bool insuranceExtended;
}

@immutable
final class EarlyReturnResponseDto {
  const EarlyReturnResponseDto({
    required this.bookingId,
    required this.unusedFullDays,
    required this.noticeQualified,
    required this.refundRentalVnd,
    this.taxAdjustmentJournalId,
  });

  factory EarlyReturnResponseDto.fromJson(Map<String, Object?> json) {
    return EarlyReturnResponseDto(
      bookingId: _str(json, 'bookingId'),
      unusedFullDays: _int(json, 'unusedFullDays'),
      noticeQualified: _bool(json, 'noticeQualified'),
      refundRentalVnd: _int(json, 'refundRentalVnd'),
      taxAdjustmentJournalId: _nullableStr(json, 'taxAdjustmentJournalId'),
    );
  }

  final String bookingId;
  final int unusedFullDays;
  final bool noticeQualified;
  final int refundRentalVnd;
  final String? taxAdjustmentJournalId;
}

@immutable
final class VirtualCallSessionDto {
  const VirtualCallSessionDto({
    required this.sessionId,
    required this.virtualNumber,
    required this.expiresInSeconds,
    required this.realPhoneHidden,
  });

  factory VirtualCallSessionDto.fromJson(Map<String, Object?> json) {
    return VirtualCallSessionDto(
      sessionId: _str(json, 'sessionId'),
      virtualNumber: _str(json, 'virtualNumber'),
      expiresInSeconds: _int(json, 'expiresInSeconds', fallback: 300),
      realPhoneHidden: _bool(json, 'realPhoneHidden', fallback: true),
    );
  }

  final String sessionId;
  final String virtualNumber;
  final int expiresInSeconds;
  final bool realPhoneHidden;
}

@immutable
final class ConsentAuditRecordDto {
  const ConsentAuditRecordDto({
    required this.auditId,
    required this.userId,
    required this.category,
    required this.newGranted,
    required this.policyVersion,
    required this.changedAt,
    this.previousGranted,
  });

  factory ConsentAuditRecordDto.fromJson(Map<String, Object?> json) {
    return ConsentAuditRecordDto(
      auditId: _str(json, 'auditId'),
      userId: _str(json, 'userId'),
      category: ConsentCategoryDto.fromApiValue(_str(json, 'category')),
      previousGranted: json['previousGranted'] is bool
          ? json['previousGranted']! as bool
          : null,
      newGranted: _bool(json, 'newGranted'),
      policyVersion: _str(json, 'policyVersion', fallback: '2026-01'),
      changedAt: _dateTime(json, 'changedAt'),
    );
  }

  final String auditId;
  final String userId;
  final ConsentCategoryDto category;
  final bool? previousGranted;
  final bool newGranted;
  final String policyVersion;
  final DateTime changedAt;
}

Map<String, Object?> _castMap(Map<Object?, Object?> raw) {
  final out = <String, Object?>{};
  for (final entry in raw.entries) {
    out[entry.key.toString()] = entry.value;
  }
  return out;
}

Map<String, Object?> _map(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw is Map<String, Object?>) {
    return raw;
  }
  if (raw is Map) {
    return _castMap(raw);
  }
  return const <String, Object?>{};
}

List<Object?> _list(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw is List<Object?>) {
    return raw;
  }
  if (raw is List) {
    return raw.cast<Object?>();
  }
  return const <Object?>[];
}

List<String> _strList(Map<String, Object?> json, String key) {
  return _list(json, key).whereType<String>().toList(growable: false);
}

String _str(Map<String, Object?> json, String key, {String fallback = ''}) {
  final raw = json[key];
  return raw is String ? raw : fallback;
}

String? _nullableStr(Map<String, Object?> json, String key) {
  final raw = json[key];
  return raw is String ? raw : null;
}

int _int(Map<String, Object?> json, String key, {int fallback = 0}) {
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

int? _nullableInt(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw is int) {
    return raw;
  }
  if (raw is num) {
    return raw.round();
  }
  return null;
}

double _double(Map<String, Object?> json, String key, {double fallback = 0}) {
  final raw = json[key];
  if (raw is num) {
    return raw.toDouble();
  }
  if (raw is String) {
    return double.tryParse(raw) ?? fallback;
  }
  return fallback;
}

bool _bool(Map<String, Object?> json, String key, {bool fallback = false}) {
  final raw = json[key];
  return raw is bool ? raw : fallback;
}

DateTime _dateTime(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw is String) {
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) {
      return parsed;
    }
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}

DateTime? _nullableDateTime(Map<String, Object?> json, String key) {
  final raw = json[key];
  return raw is String ? DateTime.tryParse(raw) : null;
}
