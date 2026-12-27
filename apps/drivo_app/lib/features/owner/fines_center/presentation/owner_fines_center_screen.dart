import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../application/fines_controller.dart';
import '../domain/fines_entities.dart';

/// Màn hình Trung tâm Phạt nguội của Chủ xe (`/o/fines` — Sprint 7 / BR-08 / NĐ 168/2024).
///
/// Chủ xe tải ảnh thông báo VNeTraffic/VNeID/CSGT + gợi ý OCR biển số & thời điểm ->
/// tự khớp hợp đồng `[start_at, end_at]` -> tải "Hồ sơ giải trình CSGT" PDF có watermark
/// (lưu ≥ 12 tháng, không tải ảnh gốc CCCD/GPLX của khách) -> thông báo khách & đối soát `Fine_Hold_30d`.
class OwnerFinesCenterScreen extends ConsumerStatefulWidget {
  const OwnerFinesCenterScreen({super.key});

  @override
  ConsumerState<OwnerFinesCenterScreen> createState() =>
      _OwnerFinesCenterScreenState();
}

class _OwnerFinesCenterScreenState
    extends ConsumerState<OwnerFinesCenterScreen> {
  final TextEditingController _plateCtrl = TextEditingController();
  final TextEditingController _noticeCodeCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();

  TrafficFineSource _source = TrafficFineSource.vneTraffic;
  DateTime _violationAtUtc = DateTime.now().toUtc().subtract(
    const Duration(days: 5),
  );
  String _uploadedPhotoMediaId = 'media-vnt-notice-preview';

  @override
  void dispose() {
    _plateCtrl.dispose();
    _noticeCodeCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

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

  void _showCsgtDossierPreviewSheet(
    BuildContext context, {
    required TrafficFineCase fine,
    required OwnerBookingFineWindow? matchedWindow,
    required VoidCallback? onDownload,
  }) {
    final dossier = fine.dossier;
    if (dossier == null) {
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DrivoOwnerTokens.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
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
                    const DrivoOfficialSealArtwork(size: 42),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Xem trước Hồ sơ giải trình CSGT (PDF)',
                            key: Key('csgt_dossier_preview_sheet_title'),
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: DrivoOwnerTokens.deepNavy,
                            ),
                          ),
                          Text(
                            'Mã hồ sơ: ${dossier.dossierId} · Đơn ${dossier.bookingId}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: DrivoOwnerTokens.mutedGray,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  key: const Key('csgt_dossier_watermark_box'),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: DrivoOwnerTokens.deepNavy.withValues(
                            alpha: 0.08,
                          ),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: DrivoOwnerTokens.deepNavy.withValues(
                              alpha: 0.25,
                            ),
                          ),
                        ),
                        child: Text(
                          'WATERMARK: ${dossier.watermarkText}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: DrivoOwnerTokens.deepNavy,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _DossierCheckItem(
                        included: dossier.includesElectronicContract,
                        label: 'Hợp đồng điện tử có dấu thời gian CA',
                      ),
                      _DossierCheckItem(
                        included: dossier.includesWormHandoverProof,
                        label: 'Biên bản bàn giao 16+ điểm bất biến (WORM)',
                      ),
                      _DossierCheckItem(
                        included: dossier.includesMaskedDriverSummary,
                        label: 'Tóm tắt người thuê đã che dữ liệu nhạy cảm',
                      ),
                      _DossierCheckItem(
                        included: dossier.rawRenterIdImagesExcluded,
                        label: 'Luật 91/2025: Đã loại bỏ ảnh gốc CCCD/GPLX của khách',
                      ),
                      const Divider(
                        height: 18,
                        color: DrivoOwnerTokens.cardBorder,
                      ),
                      Text(
                        'Biển số: ${fine.licensePlate} · Thông báo: ${fine.authorityNoticeCode}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: DrivoOwnerTokens.deepNavy,
                        ),
                      ),
                      if (matchedWindow != null) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(
                          'Khung giờ hợp đồng [start_at, end_at]: '
                          '${formatVietnamDateTime(matchedWindow.startAtUtc)} – '
                          '${formatVietnamDateTime(matchedWindow.endAtUtc)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: DrivoOwnerTokens.bodySlate,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        'Lưu trữ chứng cứ đến: ${formatVietnamDate(dossier.retentionUntilUtc)} (≥ 12 tháng · NĐ 168/2024)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: DrivoOwnerTokens.emeraldDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (onDownload != null)
                  DrivoGradientPillButton(
                    buttonKey: const Key('csgt_dossier_sheet_download_btn'),
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      onDownload();
                    },
                    icon: Icons.picture_as_pdf_outlined,
                    label: 'Tải PDF có Watermark',
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    key: const Key('csgt_dossier_sheet_close_btn'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DrivoOwnerTokens.deepNavy,
                      side: const BorderSide(
                        color: DrivoOwnerTokens.outlineBorder,
                      ),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    child: const Text('Đóng'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ownerFinesControllerProvider);
    final controller = ref.read(ownerFinesControllerProvider.notifier);

    if (!state.canManageFines) {
      return Scaffold(
        backgroundColor: DrivoOwnerTokens.surfaceMuted,
        appBar: _buildAppBar(title: 'Trung tâm Phạt nguội (NĐ 168/2024)'),
        body: const FleetStaffRestrictedCard(
          moduleName: 'Trung tâm Phạt nguội & Đối soát Fine_Hold_30d',
        ),
      );
    }

    return Scaffold(
      backgroundColor: DrivoOwnerTokens.surfaceMuted,
      appBar: _buildAppBar(title: 'Trung tâm Phạt nguội (BR-08)'),
      body: state.isLoading && state.fines.isEmpty
          ? const Center(
              child: CircularProgressIndicator(
                color: DrivoOwnerTokens.electricTeal,
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                DrivoTrustNoticeBanner(
                  key: const Key('fines_nd168_compliance_banner'),
                  tone: DrivoNoticeTone.info,
                  icon: Icons.gavel_rounded,
                  title: 'Quy chuẩn NĐ 168/2024 · BR-08 & Bảo mật Luật 91/2025',
                  message:
                      '• Hợp đồng điện tử & biên bản WORM lưu ≥ ${state.policy.evidenceRetentionMonths} tháng.\n'
                      '• Khoản cọc Fine_Hold_30d giữ tại TGTT: ${state.policy.depositHoldAmount.format()} tối đa ${state.policy.depositHoldDays} ngày.\n'
                      '• Chủ xe tải "Hồ sơ giải trình CSGT" PDF có watermark, không tải ảnh gốc CCCD/GPLX của khách.',
                ),
                const SizedBox(height: 12),
                _FineSupportPilotCard(
                  policy: state.pilotPolicy,
                  evaluation: state.pilotEvaluation,
                  onSimulateLossRatio: controller.updatePilotLossRatioPreview,
                ),
                const SizedBox(height: 12),
                OwnerStatusMessageBanner(
                  errorMessage: state.errorMessage,
                  feedbackMessage: state.feedbackMessage,
                ),
                DrivoSectionCard(
                  title: '1. Tải thông báo VNeTraffic / VNeID / CSGT',
                  subtitle:
                      'OCR tự điền & tự khớp khung giờ [start_at, end_at]',
                  icon: Icons.document_scanner_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      DropdownButtonFormField<TrafficFineSource>(
                        initialValue: _source,
                        isExpanded: true,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Nguồn thông báo phạt nguội',
                        ),
                        items: TrafficFineSource.values
                            .map(
                              (src) => DropdownMenuItem<TrafficFineSource>(
                                value: src,
                                child: Text(
                                  src.labelVi,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(growable: false),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _source = value);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const Key('fines_ocr_scan_btn'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: DrivoOwnerTokens.electricTealDark,
                            backgroundColor: DrivoOwnerTokens.iceTintBg,
                            side: const BorderSide(
                              color: DrivoOwnerTokens.electricTeal,
                              width: 1.2,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () async {
                            final res = await controller.scanNoticePhotoForOcr(
                              'vnetraffic_notice.jpg',
                            );
                            res.when(
                              success: (suggestion) {
                                setState(() {
                                  _source = suggestion.suggestedSource;
                                  _plateCtrl.text = suggestion.suggestedPlate;
                                  _noticeCodeCtrl.text =
                                      suggestion.suggestedNoticeCode;
                                  _amountCtrl.text = suggestion
                                      .suggestedFineAmount
                                      .amount
                                      .toString();
                                  _violationAtUtc =
                                      suggestion.suggestedViolationAtUtc;
                                  _uploadedPhotoMediaId =
                                      'media-ocr-${suggestion.suggestedNoticeCode}';
                                });
                              },
                              failure: (_) {},
                            );
                          },
                          icon: const Icon(
                            Icons.document_scanner_outlined,
                            size: 18,
                          ),
                          label: const Text(
                            'Tải ảnh thông báo & Gợi ý OCR biển số / thời điểm',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        key: const Key('fines_plate_field'),
                        controller: _plateCtrl,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Biển số xe vi phạm',
                          hintText: 'VD: 51H-456.78',
                        ),
                        onChanged: (_) {
                          controller.previewAutoMatch(
                            licensePlate: _plateCtrl.text,
                            violationAtUtc: _violationAtUtc,
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('fines_notice_code_field'),
                        controller: _noticeCodeCtrl,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Mã thông báo vi phạm VNeTraffic / CSGT',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('fines_amount_field'),
                        controller: _amountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Số tiền phạt dự kiến (VND)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (state.latestOcrSuggestion != null) ...<Widget>[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: DrivoOwnerTokens.surfaceMuted,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: DrivoOwnerTokens.cardBorder,
                            ),
                          ),
                          child: Text(
                            'OCR tự điền (${(state.latestOcrSuggestion!.confidence * 100).clamp(0, 99).toStringAsFixed(0)}% tin cậy · '
                            '${state.latestOcrSuggestion!.suggestedSource.labelVi})'
                            '${state.latestOcrSuggestion!.detectedViolationLocation != null ? ' · ${state.latestOcrSuggestion!.detectedViolationLocation}' : ''}.',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: DrivoOwnerTokens.bodySlate,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        'Thời điểm vi phạm: ${formatVietnamDateTime(_violationAtUtc)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: DrivoOwnerTokens.bodySlate,
                        ),
                      ),
                      if (state.matchedPreviewWindow != null) ...<Widget>[
                        const SizedBox(height: 10),
                        DrivoTrustNoticeBanner(
                          tone: DrivoNoticeTone.emerald,
                          icon: Icons.link_rounded,
                          title:
                              'Tự động khớp hợp đồng ${state.matchedPreviewWindow!.bookingId}',
                          message:
                              'Khách: ${state.matchedPreviewWindow!.renterDisplayName} · '
                              'Khung [start_at, end_at]: '
                              '${formatVietnamDateTime(state.matchedPreviewWindow!.startAtUtc)} – '
                              '${formatVietnamDateTime(state.matchedPreviewWindow!.endAtUtc)} · '
                              'Cọc Fine_Hold_30d còn giữ: ${state.matchedPreviewWindow!.fineHold30dRemaining.format()}.',
                        ),
                      ],
                      const SizedBox(height: 14),
                      DrivoGradientPillButton(
                        buttonKey: const Key('submit_traffic_fine_btn'),
                        onPressed: state.isSubmitting
                            ? null
                            : () async {
                                await controller.submitFineNotice(
                                  vehicleId:
                                      state.matchedPreviewWindow?.vehicleId ??
                                      'veh-hcm-002',
                                  licensePlate: _plateCtrl.text,
                                  source: _source,
                                  authorityNoticeCode: _noticeCodeCtrl.text,
                                  violationAtUtc: _violationAtUtc,
                                  fineAmount: Money.vnd(
                                    int.tryParse(_amountCtrl.text.trim()) ?? 0,
                                  ),
                                  noticeImageMediaId: _uploadedPhotoMediaId,
                                );
                              },
                        icon: Icons.upload_file_outlined,
                        label: 'Khớp hợp đồng & Sinh Hồ sơ giải trình CSGT',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Danh sách hồ sơ phạt nguội (${state.fines.length})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: DrivoOwnerTokens.deepNavy,
                        ),
                      ),
                    ),
                    const DrivoTripStatusPill(
                      label: 'Fine_Hold_30d',
                      tone: DrivoNoticeTone.info,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...state.fines.map((fine) {
                  final matchedWindow = fine.matchedBookingId == null
                      ? null
                      : state.bookingWindows
                            .where((w) => w.bookingId == fine.matchedBookingId)
                            .firstOrNull;
                  final downloadCb = fine.dossier == null
                      ? null
                      : () => controller.downloadCsgtDossierPdf(
                          fine.dossier!.dossierId,
                        );
                  return _TrafficFineCaseCard(
                    fine: fine,
                    matchedWindow: matchedWindow,
                    canRequestPilotSupport:
                        state.pilotEvaluation.isAcceptingNewClaims &&
                        fine.matchedBookingId != null,
                    onPreviewDossier: fine.dossier == null
                        ? null
                        : () => _showCsgtDossierPreviewSheet(
                            context,
                            fine: fine,
                            matchedWindow: matchedWindow,
                            onDownload: downloadCb,
                          ),
                    onDownloadDossier: downloadCb,
                    onNotifyRenter:
                        fine.matchedBookingId != null &&
                            fine.status != TrafficFineStatus.renterNotified &&
                            fine.status != TrafficFineStatus.settled
                        ? () => controller.notifyRenterAndTrackOffset(fine.id)
                        : null,
                    onRequestPilotSupport: () =>
                        controller.requestFineSupportPilotClaim(fine.id),
                  );
                }),
              ],
            ),
    );
  }
}

class _DossierCheckItem extends StatelessWidget {
  const _DossierCheckItem({required this.included, required this.label});

  final bool included;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            included
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked,
            size: 16,
            color: included
                ? DrivoOwnerTokens.emeraldGreen
                : DrivoOwnerTokens.mutedGray,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: DrivoOwnerTokens.bodyDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FineSupportPilotCard extends StatelessWidget {
  const _FineSupportPilotCard({
    required this.policy,
    required this.evaluation,
    required this.onSimulateLossRatio,
  });

  final FineSupportPilotPolicy policy;
  final FineSupportPilotEvaluation evaluation;
  final ValueChanged<double> onSimulateLossRatio;

  @override
  Widget build(BuildContext context) {
    final isClosed = !evaluation.isAcceptingNewClaims;
    final isWarning =
        evaluation.breakerStatus == FineSupportBreakerStatus.warning;
    final badgeTone = isClosed
        ? DrivoNoticeTone.danger
        : isWarning
        ? DrivoNoticeTone.warning
        : DrivoNoticeTone.emerald;
    final meterColor = isClosed
        ? DrivoOwnerTokens.dangerRed
        : isWarning
        ? const Color(0xFFD97706)
        : DrivoOwnerTokens.electricTeal;

    return DrivoSectionCard(
      key: const Key('fine_support_pilot_card'),
      title: 'Thí điểm Hỗ trợ Phạt nguội V1.5',
      subtitle: 'Circuit Breaker tự ngắt khi Loss Ratio vượt ngưỡng',
      icon: Icons.health_and_safety_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DrivoTripStatusPill(
            key: const Key('fine_pilot_breaker_badge'),
            label: evaluation.breakerStatus.labelVi,
            tone: badgeTone,
          ),
          const SizedBox(height: 8),
          Text(
            evaluation.statusMessageVi,
            style: const TextStyle(
              fontSize: 12.5,
              color: DrivoOwnerTokens.bodySlate,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Trần hỗ trợ: ${policy.supportCapPerCase.format()}/vụ · '
                  'Ngưỡng ngắt: > ${policy.circuitBreakerLossRatioPercent.toStringAsFixed(0)}%',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: DrivoOwnerTokens.bodySlate,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Loss ratio ${evaluation.currentLossRatioPercent.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: meterColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (evaluation.currentLossRatioPercent / 100.0).clamp(
                0.0,
                1.0,
              ),
              minHeight: 8,
              color: meterColor,
              backgroundColor: DrivoOwnerTokens.cardBorder,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Cam kết dịch vụ có trần tài trợ từ phí sàn (không phải hợp đồng bảo hiểm); '
            'cờ flag_v15_fine_support_pilot tự động tắt khi loss_ratio > ${policy.circuitBreakerLossRatioPercent.toStringAsFixed(0)}%.',
            style: const TextStyle(
              fontSize: 11.5,
              color: DrivoOwnerTokens.mutedGray,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              OutlinedButton(
                key: const Key('fine_pilot_sim_42_btn'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: DrivoOwnerTokens.emeraldDark,
                  side: const BorderSide(
                    color: DrivoOwnerTokens.emeraldSoftBorder,
                  ),
                  shape: const StadiumBorder(),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => onSimulateLossRatio(0.42),
                child: const Text('Ổn định 42%'),
              ),
              OutlinedButton(
                key: const Key('fine_pilot_sim_75_btn'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: DrivoOwnerTokens.warningAmberText,
                  side: const BorderSide(
                    color: DrivoOwnerTokens.warningAmberBorder,
                  ),
                  shape: const StadiumBorder(),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => onSimulateLossRatio(0.75),
                child: const Text('Cảnh báo 75%'),
              ),
              OutlinedButton(
                key: const Key('fine_pilot_sim_85_btn'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: DrivoOwnerTokens.dangerRed,
                  side: const BorderSide(
                    color: DrivoOwnerTokens.dangerSoftBorder,
                  ),
                  shape: const StadiumBorder(),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => onSimulateLossRatio(0.85),
                child: const Text('Ngắt >80% (85%)'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrafficFineCaseCard extends StatelessWidget {
  const _TrafficFineCaseCard({
    required this.fine,
    required this.matchedWindow,
    required this.canRequestPilotSupport,
    required this.onPreviewDossier,
    required this.onDownloadDossier,
    required this.onNotifyRenter,
    required this.onRequestPilotSupport,
  });

  final TrafficFineCase fine;
  final OwnerBookingFineWindow? matchedWindow;
  final bool canRequestPilotSupport;
  final VoidCallback? onPreviewDossier;
  final VoidCallback? onDownloadDossier;
  final VoidCallback? onNotifyRenter;
  final VoidCallback onRequestPilotSupport;

  DrivoNoticeTone _statusTone(TrafficFineStatus status) {
    return switch (status) {
      TrafficFineStatus.settled => DrivoNoticeTone.emerald,
      TrafficFineStatus.explanationGenerated ||
      TrafficFineStatus.matched => DrivoNoticeTone.info,
      TrafficFineStatus.renterNotified => DrivoNoticeTone.warning,
      TrafficFineStatus.unmatched => DrivoNoticeTone.danger,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DrivoSectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: DrivoOwnerTokens.deepNavy,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    fine.licensePlate,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: DrivoOwnerTokens.surfaceWhite,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                DrivoTripStatusPill(
                  label: fine.status.labelVi,
                  tone: _statusTone(fine.status),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Mã thông báo: ${fine.authorityNoticeCode} · ${fine.source.labelVi}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: DrivoOwnerTokens.deepNavy,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Vi phạm lúc: ${formatVietnamDateTime(fine.violationAtUtc)} · '
              'Mức phạt: ${fine.fineAmount.format()}',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: DrivoOwnerTokens.bodyDark,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: fine.matchedBookingId != null
                    ? DrivoOwnerTokens.iceTintBg
                    : DrivoOwnerTokens.warningAmberBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: fine.matchedBookingId != null
                      ? const Color(0xFF99E2EE)
                      : DrivoOwnerTokens.warningAmberBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    fine.matchedBookingId != null
                        ? 'Khớp hợp đồng ${fine.matchedBookingId} (${fine.renterDisplayName ?? ''})'
                        : 'Chưa khớp đơn trong khung [start_at, end_at]',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: fine.matchedBookingId != null
                          ? DrivoOwnerTokens.electricTealDark
                          : DrivoOwnerTokens.warningAmberText,
                    ),
                  ),
                  if (matchedWindow != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      'Khung [start_at, end_at]: '
                      '${formatVietnamDateTime(matchedWindow!.startAtUtc)} – '
                      '${formatVietnamDateTime(matchedWindow!.endAtUtc)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: DrivoOwnerTokens.bodySlate,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                DrivoTripStatusPill(
                  label:
                      'Fine_Hold_30d bù trừ: ${fine.fineHoldOffsetAmount.format()}',
                  tone: DrivoNoticeTone.emerald,
                  icon: Icons.payments_outlined,
                ),
                DrivoTripStatusPill(
                  label:
                      'Cọc còn giữ 30 ngày: ${fine.remainingFineHoldAmount.format()}',
                  tone: DrivoNoticeTone.info,
                  icon: Icons.schedule_outlined,
                ),
              ],
            ),
            if (fine.dossier != null) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: DrivoOwnerTokens.surfaceMuted,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: DrivoOwnerTokens.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Hồ sơ giải trình CSGT PDF (watermark)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: DrivoOwnerTokens.deepNavy,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '• ${fine.dossier!.watermarkText}\n'
                      '• Lưu trữ chứng cứ đến: ${formatVietnamDate(fine.dossier!.retentionUntilUtc)} (≥ 12 tháng)\n'
                      '• Ẩn ảnh gốc CCCD/GPLX khách thuê: ${fine.dossier!.rawRenterIdImagesExcluded ? 'Đã bảo vệ' : 'Chưa'}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: DrivoOwnerTokens.bodySlate,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                if (onPreviewDossier != null)
                  OutlinedButton.icon(
                    key: Key('preview_csgt_dossier_${fine.id}'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DrivoOwnerTokens.electricTealDark,
                      side: const BorderSide(
                        color: DrivoOwnerTokens.electricTeal,
                      ),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: onPreviewDossier,
                    icon: const Icon(Icons.visibility_outlined, size: 17),
                    label: const Text('Xem trước Hồ sơ CSGT'),
                  ),
                if (onDownloadDossier != null)
                  OutlinedButton.icon(
                    key: Key('download_csgt_pdf_${fine.id}'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DrivoOwnerTokens.deepNavy,
                      side: const BorderSide(
                        color: DrivoOwnerTokens.outlineBorder,
                      ),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: onDownloadDossier,
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                    label: const Text('Tải Hồ sơ giải trình CSGT (PDF)'),
                  ),
                if (onNotifyRenter != null)
                  DrivoGradientPillButton(
                    buttonKey: Key('notify_renter_fine_${fine.id}'),
                    expand: false,
                    height: 42,
                    onPressed: onNotifyRenter,
                    icon: Icons.notifications_active_outlined,
                    label: 'Thông báo khách & Đối soát Fine_Hold_30d',
                  ),
                if (fine.matchedBookingId != null)
                  OutlinedButton.icon(
                    key: Key('request_pilot_support_${fine.id}'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DrivoOwnerTokens.deepNavy,
                      side: const BorderSide(
                        color: DrivoOwnerTokens.cardBorder,
                      ),
                      backgroundColor: DrivoOwnerTokens.surfaceMuted,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: canRequestPilotSupport
                        ? onRequestPilotSupport
                        : null,
                    icon: const Icon(Icons.support_agent_outlined, size: 17),
                    label: const Text('Gửi yêu cầu Hỗ trợ Thí điểm'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
