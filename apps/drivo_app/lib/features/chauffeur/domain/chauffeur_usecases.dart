import 'package:drivo_core/drivo_core.dart';

import 'chauffeur_entities.dart';

/// Kiểm tra điều kiện pháp lý bắt buộc theo NĐ 158/2024 cho xe có tài xế / Empty-Leg / RFQ:
/// - Chỉ ô tô chở khách (`seatClass >= policy.minCarSeats`, nghiêm cấm xe máy).
/// - Biển số màu VÀNG (`YELLOW`) — chặn nghiêm ngặt biển trắng cá nhân.
/// - Đơn vị kinh doanh vận tải có GPKD còn hiệu lực.
/// - Phù hiệu xe hợp đồng, đăng kiểm kinh doanh, bảo hiểm hành khách đều còn hạn.
final class ValidateYellowPlateComplianceUseCase {
  const ValidateYellowPlateComplianceUseCase();

  YellowPlateComplianceReport evaluate({
    required YellowPlateVehicle vehicle,
    required ChauffeurPolicyConfig policy,
    required DateTime nowUtc,
  }) {
    final violations = <String>[];
    String? blockingCode;

    if (vehicle.seatClass < policy.minCarSeats ||
        vehicle.seatClass > policy.maxCarSeats) {
      blockingCode ??= 'NON_CAR_VEHICLE_FORBIDDEN';
      violations.add(
        'Phương tiện ${vehicle.seatClass} chỗ không hợp lệ (chỉ hỗ trợ ô tô ${policy.minCarSeats}–${policy.maxCarSeats} chỗ, nghiêm cấm xe máy).',
      );
    }

    if (!vehicle.plateColor.isCommercialYellow) {
      blockingCode ??= 'YELLOW_PLATE_REQUIRED_ND158';
      violations.add(
        'Xe biển trắng (${vehicle.licensePlate}) không được phép chạy dịch vụ Có tài xế / Empty-Leg / RFQ theo NĐ 158/2024.',
      );
    }

    if (!vehicle.enterprise.verified ||
        vehicle.enterprise.gpkdNumber.trim().isEmpty ||
        !vehicle.enterprise.gpkdExpiryUtc.isAfter(nowUtc)) {
      blockingCode ??= 'TRANSPORT_GPKD_INVALID_OR_EXPIRED';
      violations.add(
        'Đơn vị vận tải "${vehicle.enterprise.companyName}" thiếu GPKD vận tải hợp lệ hoặc đã hết hạn.',
      );
    }

    if (vehicle.contractBadgeCode.trim().isEmpty ||
        !vehicle.contractBadgeExpiryUtc.isAfter(nowUtc)) {
      blockingCode ??= 'CONTRACT_BADGE_EXPIRED';
      violations.add(
        'Phù hiệu xe hợp đồng (${vehicle.contractBadgeCode}) không hợp lệ hoặc đã hết hạn.',
      );
    }

    if (!vehicle.commercialInspectionExpiryUtc.isAfter(nowUtc)) {
      blockingCode ??= 'COMMERCIAL_INSPECTION_EXPIRED';
      violations.add('Đăng kiểm kinh doanh vận tải của xe đã hết hạn.');
    }

    if (!vehicle.passengerInsuranceExpiryUtc.isAfter(nowUtc)) {
      blockingCode ??= 'PASSENGER_INSURANCE_EXPIRED';
      violations.add('Bảo hiểm trách nhiệm hành khách đã hết hạn.');
    }

    return YellowPlateComplianceReport(
      isCompliant: violations.isEmpty,
      violations: List<String>.unmodifiable(violations),
      blockingCode: blockingCode,
    );
  }

  Result<void> call({
    required YellowPlateVehicle vehicle,
    required ChauffeurPolicyConfig policy,
    required DateTime nowUtc,
  }) {
    final report = evaluate(vehicle: vehicle, policy: policy, nowUtc: nowUtc);
    if (!report.isCompliant) {
      return FailureResult<void>(
        ValidationFailure(
          code: report.blockingCode ?? 'YELLOW_PLATE_COMPLIANCE_FAILED',
          message: report.violations.first,
        ),
      );
    }
    return const Success<void>(null);
  }
}

/// Kiểm tra giới hạn thời gian lái xe theo Luật Trật tự, An toàn giao thông đường bộ 2024:
/// - Không quá `maxContinuousDrivingHours` (4 giờ) lái xe liên tục.
/// - Không quá `maxDailyDrivingHours` (10 giờ) lái xe trong ngày.
final class EvaluateDriverHoursComplianceUseCase {
  const EvaluateDriverHoursComplianceUseCase();

  DrivingHoursComplianceReport evaluate({
    required ChauffeurDriverProfile driver,
    required ChauffeurPolicyConfig policy,
    int plannedTripMinutes = 0,
  }) {
    final maxContinuous = policy.maxContinuousDrivingMinutes;
    final maxDaily = policy.maxDailyDrivingMinutes;
    final projectedContinuous =
        driver.continuousDrivingMinutes +
        (plannedTripMinutes > 0 ? plannedTripMinutes : 0);
    final projectedDaily =
        driver.dailyDrivingMinutes +
        (plannedTripMinutes > 0 ? plannedTripMinutes : 0);

    if (driver.continuousDrivingMinutes >= maxContinuous ||
        projectedContinuous > maxContinuous) {
      return DrivingHoursComplianceReport(
        continuousMinutes: driver.continuousDrivingMinutes,
        dailyMinutes: driver.dailyDrivingMinutes,
        maxContinuousMinutes: maxContinuous,
        maxDailyMinutes: maxDaily,
        isCompliant: false,
        blockingReasonCode: 'DRIVER_CONTINUOUS_4H_LIMIT_EXCEEDED',
        blockingReasonVi:
            'Tài xế ${driver.fullName} đã/sẽ vượt giới hạn lái xe liên tục ${policy.maxContinuousDrivingHours} giờ '
            '(${driver.continuousDrivingMinutes}p + ${plannedTripMinutes}p > ${maxContinuous}p). Bắt buộc nghỉ giải lao trước khi nhận chuyến.',
        blockingReasonEn:
            'Driver ${driver.fullName} exceeds the ${policy.maxContinuousDrivingHours}h continuous driving limit '
            '(${driver.continuousDrivingMinutes}m + ${plannedTripMinutes}m > ${maxContinuous}m). Mandatory rest required.',
      );
    }

    if (driver.dailyDrivingMinutes >= maxDaily || projectedDaily > maxDaily) {
      return DrivingHoursComplianceReport(
        continuousMinutes: driver.continuousDrivingMinutes,
        dailyMinutes: driver.dailyDrivingMinutes,
        maxContinuousMinutes: maxContinuous,
        maxDailyMinutes: maxDaily,
        isCompliant: false,
        blockingReasonCode: 'DRIVER_DAILY_10H_LIMIT_EXCEEDED',
        blockingReasonVi:
            'Tài xế ${driver.fullName} đã/sẽ vượt giới hạn lái xe ${policy.maxDailyDrivingHours} giờ/ngày '
            '(${driver.dailyDrivingMinutes}p + ${plannedTripMinutes}p > ${maxDaily}p). Hệ thống chặn điều phối để đảm bảo ATGT.',
        blockingReasonEn:
            'Driver ${driver.fullName} exceeds the ${policy.maxDailyDrivingHours}h daily driving limit '
            '(${driver.dailyDrivingMinutes}m + ${plannedTripMinutes}m > ${maxDaily}m). Dispatch blocked for road safety.',
      );
    }

    return DrivingHoursComplianceReport(
      continuousMinutes: driver.continuousDrivingMinutes,
      dailyMinutes: driver.dailyDrivingMinutes,
      maxContinuousMinutes: maxContinuous,
      maxDailyMinutes: maxDaily,
      isCompliant: true,
    );
  }

  Result<DrivingHoursComplianceReport> call({
    required ChauffeurDriverProfile driver,
    required ChauffeurPolicyConfig policy,
    int plannedTripMinutes = 0,
  }) {
    final report = evaluate(
      driver: driver,
      policy: policy,
      plannedTripMinutes: plannedTripMinutes,
    );
    if (!report.isCompliant) {
      return FailureResult<DrivingHoursComplianceReport>(
        ValidationFailure(
          code: report.blockingReasonCode ?? 'DRIVER_HOURS_EXCEEDED',
          message:
              report.blockingReasonVi ?? 'Tài xế vượt giới hạn giờ lái xe.',
        ),
      );
    }
    return Success<DrivingHoursComplianceReport>(report);
  }
}

/// Kiểm tra Danh sách hành khách bắt buộc kèm Hợp đồng vận chuyển điện tử (NĐ 158/2024).
final class ValidatePassengerManifestUseCase {
  const ValidatePassengerManifestUseCase();

  Result<void> call({
    required List<PassengerManifestEntry> passengers,
    required int vehicleSeatClass,
  }) {
    if (passengers.isEmpty) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'PASSENGER_MANIFEST_REQUIRED',
          message: 'Vui lòng nhập tối thiểu 1 hành khách trong Danh sách hành khách bắt buộc theo NĐ 158/2024.',
        ),
      );
    }

    final maxPassengers = vehicleSeatClass > 1 ? vehicleSeatClass - 1 : 1;
    if (passengers.length > maxPassengers) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'PASSENGER_COUNT_EXCEEDS_CAPACITY',
          message:
              'Số hành khách (${passengers.length}) vượt sức chứa tối đa của xe ($maxPassengers hành khách, không tính tài xế).',
        ),
      );
    }

    for (final p in passengers) {
      if (p.fullName.trim().length < 2) {
        return const FailureResult<void>(
          ValidationFailure(
            code: 'PASSENGER_NAME_INVALID',
            message: 'Họ tên hành khách phải có ít nhất 2 ký tự.',
          ),
        );
      }
      if (p.idDocumentMasked.trim().length < 4) {
        return FailureResult<void>(
          ValidationFailure(
            code: 'PASSENGER_DOCUMENT_REQUIRED',
            message:
                'Hành khách "${p.fullName}" cần cung cấp số CCCD/Hộ chiếu (che một phần) để lập Hợp đồng vận chuyển.',
          ),
        );
      }
    }

    return const Success<void>(null);
  }
}

/// Tạo bản xem trước Hợp đồng vận chuyển hành khách điện tử song ngữ VI/EN (NĐ 158/2024).
final class BuildElectronicTransportContractUseCase {
  const BuildElectronicTransportContractUseCase();

  ElectronicTransportContract call({
    required String bookingId,
    required YellowPlateVehicle vehicle,
    required ChauffeurDriverProfile driver,
    required String pickupAddress,
    required String dropoffAddress,
    required List<PassengerManifestEntry> passengers,
    required Money allInTotal,
    required DateTime generatedAtUtc,
  }) {
    final safeCode =
        'HDVC-${generatedAtUtc.year}-${bookingId.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase()}';
    return ElectronicTransportContract(
      contractCode: safeCode,
      bookingId: bookingId,
      enterpriseName: vehicle.enterprise.companyName,
      gpkdNumber: vehicle.enterprise.gpkdNumber,
      licensePlate: vehicle.licensePlate,
      contractBadgeCode: vehicle.contractBadgeCode,
      driverName: driver.fullName,
      passengerCount: passengers.length,
      routeSummaryVi: '$pickupAddress → $dropoffAddress',
      routeSummaryEn: '$pickupAddress → $dropoffAddress',
      allInTotal: allInTotal,
      clausesVi: <String>[
        '1. Hợp đồng vận chuyển hành khách theo chuyến điện tử lập theo NĐ 158/2024/NĐ-CP; tách biệt hoàn toàn với dịch vụ thuê xe tự lái.',
        '2. Đơn vị vận tải: ${vehicle.enterprise.companyName} (GPKD: ${vehicle.enterprise.gpkdNumber}) · Biển vàng ${vehicle.licensePlate} · Phù hiệu ${vehicle.contractBadgeCode}.',
        '3. Danh sách ${passengers.length} hành khách đính kèm là bộ phận không tách rời của hợp đồng; không đón trả khách lẻ ngoài danh sách.',
        '4. Giá trọn gói All-in ${allInTotal.format()} thanh toán qua cổng TGTT trung gian được cấp phép (không dùng ví nội bộ).',
      ],
      clausesEn: <String>[
        '1. Electronic Passenger Transport Contract under Decree 158/2024/ND-CP; strictly separated from self-drive rental.',
        '2. Carrier: ${vehicle.enterprise.companyName} (License: ${vehicle.enterprise.gpkdNumber}) · Yellow Plate ${vehicle.licensePlate} · Badge ${vehicle.contractBadgeCode}.',
        '3. Mandatory manifest of ${passengers.length} passenger(s) is attached; picking up unlisted or single-seat riders is prohibited.',
        '4. All-in fare ${allInTotal.format()} settled via licensed TGTT payment intermediary (no internal wallet).',
      ],
      generatedAtUtc: generatedAtUtc,
    );
  }
}

/// Kiểm tra điều kiện đặt chuyến Empty-Leg chiều về liên tỉnh:
/// - NGHIÊM CẤM bán ghế lẻ / đi ghép (`WHOLE_VEHICLE_CHARTER_ONLY`).
/// - Kiểm tra đủ pháp lý biển vàng NĐ 158/2024 & giờ lái tài xế 4h/10h.
/// - Trong chế độ `MANUAL_CONCIERGE_PILOT` phải có xác nhận duyệt từ Ops Concierge.
final class ValidateEmptyLegBookingUseCase {
  const ValidateEmptyLegBookingUseCase({
    this.yellowPlateValidator = const ValidateYellowPlateComplianceUseCase(),
    this.driverHoursValidator = const EvaluateDriverHoursComplianceUseCase(),
    this.manifestValidator = const ValidatePassengerManifestUseCase(),
  });

  final ValidateYellowPlateComplianceUseCase yellowPlateValidator;
  final EvaluateDriverHoursComplianceUseCase driverHoursValidator;
  final ValidatePassengerManifestUseCase manifestValidator;

  Result<void> call({
    required EmptyLegDeal deal,
    required EmptyLegBookingMode requestedMode,
    required bool requestedSingleSeat,
    required List<PassengerManifestEntry> passengers,
    required ChauffeurPolicyConfig policy,
    required DateTime nowUtc,
    int estimatedTripMinutes = 120,
  }) {
    if (requestedSingleSeat ||
        !requestedMode.isPermitted ||
        !deal.bookingMode.isPermitted) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'EMPTY_LEG_SINGLE_SEAT_FORBIDDEN',
          message: 'Chuyến Empty-Leg chỉ áp dụng thuê nguyên xe trọn chuyến (WHOLE_VEHICLE_CHARTER_ONLY). Nghiêm cấm bán ghế lẻ hoặc đi ghép nhiều khách.',
        ),
      );
    }

    if (deal.reserved) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'EMPTY_LEG_ALREADY_RESERVED',
          message: 'Chuyến xe rỗng chiều về này đã có khách đặt nguyên xe.',
        ),
      );
    }

    if (deal.matchMode == EmptyLegMatchMode.manualConciergePilot &&
        !deal.opsApproved) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'EMPTY_LEG_OPS_APPROVAL_PENDING',
          message: 'Chuyến Empty-Leg đang ở chế độ MANUAL_CONCIERGE_PILOT và chờ Ops xác nhận lộ trình.',
        ),
      );
    }

    final plateCheck = yellowPlateValidator(
      vehicle: deal.vehicle,
      policy: policy,
      nowUtc: nowUtc,
    );
    if (plateCheck.isFailure) {
      return plateCheck;
    }

    final driverCheck = driverHoursValidator(
      driver: deal.driver,
      policy: policy,
      plannedTripMinutes: estimatedTripMinutes,
    );
    if (driverCheck.isFailure) {
      return FailureResult<void>(
        (driverCheck as FailureResult<DrivingHoursComplianceReport>).error,
      );
    }

    return manifestValidator(
      passengers: passengers,
      vehicleSeatClass: deal.vehicle.seatClass,
    );
  }
}

/// Kiểm tra điều kiện tạo yêu cầu báo giá RFQ đa điểm / đám cưới / sự kiện.
final class ValidateRfqSubmissionUseCase {
  const ValidateRfqSubmissionUseCase();

  Result<void> call({
    required String title,
    required String cityCode,
    required List<String> stops,
    required DateTime eventStartAtUtc,
    required DateTime eventEndAtUtc,
    required int passengerCount,
    required int requestedSeatClass,
    required ChauffeurPolicyConfig policy,
    required DateTime nowUtc,
  }) {
    if (title.trim().length < 4) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'RFQ_TITLE_TOO_SHORT',
          message:
              'Vui lòng nhập tiêu đề lịch trình / sự kiện tối thiểu 4 ký tự.',
        ),
      );
    }

    if (!policy.supportedCityCodes.contains(cityCode.toUpperCase())) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'RFQ_CITY_UNSUPPORTED',
          message:
              'Khu vực $cityCode chưa nằm trong danh sách 5 tỉnh/thành hỗ trợ (${policy.supportedCityCodes.join(', ')}).',
        ),
      );
    }

    final cleanStops = stops.where((s) => s.trim().isNotEmpty).toList();
    if (cleanStops.length < 2) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'RFQ_MIN_TWO_STOPS_REQUIRED',
          message: 'Lịch trình RFQ cần ít nhất 2 điểm đón / dừng / trả.',
        ),
      );
    }

    if (!eventEndAtUtc.isAfter(eventStartAtUtc) ||
        eventStartAtUtc.isBefore(nowUtc)) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'RFQ_INVALID_TIME_RANGE',
          message:
              'Thời gian bắt đầu và kết thúc sự kiện phải hợp lệ ở tương lai.',
        ),
      );
    }

    if (requestedSeatClass < policy.minCarSeats ||
        requestedSeatClass > policy.maxCarSeats) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'RFQ_SEAT_CLASS_INVALID',
          message:
              'Loại xe yêu cầu phải là ô tô từ ${policy.minCarSeats}–${policy.maxCarSeats} chỗ.',
        ),
      );
    }

    if (passengerCount < 1 || passengerCount >= requestedSeatClass) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'RFQ_PASSENGER_COUNT_INVALID',
          message:
              'Số hành khách phải từ 1 đến ${requestedSeatClass - 1} (chừa chỗ tài xế).',
        ),
      );
    }

    return const Success<void>(null);
  }
}

/// Kiểm tra điều kiện chốt 1 báo giá RFQ chuyển sang đơn đặt TGTT.
final class ValidateRfqBidSelectionUseCase {
  const ValidateRfqBidSelectionUseCase({
    this.yellowPlateValidator = const ValidateYellowPlateComplianceUseCase(),
    this.driverHoursValidator = const EvaluateDriverHoursComplianceUseCase(),
  });

  final ValidateYellowPlateComplianceUseCase yellowPlateValidator;
  final EvaluateDriverHoursComplianceUseCase driverHoursValidator;

  Result<void> call({
    required RfqRequest rfq,
    required RfqBid bid,
    required ChauffeurPolicyConfig policy,
    required DateTime nowUtc,
  }) {
    if (rfq.status != RfqStatus.openForBids) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'RFQ_NOT_OPEN_FOR_AWARD',
          message: 'Yêu cầu RFQ này không còn ở trạng thái mở nhận báo giá.',
        ),
      );
    }

    if (bid.isExpiredAt(nowUtc)) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'RFQ_BID_TTL_EXPIRED',
          message: 'Báo giá đã hết thời hạn hiệu lực (TTL). Vui lòng chọn báo giá khác.',
        ),
      );
    }

    final plateRes = yellowPlateValidator(
      vehicle: bid.vehicle,
      policy: policy,
      nowUtc: nowUtc,
    );
    if (plateRes.isFailure) {
      return plateRes;
    }

    final driverRes = driverHoursValidator(driver: bid.driver, policy: policy);
    if (driverRes.isFailure) {
      return FailureResult<void>(
        (driverRes as FailureResult<DrivingHoursComplianceReport>).error,
      );
    }

    return const Success<void>(null);
  }
}

/// Kiểm tra chuyển trạng thái lệnh điều xe tài xế đối tác biển vàng:
/// `ASSIGNED -> ACCEPTED -> ARRIVED_PICKUP -> IN_TRIP -> COMPLETED`
/// Chặn cứng nếu tài xế vượt giới hạn 4h liên tục hoặc 10h/ngày!
final class ValidateDriverDispatchTransitionUseCase {
  const ValidateDriverDispatchTransitionUseCase({
    this.yellowPlateValidator = const ValidateYellowPlateComplianceUseCase(),
    this.driverHoursValidator = const EvaluateDriverHoursComplianceUseCase(),
  });

  final ValidateYellowPlateComplianceUseCase yellowPlateValidator;
  final EvaluateDriverHoursComplianceUseCase driverHoursValidator;

  Result<DriverDispatchStatus> call({
    required DriverDispatchOrder order,
    required DriverDispatchStatus nextStatus,
    required ChauffeurPolicyConfig policy,
    required DateTime nowUtc,
  }) {
    final validTransition = switch ((order.status, nextStatus)) {
      (DriverDispatchStatus.assigned, DriverDispatchStatus.accepted) => true,
      (DriverDispatchStatus.accepted, DriverDispatchStatus.arrivedPickup) =>
        true,
      (DriverDispatchStatus.arrivedPickup, DriverDispatchStatus.inTrip) => true,
      (DriverDispatchStatus.inTrip, DriverDispatchStatus.completed) => true,
      _ => false,
    };

    if (!validTransition) {
      return FailureResult<DriverDispatchStatus>(
        ValidationFailure(
          code: 'DISPATCH_INVALID_TRANSITION',
          message:
              'Không thể chuyển trạng thái lệnh điều xe từ ${order.status.apiValue} sang ${nextStatus.apiValue}.',
        ),
      );
    }

    if (nextStatus == DriverDispatchStatus.accepted ||
        nextStatus == DriverDispatchStatus.inTrip) {
      final plateRes = yellowPlateValidator(
        vehicle: order.vehicle,
        policy: policy,
        nowUtc: nowUtc,
      );
      if (plateRes.isFailure) {
        return FailureResult<DriverDispatchStatus>(
          (plateRes as FailureResult<void>).error,
        );
      }

      final hoursRes = driverHoursValidator(
        driver: order.driver,
        policy: policy,
        plannedTripMinutes: order.estimatedTripMinutes,
      );
      if (hoursRes.isFailure) {
        return FailureResult<DriverDispatchStatus>(
          (hoursRes as FailureResult<DrivingHoursComplianceReport>).error,
        );
      }
    }

    return Success<DriverDispatchStatus>(nextStatus);
  }
}
