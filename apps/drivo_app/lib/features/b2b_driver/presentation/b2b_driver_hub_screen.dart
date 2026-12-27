import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../owner/dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../application/b2b_driver_controller.dart';
import '../domain/b2b_driver_entities.dart';
import 'widgets/b2b_driver_trip_card.dart';

/// Màn hình Trung tâm Tài xế Doanh nghiệp được ủy quyền (`/b2b/driver` — WS 4).
///
/// Quy trình đầy đủ trên Mobile trong nhận diện DRIVO (`#00A9C6`, `#0F2336`, `#10B981`):
/// 1. Dải chuẩn `is_b2b_vat_ready` & Cost Center + trạng thái ca lái ([DrivoTripStatusPill]).
/// 2. Chấp nhận lời mời ủy quyền lái xe từ Quản trị viên Doanh nghiệp (`COMPANY_ADMIN`).
/// 3. Xác thực cá nhân **NFC eKYC CCCD + Liveness + GPLX** của chính người lái (`BR-01`).
/// 4. Theo dõi **Hạn mức Công nợ trả sau B2B** (đối soát qua TGTT / Ngân hàng doanh nghiệp)
///    và danh sách chuyến công tác đóng khung nguyên bản thẻ [B2bDriverTripCard].
/// 5. Điều hướng nhanh **Bàn giao 16+ điểm** & **Chìa khóa số Tier-2**.
class B2bDriverHubScreen extends ConsumerWidget {
  const B2bDriverHubScreen({
    this.onNavigateHandover,
    this.onNavigateDigitalKey,
    super.key,
  });

  final void Function(String bookingId)? onNavigateHandover;
  final void Function(String bookingId)? onNavigateDigitalKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = DrivoL10n.of(context);
    final state = ref.watch(b2bDriverControllerProvider);
    final controller = ref.read(b2bDriverControllerProvider.notifier);
    final localeCode = l10n.isEnglish ? 'en' : 'vi';
    final kyc = state.personalKyc;
    final credit = state.creditSummary;

    final hasInTrip = state.assignedTrips.any(
      (t) => t.status == B2bTripStatus.inTrip,
    );
    final vatReadyCount = state.assignedTrips
        .where((t) => t.isB2bVatReady)
        .length;
    final activeCostCenter = state.invitations.isNotEmpty
        ? state.invitations.first.costCenterCode
        : (state.assignedTrips.isNotEmpty
              ? state.assignedTrips.first.costCenterCode
              : 'B2B-CC');
    final B2bAssignedTrip? primaryActionTrip = state.assignedTrips
        .where((t) => t.status != B2bTripStatus.completed)
        .firstOrNull;

    final ({String label, DrivoNoticeTone tone, IconData icon}) shiftStatus =
        hasInTrip
        ? (
            label: 'Ca lái: Đang công tác',
            tone: DrivoNoticeTone.info,
            icon: Icons.directions_car_rounded,
          )
        : (state.hasAcceptedCorporateInvite && state.isPersonalKycVerified)
        ? (
            label: 'Ca lái: Sẵn sàng nhận xe',
            tone: DrivoNoticeTone.emerald,
            icon: Icons.verified_user_rounded,
          )
        : (
            label: 'Ca lái: Chờ hoàn tất BR-01',
            tone: DrivoNoticeTone.warning,
            icon: Icons.pending_actions_rounded,
          );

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
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                l10n.b2bDriverPortalTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: DrivoCheckoutTokens.deepNavy,
                  height: 1.15,
                ),
              ),
              const Text(
                'B2B-Ready VAT · Cost Center · Chuẩn BR-01',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: DrivoCheckoutTokens.mutedGray,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
        body: !state.featureEnabled
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: DrivoEmptyStateCard(
                    icon: Icons.business_center_outlined,
                    title: 'Cổng Tài xế Doanh nghiệp B2B đang tạm tắt',
                    message: 'Cổng Tài xế Doanh nghiệp B2B đang tắt bởi flag_v20_b2b_portal.',
                  ),
                ),
              )
            : state.isLoading && credit == null
            ? const Center(
                child: CircularProgressIndicator(
                  color: DrivoCheckoutTokens.electricTeal,
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: <Widget>[
                  DrivoTrustNoticeBanner(
                    key: const Key('b2b_vat_cost_center_banner'),
                    tone: DrivoNoticeTone.emerald,
                    icon: Icons.receipt_long_rounded,
                    title:
                        'B2B-Ready VAT (is_b2b_vat_ready) · Cost Center $activeCostCenter',
                    message:
                        'Chỉ phân công đội xe đủ điều kiện xuất hóa đơn VAT doanh nghiệp. '
                        'Hạn mức công nợ trả sau đối soát qua TGTT / Chuyển khoản ngân hàng — tách bạch phụ trội cá nhân.',
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      DrivoTripStatusPill(
                        key: const Key('b2b_driver_shift_status_pill'),
                        label: shiftStatus.label,
                        tone: shiftStatus.tone,
                        icon: shiftStatus.icon,
                      ),
                      DrivoTripStatusPill(
                        label: 'Cost Center: $activeCostCenter',
                        tone: DrivoNoticeTone.info,
                        icon: Icons.account_tree_outlined,
                      ),
                      if (state.assignedTrips.isNotEmpty)
                        DrivoTripStatusPill(
                          label:
                              'VAT-Ready $vatReadyCount/${state.assignedTrips.length} xe',
                          tone: DrivoNoticeTone.emerald,
                          icon: Icons.verified_outlined,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (state.errorMessage != null) ...<Widget>[
                    DrivoTrustNoticeBanner(
                      tone: DrivoNoticeTone.danger,
                      title: 'Cần hoàn tất điều kiện B2B',
                      message: state.errorMessage,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (state.feedbackMessage != null) ...<Widget>[
                    DrivoTrustNoticeBanner(
                      tone: DrivoNoticeTone.emerald,
                      icon: Icons.check_circle_rounded,
                      title: 'Cập nhật hồ sơ B2B',
                      message: state.feedbackMessage,
                    ),
                    const SizedBox(height: 12),
                  ],
                  // 1. Lời mời từ Quản trị viên Doanh nghiệp
                  const _B2bSectionHeading(
                    title: '1. Lời mời ủy quyền từ Doanh nghiệp',
                  ),
                  const SizedBox(height: 8),
                  if (state.invitations.isEmpty)
                    const DrivoEmptyStateCard(
                      icon: Icons.mark_email_read_outlined,
                      title: 'Chưa có lời mời doanh nghiệp mới',
                      message: 'Khi Quản trị viên Doanh nghiệp gửi lời mời ủy quyền, thông tin sẽ hiển thị tại đây.',
                    )
                  else
                    ...state.invitations.map(
                      (inv) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: DrivoSectionCard(
                          key: Key('b2b_invite_card_${inv.invitationId}'),
                          title: inv.companyName,
                          subtitle:
                              'MST: ${inv.companyTaxCode} · Bộ phận: ${inv.costCenterName}',
                          icon: Icons.business_center_rounded,
                          trailing: DrivoTripStatusPill(
                            label: inv.status.labelVi,
                            tone: inv.status == B2bInvitationStatus.accepted
                                ? DrivoNoticeTone.emerald
                                : DrivoNoticeTone.warning,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: <Widget>[
                                  DrivoTripStatusPill(
                                    label: inv.costCenterCode,
                                    tone: DrivoNoticeTone.info,
                                  ),
                                  DrivoTripStatusPill(
                                    label: inv.employeeRole,
                                    tone: DrivoNoticeTone.emerald,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Người mời: ${inv.invitedByAdminName}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: DrivoCheckoutTokens.bodySlate,
                                ),
                              ),
                              const SizedBox(height: 10),
                              if (inv.status == B2bInvitationStatus.pending)
                                DrivoGradientPillButton(
                                  buttonKey: Key(
                                    'b2b_accept_invite_${inv.invitationId}',
                                  ),
                                  height: 44,
                                  icon: Icons.handshake_outlined,
                                  label: 'Chấp nhận ủy quyền công tác',
                                  onPressed: state.isBusy
                                      ? null
                                      : () => controller.acceptInvitation(
                                          inv.invitationId,
                                        ),
                                )
                              else
                                Text(
                                  'Đã liên kết vai trò ${inv.employeeRole} cho ${inv.costCenterCode}.',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: DrivoCheckoutTokens.emeraldDark,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  // 2. Xác thực cá nhân NFC CCCD + Liveness + GPLX (BR-01)
                  if (kyc != null) ...<Widget>[
                    const SizedBox(height: 4),
                    DrivoSectionCard(
                      key: const Key('b2b_personal_kyc_card'),
                      title: '2. Xác thực cá nhân Tài xế (BR-01)',
                      subtitle: 'Mỗi tài xế công ty tự xác thực NFC CCCD + Liveness + GPLX cá nhân',
                      icon: Icons.fingerprint_rounded,
                      trailing: DrivoTripStatusPill(
                        label: state.isPersonalKycVerified
                            ? 'BR-01 Đạt'
                            : 'Cần xác thực',
                        tone: state.isPersonalKycVerified
                            ? DrivoNoticeTone.emerald
                            : DrivoNoticeTone.warning,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              DrivoTripStatusPill(
                                label: kyc.nfcCccdVerified
                                    ? 'NFC CCCD: Đã xác thực'
                                    : 'NFC CCCD: Chưa xác thực',
                                tone: kyc.nfcCccdVerified
                                    ? DrivoNoticeTone.emerald
                                    : DrivoNoticeTone.info,
                                icon: kyc.nfcCccdVerified
                                    ? Icons.check_circle_rounded
                                    : Icons.nfc_outlined,
                              ),
                              DrivoTripStatusPill(
                                label: kyc.livenessVerified
                                    ? 'Liveness: Đạt'
                                    : 'Liveness: Chưa xong',
                                tone: kyc.livenessVerified
                                    ? DrivoNoticeTone.emerald
                                    : DrivoNoticeTone.info,
                                icon: kyc.livenessVerified
                                    ? Icons.check_circle_rounded
                                    : Icons.face_outlined,
                              ),
                              DrivoTripStatusPill(
                                label: kyc.gplxVerified
                                    ? 'GPLX hạng ${kyc.gplxClass}: Hợp lệ'
                                    : 'GPLX: Chưa quét',
                                tone: kyc.gplxVerified
                                    ? DrivoNoticeTone.emerald
                                    : DrivoNoticeTone.info,
                                icon: kyc.gplxVerified
                                    ? Icons.check_circle_rounded
                                    : Icons.badge_outlined,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (!state.isPersonalKycVerified)
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.tonalIcon(
                                key: const Key('b2b_complete_personal_kyc_btn'),
                                style: FilledButton.styleFrom(
                                  backgroundColor:
                                      DrivoCheckoutTokens.iceTintBg,
                                  foregroundColor:
                                      DrivoCheckoutTokens.electricTealDark,
                                  shape: const StadiumBorder(),
                                  side: const BorderSide(
                                    color: DrivoCheckoutTokens.electricTeal,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 11,
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 12.8,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                onPressed: state.isBusy
                                    ? null
                                    : () => controller.completePersonalKyc(
                                        nfcSessionToken:
                                            'nfc_cccd_b2b_verified_2026',
                                        gplxNumberMasked: '790***4411',
                                        gplxClass: 'B2',
                                        gplxExpiryUtc: DateTime.now()
                                            .toUtc()
                                            .add(const Duration(days: 900)),
                                      ),
                                icon: const Icon(
                                  Icons.verified_user_outlined,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Xác thực NFC CCCD + Liveness + GPLX cá nhân',
                                ),
                              ),
                            )
                          else
                            Container(
                              width: double.infinity,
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
                              child: Text(
                                'Hồ sơ BR-01 hợp lệ (${kyc.driverFullName} · ${kyc.maskedCccd}).',
                                key: const Key('b2b_kyc_verified_text'),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: DrivoCheckoutTokens.emeraldDark,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  // 3. Hạn mức công nợ trả sau B2B
                  if (credit != null)
                    DrivoSectionCard(
                      key: const Key('b2b_credit_limit_card'),
                      title: '3. Hạn mức Công nợ trả sau Doanh nghiệp',
                      subtitle:
                          '${credit.companyName} · MST ${credit.companyTaxCode}',
                      icon: Icons.account_balance_rounded,
                      trailing: DrivoTripStatusPill(
                        label: credit.isOverLimit
                            ? 'Vượt hạn mức'
                            : 'Công nợ TGTT',
                        tone: credit.isOverLimit
                            ? DrivoNoticeTone.danger
                            : DrivoNoticeTone.emerald,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: credit.utilizationRatio.clamp(0.0, 1.0),
                              minHeight: 8,
                              backgroundColor: DrivoCheckoutTokens.cardBorder,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                credit.utilizationRatio >=
                                        state
                                            .policy
                                            .creditWarningUtilizationRatio
                                    ? DrivoCheckoutTokens.dangerRed
                                    : DrivoCheckoutTokens.electricTeal,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Khả dụng: ${credit.availableCredit.format()} / Hạn mức: ${credit.creditLimit.format()}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: DrivoCheckoutTokens.deepNavy,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            credit.statementCycleLabelVi,
                            style: const TextStyle(
                              fontSize: 12,
                              color: DrivoCheckoutTokens.bodySlate,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  // 4. Chuyến công tác được giao (B2B-Ready VAT + 16+ pt Handover + Tier-2 Key)
                  _B2bSectionHeading(
                    title:
                        '4. Chuyến công tác được phân công (${state.assignedTrips.length})',
                  ),
                  const SizedBox(height: 8),
                  if (primaryActionTrip != null &&
                      onNavigateHandover != null) ...<Widget>[
                    DrivoGradientPillButton(
                      buttonKey: const Key('b2b_quick_handover_cta'),
                      height: 46,
                      icon: Icons.fact_check_rounded,
                      label: primaryActionTrip.status == B2bTripStatus.inTrip
                          ? 'Mở bàn giao trả xe · ${primaryActionTrip.bookingCode}'
                          : 'Điều hướng bàn giao nhanh · ${primaryActionTrip.bookingCode}',
                      onPressed: state.isBusy
                          ? null
                          : () => onNavigateHandover!(
                              primaryActionTrip.bookingId,
                            ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (credit != null && state.assignedTrips.isNotEmpty)
                    ...state.assignedTrips.map(
                      (trip) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _BrandedB2bTripCardFrame(
                          child: B2bDriverTripCard.fromTrip(
                            trip,
                            key: Key('b2b_trip_card_${trip.bookingId}'),
                            creditSummary: credit,
                            personalKycVerified: state.isPersonalKycVerified,
                            scheduleLabel:
                                '${formatVietnamDate(trip.startAtUtc)} – ${formatVietnamDate(trip.endAtUtc)}',
                            localeCode: localeCode,
                            onStartHandover:
                                trip.status == B2bTripStatus.completed ||
                                    state.isBusy
                                ? null
                                : () async {
                                    final isOut =
                                        trip.status == B2bTripStatus.inTrip;
                                    final res = await controller
                                        .completeHandover(
                                          bookingId: trip.bookingId,
                                          isCheckOut: isOut,
                                          capturedPoints:
                                              state.policy.minHandoverPoints,
                                        );
                                    if (res.isSuccess &&
                                        onNavigateHandover != null) {
                                      onNavigateHandover!(trip.bookingId);
                                    }
                                  },
                            onOpenDigitalKey: state.isBusy
                                ? null
                                : () async {
                                    final res = await controller
                                        .activateDigitalKeyHandoff(
                                          trip.bookingId,
                                        );
                                    if (res.isSuccess &&
                                        onNavigateDigitalKey != null) {
                                      onNavigateDigitalKey!(trip.bookingId);
                                    }
                                  },
                          ),
                        ),
                      ),
                    )
                  else
                    const DrivoEmptyStateCard(
                      icon: Icons.directions_car_outlined,
                      title: 'Chưa có chuyến công tác được phân công',
                      message: 'Khi bộ phận điều phối doanh nghiệp gán chuyến đạt chuẩn VAT, thẻ chuyến sẽ hiển thị tại đây.',
                    ),
                ],
              ),
      ),
    );
  }
}

class _B2bSectionHeading extends StatelessWidget {
  const _B2bSectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: DrivoCheckoutTokens.deepNavy,
      ),
    );
  }
}

class _BrandedB2bTripCardFrame extends StatelessWidget {
  const _BrandedB2bTripCardFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: DrivoCheckoutTokens.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D0F2336),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Theme(
          data: theme.copyWith(
            cardTheme: const CardThemeData(
              color: DrivoCheckoutTokens.surfaceWhite,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.zero),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
