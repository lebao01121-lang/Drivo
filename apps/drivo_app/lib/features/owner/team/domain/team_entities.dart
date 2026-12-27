import 'fleet_team_role.dart';

/// Loại nhiệm vụ điều phối cho nhân viên bãi xe (khớp OpenAPI v1.5 `taskType`).
enum StaffAssignmentType {
  deliveryCheckIn('DELIVERY_CHECKIN', 'Giao xe & Check-in'),
  pickupCheckOut('PICKUP_CHECKOUT', 'Thu hồi xe & Check-out'),
  maintenanceMove('MAINTENANCE_MOVE', 'Điều chuyển bảo dưỡng');

  const StaffAssignmentType(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;

  static StaffAssignmentType fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final value in StaffAssignmentType.values) {
      if (value.apiValue == normalized) {
        return value;
      }
    }
    return StaffAssignmentType.deliveryCheckIn;
  }
}

/// Trạng thái thực thi nhiệm vụ giao nhận của nhân viên.
enum StaffAssignmentStatus {
  pending('PENDING', 'Chờ nhận việc'),
  accepted('ACCEPTED', 'Đã nhận việc (GPS Foreground)'),
  completed('COMPLETED', 'Hoàn tất bàn giao'),
  cancelled('CANCELLED', 'Đã hủy');

  const StaffAssignmentStatus(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;

  static StaffAssignmentStatus fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final value in StaffAssignmentStatus.values) {
      if (value.apiValue == normalized) {
        return value;
      }
    }
    return StaffAssignmentStatus.pending;
  }
}

/// Điểm check-in tọa độ GPS ở chế độ tiền cảnh (foreground-only, khớp OpenAPI `stage`).
enum StaffCheckInStage {
  accepted('ACCEPTED', 'Nhận việc'),
  completed('COMPLETED', 'Hoàn tất bàn giao');

  const StaffCheckInStage(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Tham số động quản trị Đội xe & Điều phối V1.5 đọc từ `SystemConfig`.
final class TeamPolicyConfig {
  const TeamPolicyConfig({
    required this.maxBranchesPerOrg,
    required this.maxGpsCheckInAccuracyMeters,
    required this.auditLogRetentionDays,
    required this.supportedCityCodes,
    this.allowMockedGpsCheckIn = false,
  });

  final int maxBranchesPerOrg;
  final double maxGpsCheckInAccuracyMeters;
  final int auditLogRetentionDays;
  final List<String> supportedCityCodes;
  final bool allowMockedGpsCheckIn;
}

/// Chi nhánh vận hành trong hệ thống Mini-SaaS Đa chi nhánh (`fleet_branches`).
final class FleetBranch {
  const FleetBranch({
    required this.id,
    required this.organizationId,
    required this.name,
    required this.cityCode,
    required this.address,
    required this.vehicleCount,
    required this.createdAtUtc,
    this.active = true,
  });

  final String id;
  final String organizationId;
  final String name;
  final String cityCode;
  final String address;
  final int vehicleCount;
  final DateTime createdAtUtc;
  final bool active;

  FleetBranch copyWith({
    String? name,
    String? cityCode,
    String? address,
    int? vehicleCount,
    bool? active,
  }) {
    return FleetBranch(
      id: id,
      organizationId: organizationId,
      name: name ?? this.name,
      cityCode: cityCode ?? this.cityCode,
      address: address ?? this.address,
      vehicleCount: vehicleCount ?? this.vehicleCount,
      createdAtUtc: createdAtUtc,
      active: active ?? this.active,
    );
  }
}

/// Thành viên phân quyền 5 vai trò RBAC (`OWNER`, `BRANCH_MANAGER`, `DISPATCHER`, `HANDOVER_STAFF`, `ACCOUNTANT`).
final class FleetRbacMember {
  const FleetRbacMember({
    required this.id,
    required this.userId,
    required this.fullName,
    required this.maskedPhone,
    required this.role,
    required this.assignedBranchIds,
    required this.invitedAtUtc,
    this.active = true,
  });

  final String id;
  final String userId;
  final String fullName;
  final String maskedPhone;
  final FleetTeamRole role;

  /// Danh sách chi nhánh được phân công (rỗng nghĩa là toàn tổ chức với `OWNER`/`ACCOUNTANT`).
  final List<String> assignedBranchIds;
  final DateTime invitedAtUtc;
  final bool active;

  FleetRbacMember copyWith({
    FleetTeamRole? role,
    List<String>? assignedBranchIds,
    bool? active,
  }) {
    return FleetRbacMember(
      id: id,
      userId: userId,
      fullName: fullName,
      maskedPhone: maskedPhone,
      role: role ?? this.role,
      assignedBranchIds: assignedBranchIds ?? this.assignedBranchIds,
      invitedAtUtc: invitedAtUtc,
      active: active ?? this.active,
    );
  }
}

/// Bản ghi nhật ký kiểm toán bất biến (`fleet_audit_logs`).
final class FleetAuditLogEntry {
  const FleetAuditLogEntry({
    required this.id,
    required this.organizationId,
    required this.actorUserId,
    required this.actorName,
    required this.actorRole,
    required this.actionCode,
    required this.targetEntityType,
    required this.targetEntityId,
    required this.summary,
    required this.occurredAtUtc,
    required this.immutableDigestPreview,
    this.branchId,
  });

  final String id;
  final String organizationId;
  final String? branchId;
  final String actorUserId;
  final String actorName;
  final FleetTeamRole actorRole;
  final String actionCode;
  final String targetEntityType;
  final String targetEntityId;
  final String summary;
  final DateTime occurredAtUtc;
  final String immutableDigestPreview;
}

/// Tọa độ Check-in GPS tiền cảnh khi nhân viên nhận việc hoặc hoàn tất bàn giao.
///
/// Tuân thủ BR-14: chỉ lấy GPS tiền cảnh tại đúng thời điểm nhân viên thao tác,
/// không bao giờ xin quyền định vị chạy nền.
final class ForegroundGpsCheckIn {
  const ForegroundGpsCheckIn({
    required this.stage,
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.capturedAtUtc,
    required this.isMocked,
    this.isForegroundOnly = true,
  });

  final StaffCheckInStage stage;
  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final DateTime capturedAtUtc;
  final bool isMocked;

  /// Bắt buộc luôn bằng `true` — không bao giờ thu thập vị trí nền.
  final bool isForegroundOnly;
}

/// Lệnh phân công ca giao nhận xe cho nhân viên (`staff_assignments`).
final class StaffTaskAssignment {
  const StaffTaskAssignment({
    required this.id,
    required this.organizationId,
    required this.branchId,
    required this.staffUserId,
    required this.staffName,
    required this.vehicleId,
    required this.vehicleTitle,
    required this.licensePlate,
    required this.taskType,
    required this.scheduledAtUtc,
    required this.locationLabel,
    required this.status,
    this.bookingId,
    this.acceptedCheckIn,
    this.completedCheckIn,
    this.note = '',
  });

  final String id;
  final String organizationId;
  final String branchId;
  final String staffUserId;
  final String staffName;
  final String vehicleId;
  final String vehicleTitle;
  final String licensePlate;
  final String? bookingId;
  final StaffAssignmentType taskType;
  final DateTime scheduledAtUtc;
  final String locationLabel;
  final StaffAssignmentStatus status;
  final ForegroundGpsCheckIn? acceptedCheckIn;
  final ForegroundGpsCheckIn? completedCheckIn;
  final String note;

  StaffTaskAssignment copyWith({
    StaffAssignmentStatus? status,
    ForegroundGpsCheckIn? acceptedCheckIn,
    ForegroundGpsCheckIn? completedCheckIn,
    String? note,
  }) {
    return StaffTaskAssignment(
      id: id,
      organizationId: organizationId,
      branchId: branchId,
      staffUserId: staffUserId,
      staffName: staffName,
      vehicleId: vehicleId,
      vehicleTitle: vehicleTitle,
      licensePlate: licensePlate,
      bookingId: bookingId,
      taskType: taskType,
      scheduledAtUtc: scheduledAtUtc,
      locationLabel: locationLabel,
      status: status ?? this.status,
      acceptedCheckIn: acceptedCheckIn ?? this.acceptedCheckIn,
      completedCheckIn: completedCheckIn ?? this.completedCheckIn,
      note: note ?? this.note,
    );
  }
}
