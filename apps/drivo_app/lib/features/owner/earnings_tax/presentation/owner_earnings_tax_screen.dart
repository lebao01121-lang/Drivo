import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../application/earnings_controller.dart';
import '../domain/earnings_entities.dart';

/// Màn hình "Thu nhập & Thuế khấu trừ" (`/o/earnings` — Sprint 6).
///
/// Bật `drivo_secure_screen` (`FLAG_SECURE`), chỉ dùng thuật ngữ "Thu nhập chờ thanh toán" /
/// "Số dư đối soát" (tiền nằm tại TGTT được NHNN cấp phép), tách rõ hoa hồng `c_o`, thuế
/// khấu trừ nộp thay NĐ 117/2025, Rolling Reserve, bù trừ số dư âm & chứng từ PDF.
class OwnerEarningsTaxScreen extends ConsumerWidget {
  const OwnerEarningsTaxScreen({this.onNavigateRoute, super.key});

  final void Function(String routePath)? onNavigateRoute;

  void _openRoute(BuildContext context, String routePath) {
    final handler = onNavigateRoute;
    if (handler != null) {
      handler(routePath);
      return;
    }
    GoRouter.maybeOf(context)?.push(routePath);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(ownerEarningsControllerProvider);
    final controller = ref.read(ownerEarningsControllerProvider.notifier);
    final l10n = DrivoL10n.of(context);

    if (!state.canViewEarningsAndTax) {
      return ColoredBox(
        color: DrivoOwnerTokens.surfaceMuted,
        child: FleetStaffRestrictedCard(
          moduleName: 'Thu nhập chờ thanh toán, Số dư đối soát & Chứng từ thuế',
          onOpenCalendar: () => _openRoute(context, '/o/calendar'),
        ),
      );
    }

    final summary = state.summary;
    final policy = state.policy;
    final vatPercent = (policy.vatRate * 100).toStringAsFixed(1);
    final pitPercent = (policy.pitRate * 100).toStringAsFixed(1);
    final taxPercent = (policy.totalTaxRate * 100).toStringAsFixed(1);
    final commissionPercent = (policy.ownerCommissionRate * 100)
        .toStringAsFixed(1);
    final reserveRatePercent =
        (policy.reserveRateFor(summary?.trustTier ?? OwnerTrustTier.newOwner) *
                100)
            .toStringAsFixed(0);
    final reserveDays = policy.reserveHoldDaysFor(
      summary?.trustTier ?? OwnerTrustTier.newOwner,
    );

    return OwnerSecureScreenScope(
      badgeLabel:
          'Bảo vệ màn hình Thu nhập & Chứng từ thuế NĐ 117/2025 (FLAG_SECURE)',
      child: ColoredBox(
        color: DrivoOwnerTokens.surfaceMuted,
        child: state.isLoading && summary == null
            ? const Center(
                child: CircularProgressIndicator(
                  color: DrivoOwnerTokens.electricTeal,
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                children: <Widget>[
                  const Text(
                    'Thu nhập & Thuế khấu trừ',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: DrivoOwnerTokens.deepNavy,
                      letterSpacing: -0.25,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OwnerStatusMessageBanner(
                    errorMessage: state.errorMessage,
                    feedbackMessage: state.feedbackMessage,
                  ),
                  if (summary != null) ...<Widget>[
                    DrivoOwnerHeroBalanceCard(
                      key: const Key('owner_earnings_hero_balance_card'),
                      title: l10n.pendingEarningsTitle,
                      amountLabel: summary.pendingEarnings.format(),
                      subtitle: l10n.tgttPayoutNotice,
                      secondaryLabel: 'Số dư đối soát tổng kỳ (tại TGTT)',
                      secondaryValue: summary.reconciliationBalance.format(),
                      trailing: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: DrivoOwnerTokens.surfaceWhite.withValues(
                            alpha: 0.16,
                          ),
                          shape: StadiumBorder(
                            side: BorderSide(
                              color: DrivoOwnerTokens.surfaceWhite.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          child: Text(
                            summary.trustTier.labelVi,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: DrivoOwnerTokens.surfaceWhite,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (summary.payoutLockedUntilUtc != null) ...<Widget>[
                      const SizedBox(height: 10),
                      DrivoTrustNoticeBanner(
                        tone: DrivoNoticeTone.danger,
                        icon: Icons.lock_clock_rounded,
                        title:
                            'Tạm khóa chi trả ${policy.bankChangePayoutLockHours}h do đổi TK ngân hàng',
                        message:
                            'Tạm khóa chi trả ${policy.bankChangePayoutLockHours}h do đổi TK ngân hàng đến '
                            '${formatVietnamDateTime(summary.payoutLockedUntilUtc!)}.',
                      ),
                    ],
                    const SizedBox(height: 12),
                    DrivoSectionCard(
                      title: 'Đối soát chi trả T+1 & Rolling Reserve',
                      subtitle:
                          'Số dư đối soát tại đối tác TGTT được NHNN cấp phép · Chu kỳ ${summary.payoutCycleCode}',
                      icon: Icons.account_balance_rounded,
                      child: Column(
                        children: <Widget>[
                          _SummaryRow(
                            label:
                                'Rolling Reserve ($reserveRatePercent% / $reserveDays ngày · ${summary.trustTier.labelVi})',
                            value: summary.rollingReserveHeld.format(),
                          ),
                          if (summary.negativeBalance.amount > 0)
                            _SummaryRow(
                              label: 'Số dư âm chờ bù trừ kỳ sau',
                              value: '-${summary.negativeBalance.format()}',
                              valueColor: DrivoOwnerTokens.dangerRed,
                            ),
                          _SummaryRow(
                            label: 'Ký quỹ cam kết Lễ Tết (tại TGTT)',
                            value: summary.holidayDepositHeld.format(),
                          ),
                          _SummaryRow(
                            label: 'TK ngân hàng chính chủ nhận T+1',
                            value: summary.primaryBankMasked,
                            valueColor: DrivoOwnerTokens.electricTealDark,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    DrivoSectionCard(
                      title: 'Khấu trừ thuế NĐ 117/2025 ($taxPercent%)',
                      subtitle: 'Tỷ suất GTGT & TNCN đọc động từ SystemConfig Backend',
                      icon: Icons.receipt_long_rounded,
                      child: Column(
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: _TaxRatePillBox(
                                  title: 'Thuế GTGT',
                                  rateLabel: '$vatPercent%',
                                  caption: 'Khấu trừ nộp thay',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _TaxRatePillBox(
                                  title: 'Thuế TNCN',
                                  rateLabel: '$pitPercent%',
                                  caption: 'Khấu trừ nộp thay',
                                ),
                              ),
                            ],
                          ),
                          const Divider(
                            height: 20,
                            color: DrivoOwnerTokens.cardBorder,
                          ),
                          _SummaryRow(
                            label:
                                'Thuế GTGT + TNCN đã khấu trừ ($taxPercent% · NĐ 117/2025)',
                            value: summary.totalTaxWithheld.format(),
                            valueColor: DrivoOwnerTokens.deepNavy,
                          ),
                          _SummaryRow(
                            label: 'Hoa hồng sàn phần Chủ xe (c_o)',
                            value: '$commissionPercent% trên tiền thuê R',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        _EarningsQuickLinkPill(
                          icon: Icons.celebration_outlined,
                          label: 'Ký quỹ Lễ Tết',
                          onTap: () =>
                              _openRoute(context, '/o/holiday-deposit'),
                        ),
                        _EarningsQuickLinkPill(
                          icon: Icons.account_balance_outlined,
                          label: 'Đổi TK ngân hàng (72h lock)',
                          onTap: () => _openRoute(context, '/o/onboarding'),
                        ),
                        _EarningsQuickLinkPill(
                          icon: Icons.gavel_outlined,
                          label: 'Trung tâm Phạt nguội',
                          onTap: () => _openRoute(context, '/o/fines'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Bảng kê quyết toán từng chuyến (${summary.statements.length})',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: DrivoOwnerTokens.deepNavy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...summary.statements.map(
                      (st) => _TripStatementCard(statement: st),
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Text(
                    'Chứng từ khấu trừ thuế NĐ 117/2025 (PDF)',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: DrivoOwnerTokens.deepNavy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...state.taxCertificates.map(
                    (cert) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: DrivoSectionCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: DrivoOwnerTokens.emeraldSoftBg,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: DrivoOwnerTokens.emeraldSoftBorder,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.picture_as_pdf_rounded,
                                    size: 20,
                                    color: DrivoOwnerTokens.emeraldDark,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'Chứng từ kỳ ${cert.period} · ${cert.certificateNumber}',
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: DrivoOwnerTokens.deepNavy,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'Doanh thu gộp: ${cert.ownerGross.format()} · '
                                        'GTGT: ${cert.vatWithheld.format()} · TNCN: ${cert.pitWithheld.format()}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: DrivoOwnerTokens.bodySlate,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: OutlinedButton.icon(
                                    key: Key(
                                      'preview_tax_cert_${cert.certificateNumber}',
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor:
                                          DrivoOwnerTokens.deepNavy,
                                      side: const BorderSide(
                                        color: DrivoOwnerTokens.outlineBorder,
                                      ),
                                      shape: const StadiumBorder(),
                                      minimumSize: const Size(0, 38),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    onPressed: () =>
                                        _showTaxCertificatePreviewSheet(
                                          context,
                                          cert: cert,
                                          onDownload: () =>
                                              controller.downloadDocument(
                                                documentId:
                                                    cert.certificateNumber,
                                                documentType: 'CHỨNG TỪ KHẤU TRỪ THUẾ NĐ 117',
                                              ),
                                        ),
                                    icon: const Icon(
                                      Icons.visibility_outlined,
                                      size: 15,
                                    ),
                                    label: const Text(
                                      'Xem trước',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FilledButton.tonalIcon(
                                    key: Key(
                                      'download_tax_cert_${cert.certificateNumber}',
                                    ),
                                    style: FilledButton.styleFrom(
                                      backgroundColor:
                                          DrivoOwnerTokens.iceTintBg,
                                      foregroundColor:
                                          DrivoOwnerTokens.deepNavy,
                                      shape: const StadiumBorder(
                                        side: BorderSide(
                                          color: Color(0xFF99E2EE),
                                        ),
                                      ),
                                      minimumSize: const Size(0, 38),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    onPressed: () =>
                                        controller.downloadDocument(
                                          documentId: cert.certificateNumber,
                                          documentType:
                                              'CHỨNG TỪ KHẤU TRỪ THUẾ NĐ 117',
                                        ),
                                    icon: const Icon(
                                      Icons.download_rounded,
                                      size: 15,
                                      color: DrivoOwnerTokens.electricTealDark,
                                    ),
                                    label: const Text(
                                      'Tải PDF',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Hóa đơn điện tử phí dịch vụ sàn (PDF)',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: DrivoOwnerTokens.deepNavy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...state.platformInvoices.map(
                    (inv) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: DrivoSectionCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: DrivoOwnerTokens.iceTintBg,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFF99E2EE),
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.receipt_long_rounded,
                                    size: 20,
                                    color: DrivoOwnerTokens.electricTealDark,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'HĐĐT kỳ ${inv.period} · ${inv.invoiceNumber}',
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: DrivoOwnerTokens.deepNavy,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'Phí sàn: ${inv.commissionSubtotal.format()} + VAT: ${inv.commissionVat.format()} = ${inv.totalInvoiceAmount.format()}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: DrivoOwnerTokens.bodySlate,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: OutlinedButton.icon(
                                    key: Key(
                                      'preview_invoice_${inv.invoiceNumber}',
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor:
                                          DrivoOwnerTokens.deepNavy,
                                      side: const BorderSide(
                                        color: DrivoOwnerTokens.outlineBorder,
                                      ),
                                      shape: const StadiumBorder(),
                                      minimumSize: const Size(0, 38),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    onPressed: () => _showInvoicePreviewSheet(
                                      context,
                                      invoice: inv,
                                      onDownload: () =>
                                          controller.downloadDocument(
                                            documentId: inv.invoiceNumber,
                                            documentType:
                                                'HÓA ĐƠN ĐIỆN TỬ PHÍ SÀN',
                                          ),
                                    ),
                                    icon: const Icon(
                                      Icons.visibility_outlined,
                                      size: 15,
                                    ),
                                    label: const Text(
                                      'Xem trước',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    key: Key(
                                      'download_invoice_${inv.invoiceNumber}',
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor:
                                          DrivoOwnerTokens.surfaceMuted,
                                      foregroundColor:
                                          DrivoOwnerTokens.electricTealDark,
                                      side: const BorderSide(
                                        color: Color(0xFF99E2EE),
                                      ),
                                      shape: const StadiumBorder(),
                                      minimumSize: const Size(0, 38),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    onPressed: () =>
                                        controller.downloadDocument(
                                          documentId: inv.invoiceNumber,
                                          documentType:
                                              'HÓA ĐƠN ĐIỆN TỬ PHÍ SÀN',
                                        ),
                                    icon: const Icon(
                                      Icons.picture_as_pdf_outlined,
                                      size: 15,
                                    ),
                                    label: const Text(
                                      'Xem PDF',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Future<void> _showTaxCertificatePreviewSheet(
    BuildContext context, {
    required TaxCertificateDocument cert,
    required VoidCallback onDownload,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DrivoOwnerTokens.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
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
                    const DrivoOfficialSealArtwork(size: 46),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Chứng từ khấu trừ thuế NĐ 117/2025',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: DrivoOwnerTokens.deepNavy,
                            ),
                          ),
                          Text(
                            'Số hiệu: ${cert.certificateNumber} · Kỳ ${cert.period}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: DrivoOwnerTokens.mutedGray,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: DrivoOwnerTokens.surfaceMuted,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: DrivoOwnerTokens.cardBorder),
                  ),
                  child: Column(
                    children: <Widget>[
                      _SummaryRow(
                        label: 'Mã số thuế Chủ xe (ẩn danh)',
                        value: cert.maskedTaxId,
                      ),
                      _SummaryRow(
                        label: 'Ngày phát hành chứng từ',
                        value: formatVietnamDate(cert.issuedAtUtc),
                      ),
                      const Divider(
                        height: 18,
                        color: DrivoOwnerTokens.cardBorder,
                      ),
                      _SummaryRow(
                        label: 'Doanh thu tính thuế (Owner_Gross)',
                        value: cert.ownerGross.format(),
                      ),
                      _SummaryRow(
                        label: 'Thuế GTGT đã khấu trừ nộp thay',
                        value: cert.vatWithheld.format(),
                      ),
                      _SummaryRow(
                        label: 'Thuế TNCN đã khấu trừ nộp thay',
                        value: cert.pitWithheld.format(),
                      ),
                      const Divider(
                        height: 18,
                        color: DrivoOwnerTokens.cardBorder,
                      ),
                      _SummaryRow(
                        label: 'Tổng thuế đã khấu trừ',
                        value: cert.totalTaxWithheld.format(),
                        valueColor: DrivoOwnerTokens.emeraldDark,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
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
                        child: const Text('Đóng'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: DrivoGradientPillButton(
                        label: 'Tải bản PDF chứng thực',
                        icon: Icons.download_rounded,
                        height: 46,
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          onDownload();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showInvoicePreviewSheet(
    BuildContext context, {
    required PlatformFeeInvoiceDocument invoice,
    required VoidCallback onDownload,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DrivoOwnerTokens.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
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
                    const DrivoOfficialSealArtwork(
                      size: 46,
                      accentColor: DrivoOwnerTokens.electricTeal,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Hóa đơn điện tử phí dịch vụ sàn',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: DrivoOwnerTokens.deepNavy,
                            ),
                          ),
                          Text(
                            'Số HĐ: ${invoice.invoiceNumber} · Kỳ ${invoice.period}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: DrivoOwnerTokens.mutedGray,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: DrivoOwnerTokens.surfaceMuted,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: DrivoOwnerTokens.cardBorder),
                  ),
                  child: Column(
                    children: <Widget>[
                      _SummaryRow(
                        label: 'Ngày lập hóa đơn',
                        value: formatVietnamDate(invoice.issuedAtUtc),
                      ),
                      const Divider(
                        height: 18,
                        color: DrivoOwnerTokens.cardBorder,
                      ),
                      _SummaryRow(
                        label: 'Phí dịch vụ sàn trước VAT',
                        value: invoice.commissionSubtotal.format(),
                      ),
                      _SummaryRow(
                        label: 'Thuế GTGT phí sàn',
                        value: invoice.commissionVat.format(),
                      ),
                      const Divider(
                        height: 18,
                        color: DrivoOwnerTokens.cardBorder,
                      ),
                      _SummaryRow(
                        label: 'Tổng tiền thanh toán HĐĐT',
                        value: invoice.totalInvoiceAmount.format(),
                        valueColor: DrivoOwnerTokens.electricTealDark,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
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
                        child: const Text('Đóng'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: DrivoGradientPillButton(
                        label: 'Mở bản PDF HĐĐT',
                        icon: Icons.picture_as_pdf_rounded,
                        height: 46,
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          onDownload();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TaxRatePillBox extends StatelessWidget {
  const _TaxRatePillBox({
    required this.title,
    required this.rateLabel,
    required this.caption,
  });

  final String title;
  final String rateLabel;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: DrivoOwnerTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DrivoOwnerTokens.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: DrivoOwnerTokens.bodySlate,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            rateLabel,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: DrivoOwnerTokens.deepNavy,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: DrivoOwnerTokens.mutedGray,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _EarningsQuickLinkPill extends StatelessWidget {
  const _EarningsQuickLinkPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DrivoOwnerTokens.surfaceWhite,
      shape: const StadiumBorder(
        side: BorderSide(color: DrivoOwnerTokens.cardBorder),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 16, color: DrivoOwnerTokens.electricTealDark),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: DrivoOwnerTokens.deepNavy,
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

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: DrivoOwnerTokens.bodySlate,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 4,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: valueColor ?? DrivoOwnerTokens.deepNavy,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TripStatementCard extends StatelessWidget {
  const _TripStatementCard({required this.statement});

  final TripEarningsStatement statement;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DrivoSectionCard(
        padding: EdgeInsets.zero,
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: DrivoOwnerTokens.electricTealDark,
          collapsedIconColor: DrivoOwnerTokens.mutedGray,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          title: Text(
            '${statement.bookingId} · ${statement.vehicleTitle}',
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: DrivoOwnerTokens.deepNavy,
            ),
          ),
          subtitle: Text(
            '${statement.tripPeriodLabel} · ${statement.payoutStatus.labelVi}',
            style: const TextStyle(
              fontSize: 12,
              color: DrivoOwnerTokens.bodySlate,
            ),
          ),
          trailing: Text(
            statement.netPayout.format(),
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: DrivoOwnerTokens.emeraldDark,
            ),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          children: <Widget>[
            const Divider(height: 12, color: DrivoOwnerTokens.cardBorder),
            _SummaryRow(
              label: 'Tiền thuê xe (R) + Phí giao xe (D) = Owner_Gross',
              value: statement.ownerGross.format(),
            ),
            _SummaryRow(
              label: 'Trừ hoa hồng sàn (c_o × R)',
              value: '-${statement.platformCommission.format()}',
            ),
            _SummaryRow(
              label: 'Trừ thuế GTGT + TNCN (NĐ 117/2025)',
              value: '-${statement.taxWithheldTotal.format()}',
            ),
            _SummaryRow(
              label:
                  'Trích Rolling Reserve (nhả ${formatVietnamDate(statement.rollingReserveReleaseAtUtc)})',
              value: '-${statement.rollingReserveHeld.format()}',
            ),
            if (statement.negativeBalanceOffset.amount > 0)
              _SummaryRow(
                label: 'Bù trừ số dư âm kỳ trước',
                value: '-${statement.negativeBalanceOffset.format()}',
                valueColor: DrivoOwnerTokens.dangerRed,
              ),
            const Divider(height: 16, color: DrivoOwnerTokens.cardBorder),
            _SummaryRow(
              label: 'Thực nhận chi trả T+1 về TK chính chủ',
              value: statement.netPayout.format(),
              valueColor: DrivoOwnerTokens.emeraldDark,
            ),
          ],
        ),
      ),
    );
  }
}
