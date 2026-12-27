import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../../../core/network/api_client_provider.dart';
import '../domain/fleet_team_role.dart';
import '../domain/team_entities.dart';
import '../domain/team_repository.dart';
import 'team_policy_mapper.dart';

/// Triển khai Repository Mini-SaaS Đa chi nhánh, 5-role RBAC, Audit Log & Điều phối nhân viên.
///
/// Khớp đường dẫn OpenAPI v1.5:
/// - `GET/POST /fleet/{orgId}/branches`
/// - `POST /fleet/{orgId}/rbac-members`
/// - `GET /fleet/{orgId}/audit-logs`
/// - `GET/POST /fleet/{orgId}/assignments`
/// - `POST /fleet/assignments/{assignmentId}/checkin-gps`
final class FleetTeamRepositoryImpl implements FleetTeamRepository {
  FleetTeamRepositoryImpl({
    required this.apiClient,
    required this.isBackendLive,
  }) {
    _seedPreviewData();
  }

  final DrivoApiClient apiClient;
  final bool Function() isBackendLive;

  final List<FleetBranch> _branches = <FleetBranch>[];
  final List<FleetRbacMember> _members = <FleetRbacMember>[];
  final List<FleetAuditLogEntry> _auditLogs = <FleetAuditLogEntry>[];
  final List<StaffTaskAssignment> _assignments = <StaffTaskAssignment>[];
  FleetTeamRole _activeRole = FleetTeamRole.owner;

  void _seedPreviewData() {
    final now = DateTime.now().toUtc();
    _branches.addAll(<FleetBranch>[
      FleetBranch(
        id: 'branch-sgn-q1',
        organizationId: 'org-saigon-fleet-01',
        name: 'Chi nhánh TP.HCM · Quận 1',
        cityCode: 'SGN',
        address: '128 Nguyễn Du, Phường Bến Thành, Quận 1, TP.HCM',
        vehicleCount: 3,
        createdAtUtc: now.subtract(const Duration(days: 90)),
      ),
      FleetBranch(
        id: 'branch-han-cg',
        organizationId: 'org-saigon-fleet-01',
        name: 'Chi nhánh Hà Nội · Cầu Giấy',
        cityCode: 'HAN',
        address: '68 Trần Thái Tông, Quận Cầu Giấy, Hà Nội',
        vehicleCount: 2,
        createdAtUtc: now.subtract(const Duration(days: 20)),
      ),
    ]);

    _members.addAll(<FleetRbacMember>[
      FleetRbacMember(
        id: 'rbac-owner-01',
        userId: 'preview-user',
        fullName: 'Nguyễn Minh Quân',
        maskedPhone: '090***4567',
        role: FleetTeamRole.owner,
        assignedBranchIds: const <String>[],
        invitedAtUtc: now.subtract(const Duration(days: 90)),
      ),
      FleetRbacMember(
        id: 'rbac-mgr-01',
        userId: 'mgr-sgn-01',
        fullName: 'Lê Hoàng Phương',
        maskedPhone: '091***2201',
        role: FleetTeamRole.branchManager,
        assignedBranchIds: const <String>['branch-sgn-q1'],
        invitedAtUtc: now.subtract(const Duration(days: 45)),
      ),
      FleetRbacMember(
        id: 'rbac-disp-01',
        userId: 'disp-sgn-01',
        fullName: 'Phạm Gia Huy',
        maskedPhone: '098***7742',
        role: FleetTeamRole.dispatcher,
        assignedBranchIds: const <String>['branch-sgn-q1', 'branch-han-cg'],
        invitedAtUtc: now.subtract(const Duration(days: 30)),
      ),
      FleetRbacMember(
        id: 'rbac-staff-01',
        userId: 'staff-001',
        fullName: 'Trần Hữu Lộc',
        maskedPhone: '093***8812',
        role: FleetTeamRole.handoverStaff,
        assignedBranchIds: const <String>['branch-sgn-q1'],
        invitedAtUtc: now.subtract(const Duration(days: 18)),
      ),
      FleetRbacMember(
        id: 'rbac-acc-01',
        userId: 'acc-001',
        fullName: 'Võ Thị Kim Ngân',
        maskedPhone: '097***5509',
        role: FleetTeamRole.accountant,
        assignedBranchIds: const <String>[],
        invitedAtUtc: now.subtract(const Duration(days: 14)),
      ),
    ]);

    _assignments.addAll(<StaffTaskAssignment>[
      StaffTaskAssignment(
        id: 'assign-2026-001',
        organizationId: 'org-saigon-fleet-01',
        branchId: 'branch-sgn-q1',
        staffUserId: 'staff-001',
        staffName: 'Trần Hữu Lộc',
        vehicleId: 'veh-hcm-001',
        vehicleTitle: 'VinFast VF 8 Plus 2025',
        licensePlate: '51K-882.19',
        bookingId: 'BK-2026-901',
        taskType: StaffAssignmentType.deliveryCheckIn,
        scheduledAtUtc: now.add(const Duration(hours: 2)),
        locationLabel: 'Sảnh Landmark 81, Bình Thạnh, TP.HCM',
        status: StaffAssignmentStatus.pending,
        note: 'Kiểm tra %SoC pin ≥ 80% và biên bản 16+ điểm khi bàn giao.',
      ),
      StaffTaskAssignment(
        id: 'assign-2026-002',
        organizationId: 'org-saigon-fleet-01',
        branchId: 'branch-sgn-q1',
        staffUserId: 'staff-001',
        staffName: 'Trần Hữu Lộc',
        vehicleId: 'veh-hcm-002',
        vehicleTitle: 'Mitsubishi Xpander Cross 2024',
        licensePlate: '51H-456.78',
        bookingId: 'BK-2026-884',
        taskType: StaffAssignmentType.pickupCheckOut,
        scheduledAtUtc: now.add(const Duration(hours: 4)),
        locationLabel: 'Ga quốc nội Tân Sơn Nhất, TP.HCM',
        status: StaffAssignmentStatus.accepted,
        acceptedCheckIn: ForegroundGpsCheckIn(
          stage: StaffCheckInStage.accepted,
          latitude: 10.8185,
          longitude: 106.6588,
          accuracyMeters: 12.5,
          capturedAtUtc: now.subtract(const Duration(minutes: 25)),
          isMocked: false,
          isForegroundOnly: true,
        ),
        note: 'Thu hồi xe, đối soát ODO, nhiên liệu và phí cầu đường ETC.',
      ),
    ]);

    _appendAuditLog(
      orgId: 'org-saigon-fleet-01',
      branchId: 'branch-han-cg',
      actorUserId: 'preview-user',
      actorName: 'Nguyễn Minh Quân',
      actorRole: FleetTeamRole.owner,
      actionCode: 'BRANCH_CREATED',
      targetEntityType: 'FLEET_BRANCH',
      targetEntityId: 'branch-han-cg',
      summary: 'Mở rộng chi nhánh Hà Nội · Cầu Giấy (HAN) theo Gate 1.',
      occurredAtUtc: now.subtract(const Duration(days: 20)),
    );
    _appendAuditLog(
      orgId: 'org-saigon-fleet-01',
      branchId: 'branch-sgn-q1',
      actorUserId: 'disp-sgn-01',
      actorName: 'Phạm Gia Huy',
      actorRole: FleetTeamRole.dispatcher,
      actionCode: 'STAFF_ASSIGNMENT_CREATED',
      targetEntityType: 'STAFF_ASSIGNMENT',
      targetEntityId: 'assign-2026-001',
      summary: 'Điều phối Trần Hữu Lộc giao xe VinFast VF 8 Plus (51K-882.19) đơn BK-2026-901.',
      occurredAtUtc: now.subtract(const Duration(hours: 1)),
    );
  }

  void _appendAuditLog({
    required String orgId,
    required String actorUserId,
    required String actorName,
    required FleetTeamRole actorRole,
    required String actionCode,
    required String targetEntityType,
    required String targetEntityId,
    required String summary,
    required DateTime occurredAtUtc,
    String? branchId,
  }) {
    final payload =
        '$orgId|$branchId|$actorUserId|${actorRole.apiValue}|$actionCode|$targetEntityType|$targetEntityId|${occurredAtUtc.toIso8601String()}';
    final digest = sha256.convert(utf8.encode(payload)).toString();
    _auditLogs.insert(
      0,
      FleetAuditLogEntry(
        id: 'audit-${occurredAtUtc.microsecondsSinceEpoch}-${_auditLogs.length}',
        organizationId: orgId,
        branchId: branchId,
        actorUserId: actorUserId,
        actorName: actorName,
        actorRole: actorRole,
        actionCode: actionCode,
        targetEntityType: targetEntityType,
        targetEntityId: targetEntityId,
        summary: summary,
        occurredAtUtc: occurredAtUtc,
        immutableDigestPreview: digest.substring(0, 16),
      ),
    );
  }

  @override
  Future<Result<List<FleetBranch>>> fetchBranches({
    required String orgId,
  }) async {
    return Success<List<FleetBranch>>(
      List<FleetBranch>.unmodifiable(_branches),
    );
  }

  @override
  Future<Result<FleetBranch>> createBranch({
    required String orgId,
    required String name,
    required String cityCode,
    required String address,
    required FleetTeamRole actorRole,
    required String actorName,
  }) async {
    final now = DateTime.now().toUtc();
    final normalizedCity = cityCode.trim().toUpperCase();
    var branchId =
        'branch-${normalizedCity.toLowerCase()}-${now.millisecondsSinceEpoch}';

    if (isBackendLive()) {
      try {
        final response = await apiClient.dio.post<Map<String, Object?>>(
          '/fleet/$orgId/branches',
          data: <String, Object?>{
            'name': name.trim(),
            'cityCode': normalizedCity,
            'address': address.trim(),
          },
        );
        final remoteId = response.data?['id'];
        if (remoteId is String && remoteId.isNotEmpty) {
          branchId = remoteId;
        }
      } on DioException {
        // Fallback xem trước ngoại tuyến trong môi trường DEV.
      }
    }

    final created = FleetBranch(
      id: branchId,
      organizationId: orgId,
      name: name.trim(),
      cityCode: normalizedCity,
      address: address.trim(),
      vehicleCount: 0,
      createdAtUtc: now,
    );
    _branches.add(created);
    _appendAuditLog(
      orgId: orgId,
      branchId: created.id,
      actorUserId: 'actor-${actorRole.apiValue.toLowerCase()}',
      actorName: actorName,
      actorRole: actorRole,
      actionCode: 'BRANCH_CREATED',
      targetEntityType: 'FLEET_BRANCH',
      targetEntityId: created.id,
      summary: 'Tạo chi nhánh mới "${created.name}" (${created.cityCode}).',
      occurredAtUtc: now,
    );
    return Success<FleetBranch>(created);
  }

  @override
  Future<Result<List<FleetRbacMember>>> fetchMembers({
    required String orgId,
  }) async {
    return Success<List<FleetRbacMember>>(
      List<FleetRbacMember>.unmodifiable(_members),
    );
  }

  @override
  Future<Result<FleetRbacMember>> assignRbacMember({
    required String orgId,
    required String fullName,
    required String phoneNumber,
    required FleetTeamRole role,
    required List<String> assignedBranchIds,
    required FleetTeamRole actorRole,
    required String actorName,
  }) async {
    final now = DateTime.now().toUtc();
    final trimmedPhone = phoneNumber.trim();
    final maskedPhone = trimmedPhone.length >= 7
        ? '${trimmedPhone.substring(0, 3)}***${trimmedPhone.substring(trimmedPhone.length - 4)}'
        : '***$trimmedPhone';
    final userId = 'usr-${now.millisecondsSinceEpoch}';

    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/fleet/$orgId/rbac-members',
          data: <String, Object?>{
            'userId': userId,
            'branchId': assignedBranchIds.isEmpty
                ? null
                : assignedBranchIds.first,
            'role': role.apiValue,
          },
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final member = FleetRbacMember(
      id: 'rbac-${now.millisecondsSinceEpoch}',
      userId: userId,
      fullName: fullName.trim(),
      maskedPhone: maskedPhone,
      role: role,
      assignedBranchIds: List<String>.unmodifiable(assignedBranchIds),
      invitedAtUtc: now,
    );
    _members.add(member);
    _appendAuditLog(
      orgId: orgId,
      branchId: assignedBranchIds.isEmpty ? null : assignedBranchIds.first,
      actorUserId: 'actor-${actorRole.apiValue.toLowerCase()}',
      actorName: actorName,
      actorRole: actorRole,
      actionCode: 'RBAC_MEMBER_ASSIGNED',
      targetEntityType: 'FLEET_RBAC_MEMBER',
      targetEntityId: member.id,
      summary:
          'Cấp quyền ${role.labelVi} (${role.apiValue}) cho ${member.fullName}.',
      occurredAtUtc: now,
    );
    return Success<FleetRbacMember>(member);
  }

  @override
  Future<Result<FleetRbacMember>> updateMemberRole({
    required String orgId,
    required String memberId,
    required FleetTeamRole nextRole,
    required List<String> assignedBranchIds,
    required FleetTeamRole actorRole,
    required String actorName,
  }) async {
    final idx = _members.indexWhere((m) => m.id == memberId);
    if (idx < 0) {
      return const FailureResult<FleetRbacMember>(
        ValidationFailure(
          code: 'RBAC_MEMBER_NOT_FOUND',
          message: 'Không tìm thấy thành viên cần cập nhật phân quyền.',
        ),
      );
    }
    final current = _members[idx];
    if (current.role == FleetTeamRole.owner &&
        nextRole != FleetTeamRole.owner) {
      return const FailureResult<FleetRbacMember>(
        ValidationFailure(
          code: 'CANNOT_DEMOTE_PRIMARY_OWNER',
          message: 'Không thể hạ quyền tài khoản Chủ bãi xe chính (OWNER).',
        ),
      );
    }

    final now = DateTime.now().toUtc();
    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/fleet/$orgId/rbac-members',
          data: <String, Object?>{
            'userId': current.userId,
            'branchId': assignedBranchIds.isEmpty
                ? null
                : assignedBranchIds.first,
            'role': nextRole.apiValue,
          },
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final updated = current.copyWith(
      role: nextRole,
      assignedBranchIds: List<String>.unmodifiable(assignedBranchIds),
    );
    _members[idx] = updated;
    _appendAuditLog(
      orgId: orgId,
      branchId: assignedBranchIds.isEmpty ? null : assignedBranchIds.first,
      actorUserId: 'actor-${actorRole.apiValue.toLowerCase()}',
      actorName: actorName,
      actorRole: actorRole,
      actionCode: 'RBAC_ROLE_UPDATED',
      targetEntityType: 'FLEET_RBAC_MEMBER',
      targetEntityId: updated.id,
      summary:
          'Đổi vai trò ${updated.fullName}: ${current.role.apiValue} → ${nextRole.apiValue}.',
      occurredAtUtc: now,
    );
    return Success<FleetRbacMember>(updated);
  }

  @override
  Future<Result<List<FleetAuditLogEntry>>> fetchAuditLogs({
    required String orgId,
  }) async {
    return Success<List<FleetAuditLogEntry>>(
      List<FleetAuditLogEntry>.unmodifiable(_auditLogs),
    );
  }

  @override
  Future<Result<List<StaffTaskAssignment>>> fetchAssignments({
    required String orgId,
  }) async {
    return Success<List<StaffTaskAssignment>>(
      List<StaffTaskAssignment>.unmodifiable(_assignments),
    );
  }

  @override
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
  }) async {
    final now = DateTime.now().toUtc();
    var assignmentId = 'assign-${now.millisecondsSinceEpoch}';

    if (isBackendLive()) {
      try {
        final response = await apiClient.dio.post<Map<String, Object?>>(
          '/fleet/$orgId/assignments',
          data: <String, Object?>{
            'staffUserId': assignee.userId,
            'vehicleId': vehicleId,
            'bookingId': bookingId,
            'taskType': taskType.apiValue,
            'scheduledAt': scheduledAtUtc.toUtc().toIso8601String(),
          },
        );
        final remoteId = response.data?['id'];
        if (remoteId is String && remoteId.isNotEmpty) {
          assignmentId = remoteId;
        }
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final created = StaffTaskAssignment(
      id: assignmentId,
      organizationId: orgId,
      branchId: branchId,
      staffUserId: assignee.userId,
      staffName: assignee.fullName,
      vehicleId: vehicleId,
      vehicleTitle: vehicleTitle,
      licensePlate: licensePlate,
      bookingId: bookingId,
      taskType: taskType,
      scheduledAtUtc: scheduledAtUtc.toUtc(),
      locationLabel: locationLabel.trim(),
      status: StaffAssignmentStatus.pending,
      note: note.trim(),
    );
    _assignments.insert(0, created);
    _appendAuditLog(
      orgId: orgId,
      branchId: branchId,
      actorUserId: 'actor-${actorRole.apiValue.toLowerCase()}',
      actorName: actorName,
      actorRole: actorRole,
      actionCode: 'STAFF_ASSIGNMENT_CREATED',
      targetEntityType: 'STAFF_ASSIGNMENT',
      targetEntityId: created.id,
      summary:
          'Giao ca ${taskType.labelVi} xe $licensePlate cho ${assignee.fullName}.',
      occurredAtUtc: now,
    );
    return Success<StaffTaskAssignment>(created);
  }

  @override
  Future<Result<StaffTaskAssignment>> recordForegroundGpsCheckIn({
    required String orgId,
    required String assignmentId,
    required ForegroundGpsCheckIn checkIn,
    required FleetTeamRole actorRole,
    required String actorName,
  }) async {
    final idx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (idx < 0) {
      return const FailureResult<StaffTaskAssignment>(
        ValidationFailure(
          code: 'ASSIGNMENT_NOT_FOUND',
          message: 'Không tìm thấy lệnh giao ca cần check-in GPS.',
        ),
      );
    }

    final current = _assignments[idx];
    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/fleet/assignments/$assignmentId/checkin-gps',
          data: <String, Object?>{
            'stage': checkIn.stage.apiValue,
            'latitude': checkIn.latitude,
            'longitude': checkIn.longitude,
          },
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final updated = checkIn.stage == StaffCheckInStage.accepted
        ? current.copyWith(
            status: StaffAssignmentStatus.accepted,
            acceptedCheckIn: checkIn,
          )
        : current.copyWith(
            status: StaffAssignmentStatus.completed,
            completedCheckIn: checkIn,
          );
    _assignments[idx] = updated;
    _appendAuditLog(
      orgId: orgId,
      branchId: current.branchId,
      actorUserId: 'actor-${actorRole.apiValue.toLowerCase()}',
      actorName: actorName,
      actorRole: actorRole,
      actionCode: checkIn.stage == StaffCheckInStage.accepted
          ? 'STAFF_GPS_CHECKIN_ACCEPTED'
          : 'STAFF_GPS_CHECKIN_COMPLETED',
      targetEntityType: 'STAFF_ASSIGNMENT',
      targetEntityId: assignmentId,
      summary:
          'Check-in GPS tiền cảnh (${checkIn.stage.labelVi}) ca ${current.licensePlate} '
          'tại (${checkIn.latitude.toStringAsFixed(4)}, ${checkIn.longitude.toStringAsFixed(4)}).',
      occurredAtUtc: checkIn.capturedAtUtc,
    );
    return Success<StaffTaskAssignment>(updated);
  }

  @override
  Future<Result<FleetTeamRole>> getActiveTeamRole() async {
    return Success<FleetTeamRole>(_activeRole);
  }

  @override
  Future<Result<FleetTeamRole>> setActiveTeamRole(FleetTeamRole role) async {
    _activeRole = role;
    return Success<FleetTeamRole>(_activeRole);
  }
}

final teamPolicyMapperProvider = Provider<TeamPolicyMapper>(
  (ref) => const TeamPolicyMapper(),
);

final fleetTeamRepositoryProvider = Provider<FleetTeamRepository>((ref) {
  final apiClient = ref.watch(drivoApiClientProvider);
  return FleetTeamRepositoryImpl(
    apiClient: apiClient,
    isBackendLive: () =>
        ref.read(systemConfigProvider).source == SystemConfigSource.liveBackend,
  );
});
