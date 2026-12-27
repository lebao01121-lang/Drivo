import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/payment_controller.dart';
import '../domain/entities/payment_entities.dart';
import 'widgets/payment_shared_widgets.dart';

/// Màn hình Hủy chuyến v1 (`BR-02`, Sprint 5):
/// - Ân hạn 1 giờ đầu hoàn đủ (khi >= 24h ngày thường / >= 72h Lễ Tết, có trần lượt/tháng).
/// - Biểu phí lũy tiến ngày thường & Lễ Tết đọc động từ `SystemConfig`.
/// - Chế tài chủ xe hủy chuyến (Điều 328 BLDS) & hỗ trợ tìm xe thay thế best-effort.
class CancellationScreen extends ConsumerStatefulWidget {
  const CancellationScreen({
    required this.bookingId,
    this.bookingDepositPaid = const Money.vnd(891000),
    this.remainingAndSecurityPaid = const Money.vnd(17079000),
    super.key,
  });

  final String bookingId;
  final Money bookingDepositPaid;
  final Money remainingAndSecurityPaid;

  @override
  ConsumerState<CancellationScreen> createState() => _CancellationScreenState();
}

class _CancellationScreenState extends ConsumerState<CancellationScreen> {
  CancellationInitiator _initiator = CancellationInitiator.renter;
  bool _isHoliday = false;
  bool _withinGraceWindow = true;
  final TextEditingController _reasonCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_refreshPreview());
    });
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshPreview() async {
    final activeRole = ref.read(sessionProvider).activeRole;
    final key = (bookingId: widget.bookingId, activeRole: activeRole);
    final controller = ref.read(paymentControllerProvider(key).notifier);
    final now = DateTime.now().toUtc();
    final bookedAt = _withinGraceWindow
        ? now.subtract(const Duration(minutes: 20))
        : now.subtract(const Duration(hours: 6));
    final pickupAt = _isHoliday
        ? now.add(const Duration(days: 5))
        : now.add(const Duration(days: 4));

    await controller.loadCancellationPreview(
      initiator: _initiator,
      isHolidayTrip: _isHoliday,
      bookedAtUtc: bookedAt,
      pickupAtUtc: pickupAt,
      graceUsedThisMonth: 0,
      bookingDepositPaid: widget.bookingDepositPaid,
      remainingAndSecurityPaid: widget.remainingAndSecurityPaid,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: widget.bookingId, activeRole: activeRole);
    final state = ref.watch(paymentControllerProvider(key));
    final controller = ref.read(paymentControllerProvider(key).notifier);
    final preview = state.cancellationPreview;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        appBar: buildDrivoPaymentAppBar(
          title: 'Chính sách hủy chuyến · ${widget.bookingId}',
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              DrivoSectionCard(
                title: 'Xem trước chi phí hủy theo BR-02',
                subtitle: 'Tính tự động theo tham số SystemConfig',
                icon: Icons.tune_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<CancellationInitiator>(
                        showSelectedIcon: false,
                        style: SegmentedButton.styleFrom(
                          backgroundColor: DrivoCheckoutTokens.segmentedTrackBg,
                          foregroundColor: DrivoCheckoutTokens.bodySlate,
                          selectedBackgroundColor:
                              DrivoCheckoutTokens.electricTeal,
                          selectedForegroundColor:
                              DrivoCheckoutTokens.surfaceWhite,
                          side: const BorderSide(
                            color: DrivoCheckoutTokens.cardBorder,
                          ),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 11,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        segments: const <ButtonSegment<CancellationInitiator>>[
                          ButtonSegment<CancellationInitiator>(
                            value: CancellationInitiator.renter,
                            label: Text(
                              'Khách thuê hủy',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment<CancellationInitiator>(
                            value: CancellationInitiator.owner,
                            label: Text(
                              'Chủ xe hủy',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        selected: <CancellationInitiator>{_initiator},
                        onSelectionChanged: (values) {
                          setState(() => _initiator = values.first);
                          unawaited(_refreshPreview());
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Material(
                      type: MaterialType.transparency,
                      child: Column(
                        children: <Widget>[
                          SwitchListTile(
                            key: const Key('cancel_holiday_switch'),
                            contentPadding: EdgeInsets.zero,
                            activeThumbColor: DrivoCheckoutTokens.surfaceWhite,
                            activeTrackColor: DrivoCheckoutTokens.emeraldGreen,
                            inactiveThumbColor: DrivoCheckoutTokens.mutedGray,
                            inactiveTrackColor:
                                DrivoCheckoutTokens.segmentedTrackBg,
                            title: const Text(
                              'Chuyến đi thuộc dịp Lễ Tết',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: DrivoCheckoutTokens.deepNavy,
                              ),
                            ),
                            subtitle: const Text(
                              'Áp dụng khung phí Lễ/Tết đọc từ SystemConfig',
                              style: TextStyle(
                                fontSize: 11.8,
                                color: DrivoCheckoutTokens.mutedGray,
                              ),
                            ),
                            value: _isHoliday,
                            onChanged: (v) {
                              setState(() => _isHoliday = v);
                              unawaited(_refreshPreview());
                            },
                          ),
                          if (_initiator ==
                              CancellationInitiator.renter) ...<Widget>[
                            const Divider(
                              height: 1,
                              color: DrivoCheckoutTokens.cardBorder,
                            ),
                            SwitchListTile(
                              key: const Key('cancel_grace_switch'),
                              contentPadding: EdgeInsets.zero,
                              activeThumbColor:
                                  DrivoCheckoutTokens.surfaceWhite,
                              activeTrackColor:
                                  DrivoCheckoutTokens.emeraldGreen,
                              inactiveThumbColor: DrivoCheckoutTokens.mutedGray,
                              inactiveTrackColor:
                                  DrivoCheckoutTokens.segmentedTrackBg,
                              title: const Text(
                                'Đang trong khung ân hạn 60 phút sau khi đặt',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: DrivoCheckoutTokens.deepNavy,
                                ),
                              ),
                              subtitle: const Text(
                                'Hoàn đủ khi còn đủ thời gian tối thiểu trước nhận xe',
                                style: TextStyle(
                                  fontSize: 11.8,
                                  color: DrivoCheckoutTokens.mutedGray,
                                ),
                              ),
                              value: _withinGraceWindow,
                              onChanged: (v) {
                                setState(() => _withinGraceWindow = v);
                                unawaited(_refreshPreview());
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (preview != null) ...<Widget>[
                const SizedBox(height: 12),
                _CancellationBreakdownCard(preview: preview),
              ],
              const SizedBox(height: 12),
              DrivoSectionCard(
                title: 'Xác nhận hủy chuyến',
                subtitle: 'Hoàn tiền qua đối tác TGTT theo biểu phí đã công bố',
                icon: Icons.edit_note_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    TextField(
                      key: const Key('cancel_reason_field'),
                      controller: _reasonCtrl,
                      maxLines: 2,
                      style: const TextStyle(
                        fontSize: 14,
                        color: DrivoCheckoutTokens.deepNavy,
                      ),
                      decoration: DrivoCheckoutTokens.floatingInputDecoration(
                        labelText: 'Lý do hủy chuyến',
                        hintText: 'Nhập lý do thay đổi kế hoạch của bạn...',
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton(
                        key: const Key('cancel_confirm_button'),
                        onPressed: state.isBusy
                            ? null
                            : () => unawaited(
                                controller.confirmCancellation(
                                  initiator: _initiator,
                                  reason: _reasonCtrl.text,
                                ),
                              ),
                        style: FilledButton.styleFrom(
                          backgroundColor: DrivoCheckoutTokens.dangerRed,
                          foregroundColor: DrivoCheckoutTokens.surfaceWhite,
                          disabledBackgroundColor: DrivoCheckoutTokens.dangerRed
                              .withValues(alpha: 0.45),
                          disabledForegroundColor:
                              DrivoCheckoutTokens.surfaceWhite,
                          elevation: 0,
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontSize: 14.2,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: const Text(
                          'Xác nhận hủy chuyến theo BR-02',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    if (state.errorMessage != null) ...<Widget>[
                      const SizedBox(height: 12),
                      DrivoTrustNoticeBanner(
                        tone: DrivoNoticeTone.danger,
                        title: 'Không thể hủy chuyến',
                        message: state.errorMessage!,
                      ),
                    ],
                    if (state.statusBanner != null) ...<Widget>[
                      const SizedBox(height: 12),
                      DrivoTrustNoticeBanner(
                        tone: DrivoNoticeTone.emerald,
                        title: 'Đã ghi nhận yêu cầu hủy chuyến',
                        message: state.statusBanner!,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CancellationBreakdownCard extends StatelessWidget {
  const _CancellationBreakdownCard({required this.preview});

  final CancellationPreviewEntity preview;

  @override
  Widget build(BuildContext context) {
    final isOwner = preview.initiator == CancellationInitiator.owner;
    final hasForfeit = preview.forfeitedAmount.amount > 0;
    final totalBasis =
        preview.refundAmountToRenter.amount + preview.forfeitedAmount.amount;
    final int refundFlex = totalBasis > 0
        ? ((preview.refundAmountToRenter.amount * 1000) ~/ totalBasis).clamp(
            0,
            1000,
          )
        : 1000;
    final int forfeitFlex = totalBasis > 0
        ? (1000 - refundFlex).clamp(0, 1000)
        : 0;

    return DrivoSectionCard(
      key: const Key('cancel_preview_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isOwner
                    ? DrivoCheckoutTokens.dangerSoftBg
                    : hasForfeit
                    ? DrivoCheckoutTokens.warningAmberBg
                    : DrivoCheckoutTokens.emeraldBadgeBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isOwner
                      ? DrivoCheckoutTokens.dangerSoftBorder
                      : hasForfeit
                      ? DrivoCheckoutTokens.warningAmberBorder
                      : DrivoCheckoutTokens.emeraldSoftBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    isOwner
                        ? Icons.gavel_rounded
                        : hasForfeit
                        ? Icons.receipt_long_outlined
                        : Icons.verified_rounded,
                    size: 15,
                    color: isOwner
                        ? DrivoCheckoutTokens.dangerRed
                        : hasForfeit
                        ? DrivoCheckoutTokens.warningAmberText
                        : DrivoCheckoutTokens.emeraldDark,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      preview.tierLabelVi,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: isOwner
                            ? DrivoCheckoutTokens.dangerRed
                            : hasForfeit
                            ? DrivoCheckoutTokens.warningAmberText
                            : DrivoCheckoutTokens.emeraldDark,
                        height: 1.25,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Thanh trực quan tỷ trọng Hoàn trả (Emerald) so với Khấu trừ phí hủy (Đỏ)
          Column(
            key: const Key('cancel_refund_progress_bar'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Wrap(
                spacing: 12,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                children: <Widget>[
                  _LegendDot(
                    color: DrivoCheckoutTokens.emeraldGreen,
                    label: 'Hoàn về Khách thuê',
                  ),
                  _LegendDot(
                    color: DrivoCheckoutTokens.dangerRed,
                    label: 'Khấu trừ phí hủy',
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 10,
                  child: Row(
                    children: <Widget>[
                      if (refundFlex > 0)
                        Expanded(
                          flex: refundFlex,
                          child: const ColoredBox(
                            color: DrivoCheckoutTokens.emeraldGreen,
                          ),
                        ),
                      if (forfeitFlex > 0)
                        Expanded(
                          flex: forfeitFlex,
                          child: const ColoredBox(
                            color: DrivoCheckoutTokens.dangerRed,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          PaymentAmountRow(
            label: 'Tiền giữ chỗ (Đặt cọc 30%)',
            value: preview.bookingDepositPaid.format(),
          ),
          PaymentAmountRow(
            label: 'Phần còn lại & Cọc bảo đảm',
            value: preview.remainingAndSecurityPaid.format(),
          ),
          PaymentAmountRow(
            label: 'Khoản khấu trừ phí hủy',
            value: preview.forfeitedAmount.format(),
            bold: hasForfeit,
            valueColor: hasForfeit
                ? DrivoCheckoutTokens.dangerRed
                : DrivoCheckoutTokens.emeraldDark,
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: DrivoCheckoutTokens.emeraldSoftBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: DrivoCheckoutTokens.emeraldSoftBorder),
            ),
            child: PaymentAmountRow(
              label: 'Tổng hoàn về Khách thuê qua TGTT',
              value: preview.refundAmountToRenter.format(),
              bold: true,
              labelColor: DrivoCheckoutTokens.emeraldDark,
              valueColor: DrivoCheckoutTokens.emeraldDark,
              verticalPadding: 0,
            ),
          ),
          if (isOwner) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              key: const Key('cancel_owner_penalty_callout'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DrivoCheckoutTokens.warningAmberBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: DrivoCheckoutTokens.warningAmberBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Row(
                    children: <Widget>[
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: DrivoCheckoutTokens.dangerRed,
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Chế tài Chủ xe hủy chuyến (Điều 328 BLDS)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: DrivoCheckoutTokens.warningAmberText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  PaymentAmountRow(
                    label: 'Chế tài chủ xe hủy (Điều 328 BLDS, có trần)',
                    value: preview.ownerPenaltyAmount.format(),
                    bold: true,
                    labelColor: DrivoCheckoutTokens.warningAmberText,
                    valueColor: DrivoCheckoutTokens.dangerRed,
                    verticalPadding: 2,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '• Tự động khóa lịch xe ngày hủy trên sàn & giảm điểm hiển thị.\n'
                    '• Kích hoạt yêu cầu tìm xe thay thế (hỗ trợ chênh lệch từ doanh thu sàn).',
                    style: TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w500,
                      color: DrivoCheckoutTokens.warningAmberText,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: DrivoCheckoutTokens.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: DrivoCheckoutTokens.cardBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 15,
                    color: DrivoCheckoutTokens.mutedGray,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    preview.legalBasisNoteVi,
                    style: const TextStyle(
                      fontSize: 11.8,
                      color: DrivoCheckoutTokens.bodySlate,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: DrivoCheckoutTokens.bodySlate,
          ),
        ),
      ],
    );
  }
}
