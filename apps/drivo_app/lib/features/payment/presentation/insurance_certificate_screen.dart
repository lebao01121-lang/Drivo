import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/payment_controller.dart';
import '../domain/entities/payment_entities.dart';
import 'widgets/payment_shared_widgets.dart';

/// Màn hình Chứng nhận Bảo hiểm vật chất theo chuyến (`BR-04`, Sprint 5):
/// Xác minh khung giờ `[start_at, end_at]`, danh sách Người lái được ủy quyền,
/// chế độ cấp đơn (API thời gian thực / Admin cấp lô thủ công) và danh sách loại trừ.
class InsuranceCertificateScreen extends ConsumerStatefulWidget {
  const InsuranceCertificateScreen({required this.bookingId, super.key});

  final String bookingId;

  @override
  ConsumerState<InsuranceCertificateScreen> createState() =>
      _InsuranceCertificateScreenState();
}

class _InsuranceCertificateScreenState
    extends ConsumerState<InsuranceCertificateScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final activeRole = ref.read(sessionProvider).activeRole;
      unawaited(
        ref
            .read(
              paymentControllerProvider((
                bookingId: widget.bookingId,
                activeRole: activeRole,
              )).notifier,
            )
            .loadAll(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: widget.bookingId, activeRole: activeRole);
    final state = ref.watch(paymentControllerProvider(key));
    final controller = ref.read(paymentControllerProvider(key).notifier);
    final cert = state.insuranceCertificate;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        appBar: buildDrivoPaymentAppBar(
          title: 'Bảo hiểm vật chất chuyến · ${widget.bookingId}',
        ),
        body: cert == null
            ? const Center(
                child: CircularProgressIndicator(
                  color: DrivoCheckoutTokens.electricTeal,
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _OfficialInsuranceCertificateCard(cert: cert),
                    const SizedBox(height: 12),
                    _DeductibleLegalCard(cert: cert),
                    const SizedBox(height: 12),
                    _ExclusionsAckCard(
                      cert: cert,
                      isBusy: state.isBusy,
                      onAcknowledge: () => unawaited(
                        controller.acknowledgeInsuranceExclusions(),
                      ),
                    ),
                    if (state.errorMessage != null) ...<Widget>[
                      const SizedBox(height: 12),
                      DrivoTrustNoticeBanner(
                        tone: DrivoNoticeTone.danger,
                        title: 'Không thể xác nhận điểm loại trừ',
                        message: state.errorMessage!,
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}

class _OfficialInsuranceCertificateCard extends StatelessWidget {
  const _OfficialInsuranceCertificateCard({required this.cert});

  final TripInsuranceCertificateEntity cert;

  @override
  Widget build(BuildContext context) {
    final isValidWindow = cert.coversFullTripWindow;

    return DrivoSectionCard(
      key: const Key('insurance_certificate_card'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  DrivoCheckoutTokens.emeraldBadgeBg,
                  DrivoCheckoutTokens.emeraldSoftBg,
                ],
              ),
              borderRadius: BorderRadius.vertical(top: Radius.circular(15)),
              border: Border(
                bottom: BorderSide(
                  color: DrivoCheckoutTokens.emeraldSoftBorder,
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    DrivoOfficialSealArtwork(
                      size: 46,
                      accentColor: isValidWindow
                          ? DrivoCheckoutTokens.emeraldGreen
                          : DrivoCheckoutTokens.dangerRed,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Số đơn: ${cert.policyNumber}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: DrivoCheckoutTokens.deepNavy,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            cert.insurerName,
                            style: const TextStyle(
                              fontSize: 12.6,
                              fontWeight: FontWeight.w600,
                              color: DrivoCheckoutTokens.bodySlate,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            cert.coveragePurposeVi,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: DrivoCheckoutTokens.emeraldDark,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                PaymentStatusPill(
                  label: cert.issuanceMode.labelVi,
                  backgroundColor: DrivoCheckoutTokens.surfaceWhite,
                  borderColor: DrivoCheckoutTokens.emeraldSoftBorder,
                  foregroundColor: DrivoCheckoutTokens.emeraldDark,
                  icon: Icons.bolt_rounded,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isValidWindow
                        ? DrivoCheckoutTokens.emeraldBadgeBg
                        : DrivoCheckoutTokens.dangerSoftBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isValidWindow
                          ? DrivoCheckoutTokens.emeraldSoftBorder
                          : DrivoCheckoutTokens.dangerSoftBorder,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(
                          isValidWindow
                              ? Icons.verified_user_rounded
                              : Icons.warning_amber_rounded,
                          size: 18,
                          color: isValidWindow
                              ? DrivoCheckoutTokens.emeraldDark
                              : DrivoCheckoutTokens.dangerRed,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isValidWindow
                              ? 'Khớp khung giờ chuyến [start_at, end_at]: ĐẠT'
                              : 'Cảnh báo: Khung giờ bảo hiểm chưa phủ trọn chuyến!',
                          key: const Key('insurance_window_verification_text'),
                          style: TextStyle(
                            fontSize: 12.6,
                            fontWeight: FontWeight.w800,
                            color: isValidWindow
                                ? DrivoCheckoutTokens.emeraldDark
                                : DrivoCheckoutTokens.dangerRed,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: DrivoCheckoutTokens.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: DrivoCheckoutTokens.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      PaymentMetaInfoRow(
                        icon: Icons.play_circle_outline_rounded,
                        label: 'Bắt đầu hiệu lực bảo hiểm',
                        value: formatPaymentDateTimeUtc(
                          cert.coverageStartAtUtc,
                        ),
                      ),
                      PaymentMetaInfoRow(
                        icon: Icons.stop_circle_outlined,
                        label: 'Kết thúc hiệu lực bảo hiểm',
                        value: formatPaymentDateTimeUtc(cert.coverageEndAtUtc),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Người lái được bảo hiểm phủ (${cert.authorizedDriverNames.length}):',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                ),
                const SizedBox(height: 8),
                PaymentDriverChipList(drivers: cert.authorizedDriverNames),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeductibleLegalCard extends StatelessWidget {
  const _DeductibleLegalCard({required this.cert});

  final TripInsuranceCertificateEntity cert;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DrivoCheckoutTokens.iceTintBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DrivoCheckoutTokens.electricTeal, width: 1.2),
      ),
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
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.shield_outlined,
                  size: 17,
                  color: DrivoCheckoutTokens.electricTealDark,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Mức khấu trừ tiêu chuẩn (BR-04)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            cert.deductibleLegalWordingVi,
            key: const Key('insurance_deductible_wording_text'),
            style: const TextStyle(
              fontSize: 12.8,
              fontWeight: FontWeight.w500,
              color: DrivoCheckoutTokens.bodyDark,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExclusionsAckCard extends StatelessWidget {
  const _ExclusionsAckCard({
    required this.cert,
    required this.isBusy,
    required this.onAcknowledge,
  });

  final TripInsuranceCertificateEntity cert;
  final bool isBusy;
  final VoidCallback onAcknowledge;

  @override
  Widget build(BuildContext context) {
    return DrivoSectionCard(
      title: 'Danh sách điểm loại trừ bảo hiểm',
      subtitle: 'Bắt buộc đọc & xác nhận theo quy tắc BR-04',
      icon: Icons.fact_check_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < cert.exclusionsVi.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == cert.exclusionsVi.length - 1 ? 0 : 9,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    margin: const EdgeInsets.only(top: 5),
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: DrivoCheckoutTokens.electricTealDark,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      cert.exclusionsVi[i],
                      style: const TextStyle(
                        fontSize: 12.6,
                        color: DrivoCheckoutTokens.bodyDark,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          if (cert.exclusionsAcknowledged)
            DecoratedBox(
              decoration: const ShapeDecoration(
                color: DrivoCheckoutTokens.emeraldBadgeBg,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: DrivoCheckoutTokens.emeraldGreen,
                    width: 1.3,
                  ),
                ),
              ),
              child: FilledButton.icon(
                key: const Key('insurance_ack_exclusions_button'),
                onPressed: null,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  disabledBackgroundColor: Colors.transparent,
                  disabledForegroundColor: DrivoCheckoutTokens.emeraldDark,
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  minimumSize: const Size(double.infinity, 50),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                icon: const Icon(
                  Icons.check_circle_rounded,
                  size: 19,
                  color: DrivoCheckoutTokens.emeraldDark,
                ),
                label: const Text('Đã xác nhận danh sách loại trừ'),
              ),
            )
          else
            DrivoGradientPillButton(
              buttonKey: const Key('insurance_ack_exclusions_button'),
              onPressed: isBusy ? null : onAcknowledge,
              icon: Icons.fact_check_outlined,
              label: 'Tôi đã đọc & xác nhận điểm loại trừ BR-04',
            ),
        ],
      ),
    );
  }
}
