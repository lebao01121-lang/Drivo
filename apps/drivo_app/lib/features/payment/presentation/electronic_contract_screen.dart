import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/security/security_guard.dart';
import '../../../shared/domain/session_state.dart';
import '../application/payment_controller.dart';
import '../domain/entities/payment_entities.dart';
import 'widgets/contract_full_preview_sheet.dart';
import 'widgets/payment_shared_widgets.dart';

/// Màn hình Hợp đồng thuê xe tự lái điện tử & ký OTP (Luật Giao dịch điện tử 2023, Sprint 5).
///
/// Bất biến bảo mật: Luôn bật `drivo_secure_screen` (`FLAG_SECURE` / che App Switcher).
class ElectronicContractScreen extends ConsumerStatefulWidget {
  const ElectronicContractScreen({
    required this.bookingId,
    this.secureScreen,
    super.key,
  });

  final String bookingId;
  final DrivoSecureScreen? secureScreen;

  @override
  ConsumerState<ElectronicContractScreen> createState() =>
      _ElectronicContractScreenState();
}

class _ElectronicContractScreenState
    extends ConsumerState<ElectronicContractScreen> {
  late final DrivoSecureScreen _secureScreen;
  final TextEditingController _otpCtrl = TextEditingController();
  bool _secureActive = false;

  @override
  void initState() {
    super.initState();
    _secureScreen = widget.secureScreen ?? DrivoSecureScreen();
    unawaited(_setSecure(true));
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

  Future<void> _setSecure(bool enabled) async {
    try {
      await _secureScreen.setSensitiveProtection(
        enabled,
        watermark: enabled
            ? buildSensitiveScreenWatermark(
                screenCode: 'ELECTRONIC_CONTRACT',
                sessionTag: widget.bookingId,
              )
            : null,
      );
      if (mounted) {
        setState(() => _secureActive = enabled);
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() => _secureActive = enabled);
      }
    } on PlatformException {
      // Bỏ qua trong môi trường test không gắn Activity.
    }
  }

  @override
  void dispose() {
    _otpCtrl.dispose();
    unawaited(_setSecure(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: widget.bookingId, activeRole: activeRole);
    final state = ref.watch(paymentControllerProvider(key));
    final controller = ref.read(paymentControllerProvider(key).notifier);
    final contract = state.contract;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        appBar: buildDrivoPaymentAppBar(
          title: 'Hợp đồng điện tử · ${widget.bookingId}',
          trailingBadge: DrivoSecureScreenBadge(
            key: const Key('contract_secure_screen_badge'),
            isActive: _secureActive,
            label: 'FLAG_SECURE',
          ),
        ),
        body: contract == null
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
                    const DrivoCheckoutStepper(currentStep: 2),
                    const SizedBox(height: 12),
                    _OfficialContractSummaryCard(
                      contract: contract,
                      onOpenFullPreview: () => unawaited(
                        showFullContractPreviewSheet(
                          context,
                          contract: contract,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DrivoSectionCard(
                      title: 'Điều khoản trọng yếu',
                      subtitle: 'Luật Giao dịch điện tử 2023',
                      icon: Icons.gavel_rounded,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          for (
                            int i = 0;
                            i < contract.clausesSummaryVi.length;
                            i++
                          )
                            Padding(
                              padding: EdgeInsets.only(
                                bottom:
                                    i == contract.clausesSummaryVi.length - 1
                                    ? 0
                                    : 10,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: DrivoCheckoutTokens.iceTintBg,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: DrivoCheckoutTokens.electricTeal
                                            .withValues(alpha: 0.35),
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '${i + 1}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: DrivoCheckoutTokens
                                            .electricTealDark,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      contract.clausesSummaryVi[i],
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
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _OtpSigningCard(
                      contract: contract,
                      otpController: _otpCtrl,
                      isBusy: state.isBusy,
                      errorMessage: state.errorMessage,
                      statusBanner: state.statusBanner,
                      onSign: () => unawaited(
                        controller.signContractWithOtp(_otpCtrl.text),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _OfficialContractSummaryCard extends StatelessWidget {
  const _OfficialContractSummaryCard({
    required this.contract,
    required this.onOpenFullPreview,
  });

  final ElectronicContractEntity contract;
  final VoidCallback onOpenFullPreview;

  @override
  Widget build(BuildContext context) {
    return DrivoSectionCard(
      key: const Key('contract_summary_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DrivoOfficialSealArtwork(
                size: 44,
                accentColor: contract.isFullySigned
                    ? DrivoCheckoutTokens.emeraldGreen
                    : DrivoCheckoutTokens.electricTeal,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Số hợp đồng: ${contract.contractNumber}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: DrivoCheckoutTokens.deepNavy,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    PaymentStatusPill(
                      label: contract.caProviderName,
                      backgroundColor: DrivoCheckoutTokens.iceTintBg,
                      borderColor: DrivoCheckoutTokens.electricTeal.withValues(
                        alpha: 0.3,
                      ),
                      foregroundColor: DrivoCheckoutTokens.electricTealDark,
                      icon: Icons.verified_outlined,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              PaymentStatusPill(
                label: contract.isFullySigned
                    ? 'Hai bên đã ký CA'
                    : 'Chờ xác thực ký OTP',
                backgroundColor: contract.isFullySigned
                    ? DrivoCheckoutTokens.emeraldBadgeBg
                    : DrivoCheckoutTokens.warningAmberBg,
                borderColor: contract.isFullySigned
                    ? DrivoCheckoutTokens.emeraldSoftBorder
                    : DrivoCheckoutTokens.warningAmberBorder,
                foregroundColor: contract.isFullySigned
                    ? DrivoCheckoutTokens.emeraldDark
                    : DrivoCheckoutTokens.warningAmberText,
                icon: contract.isFullySigned
                    ? Icons.check_circle_rounded
                    : Icons.draw_outlined,
              ),
              OutlinedButton.icon(
                key: const Key('contract_full_preview_button'),
                onPressed: onOpenFullPreview,
                style: OutlinedButton.styleFrom(
                  foregroundColor: DrivoCheckoutTokens.electricTealDark,
                  backgroundColor: DrivoCheckoutTokens.surfaceWhite,
                  side: const BorderSide(
                    color: DrivoCheckoutTokens.electricTeal,
                    width: 1.1,
                  ),
                  shape: const StadiumBorder(),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(Icons.visibility_outlined, size: 15),
                label: const Text('Xem bản đầy đủ'),
              ),
            ],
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
                  icon: Icons.directions_car_outlined,
                  label: 'Phương tiện',
                  value:
                      '${contract.vehicleTitle} (${contract.licensePlateMasked})',
                ),
                PaymentMetaInfoRow(
                  icon: Icons.person_outline_rounded,
                  label: 'Bên cho thuê',
                  value: contract.ownerName,
                ),
                PaymentMetaInfoRow(
                  icon: Icons.badge_outlined,
                  label: 'Bên thuê',
                  value: contract.renterName,
                ),
                PaymentMetaInfoRow(
                  icon: Icons.schedule_rounded,
                  label: 'Thời hạn thuê',
                  value:
                      '${formatPaymentDateTimeUtc(contract.startAtUtc)} → ${formatPaymentDateTimeUtc(contract.endAtUtc)}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Người lái được ủy quyền (${contract.authorizedDrivers.length}):',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
          const SizedBox(height: 8),
          PaymentDriverChipList(drivers: contract.authorizedDrivers),
          const Divider(height: 22, color: DrivoCheckoutTokens.cardBorder),
          PaymentAmountRow(
            label: 'Tổng tiền thuê',
            value: contract.totalRental.format(),
            bold: true,
          ),
          PaymentAmountRow(
            label: 'Cọc bảo đảm tại TGTT',
            value: contract.securityDeposit.format(),
            valueColor: DrivoCheckoutTokens.electricTealDark,
          ),
          PaymentAmountRow(
            label:
                'Khoản giữ đối soát phạt nguội (tối đa ${contract.fineHoldDays} ngày)',
            value: contract.fineHold30d.format(),
          ),
        ],
      ),
    );
  }
}

class _OtpSigningCard extends StatelessWidget {
  const _OtpSigningCard({
    required this.contract,
    required this.otpController,
    required this.isBusy,
    required this.errorMessage,
    required this.statusBanner,
    required this.onSign,
  });

  final ElectronicContractEntity contract;
  final TextEditingController otpController;
  final bool isBusy;
  final String? errorMessage;
  final String? statusBanner;
  final VoidCallback onSign;

  @override
  Widget build(BuildContext context) {
    final String? hashValue = contract.caDocumentSha256;
    final String? hashPreview = hashValue == null
        ? null
        : (hashValue.length >= 20 ? hashValue.substring(0, 20) : hashValue);

    return DrivoSectionCard(
      key: const Key('contract_otp_sign_card'),
      title: contract.isFullySigned
          ? 'Hợp đồng đã được hai bên ký xác thực điện tử'
          : 'Ký hợp đồng bằng mã OTP xác thực',
      subtitle: 'Dấu thời gian máy chủ & chứng thực băm SHA-256 CA',
      icon: contract.isFullySigned
          ? Icons.verified_rounded
          : Icons.draw_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              PaymentStatusPill(
                label: contract.isSignedByOwner
                    ? 'Bên cho thuê: Đã ký'
                    : 'Bên cho thuê: Chờ ký',
                backgroundColor: contract.isSignedByOwner
                    ? DrivoCheckoutTokens.emeraldBadgeBg
                    : DrivoCheckoutTokens.surfaceMuted,
                borderColor: contract.isSignedByOwner
                    ? DrivoCheckoutTokens.emeraldSoftBorder
                    : DrivoCheckoutTokens.cardBorder,
                foregroundColor: contract.isSignedByOwner
                    ? DrivoCheckoutTokens.emeraldDark
                    : DrivoCheckoutTokens.mutedGray,
                icon: contract.isSignedByOwner
                    ? Icons.check_circle_rounded
                    : Icons.schedule_rounded,
              ),
              PaymentStatusPill(
                label: contract.isSignedByRenter
                    ? 'Bên thuê: Đã ký'
                    : 'Bên thuê: Chờ ký OTP',
                backgroundColor: contract.isSignedByRenter
                    ? DrivoCheckoutTokens.emeraldBadgeBg
                    : DrivoCheckoutTokens.iceTintBg,
                borderColor: contract.isSignedByRenter
                    ? DrivoCheckoutTokens.emeraldSoftBorder
                    : DrivoCheckoutTokens.electricTeal.withValues(alpha: 0.35),
                foregroundColor: contract.isSignedByRenter
                    ? DrivoCheckoutTokens.emeraldDark
                    : DrivoCheckoutTokens.electricTealDark,
                icon: contract.isSignedByRenter
                    ? Icons.check_circle_rounded
                    : Icons.password_rounded,
              ),
            ],
          ),
          if (contract.isFullySigned) ...<Widget>[
            const SizedBox(height: 12),
            const DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.emerald,
              title: 'Chữ ký điện tử hợp lệ theo Luật GDĐT 2023',
              message: 'Bản hợp đồng điện tử đã được hai bên xác thực OTP và khóa lưu trữ chống sửa đổi.',
            ),
          ],
          if (hashPreview != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: DrivoCheckoutTokens.emeraldSoftBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: DrivoCheckoutTokens.emeraldSoftBorder,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.fingerprint_rounded,
                      size: 18,
                      color: DrivoCheckoutTokens.emeraldDark,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chứng thực SHA-256 CA: $hashPreview...',
                      key: const Key('contract_ca_hash_text'),
                      style: const TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                        color: DrivoCheckoutTokens.emeraldDark,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!contract.isFullySigned) ...<Widget>[
            const SizedBox(height: 14),
            TextField(
              key: const Key('contract_otp_field'),
              controller: otpController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: 6,
                color: DrivoCheckoutTokens.deepNavy,
              ),
              decoration: DrivoCheckoutTokens.floatingInputDecoration(
                labelText: 'Nhập mã OTP 6 chữ số',
                hintText: '• • • • • •',
                prefixIcon: const Icon(
                  Icons.password_rounded,
                  size: 20,
                  color: DrivoCheckoutTokens.electricTealDark,
                ),
              ),
            ),
            const SizedBox(height: 10),
            DrivoGradientPillButton(
              buttonKey: const Key('contract_sign_button'),
              onPressed: isBusy ? null : onSign,
              icon: Icons.draw_outlined,
              label: 'Ký Hợp đồng điện tử',
            ),
          ],
          if (errorMessage != null) ...<Widget>[
            const SizedBox(height: 12),
            DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.danger,
              title: 'Xác thực OTP chưa thành công',
              message: errorMessage!,
            ),
          ],
          if (statusBanner != null) ...<Widget>[
            const SizedBox(height: 12),
            DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.emerald,
              title: 'Cập nhật chứng thực hợp đồng',
              message: statusBanner!,
            ),
          ],
        ],
      ),
    );
  }
}
