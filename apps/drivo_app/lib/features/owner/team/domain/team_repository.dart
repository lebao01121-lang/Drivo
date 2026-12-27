import 'package:drivo_core/drivo_core.dart';

import 'fleet_team_role.dart';
import 'team_entities.dart';

/// Cổng thu thập tọa độ GPS tiền cảnh duy nhất tại thời điểm nhận/hoàn tất ca giao xe.
///
/// Chỉ sử dụng định vị khi đang mở ứng dụng (foreground-only), không xin định vị chạy nền.
abstract interface class ForegroundLocationGateway {
  Future<Result<ForegroundGpsCheckIn>> captureForegroundCheckIn({
    required StaffCheckInStage stage,
  });
}

/// Hợp đồng truy xuất dữ liệu Mini-SaaS Đa chi nhánh, 5-role RBAC, Audit Log & Điều phối nhân viên.
abstract interface class FleetTeamRepository {
  Future<Result<List<FleetBranch>>> fetchBranches({required String orgId});

  Future<Result<FleetBranch>> createBranch({
    required String orgId,
    required String name,
    required String cityCode,
    required String address,
    required FleetTeamRole actorRole,
    required String actorName,
  });

  Future<Result<List<FleetRbacMember>>> fetchMembers({required String orgId});

  Future<Result<FleetRbacMember>> assignRbacMember({
    required String orgId,
    required String fullName,
    required String phoneNumber,
    required FleetTeamRole role,
    required List<String> assignedBranchIds,
    required FleetTeamRole actorRole,
    required String actorName,
  });

  Future<Result<FleetRbacMember>> updateMemberRole({
    required String orgId,
    required String memberId,
    required FleetTeamRole nextRole,
    required List<String> assignedBranchIds,
    required FleetTeamRole actorRole,
    required String actorName,
  });

  Future<Result<List<FleetAuditLogEntry>>> fetchAuditLogs({
    required String orgId,
  });

  Future<Result<List<StaffTaskAssignment>>> fetchAssignments({
    required String orgId,
  });

  Future<Result<StaffTaskAssignment>> createAssignment({
    required String orgId,
    required String branchId,
    required FleetRbacMember assignee,
    required String vehicleId,
    required String vehicleTitle,
    required String licensePlate,
    required StaffAssignmentType taskType,
    required DateTime scheduledAtUtc,
    required String locationLabel,
    required FleetTeamRole actorRole,
    required String actorName,
    String? bookingId,
    String note = '',
  });

  Future<Result<StaffTaskAssignment>> recordForegroundGpsCheckIn({
    required String orgId,
    required String assignmentId,
    required ForegroundGpsCheckIn checkIn,
    required FleetTeamRole actorRole,
    required String actorName,
  });

  Future<Result<FleetTeamRole>> getActiveTeamRole();

  Future<Result<FleetTeamRole>> setActiveTeamRole(FleetTeamRole role);
}
