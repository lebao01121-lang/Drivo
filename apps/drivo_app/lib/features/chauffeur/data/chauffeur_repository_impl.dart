import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import '../domain/chauffeur_entities.dart';
import '../domain/chauffeur_repository.dart';

/// Đọc tham số động cho WS 3 (Chauffeur biển vàng / Empty-Leg / RFQ) từ `SystemConfig`.
final class ChauffeurPolicyMapper {
  const ChauffeurPolicyMapper();

  static const String _sandboxFallbackJson = '''
{
  "version": "chauffeur-v20-fallback",
  "updatedAt": "2026-12-13T00:00:00.000Z",
  "configs": {
    "chauffeur.max_continuous_driving_hours": 4,
    "chauffeur.max_daily_driving_hours": 10,
    "chauffeur.min_car_seats": 4,
    "chauffeur.max_car_seats": 45,
    "rfq.default_bid_ttl_minutes": 180,
    "chauffeur.platform_service_fee_rate": 0.12,
    "empty_leg.match_mode": "MANUAL_CONCIERGE_PILOT"
  }
}
''';

  static final PublicSystemConfigResponseDto _fallbackDto =
      PublicSystemConfigResponseDto.fromJson(
        jsonDecode(_sandboxFallbackJson) as Map<String, Object?>,
      );

  ChauffeurPolicyConfig fromSystemConfig(SystemConfigState state) {
    final dto = state.dto;
    int readInt(List<String> keys) =>
        dto.readInt(keys) ?? _fallbackDto.readInt(keys) ?? 0;
    double readDouble(List<String> keys) =>
        dto.readDouble(keys) ?? _fallbackDto.readDouble(keys) ?? 0;
    String readString(List<String> keys) {
      for (final key in keys) {
        final raw = dto.configs[key] ?? _fallbackDto.configs[key];
        if (raw is String && raw.trim().isNotEmpty) {
          return raw.trim();
        }
      }
      return 'MANUAL_CONCIERGE_PILOT';
    }

    final continuousMinutes = state.chauffeurMaxContinuousDrivingMinutes > 0
        ? state.chauffeurMaxContinuousDrivingMinutes
        : (readInt(const <String>[
                'chauffeur.max_continuous_driving_hours',
                'transport.max_continuous_driving_hours',
              ]) *
              60);
    final dailyMinutes = state.chauffeurMaxDailyDrivingMinutes > 0
        ? state.chauffeurMaxDailyDrivingMinutes
        : (readInt(const <String>[
                'chauffeur.max_daily_driving_hours',
                'transport.max_daily_driving_hours',
              ]) *
              60);

    return ChauffeurPolicyConfig(
      maxContinuousDrivingHours: continuousMinutes ~/ 60,
      maxDailyDrivingHours: dailyMinutes ~/ 60,
      minCarSeats: readInt(const <String>['chauffeur.min_car_seats']),
      maxCarSeats: readInt(const <String>['chauffeur.max_car_seats']),
      rfqDefaultBidTtlMinutes: readInt(const <String>[
        'rfq.default_bid_ttl_minutes',
        'chauffeur.rfq_bid_ttl_minutes',
      ]),
      platformServiceFeeRate: readDouble(const <String>[
        'chauffeur.platform_service_fee_rate',
      ]),
      supportedCityCodes: const <String>['SGN', 'HAN', 'DAD', 'CXR', 'PQC'],
      defaultEmptyLegMatchMode: EmptyLegMatchMode.fromApiValue(
        readString(const <String>[
          'empty_leg.match_mode',
          'chauffeur.empty_leg_match_mode',
        ]),
      ),
    );
  }
}

/// Kho dữ liệu dịch vụ Có tài xế biển vàng NĐ 158/2024, Empty-Leg 5 tỉnh & RFQ.
final class ChauffeurRepositoryImpl implements ChauffeurRepository {
  ChauffeurRepositoryImpl({
    required this.apiClient,
    required this.policyReader,
    required this.isBackendLive,
  }) {
    _seedInitialData();
  }

  final DrivoApiClient apiClient;
  final ChauffeurPolicyConfig Function() policyReader;
  final bool Function() isBackendLive;

  final List<ChauffeurOffering> _offerings = <ChauffeurOffering>[];
  final List<ChauffeurBooking> _bookings = <ChauffeurBooking>[];
  final List<EmptyLegDeal> _emptyLegDeals = <EmptyLegDeal>[];
  final List<RfqRequest> _rfqRequests = <RfqRequest>[];
  final List<DriverDispatchOrder> _dispatchOrders = <DriverDispatchOrder>[];

  void _seedInitialData() {
    final now = DateTime.now().toUtc();
    final futureLong = now.add(const Duration(days: 300));
    final futureMed = now.add(const Duration(days: 180));

    final sgnEnterprise = TransportEnterprise(
      id: 'ent-sgn-001',
      companyName: 'Công ty TNHH Vận tải Hành khách Sài Gòn Xanh',
      gpkdNumber: 'GPKD-VT-79-2025-0881',
      gpkdExpiryUtc: futureLong,
      taxCode: '0316889912',
      verified: true,
    );
    final hanEnterprise = TransportEnterprise(
      id: 'ent-han-002',
      companyName: 'Hợp tác xã Vận tải Hợp đồng Thăng Long',
      gpkdNumber: 'GPKD-VT-01-2025-0422',
      gpkdExpiryUtc: futureLong,
      taxCode: '0109445511',
      verified: true,
    );
    final dadEnterprise = TransportEnterprise(
      id: 'ent-dad-003',
      companyName: 'Công ty CP Du lịch & Vận tải Miền Trung Biển Vàng',
      gpkdNumber: 'GPKD-VT-43-2025-0190',
      gpkdExpiryUtc: futureLong,
      taxCode: '0402113344',
      verified: true,
    );

    final vSgnCarnival = YellowPlateVehicle(
      id: 'yp-veh-sgn-01',
      enterprise: sgnEnterprise,
      vehicleTitle: 'Kia Carnival Signature 7 chỗ (Biển vàng)',
      seatClass: 7,
      licensePlate: '51B-238.91',
      plateColor: TransportPlateColor.yellow,
      contractBadgeCode: 'PH-HD-79-8821',
      contractBadgeExpiryUtc: futureMed,
      commercialInspectionExpiryUtc: futureMed,
      passengerInsuranceExpiryUtc: futureMed,
      cityCode: 'SGN',
      allInTripRate: const Money.vnd(2450000),
      kmIncluded: 120,
      overtimeHourlyRate: const Money.vnd(180000),
    );

    final vSgnSolati = YellowPlateVehicle(
      id: 'yp-veh-sgn-02',
      enterprise: sgnEnterprise,
      vehicleTitle: 'Hyundai Solati Limousine 16 chỗ (Biển vàng)',
      seatClass: 16,
      licensePlate: '51B-409.12',
      plateColor: TransportPlateColor.yellow,
      contractBadgeCode: 'PH-HD-79-9104',
      contractBadgeExpiryUtc: futureMed,
      commercialInspectionExpiryUtc: futureMed,
      passengerInsuranceExpiryUtc: futureMed,
      cityCode: 'SGN',
      allInTripRate: const Money.vnd(3200000),
      kmIncluded: 150,
      overtimeHourlyRate: const Money.vnd(220000),
    );

    final vHanCamry = YellowPlateVehicle(
      id: 'yp-veh-han-01',
      enterprise: hanEnterprise,
      vehicleTitle: 'Toyota Camry 2.5Q 5 chỗ (Biển vàng)',
      seatClass: 5,
      licensePlate: '29B-604.18',
      plateColor: TransportPlateColor.yellow,
      contractBadgeCode: 'PH-HD-01-4410',
      contractBadgeExpiryUtc: futureMed,
      commercialInspectionExpiryUtc: futureMed,
      passengerInsuranceExpiryUtc: futureMed,
      cityCode: 'HAN',
      allInTripRate: const Money.vnd(2150000),
      kmIncluded: 100,
      overtimeHourlyRate: const Money.vnd(160000),
    );

    final vDadTransit = YellowPlateVehicle(
      id: 'yp-veh-dad-01',
      enterprise: dadEnterprise,
      vehicleTitle: 'Ford Transit Luxury 16 chỗ (Biển vàng)',
      seatClass: 16,
      licensePlate: '43B-112.68',
      plateColor: TransportPlateColor.yellow,
      contractBadgeCode: 'PH-HD-43-3321',
      contractBadgeExpiryUtc: futureMed,
      commercialInspectionExpiryUtc: futureMed,
      passengerInsuranceExpiryUtc: futureMed,
      cityCode: 'DAD',
      allInTripRate: const Money.vnd(2300000),
      kmIncluded: 140,
      overtimeHourlyRate: const Money.vnd(170000),
    );

    final vCxrFortuner = YellowPlateVehicle(
      id: 'yp-veh-cxr-01',
      enterprise: dadEnterprise,
      vehicleTitle: 'Toyota Fortuner Legender 7 chỗ (Biển vàng)',
      seatClass: 7,
      licensePlate: '79B-045.82',
      plateColor: TransportPlateColor.yellow,
      contractBadgeCode: 'PH-HD-79-5502',
      contractBadgeExpiryUtc: futureMed,
      commercialInspectionExpiryUtc: futureMed,
      passengerInsuranceExpiryUtc: futureMed,
      cityCode: 'CXR',
      allInTripRate: const Money.vnd(1950000),
      kmIncluded: 110,
      overtimeHourlyRate: const Money.vnd(150000),
    );

    final vPqcXpander = YellowPlateVehicle(
      id: 'yp-veh-pqc-01',
      enterprise: sgnEnterprise,
      vehicleTitle: 'VinFast VF 9 Eco 7 chỗ (Biển vàng Phú Quốc)',
      seatClass: 7,
      licensePlate: '68B-019.44',
      plateColor: TransportPlateColor.yellow,
      contractBadgeCode: 'PH-HD-68-1182',
      contractBadgeExpiryUtc: futureMed,
      commercialInspectionExpiryUtc: futureMed,
      passengerInsuranceExpiryUtc: futureMed,
      cityCode: 'PQC',
      allInTripRate: const Money.vnd(2100000),
      kmIncluded: 100,
      overtimeHourlyRate: const Money.vnd(150000),
    );

    final driverSafe1 = ChauffeurDriverProfile(
      id: 'drv-yp-01',
      fullName: 'Nguyễn Thành Công',
      licenseClass: 'D',
      maskedPhone: '090***4418',
      rating: 4.94,
      completedTrips: 412,
      continuousDrivingMinutes: 95,
      dailyDrivingMinutes: 260,
      lastRestEndedAtUtc: now.subtract(const Duration(minutes: 95)),
    );

    final driverSafe2 = ChauffeurDriverProfile(
      id: 'drv-yp-02',
      fullName: 'Trần Hữu Phước',
      licenseClass: 'D',
      maskedPhone: '091***8832',
      rating: 4.91,
      completedTrips: 298,
      continuousDrivingMinutes: 60,
      dailyDrivingMinutes: 195,
      lastRestEndedAtUtc: now.subtract(const Duration(minutes: 60)),
    );

    final driverSafe3 = ChauffeurDriverProfile(
      id: 'drv-yp-03',
      fullName: 'Lê Quốc Khánh',
      licenseClass: 'B2',
      maskedPhone: '098***1129',
      rating: 4.89,
      completedTrips: 224,
      continuousDrivingMinutes: 45,
      dailyDrivingMinutes: 150,
      lastRestEndedAtUtc: now.subtract(const Duration(minutes: 45)),
    );

    final driverOver4h = ChauffeurDriverProfile(
      id: 'drv-yp-04-limit',
      fullName: 'Phạm Văn Bình (Cần nghỉ giải lao)',
      licenseClass: 'D',
      maskedPhone: '093***7701',
      rating: 4.85,
      completedTrips: 510,
      continuousDrivingMinutes: 235,
      dailyDrivingMinutes: 510,
      lastRestEndedAtUtc: now.subtract(const Duration(minutes: 235)),
    );

    _offerings.addAll(<ChauffeurOffering>[
      ChauffeurOffering(
        id: 'chf-off-01',
        vehicle: vSgnCarnival,
        driver: driverSafe1,
        estimatedDurationMinutes: 120,
        serviceBadgeVi: 'NĐ 158/2024 · Có tài xế biển vàng',
        serviceBadgeEn: 'Decree 158/2024 · Yellow-Plate Chauffeur',
      ),
      ChauffeurOffering(
        id: 'chf-off-02',
        vehicle: vHanCamry,
        driver: driverSafe3,
        estimatedDurationMinutes: 90,
        serviceBadgeVi: 'Đưa đón Doanh nhân · Biển vàng',
        serviceBadgeEn: 'Executive Transfer · Yellow Plate',
      ),
      ChauffeurOffering(
        id: 'chf-off-03',
        vehicle: vDadTransit,
        driver: driverSafe2,
        estimatedDurationMinutes: 110,
        serviceBadgeVi: 'Đoàn 16 chỗ · Biển vàng Đà Nẵng',
        serviceBadgeEn: '16-Seat Group · Da Nang Yellow Plate',
      ),
    ]);

    _emptyLegDeals.addAll(<EmptyLegDeal>[
      EmptyLegDeal(
        id: 'el-sgn-vungtau-01',
        vehicle: vSgnCarnival,
        driver: driverSafe1,
        originCityCode: 'SGN',
        originCityLabelVi: 'Vũng Tàu → TP.HCM (SGN)',
        originCityLabelEn: 'Vung Tau → Ho Chi Minh City (SGN)',
        destinationCityCode: 'SGN',
        destinationCityLabelVi: 'Quận 1 / Sân bay Tân Sơn Nhất',
        destinationCityLabelEn: 'District 1 / Tan Son Nhat Airport',
        departureWindowStartUtc: now.add(const Duration(hours: 3)),
        departureWindowEndUtc: now.add(const Duration(hours: 5)),
        outboundStandardFare: const Money.vnd(2600000),
        emptyLegCharterFare: const Money.vnd(1350000),
        matchMode: EmptyLegMatchMode.manualConciergePilot,
        opsApproved: true,
      ),
      EmptyLegDeal(
        id: 'el-han-halong-02',
        vehicle: vHanCamry,
        driver: driverSafe3,
        originCityCode: 'HAN',
        originCityLabelVi: 'Hạ Long → Hà Nội (HAN)',
        originCityLabelEn: 'Ha Long → Hanoi (HAN)',
        destinationCityCode: 'HAN',
        destinationCityLabelVi: 'Cầu Giấy / Sân bay Nội Bài',
        destinationCityLabelEn: 'Cau Giay / Noi Bai Airport',
        departureWindowStartUtc: now.add(const Duration(hours: 4)),
        departureWindowEndUtc: now.add(const Duration(hours: 6)),
        outboundStandardFare: const Money.vnd(2900000),
        emptyLegCharterFare: const Money.vnd(1550000),
        matchMode: EmptyLegMatchMode.autoMatch,
        opsApproved: true,
      ),
      EmptyLegDeal(
        id: 'el-dad-hue-03',
        vehicle: vDadTransit,
        driver: driverSafe2,
        originCityCode: 'DAD',
        originCityLabelVi: 'Huế → Đà Nẵng (DAD)',
        originCityLabelEn: 'Hue → Da Nang (DAD)',
        destinationCityCode: 'DAD',
        destinationCityLabelVi: 'Hải Châu / Sân bay Đà Nẵng',
        destinationCityLabelEn: 'Hai Chau / Da Nang Airport',
        departureWindowStartUtc: now.add(const Duration(hours: 5)),
        departureWindowEndUtc: now.add(const Duration(hours: 7)),
        outboundStandardFare: const Money.vnd(2400000),
        emptyLegCharterFare: const Money.vnd(1250000),
        matchMode: EmptyLegMatchMode.autoMatch,
        opsApproved: true,
      ),
      EmptyLegDeal(
        id: 'el-cxr-dalat-04',
        vehicle: vCxrFortuner,
        driver: driverSafe2,
        originCityCode: 'CXR',
        originCityLabelVi: 'Đà Lạt → Nha Trang (CXR)',
        originCityLabelEn: 'Da Lat → Nha Trang (CXR)',
        destinationCityCode: 'CXR',
        destinationCityLabelVi: 'Trung tâm Nha Trang / Cam Ranh',
        destinationCityLabelEn: 'Nha Trang Center / Cam Ranh',
        departureWindowStartUtc: now.add(const Duration(hours: 6)),
        departureWindowEndUtc: now.add(const Duration(hours: 8)),
        outboundStandardFare: const Money.vnd(2700000),
        emptyLegCharterFare: const Money.vnd(1400000),
        matchMode: EmptyLegMatchMode.manualConciergePilot,
        opsApproved: true,
      ),
      EmptyLegDeal(
        id: 'el-pqc-north-05',
        vehicle: vPqcXpander,
        driver: driverSafe1,
        originCityCode: 'PQC',
        originCityLabelVi: 'Bắc Đảo → Sân bay Phú Quốc (PQC)',
        originCityLabelEn: 'North Island → Phu Quoc Airport (PQC)',
        destinationCityCode: 'PQC',
        destinationCityLabelVi: 'Dương Đông / Cảng Hàng không PQC',
        destinationCityLabelEn: 'Duong Dong / Phu Quoc Airport',
        departureWindowStartUtc: now.add(const Duration(hours: 2)),
        departureWindowEndUtc: now.add(const Duration(hours: 4)),
        outboundStandardFare: const Money.vnd(1500000),
        emptyLegCharterFare: const Money.vnd(820000),
        matchMode: EmptyLegMatchMode.autoMatch,
        opsApproved: true,
      ),
    ]);

    final ttlMinutes = policyReader().rfqDefaultBidTtlMinutes;
    _rfqRequests.add(
      RfqRequest(
        id: 'rfq-2026-001',
        eventType: RfqEventType.wedding,
        title: 'Đoàn xe rước dâu & đưa đón gia đình Quận 1 – Thủ Đức',
        cityCode: 'SGN',
        stops: const <String>[
          'Nhà trai · 128 Nguyễn Huệ, Q.1',
          'Nhà gái · Khu đô thị Sala, Thủ Đức',
          'Trung tâm tiệc cưới Gem Center, Q.1',
        ],
        eventStartAtUtc: now.add(const Duration(days: 5, hours: 1)),
        eventEndAtUtc: now.add(const Duration(days: 5, hours: 9)),
        passengerCount: 12,
        requestedSeatClass: 16,
        notes: 'Yêu cầu xe biển vàng đời mới, tài xế mặc sơ mi lịch sự.',
        status: RfqStatus.openForBids,
        createdAtUtc: now.subtract(const Duration(hours: 1)),
        bids: <RfqBid>[
          RfqBid(
            id: 'bid-sgn-01',
            rfqId: 'rfq-2026-001',
            vehicle: vSgnSolati,
            driver: driverSafe1,
            allInQuote: const Money.vnd(4200000),
            inclusionsSummaryVi: 'Trọn gói All-in 8h · Gồm xăng, cầu đường, bến bãi, bảo hiểm hành khách & xuất hóa đơn VAT.',
            inclusionsSummaryEn: '8h All-in quote · Fuel, tolls, parking, passenger insurance & VAT invoice included.',
            expiresAtUtc: now.add(Duration(minutes: ttlMinutes)),
          ),
          RfqBid(
            id: 'bid-sgn-02',
            rfqId: 'rfq-2026-001',
            vehicle: vDadTransit,
            driver: driverSafe2,
            allInQuote: const Money.vnd(3950000),
            inclusionsSummaryVi: 'Trọn gói All-in 8h · Biển vàng đủ phù hiệu hợp đồng, nước suối & khăn lạnh cho đoàn.',
            inclusionsSummaryEn: '8h All-in quote · Yellow-plate badge compliant, bottled water & amenities included.',
            expiresAtUtc: now.add(Duration(minutes: ttlMinutes - 20)),
          ),
        ],
      ),
    );

    _dispatchOrders.addAll(<DriverDispatchOrder>[
      DriverDispatchOrder(
        dispatchId: 'dsp-2026-101',
        bookingId: 'bk-chf-9001',
        bookingCode: 'CHF-2026-9001',
        serviceLabelVi: 'Chauffeur Biển vàng · Đưa đón Sân bay',
        serviceLabelEn: 'Yellow-Plate Chauffeur · Airport Transfer',
        pickupAddress: 'Ga Quốc tế Tân Sơn Nhất, TP.HCM',
        dropoffAddress: 'Landmark 81, Bình Thạnh, TP.HCM',
        pickupAtUtc: now.add(const Duration(minutes: 45)),
        estimatedTripMinutes: 55,
        passengerCount: 4,
        vehicle: vSgnCarnival,
        driver: driverSafe1,
        status: DriverDispatchStatus.assigned,
      ),
      DriverDispatchOrder(
        dispatchId: 'dsp-2026-102',
        bookingId: 'bk-el-9002',
        bookingCode: 'EL-2026-9002',
        serviceLabelVi: 'Empty-Leg Nguyên xe · Vũng Tàu → SGN',
        serviceLabelEn: 'Whole-Vehicle Empty-Leg · Vung Tau → SGN',
        pickupAddress: 'Bãi Sau, TP. Vũng Tàu',
        dropoffAddress: 'Quận 1, TP.HCM',
        pickupAtUtc: now.add(const Duration(hours: 2)),
        estimatedTripMinutes: 120,
        passengerCount: 5,
        vehicle: vSgnSolati,
        driver: driverOver4h,
        status: DriverDispatchStatus.assigned,
      ),
    ]);
  }

  @override
  Future<Result<List<ChauffeurOffering>>> fetchChauffeurOfferings({
    String? cityCode,
  }) async {
    if (isBackendLive()) {
      try {
        await apiClient.dio.get<Object?>(
          '/transport/vehicles',
          queryParameters: <String, Object?>{
            'plateColor': 'YELLOW',
            if (cityCode != null && cityCode.isNotEmpty) 'cityCode': cityCode,
          },
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }
    final filtered = (cityCode == null || cityCode.isEmpty)
        ? _offerings
        : _offerings
              .where((o) => o.vehicle.cityCode == cityCode.toUpperCase())
              .toList(growable: false);
    return Success<List<ChauffeurOffering>>(
      List<ChauffeurOffering>.unmodifiable(filtered),
    );
  }

  @override
  Future<Result<ChauffeurBooking>> createChauffeurBooking({
    required ChauffeurOffering offering,
    required String pickupAddress,
    required String dropoffAddress,
    required DateTime pickupAtUtc,
    required List<PassengerManifestEntry> passengers,
    required ElectronicTransportContract contract,
    required String idempotencyKey,
  }) async {
    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/transport/chauffeur/bookings',
          data: <String, Object?>{
            'vehicleId': offering.vehicle.id,
            'driverId': offering.driver.id,
            'pickupAddress': pickupAddress,
            'dropoffAddress': dropoffAddress,
            'pickupAt': pickupAtUtc.toIso8601String(),
            'passengerManifest': passengers
                .map(
                  (p) => <String, Object?>{
                    'fullName': p.fullName,
                    'idDocumentMasked': p.idDocumentMasked,
                    'phoneMasked': p.phoneMasked,
                    'nationalityIso3': p.nationalityIso3,
                  },
                )
                .toList(growable: false),
            'electronicTransportContractRef': contract.contractCode,
            'paymentChannel': 'TGTT_ESCROW',
          },
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final id = 'bk-chf-${DateTime.now().millisecondsSinceEpoch}';
    final booking = ChauffeurBooking(
      id: id,
      bookingCode: 'CHF-${DateTime.now().year}-${_bookings.length + 101}',
      vehicle: offering.vehicle,
      driver: offering.driver,
      pickupAddress: pickupAddress,
      dropoffAddress: dropoffAddress,
      pickupAtUtc: pickupAtUtc,
      passengers: List<PassengerManifestEntry>.unmodifiable(passengers),
      allInTotal: offering.vehicle.allInTripRate,
      contract: contract,
      status: ChauffeurBookingStatus.dispatched,
    );
    _bookings.insert(0, booking);
    return Success<ChauffeurBooking>(booking);
  }

  @override
  Future<Result<List<EmptyLegDeal>>> fetchEmptyLegDeals({
    String? cityCode,
  }) async {
    if (isBackendLive()) {
      try {
        await apiClient.dio.get<Object?>(
          '/transport/empty-legs',
          queryParameters: <String, Object?>{
            if (cityCode != null && cityCode.isNotEmpty) 'cityCode': cityCode,
          },
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }
    final filtered = (cityCode == null || cityCode.isEmpty)
        ? _emptyLegDeals
        : _emptyLegDeals
              .where(
                (d) =>
                    d.originCityCode == cityCode.toUpperCase() ||
                    d.destinationCityCode == cityCode.toUpperCase(),
              )
              .toList(growable: false);
    return Success<List<EmptyLegDeal>>(
      List<EmptyLegDeal>.unmodifiable(filtered),
    );
  }

  @override
  Future<Result<ChauffeurBooking>> bookEmptyLegCharter({
    required EmptyLegDeal deal,
    required List<PassengerManifestEntry> passengers,
    required ElectronicTransportContract contract,
    required String idempotencyKey,
  }) async {
    final idx = _emptyLegDeals.indexWhere((d) => d.id == deal.id);
    if (idx < 0) {
      return const FailureResult<ChauffeurBooking>(
        ValidationFailure(
          code: 'EMPTY_LEG_NOT_FOUND',
          message: 'Không tìm thấy chuyến Empty-Leg này.',
        ),
      );
    }

    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/transport/empty-legs/${deal.id}/book',
          data: <String, Object?>{
            'bookingMode': EmptyLegBookingMode.wholeVehicleCharterOnly.apiValue,
            'passengerManifest': passengers
                .map(
                  (p) => <String, Object?>{
                    'fullName': p.fullName,
                    'idDocumentMasked': p.idDocumentMasked,
                  },
                )
                .toList(growable: false),
          },
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    _emptyLegDeals[idx] = _emptyLegDeals[idx].copyWith(reserved: true);
    final booking = ChauffeurBooking(
      id: 'bk-el-${DateTime.now().millisecondsSinceEpoch}',
      bookingCode: 'EL-${DateTime.now().year}-${_bookings.length + 201}',
      vehicle: deal.vehicle,
      driver: deal.driver,
      pickupAddress: deal.originCityLabelVi,
      dropoffAddress: deal.destinationCityLabelVi,
      pickupAtUtc: deal.departureWindowStartUtc,
      passengers: List<PassengerManifestEntry>.unmodifiable(passengers),
      allInTotal: deal.emptyLegCharterFare,
      contract: contract,
      status: ChauffeurBookingStatus.dispatched,
    );
    _bookings.insert(0, booking);
    return Success<ChauffeurBooking>(booking);
  }

  @override
  Future<Result<List<RfqRequest>>> fetchRfqRequests() async {
    return Success<List<RfqRequest>>(
      List<RfqRequest>.unmodifiable(_rfqRequests),
    );
  }

  @override
  Future<Result<RfqRequest>> submitRfqRequest({
    required RfqEventType eventType,
    required String title,
    required String cityCode,
    required List<String> stops,
    required DateTime eventStartAtUtc,
    required DateTime eventEndAtUtc,
    required int passengerCount,
    required int requestedSeatClass,
    required String notes,
    required String idempotencyKey,
  }) async {
    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/transport/rfqs',
          data: <String, Object?>{
            'eventType': eventType.apiValue,
            'title': title,
            'cityCode': cityCode,
            'stops': stops,
            'eventStartAt': eventStartAtUtc.toIso8601String(),
            'eventEndAt': eventEndAtUtc.toIso8601String(),
            'passengerCount': passengerCount,
            'requestedSeatClass': requestedSeatClass,
            'notes': notes,
          },
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final now = DateTime.now().toUtc();
    final ttlMinutes = policyReader().rfqDefaultBidTtlMinutes;
    final id = 'rfq-${now.millisecondsSinceEpoch}';
    final sampleOffering = _offerings.first;
    final created = RfqRequest(
      id: id,
      eventType: eventType,
      title: title.trim(),
      cityCode: cityCode.toUpperCase(),
      stops: List<String>.unmodifiable(stops),
      eventStartAtUtc: eventStartAtUtc,
      eventEndAtUtc: eventEndAtUtc,
      passengerCount: passengerCount,
      requestedSeatClass: requestedSeatClass,
      notes: notes.trim(),
      status: RfqStatus.openForBids,
      createdAtUtc: now,
      bids: <RfqBid>[
        RfqBid(
          id: 'bid-auto-$id',
          rfqId: id,
          vehicle: sampleOffering.vehicle,
          driver: sampleOffering.driver,
          allInQuote: Money.vnd(
            sampleOffering.vehicle.allInTripRate.amount +
                (stops.length * 250000),
          ),
          inclusionsSummaryVi:
              'Báo giá All-in đối tác biển vàng (${stops.length} điểm dừng) · Đủ GPKD & bảo hiểm hành khách.',
          inclusionsSummaryEn:
              'All-in yellow-plate partner quote (${stops.length} stops) · Verified GPKD & passenger insurance.',
          expiresAtUtc: now.add(Duration(minutes: ttlMinutes)),
        ),
      ],
    );
    _rfqRequests.insert(0, created);
    return Success<RfqRequest>(created);
  }

  @override
  Future<Result<RfqRequest>> awardRfqBid({
    required String rfqId,
    required String bidId,
    required String idempotencyKey,
  }) async {
    final idx = _rfqRequests.indexWhere((r) => r.id == rfqId);
    if (idx < 0) {
      return const FailureResult<RfqRequest>(
        ValidationFailure(
          code: 'RFQ_NOT_FOUND',
          message: 'Không tìm thấy yêu cầu báo giá RFQ.',
        ),
      );
    }

    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/transport/rfqs/$rfqId/bids/$bidId/select',
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final current = _rfqRequests[idx];
    final nextBids = current.bids
        .map((b) => b.copyWith(selected: b.id == bidId))
        .toList(growable: false);
    final updated = current.copyWith(
      status: RfqStatus.bidAwarded,
      bids: List<RfqBid>.unmodifiable(nextBids),
      awardedBidId: bidId,
      convertedBookingCode: 'RFQ-TGTT-${DateTime.now().year}-${idx + 301}',
    );
    _rfqRequests[idx] = updated;
    return Success<RfqRequest>(updated);
  }

  @override
  Future<Result<List<DriverDispatchOrder>>> fetchDriverDispatchOrders() async {
    return Success<List<DriverDispatchOrder>>(
      List<DriverDispatchOrder>.unmodifiable(_dispatchOrders),
    );
  }

  @override
  Future<Result<DriverDispatchOrder>> transitionDriverDispatch({
    required String dispatchId,
    required DriverDispatchStatus nextStatus,
    required String idempotencyKey,
  }) async {
    final idx = _dispatchOrders.indexWhere((d) => d.dispatchId == dispatchId);
    if (idx < 0) {
      return const FailureResult<DriverDispatchOrder>(
        ValidationFailure(
          code: 'DISPATCH_ORDER_NOT_FOUND',
          message: 'Không tìm thấy lệnh điều phối tài xế.',
        ),
      );
    }

    if (isBackendLive()) {
      final currentForApi = _dispatchOrders[idx];
      try {
        await apiClient.dio.post<Object?>(
          '/transport/chauffeur/bookings/${currentForApi.bookingId}/dispatch-status',
          data: <String, Object?>{
            'dispatchId': dispatchId,
            'status': nextStatus.apiValue,
          },
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final now = DateTime.now().toUtc();
    final current = _dispatchOrders[idx];
    final updatedDriver = nextStatus == DriverDispatchStatus.completed
        ? current.driver.copyWith(
            continuousDrivingMinutes:
                current.driver.continuousDrivingMinutes +
                current.estimatedTripMinutes,
            dailyDrivingMinutes:
                current.driver.dailyDrivingMinutes +
                current.estimatedTripMinutes,
          )
        : current.driver;
    final updated = current.copyWith(
      driver: updatedDriver,
      status: nextStatus,
      acceptedAtUtc: nextStatus == DriverDispatchStatus.accepted
          ? now
          : current.acceptedAtUtc,
      arrivedPickupAtUtc: nextStatus == DriverDispatchStatus.arrivedPickup
          ? now
          : current.arrivedPickupAtUtc,
      tripStartedAtUtc: nextStatus == DriverDispatchStatus.inTrip
          ? now
          : current.tripStartedAtUtc,
      tripCompletedAtUtc: nextStatus == DriverDispatchStatus.completed
          ? now
          : current.tripCompletedAtUtc,
    );
    _dispatchOrders[idx] = updated;
    return Success<DriverDispatchOrder>(updated);
  }
}

final chauffeurPolicyMapperProvider = Provider<ChauffeurPolicyMapper>(
  (ref) => const ChauffeurPolicyMapper(),
);

final chauffeurRepositoryProvider = Provider<ChauffeurRepository>((ref) {
  final apiClient = ref.watch(drivoApiClientProvider);
  final mapper = ref.watch(chauffeurPolicyMapperProvider);
  return ChauffeurRepositoryImpl(
    apiClient: apiClient,
    policyReader: () => mapper.fromSystemConfig(ref.read(systemConfigProvider)),
    isBackendLive: () =>
        ref.read(systemConfigProvider).source == SystemConfigSource.liveBackend,
  );
});
