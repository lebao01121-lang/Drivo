import 'package:drivo_core/drivo_core.dart';

import 'fleet_role.dart';

/// Hình thức sở hữu pháp lý phương tiện (`lotrinh.md` §2.3 & BRS §3.1 Luồng 1C).
enum VehicleOwnershipType {
  personal('PERSONAL', 'Xe chính chủ cá nhân'),
  mortgaged('MORTGAGED', 'Xe trả góp / Thế chấp ngân hàng'),
  authorized('AUTHORIZED', 'Xe ủy quyền công chứng'),
  corporate('CORPORATE', 'Xe thuộc doanh nghiệp / Pháp nhân');

  const VehicleOwnershipType(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;

  static VehicleOwnershipType fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final value in VehicleOwnershipType.values) {
      if (value.apiValue == normalized) {
        return value;
      }
    }
    return VehicleOwnershipType.personal;
  }
}

/// Loại hộp số ô tô tự lái (phục vụ đối chiếu BR-01).
enum VehicleTransmission {
  automatic('AT', 'Số tự động (AT)'),
  manual('MT', 'Số sàn (MT)');

  const VehicleTransmission(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;

  static VehicleTransmission fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    return normalized == 'MT'
        ? VehicleTransmission.manual
        : VehicleTransmission.automatic;
  }
}

/// Loại nhiên liệu / năng lượng ô tô (không bao gồm xe máy).
enum VehicleFuelType {
  gasoline('GASOLINE', 'Xăng'),
  diesel('DIESEL', 'Dầu'),
  hybrid('HYBRID', 'Hybrid'),
  ev('EV', 'Điện (EV)');

  const VehicleFuelType(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;

  static VehicleFuelType fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final value in VehicleFuelType.values) {
      if (value.apiValue == normalized) {
        return value;
      }
    }
    return VehicleFuelType.gasoline;
  }
}

/// Danh mục giấy tờ pháp lý phương tiện cần tải lên & kiểm định.
enum VehicleLegalDocType {
  registration('REGISTRATION', 'Giấy đăng ký xe (Cà vẹt)'),
  bankMortgageReceipt(
    'BANK_MORTGAGE_RECEIPT',
    'Giấy biên nhận thế chấp ngân hàng còn hạn',
  ),
  notarizedAuthorization(
    'NOTARIZED_AUTHORIZATION',
    'Hợp đồng ủy quyền công chứng',
  ),
  corporateBusinessLicense(
    'CORPORATE_BUSINESS_LICENSE',
    'Giấy đăng ký kinh doanh / Pháp nhân',
  ),
  inspectionCertificate('INSPECTION_CERTIFICATE', 'Giấy chứng nhận đăng kiểm'),
  tndsInsurance('TNDS_INSURANCE', 'Bảo hiểm TNDS bắt buộc');

  const VehicleLegalDocType(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Trạng thái duyệt hồ sơ phương tiện phía Admin.
enum VehicleApprovalStatus {
  draft('DRAFT', 'Bản nháp'),
  pendingReview('PENDING_REVIEW', 'Chờ kiểm định'),
  approved('APPROVED', 'Đang hoạt động'),
  rejected('REJECTED', 'Cần bổ sung hồ sơ');

  const VehicleApprovalStatus(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Mức độ cảnh báo hạn đăng kiểm / bảo hiểm TNDS (30 / 15 / 7 ngày & tự ẩn).
enum DocumentExpiryAlertLevel {
  ok('Còn hạn'),
  alert30Days('Sắp hết hạn (≤ 30 ngày)'),
  alert15Days('Cảnh báo (≤ 15 ngày)'),
  alert7Days('Khẩn cấp (≤ 7 ngày)'),
  expiredAutoHidden('Đã hết hạn · Tự động ẩn xe');

  const DocumentExpiryAlertLevel(this.labelVi);

  final String labelVi;

  bool get isExpiringOrExpired => this != DocumentExpiryAlertLevel.ok;
}

/// Chính sách động cho phân hệ Đội xe đọc từ `SystemConfig` (không hard-code).
final class FleetPolicyConfig {
  const FleetPolicyConfig({
    required this.expiryAlertThresholdsDays,
    required this.maxDeliveryRadiusKm,
    required this.maxDeliveryFeePerKm,
    required this.maintenanceReminderDays,
    required this.maintenanceReminderKmBuffer,
    required this.minCarSeats,
    required this.maxCarSeats,
  });

  /// Các mốc ngày nhắc hạn đăng kiểm / TNDS sắp xếp giảm dần (VD: `[30, 15, 7]`).
  final List<int> expiryAlertThresholdsDays;
  final int maxDeliveryRadiusKm;
  final Money maxDeliveryFeePerKm;
  final int maintenanceReminderDays;
  final int maintenanceReminderKmBuffer;
  final int minCarSeats;
  final int maxCarSeats;
}

/// Hồ sơ một loại giấy tờ pháp lý của xe.
final class VehicleLegalDocument {
  const VehicleLegalDocument({
    required this.id,
    required this.type,
    required this.documentNumberMasked,
    required this.uploaded,
    this.issuedAtUtc,
    this.expiresAtUtc,
    this.verified = false,
  });

  final String id;
  final VehicleLegalDocType type;
  final String documentNumberMasked;
  final bool uploaded;
  final DateTime? issuedAtUtc;
  final DateTime? expiresAtUtc;
  final bool verified;

  VehicleLegalDocument copyWith({
    String? documentNumberMasked,
    bool? uploaded,
    DateTime? issuedAtUtc,
    DateTime? expiresAtUtc,
    bool? verified,
  }) {
    return VehicleLegalDocument(
      id: id,
      type: type,
      documentNumberMasked: documentNumberMasked ?? this.documentNumberMasked,
      uploaded: uploaded ?? this.uploaded,
      issuedAtUtc: issuedAtUtc ?? this.issuedAtUtc,
      expiresAtUtc: expiresAtUtc ?? this.expiresAtUtc,
      verified: verified ?? this.verified,
    );
  }
}

/// Cấu hình giao xe tận nơi theo bán kính GPS (Sprint 8).
final class VehicleDeliveryConfig {
  const VehicleDeliveryConfig({
    required this.enabled,
    required this.maxRadiusKm,
    required this.feePerKm,
    required this.freeRadiusKm,
  });

  final bool enabled;
  final int maxRadiusKm;
  final Money feePerKm;
  final int freeRadiusKm;

  VehicleDeliveryConfig copyWith({
    bool? enabled,
    int? maxRadiusKm,
    Money? feePerKm,
    int? freeRadiusKm,
  }) {
    return VehicleDeliveryConfig(
      enabled: enabled ?? this.enabled,
      maxRadiusKm: maxRadiusKm ?? this.maxRadiusKm,
      feePerKm: feePerKm ?? this.feePerKm,
      freeRadiusKm: freeRadiusKm ?? this.freeRadiusKm,
    );
  }
}

/// Lịch nhắc bảo dưỡng định kỳ phương tiện (Sprint 8).
final class VehicleMaintenanceSchedule {
  const VehicleMaintenanceSchedule({
    required this.currentOdoKm,
    required this.nextServiceOdoKm,
    required this.nextServiceDueAtUtc,
    this.lastServiceAtUtc,
    this.serviceNote = '',
  });

  final int currentOdoKm;
  final int nextServiceOdoKm;
  final DateTime nextServiceDueAtUtc;
  final DateTime? lastServiceAtUtc;
  final String serviceNote;

  VehicleMaintenanceSchedule copyWith({
    int? currentOdoKm,
    int? nextServiceOdoKm,
    DateTime? nextServiceDueAtUtc,
    DateTime? lastServiceAtUtc,
    String? serviceNote,
  }) {
    return VehicleMaintenanceSchedule(
      currentOdoKm: currentOdoKm ?? this.currentOdoKm,
      nextServiceOdoKm: nextServiceOdoKm ?? this.nextServiceOdoKm,
      nextServiceDueAtUtc: nextServiceDueAtUtc ?? this.nextServiceDueAtUtc,
      lastServiceAtUtc: lastServiceAtUtc ?? this.lastServiceAtUtc,
      serviceNote: serviceNote ?? this.serviceNote,
    );
  }
}

/// Thực thể phương tiện thuộc đội xe của Chủ xe.
final class OwnerVehicle {
  const OwnerVehicle({
    required this.id,
    required this.licensePlate,
    required this.make,
    required this.model,
    required this.year,
    required this.transmission,
    required this.fuelType,
    required this.seats,
    required this.ownershipType,
    required this.approvalStatus,
    required this.legalDocuments,
    required this.deliveryConfig,
    required this.dailyBaseRate,
    required this.calendarHealthScore,
    required this.instantBookEnabled,
    this.batteryCapacityKwh,
    this.maintenanceSchedule,
    this.autoHidden = false,
    this.autoHiddenReason,
  });

  final String id;
  final String licensePlate;
  final String make;
  final String model;
  final int year;
  final VehicleTransmission transmission;
  final VehicleFuelType fuelType;
  final int seats;
  final double? batteryCapacityKwh;
  final VehicleOwnershipType ownershipType;
  final VehicleApprovalStatus approvalStatus;
  final List<VehicleLegalDocument> legalDocuments;
  final VehicleDeliveryConfig deliveryConfig;
  final VehicleMaintenanceSchedule? maintenanceSchedule;
  final Money dailyBaseRate;
  final double calendarHealthScore;
  final bool instantBookEnabled;
  final bool autoHidden;
  final String? autoHiddenReason;

  String get displayTitle => '$make $model $year';

  bool get isElectricVehicle => fuelType == VehicleFuelType.ev;

  /// Theo BR-13, không bao giờ tự động gắn nhãn miễn phí sạc đối tác.
  bool get vGreenFreeChargingBadgeAllowed => false;

  OwnerVehicle copyWith({
    String? licensePlate,
    String? make,
    String? model,
    int? year,
    VehicleTransmission? transmission,
    VehicleFuelType? fuelType,
    int? seats,
    double? batteryCapacityKwh,
    VehicleOwnershipType? ownershipType,
    VehicleApprovalStatus? approvalStatus,
    List<VehicleLegalDocument>? legalDocuments,
    VehicleDeliveryConfig? deliveryConfig,
    VehicleMaintenanceSchedule? maintenanceSchedule,
    Money? dailyBaseRate,
    double? calendarHealthScore,
    bool? instantBookEnabled,
    bool? autoHidden,
    String? autoHiddenReason,
  }) {
    return OwnerVehicle(
      id: id,
      licensePlate: licensePlate ?? this.licensePlate,
      make: make ?? this.make,
      model: model ?? this.model,
      year: year ?? this.year,
      transmission: transmission ?? this.transmission,
      fuelType: fuelType ?? this.fuelType,
      seats: seats ?? this.seats,
      batteryCapacityKwh: batteryCapacityKwh ?? this.batteryCapacityKwh,
      ownershipType: ownershipType ?? this.ownershipType,
      approvalStatus: approvalStatus ?? this.approvalStatus,
      legalDocuments: legalDocuments ?? this.legalDocuments,
      deliveryConfig: deliveryConfig ?? this.deliveryConfig,
      maintenanceSchedule: maintenanceSchedule ?? this.maintenanceSchedule,
      dailyBaseRate: dailyBaseRate ?? this.dailyBaseRate,
      calendarHealthScore: calendarHealthScore ?? this.calendarHealthScore,
      instantBookEnabled: instantBookEnabled ?? this.instantBookEnabled,
      autoHidden: autoHidden ?? this.autoHidden,
      autoHiddenReason: autoHiddenReason ?? this.autoHiddenReason,
    );
  }
}

/// Thành viên trong Tổ chức / Đội xe (chỉ `FLEET_OWNER` & `FLEET_STAFF` ở MVP).
final class FleetMember {
  const FleetMember({
    required this.id,
    required this.userId,
    required this.fullName,
    required this.maskedPhone,
    required this.role,
    required this.invitedAtUtc,
    this.active = true,
  });

  final String id;
  final String userId;
  final String fullName;
  final String maskedPhone;
  final FleetMemberRole role;
  final DateTime invitedAtUtc;
  final bool active;
}

/// Thực thể Tổ chức / Đội xe (bãi xe truyền thống & chủ xe cá nhân).
final class FleetOrganization {
  const FleetOrganization({
    required this.id,
    required this.name,
    required this.ownerUserId,
    required this.members,
  });

  final String id;
  final String name;
  final String ownerUserId;
  final List<FleetMember> members;

  FleetOrganization copyWith({String? name, List<FleetMember>? members}) {
    return FleetOrganization(
      id: id,
      name: name ?? this.name,
      ownerUserId: ownerUserId,
      members: members ?? this.members,
    );
  }
}

/// Kết quả kiểm tra tuân thủ giấy tờ pháp lý & tự động ẩn xe.
final class VehicleComplianceReport {
  const VehicleComplianceReport({
    required this.requiredDocTypes,
    required this.missingDocTypes,
    required this.inspectionAlertLevel,
    required this.tndsAlertLevel,
    required this.inspectionDaysRemaining,
    required this.tndsDaysRemaining,
    required this.shouldAutoHide,
    required this.alertMessages,
  });

  final List<VehicleLegalDocType> requiredDocTypes;
  final List<VehicleLegalDocType> missingDocTypes;
  final DocumentExpiryAlertLevel inspectionAlertLevel;
  final DocumentExpiryAlertLevel tndsAlertLevel;
  final int? inspectionDaysRemaining;
  final int? tndsDaysRemaining;
  final bool shouldAutoHide;
  final List<String> alertMessages;

  bool get isCompliantForSubmission =>
      missingDocTypes.isEmpty && !shouldAutoHide;

  bool get hasAnyWarning =>
      missingDocTypes.isNotEmpty ||
      inspectionAlertLevel.isExpiringOrExpired ||
      tndsAlertLevel.isExpiringOrExpired;
}

/// Kết quả đánh giá nhắc bảo dưỡng định kỳ.
final class MaintenanceReminderStatus {
  const MaintenanceReminderStatus({
    required this.isDueSoon,
    required this.isOverdue,
    required this.remainingKm,
    required this.remainingDays,
    required this.summaryMessage,
  });

  final bool isDueSoon;
  final bool isOverdue;
  final int remainingKm;
  final int remainingDays;
  final String summaryMessage;
}
