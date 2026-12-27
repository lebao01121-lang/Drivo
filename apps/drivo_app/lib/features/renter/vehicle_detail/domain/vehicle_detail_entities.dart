import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

import '../../discovery/domain/discovery_entities.dart';

/// Khóa góc chụp thuần Dart (ánh xạ sang `DrivoVehicleGalleryAngle` ở tầng presentation).
enum VehicleGalleryAngleKey {
  frontThreeQuarter,
  sideProfile,
  rearThreeQuarter,
  evCockpitInterior,
  chargingPortOrFuel,
  spaciousTrunk,
}

/// Khóa kiểu xe minh họa thuần Dart (ánh xạ sang `DrivoCarIllustrationKind` ở presentation).
enum VehicleIllustrationModelKey {
  vf6BlueSuv,
  vf3YellowMiniSuv,
  cx5WhiteCrossover,
}

/// Khóa biểu tượng tiện nghi thuần Dart (không phụ thuộc `Icons` của Flutter).
enum VehicleAmenityIconKey {
  camera360,
  appleCarPlay,
  evChargingStation,
  vietmap,
  rearSensor,
  etcCard,
  smartKey,
  sunroof,
  blindSpot,
  cruiseControl,
}

/// Một góc ảnh trong bộ sưu tập 6 góc của màn hình Chi tiết xe.
@immutable
final class VehiclePhotoItem {
  const VehiclePhotoItem({
    required this.id,
    required this.angle,
    required this.captionVi,
    this.imageUrl,
  });

  final String id;
  final VehicleGalleryAngleKey angle;
  final String captionVi;
  final String? imageUrl;
}

/// Hồ sơ tóm tắt Chủ xe đã xác thực VNeID (tuân thủ BR-09 chống giao dịch ngầm).
@immutable
final class OwnerSummary {
  const OwnerSummary({
    required this.id,
    required this.displayName,
    required this.initials,
    required this.rating,
    required this.tripCount,
    required this.isVneidVerified,
    required this.responseSpeedLabel,
    required this.virtualHotlineLabel,
    required this.quickChatPrompts,
  });

  final String id;
  final String displayName;
  final String initials;
  final double rating;
  final int tripCount;
  final bool isVneidVerified;
  final String responseSpeedLabel;
  final String virtualHotlineLabel;
  final List<String> quickChatPrompts;
}

/// Thông số kỹ thuật hiển thị dưới dạng chip gọn (hộp số, số chỗ, động cơ, tầm hoạt động).
@immutable
final class VehicleSpecItem {
  const VehicleSpecItem({required this.id, required this.label});

  final String id;
  final String label;
}

/// Tiện nghi tiêu chuẩn trên xe (BR-13, không cam kết miễn phí sạc sai phạm vi).
@immutable
final class VehicleAmenity {
  const VehicleAmenity({
    required this.id,
    required this.label,
    required this.iconKey,
  });

  final String id;
  final String label;
  final VehicleAmenityIconKey iconKey;
}

/// Chính sách đặt cọc / miễn thế chấp tiền mặt động do Máy chủ quyết định (`BR-11`).
@immutable
final class DepositPolicySummary {
  const DepositPolicySummary({
    required this.isZeroDepositEligible,
    required this.heroBadgeText,
    required this.bannerTitle,
    required this.bannerSubtitle,
    required this.securityDeposit,
    required this.fineHold30d,
  });

  final bool isZeroDepositEligible;
  final String heroBadgeText;
  final String bannerTitle;
  final String bannerSubtitle;
  final Money securityDeposit;
  final Money fineHold30d;
}

/// Một dòng chi tiết trong Bảng tính giá minh bạch All-in 2 lớp do Máy chủ tính sẵn.
@immutable
final class PriceLineItem {
  const PriceLineItem({
    required this.id,
    required this.label,
    required this.amount,
    this.valueSuffix,
    this.isHighlightPositive = false,
    this.showInsuranceInfoButton = false,
  });

  final String id;
  final String label;
  final Money amount;
  final String? valueSuffix;
  final bool isHighlightPositive;
  final bool showInsuranceInfoButton;

  String get formattedValueLabel {
    final suffix = valueSuffix?.trim() ?? '';
    if (suffix.isEmpty) {
      return amount.format();
    }
    return '${amount.format()} $suffix';
  }
}

/// Quy tắc phụ phí phát sinh có trần đọc động từ `SystemConfig` (`BR-03`).
@immutable
final class SurchargeCapRule {
  const SurchargeCapRule({
    required this.id,
    required this.title,
    required this.capValueLabel,
    required this.detailNote,
  });

  final String id;
  final String title;
  final String capValueLabel;
  final String detailNote;
}

/// Một hạng mục trong Danh mục loại trừ Bảo hiểm vật chất MIC theo chuyến (`BR-04`).
@immutable
final class InsuranceExclusionItem {
  const InsuranceExclusionItem({
    required this.id,
    required this.title,
    required this.description,
  });

  final String id;
  final String title;
  final String description;
}

/// Báo giá chuyến All-in 2 lớp do Máy chủ trả về (`POST /v1/pricing/quotes`) kèm `priceQuoteId` & TTL.
@immutable
final class PricingQuote {
  const PricingQuote({
    required this.priceQuoteId,
    required this.vehicleId,
    required this.rentalDays,
    required this.pickupAtUtc,
    required this.expectedReturnAtUtc,
    required this.timeRangeDisplay,
    required this.ttlMinutes,
    required this.expiresAtUtc,
    required this.dailyRate,
    required this.rentalBaseAmount,
    required this.serviceFeeAmount,
    required this.insuranceFeeAmount,
    required this.deliveryFeeAmount,
    required this.totalAmount,
    required this.totalSuffixLabel,
    required this.totalDurationCaption,
    required this.insuranceDeductibleCap,
    required this.depositPolicy,
    required this.lineItems,
    required this.surchargeCaps,
    required this.insuranceExclusions,
  });

  final String priceQuoteId;
  final String vehicleId;
  final int rentalDays;
  final DateTime pickupAtUtc;
  final DateTime expectedReturnAtUtc;
  final String timeRangeDisplay;
  final int ttlMinutes;
  final DateTime expiresAtUtc;
  final Money dailyRate;
  final Money rentalBaseAmount;
  final Money serviceFeeAmount;
  final Money insuranceFeeAmount;
  final Money deliveryFeeAmount;
  final Money totalAmount;
  final String totalSuffixLabel;
  final String totalDurationCaption;
  final Money insuranceDeductibleCap;
  final DepositPolicySummary depositPolicy;
  final List<PriceLineItem> lineItems;
  final List<SurchargeCapRule> surchargeCaps;
  final List<InsuranceExclusionItem> insuranceExclusions;

  String get formattedTotalWithSuffix {
    final suffix = totalSuffixLabel.trim();
    if (suffix.isEmpty) {
      return totalAmount.format();
    }
    return '${totalAmount.format()} $suffix';
  }
}

/// Thực thể đầy đủ của màn hình Chi tiết xe (`/r/vehicles/:vehicleId`).
@immutable
final class VehicleDetail {
  const VehicleDetail({
    required this.id,
    required this.vehicleCode,
    required this.displayName,
    required this.illustrationModel,
    required this.fuelBadgeLabel,
    required this.dailyDisplayPrice,
    required this.rating,
    required this.tripCount,
    required this.responseLabel,
    required this.transmission,
    required this.fuelType,
    required this.segment,
    required this.seats,
    required this.maskedLicensePlate,
    required this.techSubline,
    required this.photos,
    required this.specs,
    required this.amenities,
    required this.owner,
    required this.pickupAreaAddress,
    required this.pickupPrivacyHint,
    required this.p2pBlurRadiusMeters,
    required this.instantBookEnabled,
    required this.deliveryAvailable,
    required this.calendarHealthScore,
  });

  final String id;
  final String vehicleCode;
  final String displayName;
  final VehicleIllustrationModelKey illustrationModel;
  final String fuelBadgeLabel;
  final Money dailyDisplayPrice;
  final double rating;
  final int tripCount;
  final String responseLabel;
  final VehicleTransmission transmission;
  final VehicleFuelType fuelType;
  final VehicleSegmentType segment;
  final int seats;
  final String maskedLicensePlate;
  final String techSubline;
  final List<VehiclePhotoItem> photos;
  final List<VehicleSpecItem> specs;
  final List<VehicleAmenity> amenities;
  final OwnerSummary owner;
  final String pickupAreaAddress;
  final String pickupPrivacyHint;
  final int p2pBlurRadiusMeters;
  final bool instantBookEnabled;
  final bool deliveryAvailable;
  final double calendarHealthScore;

  bool get isEv => fuelType == VehicleFuelType.ev;
}

/// Kết quả kiểm tra điều kiện GPLX & định danh theo quy tắc **BR-01**.
@immutable
final class LicenseEligibilityResult {
  const LicenseEligibilityResult({
    required this.isEligible,
    required this.blockingReasons,
    this.primaryBlockingCode,
  });

  final bool isEligible;
  final List<String> blockingReasons;
  final String? primaryBlockingCode;

  String get primaryReason =>
      blockingReasons.isEmpty ? '' : blockingReasons.first;
}

/// Gói dữ liệu kết hợp chi tiết xe, báo giá máy chủ và bản ghi khám phá tương thích luồng đặt xe.
@immutable
final class VehicleDetailBundle {
  const VehicleDetailBundle({
    required this.detail,
    required this.pricingQuote,
    required this.discoveryVehicle,
  });

  final VehicleDetail detail;
  final PricingQuote pricingQuote;
  final DiscoveryVehicle discoveryVehicle;
}

/// Tham số cấu hình hệ thống động truyền từ `application/` sang `data/` để dựng báo giá
/// & bảng trần phụ phí chuẩn `system_configs` mà không hard-code con số pháp lý/tài chính.
@immutable
final class VehicleDetailQuoteRequestParams {
  const VehicleDetailQuoteRequestParams({
    required this.standardTripDays,
    required this.quoteTtlMinutes,
    required this.renterServiceFeeRate,
    required this.dailyInsuranceRateVnd,
    required this.insuranceDeductibleVnd,
    required this.standardDepositVnd,
    required this.luxuryDepositVnd,
    required this.fineHold30dVnd,
    required this.bookingDepositRatio,
    required this.lateGraceMinutes,
    required this.lateHourlyCapVnd,
    required this.lateFullDayThresholdHours,
    required this.kmLimitPerDayDefault,
    required this.overKmRateCapVnd,
    required this.cleaningFeeCapVnd,
    required this.evSocTolerancePercent,
    required this.evKwhRateVnd,
    required this.fuelUnitPriceVnd,
    required this.p2pBlurRadiusMeters,
    required this.cancelGracePeriodMinutes,
    required this.cancelGraceMinLeadRegularHours,
    required this.minHandoverPoints,
    required this.nowUtc,
  });

  final int standardTripDays;
  final int quoteTtlMinutes;
  final double renterServiceFeeRate;
  final int dailyInsuranceRateVnd;
  final int insuranceDeductibleVnd;
  final int standardDepositVnd;
  final int luxuryDepositVnd;
  final int fineHold30dVnd;
  final double bookingDepositRatio;
  final int lateGraceMinutes;
  final int lateHourlyCapVnd;
  final int lateFullDayThresholdHours;
  final int kmLimitPerDayDefault;
  final int overKmRateCapVnd;
  final int cleaningFeeCapVnd;
  final int evSocTolerancePercent;
  final int evKwhRateVnd;
  final int fuelUnitPriceVnd;
  final int p2pBlurRadiusMeters;
  final int cancelGracePeriodMinutes;
  final int cancelGraceMinLeadRegularHours;
  final int minHandoverPoints;
  final DateTime nowUtc;
}
