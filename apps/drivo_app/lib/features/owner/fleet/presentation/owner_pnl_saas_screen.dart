import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../application/fleet_v15_controller.dart';
import 'widgets/owner_pnl_dashboard_card.dart';

/// Màn hình Mini-SaaS V1.5: Báo cáo Lãi/Lỗ (P&L) theo xe, Freemium có điều kiện,
/// Thỏa thuận DPA (Luật 91/2025) + Đơn khách riêng và Miễn thế chấp Zero-Deposit (`/o/pnl`).
class OwnerPnlSaasScreen extends ConsumerStatefulWidget {
  const OwnerPnlSaasScreen({super.key});

  @override
  ConsumerState<OwnerPnlSaasScreen> createState() => _OwnerPnlSaasScreenState();
}

class _OwnerPnlSaasScreenState extends ConsumerState<OwnerPnlSaasScreen> {
  int _selectedSegment = 0;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ownerFleetV15ControllerProvider);
    final controller = ref.read(ownerFleetV15ControllerProvider.notifier);

    return Scaffold(
      backgroundColor: DrivoOwnerTokens.surfaceMuted,
      appBar: AppBar(
        backgroundColor: DrivoOwnerTokens.surfaceWhite,
        surfaceTintColor: Colors.transparent,
        foregroundColor: DrivoOwnerTokens.deepNavy,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Lãi/Lỗ P&L, DPA & Miễn cọc',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: DrivoOwnerTokens.deepNavy,
          ),
        ),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(
              child: DrivoSecureScreenBadge(
                isActive: true,
                label: 'FLAG_SECURE',
              ),
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: DrivoOwnerTokens.cardBorder,
          ),
        ),
      ),
      body: OwnerSecureScreenScope(
        screenCode: 'OWNER_PNL_DPA',
        badgeLabel:
            'Bảo vệ dữ liệu P&L & khách riêng (FLAG_SECURE · Luật 91/2025)',
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            SegmentedButton<int>(
              key: const Key('pnl_saas_segment'),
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
                    'P&L theo xe',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ButtonSegment<int>(
                  value: 1,
                  label: Text(
                    'DPA & Khách riêng',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ButtonSegment<int>(
                  value: 2,
                  label: Text(
                    'Miễn cọc (BR-11)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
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
            if (state.isLoading && state.pnlReports.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(
                    color: DrivoOwnerTokens.electricTeal,
                  ),
                ),
              )
            else if (_selectedSegment == 0)
              _PnlOverviewSection(state: state)
            else if (_selectedSegment == 1)
              _DpaAndPrivateOrdersSection(
                state: state,
                onTogglePro: controller.toggleProSubscription,
                onSignDpa: (signer, otp) => controller.signDpaAgreement(
                  signerFullName: signer,
                  otpCode: otp,
                ),
                onCreatePrivateOrder:
                    ({
                      required String vehicleId,
                      required String licensePlate,
                      required String vehicleTitle,
                      required String customerName,
                      required String customerPhone,
                      required bool consentGranted,
                      required Money totalRevenue,
                    }) {
                      final now = DateTime.now().toUtc();
                      return controller.createPrivateOrder(
                        vehicleId: vehicleId,
                        licensePlate: licensePlate,
                        vehicleTitle: vehicleTitle,
                        customerName: customerName,
                        customerPhone: customerPhone,
                        customerDataConsentGranted: consentGranted,
                        startAtUtc: now.add(const Duration(days: 1)),
                        endAtUtc: now.add(const Duration(days: 3)),
                        totalRevenue: totalRevenue,
                      );
                    },
              )
            else
              _ZeroDepositOptInSection(
                state: state,
                onUpdatePolicy: (vehicleId, allowOptIn, minDeposit) =>
                    controller.updateZeroDepositPolicy(
                      vehicleId: vehicleId,
                      allowZeroDepositOptIn: allowOptIn,
                      ownerMinDeposit: minDeposit,
                    ),
              ),
            const SizedBox(height: 10),
            const DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.info,
              icon: Icons.info_outline_rounded,
              title: 'Minh bạch đối soát & thuế khấu trừ NĐ 117/2025',
              message:
                  'Mọi khoản doanh thu trên sàn hiển thị tại "Thu nhập chờ thanh toán / Số dư đối soát", '
                  'khấu trừ thuế NĐ 117/2025 theo tỷ lệ cấu hình động từ Backend.',
            ),
          ],
        ),
      ),
    );
  }
}

class _PnlOverviewSection extends StatelessWidget {
  const _PnlOverviewSection({required this.state});

  final OwnerFleetV15State state;

  @override
  Widget build(BuildContext context) {
    if (!state.canViewPnl) {
      return DrivoTrustNoticeBanner(
        tone: DrivoNoticeTone.danger,
        icon: Icons.lock_outline_rounded,
        title: 'Quyền truy cập Báo cáo P&L bị giới hạn',
        message:
            'Vai trò ${state.activeRole.labelVi} (${state.activeRole.apiValue}) '
            'không có quyền xem Báo cáo Lãi/Lỗ (P&L).',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DrivoOwnerHeroBalanceCard(
          key: const Key('pnl_fleet_hero_card'),
          title: 'Tổng hợp Lãi/Lỗ toàn đội xe (P&L Mini-SaaS)',
          amountLabel: state.totalFleetNetProfit.format(),
          subtitle: 'Lợi nhuận ròng ước tính từ doanh thu trên sàn & đơn khách riêng sau hoa hồng, thuế NĐ 117 và chi phí vận hành.',
          secondaryLabel: 'Số lượng xe đang hạch toán',
          secondaryValue: '${state.pnlReports.length} xe',
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: DrivoOwnerKpiTile(
                label: 'Doanh thu gộp',
                value: state.totalFleetGrossRevenue.format(),
                subtitle: 'Trên sàn & ngoài sàn',
                icon: Icons.bar_chart_rounded,
                accentColor: DrivoOwnerTokens.electricTeal,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DrivoOwnerKpiTile(
                label: 'Khai thác TB',
                value: '${state.averageUtilizationPercent.toStringAsFixed(0)}%',
                subtitle: 'Hiệu suất đội xe',
                icon: Icons.speed_rounded,
                accentColor: DrivoOwnerTokens.emeraldGreen,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ...state.pnlReports.map(
          (report) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              key: Key('pnl_card_frame_${report.vehicleId}'),
              decoration: BoxDecoration(
                color: DrivoOwnerTokens.surfaceWhite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: DrivoOwnerTokens.cardBorder),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x0D0F2336),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(6),
              child: OwnerPnlDashboardCard.fromReport(report),
            ),
          ),
        ),
      ],
    );
  }
}

class _DpaAndPrivateOrdersSection extends StatefulWidget {
  const _DpaAndPrivateOrdersSection({
    required this.state,
    required this.onTogglePro,
    required this.onSignDpa,
    required this.onCreatePrivateOrder,
  });

  final OwnerFleetV15State state;
  final ValueChanged<bool> onTogglePro;
  final Future<Object?> Function(String signer, String otp) onSignDpa;
  final Future<Object?> Function({
    required String vehicleId,
    required String licensePlate,
    required String vehicleTitle,
    required String customerName,
    required String customerPhone,
    required bool consentGranted,
    required Money totalRevenue,
  })
  onCreatePrivateOrder;

  @override
  State<_DpaAndPrivateOrdersSection> createState() =>
      _DpaAndPrivateOrdersSectionState();
}

class _DpaAndPrivateOrdersSectionState
    extends State<_DpaAndPrivateOrdersSection> {
  final TextEditingController _signerCtrl = TextEditingController(
    text: 'Nguyễn Minh Quân',
  );
  final TextEditingController _otpCtrl = TextEditingController(text: '246810');
  final TextEditingController _customerNameCtrl = TextEditingController();
  final TextEditingController _customerPhoneCtrl = TextEditingController();
  final TextEditingController _revenueCtrl = TextEditingController(
    text: '2400000',
  );
  bool _customerConsentChecked = false;

  @override
  void dispose() {
    _signerCtrl.dispose();
    _otpCtrl.dispose();
    _customerNameCtrl.dispose();
    _customerPhoneCtrl.dispose();
    _revenueCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.state.saasPlanStatus;
    final dpa = widget.state.dpaAgreement;
    final dpaSigned = dpa?.signed ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DrivoSectionCard(
          title: 'Gói Mini-SaaS (BR-12)',
          subtitle: 'Freemium có điều kiện mở lịch sàn & ký quỹ Lễ Tết',
          icon: Icons.workspace_premium_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DrivoTripStatusPill(
                label: plan.tier.labelVi,
                tone: plan.freemiumEligible || widget.state.subscribedToPro
                    ? DrivoNoticeTone.emerald
                    : DrivoNoticeTone.warning,
              ),
              const SizedBox(height: 8),
              Text(
                plan.statusSummaryVi,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: DrivoOwnerTokens.bodySlate,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              DrivoCalendarHealthMeter(
                scorePercent: plan.platformOpenDaysPercent,
                minInstantBookPercent: plan.requiredOpenDaysPercent,
              ),
              const SizedBox(height: 6),
              Text(
                'Cam kết Lễ Tết: ${plan.holidayCommitmentMet ? 'Đạt chuẩn TGTT' : 'Chưa ký quỹ'}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: DrivoOwnerTokens.mutedGray,
                ),
              ),
              SwitchListTile(
                key: const Key('saas_pro_plan_switch'),
                contentPadding: EdgeInsets.zero,
                activeThumbColor: DrivoOwnerTokens.electricTeal,
                title: Text(
                  'Dùng gói Mini-SaaS Pro (${plan.monthlyProFee.format()}/tháng)',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: DrivoOwnerTokens.deepNavy,
                  ),
                ),
                value: widget.state.subscribedToPro,
                onChanged: widget.onTogglePro,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        DrivoSectionCard(
          title: 'Thỏa thuận Xử lý Dữ liệu điện tử (DPA)',
          subtitle: 'Bắt buộc theo Luật Bảo vệ Dữ liệu Cá nhân 91/2025',
          icon: dpaSigned ? Icons.verified_outlined : Icons.gavel_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DrivoTrustNoticeBanner(
                tone: dpaSigned
                    ? DrivoNoticeTone.emerald
                    : DrivoNoticeTone.warning,
                title: dpaSigned
                    ? 'Đã ký DPA điện tử (${dpa!.dpaVersion})'
                    : 'Cần ký DPA điện tử trước khi ghi nhận khách riêng',
                message: dpa?.legalSummaryVi ?? 'Cần ký DPA điện tử theo Luật 91/2025 trước khi lưu dữ liệu Đơn khách riêng.',
              ),
              const SizedBox(height: 12),
              if (dpaSigned)
                Text(
                  'Trạng thái: Đã ký (${dpa!.dpaVersion}) bởi ${dpa.signerFullName ?? 'Chủ bãi xe'} '
                  '${dpa.signedAtUtc != null ? 'lúc ${formatVietnamDateTime(dpa.signedAtUtc!)}' : ''}.',
                  key: const Key('dpa_signed_status_text'),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: DrivoOwnerTokens.emeraldDark,
                  ),
                )
              else if (widget.state.canManageDpaAndPrivateOrders) ...<Widget>[
                TextField(
                  key: const Key('dpa_signer_field'),
                  controller: _signerCtrl,
                  decoration: DrivoCheckoutTokens.floatingInputDecoration(
                    labelText: 'Họ tên đại diện ký DPA',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('dpa_otp_field'),
                  controller: _otpCtrl,
                  keyboardType: TextInputType.number,
                  decoration: DrivoCheckoutTokens.floatingInputDecoration(
                    labelText: 'Mã OTP xác thực ký điện tử (6 số)',
                  ),
                ),
                const SizedBox(height: 14),
                DrivoGradientPillButton(
                  buttonKey: const Key('dpa_sign_submit_btn'),
                  onPressed: widget.state.isSubmitting
                      ? null
                      : () => widget.onSignDpa(_signerCtrl.text, _otpCtrl.text),
                  icon: Icons.draw_outlined,
                  label: 'Ký DPA điện tử (Luật 91/2025)',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        DrivoSectionCard(
          key: const Key('pnl_dpa_private_order_card'),
          title: 'Tạo Đơn khách riêng ngoài sàn',
          subtitle: 'Tự động đồng bộ vào Báo cáo P&L theo xe',
          icon: Icons.receipt_long_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (!dpaSigned) ...<Widget>[
                const DrivoTrustNoticeBanner(
                  tone: DrivoNoticeTone.danger,
                  icon: Icons.lock_outline_rounded,
                  title: 'Đang khóa biểu mẫu khách riêng',
                  message: 'Đang khóa: vui lòng ký Thỏa thuận DPA (Luật 91/2025) ở trên trước khi nhập dữ liệu khách riêng.',
                  messageKey: Key('private_order_dpa_gate_warning'),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                key: const Key('private_order_name_field'),
                controller: _customerNameCtrl,
                enabled: dpaSigned,
                decoration: DrivoCheckoutTokens.floatingInputDecoration(
                  labelText: 'Họ tên khách riêng',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('private_order_phone_field'),
                controller: _customerPhoneCtrl,
                enabled: dpaSigned,
                keyboardType: TextInputType.phone,
                decoration: DrivoCheckoutTokens.floatingInputDecoration(
                  labelText: 'Số điện thoại khách riêng',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('private_order_revenue_field'),
                controller: _revenueCtrl,
                enabled: dpaSigned,
                keyboardType: TextInputType.number,
                decoration: DrivoCheckoutTokens.floatingInputDecoration(
                  labelText: 'Giá trị đơn thuê (VND)',
                ),
              ),
              const SizedBox(height: 6),
              CheckboxListTile(
                key: const Key('private_order_consent_checkbox'),
                contentPadding: EdgeInsets.zero,
                activeColor: DrivoOwnerTokens.electricTeal,
                value: _customerConsentChecked,
                onChanged: dpaSigned
                    ? (v) =>
                          setState(() => _customerConsentChecked = v ?? false)
                    : null,
                title: const Text(
                  'Xác nhận khách hàng đã đồng ý cho phép lưu & xử lý dữ liệu cá nhân theo Luật 91/2025',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: DrivoOwnerTokens.bodyDark,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              DrivoGradientPillButton(
                buttonKey: const Key('private_order_submit_btn'),
                onPressed: !dpaSigned || widget.state.isSubmitting
                    ? null
                    : () async {
                        await widget.onCreatePrivateOrder(
                          vehicleId: 'veh-hcm-001',
                          licensePlate: '51K-882.19',
                          vehicleTitle: 'VinFast VF 8 Plus 2025',
                          customerName: _customerNameCtrl.text,
                          customerPhone: _customerPhoneCtrl.text,
                          consentGranted: _customerConsentChecked,
                          totalRevenue: Money.vnd(
                            int.tryParse(_revenueCtrl.text.trim()) ?? 0,
                          ),
                        );
                      },
                icon: Icons.add_task_outlined,
                label: 'Ghi nhận Đơn khách riêng',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...widget.state.privateOrders.map(
          (order) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: DrivoSectionCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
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
                      Icons.receipt_long_outlined,
                      size: 18,
                      color: DrivoOwnerTokens.electricTealDark,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${order.customerName} (${order.customerMaskedPhone}) · ${order.licensePlate}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: DrivoOwnerTokens.deepNavy,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Giá trị: ${order.totalRevenue.format()} · Phí Mini-SaaS: ${order.saasServiceFee.format()}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: DrivoOwnerTokens.bodySlate,
                          ),
                        ),
                        const SizedBox(height: 4),
                        DrivoTripStatusPill(
                          label:
                              'Đồng ý Luật 91/2025: ${order.customerDataConsentGranted ? 'Đã xác nhận' : 'Thiếu'}',
                          tone: order.customerDataConsentGranted
                              ? DrivoNoticeTone.emerald
                              : DrivoNoticeTone.danger,
                        ),
                      ],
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

class _ZeroDepositOptInSection extends StatelessWidget {
  const _ZeroDepositOptInSection({
    required this.state,
    required this.onUpdatePolicy,
  });

  final OwnerFleetV15State state;
  final Future<Object?> Function(
    String vehicleId,
    bool allowOptIn,
    Money minDeposit,
  )
  onUpdatePolicy;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DrivoTrustNoticeBanner(
          key: const Key('zero_deposit_br11_banner'),
          tone: DrivoNoticeTone.emerald,
          icon: Icons.verified_user_outlined,
          title: 'Chính sách Miễn thế chấp (Zero-Deposit Opt-In · BR-11)',
          message:
              '• Chỉ cho phép bật đối với xe đã lắp thiết bị GPS 4G hoạt động.\n'
              '• Nền tảng quyết định sàn cọc tối thiểu (${state.policy.platformDepositFloor.format()}) & '
              'Trust Score ≥ ${state.policy.zeroDepositMinTrustScore}; chủ xe chỉ được siết chặt mức cọc cao hơn hoặc bằng sàn.\n'
              '• Trạng thái Trust Score hệ thống: ${state.policy.trustScoreLiveEnabled ? 'LIVE_MODE' : 'SHADOW_MODE (chờ mở cổng Wave 3)'}.',
        ),
        const SizedBox(height: 12),
        ...state.zeroDepositPolicies.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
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
                        '${item.vehicleTitle} · ${item.licensePlate}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: DrivoOwnerTokens.deepNavy,
                        ),
                      ),
                      DrivoTripStatusPill(
                        label: item.hasActiveGpsDevice
                            ? 'GPS 4G hoạt động'
                            : 'Chưa lắp GPS',
                        tone: item.hasActiveGpsDevice
                            ? DrivoNoticeTone.emerald
                            : DrivoNoticeTone.danger,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    key: Key('zero_deposit_switch_${item.vehicleId}'),
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: DrivoOwnerTokens.emeraldGreen,
                    title: const Text(
                      'Tham gia Miễn thế chấp (Zero-Deposit Opt-In)',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: DrivoOwnerTokens.deepNavy,
                      ),
                    ),
                    subtitle: Text(
                      item.hasActiveGpsDevice
                          ? 'Áp dụng cho khách đạt chuẩn Trust Score & có bảo đảm thanh toán.'
                          : 'Bị khóa: cần lắp thiết bị GPS 4G hoạt động mới được bật.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: DrivoOwnerTokens.bodySlate,
                      ),
                    ),
                    value: item.allowZeroDepositOptIn,
                    onChanged:
                        state.canManageZeroDeposit && item.hasActiveGpsDevice
                        ? (enabled) => onUpdatePolicy(
                            item.vehicleId,
                            enabled,
                            item.ownerMinDeposit,
                          )
                        : null,
                  ),
                  const Divider(height: 16, color: DrivoOwnerTokens.cardBorder),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: const ShapeDecoration(
                          color: DrivoOwnerTokens.iceTintBg,
                          shape: StadiumBorder(),
                        ),
                        child: Text(
                          'Sàn nền tảng: ${item.platformFloorDeposit.format()} · '
                          'Mức chủ xe: ${item.ownerMinDeposit.format()}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: DrivoOwnerTokens.electricTealDark,
                          ),
                        ),
                      ),
                      if (state.canManageZeroDeposit)
                        OutlinedButton(
                          key: Key('tighten_deposit_btn_${item.vehicleId}'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: DrivoOwnerTokens.deepNavy,
                            side: const BorderSide(
                              color: DrivoOwnerTokens.electricTeal,
                            ),
                            shape: const StadiumBorder(),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => onUpdatePolicy(
                            item.vehicleId,
                            item.allowZeroDepositOptIn,
                            Money.vnd(item.ownerMinDeposit.amount + 1000000),
                          ),
                          child: const Text('Siết cọc +1tr'),
                        ),
                    ],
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
