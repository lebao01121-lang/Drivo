import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../application/holiday_deposit_controller.dart';
import '../domain/holiday_deposit_entities.dart';

/// Màn hình Ký quỹ cam kết Lễ Tết qua TGTT (`/o/holiday-deposit` — BR-02 / Sprint 6).
///
/// Chủ xe bắt buộc có Ký quỹ cam kết gửi tại đối tác TGTT để mở lịch cho thuê dịp Lễ Tết.
/// Khóa truy cập đối với `FLEET_STAFF`.
class OwnerHolidayDepositScreen extends ConsumerWidget {
  const OwnerHolidayDepositScreen({super.key});

  PreferredSizeWidget _buildAppBar({required String title}) {
    return AppBar(
      backgroundColor: DrivoOwnerTokens.surfaceWhite,
      surfaceTintColor: Colors.transparent,
      foregroundColor: DrivoOwnerTokens.deepNavy,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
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
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(holidayDepositControllerProvider);
    final controller = ref.read(holidayDepositControllerProvider.notifier);

    if (!state.canManageHolidayDeposit) {
      return Scaffold(
        backgroundColor: DrivoOwnerTokens.surfaceMuted,
        appBar: _buildAppBar(title: 'Ký quỹ cam kết Lễ Tết'),
        body: const FleetStaffRestrictedCard(
          moduleName: 'Ký quỹ cam kết Lễ Tết qua TGTT',
        ),
      );
    }

    final totalHeldVnd = state.deposits.fold<int>(
      0,
      (sum, item) => sum + item.heldAmount.amount,
    );
    final activePeriodsCount = state.deposits
        .where((d) => d.status == HolidayDepositStatus.activeHeldAtTgtt)
        .length;

    return Scaffold(
      backgroundColor: DrivoOwnerTokens.surfaceMuted,
      appBar: _buildAppBar(title: 'Ký quỹ cam kết Lễ Tết (BR-02)'),
      body: state.isLoading && state.deposits.isEmpty
          ? const Center(
              child: CircularProgressIndicator(
                color: DrivoOwnerTokens.electricTeal,
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                DrivoOwnerHeroBalanceCard(
                  key: const Key('holiday_deposit_hero_card'),
                  title: 'Ký quỹ cam kết Lễ Tết đang giữ tại TGTT',
                  amountLabel: Money.vnd(totalHeldVnd).format(),
                  subtitle:
                      'Tiền ký quỹ lưu tại tài khoản đảm bảo TGTT được NHNN cấp phép — '
                      'tự động hoàn về TK chính chủ sau ${state.policy.releaseDaysAfterHoliday} ngày kết thúc kỳ lễ.',
                  secondaryLabel: 'Kỳ lễ đủ điều kiện mở lịch',
                  secondaryValue:
                      '$activePeriodsCount/${state.deposits.length} kỳ',
                  trailing: const DrivoTripStatusPill(
                    label: 'TGTT · BR-02',
                    tone: DrivoNoticeTone.emerald,
                    icon: Icons.verified_user_rounded,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    _DepositTierPill(
                      icon: Icons.directions_car_outlined,
                      label:
                          'Mức ký quỹ: ${state.policy.requiredDepositPerVehicle.format()}/xe',
                      bgColor: DrivoOwnerTokens.iceTintBg,
                      fgColor: DrivoOwnerTokens.electricTealDark,
                      borderColor: const Color(0xFF99E2EE),
                    ),
                    _DepositTierPill(
                      icon: Icons.gavel_outlined,
                      label:
                          'Trần bồi thường BR-02: ${state.policy.ownerCancelPenaltyCap.format()}',
                      bgColor: DrivoOwnerTokens.warningAmberBg,
                      fgColor: DrivoOwnerTokens.warningAmberText,
                      borderColor: DrivoOwnerTokens.warningAmberBorder,
                    ),
                    _DepositTierPill(
                      icon: Icons.event_available_outlined,
                      label:
                          'Hoàn tự động sau ${state.policy.releaseDaysAfterHoliday} ngày',
                      bgColor: DrivoOwnerTokens.emeraldSoftBg,
                      fgColor: DrivoOwnerTokens.emeraldDark,
                      borderColor: DrivoOwnerTokens.emeraldSoftBorder,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const DrivoTrustNoticeBanner(
                  tone: DrivoNoticeTone.info,
                  icon: Icons.account_balance_outlined,
                  title: 'Chính sách mở lịch Lễ Tết minh bạch qua TGTT',
                  message:
                      'Chỉ mở lịch Lễ Tết khi trạng thái ký quỹ đã xác nhận IPN từ đối tác TGTT '
                      '(không giữ tại tài khoản sàn).',
                ),
                const SizedBox(height: 12),
                OwnerStatusMessageBanner(
                  errorMessage: state.errorMessage,
                  feedbackMessage: state.feedbackMessage,
                ),
                ...state.deposits.map((deposit) {
                  final eligibility = state.eligibilityByDepositId[deposit.id];
                  return _HolidayDepositCard(
                    deposit: deposit,
                    eligibility: eligibility,
                    isSubmitting: state.isSubmitting,
                    onInitiateDeposit: () => controller.initiateDeposit(
                      periodId: deposit.period.id,
                      vehicleCount: deposit.vehicleCount,
                    ),
                    onConfirmSandboxIpn: () =>
                        controller.confirmSandboxDepositIpn(deposit.id),
                    onToggleCalendar: (open) =>
                        controller.toggleHolidayCalendar(
                          depositId: deposit.id,
                          open: open,
                        ),
                    onRequestRefund: () => controller.requestRefund(deposit.id),
                  );
                }),
              ],
            ),
    );
  }
}

class _DepositTierPill extends StatelessWidget {
  const _DepositTierPill({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.fgColor,
    required this.borderColor,
  });

  final IconData icon;
  final String label;
  final Color bgColor;
  final Color fgColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: ShapeDecoration(
        color: bgColor,
        shape: StadiumBorder(side: BorderSide(color: borderColor)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: fgColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: fgColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HolidayDepositCard extends StatelessWidget {
  const _HolidayDepositCard({
    required this.deposit,
    required this.eligibility,
    required this.isSubmitting,
    required this.onInitiateDeposit,
    required this.onConfirmSandboxIpn,
    required this.onToggleCalendar,
    required this.onRequestRefund,
  });

  final HolidayCommitmentDeposit deposit;
  final HolidayCalendarEligibility? eligibility;
  final bool isSubmitting;
  final VoidCallback onInitiateDeposit;
  final VoidCallback onConfirmSandboxIpn;
  final ValueChanged<bool> onToggleCalendar;
  final VoidCallback onRequestRefund;

  DrivoNoticeTone _statusTone(HolidayDepositStatus status) {
    return switch (status) {
      HolidayDepositStatus.activeHeldAtTgtt => DrivoNoticeTone.emerald,
      HolidayDepositStatus.pendingIpn => DrivoNoticeTone.warning,
      HolidayDepositStatus.partiallyDeducted => DrivoNoticeTone.danger,
      HolidayDepositStatus.notDeposited => DrivoNoticeTone.info,
      HolidayDepositStatus.refunded => DrivoNoticeTone.info,
    };
  }

  @override
  Widget build(BuildContext context) {
    final canOpen = eligibility?.canOpenHolidayCalendar ?? false;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DrivoSectionCard(
        title: deposit.period.name,
        subtitle:
            '${formatVietnamDate(deposit.period.startAtUtc)} – ${formatVietnamDate(deposit.period.endAtUtc)} · '
            '${deposit.vehicleCount} xe đăng ký',
        icon: Icons.celebration_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            DrivoTripStatusPill(
              label: deposit.status.labelVi,
              tone: _statusTone(deposit.status),
            ),
            const SizedBox(height: 10),
            Text(
              'Tài khoản TGTT: ${deposit.tgttAccountReference}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: DrivoOwnerTokens.mutedGray,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: DrivoOwnerKpiTile(
                    label: 'Yêu cầu ký quỹ',
                    value: deposit.requiredAmount.format(),
                    icon: Icons.savings_outlined,
                    accentColor: DrivoOwnerTokens.deepNavy,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DrivoOwnerKpiTile(
                    label: 'Đang giữ TGTT',
                    value: deposit.heldAmount.format(),
                    icon: Icons.verified_outlined,
                    accentColor: canOpen
                        ? DrivoOwnerTokens.emeraldGreen
                        : DrivoOwnerTokens.electricTeal,
                  ),
                ),
              ],
            ),
            if (eligibility != null) ...<Widget>[
              const SizedBox(height: 10),
              DrivoTrustNoticeBanner(
                tone: canOpen
                    ? DrivoNoticeTone.emerald
                    : DrivoNoticeTone.warning,
                title: canOpen
                    ? 'Đủ điều kiện mở lịch Lễ Tết'
                    : 'Chưa đủ điều kiện mở lịch Lễ Tết',
                message: eligibility!.reasonMessage,
              ),
            ],
            if (deposit.status == HolidayDepositStatus.pendingIpn &&
                deposit.vietQrPayload != null) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: DrivoOwnerTokens.surfaceMuted,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: DrivoOwnerTokens.electricTeal,
                    width: 1.2,
                  ),
                ),
                child: Column(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: DrivoOwnerTokens.surfaceWhite,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: DrivoOwnerTokens.cardBorder),
                      ),
                      child: QrImageView(
                        data: deposit.vietQrPayload!,
                        size: 156,
                        backgroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Quét VietQR nộp ký quỹ vào TGTT · Chờ xác nhận IPN',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: DrivoOwnerTokens.deepNavy,
                      ),
                    ),
                    const SizedBox(height: 10),
                    DrivoGradientPillButton(
                      buttonKey: Key('confirm_holiday_ipn_${deposit.id}'),
                      onPressed: onConfirmSandboxIpn,
                      icon: Icons.check_circle_outline_rounded,
                      label: 'Xác nhận IPN TGTT (Sandbox)',
                    ),
                  ],
                ),
              ),
            ],
            const Divider(height: 22, color: DrivoOwnerTokens.cardBorder),
            SwitchListTile(
              key: Key('holiday_calendar_switch_${deposit.id}'),
              contentPadding: EdgeInsets.zero,
              activeThumbColor: DrivoOwnerTokens.emeraldGreen,
              title: const Text(
                'Mở lịch cho thuê dịp Lễ Tết này',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: DrivoOwnerTokens.deepNavy,
                ),
              ),
              subtitle: Text(
                deposit.period.calendarOpen
                    ? 'Đang mở lịch Lễ Tết cho khách đặt xe.'
                    : 'Cần hoàn tất ký quỹ TGTT trước khi mở lịch.',
                style: const TextStyle(
                  fontSize: 12,
                  color: DrivoOwnerTokens.bodySlate,
                ),
              ),
              value: deposit.period.calendarOpen,
              onChanged: onToggleCalendar,
            ),
            if (deposit.status ==
                HolidayDepositStatus.notDeposited) ...<Widget>[
              const SizedBox(height: 8),
              DrivoGradientPillButton(
                buttonKey: Key('initiate_holiday_deposit_${deposit.id}'),
                onPressed: isSubmitting ? null : onInitiateDeposit,
                icon: Icons.qr_code_2_rounded,
                label: 'Ký quỹ ${deposit.requiredAmount.format()} qua TGTT',
              ),
            ],
            if (deposit.status ==
                HolidayDepositStatus.activeHeldAtTgtt) ...<Widget>[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: Key('refund_holiday_deposit_${deposit.id}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DrivoOwnerTokens.deepNavy,
                    side: const BorderSide(
                      color: DrivoOwnerTokens.outlineBorder,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: onRequestRefund,
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: const Text(
                    'Yêu cầu hoàn ký quỹ sau kỳ lễ',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
