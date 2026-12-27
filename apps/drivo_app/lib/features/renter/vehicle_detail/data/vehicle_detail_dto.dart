import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

import '../../discovery/domain/discovery_entities.dart';
import '../domain/br01_eligibility_use_case.dart';

/// DTO phản ánh payload máy chủ (`GET /v1/vehicles/{id}` + `POST /v1/pricing/quotes`)
/// ở tầng `data/` trước khi ánh xạ sang thực thể thuần `domain/`.
@immutable
final class VehicleDetailSeedDto {
  const VehicleDetailSeedDto({
    required this.id,
    required this.vehicleCode,
    required this.displayName,
    required this.illustrationModel,
    required this.fuelBadgeLabel,
    required this.dailyDisplayPriceVnd,
    required this.serverQuotedInsuranceDailyVnd,
    required this.serverQuotedServiceFeeWaived,
    required this.deliveryLineLabel,
    required this.deliveryFeeVnd,
    required this.deliveryValueSuffix,
    required this.rating,
    required this.tripCount,
    required this.responseLabel,
    required this.transmission,
    required this.fuelType,
    required this.segment,
    required this.seats,
    required this.maskedLicensePlate,
    required this.techSubline,
    required this.specs,
    required this.amenities,
    required this.owner,
    required this.pickupAreaAddress,
    required this.pickupPrivacyHint,
    required this.supportsZeroDeposit,
    required this.instantBookEnabled,
    required this.deliveryAvailable,
    required this.calendarHealthScore,
    this.cityCode = 'SGN',
    this.latitude = 10.7872,
    this.longitude = 106.7498,
    this.batteryCapacityKwh,
    this.evRangeKm,
    this.evChargingPort,
  });

  final String id;
  final String vehicleCode;
  final String displayName;
  final VehicleIllustrationModelKey illustrationModel;
  final String fuelBadgeLabel;
  final int dailyDisplayPriceVnd;

  /// Phí bảo hiểm theo ngày do máy chủ báo giá trong `PricingQuote`
  /// (null -> dùng `configParams.dailyInsuranceRateVnd`).
  final int? serverQuotedInsuranceDailyVnd;
  final bool serverQuotedServiceFeeWaived;
  final String deliveryLineLabel;
  final int deliveryFeeVnd;
  final String? deliveryValueSuffix;
  final double rating;
  final int tripCount;
  final String responseLabel;
  final VehicleTransmission transmission;
  final VehicleFuelType fuelType;
  final VehicleSegmentType segment;
  final int seats;
  final String maskedLicensePlate;
  final String techSubline;
  final List<VehicleSpecItem> specs;
  final List<VehicleAmenity> amenities;
  final OwnerSummary owner;
  final String pickupAreaAddress;
  final String pickupPrivacyHint;
  final bool supportsZeroDeposit;
  final bool instantBookEnabled;
  final bool deliveryAvailable;
  final double calendarHealthScore;
  final String cityCode;
  final double latitude;
  final double longitude;
  final double? batteryCapacityKwh;
  final int? evRangeKm;
  final String? evChargingPort;

  bool get isEv => fuelType == VehicleFuelType.ev;

  VehicleDetail toDomainDetail({required int blurRadiusMeters}) {
    final safeBlur = blurRadiusMeters > 0 ? blurRadiusMeters : 500;
    return VehicleDetail(
      id: id,
      vehicleCode: vehicleCode,
      displayName: displayName,
      illustrationModel: illustrationModel,
      fuelBadgeLabel: fuelBadgeLabel,
      dailyDisplayPrice: Money.vnd(dailyDisplayPriceVnd),
      rating: rating,
      tripCount: tripCount,
      responseLabel: responseLabel,
      transmission: transmission,
      fuelType: fuelType,
      segment: segment,
      seats: seats,
      maskedLicensePlate: maskedLicensePlate,
      techSubline: techSubline,
      photos: _buildGalleryPhotos(),
      specs: List<VehicleSpecItem>.unmodifiable(specs),
      amenities: List<VehicleAmenity>.unmodifiable(amenities),
      owner: owner,
      pickupAreaAddress: pickupAreaAddress,
      pickupPrivacyHint: pickupPrivacyHint,
      p2pBlurRadiusMeters: safeBlur,
      instantBookEnabled: instantBookEnabled,
      deliveryAvailable: deliveryAvailable,
      calendarHealthScore: calendarHealthScore,
    );
  }

  PricingQuote toPricingQuote({
    required VehicleDetailQuoteRequestParams configParams,
    required int userEkycTrustScore,
    required bool userZeroDepositUnlocked,
  }) {
    final days = configParams.standardTripDays > 0
        ? configParams.standardTripDays
        : 3;
    final ttl = configParams.quoteTtlMinutes > 0
        ? configParams.quoteTtlMinutes
        : 15;
    final deductibleVnd = configParams.insuranceDeductibleVnd > 0
        ? configParams.insuranceDeductibleVnd
        : 2000000;
    final fineHoldVnd = configParams.fineHold30dVnd > 0
        ? configParams.fineHold30dVnd
        : 2000000;

    final dailyMoney = Money.vnd(dailyDisplayPriceVnd);
    final rentalBaseMoney = dailyMoney.multiply(days);
    final serviceFeeVnd = serverQuotedServiceFeeWaived
        ? 0
        : (rentalBaseMoney.amount * configParams.renterServiceFeeRate).round();
    final insuranceDailyVnd =
        serverQuotedInsuranceDailyVnd ??
        (configParams.dailyInsuranceRateVnd > 0
            ? configParams.dailyInsuranceRateVnd
            : 90000);
    final insuranceMoney = Money.vnd(insuranceDailyVnd * days);
    final deliveryMoney = Money.vnd(deliveryFeeVnd);
    final totalMoney =
        rentalBaseMoney +
        Money.vnd(serviceFeeVnd) +
        insuranceMoney +
        deliveryMoney;

    final zeroDepositActive =
        supportsZeroDeposit &&
        userZeroDepositUnlocked &&
        segment != VehicleSegmentType.luxury;

    final standardDep = configParams.standardDepositVnd > 0
        ? configParams.standardDepositVnd
        : 15000000;
    final luxuryDep = configParams.luxuryDepositVnd > 0
        ? configParams.luxuryDepositVnd
        : 30000000;
    final requiredDepositVnd = segment == VehicleSegmentType.luxury
        ? luxuryDep
        : standardDep;

    final depositPolicy = zeroDepositActive
        ? DepositPolicySummary(
            isZeroDepositEligible: true,
            heroBadgeText: 'ZERO CỌC ⚡',
            bannerTitle: 'MIỄN THẾ CHẤP TIỀN MẶT (Zero Cọc)',
            bannerSubtitle:
                'Dựa trên điểm tín nhiệm eKYC $userEkycTrustScore/100 của bạn',
            securityDeposit: Money.zero,
            fineHold30d: Money.vnd(fineHoldVnd),
          )
        : DepositPolicySummary(
            isZeroDepositEligible: false,
            heroBadgeText: 'CỌC TGTT',
            bannerTitle:
                'CỌC BẢO ĐẢM TẠI ĐỐI TÁC TGTT (${Money.vnd(requiredDepositVnd).format()})',
            bannerSubtitle: 'Tiền cọc giữ tại đối tác TGTT được NHNN cấp phép (BLDS Điều 328) · Hoàn tự động T+1',
            securityDeposit: Money.vnd(requiredDepositVnd),
            fineHold30d: Money.vnd(fineHoldVnd),
          );

    final deductibleCompact = deductibleVnd >= 1000000
        ? '${deductibleVnd ~/ 1000000}tr'
        : Money.vnd(deductibleVnd).format();

    final lineItems = <PriceLineItem>[
      PriceLineItem(
        id: 'rental_base',
        label: 'Giá thuê: ${dailyMoney.format()} x $days ngày',
        amount: rentalBaseMoney,
      ),
      PriceLineItem(
        id: 'service_fee',
        label: 'Phí dịch vụ',
        amount: Money.vnd(serviceFeeVnd),
        valueSuffix: serviceFeeVnd == 0 ? '(Không phí ẩn)' : null,
      ),
      PriceLineItem(
        id: 'mic_insurance',
        label: 'Bảo hiểm MIC (Khấu trừ tối đa $deductibleCompact)',
        amount: insuranceMoney,
        showInsuranceInfoButton: true,
      ),
      PriceLineItem(
        id: 'delivery_fee',
        label: deliveryLineLabel,
        amount: deliveryMoney,
        valueSuffix: deliveryValueSuffix,
        isHighlightPositive: deliveryFeeVnd == 0,
      ),
    ];

    final pickupAtUtc = configParams.nowUtc.add(const Duration(days: 2));
    final expectedReturnAtUtc = pickupAtUtc.add(Duration(days: days));

    return PricingQuote(
      priceQuoteId: 'qt_${id}_${days}d',
      vehicleId: id,
      rentalDays: days,
      pickupAtUtc: pickupAtUtc,
      expectedReturnAtUtc: expectedReturnAtUtc,
      timeRangeDisplay: '08:00, 15/12 — 18:00, 18/12 ($days ngày)',
      ttlMinutes: ttl,
      expiresAtUtc: configParams.nowUtc.add(Duration(minutes: ttl)),
      dailyRate: dailyMoney,
      rentalBaseAmount: rentalBaseMoney,
      serviceFeeAmount: Money.vnd(serviceFeeVnd),
      insuranceFeeAmount: insuranceMoney,
      deliveryFeeAmount: deliveryMoney,
      totalAmount: totalMoney,
      totalSuffixLabel: zeroDepositActive
          ? '(Miễn thế chấp)'
          : '(Cọc qua TGTT)',
      totalDurationCaption: 'Tổng cộng / $days ngày',
      insuranceDeductibleCap: Money.vnd(deductibleVnd),
      depositPolicy: depositPolicy,
      lineItems: List<PriceLineItem>.unmodifiable(lineItems),
      surchargeCaps: _buildSurchargeCaps(configParams),
      insuranceExclusions: _buildInsuranceExclusions(deductibleVnd),
    );
  }

  List<VehiclePhotoItem> _buildGalleryPhotos() {
    final String lowerId = id.toLowerCase();
    final String lowerName = displayName.toLowerCase();

    final String frontAsset;
    final String sideAsset;
    final String rearAsset;
    final String interiorAsset;
    final String energyAsset;
    const String trunkAsset = 'asset:assets/images/vehicles/suv_trunk.jpg';

    if (lowerId.contains('xpander') || lowerName.contains('xpander')) {
      frontAsset = 'asset:assets/images/vehicles/xpander_front.jpg';
      sideAsset = 'asset:assets/images/vehicles/cx5_side.jpg';
      rearAsset = 'asset:assets/images/vehicles/cx5_rear.jpg';
      interiorAsset = 'asset:assets/images/vehicles/xpander_interior.jpg';
      energyAsset = 'asset:assets/images/vehicles/xpander_front.jpg';
    } else if (lowerId.contains('vf8') || lowerName.contains('vf 8')) {
      frontAsset = 'asset:assets/images/vehicles/vf8_front.jpg';
      sideAsset = 'asset:assets/images/vehicles/vf6_side.jpg';
      rearAsset = 'asset:assets/images/vehicles/vf8_rear.jpg';
      interiorAsset = 'asset:assets/images/vehicles/vf_ev_interior.jpg';
      energyAsset = 'asset:assets/images/vehicles/ev_charging.jpg';
    } else if (lowerId.contains('vf9') || lowerName.contains('vf 9')) {
      frontAsset = 'asset:assets/images/vehicles/vf9_front.jpg';
      sideAsset = 'asset:assets/images/vehicles/vf8_front.jpg';
      rearAsset = 'asset:assets/images/vehicles/vf8_rear.jpg';
      interiorAsset = 'asset:assets/images/vehicles/vf_ev_interior.jpg';
      energyAsset = 'asset:assets/images/vehicles/ev_charging.jpg';
    } else if (lowerId.contains('carnival') || lowerName.contains('carnival')) {
      frontAsset = 'asset:assets/images/vehicles/carnival_front.jpg';
      sideAsset = 'asset:assets/images/vehicles/cx5_side.jpg';
      rearAsset = 'asset:assets/images/vehicles/cx5_rear.jpg';
      interiorAsset = 'asset:assets/images/vehicles/cx5_interior.jpg';
      energyAsset = 'asset:assets/images/vehicles/carnival_front.jpg';
    } else if (lowerId.contains('accent') || lowerName.contains('accent')) {
      frontAsset = 'asset:assets/images/vehicles/accent_front.jpg';
      sideAsset = 'asset:assets/images/vehicles/cx5_side.jpg';
      rearAsset = 'asset:assets/images/vehicles/cx5_rear.jpg';
      interiorAsset = 'asset:assets/images/vehicles/cx5_interior.jpg';
      energyAsset = 'asset:assets/images/vehicles/accent_front.jpg';
    } else if (lowerId.contains('vf3') || lowerName.contains('vf 3')) {
      frontAsset = 'asset:assets/images/vehicles/vf3_front.jpg';
      sideAsset = 'asset:assets/images/vehicles/vf3_side.jpg';
      rearAsset = 'asset:assets/images/vehicles/vf3_rear.jpg';
      interiorAsset = 'asset:assets/images/vehicles/vf3_interior.jpg';
      energyAsset = 'asset:assets/images/vehicles/ev_charging.jpg';
    } else if (lowerId.contains('cx5') || lowerName.contains('cx-5')) {
      frontAsset = 'asset:assets/images/vehicles/cx5_front.jpg';
      sideAsset = 'asset:assets/images/vehicles/cx5_side.jpg';
      rearAsset = 'asset:assets/images/vehicles/cx5_rear.jpg';
      interiorAsset = 'asset:assets/images/vehicles/cx5_interior.jpg';
      energyAsset = 'asset:assets/images/vehicles/cx5_side.jpg';
    } else {
      frontAsset = lowerId.contains('dad')
          ? 'asset:assets/images/vehicles/vf6_showroom.jpg'
          : 'asset:assets/images/vehicles/vf6_front.jpg';
      sideAsset = 'asset:assets/images/vehicles/vf6_side.jpg';
      rearAsset = 'asset:assets/images/vehicles/vf6_rear.jpg';
      interiorAsset = 'asset:assets/images/vehicles/vf_ev_interior.jpg';
      energyAsset = 'asset:assets/images/vehicles/ev_charging.jpg';
    }

    return <VehiclePhotoItem>[
      VehiclePhotoItem(
        id: '${id}_p1',
        angle: VehicleGalleryAngleKey.frontThreeQuarter,
        captionVi: 'Góc 3/4 phía trước',
        imageUrl: frontAsset,
      ),
      VehiclePhotoItem(
        id: '${id}_p2',
        angle: VehicleGalleryAngleKey.sideProfile,
        captionVi: 'Thân xe ngang',
        imageUrl: sideAsset,
      ),
      VehiclePhotoItem(
        id: '${id}_p3',
        angle: VehicleGalleryAngleKey.rearThreeQuarter,
        captionVi: 'Góc 3/4 phía sau',
        imageUrl: rearAsset,
      ),
      VehiclePhotoItem(
        id: '${id}_p4',
        angle: VehicleGalleryAngleKey.evCockpitInterior,
        captionVi: 'Khoang lái & Màn hình trung tâm',
        imageUrl: interiorAsset,
      ),
      VehiclePhotoItem(
        id: '${id}_p5',
        angle: VehicleGalleryAngleKey.chargingPortOrFuel,
        captionVi: isEv ? 'Cổng sạc CCS2 chuẩn trạm sạc' : 'Khoang nhiên liệu',
        imageUrl: energyAsset,
      ),
      VehiclePhotoItem(
        id: '${id}_p6',
        angle: VehicleGalleryAngleKey.spaciousTrunk,
        captionVi: 'Khoang hành lý rộng rãi',
        imageUrl: trunkAsset,
      ),
    ];
  }

  List<SurchargeCapRule> _buildSurchargeCaps(
    VehicleDetailQuoteRequestParams params,
  ) {
    final graceMin = params.lateGraceMinutes > 0 ? params.lateGraceMinutes : 30;
    final hourlyCap = params.lateHourlyCapVnd > 0
        ? params.lateHourlyCapVnd
        : 150000;
    final fullDayHours = params.lateFullDayThresholdHours > 0
        ? params.lateFullDayThresholdHours
        : 5;
    final kmLimit = params.kmLimitPerDayDefault > 0
        ? params.kmLimitPerDayDefault
        : 350;
    final overKmCap = params.overKmRateCapVnd > 0
        ? params.overKmRateCapVnd
        : 5000;
    final cleaningCap = params.cleaningFeeCapVnd > 0
        ? params.cleaningFeeCapVnd
        : 500000;
    final socTol = params.evSocTolerancePercent > 0
        ? params.evSocTolerancePercent
        : 3;
    final kwhRate = params.evKwhRateVnd > 0 ? params.evKwhRateVnd : 3858;
    final fuelRate = params.fuelUnitPriceVnd > 0
        ? params.fuelUnitPriceVnd
        : 25000;

    return List<SurchargeCapRule>.unmodifiable(<SurchargeCapRule>[
      SurchargeCapRule(
        id: 'late_return',
        title: 'Trả xe quá giờ',
        capValueLabel:
            'Miễn phí ≤ ${graceMin}p · Trần ${Money.vnd(hourlyCap).format()}/giờ',
        detailNote:
            'Trả trễ trong vòng $graceMin phút được miễn phí. Vượt quá $fullDayHours giờ tính tròn thành 1 ngày thuê.',
      ),
      SurchargeCapRule(
        id: 'over_km',
        title: 'Phụ phí vượt giới hạn km',
        capValueLabel:
            '$kmLimit km/ngày · Trần ${Money.vnd(overKmCap).format()}/km',
        detailNote:
            'Giới hạn tiêu chuẩn $kmLimit km/ngày. Quãng đường vượt thêm áp dụng mức trần tối đa ${Money.vnd(overKmCap).format()}/km.',
      ),
      SurchargeCapRule(
        id: 'cleaning_odor',
        title: 'Vệ sinh & khử mùi đặc biệt',
        capValueLabel: 'Trần ${Money.vnd(cleaningCap).format()}/lần',
        detailNote: 'Chỉ thu khi có bằng chứng ảnh bàn giao 16+ điểm (bùn đất nặng, mùi thuốc lá hoặc thức ăn nặng mùi).',
      ),
      if (isEv)
        SurchargeCapRule(
          id: 'ev_delta_soc',
          title: 'Đối soát pin xe điện EV (ΔSoC)',
          capValueLabel:
              'Dung sai ±$socTol% · ${Money.vnd(kwhRate).format()}/kWh',
          detailNote:
              'Đối chiếu %SoC trên đồng hồ xe lúc nhận và trả. Chênh lệch trong ±$socTol% không thu phí; phần thiếu tính theo đơn giá công khai.',
        )
      else
        SurchargeCapRule(
          id: 'fuel_delta',
          title: 'Đối soát nhiên liệu',
          capValueLabel: '${Money.vnd(fuelRate).format()}/lít',
          detailNote: 'Đối chiếu mức vạch nhiên liệu theo ảnh chụp đồng hồ lúc nhận và trả xe trên biên bản điện tử 16+ điểm.',
        ),
      const SurchargeCapRule(
        id: 'etc_tolls',
        title: 'Phí cầu đường ETC (VETC/ePass)',
        capValueLabel: 'Đúng hóa đơn thực tế',
        detailNote: 'Phí qua trạm thu phí không dừng phát sinh trong thời gian thuê được đối soát minh bạch theo sao kê giao dịch.',
      ),
    ]);
  }

  List<InsuranceExclusionItem> _buildInsuranceExclusions(int deductibleVnd) {
    final deductibleStr = Money.vnd(deductibleVnd).format();
    return List<InsuranceExclusionItem>.unmodifiable(<InsuranceExclusionItem>[
      InsuranceExclusionItem(
        id: 'deductible_scope',
        title: 'Phạm vi mức khấu trừ tối đa $deductibleStr/vụ',
        description:
            'Mức khấu trừ tối đa $deductibleStr/vụ CHỈ áp dụng đối với các sự kiện tổn thất được Doanh nghiệp bảo hiểm MIC chấp nhận bồi thường; trường hợp thuộc danh mục loại trừ, khách thuê bồi thường theo hợp đồng.',
      ),
      const InsuranceExclusionItem(
        id: 'alcohol_substance',
        title: 'Nồng độ cồn hoặc chất kích thích',
        description: 'Loại trừ bồi thường khi người điều khiển xe có nồng độ cồn trong máu/hơi thở hoặc sử dụng chất cấm vi phạm quy định pháp luật.',
      ),
      const InsuranceExclusionItem(
        id: 'unauthorized_driver_br01',
        title: 'Người lái không đủ điều kiện (BR-01)',
        description: 'Loại trừ khi giao xe cho người chưa hoàn tất định danh eKYC, không có tên trong hợp đồng điện tử hoặc GPLX không phù hợp loại hộp số/hết hạn.',
      ),
      const InsuranceExclusionItem(
        id: 'hydro_lock_intentional',
        title: 'Thủy kích cố ý hoặc hành vi trục lợi',
        description: 'Loại trừ thiệt hại do cố tình điều khiển xe vào vùng ngập sâu, khởi động lại khi ngập nước gây thủy kích hoặc cố ý gây hư hỏng tài sản.',
      ),
    ]);
  }
}
