import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../discovery/data/discovery_repository_impl.dart';
import '../../discovery/domain/discovery_entities.dart';
import '../domain/br01_eligibility_use_case.dart';
import 'vehicle_detail_dto.dart';

final class VehicleDetailRepositoryImpl implements VehicleDetailRepository {
  const VehicleDetailRepositoryImpl({required this.discoveryRepository});

  final DiscoveryRepository discoveryRepository;

  static const List<String> _defaultEvChatPrompts = <String>[
    'Xe còn trống đúng lịch này không?',
    'Hỗ trợ giao xe tận nơi Thảo Điền không?',
    'Mức pin %SoC khi nhận xe khoảng bao nhiêu?',
    'Xe có sẵn cáp sạc di động và thẻ ETC không?',
  ];

  static const List<String> _defaultIceChatPrompts = <String>[
    'Xe còn trống đúng lịch này không?',
    'Hỗ trợ giao nhận xe tận nơi trong quận không?',
    'Xe có sẵn ghế trẻ em hoặc camera hành trình không?',
    'Thời gian nhận xe sớm hơn 30 phút có thuận tiện không?',
  ];

  static const OwnerSummary _ownerNamAnh = OwnerSummary(
    id: 'own_nam_anh_01',
    displayName: 'Nam Anh',
    initials: 'NA',
    rating: 4.9,
    tripCount: 215,
    isVneidVerified: true,
    responseSpeedLabel: 'Phản hồi nhanh',
    virtualHotlineLabel: '1900-DRIVO (Nhánh ảo #8421)',
    quickChatPrompts: _defaultEvChatPrompts,
  );

  static const OwnerSummary _ownerMinhQuan = OwnerSummary(
    id: 'own_minh_quan_02',
    displayName: 'Minh Quân',
    initials: 'MQ',
    rating: 4.8,
    tripCount: 126,
    isVneidVerified: true,
    responseSpeedLabel: 'Phản hồi nhanh',
    virtualHotlineLabel: '1900-DRIVO (Nhánh ảo #5209)',
    quickChatPrompts: _defaultEvChatPrompts,
  );

  static const OwnerSummary _ownerHoangPhuc = OwnerSummary(
    id: 'own_hoang_phuc_03',
    displayName: 'Hoàng Phúc',
    initials: 'HP',
    rating: 4.9,
    tripCount: 164,
    isVneidVerified: true,
    responseSpeedLabel: 'Phản hồi nhanh',
    virtualHotlineLabel: '1900-DRIVO (Nhánh ảo #3194)',
    quickChatPrompts: _defaultIceChatPrompts,
  );

  static const OwnerSummary _ownerDucThinh = OwnerSummary(
    id: 'own_duc_thinh_04',
    displayName: 'Đức Thịnh',
    initials: 'ĐT',
    rating: 4.7,
    tripCount: 95,
    isVneidVerified: true,
    responseSpeedLabel: 'Phản hồi nhanh',
    virtualHotlineLabel: '1900-DRIVO (Nhánh ảo #6712)',
    quickChatPrompts: _defaultIceChatPrompts,
  );

  static const List<VehicleAmenity> _vf6Amenities = <VehicleAmenity>[
    VehicleAmenity(
      id: 'cam360',
      label: 'Camera 360',
      iconKey: VehicleAmenityIconKey.camera360,
    ),
    VehicleAmenity(
      id: 'carplay',
      label: 'Apple CarPlay',
      iconKey: VehicleAmenityIconKey.appleCarPlay,
    ),
    VehicleAmenity(
      id: 'vgreen_support',
      label: 'Hỗ trợ sạc trạm V-Green',
      iconKey: VehicleAmenityIconKey.evChargingStation,
    ),
    VehicleAmenity(
      id: 'vietmap',
      label: 'Bản đồ Vietmap',
      iconKey: VehicleAmenityIconKey.vietmap,
    ),
    VehicleAmenity(
      id: 'rear_sensor',
      label: 'Cảm biến lùi',
      iconKey: VehicleAmenityIconKey.rearSensor,
    ),
    VehicleAmenity(
      id: 'etc_card',
      label: 'Thẻ ETC tự động',
      iconKey: VehicleAmenityIconKey.etcCard,
    ),
    VehicleAmenity(
      id: 'smart_key',
      label: 'Khóa thông minh',
      iconKey: VehicleAmenityIconKey.smartKey,
    ),
  ];

  static const List<VehicleAmenity> _iceAmenities = <VehicleAmenity>[
    VehicleAmenity(
      id: 'cam360',
      label: 'Camera 360',
      iconKey: VehicleAmenityIconKey.camera360,
    ),
    VehicleAmenity(
      id: 'carplay',
      label: 'Apple CarPlay',
      iconKey: VehicleAmenityIconKey.appleCarPlay,
    ),
    VehicleAmenity(
      id: 'vietmap',
      label: 'Bản đồ Vietmap',
      iconKey: VehicleAmenityIconKey.vietmap,
    ),
    VehicleAmenity(
      id: 'rear_sensor',
      label: 'Cảm biến lùi',
      iconKey: VehicleAmenityIconKey.rearSensor,
    ),
    VehicleAmenity(
      id: 'etc_card',
      label: 'Thẻ ETC tự động',
      iconKey: VehicleAmenityIconKey.etcCard,
    ),
    VehicleAmenity(
      id: 'smart_key',
      label: 'Khóa thông minh',
      iconKey: VehicleAmenityIconKey.smartKey,
    ),
  ];

  static const Map<String, VehicleDetailSeedDto>
  _seedCatalog = <String, VehicleDetailSeedDto>{
    'veh_hcmc_vf6_01': VehicleDetailSeedDto(
      id: 'veh_hcmc_vf6_01',
      vehicleCode: '#DRIVO-VF6',
      displayName: 'VinFast VF 6 Plus (2024)',
      illustrationModel: VehicleIllustrationModelKey.vf6BlueSuv,
      fuelBadgeLabel: '⚡ Xe thuần điện EV',
      dailyDisplayPriceVnd: 650000,
      serverQuotedInsuranceDailyVnd: 50000,
      serverQuotedServiceFeeWaived: true,
      deliveryLineLabel: 'Giao xe tận nơi (Quận 2, <2km)',
      deliveryFeeVnd: 0,
      deliveryValueSuffix: '(Miễn phí)',
      rating: 4.9,
      tripCount: 182,
      responseLabel: 'Phản hồi nhanh',
      transmission: VehicleTransmission.at,
      fuelType: VehicleFuelType.ev,
      segment: VehicleSegmentType.standard,
      seats: 5,
      maskedLicensePlate: '51K-928.**',
      techSubline: 'Pin: 59.6 kWh • Sạc nhanh 24 phút • Biển số: 51K-928.**',
      specs: <VehicleSpecItem>[
        VehicleSpecItem(id: 'trans', label: 'Số tự động'),
        VehicleSpecItem(id: 'seats', label: '5 chỗ ngồi'),
        VehicleSpecItem(id: 'engine', label: 'Động cơ Điện EV'),
        VehicleSpecItem(id: 'range', label: 'Tầm hoạt động: 399 km'),
      ],
      amenities: _vf6Amenities,
      owner: _ownerNamAnh,
      pickupAreaAddress: 'Thảo Điền, Quận 2, TP. Thủ Đức, TP.HCM',
      pickupPrivacyHint:
          'Hỗ trợ giao xe tận nơi • Vị trí chi tiết mở sau khi đặt giữ chỗ',
      supportsZeroDeposit: true,
      instantBookEnabled: true,
      deliveryAvailable: true,
      calendarHealthScore: 96.0,
      batteryCapacityKwh: 59.6,
      evRangeKm: 399,
      evChargingPort: 'CCS2_DC_AC',
    ),
    'veh_hcmc_vf3_02': VehicleDetailSeedDto(
      id: 'veh_hcmc_vf3_02',
      vehicleCode: '#DRIVO-VF3',
      displayName: 'VinFast VF 3 Base (2024)',
      illustrationModel: VehicleIllustrationModelKey.vf3YellowMiniSuv,
      fuelBadgeLabel: '⚡ Xe thuần điện EV',
      dailyDisplayPriceVnd: 450000,
      serverQuotedInsuranceDailyVnd: 50000,
      serverQuotedServiceFeeWaived: true,
      deliveryLineLabel: 'Nhận xe tại điểm hẹn (Quận 2)',
      deliveryFeeVnd: 0,
      deliveryValueSuffix: '(Miễn phí)',
      rating: 4.8,
      tripCount: 84,
      responseLabel: 'Phản hồi nhanh',
      transmission: VehicleTransmission.at,
      fuelType: VehicleFuelType.ev,
      segment: VehicleSegmentType.standard,
      seats: 4,
      maskedLicensePlate: '51K-412.**',
      techSubline: 'Pin: 18.6 kWh • Sạc nhanh 36 phút • Biển số: 51K-412.**',
      specs: <VehicleSpecItem>[
        VehicleSpecItem(id: 'trans', label: 'Số tự động'),
        VehicleSpecItem(id: 'seats', label: '4 chỗ ngồi'),
        VehicleSpecItem(id: 'engine', label: 'Động cơ Điện EV'),
        VehicleSpecItem(id: 'range', label: 'Tầm hoạt động: 210 km'),
      ],
      amenities: <VehicleAmenity>[
        VehicleAmenity(
          id: 'vgreen_support',
          label: 'Hỗ trợ sạc trạm V-Green',
          iconKey: VehicleAmenityIconKey.evChargingStation,
        ),
        VehicleAmenity(
          id: 'rear_sensor',
          label: 'Cảm biến lùi',
          iconKey: VehicleAmenityIconKey.rearSensor,
        ),
        VehicleAmenity(
          id: 'etc_card',
          label: 'Thẻ ETC tự động',
          iconKey: VehicleAmenityIconKey.etcCard,
        ),
        VehicleAmenity(
          id: 'vietmap',
          label: 'Bản đồ Vietmap',
          iconKey: VehicleAmenityIconKey.vietmap,
        ),
        VehicleAmenity(
          id: 'smart_key',
          label: 'Khóa thông minh',
          iconKey: VehicleAmenityIconKey.smartKey,
        ),
      ],
      owner: _ownerMinhQuan,
      pickupAreaAddress: 'An Phú, Quận 2, TP. Thủ Đức, TP.HCM',
      pickupPrivacyHint: 'Nhận trực tiếp gần trung tâm • Vị trí chi tiết mở sau khi đặt giữ chỗ',
      supportsZeroDeposit: true,
      instantBookEnabled: true,
      deliveryAvailable: false,
      calendarHealthScore: 93.0,
      latitude: 10.7915,
      longitude: 106.7380,
      batteryCapacityKwh: 18.6,
      evRangeKm: 210,
      evChargingPort: 'CCS2_DC_AC',
    ),
    'veh_hcmc_cx5_03': VehicleDetailSeedDto(
      id: 'veh_hcmc_cx5_03',
      vehicleCode: '#DRIVO-CX5',
      displayName: 'Mazda CX-5 Premium (2023)',
      illustrationModel: VehicleIllustrationModelKey.cx5WhiteCrossover,
      fuelBadgeLabel: '⛽ Động cơ Xăng',
      dailyDisplayPriceVnd: 850000,
      serverQuotedInsuranceDailyVnd: null,
      serverQuotedServiceFeeWaived: true,
      deliveryLineLabel: 'Giao xe tận nơi (Bình Thạnh, <2km)',
      deliveryFeeVnd: 0,
      deliveryValueSuffix: '(Miễn phí)',
      rating: 4.8,
      tripCount: 92,
      responseLabel: 'Phản hồi nhanh',
      transmission: VehicleTransmission.at,
      fuelType: VehicleFuelType.gasoline,
      segment: VehicleSegmentType.standard,
      seats: 5,
      maskedLicensePlate: '51H-763.**',
      techSubline:
          'SkyActiv-G 2.0L • Tiêu hao 6.8L/100km • Biển số: 51H-763.**',
      specs: <VehicleSpecItem>[
        VehicleSpecItem(id: 'trans', label: 'Số tự động'),
        VehicleSpecItem(id: 'seats', label: '5 chỗ ngồi'),
        VehicleSpecItem(id: 'engine', label: 'Động cơ Xăng'),
        VehicleSpecItem(id: 'trunk', label: 'Khoang hành lý: 505L'),
      ],
      amenities: _iceAmenities,
      owner: _ownerHoangPhuc,
      pickupAreaAddress: 'Phường 22, Quận Bình Thạnh, TP.HCM',
      pickupPrivacyHint:
          'Hỗ trợ giao xe tận nơi • Vị trí chi tiết mở sau khi đặt giữ chỗ',
      supportsZeroDeposit: true,
      instantBookEnabled: true,
      deliveryAvailable: true,
      calendarHealthScore: 95.0,
      latitude: 10.7985,
      longitude: 106.7212,
    ),
    'veh_hcmc_xpander_01': VehicleDetailSeedDto(
      id: 'veh_hcmc_xpander_01',
      vehicleCode: '#DRIVO-XP7',
      displayName: 'Mitsubishi Xpander AT (2024)',
      illustrationModel: VehicleIllustrationModelKey.cx5WhiteCrossover,
      fuelBadgeLabel: '⛽ Động cơ Xăng · 7 chỗ',
      dailyDisplayPriceVnd: 850000,
      serverQuotedInsuranceDailyVnd: null,
      serverQuotedServiceFeeWaived: false,
      deliveryLineLabel: 'Giao xe tận nơi (Quận 7, <2km)',
      deliveryFeeVnd: 0,
      deliveryValueSuffix: '(Miễn phí)',
      rating: 4.9,
      tripCount: 146,
      responseLabel: 'Phản hồi nhanh',
      transmission: VehicleTransmission.at,
      fuelType: VehicleFuelType.gasoline,
      segment: VehicleSegmentType.standard,
      seats: 7,
      maskedLicensePlate: '51K-318.**',
      techSubline: 'MIVEC 1.5L • Tiêu hao 6.5L/100km • Biển số: 51K-318.**',
      specs: <VehicleSpecItem>[
        VehicleSpecItem(id: 'trans', label: 'Số tự động'),
        VehicleSpecItem(id: 'seats', label: '7 chỗ ngồi'),
        VehicleSpecItem(id: 'engine', label: 'Động cơ Xăng'),
        VehicleSpecItem(id: 'family', label: 'MPV Gia đình'),
      ],
      amenities: _iceAmenities,
      owner: _ownerHoangPhuc,
      pickupAreaAddress: 'Phú Mỹ Hưng, Quận 7, TP.HCM',
      pickupPrivacyHint:
          'Hỗ trợ giao xe tận nơi • Vị trí chi tiết mở sau khi đặt giữ chỗ',
      supportsZeroDeposit: true,
      instantBookEnabled: true,
      deliveryAvailable: true,
      calendarHealthScore: 94.0,
      latitude: 10.7340,
      longitude: 106.7218,
    ),
    'veh_hcmc_vf8_02': VehicleDetailSeedDto(
      id: 'veh_hcmc_vf8_02',
      vehicleCode: '#DRIVO-VF8',
      displayName: 'VinFast VF 8 Eco (2024)',
      illustrationModel: VehicleIllustrationModelKey.vf6BlueSuv,
      fuelBadgeLabel: '⚡ Xe thuần điện EV',
      dailyDisplayPriceVnd: 1050000,
      serverQuotedInsuranceDailyVnd: null,
      serverQuotedServiceFeeWaived: false,
      deliveryLineLabel: 'Giao xe tận nơi (TP. Thủ Đức)',
      deliveryFeeVnd: 0,
      deliveryValueSuffix: '(Miễn phí)',
      rating: 4.9,
      tripCount: 118,
      responseLabel: 'Phản hồi nhanh',
      transmission: VehicleTransmission.at,
      fuelType: VehicleFuelType.ev,
      segment: VehicleSegmentType.standard,
      seats: 5,
      maskedLicensePlate: '51K-804.**',
      techSubline: 'Pin: 87.7 kWh • Sạc nhanh 31 phút • Biển số: 51K-804.**',
      specs: <VehicleSpecItem>[
        VehicleSpecItem(id: 'trans', label: 'Số tự động'),
        VehicleSpecItem(id: 'seats', label: '5 chỗ ngồi'),
        VehicleSpecItem(id: 'engine', label: 'Động cơ Điện EV'),
        VehicleSpecItem(id: 'range', label: 'Tầm hoạt động: 420 km'),
      ],
      amenities: _vf6Amenities,
      owner: _ownerNamAnh,
      pickupAreaAddress: 'An Khánh, TP. Thủ Đức, TP.HCM',
      pickupPrivacyHint:
          'Hỗ trợ giao xe tận nơi • Vị trí chi tiết mở sau khi đặt giữ chỗ',
      supportsZeroDeposit: true,
      instantBookEnabled: true,
      deliveryAvailable: true,
      calendarHealthScore: 91.5,
      latitude: 10.8045,
      longitude: 106.7336,
      batteryCapacityKwh: 87.7,
      evRangeKm: 420,
      evChargingPort: 'CCS2_DC_AC',
    ),
    'veh_hcmc_accent_mt_03': VehicleDetailSeedDto(
      id: 'veh_hcmc_accent_mt_03',
      vehicleCode: '#DRIVO-ACMT',
      displayName: 'Hyundai Accent MT (2023)',
      illustrationModel: VehicleIllustrationModelKey.cx5WhiteCrossover,
      fuelBadgeLabel: '⛽ Động cơ Xăng · Số sàn',
      dailyDisplayPriceVnd: 680000,
      serverQuotedInsuranceDailyVnd: null,
      serverQuotedServiceFeeWaived: false,
      deliveryLineLabel: 'Nhận xe trực tiếp (Quận Tân Bình)',
      deliveryFeeVnd: 0,
      deliveryValueSuffix: '(Tại điểm hẹn)',
      rating: 4.7,
      tripCount: 95,
      responseLabel: 'Phản hồi nhanh',
      transmission: VehicleTransmission.mt,
      fuelType: VehicleFuelType.gasoline,
      segment: VehicleSegmentType.standard,
      seats: 5,
      maskedLicensePlate: '51G-609.**',
      techSubline:
          'Hộp số sàn 6 cấp (MT) • Tiêu hao 5.6L/100km • Biển số: 51G-609.**',
      specs: <VehicleSpecItem>[
        VehicleSpecItem(id: 'trans', label: 'Số sàn (MT)'),
        VehicleSpecItem(id: 'seats', label: '5 chỗ ngồi'),
        VehicleSpecItem(id: 'engine', label: 'Động cơ Xăng'),
        VehicleSpecItem(id: 'license', label: 'GPLX B/B2 số sàn'),
      ],
      amenities: _iceAmenities,
      owner: _ownerDucThinh,
      pickupAreaAddress: 'Phường 2, Quận Tân Bình, TP.HCM',
      pickupPrivacyHint:
          'Nhận trực tiếp tại bãi xe • Vị trí chi tiết mở sau khi đặt giữ chỗ',
      supportsZeroDeposit: false,
      instantBookEnabled: false,
      deliveryAvailable: false,
      calendarHealthScore: 76.0,
      latitude: 10.8015,
      longitude: 106.6526,
    ),
    'veh_hcmc_carnival_lux_04': VehicleDetailSeedDto(
      id: 'veh_hcmc_carnival_lux_04',
      vehicleCode: '#DRIVO-CNV',
      displayName: 'Kia Carnival Signature (2024)',
      illustrationModel: VehicleIllustrationModelKey.cx5WhiteCrossover,
      fuelBadgeLabel: '⛽ Động cơ Dầu · Cao cấp',
      dailyDisplayPriceVnd: 1550000,
      serverQuotedInsuranceDailyVnd: null,
      serverQuotedServiceFeeWaived: false,
      deliveryLineLabel: 'Giao xe tận nơi (Quận 1, <2km)',
      deliveryFeeVnd: 0,
      deliveryValueSuffix: '(Miễn phí)',
      rating: 4.9,
      tripCount: 64,
      responseLabel: 'Phản hồi nhanh',
      transmission: VehicleTransmission.at,
      fuelType: VehicleFuelType.diesel,
      segment: VehicleSegmentType.luxury,
      seats: 7,
      maskedLicensePlate: '51K-552.**',
      techSubline: 'Smartstream 2.2D • Phân khúc Cao cấp • Biển số: 51K-552.**',
      specs: <VehicleSpecItem>[
        VehicleSpecItem(id: 'trans', label: 'Số tự động'),
        VehicleSpecItem(id: 'seats', label: '7 chỗ Thương gia'),
        VehicleSpecItem(id: 'engine', label: 'Động cơ Dầu'),
        VehicleSpecItem(id: 'segment', label: 'Phân khúc Cao cấp'),
      ],
      amenities: _iceAmenities,
      owner: _ownerHoangPhuc,
      pickupAreaAddress: 'Bến Nghé, Quận 1, TP.HCM',
      pickupPrivacyHint:
          'Hỗ trợ giao xe tận nơi • Yêu cầu cọc TGTT theo phân khúc Cao cấp',
      supportsZeroDeposit: false,
      instantBookEnabled: true,
      deliveryAvailable: true,
      calendarHealthScore: 96.0,
      latitude: 10.7757,
      longitude: 106.7004,
    ),
    'veh_han_vf9_06': VehicleDetailSeedDto(
      id: 'veh_han_vf9_06',
      vehicleCode: '#DRIVO-VF9',
      displayName: 'VinFast VF 9 Eco (2024)',
      illustrationModel: VehicleIllustrationModelKey.vf6BlueSuv,
      fuelBadgeLabel: '⚡ Xe thuần điện EV',
      dailyDisplayPriceVnd: 1350000,
      serverQuotedInsuranceDailyVnd: 50000,
      serverQuotedServiceFeeWaived: true,
      deliveryLineLabel: 'Giao xe tận nơi (Hoàn Kiếm, <2km)',
      deliveryFeeVnd: 0,
      deliveryValueSuffix: '(Miễn phí)',
      rating: 4.9,
      tripCount: 52,
      responseLabel: 'Phản hồi nhanh',
      transmission: VehicleTransmission.at,
      fuelType: VehicleFuelType.ev,
      segment: VehicleSegmentType.standard,
      seats: 7,
      maskedLicensePlate: '30K-619.**',
      techSubline: 'Pin: 92.0 kWh • Sạc nhanh 26 phút • Biển số: 30K-619.**',
      specs: <VehicleSpecItem>[
        VehicleSpecItem(id: 'trans', label: 'Số tự động'),
        VehicleSpecItem(id: 'seats', label: '7 chỗ ngồi'),
        VehicleSpecItem(id: 'engine', label: 'Động cơ Điện EV'),
        VehicleSpecItem(id: 'range', label: 'Tầm hoạt động: 438 km'),
      ],
      amenities: _vf6Amenities,
      owner: _ownerNamAnh,
      pickupAreaAddress: 'Tràng Tiền, Quận Hoàn Kiếm, Hà Nội',
      pickupPrivacyHint:
          'Hỗ trợ giao xe tận nơi • Vị trí chi tiết mở sau khi đặt giữ chỗ',
      supportsZeroDeposit: true,
      instantBookEnabled: true,
      deliveryAvailable: true,
      calendarHealthScore: 95.0,
      cityCode: 'HAN',
      latitude: 21.0285,
      longitude: 105.8542,
      batteryCapacityKwh: 92.0,
      evRangeKm: 438,
      evChargingPort: 'CCS2_DC_AC',
    ),
    'veh_dad_vf6_07': VehicleDetailSeedDto(
      id: 'veh_dad_vf6_07',
      vehicleCode: '#DRIVO-VF6D',
      displayName: 'VinFast VF 6 Plus (2024)',
      illustrationModel: VehicleIllustrationModelKey.vf6BlueSuv,
      fuelBadgeLabel: '⚡ Xe thuần điện EV',
      dailyDisplayPriceVnd: 690000,
      serverQuotedInsuranceDailyVnd: 50000,
      serverQuotedServiceFeeWaived: true,
      deliveryLineLabel: 'Giao xe tận nơi (Hải Châu, <2km)',
      deliveryFeeVnd: 0,
      deliveryValueSuffix: '(Miễn phí)',
      rating: 4.9,
      tripCount: 47,
      responseLabel: 'Phản hồi nhanh',
      transmission: VehicleTransmission.at,
      fuelType: VehicleFuelType.ev,
      segment: VehicleSegmentType.standard,
      seats: 5,
      maskedLicensePlate: '43A-782.**',
      techSubline: 'Pin: 59.6 kWh • Sạc nhanh 24 phút • Biển số: 43A-782.**',
      specs: <VehicleSpecItem>[
        VehicleSpecItem(id: 'trans', label: 'Số tự động'),
        VehicleSpecItem(id: 'seats', label: '5 chỗ ngồi'),
        VehicleSpecItem(id: 'engine', label: 'Động cơ Điện EV'),
        VehicleSpecItem(id: 'range', label: 'Tầm hoạt động: 399 km'),
      ],
      amenities: _vf6Amenities,
      owner: _ownerMinhQuan,
      pickupAreaAddress: 'Bạch Đằng, Quận Hải Châu, Đà Nẵng',
      pickupPrivacyHint:
          'Hỗ trợ giao xe tận nơi • Vị trí chi tiết mở sau khi đặt giữ chỗ',
      supportsZeroDeposit: true,
      instantBookEnabled: true,
      deliveryAvailable: true,
      calendarHealthScore: 95.0,
      cityCode: 'DAD',
      latitude: 16.0544,
      longitude: 108.2022,
      batteryCapacityKwh: 59.6,
      evRangeKm: 399,
      evChargingPort: 'CCS2_DC_AC',
    ),
  };

  @override
  DiscoveryVehicle? findByIdSync(String vehicleId) =>
      discoveryRepository.findCachedById(vehicleId);

  @override
  Future<Result<DiscoveryVehicle>> loadVehicleById(String vehicleId) async {
    final found = discoveryRepository.findCachedById(vehicleId);
    if (found == null) {
      return const FailureResult<DiscoveryVehicle>(
        ValidationFailure(
          message: 'Không tìm thấy thông tin xe yêu cầu.',
          code: 'VEHICLE_NOT_FOUND',
        ),
      );
    }
    return Success<DiscoveryVehicle>(found);
  }

  @override
  VehicleDetailBundle loadDetailBundleSync({
    required String vehicleId,
    required VehicleDetailQuoteRequestParams configParams,
    required int userEkycTrustScore,
    required bool userZeroDepositUnlocked,
  }) {
    final dto = _resolveDto(vehicleId);
    final detail = dto.toDomainDetail(
      blurRadiusMeters: configParams.p2pBlurRadiusMeters,
    );
    final quote = dto.toPricingQuote(
      configParams: configParams,
      userEkycTrustScore: userEkycTrustScore,
      userZeroDepositUnlocked: userZeroDepositUnlocked,
    );
    final discoveryVehicle = _resolveDiscoveryVehicle(
      vehicleId: vehicleId,
      dto: dto,
      quote: quote,
      blurRadiusMeters: configParams.p2pBlurRadiusMeters,
    );
    return VehicleDetailBundle(
      detail: detail,
      pricingQuote: quote,
      discoveryVehicle: discoveryVehicle,
    );
  }

  @override
  Future<Result<VehicleDetailBundle>> loadDetailBundle({
    required String vehicleId,
    required VehicleDetailQuoteRequestParams configParams,
    required int userEkycTrustScore,
    required bool userZeroDepositUnlocked,
  }) async {
    return Success<VehicleDetailBundle>(
      loadDetailBundleSync(
        vehicleId: vehicleId,
        configParams: configParams,
        userEkycTrustScore: userEkycTrustScore,
        userZeroDepositUnlocked: userZeroDepositUnlocked,
      ),
    );
  }

  VehicleDetailSeedDto _resolveDto(String vehicleId) {
    final exact = _seedCatalog[vehicleId];
    if (exact != null) {
      return exact;
    }

    final normalized = vehicleId.trim().toLowerCase();
    if (normalized.contains('vf3')) {
      return _seedCatalog['veh_hcmc_vf3_02']!;
    }
    if (normalized.contains('cx5')) {
      return _seedCatalog['veh_hcmc_cx5_03']!;
    }
    if (normalized.contains('_mt') || normalized.contains('-mt')) {
      return _seedCatalog['veh_hcmc_accent_mt_03']!;
    }
    if (normalized.contains('xpander')) {
      return _seedCatalog['veh_hcmc_xpander_01']!;
    }
    if (normalized.contains('vf8')) {
      return _seedCatalog['veh_hcmc_vf8_02']!;
    }
    if (normalized.contains('carnival') || normalized.contains('lux')) {
      return _seedCatalog['veh_hcmc_carnival_lux_04']!;
    }

    return _seedCatalog['veh_hcmc_vf6_01']!;
  }

  DiscoveryVehicle _resolveDiscoveryVehicle({
    required String vehicleId,
    required VehicleDetailSeedDto dto,
    required PricingQuote quote,
    required int blurRadiusMeters,
  }) {
    final cached = discoveryRepository.findCachedById(vehicleId);
    if (cached != null && cached.id == vehicleId) {
      return cached;
    }
    return DiscoveryVehicle(
      id: vehicleId,
      title: dto.displayName,
      district: dto.pickupAreaAddress,
      cityCode: dto.cityCode,
      latitude: dto.latitude,
      longitude: dto.longitude,
      isP2pBlurred: true,
      blurRadiusMeters: blurRadiusMeters > 0 ? blurRadiusMeters : 500,
      transmission: dto.transmission,
      fuelType: dto.fuelType,
      seats: dto.seats,
      segment: dto.segment,
      batteryCapacityKwh: dto.batteryCapacityKwh,
      evRangeKm: dto.evRangeKm,
      evChargingPort: dto.evChargingPort,
      dailyBaseRateVnd: dto.dailyDisplayPriceVnd,
      dailyAllInVnd: (quote.totalAmount.amount / quote.rentalDays).round(),
      standardTripTotalVnd: quote.totalAmount.amount,
      standardTripDays: quote.rentalDays,
      instantBookEnabled: dto.instantBookEnabled,
      calendarHealthScore: dto.calendarHealthScore,
      deliveryAvailable: dto.deliveryAvailable,
      ownerZeroDepositOptIn: dto.supportsZeroDeposit,
    );
  }
}

final vehicleDetailRepositoryProvider = Provider<VehicleDetailRepository>((
  ref,
) {
  return VehicleDetailRepositoryImpl(
    discoveryRepository: ref.watch(discoveryRepositoryProvider),
  );
});
