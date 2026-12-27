import 'package:drivo_core/drivo_core.dart';

import '../../fleet/domain/fleet_role.dart';

/// 5 vai trò RBAC chuẩn Mini-SaaS V1.5 (khớp OpenAPI v1.5 `FleetRbacRole`).
enum FleetTeamRole {
  owner('OWNER', 'Chủ bãi xe'),
  branchManager('BRANCH_MANAGER', 'Quản lý chi nhánh'),
  dispatcher('DISPATCHER', 'Điều phối viên'),
  handoverStaff('HANDOVER_STAFF', 'Nhân viên giao nhận'),
  accountant('ACCOUNTANT', 'Kế toán');

  const FleetTeamRole(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;

  static FleetTeamRole fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final role in FleetTeamRole.values) {
      if (role.apiValue == normalized) {
        return role;
      }
    }
    return FleetTeamRole.handoverStaff;
  }
}

/// Ma trận quyền chi tiết cho 5 vai trò Mini-SaaS V1.5.
enum TeamCapability {
  manageBranches('Quản lý chi nhánh'),
  manageTeamRoles('Phân quyền thành viên RBAC'),
  viewAuditLogs('Xem nhật ký kiểm toán bất biến'),
  viewCalendar('Xem lịch xe'),
  manageCalendarBlocks('Khóa lịch xe 2 chạm'),
  decideRequests('Duyệt / từ chối yêu cầu đặt xe'),
  dispatchStaffTasks('Điều phối ca giao nhận'),
  executeAssignedTaskCheckIn('Check-in GPS tiền cảnh nhận & hoàn tất ca'),
  manageVehicles('Quản lý xe & giấy tờ pháp lý'),
  managePricing('Cấu hình giá preset & phụ phí'),
  viewPnlAndFinance('Xem báo cáo lãi lỗ P&L & đối soát'),
  viewEarningsAndTax('Xem Thu nhập chờ thanh toán & Thuế NĐ 117'),
  manageBankSettings('Đổi tài khoản ngân hàng nhận tiền'),
  manageDpaAndPrivateOrders('Ký DPA Luật 91/2025 & tạo Đơn khách riêng'),
  viewGpsTracking('Theo dõi bản đồ an ninh GPS'),
  manageTrafficFines('Xử lý Trung tâm Phạt nguội'),
  manageZeroDepositPolicy('Cấu hình chính sách miễn cọc Zero-Deposit');

  const TeamCapability(this.labelVi);

  final String labelVi;
}

/// Bộ quy tắc kiểm tra phân quyền 5 vai trò RBAC & cách ly chi nhánh (WS 3 Mini-SaaS Full).
final class FleetTeamRbacPolicy {
  const FleetTeamRbacPolicy();

  static const Set<TeamCapability> _branchManagerCapabilities =
      <TeamCapability>{
        TeamCapability.manageBranches,
        TeamCapability.manageTeamRoles,
        TeamCapability.viewAuditLogs,
        TeamCapability.viewCalendar,
        TeamCapability.manageCalendarBlocks,
        TeamCapability.decideRequests,
        TeamCapability.dispatchStaffTasks,
        TeamCapability.executeAssignedTaskCheckIn,
        TeamCapability.manageVehicles,
        TeamCapability.managePricing,
        TeamCapability.viewPnlAndFinance,
        TeamCapability.viewGpsTracking,
        TeamCapability.manageTrafficFines,
        TeamCapability.manageZeroDepositPolicy,
      };

  static const Set<TeamCapability> _dispatcherCapabilities = <TeamCapability>{
    TeamCapability.viewCalendar,
    TeamCapability.manageCalendarBlocks,
    TeamCapability.decideRequests,
    TeamCapability.dispatchStaffTasks,
    TeamCapability.executeAssignedTaskCheckIn,
    TeamCapability.viewGpsTracking,
  };

  static const Set<TeamCapability> _handoverStaffCapabilities =
      <TeamCapability>{
        TeamCapability.viewCalendar,
        TeamCapability.manageCalendarBlocks,
        TeamCapability.executeAssignedTaskCheckIn,
      };

  static const Set<TeamCapability> _accountantCapabilities = <TeamCapability>{
    TeamCapability.viewAuditLogs,
    TeamCapability.viewPnlAndFinance,
    TeamCapability.viewEarningsAndTax,
  };

  /// Kiểm tra vai trò [role] có quyền thực hiện [capability] hay không.
  bool canPerform(FleetTeamRole role, TeamCapability capability) {
    return switch (role) {
      FleetTeamRole.owner => true,
      FleetTeamRole.branchManager => _branchManagerCapabilities.contains(
        capability,
      ),
      FleetTeamRole.dispatcher => _dispatcherCapabilities.contains(capability),
      FleetTeamRole.handoverStaff => _handoverStaffCapabilities.contains(
        capability,
      ),
      FleetTeamRole.accountant => _accountantCapabilities.contains(capability),
    };
  }

  /// Trả về danh sách đầy đủ quyền của một vai trò để hiển thị trên ma trận RBAC.
  Set<TeamCapability> capabilitiesFor(FleetTeamRole role) {
    return switch (role) {
      FleetTeamRole.owner => TeamCapability.values.toSet(),
      FleetTeamRole.branchManager => _branchManagerCapabilities,
      FleetTeamRole.dispatcher => _dispatcherCapabilities,
      FleetTeamRole.handoverStaff => _handoverStaffCapabilities,
      FleetTeamRole.accountant => _accountantCapabilities,
    };
  }

  /// Kiểm tra đồng thời quyền theo vai trò và phạm vi chi nhánh (nếu áp dụng).
  Result<void> assertAuthorized({
    required FleetTeamRole actorRole,
    required TeamCapability capability,
    String? targetBranchId,
    List<String> actorAssignedBranchIds = const <String>[],
    String? customMessage,
  }) {
    if (!canPerform(actorRole, capability)) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'FLEET_RBAC_FORBIDDEN',
          message:
              customMessage ??
              'Vai trò ${actorRole.labelVi} (${actorRole.apiValue}) không có quyền: ${capability.labelVi}.',
        ),
      );
    }

    final requiresBranchScope =
        targetBranchId != null &&
        targetBranchId.isNotEmpty &&
        actorRole != FleetTeamRole.owner &&
        actorRole != FleetTeamRole.accountant &&
        actorAssignedBranchIds.isNotEmpty;

    if (requiresBranchScope &&
        !actorAssignedBranchIds.contains(targetBranchId)) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'FLEET_BRANCH_SCOPE_FORBIDDEN',
          message:
              'Tài khoản ${actorRole.labelVi} chỉ được thao tác trong phạm vi chi nhánh được phân công.',
        ),
      );
    }

    return const Success<void>(null);
  }

  /// Ánh xạ tương thích ngược sang vai trò MVP (`FLEET_OWNER` / `FLEET_STAFF`).
  FleetMemberRole toLegacyFleetRole(FleetTeamRole role) {
    return switch (role) {
      FleetTeamRole.owner ||
      FleetTeamRole.branchManager => FleetMemberRole.fleetOwner,
      FleetTeamRole.dispatcher ||
      FleetTeamRole.handoverStaff ||
      FleetTeamRole.accountant => FleetMemberRole.fleetStaff,
    };
  }
}
