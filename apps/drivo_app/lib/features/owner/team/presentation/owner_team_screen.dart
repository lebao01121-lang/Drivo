import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../../fleet/application/fleet_controller.dart';
import '../../fleet/domain/fleet_role.dart';
import '../application/team_controller.dart';
import '../domain/fleet_team_role.dart';
import '../domain/team_entities.dart';

/// Màn hình Quản trị Đa chi nhánh, 5 vai trò RBAC, Audit Log & Điều phối nhân viên (`/o/team` — WS 3).
class OwnerTeamScreen extends ConsumerStatefulWidget {
  const OwnerTeamScreen({super.key});

  @override
  ConsumerState<OwnerTeamScreen> createState() => _OwnerTeamScreenState();
}

class _OwnerTeamScreenState extends ConsumerState<OwnerTeamScreen> {
  int _selectedSegment = 0;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ownerTeamControllerProvider);
    ref.watch(ownerActiveFleetRoleProvider);
    final controller = ref.read(ownerTeamControllerProvider.notifier);
    final roleController = ref.read(ownerActiveTeamRoleProvider.notifier);
    const rbac = FleetTeamRbacPolicy();
    final activeCaps = rbac.capabilitiesFor(state.activeRole);
    final activeLegacy = rbac.toLegacyFleetRole(state.activeRole);
    final financialLocked = !rbac.canPerform(
      state.activeRole,
      TeamCapability.manageBankSettings,
    );

    return Scaffold(
      backgroundColor: DrivoOwnerTokens.surfaceMuted,
      appBar: AppBar(
        backgroundColor: DrivoOwnerTokens.surfaceWhite,
        surfaceTintColor: Colors.transparent,
        foregroundColor: DrivoOwnerTokens.deepNavy,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Đội ngũ RBAC, Chi nhánh & Giao ca',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: DrivoOwnerTokens.deepNavy,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: DrivoOwnerTokens.cardBorder,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          DrivoSectionCard(
            title: 'Vai trò RBAC 5 cấp hiện tại (Mini-SaaS)',
            subtitle:
                'Quyền kích hoạt: ${activeCaps.length}/${TeamCapability.values.length} chức năng',
            icon: Icons.admin_panel_settings_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    _LegacyRoleBadge(
                      role: activeLegacy,
                      financialLocked: financialLocked,
                    ),
                    if (financialLocked)
                      const _FinancialLockedPill(
                        key: Key('team_active_financial_locked_badge'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: FleetTeamRole.values
                      .map((role) {
                        final isSelected = state.activeRole == role;
                        return ChoiceChip(
                          key: Key('team_role_chip_${role.apiValue}'),
                          selected: isSelected,
                          selectedColor: DrivoOwnerTokens.iceTintBg,
                          backgroundColor: DrivoOwnerTokens.surfaceWhite,
                          checkmarkColor: DrivoOwnerTokens.electricTealDark,
                          side: BorderSide(
                            color: isSelected
                                ? DrivoOwnerTokens.electricTeal
                                : DrivoOwnerTokens.cardBorder,
                          ),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? DrivoOwnerTokens.electricTealDark
                                : DrivoOwnerTokens.deepNavy,
                          ),
                          label: Text(role.labelVi),
                          onSelected: (_) => roleController.switchRole(role),
                        );
                      })
                      .toList(growable: false),
                ),
                const SizedBox(height: 8),
                Text(
                  'Mã vai trò: ${state.activeRole.apiValue} · '
                  'Nhóm tương thích: ${activeLegacy.apiValue}.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: DrivoOwnerTokens.mutedGray,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            key: const Key('team_section_segment'),
            showSelectedIcon: false,
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
                EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              ),
              backgroundColor: WidgetStateProperty.resolveWith<Color?>((
                Set<WidgetState> states,
              ) {
                if (states.contains(WidgetState.selected)) {
                  return DrivoOwnerTokens.deepNavy;
                }
                return DrivoOwnerTokens.surfaceWhite;
              }),
              foregroundColor: WidgetStateProperty.resolveWith<Color?>((
                Set<WidgetState> states,
              ) {
                if (states.contains(WidgetState.selected)) {
                  return DrivoOwnerTokens.surfaceWhite;
                }
                return DrivoOwnerTokens.deepNavy;
              }),
              side: const WidgetStatePropertyAll<BorderSide>(
                BorderSide(color: DrivoOwnerTokens.cardBorder),
              ),
            ),
            segments: const <ButtonSegment<int>>[
              ButtonSegment<int>(
                value: 0,
                label: Text(
                  'Chi nhánh & RBAC',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
              ButtonSegment<int>(
                value: 1,
                label: Text(
                  'Giao ca GPS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
              ButtonSegment<int>(
                value: 2,
                label: Text(
                  'Audit Log',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
            selected: <int>{_selectedSegment},
            onSelectionChanged: (sel) {
              setState(() => _selectedSegment = sel.first);
            },
          ),
          const SizedBox(height: 12),
          OwnerStatusMessageBanner(
            errorMessage: state.errorMessage,
            feedbackMessage: state.feedbackMessage,
          ),
          if (state.isLoading && state.branches.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(
                  color: DrivoOwnerTokens.electricTeal,
                ),
              ),
            )
          else if (_selectedSegment == 0)
            _BranchesAndRbacSection(
              state: state,
              onCreateBranch: (name, cityCode, address) =>
                  controller.createBranch(
                    name: name,
                    cityCode: cityCode,
                    address: address,
                  ),
              onAssignMember: (name, phone, role, branchIds) =>
                  controller.assignRbacMember(
                    fullName: name,
                    phoneNumber: phone,
                    role: role,
                    assignedBranchIds: branchIds,
                  ),
            )
          else if (_selectedSegment == 1)
            _StaffDispatchSection(
              state: state,
              onSelectBranch: controller.selectBranchFilter,
              onDispatchTask:
                  ({
                    required String branchId,
                    required FleetRbacMember assignee,
                    required StaffAssignmentType taskType,
                    required String locationLabel,
                  }) => controller.dispatchStaffTask(
                    branchId: branchId,
                    assignee: assignee,
                    vehicleId: 'veh-hcm-001',
                    vehicleTitle: 'VinFast VF 8 Plus 2025',
                    licensePlate: '51K-882.19',
                    taskType: taskType,
                    scheduledAtUtc: DateTime.now().toUtc().add(
                      const Duration(hours: 3),
                    ),
                    locationLabel: locationLabel,
                  ),
              onForegroundCheckIn: (assignmentId, stage) =>
                  controller.performForegroundGpsCheckIn(
                    assignmentId: assignmentId,
                    stage: stage,
                  ),
            )
          else
            _AuditLogsSection(state: state),
        ],
      ),
    );
  }
}

class _LegacyRoleBadge extends StatelessWidget {
  const _LegacyRoleBadge({required this.role, required this.financialLocked});

  final FleetMemberRole role;
  final bool financialLocked;

  @override
  Widget build(BuildContext context) {
    final isOwner = role == FleetMemberRole.fleetOwner;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: isOwner ? DrivoOwnerTokens.deepNavy : DrivoOwnerTokens.iceTintBg,
        shape: StadiumBorder(
          side: BorderSide(
            color: isOwner
                ? DrivoOwnerTokens.deepNavy
                : DrivoOwnerTokens.electricTeal,
          ),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            isOwner ? Icons.workspace_premium_outlined : Icons.badge_outlined,
            size: 13.5,
            color: isOwner
                ? DrivoOwnerTokens.surfaceWhite
                : DrivoOwnerTokens.electricTealDark,
          ),
          const SizedBox(width: 5),
          Text(
            role.apiValue,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: isOwner
                  ? DrivoOwnerTokens.surfaceWhite
                  : DrivoOwnerTokens.electricTealDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _FinancialLockedPill extends StatelessWidget {
  const _FinancialLockedPill({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: const ShapeDecoration(
        color: DrivoOwnerTokens.warningAmberBg,
        shape: StadiumBorder(
          side: BorderSide(color: DrivoOwnerTokens.warningAmberBorder),
        ),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.lock_outline_rounded,
            size: 13,
            color: DrivoOwnerTokens.warningAmberText,
          ),
          SizedBox(width: 4),
          Text(
            'Khóa tài chính',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: DrivoOwnerTokens.warningAmberText,
            ),
          ),
        ],
      ),
    );
  }
}

class _BranchesAndRbacSection extends StatefulWidget {
  const _BranchesAndRbacSection({
    required this.state,
    required this.onCreateBranch,
    required this.onAssignMember,
  });

  final OwnerTeamState state;
  final Future<Object?> Function(String name, String cityCode, String address)
  onCreateBranch;
  final Future<Object?> Function(
    String fullName,
    String phoneNumber,
    FleetTeamRole role,
    List<String> branchIds,
  )
  onAssignMember;

  @override
  State<_BranchesAndRbacSection> createState() =>
      _BranchesAndRbacSectionState();
}

class _BranchesAndRbacSectionState extends State<_BranchesAndRbacSection> {
  final TextEditingController _branchNameCtrl = TextEditingController();
  final TextEditingController _branchAddressCtrl = TextEditingController();
  final TextEditingController _memberNameCtrl = TextEditingController();
  final TextEditingController _memberPhoneCtrl = TextEditingController();
  String _selectedCity = 'SGN';
  FleetTeamRole _selectedRole = FleetTeamRole.handoverStaff;

  @override
  void dispose() {
    _branchNameCtrl.dispose();
    _branchAddressCtrl.dispose();
    _memberNameCtrl.dispose();
    _memberPhoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const rbac = FleetTeamRbacPolicy();
    final cities = widget.state.policy.supportedCityCodes;
    if (!cities.contains(_selectedCity) && cities.isNotEmpty) {
      _selectedCity = cities.first;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Chi nhánh vận hành (${widget.state.branches.length}/${widget.state.policy.maxBranchesPerOrg})',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: DrivoOwnerTokens.deepNavy,
          ),
        ),
        const SizedBox(height: 8),
        ...widget.state.branches.map(
          (branch) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: DrivoSectionCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: DrivoOwnerTokens.deepNavy,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      branch.cityCode,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: DrivoOwnerTokens.surfaceWhite,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          branch.name,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: DrivoOwnerTokens.deepNavy,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          branch.address,
                          style: const TextStyle(
                            fontSize: 12,
                            color: DrivoOwnerTokens.bodySlate,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DrivoTripStatusPill(
                          label: '${branch.vehicleCount} xe thuộc chi nhánh',
                          tone: DrivoNoticeTone.info,
                          icon: Icons.directions_car_outlined,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (widget.state.canManageBranches) ...<Widget>[
          DrivoSectionCard(
            title: 'Mở chi nhánh mới (SGN / HAN)',
            subtitle: 'Cách ly lịch xe và nhân sự theo từng chi nhánh',
            icon: Icons.add_business_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TextField(
                  key: const Key('team_branch_name_field'),
                  controller: _branchNameCtrl,
                  decoration: DrivoCheckoutTokens.floatingInputDecoration(
                    labelText: 'Tên chi nhánh',
                    hintText: 'VD: Chi nhánh Hà Nội · Tây Hồ',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _selectedCity,
                  isExpanded: true,
                  decoration: DrivoCheckoutTokens.floatingInputDecoration(
                    labelText: 'Thành phố vận hành',
                  ),
                  items: cities
                      .map(
                        (c) => DropdownMenuItem<String>(
                          value: c,
                          child: Text(
                            c == 'HAN' ? 'HAN · Hà Nội' : 'SGN · TP.HCM',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedCity = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('team_branch_address_field'),
                  controller: _branchAddressCtrl,
                  decoration: DrivoCheckoutTokens.floatingInputDecoration(
                    labelText: 'Địa chỉ chi nhánh',
                  ),
                ),
                const SizedBox(height: 14),
                DrivoGradientPillButton(
                  buttonKey: const Key('team_create_branch_btn'),
                  onPressed: widget.state.isSubmitting
                      ? null
                      : () async {
                          await widget.onCreateBranch(
                            _branchNameCtrl.text,
                            _selectedCity,
                            _branchAddressCtrl.text,
                          );
                          _branchNameCtrl.clear();
                          _branchAddressCtrl.clear();
                        },
                  icon: Icons.add_business_outlined,
                  label: 'Tạo chi nhánh',
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'Thành viên đội ngũ RBAC (${widget.state.members.length})',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: DrivoOwnerTokens.deepNavy,
          ),
        ),
        const SizedBox(height: 8),
        ...widget.state.members.map((member) {
          final legacyRole = rbac.toLegacyFleetRole(member.role);
          final isOwnerLevel = legacyRole == FleetMemberRole.fleetOwner;
          final isFinLocked = !rbac.canPerform(
            member.role,
            TeamCapability.manageBankSettings,
          );
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: DrivoSectionCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isOwnerLevel
                              ? DrivoOwnerTokens.deepNavy
                              : DrivoOwnerTokens.iceTintBg,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.badge_outlined,
                          size: 19,
                          color: isOwnerLevel
                              ? DrivoOwnerTokens.surfaceWhite
                              : DrivoOwnerTokens.electricTealDark,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              member.fullName,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: DrivoOwnerTokens.deepNavy,
                              ),
                            ),
                            Text(
                              '${member.role.labelVi} · ${member.maskedPhone}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: DrivoOwnerTokens.bodySlate,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      _LegacyRoleBadge(
                        role: legacyRole,
                        financialLocked: isFinLocked,
                      ),
                      DrivoTripStatusPill(
                        label: member.role.apiValue,
                        tone: isOwnerLevel
                            ? DrivoNoticeTone.emerald
                            : DrivoNoticeTone.info,
                      ),
                      if (isFinLocked) const _FinancialLockedPill(),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
        if (widget.state.canManageTeamRoles) ...<Widget>[
          DrivoSectionCard(
            title: 'Phân quyền thành viên RBAC mới',
            subtitle:
                'Tự động giới hạn truy cập tài chính với nhân sự vận hành',
            icon: Icons.person_add_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TextField(
                  key: const Key('team_member_name_field'),
                  controller: _memberNameCtrl,
                  decoration: DrivoCheckoutTokens.floatingInputDecoration(
                    labelText: 'Họ tên nhân sự',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('team_member_phone_field'),
                  controller: _memberPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: DrivoCheckoutTokens.floatingInputDecoration(
                    labelText: 'Số điện thoại',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<FleetTeamRole>(
                  initialValue: _selectedRole,
                  isExpanded: true,
                  decoration: DrivoCheckoutTokens.floatingInputDecoration(
                    labelText: 'Vai trò RBAC (5 cấp)',
                  ),
                  items: FleetTeamRole.values
                      .map(
                        (r) => DropdownMenuItem<FleetTeamRole>(
                          value: r,
                          child: Text(
                            '${r.labelVi} (${r.apiValue})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedRole = value);
                    }
                  },
                ),
                const SizedBox(height: 14),
                DrivoGradientPillButton(
                  buttonKey: const Key('team_assign_member_btn'),
                  onPressed: widget.state.isSubmitting
                      ? null
                      : () async {
                          final branchIds = widget.state.branches.isEmpty
                              ? const <String>[]
                              : <String>[widget.state.branches.first.id];
                          await widget.onAssignMember(
                            _memberNameCtrl.text,
                            _memberPhoneCtrl.text,
                            _selectedRole,
                            branchIds,
                          );
                          _memberNameCtrl.clear();
                          _memberPhoneCtrl.clear();
                        },
                  icon: Icons.person_add_outlined,
                  label: 'Cấp quyền thành viên',
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _StaffDispatchSection extends StatefulWidget {
  const _StaffDispatchSection({
    required this.state,
    required this.onSelectBranch,
    required this.onDispatchTask,
    required this.onForegroundCheckIn,
  });

  final OwnerTeamState state;
  final ValueChanged<String?> onSelectBranch;
  final Future<Object?> Function({
    required String branchId,
    required FleetRbacMember assignee,
    required StaffAssignmentType taskType,
    required String locationLabel,
  })
  onDispatchTask;
  final Future<Object?> Function(String assignmentId, StaffCheckInStage stage)
  onForegroundCheckIn;

  @override
  State<_StaffDispatchSection> createState() => _StaffDispatchSectionState();
}

class _StaffDispatchSectionState extends State<_StaffDispatchSection> {
  final TextEditingController _locationCtrl = TextEditingController(
    text: 'Khu đô thị Sala, TP. Thủ Đức',
  );
  StaffAssignmentType _taskType = StaffAssignmentType.deliveryCheckIn;

  @override
  void dispose() {
    _locationCtrl.dispose();
    super.dispose();
  }

  DrivoNoticeTone _statusTone(StaffAssignmentStatus status) {
    return switch (status) {
      StaffAssignmentStatus.completed => DrivoNoticeTone.emerald,
      StaffAssignmentStatus.accepted => DrivoNoticeTone.info,
      StaffAssignmentStatus.pending => DrivoNoticeTone.warning,
      StaffAssignmentStatus.cancelled => DrivoNoticeTone.danger,
    };
  }

  @override
  Widget build(BuildContext context) {
    final eligibleStaff = widget.state.members
        .where(
          (m) => const FleetTeamRbacPolicy().canPerform(
            m.role,
            TeamCapability.executeAssignedTaskCheckIn,
          ),
        )
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const DrivoTrustNoticeBanner(
          tone: DrivoNoticeTone.info,
          icon: Icons.my_location_outlined,
          title: 'Định vị Check-in GPS tiền cảnh (Foreground-only)',
          message: 'Chỉ thu thập GPS ở chế độ tiền cảnh đúng lúc nhân viên bấm nhận ca hoặc hoàn tất bàn giao — không chạy định vị nền.',
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              ChoiceChip(
                selected: widget.state.selectedBranchId == null,
                selectedColor: DrivoOwnerTokens.iceTintBg,
                backgroundColor: DrivoOwnerTokens.surfaceWhite,
                checkmarkColor: DrivoOwnerTokens.electricTealDark,
                side: BorderSide(
                  color: widget.state.selectedBranchId == null
                      ? DrivoOwnerTokens.electricTeal
                      : DrivoOwnerTokens.cardBorder,
                ),
                label: const Text('Tất cả chi nhánh'),
                onSelected: (_) => widget.onSelectBranch(null),
              ),
              const SizedBox(width: 8),
              ...widget.state.branches.map((branch) {
                final selected = widget.state.selectedBranchId == branch.id;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    selected: selected,
                    selectedColor: DrivoOwnerTokens.iceTintBg,
                    backgroundColor: DrivoOwnerTokens.surfaceWhite,
                    checkmarkColor: DrivoOwnerTokens.electricTealDark,
                    side: BorderSide(
                      color: selected
                          ? DrivoOwnerTokens.electricTeal
                          : DrivoOwnerTokens.cardBorder,
                    ),
                    label: Text('${branch.cityCode} · ${branch.name}'),
                    onSelected: (_) => widget.onSelectBranch(branch.id),
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (widget.state.canDispatchTasks &&
            eligibleStaff.isNotEmpty &&
            widget.state.branches.isNotEmpty)
          DrivoSectionCard(
            title: 'Giao ca mới cho nhân viên giao nhận',
            subtitle: 'Tự động ghi nhật ký phân công theo chi nhánh',
            icon: Icons.assignment_ind_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                DropdownButtonFormField<StaffAssignmentType>(
                  initialValue: _taskType,
                  isExpanded: true,
                  decoration: DrivoCheckoutTokens.floatingInputDecoration(
                    labelText: 'Loại nhiệm vụ',
                  ),
                  items: StaffAssignmentType.values
                      .map(
                        (t) => DropdownMenuItem<StaffAssignmentType>(
                          value: t,
                          child: Text(
                            t.labelVi,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _taskType = v);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('dispatch_location_field'),
                  controller: _locationCtrl,
                  decoration: DrivoCheckoutTokens.floatingInputDecoration(
                    labelText: 'Địa điểm giao/nhận xe',
                  ),
                ),
                const SizedBox(height: 14),
                DrivoGradientPillButton(
                  buttonKey: const Key('dispatch_create_task_btn'),
                  onPressed: widget.state.isSubmitting
                      ? null
                      : () => widget.onDispatchTask(
                          branchId:
                              widget.state.selectedBranchId ??
                              widget.state.branches.first.id,
                          assignee: eligibleStaff.last,
                          taskType: _taskType,
                          locationLabel: _locationCtrl.text,
                        ),
                  icon: Icons.send_outlined,
                  label: 'Giao ca cho ${eligibleStaff.last.fullName}',
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        ...widget.state.filteredAssignments.map(
          (task) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: DrivoSectionCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        '${task.taskType.labelVi} · ${task.licensePlate}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: DrivoOwnerTokens.deepNavy,
                        ),
                      ),
                      DrivoTripStatusPill(
                        label: task.status.labelVi,
                        tone: _statusTone(task.status),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Nhân viên: ${task.staffName} · Địa điểm: ${task.locationLabel}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: DrivoOwnerTokens.bodySlate,
                    ),
                  ),
                  if (task.acceptedCheckIn != null) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      'Check-in nhận ca (GPS tiền cảnh): '
                      '${task.acceptedCheckIn!.latitude.toStringAsFixed(4)}, '
                      '${task.acceptedCheckIn!.longitude.toStringAsFixed(4)} '
                      'lúc ${formatVietnamDateTime(task.acceptedCheckIn!.capturedAtUtc)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: DrivoOwnerTokens.electricTealDark,
                      ),
                    ),
                  ],
                  if (task.completedCheckIn != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      'Check-in hoàn tất (GPS tiền cảnh): '
                      '${task.completedCheckIn!.latitude.toStringAsFixed(4)}, '
                      '${task.completedCheckIn!.longitude.toStringAsFixed(4)} '
                      'lúc ${formatVietnamDateTime(task.completedCheckIn!.capturedAtUtc)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: DrivoOwnerTokens.emeraldDark,
                      ),
                    ),
                  ],
                  if (widget.state.canExecuteCheckIn &&
                      (task.status == StaffAssignmentStatus.pending ||
                          task.status ==
                              StaffAssignmentStatus.accepted)) ...<Widget>[
                    const SizedBox(height: 10),
                    if (task.status == StaffAssignmentStatus.pending)
                      DrivoGradientPillButton(
                        buttonKey: Key('staff_checkin_accept_${task.id}'),
                        height: 44,
                        onPressed: widget.state.isSubmitting
                            ? null
                            : () => widget.onForegroundCheckIn(
                                task.id,
                                StaffCheckInStage.accepted,
                              ),
                        icon: Icons.location_on_outlined,
                        label: 'Check-in GPS nhận ca',
                      ),
                    if (task.status == StaffAssignmentStatus.accepted)
                      DrivoGradientPillButton(
                        buttonKey: Key('staff_checkin_complete_${task.id}'),
                        height: 44,
                        onPressed: widget.state.isSubmitting
                            ? null
                            : () => widget.onForegroundCheckIn(
                                task.id,
                                StaffCheckInStage.completed,
                              ),
                        icon: Icons.check_circle_outline,
                        label: 'Check-in GPS hoàn tất bàn giao',
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AuditLogsSection extends StatelessWidget {
  const _AuditLogsSection({required this.state});

  final OwnerTeamState state;

  @override
  Widget build(BuildContext context) {
    if (!state.canViewAuditLogs) {
      return DrivoTrustNoticeBanner(
        tone: DrivoNoticeTone.danger,
        icon: Icons.lock_outline_rounded,
        title: 'Không có quyền xem Nhật ký kiểm toán bất biến',
        message:
            'Vai trò ${state.activeRole.labelVi} (${state.activeRole.apiValue}) không có quyền xem '
            'fleet_audit_logs. Chỉ mở cho OWNER, BRANCH_MANAGER và ACCOUNTANT.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Nhật ký kiểm toán bất biến (${state.auditLogs.length} bản ghi · lưu ${state.policy.auditLogRetentionDays} ngày)',
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: DrivoOwnerTokens.deepNavy,
          ),
        ),
        const SizedBox(height: 10),
        ...state.auditLogs.map(
          (log) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: DrivoSectionCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      const Icon(
                        Icons.verified_outlined,
                        size: 16,
                        color: DrivoOwnerTokens.emeraldGreen,
                      ),
                      Text(
                        log.actionCode,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: DrivoOwnerTokens.deepNavy,
                        ),
                      ),
                      DrivoTripStatusPill(
                        label: '${log.actorName} · ${log.actorRole.apiValue}',
                        tone: DrivoNoticeTone.info,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    log.summary,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: DrivoOwnerTokens.bodyDark,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: DrivoOwnerTokens.surfaceMuted,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: DrivoOwnerTokens.cardBorder),
                    ),
                    child: Text(
                      '${formatVietnamDateTime(log.occurredAtUtc)} · SHA-256: ${log.immutableDigestPreview}...',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: DrivoOwnerTokens.mutedGray,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
