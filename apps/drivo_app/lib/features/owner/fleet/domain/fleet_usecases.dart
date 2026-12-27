import 'package:drivo_core/drivo_core.dart';

import 'fleet_entities.dart';
import 'fleet_role.dart';

/// Kiểm tra đầy đủ giấy tờ pháp lý theo loại sở hữu xe và tính cảnh báo hạn đăng kiểm/TNDS (30/15/7 ngày).
final class EvaluateVehicleLegalComplianceUseCase {
  const EvaluateVehicleLegalComplianceUseCase();

  /// Danh sách giấy tờ bắt buộc ứng với từng loại sở hữu xe (`lotrinh.md` §2.3 & BRS §3.1).
  List<VehicleLegalDocType> requiredDocsFor(VehicleOwnershipType ownership) {
    return switch (ownership) {
      VehicleOwnershipType.personal => const <VehicleLegalDocType>[
        VehicleLegalDocType.registration,
        VehicleLegalDocType.inspectionCertificate,
        VehicleLegalDocType.tndsInsurance,
      ],
      VehicleOwnershipType.mortgaged => const <VehicleLegalDocType>[
        VehicleLegalDocType.registration,
        VehicleLegalDocType.bankMortgageReceipt,
        VehicleLegalDocType.inspectionCertificate,
        VehicleLegalDocType.tndsInsurance,
      ],
      VehicleOwnershipType.authorized => const <VehicleLegalDocType>[
        VehicleLegalDocType.registration,
        VehicleLegalDocType.notarizedAuthorization,
        VehicleLegalDocType.inspectionCertificate,
        VehicleLegalDocType.tndsInsurance,
      ],
      VehicleOwnershipType.corporate => const <VehicleLegalDocType>[
        VehicleLegalDocType.registration,
        VehicleLegalDocType.corporateBusinessLicense,
        VehicleLegalDocType.inspectionCertificate,
        VehicleLegalDocType.tndsInsurance,
      ],
    };
  }

  VehicleComplianceReport call({
    required OwnerVehicle vehicle,
    required FleetPolicyConfig policy,
    required DateTime nowUtc,
  }) {
    final requiredTypes = requiredDocsFor(vehicle.ownershipType);
    final docsByType = <VehicleLegalDocType, VehicleLegalDocument>{
      for (final doc in vehicle.legalDocuments) doc.type: doc,
    };

    final missing = <VehicleLegalDocType>[];
    for (final docType in requiredTypes) {
      final doc = docsByType[docType];
      if (doc == null || !doc.uploaded) {
        missing.add(docType);
      }
    }

    final inspectionEval = _evaluateExpiry(
      docsByType[VehicleLegalDocType.inspectionCertificate],
      policy: policy,
      nowUtc: nowUtc,
    );
    final tndsEval = _evaluateExpiry(
      docsByType[VehicleLegalDocType.tndsInsurance],
      policy: policy,
      nowUtc: nowUtc,
    );

    final shouldAutoHide =
        inspectionEval.level == DocumentExpiryAlertLevel.expiredAutoHidden ||
        tndsEval.level == DocumentExpiryAlertLevel.expiredAutoHidden;

    final alerts = <String>[];
    if (missing.isNotEmpty) {
      final missingLabels = missing.map((doc) => doc.labelVi).join(', ');
      alerts.add('Thiếu giấy tờ bắt buộc: $missingLabels.');
    }
    if (inspectionEval.level.isExpiringOrExpired) {
      alerts.add(
        inspectionEval.level == DocumentExpiryAlertLevel.expiredAutoHidden
            ? 'Đăng kiểm đã hết hạn — xe tự động ẩn khỏi tìm kiếm.'
            : 'Đăng kiểm còn ${inspectionEval.daysRemaining ?? 0} ngày (${inspectionEval.level.labelVi}).',
      );
    }
    if (tndsEval.level.isExpiringOrExpired) {
      alerts.add(
        tndsEval.level == DocumentExpiryAlertLevel.expiredAutoHidden
            ? 'Bảo hiểm TNDS bắt buộc đã hết hạn — xe tự động ẩn khỏi tìm kiếm.'
            : 'Bảo hiểm TNDS còn ${tndsEval.daysRemaining ?? 0} ngày (${tndsEval.level.labelVi}).',
      );
    }

    return VehicleComplianceReport(
      requiredDocTypes: List<VehicleLegalDocType>.unmodifiable(requiredTypes),
      missingDocTypes: List<VehicleLegalDocType>.unmodifiable(missing),
      inspectionAlertLevel: inspectionEval.level,
      tndsAlertLevel: tndsEval.level,
      inspectionDaysRemaining: inspectionEval.daysRemaining,
      tndsDaysRemaining: tndsEval.daysRemaining,
      shouldAutoHide: shouldAutoHide,
      alertMessages: List<String>.unmodifiable(alerts),
    );
  }

  ({DocumentExpiryAlertLevel level, int? daysRemaining}) _evaluateExpiry(
    VehicleLegalDocument? doc, {
    required FleetPolicyConfig policy,
    required DateTime nowUtc,
  }) {
    if (doc == null || !doc.uploaded || doc.expiresAtUtc == null) {
      return (
        level: DocumentExpiryAlertLevel.expiredAutoHidden,
        daysRemaining: null,
      );
    }

    final diffHours = doc.expiresAtUtc!
        .toUtc()
        .difference(nowUtc.toUtc())
        .inHours;
    if (diffHours <= 0) {
      return (
        level: DocumentExpiryAlertLevel.expiredAutoHidden,
        daysRemaining: 0,
      );
    }

    final daysRemaining = (diffHours / 24).ceil();
    final sortedThresholds = List<int>.of(policy.expiryAlertThresholdsDays)
      ..sort();

    final urgentDays = sortedThresholds.isNotEmpty ? sortedThresholds[0] : 0;
    final warningDays = sortedThresholds.length > 1
        ? sortedThresholds[1]
        : urgentDays;
    final earlyDays = sortedThresholds.length > 2
        ? sortedThresholds[2]
        : warningDays;

    if (daysRemaining <= urgentDays) {
      return (
        level: DocumentExpiryAlertLevel.alert7Days,
        daysRemaining: daysRemaining,
      );
    }
    if (daysRemaining <= warningDays) {
      return (
        level: DocumentExpiryAlertLevel.alert15Days,
        daysRemaining: daysRemaining,
      );
    }
    if (daysRemaining <= earlyDays) {
      return (
        level: DocumentExpiryAlertLevel.alert30Days,
        daysRemaining: daysRemaining,
      );
    }

    return (level: DocumentExpiryAlertLevel.ok, daysRemaining: daysRemaining);
  }
}

/// Kiểm tra hợp lệ toàn bộ hồ sơ đăng ký xe mới / cập nhật xe (phạm vi ô tô tự lái MVP).
final class ValidateVehicleOnboardingUseCase {
  const ValidateVehicleOnboardingUseCase({
    this.permissionPolicy = const FleetPermissionPolicy(),
    this.complianceUseCase = const EvaluateVehicleLegalComplianceUseCase(),
  });

  final FleetPermissionPolicy permissionPolicy;
  final EvaluateVehicleLegalComplianceUseCase complianceUseCase;

  Result<VehicleComplianceReport> call({
    required OwnerVehicle vehicle,
    required FleetMemberRole actorRole,
    required FleetPolicyConfig policy,
    required DateTime nowUtc,
  }) {
    final authResult = permissionPolicy.assertAuthorized(
      actorRole,
      OwnerModuleCapability.manageVehicles,
      customMessage: 'Chỉ Chủ bãi xe (FLEET_OWNER) mới được đăng ký hoặc chỉnh sửa hồ sơ phương tiện.',
    );
    if (authResult.isFailure) {
      return authResult.map((_) => throw StateError('Unreachable'));
    }

    if (vehicle.make.trim().isEmpty || vehicle.model.trim().isEmpty) {
      return const FailureResult<VehicleComplianceReport>(
        ValidationFailure(
          code: 'VEHICLE_MAKE_MODEL_REQUIRED',
          message: 'Vui lòng nhập đầy đủ hãng xe và dòng xe.',
        ),
      );
    }

    if (vehicle.licensePlate.trim().length < 6) {
      return const FailureResult<VehicleComplianceReport>(
        ValidationFailure(
          code: 'VEHICLE_PLATE_INVALID',
          message: 'Biển số xe không hợp lệ.',
        ),
      );
    }

    if (vehicle.seats < policy.minCarSeats ||
        vehicle.seats > policy.maxCarSeats) {
      return FailureResult<VehicleComplianceReport>(
        ValidationFailure(
          code: 'VEHICLE_SEATS_OUT_OF_RANGE',
          message:
              'MVP Drivo chỉ hỗ trợ ô tô tự lái từ ${policy.minCarSeats} đến ${policy.maxCarSeats} chỗ.',
        ),
      );
    }

    if (vehicle.isElectricVehicle &&
        (vehicle.batteryCapacityKwh == null ||
            vehicle.batteryCapacityKwh! <= 0)) {
      return const FailureResult<VehicleComplianceReport>(
        ValidationFailure(
          code: 'EV_BATTERY_CAPACITY_REQUIRED',
          message: 'Xe điện (EV) bắt buộc khai báo dung lượng pin chuẩn (kWh) để đối soát ΔSoC.',
        ),
      );
    }

    if (vehicle.deliveryConfig.enabled) {
      if (vehicle.deliveryConfig.maxRadiusKm > policy.maxDeliveryRadiusKm) {
        return FailureResult<VehicleComplianceReport>(
          ValidationFailure(
            code: 'DELIVERY_RADIUS_EXCEEDED',
            message:
                'Bán kính giao xe tận nơi tối đa ${policy.maxDeliveryRadiusKm} km theo cấu hình hệ thống.',
          ),
        );
      }
      if (vehicle.deliveryConfig.feePerKm.amount >
          policy.maxDeliveryFeePerKm.amount) {
        return FailureResult<VehicleComplianceReport>(
          ValidationFailure(
            code: 'DELIVERY_FEE_CAP_EXCEEDED',
            message:
                'Phí giao xe mỗi km không được vượt trần ${policy.maxDeliveryFeePerKm.format()}/km.',
          ),
        );
      }
    }

    final compliance = complianceUseCase(
      vehicle: vehicle,
      policy: policy,
      nowUtc: nowUtc,
    );
    if (!compliance.isCompliantForSubmission) {
      return FailureResult<VehicleComplianceReport>(
        ValidationFailure(
          code: 'VEHICLE_LEGAL_DOCS_INCOMPLETE',
          message: compliance.alertMessages.isNotEmpty
              ? compliance.alertMessages.first
              : 'Hồ sơ pháp lý phương tiện chưa hợp lệ hoặc đã hết hạn.',
        ),
      );
    }

    return Success<VehicleComplianceReport>(compliance);
  }
}

/// Tính phí giao xe tận nơi (VND nguyên) dựa trên khoảng cách bán kính GPS (Sprint 8).
final class CalculateDeliveryFeeUseCase {
  const CalculateDeliveryFeeUseCase();

  Result<Money> call({
    required double distanceKm,
    required VehicleDeliveryConfig config,
    required FleetPolicyConfig policy,
  }) {
    if (!config.enabled) {
      return const FailureResult<Money>(
        ValidationFailure(
          code: 'DELIVERY_DISABLED',
          message: 'Xe này chưa bật dịch vụ giao xe tận nơi.',
        ),
      );
    }
    if (distanceKm < 0) {
      return const FailureResult<Money>(
        ValidationFailure(
          code: 'DISTANCE_INVALID',
          message: 'Khoảng cách giao xe không hợp lệ.',
        ),
      );
    }
    final effectiveMaxRadius = config.maxRadiusKm < policy.maxDeliveryRadiusKm
        ? config.maxRadiusKm
        : policy.maxDeliveryRadiusKm;
    if (distanceKm > effectiveMaxRadius) {
      return FailureResult<Money>(
        ValidationFailure(
          code: 'DELIVERY_OUT_OF_RADIUS',
          message:
              'Điểm giao vượt bán kính hỗ trợ tối đa $effectiveMaxRadius km.',
        ),
      );
    }

    final chargeableKm = (distanceKm - config.freeRadiusKm).ceil();
    if (chargeableKm <= 0) {
      return const Success<Money>(Money.zero);
    }

    final effectiveFeePerKm =
        config.feePerKm.amount <= policy.maxDeliveryFeePerKm.amount
        ? config.feePerKm.amount
        : policy.maxDeliveryFeePerKm.amount;
    return Success<Money>(Money.vnd(chargeableKm * effectiveFeePerKm));
  }
}

/// Đánh giá nhắc lịch bảo dưỡng định kỳ theo thời gian và ODO (Sprint 8).
final class EvaluateMaintenanceReminderUseCase {
  const EvaluateMaintenanceReminderUseCase();

  MaintenanceReminderStatus call({
    required VehicleMaintenanceSchedule schedule,
    required FleetPolicyConfig policy,
    required DateTime nowUtc,
  }) {
    final remainingKm = schedule.nextServiceOdoKm - schedule.currentOdoKm;
    final remainingDays = schedule.nextServiceDueAtUtc
        .toUtc()
        .difference(nowUtc.toUtc())
        .inDays;

    final isOverdue = remainingKm <= 0 || remainingDays <= 0;
    final isDueSoon =
        !isOverdue &&
        (remainingKm <= policy.maintenanceReminderKmBuffer ||
            remainingDays <= policy.maintenanceReminderDays);

    final summary = isOverdue
        ? 'Đã quá hạn bảo dưỡng định kỳ — cần đưa xe đi kiểm tra trước chuyến tới.'
        : isDueSoon
        ? 'Sắp đến kỳ bảo dưỡng (còn $remainingKm km hoặc $remainingDays ngày).'
        : 'Tình trạng bảo dưỡng ổn định (còn $remainingKm km / $remainingDays ngày).';

    return MaintenanceReminderStatus(
      isDueSoon: isDueSoon,
      isOverdue: isOverdue,
      remainingKm: remainingKm,
      remainingDays: remainingDays,
      summaryMessage: summary,
    );
  }
}
