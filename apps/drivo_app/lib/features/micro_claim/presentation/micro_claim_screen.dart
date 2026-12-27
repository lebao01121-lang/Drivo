import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../../disputes/presentation/dispute_center_screen.dart';
import '../application/micro_claim_controller.dart';
import '../domain/entities/micro_claim_entities.dart';
import 'micro_claim_chat_card.dart';

/// Màn hình Quick Micro-Claim 2 bước (`/trips/:bookingId/micro-claim`, WS 4 — BR-07).
///
/// Quy trình bắt buộc:
/// 1. Kiểm tra **Ma trận Loại trừ** (4 hạng mục: sơn ngọc trai 3 lớp, móp/rách thân vỏ kim loại,
///    vùng cảm biến/camera/radar ADAS, kính chắn gió). Nếu chọn BẤT KỲ mục nào -> chặn Micro-Claim
///    và định tuyến thẳng sang Bảo hiểm chuẩn / `DisputeCenterScreen`.
/// 2. **Bước 1**: Chốt nhanh theo bảng giá tham chiếu `< maxCapVnd` (đọc từ `SystemConfig`)
///    kèm sinh trắc học (`local_auth`) -> giải tỏa ngay phần cọc/pre-auth còn lại.
/// 3. **Bước 2**: Nếu khách thuê từ chối giá cố định -> tạm giữ tối đa trần cấu hình trong `72h`
///    chờ hóa đơn garage chính thức -> tự động khấu trừ trong trần và hoàn phần dư.
class MicroClaimScreen extends ConsumerStatefulWidget {
  const MicroClaimScreen({
    required this.bookingId,
    this.bookingStatusApi = 'SETTLEMENT_WINDOW_24H',
    this.depositOrPreAuthAvailable = const Money.vnd(15000000),
    this.onNavigateToDisputeCenter,
    super.key,
  });

  final String bookingId;
  final String bookingStatusApi;
  final Money depositOrPreAuthAvailable;
  final VoidCallback? onNavigateToDisputeCenter;

  @override
  ConsumerState<MicroClaimScreen> createState() => _MicroClaimScreenState();
}

class _MicroClaimScreenState extends ConsumerState<MicroClaimScreen> {
  final TextEditingController _garageNameCtrl = TextEditingController(
    text: 'Garage Chính Hãng Quận 7',
  );
  final TextEditingController _invoiceCodeCtrl = TextEditingController(
    text: 'INV-GRG-2026-088',
  );
  final TextEditingController _invoiceAmountCtrl = TextEditingController(
    text: '1350000',
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final activeRole = ref.read(sessionProvider).activeRole;
      unawaited(
        ref
            .read(
              microClaimControllerProvider((
                bookingId: widget.bookingId,
                activeRole: activeRole,
              )).notifier,
            )
            .initialize(bookingStatusApi: widget.bookingStatusApi),
      );
    });
  }

  @override
  void dispose() {
    _garageNameCtrl.dispose();
    _invoiceCodeCtrl.dispose();
    _invoiceAmountCtrl.dispose();
    super.dispose();
  }

  void _openDisputeCenter(BuildContext context) {
    final externalNav = widget.onNavigateToDisputeCenter;
    if (externalNav != null) {
      externalNav();
      return;
    }
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DisputeCenterScreen(
            bookingId: widget.bookingId,
            bookingStatusApi: widget.bookingStatusApi,
            depositGuarantee: widget.depositOrPreAuthAvailable,
          ),
        ),
      ),
    );
  }

  String _formatShortCap(Money? cap) {
    if (cap == null) {
      return '2tr';
    }
    if (cap.amount >= 1000000 && cap.amount % 1000000 == 0) {
      return '${cap.amount ~/ 1000000}tr';
    }
    return cap.format(withSpace: false);
  }

  int _resolveFlowStepIndex(MicroClaimCaseEntity? claimCase) {
    if (claimCase == null) {
      return 0;
    }
    return switch (claimCase.status) {
      MicroClaimStatus.holding72hForGarageQuote ||
      MicroClaimStatus.settledStep2GarageInvoice => 1,
      _ => 0,
    };
  }

  bool _isFlowCompleted(MicroClaimCaseEntity? claimCase) {
    if (claimCase == null) {
      return false;
    }
    return claimCase.status == MicroClaimStatus.settledStep1Instant ||
        claimCase.status == MicroClaimStatus.settledStep2GarageInvoice;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: widget.bookingId, activeRole: activeRole);
    final state = ref.watch(microClaimControllerProvider(key));
    final controller = ref.read(microClaimControllerProvider(key).notifier);
    final capLabel =
        state.policy?.maxCapVnd.format(withSpace: false) ?? '2.000.000đ';
    final shortCapLabel = _formatShortCap(state.policy?.maxCapVnd);
    final holdHours = state.policy?.garageHoldHours ?? 72;
    final activeStep = _resolveFlowStepIndex(state.claimCase);
    final flowCompleted = _isFlowCompleted(state.claimCase);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        appBar: AppBar(
          backgroundColor: DrivoCheckoutTokens.surfaceWhite,
          foregroundColor: DrivoCheckoutTokens.deepNavy,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          iconTheme: const IconThemeData(color: DrivoCheckoutTokens.deepNavy),
          title: Text(
            'Quick Micro-Claim · ${widget.bookingId}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
          actions: <Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: DrivoTripStatusPill(
                  key: const Key('micro_claim_status_pill'),
                  label: state.isBlockedByExclusionMatrix
                      ? 'Đã chặn'
                      : flowCompleted
                      ? 'Đã quyết toán'
                      : activeStep == 1
                      ? 'Giữ ${holdHours}h'
                      : 'Bước 1',
                  tone: state.isBlockedByExclusionMatrix
                      ? DrivoNoticeTone.danger
                      : flowCompleted
                      ? DrivoNoticeTone.emerald
                      : activeStep == 1
                      ? DrivoNoticeTone.warning
                      : DrivoNoticeTone.info,
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          key: const Key('micro_claim_scroll'),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: <Widget>[
            _MicroClaimTwoStepHeader(
              key: const Key('micro_claim_two_step_header'),
              step1Label: 'Bước 1: Giá tham chiếu < $shortCapLabel',
              step2Label: 'Bước 2: Tạm giữ ${holdHours}h Gara',
              activeStepIndex: activeStep,
              isCompleted: flowCompleted,
              isBlocked: state.isBlockedByExclusionMatrix,
              capLabel: capLabel,
              holdHours: holdHours,
            ),
            const SizedBox(height: 12),
            const DrivoTrustNoticeBanner(
              key: Key('micro_claim_adas_guard_banner'),
              tone: DrivoNoticeTone.warning,
              icon: Icons.sensors_outlined,
              title: 'Cảnh báo loại trừ cảm biến ADAS & thân vỏ (BR-07)',
              message:
                  'Hư hại vùng cảm biến/camera 360/radar ADAS, sơn ngọc trai 3 lớp, '
                  'móp rách kim loại hoặc kính chắn gió không áp dụng Micro-Claim '
                  '— hệ thống tự định tuyến sang Bảo hiểm / Dispute Center.',
            ),
            if (state.statusBanner != null) ...<Widget>[
              const SizedBox(height: 10),
              DrivoTrustNoticeBanner(
                key: const Key('micro_claim_status_banner'),
                tone: state.isBlockedByExclusionMatrix
                    ? DrivoNoticeTone.danger
                    : DrivoNoticeTone.emerald,
                icon: state.isBlockedByExclusionMatrix
                    ? Icons.gpp_bad_outlined
                    : Icons.verified_outlined,
                title: 'Cập nhật xử lý Micro-Claim',
                message: state.statusBanner,
              ),
            ],
            if (state.errorMessage != null) ...<Widget>[
              const SizedBox(height: 10),
              DrivoTrustNoticeBanner(
                key: const Key('micro_claim_error_banner'),
                tone: DrivoNoticeTone.danger,
                icon: Icons.error_outline_rounded,
                title: 'Không thể xử lý yêu cầu',
                message: state.errorMessage,
              ),
            ],
            const SizedBox(height: 12),
            if (state.claimCase == null) ...<Widget>[
              DrivoSectionCard(
                key: const Key('micro_claim_exclusion_matrix_card'),
                title: '1. Ma trận Loại trừ bắt buộc',
                subtitle: 'Đánh dấu nếu vết hư hại thuộc bất kỳ yếu tố loại trừ nào dưới đây',
                icon: Icons.shield_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final factor
                        in MicroClaimExclusionFactor.values) ...<Widget>[
                      _buildExclusionTile(
                        factor: factor,
                        checked: state.checkedExclusions.contains(factor),
                        onChanged: (_) => controller.toggleExclusionFactor(
                          factor,
                          bookingStatusApi: widget.bookingStatusApi,
                        ),
                      ),
                      if (factor != MicroClaimExclusionFactor.values.last)
                        const SizedBox(height: 8),
                    ],
                    if (state.isBlockedByExclusionMatrix) ...<Widget>[
                      const SizedBox(height: 12),
                      Container(
                        key: const Key('micro_claim_exclusion_blocked_banner'),
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: DrivoCheckoutTokens.dangerSoftBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: DrivoCheckoutTokens.dangerSoftBorder,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Icon(
                                  Icons.gpp_bad_rounded,
                                  size: 18,
                                  color: DrivoCheckoutTokens.dangerRed,
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Đã chặn Micro-Claim theo Ma trận Loại trừ',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: DrivoCheckoutTokens.dangerRed,
                                      height: 1.25,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              state.eligibilityPreview?.reasonVi ?? 'Hồ sơ cần chuyển sang Bảo hiểm chuẩn hoặc Trung tâm Tranh chấp (Dispute Center).',
                              style: const TextStyle(
                                fontSize: 12.2,
                                color: DrivoCheckoutTokens.bodyDark,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.tonalIcon(
                                key: const Key(
                                  'micro_claim_escalate_to_dispute_button',
                                ),
                                onPressed: () => _openDisputeCenter(context),
                                style: FilledButton.styleFrom(
                                  backgroundColor:
                                      DrivoCheckoutTokens.surfaceWhite,
                                  foregroundColor:
                                      DrivoCheckoutTokens.dangerRed,
                                  side: const BorderSide(
                                    color: DrivoCheckoutTokens.dangerSoftBorder,
                                  ),
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 11,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.gavel_outlined,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Chuyển thẳng sang Bảo hiểm / Dispute Center',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              DrivoSectionCard(
                key: const Key('micro_claim_reference_table_card'),
                title: '2. Bảng giá tham chiếu vết trầy nhẹ (< $capLabel)',
                subtitle: 'Bước 1 chốt nhanh bằng sinh trắc học · giải tỏa ngay phần cọc còn lại',
                icon: Icons.handyman_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final item in state.referenceItems) ...<Widget>[
                      _buildReferenceItemPill(
                        item: item,
                        selected: state.selectedItem?.code == item.code,
                        onTap: () => controller.selectReferenceItem(
                          item,
                          bookingStatusApi: widget.bookingStatusApi,
                        ),
                      ),
                      if (item != state.referenceItems.last)
                        const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 14),
                    DrivoGradientPillButton(
                      buttonKey: const Key(
                        'micro_claim_create_proposal_button',
                      ),
                      icon: Icons.flash_on_rounded,
                      label: 'Tạo đề xuất Quick Micro-Claim Bước 1',
                      onPressed:
                          (state.isBusy || state.isBlockedByExclusionMatrix)
                          ? null
                          : () => unawaited(
                              controller.submitProposal(
                                bookingStatusApi: widget.bookingStatusApi,
                                depositOrPreAuthAvailable:
                                    widget.depositOrPreAuthAvailable,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ] else ...<Widget>[
              // Bọc MicroClaimChatCard nguyên vẹn (được khóa bởi Alchemist Golden Test)
              // trong khung nền trắng & viền chuẩn DRIVO.
              DecoratedBox(
                key: const Key('micro_claim_framed_chat_card'),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x0D0F2336),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Theme(
                  data: theme.copyWith(
                    cardTheme: CardThemeData(
                      color: DrivoCheckoutTokens.surfaceWhite,
                      surfaceTintColor: Colors.transparent,
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(
                          color: DrivoCheckoutTokens.cardBorder,
                        ),
                      ),
                    ),
                  ),
                  child: MicroClaimChatCard(
                    claimCase: state.claimCase!,
                    viewerRole: activeRole,
                    isBusy: state.isBusy,
                    onConfirmStep1WithBiometric: () =>
                        unawaited(controller.confirmStep1WithBiometric()),
                    onDeclineToStep2Hold72h: () => unawaited(
                      controller.declineToStep2Hold72hWithBiometric(),
                    ),
                    onRouteToDisputeCenter: () => _openDisputeCenter(context),
                  ),
                ),
              ),
              if (state.claimCase!.status ==
                  MicroClaimStatus.holding72hForGarageQuote) ...<Widget>[
                const SizedBox(height: 12),
                DrivoSectionCard(
                  key: const Key('micro_claim_garage_invoice_card'),
                  title:
                      'Bước 2 · Nộp hóa đơn garage chính thức (trong ${holdHours}h)',
                  subtitle:
                      'Hệ thống tự đối soát khấu trừ trong trần $capLabel và hoàn phần dư cho khách thuê',
                  icon: Icons.receipt_long_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      TextField(
                        key: const Key('micro_claim_garage_name_field'),
                        controller: _garageNameCtrl,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Tên garage sửa chữa',
                          hintText: 'Nhập tên garage chính hãng / liên kết',
                          prefixIcon: const Icon(
                            Icons.store_mall_directory_outlined,
                            size: 18,
                            color: DrivoCheckoutTokens.electricTealDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('micro_claim_invoice_code_field'),
                        controller: _invoiceCodeCtrl,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Mã hóa đơn / báo giá VAT',
                          hintText: 'VD: INV-GRG-2026-088',
                          prefixIcon: const Icon(
                            Icons.confirmation_number_outlined,
                            size: 18,
                            color: DrivoCheckoutTokens.electricTealDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('micro_claim_invoice_amount_field'),
                        controller: _invoiceAmountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Số tiền hóa đơn (tự chốt trần $capLabel)',
                          hintText: 'Nhập số tiền VNĐ',
                          prefixIcon: const Icon(
                            Icons.payments_outlined,
                            size: 18,
                            color: DrivoCheckoutTokens.electricTealDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      DrivoGradientPillButton(
                        buttonKey: const Key(
                          'micro_claim_submit_invoice_button',
                        ),
                        icon: Icons.receipt_long_outlined,
                        label: 'Nộp hóa đơn & Tự động quyết toán trong trần',
                        onPressed: state.isBusy
                            ? null
                            : () {
                                final amount =
                                    int.tryParse(
                                      _invoiceAmountCtrl.text.trim(),
                                    ) ??
                                    0;
                                unawaited(
                                  controller.submitGarageInvoice(
                                    invoiceCode: _invoiceCodeCtrl.text,
                                    garageName: _garageNameCtrl.text,
                                    invoiceAmount: Money.vnd(amount),
                                    wormEvidenceSha256: 'a7ffc6f8bf1ed76651c14756a061d662f580ff4de43b49fa82d80a4b80f8434a',
                                  ),
                                );
                              },
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildExclusionTile({
    required MicroClaimExclusionFactor factor,
    required bool checked,
    required ValueChanged<bool?> onChanged,
  }) {
    return Material(
      color: checked
          ? DrivoCheckoutTokens.dangerSoftBg
          : DrivoCheckoutTokens.surfaceMuted,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: checked
              ? DrivoCheckoutTokens.dangerSoftBorder
              : DrivoCheckoutTokens.cardBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: CheckboxListTile(
        key: Key('micro_claim_exclusion_${factor.apiValue}'),
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        controlAffinity: ListTileControlAffinity.leading,
        activeColor: DrivoCheckoutTokens.dangerRed,
        checkColor: DrivoCheckoutTokens.surfaceWhite,
        value: checked,
        onChanged: onChanged,
        title: Text(
          factor.labelVi,
          style: TextStyle(
            fontSize: 13,
            fontWeight: checked ? FontWeight.w700 : FontWeight.w600,
            color: checked
                ? DrivoCheckoutTokens.dangerRed
                : DrivoCheckoutTokens.deepNavy,
            height: 1.3,
          ),
        ),
      ),
    );
  }

  Widget _buildReferenceItemPill({
    required MicroClaimReferenceItem item,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected
          ? DrivoCheckoutTokens.iceTintBg
          : DrivoCheckoutTokens.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected
              ? DrivoCheckoutTokens.electricTeal
              : DrivoCheckoutTokens.cardBorder,
          width: selected ? 1.5 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('micro_claim_ref_${item.code}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 20,
                color: selected
                    ? DrivoCheckoutTokens.electricTeal
                    : DrivoCheckoutTokens.mutedGray,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      item.labelVi,
                      style: const TextStyle(
                        fontSize: 13.2,
                        fontWeight: FontWeight.w700,
                        color: DrivoCheckoutTokens.deepNavy,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.descriptionVi,
                      style: const TextStyle(
                        fontSize: 11.8,
                        color: DrivoCheckoutTokens.bodySlate,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: ShapeDecoration(
                  color: selected
                      ? DrivoCheckoutTokens.emeraldBadgeBg
                      : DrivoCheckoutTokens.surfaceMuted,
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: selected
                          ? DrivoCheckoutTokens.emeraldSoftBorder
                          : DrivoCheckoutTokens.cardBorder,
                    ),
                  ),
                ),
                child: Text(
                  item.fixedPrice.format(withSpace: false),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: selected
                        ? DrivoCheckoutTokens.emeraldDark
                        : DrivoCheckoutTokens.deepNavy,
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

class _MicroClaimTwoStepHeader extends StatelessWidget {
  const _MicroClaimTwoStepHeader({
    super.key,
    required this.step1Label,
    required this.step2Label,
    required this.activeStepIndex,
    required this.isCompleted,
    required this.isBlocked,
    required this.capLabel,
    required this.holdHours,
  });

  final String step1Label;
  final String step2Label;
  final int activeStepIndex;
  final bool isCompleted;
  final bool isBlocked;
  final String capLabel;
  final int holdHours;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: DrivoCheckoutTokens.iceHeaderGradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: DrivoCheckoutTokens.surfaceWhite,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: DrivoCheckoutTokens.cardBorder),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.verified_user_outlined,
                    size: 17,
                    color: DrivoCheckoutTokens.electricTealDark,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Đối soát nhanh vết trầy nhẹ (< $capLabel · BR-07)',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: DrivoCheckoutTokens.deepNavy,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: _StepPillCard(
                    stepNumber: 1,
                    label: step1Label,
                    isActive:
                        !isBlocked && !isCompleted && activeStepIndex == 0,
                    isDone: !isBlocked && (isCompleted || activeStepIndex > 0),
                    isBlocked: isBlocked,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 14, left: 4, right: 4),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: DrivoCheckoutTokens.electricTealDark,
                  ),
                ),
                Expanded(
                  child: _StepPillCard(
                    stepNumber: 2,
                    label: step2Label,
                    isActive:
                        !isBlocked && !isCompleted && activeStepIndex == 1,
                    isDone: !isBlocked && isCompleted && activeStepIndex == 1,
                    isBlocked: isBlocked,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Khả dụng khi Check-out hoặc trong SETTLEMENT_WINDOW_24H · '
              'Giữ tối đa $capLabel trong ${holdHours}h nếu khách chọn đối chiếu hóa đơn garage.',
              style: const TextStyle(
                fontSize: 11.5,
                color: DrivoCheckoutTokens.bodySlate,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepPillCard extends StatelessWidget {
  const _StepPillCard({
    required this.stepNumber,
    required this.label,
    required this.isActive,
    required this.isDone,
    required this.isBlocked,
  });

  final int stepNumber;
  final String label;
  final bool isActive;
  final bool isDone;
  final bool isBlocked;

  @override
  Widget build(BuildContext context) {
    final Color borderColor = isBlocked
        ? DrivoCheckoutTokens.dangerSoftBorder
        : isDone
        ? DrivoCheckoutTokens.emeraldSoftBorder
        : isActive
        ? DrivoCheckoutTokens.electricTeal
        : DrivoCheckoutTokens.cardBorder;
    final Color bgColor = isBlocked
        ? DrivoCheckoutTokens.dangerSoftBg
        : isDone
        ? DrivoCheckoutTokens.emeraldSoftBg
        : isActive
        ? DrivoCheckoutTokens.surfaceWhite
        : DrivoCheckoutTokens.surfaceWhite.withValues(alpha: 0.72);
    final Color badgeBg = isBlocked
        ? DrivoCheckoutTokens.dangerRed
        : isDone
        ? DrivoCheckoutTokens.emeraldGreen
        : isActive
        ? DrivoCheckoutTokens.electricTeal
        : DrivoCheckoutTokens.mutedGray;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: isActive ? 1.4 : 1.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(color: badgeBg, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: isDone
                ? const Icon(
                    Icons.check_rounded,
                    size: 13,
                    color: DrivoCheckoutTokens.surfaceWhite,
                  )
                : Text(
                    '$stepNumber',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: DrivoCheckoutTokens.surfaceWhite,
                      height: 1,
                    ),
                  ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isActive || isDone
                    ? FontWeight.w800
                    : FontWeight.w600,
                color: isBlocked
                    ? DrivoCheckoutTokens.dangerRed
                    : isDone
                    ? DrivoCheckoutTokens.emeraldDark
                    : DrivoCheckoutTokens.deepNavy,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
