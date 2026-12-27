import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/dispute_controller.dart';
import '../domain/entities/dispute_entities.dart';

/// Màn hình Trung tâm Tranh chấp cửa sổ 24 giờ (`SETTLEMENT_WINDOW_24H -> DISPUTED`, `BR-06`, `BR-07`, Sprint 7).
///
/// Bao gồm:
/// - Mở khiếu nại hư hỏng kín trong cửa sổ 24h sau Check-out.
/// - Đính kèm ảnh / video WORM có mã băm SHA-256.
/// - Chỉ báo tạm đóng băng cọc bảo đảm tại đối tác TGTT.
/// - Bảng tính bồi thường ngày xe nằm xưởng (Loss of Use) có trần theo tham số hệ thống.
/// - Xem quyết định phân bổ của Admin & gửi tối đa **1 lần kháng nghị** trong SLA.
class DisputeCenterScreen extends ConsumerStatefulWidget {
  const DisputeCenterScreen({
    required this.bookingId,
    this.bookingStatusApi = 'SETTLEMENT_WINDOW_24H',
    this.depositGuarantee = const Money.vnd(15000000),
    this.dailyBaseRate = const Money.vnd(900000),
    super.key,
  });

  final String bookingId;
  final String bookingStatusApi;
  final Money depositGuarantee;
  final Money dailyBaseRate;

  @override
  ConsumerState<DisputeCenterScreen> createState() =>
      _DisputeCenterScreenState();
}

class _DisputeCenterScreenState extends ConsumerState<DisputeCenterScreen> {
  static const List<int> _repairDayPresets = <int>[0, 2, 5, 8];

  final TextEditingController _descriptionCtrl = TextEditingController();
  final TextEditingController _appealCtrl = TextEditingController();
  late final DateTime _checkoutAtUtc;

  @override
  void initState() {
    super.initState();
    _checkoutAtUtc = DateTime.now().toUtc().subtract(const Duration(hours: 3));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final activeRole = ref.read(sessionProvider).activeRole;
      unawaited(
        ref
            .read(
              disputeControllerProvider((
                bookingId: widget.bookingId,
                activeRole: activeRole,
              )).notifier,
            )
            .initialize(
              dailyBaseRate: widget.dailyBaseRate,
              depositGuarantee: widget.depositGuarantee,
            ),
      );
    });
  }

  @override
  void dispose() {
    _descriptionCtrl.dispose();
    _appealCtrl.dispose();
    super.dispose();
  }

  ({String label, DrivoNoticeTone tone, IconData icon}) _resolveStatusPill(
    DisputeCaseEntity? dispute,
    int windowHours,
  ) {
    if (dispute == null) {
      return (
        label: 'Cửa sổ ${windowHours}h',
        tone: DrivoNoticeTone.info,
        icon: Icons.schedule_rounded,
      );
    }
    return switch (dispute.status) {
      DisputeCaseStatus.open => (
        label: 'Đã đóng băng cọc',
        tone: DrivoNoticeTone.warning,
        icon: Icons.lock_clock_outlined,
      ),
      DisputeCaseStatus.underAdminReview => (
        label: 'Đang thẩm định',
        tone: DrivoNoticeTone.info,
        icon: Icons.policy_outlined,
      ),
      DisputeCaseStatus.resolved => (
        label: 'Đã phân bổ',
        tone: DrivoNoticeTone.emerald,
        icon: Icons.check_circle_outline_rounded,
      ),
      DisputeCaseStatus.appealed => (
        label: 'Đang kháng nghị',
        tone: DrivoNoticeTone.warning,
        icon: Icons.gavel_rounded,
      ),
      DisputeCaseStatus.appealResolved => (
        label: 'Đã chốt kháng nghị',
        tone: DrivoNoticeTone.emerald,
        icon: Icons.verified_rounded,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: widget.bookingId, activeRole: activeRole);
    final state = ref.watch(disputeControllerProvider(key));
    final controller = ref.read(disputeControllerProvider(key).notifier);
    final dispute = state.disputeCase;
    final lou = dispute?.resolution?.lossOfUse ?? state.lossOfUsePreview;
    final slaTimeline = state.slaTimeline;
    final windowHours = state.policy?.hiddenDamageWindowHours ?? 24;
    final statusPill = _resolveStatusPill(dispute, windowHours);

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
            'Tranh chấp 24h · ${widget.bookingId}',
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
                  key: const Key('dispute_status_pill'),
                  label: statusPill.label,
                  tone: statusPill.tone,
                  icon: statusPill.icon,
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          key: const Key('dispute_scroll'),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: <Widget>[
            DrivoTrustNoticeBanner(
              key: const Key('dispute_frozen_deposit_banner'),
              tone: dispute != null && dispute.isDepositFrozen
                  ? DrivoNoticeTone.warning
                  : DrivoNoticeTone.info,
              icon: Icons.lock_clock_outlined,
              title: dispute != null && dispute.isDepositFrozen
                  ? 'Cọc bảo đảm đang tạm đóng băng tại TGTT'
                  : 'Cửa sổ khiếu nại hư hỏng kín $windowHours giờ (BR-06)',
              message:
                  'Khoản cọc bảo đảm: ${widget.depositGuarantee.format()} · '
                  'Phân xử dựa trên bằng chứng ảnh/video bất biến WORM (SHA-256).',
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                const DrivoTripStatusPill(
                  key: Key('dispute_worm_sha256_pill'),
                  label: 'Chứng cứ WORM · SHA-256',
                  tone: DrivoNoticeTone.emerald,
                  icon: Icons.verified_user_outlined,
                ),
                DrivoTripStatusPill(
                  label: dispute == null
                      ? 'Đã đính kèm: ${state.attachedEvidence.length} tệp'
                      : 'Tệp WORM: ${dispute.evidenceItems.length}',
                  tone: DrivoNoticeTone.info,
                  icon: Icons.perm_media_outlined,
                ),
              ],
            ),
            if (state.statusBanner != null) ...<Widget>[
              const SizedBox(height: 10),
              DrivoTrustNoticeBanner(
                key: const Key('dispute_status_banner'),
                tone: DrivoNoticeTone.emerald,
                icon: Icons.verified_rounded,
                title: 'Trạng thái hồ sơ tranh chấp',
                message: state.statusBanner,
              ),
            ],
            if (state.errorMessage != null) ...<Widget>[
              const SizedBox(height: 10),
              DrivoTrustNoticeBanner(
                key: const Key('dispute_error_banner'),
                tone: DrivoNoticeTone.danger,
                icon: Icons.error_outline_rounded,
                title: 'Kiểm tra lại thông tin khiếu nại',
                message: state.errorMessage,
              ),
            ],
            const SizedBox(height: 8),
            if (dispute == null) ...<Widget>[
              DrivoSectionCard(
                key: const Key('dispute_filing_card'),
                title: 'Mở hồ sơ khiếu nại hư hỏng kín',
                subtitle: 'SETTLEMENT_WINDOW_24H -> DISPUTED · Cửa sổ BR-06',
                icon: Icons.gavel_outlined,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Nhóm hư hỏng / bất đồng',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: DrivoCheckoutTokens.bodyDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: DisputeCategory.values
                          .map(
                            (category) => _buildCategoryChip(
                              category: category,
                              selected: state.selectedCategory == category,
                              onTap: () => controller.selectCategory(category),
                            ),
                          )
                          .toList(growable: false),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      key: const Key('dispute_description_field'),
                      controller: _descriptionCtrl,
                      maxLines: 2,
                      decoration:
                          DrivoCheckoutTokens.floatingInputDecoration(
                            labelText: 'Mô tả chi tiết vị trí hư hại & chênh lệch so với Check-in',
                            hintText: 'Ghi rõ vị trí, mức độ hư hỏng và thời điểm phát hiện...',
                          ).copyWith(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                          ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        const Text(
                          'Ngày nằm xưởng ước tính:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: DrivoCheckoutTokens.bodyDark,
                          ),
                        ),
                        for (final days in _repairDayPresets)
                          _buildRepairDayChip(
                            days: days,
                            selected: state.estimatedRepairDays == days,
                            onTap: () => controller.updateRepairDays(
                              days: days,
                              dailyBaseRate: widget.dailyBaseRate,
                              depositGuarantee: widget.depositGuarantee,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: <Widget>[
                        OutlinedButton.icon(
                          key: const Key('dispute_add_photo_evidence_button'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: DrivoCheckoutTokens.deepNavy,
                            side: const BorderSide(
                              color: DrivoCheckoutTokens.electricTeal,
                            ),
                            shape: const StadiumBorder(),
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () {
                            final idx = state.attachedEvidence.length + 1;
                            controller.attachWormEvidence(
                              DisputeEvidenceItem(
                                mediaId: 'worm_photo_${widget.bookingId}_$idx',
                                mediaType: DisputeEvidenceMediaType.photo,
                                sha256Hash: '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08',
                                serverTimestampUtc: DateTime.now().toUtc(),
                                caption: 'Ảnh WORM hư hại #$idx',
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.photo_camera_outlined,
                            size: 16,
                            color: DrivoCheckoutTokens.electricTealDark,
                          ),
                          label: const Text('Đính kèm ảnh WORM'),
                        ),
                        OutlinedButton.icon(
                          key: const Key('dispute_add_video_evidence_button'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: DrivoCheckoutTokens.deepNavy,
                            side: const BorderSide(
                              color: DrivoCheckoutTokens.outlineBorder,
                            ),
                            shape: const StadiumBorder(),
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () {
                            final idx = state.attachedEvidence.length + 1;
                            controller.attachWormEvidence(
                              DisputeEvidenceItem(
                                mediaId: 'worm_video_${widget.bookingId}_$idx',
                                mediaType: DisputeEvidenceMediaType.video,
                                sha256Hash: 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
                                serverTimestampUtc: DateTime.now().toUtc(),
                                caption: 'Video WORM hiện trường #$idx',
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.videocam_outlined,
                            size: 16,
                            color: DrivoCheckoutTokens.electricTealDark,
                          ),
                          label: const Text('Đính kèm video WORM'),
                        ),
                      ],
                    ),
                    if (state.attachedEvidence.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      for (final ev in state.attachedEvidence)
                        Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: DrivoCheckoutTokens.emeraldSoftBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: DrivoCheckoutTokens.emeraldSoftBorder,
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                ev.mediaType == DisputeEvidenceMediaType.video
                                    ? Icons.movie_outlined
                                    : Icons.image_outlined,
                                size: 18,
                                color: DrivoCheckoutTokens.emeraldDark,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      '${ev.caption} (${ev.mediaType.labelVi})',
                                      style: const TextStyle(
                                        fontSize: 12.2,
                                        fontWeight: FontWeight.w700,
                                        color: DrivoCheckoutTokens.deepNavy,
                                      ),
                                    ),
                                    Text(
                                      'SHA-256: ${ev.sha256Hash.substring(0, 14)}... · WORM Locked',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: DrivoCheckoutTokens.emeraldDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                    const SizedBox(height: 14),
                    DrivoGradientPillButton(
                      buttonKey: const Key('dispute_submit_button'),
                      icon: Icons.gavel_rounded,
                      label: 'Gửi hồ sơ tranh chấp & Đóng băng cọc tại TGTT',
                      onPressed: state.isSubmitting
                          ? null
                          : () => unawaited(
                              controller.fileHiddenDamageDispute(
                                bookingStatusApi: widget.bookingStatusApi,
                                description: _descriptionCtrl.text,
                                frozenDeposit: widget.depositGuarantee,
                                checkoutCompletedAtUtc: _checkoutAtUtc,
                                dailyBaseRate: widget.dailyBaseRate,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ] else ...<Widget>[
              DrivoSectionCard(
                key: const Key('dispute_case_detail_card'),
                title: 'Hồ sơ ${dispute.disputeId}',
                subtitle: dispute.status.labelVi,
                icon: Icons.folder_shared_outlined,
                trailing: DrivoTripStatusPill(
                  label: statusPill.label,
                  tone: statusPill.tone,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _infoRow('Hạng mục', dispute.category.labelVi),
                    const SizedBox(height: 4),
                    _infoRow('Nội dung', dispute.description),
                    const SizedBox(height: 4),
                    _infoRow(
                      'Bằng chứng WORM',
                      '${dispute.evidenceItems.length} tệp (SHA-256)',
                    ),
                    const SizedBox(height: 4),
                    _infoRow(
                      'Số lần kháng nghị',
                      '${dispute.appealCount}/${dispute.maxAppealCount} lần theo SLA',
                    ),
                  ],
                ),
              ),
              if (slaTimeline != null) ...<Widget>[
                const SizedBox(height: 12),
                _buildSlaTimelineCard(slaTimeline, state, controller),
              ],
            ],
            if (lou != null) ...<Widget>[
              const SizedBox(height: 12),
              DrivoSectionCard(
                key: const Key('dispute_loss_of_use_card'),
                title: 'Bảng tính Loss of Use có trần (BR-04)',
                subtitle: 'Tham số tính toán đọc động từ cấu hình hệ thống',
                icon: Icons.calculate_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _infoRow(
                      'Số ngày áp trần',
                      '${lou.cappedRepairDays}/${lou.requestedRepairDays} ngày',
                    ),
                    const SizedBox(height: 4),
                    _infoRow(
                      'Hệ số bồi thường/ngày',
                      '${(lou.dailyCompensationRate * 100).round()}% giá thuê/ngày',
                    ),
                    const SizedBox(height: 4),
                    _infoRow(
                      'Trần tối đa theo quy chế',
                      lou.capAmount.format(),
                    ),
                    const Divider(
                      height: 18,
                      color: DrivoCheckoutTokens.cardBorder,
                    ),
                    Row(
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            'Mức Loss of Use dự kiến sau trần',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: DrivoCheckoutTokens.deepNavy,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          lou.finalCappedLossOfUse.format(),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: DrivoCheckoutTokens.electricTealDark,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (dispute?.resolution != null) ...<Widget>[
              const SizedBox(height: 12),
              DrivoSectionCard(
                key: const Key('dispute_resolution_card'),
                title: 'Phân bổ từ Dispute Center',
                subtitle: 'Quyết định đối chiếu chứng cứ WORM SHA-256',
                icon: Icons.balance_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _infoRow(
                      'Trách nhiệm khách thuê',
                      dispute!.resolution!.renterLiability.format(),
                    ),
                    const SizedBox(height: 4),
                    _infoRow(
                      'Phân bổ cho chủ xe',
                      dispute.resolution!.ownerAward.format(),
                    ),
                    const SizedBox(height: 4),
                    _infoRow(
                      'Hoàn cọc cho khách thuê',
                      dispute.resolution!.depositRefundToRenter.format(),
                      highlight: true,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: DrivoCheckoutTokens.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: DrivoCheckoutTokens.cardBorder,
                        ),
                      ),
                      child: Text(
                        dispute.resolution!.rationaleVi,
                        style: const TextStyle(
                          fontSize: 12.2,
                          color: DrivoCheckoutTokens.bodyDark,
                          height: 1.35,
                        ),
                      ),
                    ),
                    if (dispute.status == DisputeCaseStatus.resolved &&
                        dispute.appealCount <
                            dispute.maxAppealCount) ...<Widget>[
                      const Divider(
                        height: 22,
                        color: DrivoCheckoutTokens.cardBorder,
                      ),
                      TextField(
                        key: const Key('dispute_appeal_reason_field'),
                        controller: _appealCtrl,
                        maxLines: 2,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText:
                              'Lý do kháng nghị (tối đa 1 lần trong SLA)',
                          hintText:
                              'Cung cấp lý do và chứng cứ đối chiếu bổ sung...',
                        ),
                      ),
                      const SizedBox(height: 10),
                      DrivoGradientPillButton(
                        buttonKey: const Key('dispute_submit_appeal_button'),
                        icon: Icons.rate_review_outlined,
                        label: 'Gửi kháng nghị (1 lần duy nhất)',
                        onPressed: state.isSubmitting
                            ? null
                            : () => unawaited(
                                controller.submitAppeal(
                                  appealReason: _appealCtrl.text,
                                ),
                              ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChip({
    required DisputeCategory category,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected
          ? DrivoCheckoutTokens.iceTintBg
          : DrivoCheckoutTokens.surfaceMuted,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? DrivoCheckoutTokens.electricTeal
              : DrivoCheckoutTokens.cardBorder,
          width: selected ? 1.3 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('dispute_category_chip_${category.apiValue}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (selected) ...<Widget>[
                const Icon(
                  Icons.check_rounded,
                  size: 13,
                  color: DrivoCheckoutTokens.electricTealDark,
                ),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  category.labelVi,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? DrivoCheckoutTokens.electricTealDark
                        : DrivoCheckoutTokens.bodyDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRepairDayChip({
    required int days,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected
          ? DrivoCheckoutTokens.iceTintBg
          : DrivoCheckoutTokens.surfaceMuted,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? DrivoCheckoutTokens.electricTeal
              : DrivoCheckoutTokens.cardBorder,
          width: selected ? 1.3 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('dispute_repair_days_$days'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
          child: Text(
            '$days ngày',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.8,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected
                  ? DrivoCheckoutTokens.electricTealDark
                  : DrivoCheckoutTokens.deepNavy,
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool highlight = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.2,
              color: DrivoCheckoutTokens.bodySlate,
              height: 1.35,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
              color: highlight
                  ? DrivoCheckoutTokens.emeraldDark
                  : DrivoCheckoutTokens.deepNavy,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSlaTimelineCard(
    DisputeSlaTimeline timeline,
    DisputeUiState state,
    DisputeController controller,
  ) {
    String formatDuration(Duration d) {
      if (d <= Duration.zero) {
        return '00g 00p (Hết hạn)';
      }
      final hours = d.inHours;
      final minutes = d.inMinutes.remainder(60);
      return '${hours}g ${minutes.toString().padLeft(2, '0')}p';
    }

    return DrivoSectionCard(
      key: const Key('dispute_sla_timeline_card'),
      title: 'Tiến độ SLA tự động',
      subtitle: 'Automated Dispute Center',
      icon: Icons.timeline_outlined,
      trailing: DrivoTripStatusPill(
        label: timeline.autoExecuteTriggered ? 'Đã thực thi' : 'Đang đếm SLA',
        tone: timeline.autoExecuteTriggered
            ? DrivoNoticeTone.danger
            : DrivoNoticeTone.info,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            timeline.autoExecuteTriggered
                ? 'Trạng thái: Đã tự động thực thi sau khi hết SLA'
                : 'Mốc hiện tại: ${timeline.currentStage.labelVi} · Còn lại: ${formatDuration(timeline.activeRemaining)}',
            key: const Key('dispute_sla_countdown_text'),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: timeline.autoExecuteTriggered
                  ? DrivoCheckoutTokens.dangerRed
                  : DrivoCheckoutTokens.electricTealDark,
            ),
          ),
          const SizedBox(height: 10),
          for (final stage in timeline.stages)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    switch (stage.status) {
                      DisputeSlaStageStatus.completed =>
                        Icons.check_circle_rounded,
                      DisputeSlaStageStatus.active => Icons.timelapse_outlined,
                      DisputeSlaStageStatus.expiredAutoExecuted =>
                        Icons.bolt_rounded,
                      DisputeSlaStageStatus.upcoming =>
                        Icons.radio_button_unchecked,
                    },
                    size: 18,
                    color: switch (stage.status) {
                      DisputeSlaStageStatus.completed =>
                        DrivoCheckoutTokens.emeraldGreen,
                      DisputeSlaStageStatus.active =>
                        DrivoCheckoutTokens.electricTeal,
                      DisputeSlaStageStatus.expiredAutoExecuted =>
                        DrivoCheckoutTokens.dangerRed,
                      DisputeSlaStageStatus.upcoming =>
                        DrivoCheckoutTokens.outlineBorder,
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Wrap(
                          spacing: 6,
                          runSpacing: 2,
                          children: <Widget>[
                            Text(
                              stage.stage.labelVi,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: DrivoCheckoutTokens.deepNavy,
                              ),
                            ),
                            Text(
                              '· ${stage.status.labelVi}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: DrivoCheckoutTokens.mutedGray,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          stage.noteVi,
                          style: const TextStyle(
                            fontSize: 12,
                            color: DrivoCheckoutTokens.bodySlate,
                          ),
                        ),
                        if (stage.status == DisputeSlaStageStatus.active)
                          Text(
                            'Đếm ngược SLA: ${formatDuration(stage.remainingDuration)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: DrivoCheckoutTokens.electricTealDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          Container(
            key: const Key('dispute_auto_execute_summary_box'),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: timeline.autoExecuteTriggered
                  ? DrivoCheckoutTokens.dangerSoftBg
                  : DrivoCheckoutTokens.infoBlueBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: timeline.autoExecuteTriggered
                    ? DrivoCheckoutTokens.dangerSoftBorder
                    : const Color(0xFFBAE6FD),
              ),
            ),
            child: Text(
              timeline.autoExecuteSummaryVi,
              style: TextStyle(
                fontSize: 12,
                color: timeline.autoExecuteTriggered
                    ? DrivoCheckoutTokens.dangerRed
                    : DrivoCheckoutTokens.infoBlueText,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              OutlinedButton.icon(
                key: const Key('dispute_refresh_sla_button'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: DrivoCheckoutTokens.deepNavy,
                  side: const BorderSide(
                    color: DrivoCheckoutTokens.outlineBorder,
                  ),
                  shape: const StadiumBorder(),
                ),
                onPressed: controller.refreshSlaTimeline,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Cập nhật bộ đếm SLA'),
              ),
              FilterChip(
                key: const Key('dispute_preauth_mode_chip'),
                selected: state.isPreAuthGuarantee,
                selectedColor: DrivoCheckoutTokens.iceTintBg,
                backgroundColor: DrivoCheckoutTokens.surfaceMuted,
                checkmarkColor: DrivoCheckoutTokens.electricTealDark,
                side: BorderSide(
                  color: state.isPreAuthGuarantee
                      ? DrivoCheckoutTokens.electricTeal
                      : DrivoCheckoutTokens.cardBorder,
                ),
                shape: const StadiumBorder(),
                label: Text(
                  state.isPreAuthGuarantee
                      ? 'Bảo đảm: Pre-auth thẻ'
                      : 'Bảo đảm: Cọc TGTT',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                ),
                onSelected: controller.setPreAuthGuaranteeMode,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
