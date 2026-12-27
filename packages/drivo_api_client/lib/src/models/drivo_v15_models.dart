import 'package:meta/meta.dart';

Map<String, Object?> _v15Map(Object? raw) {
  if (raw is Map<String, Object?>) {
    return raw;
  }
  if (raw is Map) {
    return raw.map<String, Object?>((k, v) => MapEntry(k.toString(), v));
  }
  return const <String, Object?>{};
}

List<Map<String, Object?>> _v15List(Object? raw) {
  if (raw is List) {
    return raw.map<Map<String, Object?>>(_v15Map).toList(growable: false);
  }
  return const <Map<String, Object?>>[];
}

String _v15Str(Map<String, Object?> json, String key, [String fallback = '']) {
  final value = json[key];
  return value is String ? value : fallback;
}

int _v15Int(Map<String, Object?> json, String key, [int fallback = 0]) {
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

double _v15Double(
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

bool _v15Bool(Map<String, Object?> json, String key, [bool fallback = false]) {
  final value = json[key];
  return value is bool ? value : fallback;
}

/// WS 1: `GET /v1/guarantees/options`
@immutable
final class GuaranteeOptionsResponseDto {
  const GuaranteeOptionsResponseDto({
    required this.vehicleId,
    required this.trustTier,
    required this.trustScoreMode,
    required this.bankDepositVnd,
    required this.preauthSupported,
    required this.preauthHoldAmountVnd,
    required this.preauthMaxHoldDays,
    required this.zeroDepositEligible,
    required this.fineHoldNote,
  });

  factory GuaranteeOptionsResponseDto.fromJson(Map<String, Object?> json) {
    return GuaranteeOptionsResponseDto(
      vehicleId: _v15Str(json, 'vehicleId'),
      trustTier: _v15Str(json, 'trustTier', 'C'),
      trustScoreMode: _v15Str(json, 'trustScoreMode', 'SHADOW_MODE'),
      bankDepositVnd: _v15Int(json, 'bankDepositVnd'),
      preauthSupported: _v15Bool(json, 'preauthSupported'),
      preauthHoldAmountVnd: _v15Int(json, 'preauthHoldAmountVnd'),
      preauthMaxHoldDays: _v15Int(json, 'preauthMaxHoldDays', 7),
      zeroDepositEligible: _v15Bool(json, 'zeroDepositEligible'),
      fineHoldNote: _v15Str(json, 'fineHoldNote'),
    );
  }

  final String vehicleId;
  final String trustTier;
  final String trustScoreMode;
  final int bankDepositVnd;
  final bool preauthSupported;
  final int preauthHoldAmountVnd;
  final int preauthMaxHoldDays;
  final bool zeroDepositEligible;
  final String fineHoldNote;
}

/// WS 1: `POST /v1/guarantees/preauth/sessions` (PCI DSS SAQ-A — ZERO raw PAN/CVV)
@immutable
final class CreatePreauthSessionRequestDto {
  const CreatePreauthSessionRequestDto({
    required this.bookingId,
    required this.holdAmountVnd,
    this.purpose = 'TRIP_GUARANTEE',
    this.mitConsentId,
  });

  final String bookingId;
  final int holdAmountVnd;
  final String purpose;
  final String? mitConsentId;

  Map<String, Object?> toJson() => <String, Object?>{
    'bookingId': bookingId,
    'holdAmountVnd': holdAmountVnd,
    'purpose': purpose,
    'mitConsentId': ?mitConsentId,
  };
}

@immutable
final class PreauthSessionResponseDto {
  const PreauthSessionResponseDto({
    required this.preauthId,
    required this.bookingId,
    required this.holdAmountVnd,
    required this.status,
    required this.hosted3ds2Url,
    required this.expiresAt,
    required this.maxHoldDays,
    this.cardTokenRef,
  });

  factory PreauthSessionResponseDto.fromJson(Map<String, Object?> json) {
    return PreauthSessionResponseDto(
      preauthId: _v15Str(json, 'preauthId'),
      bookingId: _v15Str(json, 'bookingId'),
      holdAmountVnd: _v15Int(json, 'holdAmountVnd'),
      status: _v15Str(json, 'status', 'HOSTED_PENDING'),
      hosted3ds2Url: _v15Str(json, 'hosted3ds2Url'),
      expiresAt: _v15Str(json, 'expiresAt'),
      maxHoldDays: _v15Int(json, 'maxHoldDays', 7),
      cardTokenRef: json['cardTokenRef'] is String
          ? json['cardTokenRef']! as String
          : null,
    );
  }

  final String preauthId;
  final String bookingId;
  final int holdAmountVnd;
  final String status;
  final String hosted3ds2Url;
  final String expiresAt;
  final int maxHoldDays;
  final String? cardTokenRef;
}

@immutable
final class MitConsentRecordDto {
  const MitConsentRecordDto({
    required this.mitConsentId,
    required this.userId,
    required this.cardTokenRef,
    required this.scope,
    required this.consentedAt,
  });

  factory MitConsentRecordDto.fromJson(Map<String, Object?> json) {
    return MitConsentRecordDto(
      mitConsentId: _v15Str(json, 'mitConsentId'),
      userId: _v15Str(json, 'userId'),
      cardTokenRef: _v15Str(json, 'cardTokenRef'),
      scope: _v15Str(json, 'scope'),
      consentedAt: _v15Str(json, 'consentedAt'),
    );
  }

  final String mitConsentId;
  final String userId;
  final String cardTokenRef;
  final String scope;
  final String consentedAt;
}

/// WS 1: `GET /v1/trust-score/me`
@immutable
final class TrustScoreProfileDto {
  const TrustScoreProfileDto({
    required this.userId,
    required this.score,
    required this.tier,
    required this.mode,
    required this.depositFactor,
    required this.maxVehicleValueVnd,
    required this.usesExternalCreditData,
    required this.criteria,
  });

  factory TrustScoreProfileDto.fromJson(Map<String, Object?> json) {
    return TrustScoreProfileDto(
      userId: _v15Str(json, 'userId'),
      score: _v15Int(json, 'score'),
      tier: _v15Str(json, 'tier', 'C'),
      mode: _v15Str(json, 'mode', 'SHADOW_MODE'),
      depositFactor: _v15Double(json, 'depositFactor', 1.0),
      maxVehicleValueVnd: _v15Int(json, 'maxVehicleValueVnd'),
      usesExternalCreditData: _v15Bool(json, 'usesExternalCreditData'),
      criteria: _v15List(json['criteria']),
    );
  }

  final String userId;
  final int score;
  final String tier;
  final String mode;
  final double depositFactor;
  final int maxVehicleValueVnd;
  final bool usesExternalCreditData;
  final List<Map<String, Object?>> criteria;
}

@immutable
final class TrustScoreAppealDto {
  const TrustScoreAppealDto({
    required this.appealId,
    required this.userId,
    required this.reason,
    required this.status,
    required this.createdAt,
  });

  factory TrustScoreAppealDto.fromJson(Map<String, Object?> json) {
    return TrustScoreAppealDto(
      appealId: _v15Str(json, 'appealId'),
      userId: _v15Str(json, 'userId'),
      reason: _v15Str(json, 'reason'),
      status: _v15Str(json, 'status', 'OPEN'),
      createdAt: _v15Str(json, 'createdAt'),
    );
  }

  final String appealId;
  final String userId;
  final String reason;
  final String status;
  final String createdAt;
}

/// WS 2: Multi-City, Vouchers & Referrals
@immutable
final class CityConfigItemDto {
  const CityConfigItemDto({
    required this.cityCode,
    required this.nameVi,
    required this.active,
    required this.rescueHotline,
    required this.promoBudgetVnd,
  });

  factory CityConfigItemDto.fromJson(Map<String, Object?> json) {
    return CityConfigItemDto(
      cityCode: _v15Str(json, 'cityCode', 'SGN'),
      nameVi: _v15Str(json, 'nameVi'),
      active: _v15Bool(json, 'active'),
      rescueHotline: _v15Str(json, 'rescueHotline'),
      promoBudgetVnd: _v15Int(json, 'promoBudgetVnd'),
    );
  }

  final String cityCode;
  final String nameVi;
  final bool active;
  final String rescueHotline;
  final int promoBudgetVnd;
}

@immutable
final class VoucherItemDto {
  const VoucherItemDto({
    required this.code,
    required this.titleVi,
    required this.cityCodes,
    required this.minRentalDays,
    required this.discountVnd,
    required this.maxDiscountVnd,
    required this.active,
  });

  factory VoucherItemDto.fromJson(Map<String, Object?> json) {
    final rawCities = json['cityCodes'] is List
        ? (json['cityCodes']! as List<Object?>)
              .map((e) => e.toString())
              .toList()
        : const <String>[];
    return VoucherItemDto(
      code: _v15Str(json, 'code'),
      titleVi: _v15Str(json, 'titleVi'),
      cityCodes: rawCities,
      minRentalDays: _v15Int(json, 'minRentalDays', 1),
      discountVnd: _v15Int(json, 'discountVnd'),
      maxDiscountVnd: _v15Int(json, 'maxDiscountVnd'),
      active: _v15Bool(json, 'active', true),
    );
  }

  final String code;
  final String titleVi;
  final List<String> cityCodes;
  final int minRentalDays;
  final int discountVnd;
  final int maxDiscountVnd;
  final bool active;
}

@immutable
final class ValidateVoucherRequestDto {
  const ValidateVoucherRequestDto({
    required this.code,
    required this.vehicleId,
    required this.cityCode,
    required this.rentalDays,
    required this.rentalBaseVnd,
  });

  final String code;
  final String vehicleId;
  final String cityCode;
  final int rentalDays;
  final int rentalBaseVnd;

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code,
    'vehicleId': vehicleId,
    'cityCode': cityCode,
    'rentalDays': rentalDays,
    'rentalBaseVnd': rentalBaseVnd,
  };
}

@immutable
final class ValidateVoucherResponseDto {
  const ValidateVoucherResponseDto({
    required this.valid,
    required this.discountVnd,
    required this.cm2GuardPassed,
    required this.fraudBlocked,
    this.reason,
  });

  factory ValidateVoucherResponseDto.fromJson(Map<String, Object?> json) {
    return ValidateVoucherResponseDto(
      valid: _v15Bool(json, 'valid'),
      discountVnd: _v15Int(json, 'discountVnd'),
      cm2GuardPassed: _v15Bool(json, 'cm2GuardPassed'),
      fraudBlocked: _v15Bool(json, 'fraudBlocked'),
      reason: json['reason'] is String ? json['reason']! as String : null,
    );
  }

  final bool valid;
  final int discountVnd;
  final bool cm2GuardPassed;
  final bool fraudBlocked;
  final String? reason;
}

@immutable
final class ReferralSummaryResponseDto {
  const ReferralSummaryResponseDto({
    required this.userId,
    required this.referralCode,
    required this.shareDeepLink,
    required this.unlockRuleDays,
    required this.referrals,
  });

  factory ReferralSummaryResponseDto.fromJson(Map<String, Object?> json) {
    return ReferralSummaryResponseDto(
      userId: _v15Str(json, 'userId'),
      referralCode: _v15Str(json, 'referralCode'),
      shareDeepLink: _v15Str(json, 'shareDeepLink'),
      unlockRuleDays: _v15Int(json, 'unlockRuleDays', 7),
      referrals: _v15List(json['referrals']),
    );
  }

  final String userId;
  final String referralCode;
  final String shareDeepLink;
  final int unlockRuleDays;
  final List<Map<String, Object?>> referrals;
}

/// WS 4: Make an Offer & Quick Micro-Claim 2-Step
@immutable
final class CreateOfferRequestDto {
  const CreateOfferRequestDto({
    required this.vehicleId,
    required this.startAt,
    required this.endAt,
    required this.proposedDailyRateVnd,
  });

  final String vehicleId;
  final DateTime startAt;
  final DateTime endAt;
  final int proposedDailyRateVnd;

  Map<String, Object?> toJson() => <String, Object?>{
    'vehicleId': vehicleId,
    'startAt': startAt.toUtc().toIso8601String(),
    'endAt': endAt.toUtc().toIso8601String(),
    'proposedDailyRateVnd': proposedDailyRateVnd,
  };
}

@immutable
final class OfferRecordDto {
  const OfferRecordDto({
    required this.offerId,
    required this.vehicleId,
    required this.renterId,
    required this.status,
    required this.proposedDailyRateVnd,
    required this.rentalDays,
    this.priceQuoteId,
  });

  factory OfferRecordDto.fromJson(Map<String, Object?> json) {
    return OfferRecordDto(
      offerId: _v15Str(json, 'offerId'),
      vehicleId: _v15Str(json, 'vehicleId'),
      renterId: _v15Str(json, 'renterId'),
      status: _v15Str(json, 'status', 'OFFER_SENT'),
      proposedDailyRateVnd: _v15Int(json, 'proposedDailyRateVnd'),
      rentalDays: _v15Int(json, 'rentalDays'),
      priceQuoteId: json['priceQuoteId'] is String
          ? json['priceQuoteId']! as String
          : null,
    );
  }

  final String offerId;
  final String vehicleId;
  final String renterId;
  final String status;
  final int proposedDailyRateVnd;
  final int rentalDays;
  final String? priceQuoteId;
}

@immutable
final class CreateMicroClaimRequestDto {
  const CreateMicroClaimRequestDto({
    required this.bookingId,
    required this.damageZone,
    required this.claimedAmountVnd,
    required this.exclusions,
  });

  final String bookingId;
  final String damageZone;
  final int claimedAmountVnd;
  final Map<String, bool> exclusions;

  Map<String, Object?> toJson() => <String, Object?>{
    'bookingId': bookingId,
    'damageZone': damageZone,
    'claimedAmountVnd': claimedAmountVnd,
    'exclusions': exclusions,
  };
}

@immutable
final class MicroClaimRecordDto {
  const MicroClaimRecordDto({
    required this.claimId,
    required this.bookingId,
    required this.status,
    required this.claimedAmountVnd,
    required this.escalatedToDispute,
    this.holdAmountVnd = 0,
  });

  factory MicroClaimRecordDto.fromJson(Map<String, Object?> json) {
    return MicroClaimRecordDto(
      claimId: _v15Str(json, 'claimId'),
      bookingId: _v15Str(json, 'bookingId'),
      status: _v15Str(json, 'status', 'PROPOSED'),
      claimedAmountVnd: _v15Int(json, 'claimedAmountVnd'),
      escalatedToDispute: _v15Bool(json, 'escalatedToDispute'),
      holdAmountVnd: _v15Int(json, 'holdAmountVnd'),
    );
  }

  final String claimId;
  final String bookingId;
  final String status;
  final int claimedAmountVnd;
  final bool escalatedToDispute;
  final int holdAmountVnd;
}

/// WS 5 & 6: GPS Tracking, Tier-1 Key-box PIN & Dev-only BLE Spike
@immutable
final class GpsTrackingStatusDto {
  const GpsTrackingStatusDto({
    required this.bookingId,
    required this.trackingMode,
    required this.refreshIntervalMinutes,
    required this.alertLevel,
    required this.remoteEngineCutoffAllowed,
    required this.latitude,
    required this.longitude,
  });

  factory GpsTrackingStatusDto.fromJson(Map<String, Object?> json) {
    return GpsTrackingStatusDto(
      bookingId: _v15Str(json, 'bookingId'),
      trackingMode: _v15Str(json, 'trackingMode', 'COARSE_15_30M'),
      refreshIntervalMinutes: _v15Int(json, 'refreshIntervalMinutes', 15),
      alertLevel: _v15Str(json, 'alertLevel', 'L0'),
      remoteEngineCutoffAllowed: _v15Bool(json, 'remoteEngineCutoffAllowed'),
      latitude: _v15Double(json, 'latitude', 10.7769),
      longitude: _v15Double(json, 'longitude', 106.7009),
    );
  }

  final String bookingId;
  final String trackingMode;
  final int refreshIntervalMinutes;
  final String alertLevel;
  final bool remoteEngineCutoffAllowed;
  final double latitude;
  final double longitude;
}

@immutable
final class Tier1KeyboxPinResponseDto {
  const Tier1KeyboxPinResponseDto({
    required this.bookingId,
    required this.keyboxSerial,
    required this.oneTimePin,
    required this.validFrom,
    required this.validUntil,
  });

  factory Tier1KeyboxPinResponseDto.fromJson(Map<String, Object?> json) {
    return Tier1KeyboxPinResponseDto(
      bookingId: _v15Str(json, 'bookingId'),
      keyboxSerial: _v15Str(json, 'keyboxSerial'),
      oneTimePin: _v15Str(json, 'oneTimePin'),
      validFrom: _v15Str(json, 'validFrom'),
      validUntil: _v15Str(json, 'validUntil'),
    );
  }

  final String bookingId;
  final String keyboxSerial;
  final String oneTimePin;
  final String validFrom;
  final String validUntil;
}
