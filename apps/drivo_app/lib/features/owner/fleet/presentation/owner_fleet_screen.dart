import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../application/fleet_controller.dart';
import '../domain/fleet_entities.dart';
import '../domain/fleet_role.dart';

/// Màn hình Đội xe, Hồ sơ pháp lý & Tổ chức (`FLEET_OWNER` / `FLEET_STAFF`) (`/o/fleet`).
class OwnerFleetScreen extends ConsumerStatefulWidget {
  const OwnerFleetScreen({super.key});

  @override
  ConsumerState<OwnerFleetScreen> createState() => _OwnerFleetScreenState();
}

class _OwnerFleetScreenState extends ConsumerState<OwnerFleetScreen> {
  int _selectedSegment = 0;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ownerFleetControllerProvider);
    final controller = ref.read(ownerFleetControllerProvider.notifier);
    final roleController = ref.read(ownerActiveFleetRoleProvider.notifier);

    return ColoredBox(
      color: DrivoOwnerTokens.surfaceMuted,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Đội xe & Hồ sơ pháp lý',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: DrivoOwnerTokens.deepNavy,
                    letterSpacing: -0.25,
                    height: 1.25,
                  ),
                ),
              ),
              if (state.canManageVehicles) ...<Widget>[
                const SizedBox(width: 8),
                DrivoGradientPillButton(
                  buttonKey: const Key('add_vehicle_btn'),
                  label: 'Thêm xe',
                  icon: Icons.add_rounded,
                  height: 38,
                  expand: false,
                  onPressed: () => _showAddVehicleSheet(context, controller),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          _FleetSegmentedSwitcher(
            selectedSegment: _selectedSegment,
            onChanged: (segment) {
              setState(() => _selectedSegment = segment);
            },
          ),
          const SizedBox(height: 12),
          OwnerStatusMessageBanner(
            errorMessage: state.errorMessage,
            feedbackMessage: state.feedbackMessage,
          ),
          if (state.isLoading && state.vehicles.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(
                  color: DrivoOwnerTokens.electricTeal,
                ),
              ),
            )
          else if (_selectedSegment == 0)
            ...state.vehicles.map(
              (vehicle) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _VehicleFleetCard(
                  vehicle: vehicle,
                  compliance: state.complianceByVehicleId[vehicle.id],
                  maintenance: state.maintenanceByVehicleId[vehicle.id],
                  canEdit: state.canManageVehicles,
                  onRecordMaintenance: () async {
                    final now = DateTime.now().toUtc();
                    final currentOdo =
                        vehicle.maintenanceSchedule?.currentOdoKm ?? 15000;
                    await controller.recordMaintenance(
                      vehicleId: vehicle.id,
                      schedule: VehicleMaintenanceSchedule(
                        currentOdoKm: currentOdo + 200,
                        nextServiceOdoKm: currentOdo + 5200,
                        nextServiceDueAtUtc: now.add(const Duration(days: 90)),
                        lastServiceAtUtc: now,
                        serviceNote: 'Đã hoàn tất bảo dưỡng định kỳ',
                      ),
                    );
                  },
                ),
              ),
            )
          else
            _FleetOrganizationSection(
              state: state,
              onSwitchRole: roleController.switchFleetRole,
              onInviteStaff: (name, phone) => controller.inviteFleetStaff(
                fullName: name,
                phoneNumber: phone,
              ),
              onRemoveStaff: controller.removeFleetStaff,
            ),
        ],
      ),
    );
  }

  Future<void> _showAddVehicleSheet(
    BuildContext context,
    OwnerFleetController controller,
  ) async {
    final makeCtrl = TextEditingController(text: 'Toyota');
    final modelCtrl = TextEditingController(text: 'Veloz Cross');
    final plateCtrl = TextEditingController(text: '51L-224.89');
    var ownership = VehicleOwnershipType.mortgaged;
    var fuel = VehicleFuelType.gasoline;
    var transmission = VehicleTransmission.automatic;
    var seats = 7;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DrivoOwnerTokens.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final bottomInset = MediaQuery.of(context).viewInsets.bottom;
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: DrivoOwnerTokens.outlineBorder,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: DrivoOwnerTokens.iceTintBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.directions_car_filled_rounded,
                              size: 20,
                              color: DrivoOwnerTokens.electricTealDark,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Đăng ký xe tự lái mới',
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: DrivoOwnerTokens.deepNavy,
                                  ),
                                ),
                                Text(
                                  'Hồ sơ ô tô 4–8 chỗ kèm giấy tờ pháp lý chuẩn kiểm định',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: DrivoOwnerTokens.mutedGray,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: makeCtrl,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Hãng xe',
                          hintText: 'VD: Toyota, VinFast, Mazda',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: modelCtrl,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Dòng xe',
                          hintText: 'VD: Veloz Cross, VF 8 Plus',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: plateCtrl,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Biển số',
                          hintText: 'VD: 51L-224.89',
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<VehicleOwnershipType>(
                        initialValue: ownership,
                        isExpanded: true,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Hình thức sở hữu pháp lý',
                        ),
                        items: VehicleOwnershipType.values
                            .map(
                              (o) => DropdownMenuItem<VehicleOwnershipType>(
                                value: o,
                                child: Text(
                                  o.labelVi,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(growable: false),
                        onChanged: (v) {
                          if (v != null) {
                            setSheetState(() => ownership = v);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<VehicleFuelType>(
                        initialValue: fuel,
                        isExpanded: true,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Nhiên liệu / Năng lượng',
                        ),
                        items: VehicleFuelType.values
                            .map(
                              (f) => DropdownMenuItem<VehicleFuelType>(
                                value: f,
                                child: Text(
                                  f.labelVi,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(growable: false),
                        onChanged: (v) {
                          if (v != null) {
                            setSheetState(() => fuel = v);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: DropdownButtonFormField<VehicleTransmission>(
                              initialValue: transmission,
                              isExpanded: true,
                              decoration:
                                  DrivoCheckoutTokens.floatingInputDecoration(
                                    labelText: 'Hộp số',
                                  ),
                              items: VehicleTransmission.values
                                  .map(
                                    (t) =>
                                        DropdownMenuItem<VehicleTransmission>(
                                          value: t,
                                          child: Text(
                                            t.labelVi,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                  )
                                  .toList(growable: false),
                              onChanged: (v) {
                                if (v != null) {
                                  setSheetState(() => transmission = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              initialValue: seats,
                              isExpanded: true,
                              decoration:
                                  DrivoCheckoutTokens.floatingInputDecoration(
                                    labelText: 'Số chỗ (4–8 chỗ)',
                                  ),
                              items: const <int>[4, 5, 7, 8]
                                  .map(
                                    (s) => DropdownMenuItem<int>(
                                      value: s,
                                      child: Text('$s chỗ'),
                                    ),
                                  )
                                  .toList(growable: false),
                              onChanged: (v) {
                                if (v != null) {
                                  setSheetState(() => seats = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: DrivoOwnerTokens.deepNavy,
                                side: const BorderSide(
                                  color: DrivoOwnerTokens.outlineBorder,
                                ),
                                shape: const StadiumBorder(),
                                minimumSize: const Size(0, 46),
                              ),
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              child: const Text('Hủy'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: DrivoGradientPillButton(
                              label: 'Gửi kiểm định',
                              icon: Icons.verified_outlined,
                              height: 46,
                              onPressed: () async {
                                final now = DateTime.now().toUtc();
                                final docs = <VehicleLegalDocument>[
                                  const VehicleLegalDocument(
                                    id: 'new-reg',
                                    type: VehicleLegalDocType.registration,
                                    documentNumberMasked: 'CV-NEW',
                                    uploaded: true,
                                  ),
                                  VehicleLegalDocument(
                                    id: 'new-insp',
                                    type: VehicleLegalDocType
                                        .inspectionCertificate,
                                    documentNumberMasked: 'DK-NEW',
                                    uploaded: true,
                                    expiresAtUtc: now.add(
                                      const Duration(days: 300),
                                    ),
                                  ),
                                  VehicleLegalDocument(
                                    id: 'new-tnds',
                                    type: VehicleLegalDocType.tndsInsurance,
                                    documentNumberMasked: 'TNDS-NEW',
                                    uploaded: true,
                                    expiresAtUtc: now.add(
                                      const Duration(days: 300),
                                    ),
                                  ),
                                  if (ownership ==
                                      VehicleOwnershipType.mortgaged)
                                    VehicleLegalDocument(
                                      id: 'new-bank',
                                      type: VehicleLegalDocType
                                          .bankMortgageReceipt,
                                      documentNumberMasked: 'BNTC-NEW',
                                      uploaded: true,
                                      expiresAtUtc: now.add(
                                        const Duration(days: 180),
                                      ),
                                    ),
                                  if (ownership ==
                                      VehicleOwnershipType.authorized)
                                    VehicleLegalDocument(
                                      id: 'new-auth',
                                      type: VehicleLegalDocType
                                          .notarizedAuthorization,
                                      documentNumberMasked: 'UQCC-NEW',
                                      uploaded: true,
                                      expiresAtUtc: now.add(
                                        const Duration(days: 180),
                                      ),
                                    ),
                                  if (ownership ==
                                      VehicleOwnershipType.corporate)
                                    const VehicleLegalDocument(
                                      id: 'new-corp',
                                      type: VehicleLegalDocType
                                          .corporateBusinessLicense,
                                      documentNumberMasked: 'GPKD-NEW',
                                      uploaded: true,
                                    ),
                                ];
                                final vehicle = OwnerVehicle(
                                  id: 'veh-${now.millisecondsSinceEpoch}',
                                  licensePlate: plateCtrl.text,
                                  make: makeCtrl.text,
                                  model: modelCtrl.text,
                                  year: 2025,
                                  transmission: transmission,
                                  fuelType: fuel,
                                  seats: seats,
                                  batteryCapacityKwh: fuel == VehicleFuelType.ev
                                      ? 75.0
                                      : null,
                                  ownershipType: ownership,
                                  approvalStatus:
                                      VehicleApprovalStatus.pendingReview,
                                  legalDocuments: docs,
                                  deliveryConfig: const VehicleDeliveryConfig(
                                    enabled: true,
                                    maxRadiusKm: 10,
                                    feePerKm: Money.vnd(15000),
                                    freeRadiusKm: 2,
                                  ),
                                  dailyBaseRate: const Money.vnd(950000),
                                  calendarHealthScore: 90,
                                  instantBookEnabled: false,
                                );
                                await controller.submitNewVehicle(vehicle);
                                if (sheetContext.mounted) {
                                  Navigator.of(sheetContext).pop();
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    makeCtrl.dispose();
    modelCtrl.dispose();
    plateCtrl.dispose();
  }
}

class _FleetSegmentedSwitcher extends StatelessWidget {
  const _FleetSegmentedSwitcher({
    required this.selectedSegment,
    required this.onChanged,
  });

  final int selectedSegment;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: DrivoOwnerTokens.surfaceWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DrivoOwnerTokens.cardBorder),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SegmentButton(
              selected: selectedSegment == 0,
              icon: Icons.directions_car_outlined,
              label: 'Đội xe & Pháp lý',
              onTap: () => onChanged(0),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentButton(
              selected: selectedSegment == 1,
              icon: Icons.groups_outlined,
              label: 'Tổ chức & Nhân viên',
              onTap: () => onChanged(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? DrivoOwnerTokens.iceTintBg : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                icon,
                size: 16,
                color: selected
                    ? DrivoOwnerTokens.electricTealDark
                    : DrivoOwnerTokens.mutedGray,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected
                        ? DrivoOwnerTokens.deepNavy
                        : DrivoOwnerTokens.bodySlate,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VehicleFleetCard extends StatelessWidget {
  const _VehicleFleetCard({
    required this.vehicle,
    required this.compliance,
    required this.maintenance,
    required this.canEdit,
    required this.onRecordMaintenance,
  });

  final OwnerVehicle vehicle;
  final VehicleComplianceReport? compliance;
  final MaintenanceReminderStatus? maintenance;
  final bool canEdit;
  final VoidCallback onRecordMaintenance;

  DrivoCarIllustrationKind _resolveCarKind() {
    final normalized = '${vehicle.make} ${vehicle.model}'.toLowerCase();
    if (normalized.contains('vf 3') || normalized.contains('vf3')) {
      return DrivoCarIllustrationKind.vf3YellowMiniSuv;
    }
    if (vehicle.isElectricVehicle ||
        normalized.contains('vinfast') ||
        normalized.contains('vf ')) {
      return DrivoCarIllustrationKind.vf6BlueSuv;
    }
    return DrivoCarIllustrationKind.cx5WhiteCrossover;
  }

  ({Color bg, Color border, Color fg}) _expiryColors(
    DocumentExpiryAlertLevel level,
  ) => switch (level) {
    DocumentExpiryAlertLevel.ok => (
      bg: DrivoOwnerTokens.emeraldSoftBg,
      border: DrivoOwnerTokens.emeraldSoftBorder,
      fg: DrivoOwnerTokens.emeraldDark,
    ),
    DocumentExpiryAlertLevel.alert30Days ||
    DocumentExpiryAlertLevel.alert15Days ||
    DocumentExpiryAlertLevel.alert7Days => (
      bg: DrivoOwnerTokens.warningAmberBg,
      border: DrivoOwnerTokens.warningAmberBorder,
      fg: DrivoOwnerTokens.warningAmberText,
    ),
    DocumentExpiryAlertLevel.expiredAutoHidden => (
      bg: DrivoOwnerTokens.dangerSoftBg,
      border: DrivoOwnerTokens.dangerSoftBorder,
      fg: DrivoOwnerTokens.dangerRed,
    ),
  };

  String _formatDocPillLabel({
    required String prefix,
    required DocumentExpiryAlertLevel level,
    required int? daysRemaining,
  }) {
    if (level == DocumentExpiryAlertLevel.expiredAutoHidden) {
      return '$prefix: Hết hạn';
    }
    if (daysRemaining != null && daysRemaining <= 30) {
      return '$prefix: Còn $daysRemaining ngày';
    }
    return '$prefix: ${level.labelVi}';
  }

  @override
  Widget build(BuildContext context) {
    final inspectionLevel =
        compliance?.inspectionAlertLevel ?? DocumentExpiryAlertLevel.ok;
    final tndsLevel = compliance?.tndsAlertLevel ?? DocumentExpiryAlertLevel.ok;
    final inspectionColors = _expiryColors(inspectionLevel);
    final tndsColors = _expiryColors(tndsLevel);
    final hasBankReceipt = vehicle.legalDocuments.any(
      (doc) =>
          doc.type == VehicleLegalDocType.bankMortgageReceipt && doc.uploaded,
    );

    return DrivoSectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DrivoVehicleGalleryArtwork(
                carKind: _resolveCarKind(),
                angle: DrivoVehicleGalleryAngle.frontThreeQuarter,
                width: 96,
                height: 64,
                borderRadius: BorderRadius.circular(10),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${vehicle.displayTitle} · ${vehicle.licensePlate}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: DrivoOwnerTokens.deepNavy,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 5),
                    if (vehicle.autoHidden)
                      DecoratedBox(
                        key: Key('auto_hide_badge_${vehicle.id}'),
                        decoration: const ShapeDecoration(
                          color: DrivoOwnerTokens.dangerSoftBg,
                          shape: StadiumBorder(
                            side: BorderSide(
                              color: DrivoOwnerTokens.dangerSoftBorder,
                            ),
                          ),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          child: Text(
                            'Tự động ẩn xe',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: DrivoOwnerTokens.dangerRed,
                            ),
                          ),
                        ),
                      )
                    else
                      DecoratedBox(
                        decoration: ShapeDecoration(
                          color:
                              vehicle.approvalStatus ==
                                  VehicleApprovalStatus.approved
                              ? DrivoOwnerTokens.emeraldSoftBg
                              : DrivoOwnerTokens.warningAmberBg,
                          shape: StadiumBorder(
                            side: BorderSide(
                              color:
                                  vehicle.approvalStatus ==
                                      VehicleApprovalStatus.approved
                                  ? DrivoOwnerTokens.emeraldSoftBorder
                                  : DrivoOwnerTokens.warningAmberBorder,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          child: Text(
                            vehicle.approvalStatus.labelVi,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color:
                                  vehicle.approvalStatus ==
                                      VehicleApprovalStatus.approved
                                  ? DrivoOwnerTokens.emeraldDark
                                  : DrivoOwnerTokens.warningAmberText,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 5),
                    Text(
                      '${vehicle.seats} chỗ · ${vehicle.transmission.labelVi} · ${vehicle.fuelType.labelVi}'
                      '${vehicle.batteryCapacityKwh != null ? ' (${vehicle.batteryCapacityKwh} kWh)' : ''}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: DrivoOwnerTokens.bodySlate,
                        fontWeight: FontWeight.w500,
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
              _LegalStatusPill(
                icon: Icons.fact_check_outlined,
                label: _formatDocPillLabel(
                  prefix: 'Đăng kiểm',
                  level: inspectionLevel,
                  daysRemaining: compliance?.inspectionDaysRemaining,
                ),
                bg: inspectionColors.bg,
                border: inspectionColors.border,
                fg: inspectionColors.fg,
              ),
              _LegalStatusPill(
                icon: Icons.shield_outlined,
                label: _formatDocPillLabel(
                  prefix: 'TNDS',
                  level: tndsLevel,
                  daysRemaining: compliance?.tndsDaysRemaining,
                ),
                bg: tndsColors.bg,
                border: tndsColors.border,
                fg: tndsColors.fg,
              ),
              _LegalStatusPill(
                icon: vehicle.ownershipType == VehicleOwnershipType.mortgaged
                    ? Icons.account_balance_outlined
                    : Icons.assignment_ind_outlined,
                label: vehicle.ownershipType == VehicleOwnershipType.mortgaged
                    ? (hasBankReceipt
                          ? 'Thế chấp NH: Đã có biên nhận'
                          : 'Thế chấp NH: Thiếu biên nhận')
                    : vehicle.ownershipType.labelVi,
                bg:
                    vehicle.ownershipType == VehicleOwnershipType.mortgaged &&
                        !hasBankReceipt
                    ? DrivoOwnerTokens.dangerSoftBg
                    : DrivoOwnerTokens.iceTintBg,
                border:
                    vehicle.ownershipType == VehicleOwnershipType.mortgaged &&
                        !hasBankReceipt
                    ? DrivoOwnerTokens.dangerSoftBorder
                    : const Color(0xFF99E2EE),
                fg:
                    vehicle.ownershipType == VehicleOwnershipType.mortgaged &&
                        !hasBankReceipt
                    ? DrivoOwnerTokens.dangerRed
                    : DrivoOwnerTokens.electricTealDark,
              ),
            ],
          ),
          if (vehicle.isElectricVehicle) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: DrivoOwnerTokens.iceTintBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF99E2EE)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.bolt_rounded,
                    size: 16,
                    color: DrivoOwnerTokens.electricTealDark,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Lưu ý EV (BR-13): Khai báo dung lượng pin chuẩn để đối soát ΔSoC; không gắn nhãn sạc miễn phí.',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: DrivoOwnerTokens.deepNavy,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (compliance != null &&
              compliance!.alertMessages.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            ...compliance!.alertMessages.map(
              (msg) => Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: DrivoOwnerTokens.dangerSoftBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: DrivoOwnerTokens.dangerSoftBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.warning_amber_rounded,
                        size: 15,
                        color: DrivoOwnerTokens.dangerRed,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        msg,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: DrivoOwnerTokens.dangerRed,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: DrivoOwnerTokens.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: DrivoOwnerTokens.cardBorder),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.local_shipping_outlined,
                  size: 15,
                  color: DrivoOwnerTokens.electricTealDark,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    vehicle.deliveryConfig.enabled
                        ? 'Giao xe GPS ≤ ${vehicle.deliveryConfig.maxRadiusKm} km (${vehicle.deliveryConfig.feePerKm.format()}/km)'
                        : 'Chưa bật giao xe tận nơi',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: DrivoOwnerTokens.bodyDark,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Health ${vehicle.calendarHealthScore.toStringAsFixed(0)}/100',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: DrivoOwnerTokens.emeraldDark,
                  ),
                ),
              ],
            ),
          ),
          if (maintenance != null) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: maintenance!.isOverdue
                    ? DrivoOwnerTokens.dangerSoftBg
                    : maintenance!.isDueSoon
                    ? DrivoOwnerTokens.warningAmberBg
                    : DrivoOwnerTokens.surfaceMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: maintenance!.isOverdue
                      ? DrivoOwnerTokens.dangerSoftBorder
                      : maintenance!.isDueSoon
                      ? DrivoOwnerTokens.warningAmberBorder
                      : DrivoOwnerTokens.cardBorder,
                ),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.build_circle_outlined,
                    size: 17,
                    color: maintenance!.isOverdue
                        ? DrivoOwnerTokens.dangerRed
                        : maintenance!.isDueSoon
                        ? DrivoOwnerTokens.warningAmberText
                        : DrivoOwnerTokens.electricTealDark,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Bảo dưỡng: ${maintenance!.summaryMessage}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: maintenance!.isOverdue
                            ? DrivoOwnerTokens.dangerRed
                            : maintenance!.isDueSoon
                            ? DrivoOwnerTokens.warningAmberText
                            : DrivoOwnerTokens.bodySlate,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: DrivoOwnerTokens.surfaceWhite,
                      foregroundColor: DrivoOwnerTokens.electricTealDark,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: const StadiumBorder(
                        side: BorderSide(color: Color(0xFF99E2EE)),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: onRecordMaintenance,
                    child: const Text('Ghi nhận'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LegalStatusPill extends StatelessWidget {
  const _LegalStatusPill({
    required this.icon,
    required this.label,
    required this.bg,
    required this.border,
    required this.fg,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color border;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: bg,
        shape: StadiumBorder(side: BorderSide(color: border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FleetOrganizationSection extends StatefulWidget {
  const _FleetOrganizationSection({
    required this.state,
    required this.onSwitchRole,
    required this.onInviteStaff,
    required this.onRemoveStaff,
  });

  final OwnerFleetState state;
  final Future<void> Function(FleetMemberRole role) onSwitchRole;
  final Future<Object?> Function(String fullName, String phoneNumber)
  onInviteStaff;
  final Future<Object?> Function(String memberId) onRemoveStaff;

  @override
  State<_FleetOrganizationSection> createState() =>
      _FleetOrganizationSectionState();
}

class _FleetOrganizationSectionState extends State<_FleetOrganizationSection> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final org = widget.state.organization;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DrivoSectionCard(
          title: org?.name ?? 'Tổ chức / Đội xe MVP',
          subtitle: 'Phân quyền tách bạch giữa Chủ bãi xe (FLEET_OWNER) & Nhân viên giao nhận (FLEET_STAFF)',
          icon: Icons.apartment_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Text(
                'MVP hỗ trợ 2 vai trò: Chủ bãi xe (FLEET_OWNER) toàn quyền và Nhân viên giao nhận (FLEET_STAFF) '
                'chỉ xem/cập nhật Lịch xe & thực hiện Check-in/Check-out (khóa giá, thu nhập, thuế & ngân hàng).',
                style: TextStyle(
                  fontSize: 12.5,
                  color: DrivoOwnerTokens.bodySlate,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<FleetMemberRole>(
                key: const Key('fleet_role_switcher'),
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith<Color?>((
                    states,
                  ) {
                    if (states.contains(WidgetState.selected)) {
                      return DrivoOwnerTokens.iceTintBg;
                    }
                    return DrivoOwnerTokens.surfaceWhite;
                  }),
                  foregroundColor: const WidgetStatePropertyAll<Color>(
                    DrivoOwnerTokens.deepNavy,
                  ),
                  side: const WidgetStatePropertyAll<BorderSide>(
                    BorderSide(color: DrivoOwnerTokens.outlineBorder),
                  ),
                ),
                segments: const <ButtonSegment<FleetMemberRole>>[
                  ButtonSegment<FleetMemberRole>(
                    value: FleetMemberRole.fleetOwner,
                    label: Text('FLEET_OWNER'),
                  ),
                  ButtonSegment<FleetMemberRole>(
                    value: FleetMemberRole.fleetStaff,
                    label: Text('FLEET_STAFF'),
                  ),
                ],
                selected: <FleetMemberRole>{widget.state.activeRole},
                onSelectionChanged: (selected) {
                  widget.onSwitchRole(selected.first);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (org != null)
          ...org.members.map(
            (member) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: DrivoSectionCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: member.role == FleetMemberRole.fleetOwner
                            ? DrivoOwnerTokens.iceTintBg
                            : DrivoOwnerTokens.surfaceMuted,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: member.role == FleetMemberRole.fleetOwner
                              ? const Color(0xFF99E2EE)
                              : DrivoOwnerTokens.cardBorder,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        member.role == FleetMemberRole.fleetOwner
                            ? Icons.star_rounded
                            : Icons.person_outline_rounded,
                        size: 20,
                        color: member.role == FleetMemberRole.fleetOwner
                            ? DrivoOwnerTokens.electricTealDark
                            : DrivoOwnerTokens.bodySlate,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            member.fullName,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: DrivoOwnerTokens.deepNavy,
                            ),
                          ),
                          const SizedBox(height: 2),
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
                    const SizedBox(width: 8),
                    if (widget.state.canManageStaff &&
                        member.role == FleetMemberRole.fleetStaff)
                      IconButton(
                        tooltip: 'Gỡ nhân viên',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: DrivoOwnerTokens.dangerRed,
                        ),
                        onPressed: () => widget.onRemoveStaff(member.id),
                      )
                    else
                      DecoratedBox(
                        decoration: const ShapeDecoration(
                          color: DrivoOwnerTokens.iceTintBg,
                          shape: StadiumBorder(
                            side: BorderSide(color: Color(0xFF99E2EE)),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          child: Text(
                            member.role.apiValue,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: DrivoOwnerTokens.electricTealDark,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        if (widget.state.canManageStaff) ...<Widget>[
          const SizedBox(height: 4),
          DrivoSectionCard(
            title: 'Mời Nhân viên giao nhận (FLEET_STAFF)',
            subtitle:
                'Cấp quyền Lịch xe & Check-in/Check-out không thấy tài chính',
            icon: Icons.person_add_alt_1_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextField(
                  key: const Key('invite_staff_name_field'),
                  controller: _nameCtrl,
                  decoration: DrivoCheckoutTokens.floatingInputDecoration(
                    labelText: 'Họ tên nhân viên',
                    hintText: 'VD: Nguyễn Văn B',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('invite_staff_phone_field'),
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: DrivoCheckoutTokens.floatingInputDecoration(
                    labelText: 'Số điện thoại',
                    hintText: 'VD: 0909123456',
                  ),
                ),
                const SizedBox(height: 14),
                DrivoGradientPillButton(
                  buttonKey: const Key('invite_staff_submit_btn'),
                  label: 'Thêm FLEET_STAFF',
                  icon: Icons.person_add_alt_1_rounded,
                  height: 46,
                  onPressed: () async {
                    await widget.onInviteStaff(_nameCtrl.text, _phoneCtrl.text);
                    _nameCtrl.clear();
                    _phoneCtrl.clear();
                  },
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
