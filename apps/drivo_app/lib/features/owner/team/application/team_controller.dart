import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/feature_flags_provider.dart';
import '../../../../core/config/system_config_provider.dart';
import '../../fleet/application/fleet_controller.dart';
import '../data/foreground_location_gateway_impl.dart';
import '../data/team_repository_impl.dart';
import '../domain/fleet_team_role.dart';
import '../domain/team_entities.dart';
import '../domain/team_usecases.dart';

/// Trạng thái quản trị Đa chi nhánh, 5 vai trò RBAC, Audit Log & Điều phối nhân viên (WS 3).
final class OwnerTeamState {
  const OwnerTeamState({
    required this.orgId,
    required this.policy,
    required this.activeRole,
    required this.branches,
    required this.members,
    required this.auditLogs,
    required this.assignments,
    this.selectedBranchId,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final String orgId;
  final TeamPolicyConfig policy;
  final FleetTeamRole activeRole;
  final List<FleetBranch> branches;
  final List<FleetRbacMember> members;
  final List<FleetAuditLogEntry> auditLogs;
  final List<StaffTaskAssignment> assignments;
  final String? selectedBranchId;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? feedbackMessage;

  static const FleetTeamRbacPolicy _rbac = FleetTeamRbacPolicy();

  bool get canManageBranches =>
      _rbac.canPerform(activeRole, TeamCapability.manageBranches);
  bool get canManageTeamRoles =>
      _rbac.canPerform(activeRole, TeamCapability.manageTeamRoles);
  bool get canViewAuditLogs =>
      _rbac.canPerform(activeRole, TeamCapability.viewAuditLogs);
  bool get canDispatchTasks =>
      _rbac.canPerform(activeRole, TeamCapability.dispatchStaffTasks);
  bool get canExecuteCheckIn =>
      _rbac.canPerform(activeRole, TeamCapability.executeAssignedTaskCheckIn);

  List<StaffTaskAssignment> get filteredAssignments {
    if (selectedBranchId == null || selectedBranchId!.isEmpty) {
      return assignments;
    }
    return assignments
        .where((a) => a.branchId == selectedBranchId)
        .toList(growable: false);
  }

  OwnerTeamState copyWith({
    TeamPolicyConfig? policy,
    FleetTeamRole? activeRole,
    List<FleetBranch>? branches,
    List<FleetRbacMember>? members,
    List<FleetAuditLogEntry>? auditLogs,
    List<StaffTaskAssignment>? assignments,
    String? selectedBranchId,
    bool clearSelectedBranch = false,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return OwnerTeamState(
      orgId: orgId,
      policy: policy ?? this.policy,
      activeRole: activeRole ?? this.activeRole,
      branches: branches ?? this.branches,
      members: members ?? this.members,
      auditLogs: auditLogs ?? this.auditLogs,
      assignments: assignments ?? this.assignments,
      selectedBranchId: clearSelectedBranch
          ? null
          : (selectedBranchId ?? this.selectedBranchId),
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

/// Quản lý vai trò RBAC 5 cấp hiện tại (`OWNER`, `BRANCH_MANAGER`, `DISPATCHER`, `HANDOVER_STAFF`, `ACCOUNTANT`).
class OwnerActiveTeamRoleNotifier extends Notifier<FleetTeamRole> {
  static const FleetTeamRbacPolicy _rbac = FleetTeamRbacPolicy();

  @override
  FleetTeamRole build() => FleetTeamRole.owner;

  Future<void> switchRole(FleetTeamRole nextRole) async {
    final repo = ref.read(fleetTeamRepositoryProvider);
    await repo.setActiveTeamRole(nextRole);
    if (!ref.mounted) {
      return;
    }
    // Đồng bộ tương thích ngược với vai trò MVP (FLEET_OWNER / FLEET_STAFF).
    final legacyRole = _rbac.toLegacyFleetRole(nextRole);
    await ref
        .read(ownerActiveFleetRoleProvider.notifier)
        .switchFleetRole(legacyRole);
    if (!ref.mounted) {
      return;
    }
    state = nextRole;
  }
}

final ownerActiveTeamRoleProvider =
    NotifierProvider.autoDispose<OwnerActiveTeamRoleNotifier, FleetTeamRole>(
      OwnerActiveTeamRoleNotifier.new,
    );

final teamPolicyProvider = Provider.autoDispose<TeamPolicyConfig>((ref) {
  final sysConfig = ref.watch(systemConfigProvider);
  final flags = ref.watch(featureFlagsProvider);
  final mapper = ref.watch(teamPolicyMapperProvider);
  return mapper.fromSystemConfig(
    sysConfig,
    hanoiExpansionEnabled: flags.isHanoiExpansionEnabled,
  );
});

/// Controller Riverpod 3.x (`autoDispose`) cho Mini-SaaS Đa chi nhánh, 5-role RBAC & Điều phối GPS.
final class OwnerTeamController extends Notifier<OwnerTeamState> {
  static const String _defaultOrgId = 'org-saigon-fleet-01';
  static const ValidateBranchCreationUseCase _branchValidator =
      ValidateBranchCreationUseCase();
  static const ValidateRbacMemberAssignmentUseCase _memberValidator =
      ValidateRbacMemberAssignmentUseCase();
  static const ValidateStaffAssignmentCreationUseCase _assignmentValidator =
      ValidateStaffAssignmentCreationUseCase();
  static const ValidateForegroundGpsCheckInUseCase _checkInValidator =
      ValidateForegroundGpsCheckInUseCase();

  @override
  OwnerTeamState build() {
    final policy = ref.watch(teamPolicyProvider);
    final activeRole = ref.watch(ownerActiveTeamRoleProvider);
    Future<void>.microtask(loadTeamData);
    return OwnerTeamState(
      orgId: _defaultOrgId,
      policy: policy,
      activeRole: activeRole,
      branches: const <FleetBranch>[],
      members: const <FleetRbacMember>[],
      auditLogs: const <FleetAuditLogEntry>[],
      assignments: const <StaffTaskAssignment>[],
      isLoading: true,
    );
  }

  Future<void> loadTeamData() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    final repo = ref.read(fleetTeamRepositoryProvider);
    final branchesRes = await repo.fetchBranches(orgId: state.orgId);
    final membersRes = await repo.fetchMembers(orgId: state.orgId);
    final auditRes = await repo.fetchAuditLogs(orgId: state.orgId);
    final assignmentsRes = await repo.fetchAssignments(orgId: state.orgId);
    if (!ref.mounted) {
      return;
    }

    state = state.copyWith(
      branches: branchesRes.when(
        success: (v) => v,
        failure: (_) => state.branches,
      ),
      members: membersRes.when(
        success: (v) => v,
        failure: (_) => state.members,
      ),
      auditLogs: auditRes.when(
        success: (v) => v,
        failure: (_) => state.auditLogs,
      ),
      assignments: assignmentsRes.when(
        success: (v) => v,
        failure: (_) => state.assignments,
      ),
      isLoading: false,
    );
  }

  void selectBranchFilter(String? branchId) {
    if (branchId == null || branchId.isEmpty) {
      state = state.copyWith(clearSelectedBranch: true);
      return;
    }
    state = state.copyWith(selectedBranchId: branchId);
  }

  Future<Result<FleetBranch>> createBranch({
    required String name,
    required String cityCode,
    required String address,
  }) async {
    final validation = _branchValidator(
      actorRole: state.activeRole,
      branchName: name,
      cityCode: cityCode,
      address: address,
      currentBranchCount: state.branches.length,
      policy: state.policy,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<FleetBranch>(validation.error);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final repo = ref.read(fleetTeamRepositoryProvider);
    final result = await repo.createBranch(
      orgId: state.orgId,
      name: name,
      cityCode: cityCode,
      address: address,
      actorRole: state.activeRole,
      actorName: state.activeRole.labelVi,
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (created) async {
        await loadTeamData();
        if (!ref.mounted) {
          return Success<FleetBranch>(created);
        }
        state = state.copyWith(
          isSubmitting: false,
          feedbackMessage:
              'Đã mở chi nhánh "${created.name}" (${created.cityCode}) và ghi nhật ký kiểm toán.',
        );
        return Success<FleetBranch>(created);
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<FleetBranch>(failure);
      },
    );
  }

  Future<Result<FleetRbacMember>> assignRbacMember({
    required String fullName,
    required String phoneNumber,
    required FleetTeamRole role,
    required List<String> assignedBranchIds,
  }) async {
    final validation = _memberValidator(
      actorRole: state.activeRole,
      targetRole: role,
      fullName: fullName,
      phoneNumber: phoneNumber,
      targetBranchId: assignedBranchIds.isEmpty
          ? null
          : assignedBranchIds.first,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<FleetRbacMember>(validation.error);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final repo = ref.read(fleetTeamRepositoryProvider);
    final result = await repo.assignRbacMember(
      orgId: state.orgId,
      fullName: fullName,
      phoneNumber: phoneNumber,
      role: role,
      assignedBranchIds: assignedBranchIds,
      actorRole: state.activeRole,
      actorName: state.activeRole.labelVi,
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (member) async {
        await loadTeamData();
        if (!ref.mounted) {
          return Success<FleetRbacMember>(member);
        }
        state = state.copyWith(
          isSubmitting: false,
          feedbackMessage:
              'Đã phân quyền ${member.role.labelVi} (${member.role.apiValue}) cho ${member.fullName}.',
        );
        return Success<FleetRbacMember>(member);
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<FleetRbacMember>(failure);
      },
    );
  }

  Future<Result<StaffTaskAssignment>> dispatchStaffTask({
    required String branchId,
    required FleetRbacMember assignee,
    required String vehicleId,
    required String vehicleTitle,
    required String licensePlate,
    required StaffAssignmentType taskType,
    required DateTime scheduledAtUtc,
    required String locationLabel,
    String? bookingId,
    String note = '',
  }) async {
    final validation = _assignmentValidator(
      actorRole: state.activeRole,
      assignee: assignee,
      branchId: branchId,
      vehicleId: vehicleId,
      locationLabel: locationLabel,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<StaffTaskAssignment>(validation.error);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final repo = ref.read(fleetTeamRepositoryProvider);
    final result = await repo.createAssignment(
      orgId: state.orgId,
      branchId: branchId,
      assignee: assignee,
      vehicleId: vehicleId,
      vehicleTitle: vehicleTitle,
      licensePlate: licensePlate,
      taskType: taskType,
      scheduledAtUtc: scheduledAtUtc,
      locationLabel: locationLabel,
      bookingId: bookingId,
      note: note,
      actorRole: state.activeRole,
      actorName: state.activeRole.labelVi,
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (created) async {
        await loadTeamData();
        if (!ref.mounted) {
          return Success<StaffTaskAssignment>(created);
        }
        state = state.copyWith(
          isSubmitting: false,
          feedbackMessage:
              'Đã giao ca ${created.taskType.labelVi} xe ${created.licensePlate} cho ${created.staffName}.',
        );
        return Success<StaffTaskAssignment>(created);
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<StaffTaskAssignment>(failure);
      },
    );
  }

  /// Nhân viên thực hiện check-in GPS tiền cảnh (foreground-only) khi nhận việc hoặc hoàn tất bàn giao.
  Future<Result<StaffTaskAssignment>> performForegroundGpsCheckIn({
    required String assignmentId,
    required StaffCheckInStage stage,
  }) async {
    final assignment = state.assignments
        .where((a) => a.id == assignmentId)
        .firstOrNull;
    if (assignment == null) {
      const err = ValidationFailure(
        code: 'ASSIGNMENT_NOT_FOUND',
        message: 'Không tìm thấy nhiệm vụ giao nhận.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<StaffTaskAssignment>(err);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final locationGateway = ref.read(foregroundLocationGatewayProvider);
    final gpsResult = await locationGateway.captureForegroundCheckIn(
      stage: stage,
    );
    if (!ref.mounted) {
      return const FailureResult<StaffTaskAssignment>(
        UnexpectedFailure(code: 'DISPOSED', message: 'Controller disposed'),
      );
    }

    return gpsResult.when(
      success: (checkIn) async {
        final validation = _checkInValidator(
          actorRole: state.activeRole,
          assignment: assignment,
          checkIn: checkIn,
          policy: state.policy,
        );
        if (validation is FailureResult<void>) {
          state = state.copyWith(
            isSubmitting: false,
            errorMessage: validation.error.message,
          );
          return FailureResult<StaffTaskAssignment>(validation.error);
        }

        final repo = ref.read(fleetTeamRepositoryProvider);
        final res = await repo.recordForegroundGpsCheckIn(
          orgId: state.orgId,
          assignmentId: assignmentId,
          checkIn: checkIn,
          actorRole: state.activeRole,
          actorName: state.activeRole.labelVi,
        );
        if (!ref.mounted) {
          return res;
        }
        return res.when(
          success: (updated) async {
            await loadTeamData();
            if (!ref.mounted) {
              return Success<StaffTaskAssignment>(updated);
            }
            state = state.copyWith(
              isSubmitting: false,
              feedbackMessage:
                  'Đã ghi nhận check-in GPS tiền cảnh (${stage.labelVi}) cho xe ${updated.licensePlate}.',
            );
            return Success<StaffTaskAssignment>(updated);
          },
          failure: (failure) {
            state = state.copyWith(
              isSubmitting: false,
              errorMessage: failure.message,
            );
            return FailureResult<StaffTaskAssignment>(failure);
          },
        );
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<StaffTaskAssignment>(failure);
      },
    );
  }
}

final ownerTeamControllerProvider =
    NotifierProvider.autoDispose<OwnerTeamController, OwnerTeamState>(
      OwnerTeamController.new,
    );
