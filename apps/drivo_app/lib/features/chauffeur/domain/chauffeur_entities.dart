import 'package:drivo_core/drivo_core.dart';

/// Màu biển số phương tiện theo NĐ 158/2024/NĐ-CP:
/// Dịch vụ có tài xế / Empty-leg / RFQ BẮT BUỘC biển vàng kinh doanh vận tải.
enum TransportPlateColor {
  yellow('YELLOW', 'Biển vàng KDVT', 'Yellow Commercial Plate'),
  white('WHITE', 'Biển trắng cá nhân', 'White Private Plate');

  const TransportPlateColor(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;

  bool get isCommercialYellow => this == TransportPlateColor.yellow;

  static TransportPlateColor fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    return normalized == 'YELLOW'
        ? TransportPlateColor.yellow
        : TransportPlateColor.white;
  }
}

/// Chế độ đặt chuyến Empty-leg: CHỈ cho thuê trọn gói nguyên xe, nghiêm cấm bán ghế lẻ / đi ghép.
enum EmptyLegBookingMode {
  wholeVehicleCharterOnly(
    'WHOLE_VEHICLE_CHARTER_ONLY',
    'Thuê nguyên xe trọn chuyến (không bán ghế lẻ)',
    'Whole-Vehicle Charter Only (No Single-Seat)',
  ),
  singleSeatPooledForbidden(
    'SINGLE_SEAT_FORBIDDEN',
    'Bán ghế lẻ / đi ghép (BỊ CẤM)',
    'Single-Seat / Pooled (FORBIDDEN)',
  );

  const EmptyLegBookingMode(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;

  bool get isPermitted => this == EmptyLegBookingMode.wholeVehicleCharterOnly;
}

/// Chế độ vận hành ghép chuyến Empty-leg (từ thử nghiệm có Ops duyệt sang tự động).
enum EmptyLegMatchMode {
  manualConciergePilot(
    'MANUAL_CONCIERGE_PILOT',
    'Thử nghiệm Ops Concierge',
    'Manual Concierge Pilot',
  ),
  autoMatch('AUTO_MATCH', 'Tự động ghép chuyến', 'Auto Match');

  const EmptyLegMatchMode(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;

  static EmptyLegMatchMode fromApiValue(String raw) {
    return raw.trim().toUpperCase() == 'AUTO_MATCH'
        ? EmptyLegMatchMode.autoMatch
        : EmptyLegMatchMode.manualConciergePilot;
  }
}

/// Trạng thái đơn đặt xe có tài xế biển vàng.
enum ChauffeurBookingStatus {
  pendingDispatch('PENDING_DISPATCH', 'Chờ điều phối', 'Pending Dispatch'),
  dispatched('DISPATCHED', 'Đã phân công tài xế', 'Driver Dispatched'),
  enRoutePickup('EN_ROUTE_PICKUP', 'Tài xế đang đón', 'En Route to Pickup'),
  inTrip('IN_TRIP', 'Đang trong hành trình', 'In Trip'),
  completed('COMPLETED', 'Hoàn thành chuyến', 'Completed'),
  cancelled('CANCELLED', 'Đã hủy', 'Cancelled');

  const ChauffeurBookingStatus(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Loại yêu cầu báo giá (RFQ) đa điểm / cưới hỏi / sự kiện doanh nghiệp.
enum RfqEventType {
  multiStop('MULTI_STOP', 'Lịch trình đa điểm', 'Multi-Stop Itinerary'),
  wedding('WEDDING', 'Xe hoa & Đưa đón cưới hỏi', 'Wedding Fleet'),
  corporateEvent('CORPORATE_EVENT', 'Sự kiện / Hội nghị', 'Corporate Event'),
  airportGroupTransfer(
    'AIRPORT_GROUP_TRANSFER',
    'Đưa đón đoàn sân bay',
    'Airport Group Transfer',
  );

  const RfqEventType(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Trạng thái yêu cầu báo giá RFQ.
enum RfqStatus {
  openForBids('OPEN_FOR_BIDS', 'Đang nhận báo giá', 'Open for Bids'),
  bidAwarded('BID_AWARDED', 'Đã chốt báo giá → TGTT', 'Bid Awarded → TGTT'),
  expired('EXPIRED', 'Hết hạn báo giá', 'Expired'),
  cancelled('CANCELLED', 'Đã hủy', 'Cancelled');

  const RfqStatus(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Trạng thái lệnh điều xe cho tài xế đối tác biển vàng.
enum DriverDispatchStatus {
  assigned('ASSIGNED', 'Mới điều phối', 'Assigned'),
  accepted('ACCEPTED', 'Đã nhận lệnh', 'Accepted'),
  arrivedPickup('ARRIVED_PICKUP', 'Đã tới điểm đón', 'Arrived at Pickup'),
  inTrip('IN_TRIP', 'Đang chở khách', 'In Trip'),
  completed('COMPLETED', 'Đã hoàn thành', 'Completed');

  const DriverDispatchStatus(this.apiValue, this.labelVi, this.labelEn);

  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Tham số cấu hình động đọc từ `SystemConfig` cho WS 3 (Chauffeur / Empty-Leg / RFQ).
final class ChauffeurPolicyConfig {
  const ChauffeurPolicyConfig({
    required this.maxContinuousDrivingHours,
    required this.maxDailyDrivingHours,
    required this.minCarSeats,
    required this.maxCarSeats,
    required this.rfqDefaultBidTtlMinutes,
    required this.platformServiceFeeRate,
    required this.supportedCityCodes,
    required this.defaultEmptyLegMatchMode,
  });

  final int maxContinuousDrivingHours;
  final int maxDailyDrivingHours;
  final int minCarSeats;
  final int maxCarSeats;
  final int rfqDefaultBidTtlMinutes;
  final double platformServiceFeeRate;
  final List<String> supportedCityCodes;
  final EmptyLegMatchMode defaultEmptyLegMatchMode;

  int get maxContinuousDrivingMinutes => maxContinuousDrivingHours * 60;
  int get maxDailyDrivingMinutes => maxDailyDrivingHours * 60;
}

/// Đơn vị kinh doanh vận tải hành khách hợp đồng có GPKD hợp lệ (NĐ 158/2024).
final class TransportEnterprise {
  const TransportEnterprise({
    required this.id,
    required this.companyName,
    required this.gpkdNumber,
    required this.gpkdExpiryUtc,
    required this.taxCode,
    required this.verified,
  });

  final String id;
  final String companyName;
  final String gpkdNumber;
  final DateTime gpkdExpiryUtc;
  final String taxCode;
  final bool verified;
}

/// Phương tiện kinh doanh vận tải biển vàng đủ phù hiệu & bảo hiểm hành khách.
final class YellowPlateVehicle {
  const YellowPlateVehicle({
    required this.id,
    required this.enterprise,
    required this.vehicleTitle,
    required this.seatClass,
    required this.licensePlate,
    required this.plateColor,
    required this.contractBadgeCode,
    required this.contractBadgeExpiryUtc,
    required this.commercialInspectionExpiryUtc,
    required this.passengerInsuranceExpiryUtc,
    required this.cityCode,
    required this.allInTripRate,
    required this.kmIncluded,
    required this.overtimeHourlyRate,
  });

  final String id;
  final TransportEnterprise enterprise;
  final String vehicleTitle;
  final int seatClass;
  final String licensePlate;
  final TransportPlateColor plateColor;
  final String contractBadgeCode;
  final DateTime contractBadgeExpiryUtc;
  final DateTime commercialInspectionExpiryUtc;
  final DateTime passengerInsuranceExpiryUtc;
  final String cityCode;
  final Money allInTripRate;
  final int kmIncluded;
  final Money overtimeHourlyRate;
}

/// Hồ sơ tài xế chuyên nghiệp theo Luật Trật tự ATGT Đường bộ 2024 (giới hạn 4h liên tục / 10h ngày).
final class ChauffeurDriverProfile {
  const ChauffeurDriverProfile({
    required this.id,
    required this.fullName,
    required this.licenseClass,
    required this.maskedPhone,
    required this.rating,
    required this.completedTrips,
    required this.continuousDrivingMinutes,
    required this.dailyDrivingMinutes,
    required this.lastRestEndedAtUtc,
    this.verifiedProfessionalBadge = true,
  });

  final String id;
  final String fullName;
  final String licenseClass;
  final String maskedPhone;
  final double rating;
  final int completedTrips;
  final int continuousDrivingMinutes;
  final int dailyDrivingMinutes;
  final DateTime lastRestEndedAtUtc;
  final bool verifiedProfessionalBadge;

  ChauffeurDriverProfile copyWith({
    int? continuousDrivingMinutes,
    int? dailyDrivingMinutes,
    DateTime? lastRestEndedAtUtc,
  }) {
    return ChauffeurDriverProfile(
      id: id,
      fullName: fullName,
      licenseClass: licenseClass,
      maskedPhone: maskedPhone,
      rating: rating,
      completedTrips: completedTrips,
      continuousDrivingMinutes:
          continuousDrivingMinutes ?? this.continuousDrivingMinutes,
      dailyDrivingMinutes: dailyDrivingMinutes ?? this.dailyDrivingMinutes,
      lastRestEndedAtUtc: lastRestEndedAtUtc ?? this.lastRestEndedAtUtc,
      verifiedProfessionalBadge: verifiedProfessionalBadge,
    );
  }
}

/// Một hành khách trong Danh sách hành khách bắt buộc của Hợp đồng vận chuyển (NĐ 158/2024).
final class PassengerManifestEntry {
  const PassengerManifestEntry({
    required this.id,
    required this.fullName,
    required this.idDocumentMasked,
    required this.phoneMasked,
    this.isLeadPassenger = false,
    this.nationalityIso3 = 'VNM',
  });

  final String id;
  final String fullName;
  final String idDocumentMasked;
  final String phoneMasked;
  final bool isLeadPassenger;
  final String nationalityIso3;

  PassengerManifestEntry copyWith({
    String? fullName,
    String? idDocumentMasked,
    String? phoneMasked,
    bool? isLeadPassenger,
    String? nationalityIso3,
  }) {
    return PassengerManifestEntry(
      id: id,
      fullName: fullName ?? this.fullName,
      idDocumentMasked: idDocumentMasked ?? this.idDocumentMasked,
      phoneMasked: phoneMasked ?? this.phoneMasked,
      isLeadPassenger: isLeadPassenger ?? this.isLeadPassenger,
      nationalityIso3: nationalityIso3 ?? this.nationalityIso3,
    );
  }
}

/// Hợp đồng vận chuyển hành khách điện tử song ngữ VI/EN theo NĐ 158/2024.
final class ElectronicTransportContract {
  const ElectronicTransportContract({
    required this.contractCode,
    required this.bookingId,
    required this.enterpriseName,
    required this.gpkdNumber,
    required this.licensePlate,
    required this.contractBadgeCode,
    required this.driverName,
    required this.passengerCount,
    required this.routeSummaryVi,
    required this.routeSummaryEn,
    required this.allInTotal,
    required this.clausesVi,
    required this.clausesEn,
    required this.generatedAtUtc,
  });

  final String contractCode;
  final String bookingId;
  final String enterpriseName;
  final String gpkdNumber;
  final String licensePlate;
  final String contractBadgeCode;
  final String driverName;
  final int passengerCount;
  final String routeSummaryVi;
  final String routeSummaryEn;
  final Money allInTotal;
  final List<String> clausesVi;
  final List<String> clausesEn;
  final DateTime generatedAtUtc;
}

/// Gói dịch vụ xe có tài xế biển vàng hiển thị cho khách đặt.
final class ChauffeurOffering {
  const ChauffeurOffering({
    required this.id,
    required this.vehicle,
    required this.driver,
    required this.estimatedDurationMinutes,
    required this.serviceBadgeVi,
    required this.serviceBadgeEn,
  });

  final String id;
  final YellowPlateVehicle vehicle;
  final ChauffeurDriverProfile driver;
  final int estimatedDurationMinutes;
  final String serviceBadgeVi;
  final String serviceBadgeEn;
}

/// Đơn đặt xe có tài xế biển vàng (tách biệt hoàn toàn với tự lái, thanh toán qua TGTT).
final class ChauffeurBooking {
  const ChauffeurBooking({
    required this.id,
    required this.bookingCode,
    required this.vehicle,
    required this.driver,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.pickupAtUtc,
    required this.passengers,
    required this.allInTotal,
    required this.contract,
    required this.status,
    this.paymentChannel = 'TGTT_ESCROW',
  });

  final String id;
  final String bookingCode;
  final YellowPlateVehicle vehicle;
  final ChauffeurDriverProfile driver;
  final String pickupAddress;
  final String dropoffAddress;
  final DateTime pickupAtUtc;
  final List<PassengerManifestEntry> passengers;
  final Money allInTotal;
  final ElectronicTransportContract contract;
  final ChauffeurBookingStatus status;
  final String paymentChannel;
}

/// Chuyến xe rỗng chiều về liên tỉnh (Empty-Leg) — BẮT BUỘC thuê nguyên xe trọn gói.
final class EmptyLegDeal {
  const EmptyLegDeal({
    required this.id,
    required this.vehicle,
    required this.driver,
    required this.originCityCode,
    required this.originCityLabelVi,
    required this.originCityLabelEn,
    required this.destinationCityCode,
    required this.destinationCityLabelVi,
    required this.destinationCityLabelEn,
    required this.departureWindowStartUtc,
    required this.departureWindowEndUtc,
    required this.outboundStandardFare,
    required this.emptyLegCharterFare,
    required this.matchMode,
    required this.opsApproved,
    this.bookingMode = EmptyLegBookingMode.wholeVehicleCharterOnly,
    this.reserved = false,
  });

  final String id;
  final YellowPlateVehicle vehicle;
  final ChauffeurDriverProfile driver;
  final String originCityCode;
  final String originCityLabelVi;
  final String originCityLabelEn;
  final String destinationCityCode;
  final String destinationCityLabelVi;
  final String destinationCityLabelEn;
  final DateTime departureWindowStartUtc;
  final DateTime departureWindowEndUtc;
  final Money outboundStandardFare;
  final Money emptyLegCharterFare;
  final EmptyLegMatchMode matchMode;
  final bool opsApproved;
  final EmptyLegBookingMode bookingMode;
  final bool reserved;

  Money get savingsAmount =>
      outboundStandardFare.amount > emptyLegCharterFare.amount
      ? Money.vnd(outboundStandardFare.amount - emptyLegCharterFare.amount)
      : Money.zero;

  int get discountPercent {
    if (outboundStandardFare.amount <= 0 ||
        emptyLegCharterFare.amount >= outboundStandardFare.amount) {
      return 0;
    }
    return ((outboundStandardFare.amount - emptyLegCharterFare.amount) *
            100 /
            outboundStandardFare.amount)
        .round();
  }

  EmptyLegDeal copyWith({bool? reserved, bool? opsApproved}) {
    return EmptyLegDeal(
      id: id,
      vehicle: vehicle,
      driver: driver,
      originCityCode: originCityCode,
      originCityLabelVi: originCityLabelVi,
      originCityLabelEn: originCityLabelEn,
      destinationCityCode: destinationCityCode,
      destinationCityLabelVi: destinationCityLabelVi,
      destinationCityLabelEn: destinationCityLabelEn,
      departureWindowStartUtc: departureWindowStartUtc,
      departureWindowEndUtc: departureWindowEndUtc,
      outboundStandardFare: outboundStandardFare,
      emptyLegCharterFare: emptyLegCharterFare,
      matchMode: matchMode,
      opsApproved: opsApproved ?? this.opsApproved,
      bookingMode: bookingMode,
      reserved: reserved ?? this.reserved,
    );
  }
}

/// Báo giá trọn gói All-in từ đối tác biển vàng cho yêu cầu RFQ đa điểm / cưới hỏi / sự kiện.
final class RfqBid {
  const RfqBid({
    required this.id,
    required this.rfqId,
    required this.vehicle,
    required this.driver,
    required this.allInQuote,
    required this.inclusionsSummaryVi,
    required this.inclusionsSummaryEn,
    required this.expiresAtUtc,
    this.selected = false,
  });

  final String id;
  final String rfqId;
  final YellowPlateVehicle vehicle;
  final ChauffeurDriverProfile driver;
  final Money allInQuote;
  final String inclusionsSummaryVi;
  final String inclusionsSummaryEn;
  final DateTime expiresAtUtc;
  final bool selected;

  Duration remainingTtl(DateTime nowUtc) {
    final diff = expiresAtUtc.difference(nowUtc);
    return diff.isNegative ? Duration.zero : diff;
  }

  bool isExpiredAt(DateTime nowUtc) => !expiresAtUtc.isAfter(nowUtc);

  RfqBid copyWith({bool? selected}) {
    return RfqBid(
      id: id,
      rfqId: rfqId,
      vehicle: vehicle,
      driver: driver,
      allInQuote: allInQuote,
      inclusionsSummaryVi: inclusionsSummaryVi,
      inclusionsSummaryEn: inclusionsSummaryEn,
      expiresAtUtc: expiresAtUtc,
      selected: selected ?? this.selected,
    );
  }
}

/// Yêu cầu báo giá (RFQ) cho lịch trình đa điểm, đám cưới hoặc sự kiện.
final class RfqRequest {
  const RfqRequest({
    required this.id,
    required this.eventType,
    required this.title,
    required this.cityCode,
    required this.stops,
    required this.eventStartAtUtc,
    required this.eventEndAtUtc,
    required this.passengerCount,
    required this.requestedSeatClass,
    required this.notes,
    required this.status,
    required this.bids,
    required this.createdAtUtc,
    this.awardedBidId,
    this.convertedBookingCode,
  });

  final String id;
  final RfqEventType eventType;
  final String title;
  final String cityCode;
  final List<String> stops;
  final DateTime eventStartAtUtc;
  final DateTime eventEndAtUtc;
  final int passengerCount;
  final int requestedSeatClass;
  final String notes;
  final RfqStatus status;
  final List<RfqBid> bids;
  final DateTime createdAtUtc;
  final String? awardedBidId;
  final String? convertedBookingCode;

  RfqRequest copyWith({
    RfqStatus? status,
    List<RfqBid>? bids,
    String? awardedBidId,
    String? convertedBookingCode,
  }) {
    return RfqRequest(
      id: id,
      eventType: eventType,
      title: title,
      cityCode: cityCode,
      stops: stops,
      eventStartAtUtc: eventStartAtUtc,
      eventEndAtUtc: eventEndAtUtc,
      passengerCount: passengerCount,
      requestedSeatClass: requestedSeatClass,
      notes: notes,
      status: status ?? this.status,
      bids: bids ?? this.bids,
      createdAtUtc: createdAtUtc,
      awardedBidId: awardedBidId ?? this.awardedBidId,
      convertedBookingCode: convertedBookingCode ?? this.convertedBookingCode,
    );
  }
}

/// Lệnh điều phối dành cho tài xế đối tác biển vàng (`/o/driver-dispatch`).
final class DriverDispatchOrder {
  const DriverDispatchOrder({
    required this.dispatchId,
    required this.bookingId,
    required this.bookingCode,
    required this.serviceLabelVi,
    required this.serviceLabelEn,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.pickupAtUtc,
    required this.estimatedTripMinutes,
    required this.passengerCount,
    required this.vehicle,
    required this.driver,
    required this.status,
    this.acceptedAtUtc,
    this.arrivedPickupAtUtc,
    this.tripStartedAtUtc,
    this.tripCompletedAtUtc,
  });

  final String dispatchId;
  final String bookingId;
  final String bookingCode;
  final String serviceLabelVi;
  final String serviceLabelEn;
  final String pickupAddress;
  final String dropoffAddress;
  final DateTime pickupAtUtc;
  final int estimatedTripMinutes;
  final int passengerCount;
  final YellowPlateVehicle vehicle;
  final ChauffeurDriverProfile driver;
  final DriverDispatchStatus status;
  final DateTime? acceptedAtUtc;
  final DateTime? arrivedPickupAtUtc;
  final DateTime? tripStartedAtUtc;
  final DateTime? tripCompletedAtUtc;

  DriverDispatchOrder copyWith({
    ChauffeurDriverProfile? driver,
    DriverDispatchStatus? status,
    DateTime? acceptedAtUtc,
    DateTime? arrivedPickupAtUtc,
    DateTime? tripStartedAtUtc,
    DateTime? tripCompletedAtUtc,
  }) {
    return DriverDispatchOrder(
      dispatchId: dispatchId,
      bookingId: bookingId,
      bookingCode: bookingCode,
      serviceLabelVi: serviceLabelVi,
      serviceLabelEn: serviceLabelEn,
      pickupAddress: pickupAddress,
      dropoffAddress: dropoffAddress,
      pickupAtUtc: pickupAtUtc,
      estimatedTripMinutes: estimatedTripMinutes,
      passengerCount: passengerCount,
      vehicle: vehicle,
      driver: driver ?? this.driver,
      status: status ?? this.status,
      acceptedAtUtc: acceptedAtUtc ?? this.acceptedAtUtc,
      arrivedPickupAtUtc: arrivedPickupAtUtc ?? this.arrivedPickupAtUtc,
      tripStartedAtUtc: tripStartedAtUtc ?? this.tripStartedAtUtc,
      tripCompletedAtUtc: tripCompletedAtUtc ?? this.tripCompletedAtUtc,
    );
  }
}

/// Báo cáo tuân thủ giờ lái xe liên tục (≤ 4h) & trong ngày (≤ 10h).
final class DrivingHoursComplianceReport {
  const DrivingHoursComplianceReport({
    required this.continuousMinutes,
    required this.dailyMinutes,
    required this.maxContinuousMinutes,
    required this.maxDailyMinutes,
    required this.isCompliant,
    this.blockingReasonCode,
    this.blockingReasonVi,
    this.blockingReasonEn,
  });

  final int continuousMinutes;
  final int dailyMinutes;
  final int maxContinuousMinutes;
  final int maxDailyMinutes;
  final bool isCompliant;
  final String? blockingReasonCode;
  final String? blockingReasonVi;
  final String? blockingReasonEn;

  int get remainingContinuousMinutes =>
      (maxContinuousMinutes - continuousMinutes).clamp(0, maxContinuousMinutes);

  int get remainingDailyMinutes =>
      (maxDailyMinutes - dailyMinutes).clamp(0, maxDailyMinutes);
}

/// Kết quả kiểm tra tính pháp lý xe kinh doanh vận tải biển vàng theo NĐ 158/2024.
final class YellowPlateComplianceReport {
  const YellowPlateComplianceReport({
    required this.isCompliant,
    required this.violations,
    this.blockingCode,
  });

  final bool isCompliant;
  final List<String> violations;
  final String? blockingCode;
}
