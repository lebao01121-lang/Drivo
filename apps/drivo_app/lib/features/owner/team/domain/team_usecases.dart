import 'package:drivo_core/drivo_core.dart';

import 'fleet_team_role.dart';
import 'team_entities.dart';

/// Kiểm tra điều kiện tạo chi nhánh mới trong Mini-SaaS Đa chi nhánh.
final class ValidateBranchCreationUseCase {
  const ValidateBranchCreationUseCase({
    this.rbacPolicy = const FleetTeamRbacPolicy(),
  });

  final FleetTeamRbacPolicy rbacPolicy;

  Result<void> call({
    required FleetTeamRole actorRole,
    required String branchName,
    required String cityCode,
    required String address,
    required int currentBranchCount,
    required TeamPolicyConfig policy,
  }) {
    final auth = rbacPolicy.assertAuthorized(
      actorRole: actorRole,
      capability: TeamCapability.manageBranches,
    );
    if (auth.isFailure) {
      return auth;
    }

    if (currentBranchCount >= policy.maxBranchesPerOrg) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'BRANCH_LIMIT_REACHED',
          message:
              'Tổ chức đã đạt giới hạn tối đa ${policy.maxBranchesPerOrg} chi nhánh theo cấu hình.',
        ),
      );
    }

    if (branchName.trim().length < 3) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'BRANCH_NAME_INVALID',
          message: 'Tên chi nhánh phải có tối thiểu 3 ký tự.',
        ),
      );
    }

    final normalizedCity = cityCode.trim().toUpperCase();
    if (!policy.supportedCityCodes.contains(normalizedCity)) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'BRANCH_CITY_UNSUPPORTED',
          message:
              'Mã thành phố "$normalizedCity" chưa nằm trong vùng vận hành (${policy.supportedCityCodes.join(', ')}).',
        ),
      );
    }

    if (address.trim().length < 5) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'BRANCH_ADDRESS_INVALID',
          message: 'Vui lòng nhập địa chỉ chi nhánh đầy đủ.',
        ),
      );
    }

    return const Success<void>(null);
  }
}

/// Kiểm tra phân quyền cập nhật vai trò 5-role RBAC (ngăn hạ cấp Chủ bãi xe chính).
final class ValidateRbacMemberAssignmentUseCase {
  const ValidateRbacMemberAssignmentUseCase({
    this.rbacPolicy = const FleetTeamRbacPolicy(),
  });

  final FleetTeamRbacPolicy rbacPolicy;

  Result<void> call({
    required FleetTeamRole actorRole,
    required FleetTeamRole targetRole,
    required String fullName,
    required String phoneNumber,
    String? targetBranchId,
    List<String> actorAssignedBranchIds = const <String>[],
  }) {
    final auth = rbacPolicy.assertAuthorized(
      actorRole: actorRole,
      capability: TeamCapability.manageTeamRoles,
      targetBranchId: targetBranchId,
      actorAssignedBranchIds: actorAssignedBranchIds,
    );
    if (auth.isFailure) {
      return auth;
    }

    if (actorRole != FleetTeamRole.owner && targetRole == FleetTeamRole.owner) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'RBAC_PRIVILEGE_ESCALATION_BLOCKED',
          message: 'Chỉ Chủ bãi xe (OWNER) mới được cấp quyền OWNER.',
        ),
      );
    }

    if (fullName.trim().length < 2) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'MEMBER_NAME_INVALID',
          message: 'Họ tên thành viên phải từ 2 ký tự trở lên.',
        ),
      );
    }

    if (phoneNumber.trim().length < 9) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'MEMBER_PHONE_INVALID',
          message: 'Số điện thoại thành viên không hợp lệ.',
        ),
      );
    }

    return const Success<void>(null);
  }
}

/// Kiểm tra điều kiện phân công ca giao nhận cho nhân viên (`staff_assignments`).
final class ValidateStaffAssignmentCreationUseCase {
  const ValidateStaffAssignmentCreationUseCase({
    this.rbacPolicy = const FleetTeamRbacPolicy(),
  });

  final FleetTeamRbacPolicy rbacPolicy;

  Result<void> call({
    required FleetTeamRole actorRole,
    required FleetRbacMember assignee,
    required String branchId,
    required String vehicleId,
    required String locationLabel,
    List<String> actorAssignedBranchIds = const <String>[],
  }) {
    final auth = rbacPolicy.assertAuthorized(
      actorRole: actorRole,
      capability: TeamCapability.dispatchStaffTasks,
      targetBranchId: branchId,
      actorAssignedBranchIds: actorAssignedBranchIds,
    );
    if (auth.isFailure) {
      return auth;
    }

    if (!assignee.active) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'ASSIGNEE_INACTIVE',
          message: 'Nhân viên được chọn hiện đang tạm ngưng hoạt động.',
        ),
      );
    }

    if (!rbacPolicy.canPerform(
      assignee.role,
      TeamCapability.executeAssignedTaskCheckIn,
    )) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'ASSIGNEE_ROLE_INELIGIBLE',
          message:
              'Vai trò ${assignee.role.labelVi} (${assignee.role.apiValue}) không thực hiện ca giao nhận xe.',
        ),
      );
    }

    if (vehicleId.trim().isEmpty || locationLabel.trim().length < 3) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'ASSIGNMENT_DETAILS_INVALID',
          message: 'Vui lòng chọn phương tiện và địa điểm bàn giao hợp lệ.',
        ),
      );
    }

    return const Success<void>(null);
  }
}

/// Kiểm tra Check-in GPS tiền cảnh khi nhân viên nhận việc hoặc hoàn tất bàn giao.
///
/// Nghiêm cấm vị trí chạy nền và chặn tọa độ giả lập (mock GPS).
final class ValidateForegroundGpsCheckInUseCase {
  const ValidateForegroundGpsCheckInUseCase({
    this.rbacPolicy = const FleetTeamRbacPolicy(),
  });

  final FleetTeamRbacPolicy rbacPolicy;

  Result<void> call({
    required FleetTeamRole actorRole,
    required StaffTaskAssignment assignment,
    required ForegroundGpsCheckIn checkIn,
    required TeamPolicyConfig policy,
  }) {
    final auth = rbacPolicy.assertAuthorized(
      actorRole: actorRole,
      capability: TeamCapability.executeAssignedTaskCheckIn,
    );
    if (auth.isFailure) {
      return auth;
    }

    if (!checkIn.isForegroundOnly) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'BACKGROUND_LOCATION_FORBIDDEN',
          message: 'Hệ thống chỉ cho phép ghi nhận GPS tiền cảnh lúc nhận/trả ca, không dùng định vị nền.',
        ),
      );
    }

    if (checkIn.isMocked && !policy.allowMockedGpsCheckIn) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'MOCK_GPS_REJECTED',
          message: 'Phát hiện GPS giả lập — vui lòng tắt ứng dụng giả mạo vị trí trước khi check-in.',
        ),
      );
    }

    final validLat = checkIn.latitude >= -90 && checkIn.latitude <= 90;
    final validLng = checkIn.longitude >= -180 && checkIn.longitude <= 180;
    if (!validLat || !validLng) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'GPS_COORDINATES_INVALID',
          message: 'Tọa độ GPS check-in không hợp lệ.',
        ),
      );
    }

    if (checkIn.accuracyMeters <= 0 ||
        checkIn.accuracyMeters > policy.maxGpsCheckInAccuracyMeters) {
      return FailureResult<void>(
        ValidationFailure(
          code: 'GPS_ACCURACY_INSUFFICIENT',
          message:
              'Sai số GPS (${checkIn.accuracyMeters.toStringAsFixed(0)}m) vượt ngưỡng cho phép (${policy.maxGpsCheckInAccuracyMeters.toStringAsFixed(0)}m).',
        ),
      );
    }

    if (checkIn.stage == StaffCheckInStage.accepted &&
        assignment.status != StaffAssignmentStatus.pending) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'ASSIGNMENT_INVALID_ACCEPT_STATE',
          message: 'Chỉ có thể nhận ca đang ở trạng thái Chờ nhận việc.',
        ),
      );
    }

    if (checkIn.stage == StaffCheckInStage.completed &&
        assignment.status != StaffAssignmentStatus.accepted) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'ASSIGNMENT_INVALID_COMPLETE_STATE',
          message: 'Cần check-in nhận ca trước khi hoàn tất bàn giao.',
        ),
      );
    }

    return const Success<void>(null);
  }
}
