import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';

/// Màn hình giới thiệu & dẫn luồng "Trở thành Chủ xe" (`/role/become-owner`).
/// Tuân thủ Luật TMĐT 122/2025 (định danh VNeID) & NĐ 117/2025 (khấu trừ & chứng từ thuế).
/// Dùng thống nhất thuật ngữ "Thu nhập chờ thanh toán" / "Số dư đối soát" và chi trả T+1 từ TGTT.
class BecomeOwnerScreen extends ConsumerWidget {
  const BecomeOwnerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
          title: const Text(
            'Trở thành Chủ xe Drivo',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
        ),
        body: ListView(
          key: const Key('become_owner_list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: <Widget>[
            Container(
              key: const Key('become_owner_hero_card'),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: DrivoCheckoutTokens.iceHeaderGradient,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: DrivoCheckoutTokens.cardBorder),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x0F0F2336),
                    blurRadius: 14,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: DrivoCheckoutTokens.surfaceWhite,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: DrivoCheckoutTokens.cardBorder,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: const DrivoLogoMark(
                          key: Key('become_owner_logo_mark'),
                          size: 40,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            DrivoTripStatusPill(
                              label: 'Luật TMĐT 122/2025 · NĐ 117/2025',
                              tone: DrivoNoticeTone.emerald,
                              icon: Icons.verified_user_rounded,
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Định danh Chủ xe hợp pháp',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: DrivoCheckoutTokens.deepNavy,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Đăng xe tự lái & xe điện minh bạch trên DRIVO — định danh VNeID, khấu trừ thuế chuẩn NĐ 117/2025 và đối soát chi trả T+1 qua đối tác TGTT.',
                    style: TextStyle(
                      fontSize: 12.8,
                      fontWeight: FontWeight.w500,
                      color: DrivoCheckoutTokens.bodySlate,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const DrivoSectionCard(
              key: Key('become_owner_vneid_checklist_card'),
              title: 'Hồ sơ định danh VNeID & Thuế bắt buộc',
              subtitle:
                  'Luật TMĐT 122/2025 & Nghị định 117/2025 về thuế sàn TMĐT',
              icon: Icons.fact_check_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _OwnerChecklistRow(
                    stepNumber: 1,
                    icon: Icons.badge_outlined,
                    title: 'Xác thực người bán qua VNeID',
                    detail: 'Hoàn tất xác thực định danh người bán qua VNeID trùng khớp hồ sơ eKYC trước khi đăng xe.',
                  ),
                  SizedBox(height: 10),
                  _OwnerChecklistRow(
                    stepNumber: 2,
                    icon: Icons.receipt_long_outlined,
                    title: 'Mã số thuế / Số định danh cá nhân (NĐ 117/2025)',
                    detail: 'Cung cấp Mã số thuế hoặc số định danh cá nhân để Tax Engine khấu trừ, kê khai & cấp chứng từ thuế.',
                  ),
                  SizedBox(height: 10),
                  _OwnerChecklistRow(
                    stepNumber: 3,
                    icon: Icons.account_balance_outlined,
                    title: 'Tài khoản ngân hàng chính chủ trùng khớp eKYC',
                    detail: 'Liên kết tài khoản ngân hàng trùng khớp hoàn toàn họ tên eKYC (đổi tài khoản áp dụng khóa chi trả 72 giờ).',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const DrivoSectionCard(
              key: Key('become_owner_payout_card'),
              title: 'Minh bạch dòng tiền & Chi trả T+1 từ TGTT',
              subtitle: 'Thu nhập chờ thanh toán & Số dư đối soát rõ ràng từng chuyến',
              icon: Icons.savings_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _PayoutMetricTile(
                    icon: Icons.schedule_rounded,
                    label: 'Thu nhập chờ thanh toán',
                    description: 'Ghi nhận minh bạch từng chuyến hoàn tất sau khung đối soát 24 giờ.',
                  ),
                  SizedBox(height: 8),
                  _PayoutMetricTile(
                    icon: Icons.payments_outlined,
                    label: 'Số dư đối soát · Chi trả T+1',
                    description: 'Tự động chi trả T+1 trực tiếp từ đối tác TGTT về tài khoản ngân hàng chính chủ đã xác minh.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.emerald,
              icon: Icons.gavel_outlined,
              title: 'Hợp đồng điện tử CA & Bảo vệ tài sản xe',
              message: 'Mỗi chuyến đều đi kèm eKYC NFC khách thuê, biên bản bàn giao 16+ điểm WORM SHA-256 và chính sách phụ phí có trần rõ ràng.',
            ),
            const SizedBox(height: 18),
            DrivoGradientPillButton(
              buttonKey: const Key('become_owner_start_vneid_btn'),
              icon: Icons.verified_outlined,
              label: 'Bắt đầu xác thực VNeID Chủ xe',
              onPressed: () {
                GoRouter.maybeOf(context)?.push('/o/onboarding');
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Màn hình chờ duyệt hoặc tạm khóa hồ sơ Chủ xe (`/role/owner-pending`).
class OwnerPendingScreen extends ConsumerWidget {
  const OwnerPendingScreen({super.key});

  Future<void> _showSupportSheet(BuildContext context, bool isSuspended) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: DrivoCheckoutTokens.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: DrivoCheckoutTokens.outlineBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Hỗ trợ Chủ xe DRIVO 24/7',
                  key: Key('owner_pending_support_sheet_title'),
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isSuspended
                      ? 'Đội ngũ vận hành & đối soát luôn sẵn sàng hỗ trợ kiểm tra hồ sơ, số dư đối soát và mở lại quyền Chủ xe.'
                      : 'Cần bổ sung giấy tờ VNeID, Mã số thuế hoặc kiểm tra tiến độ duyệt hồ sơ Chủ xe? Liên hệ trực tiếp CSKH 24/7.',
                  style: const TextStyle(
                    fontSize: 12.8,
                    color: DrivoCheckoutTokens.bodySlate,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                const DrivoTrustNoticeBanner(
                  tone: DrivoNoticeTone.info,
                  icon: Icons.support_agent_rounded,
                  title: 'Tổng đài CSKH 24/7: 1900-636-899',
                  message: 'Email hỗ trợ đối tác Chủ xe: partners@drivo.vn · Phản hồi hồ sơ trong giờ hành chính.',
                ),
                const SizedBox(height: 16),
                DrivoGradientPillButton(
                  buttonKey: const Key('owner_pending_support_sheet_close_btn'),
                  label: 'Đã hiểu',
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final isSuspended = session.ownerStatus == OwnerStatus.suspended;

    final Color medallionOuterBg = isSuspended
        ? DrivoCheckoutTokens.dangerSoftBg
        : DrivoCheckoutTokens.warningAmberBg;
    final Color medallionBorder = isSuspended
        ? DrivoCheckoutTokens.dangerSoftBorder
        : DrivoCheckoutTokens.warningAmberBorder;
    final Color medallionInnerBg = isSuspended
        ? DrivoCheckoutTokens.dangerRed
        : DrivoCheckoutTokens.electricTeal;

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
          title: const Text(
            'Trạng thái hồ sơ Chủ xe',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
        ),
        body: ListView(
          key: const Key('owner_pending_list'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            DrivoSectionCard(
              key: const Key('owner_pending_status_card'),
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    key: const Key('owner_pending_medallion'),
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: medallionOuterBg,
                      shape: BoxShape.circle,
                      border: Border.all(color: medallionBorder, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: medallionInnerBg,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        isSuspended
                            ? Icons.gpp_bad_outlined
                            : Icons.hourglass_top_rounded,
                        size: 30,
                        color: DrivoCheckoutTokens.surfaceWhite,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  DrivoTripStatusPill(
                    key: const Key('owner_pending_status_pill'),
                    label: isSuspended
                        ? 'Tài khoản Chủ xe tạm khóa'
                        : 'Đang kiểm duyệt hồ sơ',
                    tone: isSuspended
                        ? DrivoNoticeTone.danger
                        : DrivoNoticeTone.warning,
                    icon: isSuspended
                        ? Icons.lock_outline_rounded
                        : Icons.schedule_rounded,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isSuspended
                        ? 'Tài khoản Chủ xe đang tạm khóa'
                        : 'Hồ sơ Chủ xe đang chờ kiểm duyệt',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: DrivoCheckoutTokens.deepNavy,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isSuspended
                        ? 'Vui lòng liên hệ CSKH 24/7 để đối soát và mở lại quyền Chủ xe.'
                        : 'Hệ thống đang xác minh VNeID, MST và tài khoản ngân hàng chính chủ. Bạn vẫn có thể thuê xe ở chế độ Khách thuê.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: DrivoCheckoutTokens.bodySlate,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (isSuspended)
              const DrivoTrustNoticeBanner(
                key: Key('owner_suspended_guidance_banner'),
                tone: DrivoNoticeTone.danger,
                icon: Icons.warning_amber_rounded,
                title: 'Cần đối soát để khôi phục quyền Chủ xe',
                message: 'Kiểm tra các mục Số dư đối soát, khiếu nại mở hoặc yêu cầu cập nhật hồ sơ VNeID cùng bộ phận CSKH 24/7.',
              )
            else
              const DrivoSectionCard(
                key: Key('owner_pending_steps_card'),
                title: 'Các bước thẩm định đang tiến hành',
                subtitle: 'Đối chiếu tuân thủ Luật 122/2025 & NĐ 117/2025',
                icon: Icons.checklist_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _PendingStatusStepRow(
                      label: '1. Xác thực người bán qua VNeID',
                      statusLabel: 'Đã tiếp nhận',
                      tone: DrivoNoticeTone.emerald,
                    ),
                    SizedBox(height: 8),
                    _PendingStatusStepRow(
                      label: '2. Kiểm tra Mã số thuế (NĐ 117/2025)',
                      statusLabel: 'Đang đối chiếu',
                      tone: DrivoNoticeTone.warning,
                    ),
                    SizedBox(height: 8),
                    _PendingStatusStepRow(
                      label: '3. Khớp tài khoản ngân hàng chính chủ',
                      statusLabel: 'Đang xác minh',
                      tone: DrivoNoticeTone.info,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            DrivoGradientPillButton(
              buttonKey: const Key('owner_pending_back_renter_btn'),
              icon: Icons.directions_car_outlined,
              label: 'Quay về chế độ Khách thuê',
              onPressed: () {
                GoRouter.maybeOf(context)?.go('/r/explore');
              },
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                key: const Key('owner_pending_support_btn'),
                onPressed: () =>
                    unawaited(_showSupportSheet(context, isSuspended)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: DrivoCheckoutTokens.deepNavy,
                  backgroundColor: DrivoCheckoutTokens.surfaceWhite,
                  side: const BorderSide(
                    color: DrivoCheckoutTokens.electricTeal,
                    width: 1.2,
                  ),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(
                  Icons.support_agent_rounded,
                  size: 19,
                  color: DrivoCheckoutTokens.electricTealDark,
                ),
                label: const Text('Liên hệ CSKH 24/7'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OwnerChecklistRow extends StatelessWidget {
  const _OwnerChecklistRow({
    required this.stepNumber,
    required this.icon,
    required this.title,
    required this.detail,
  });

  final int stepNumber;
  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: DrivoCheckoutTokens.iceTintBg,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Text(
            '$stepNumber',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.electricTealDark,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    icon,
                    size: 15,
                    color: DrivoCheckoutTokens.electricTealDark,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13.2,
                        fontWeight: FontWeight.w800,
                        color: DrivoCheckoutTokens.deepNavy,
                        height: 1.25,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                detail,
                style: const TextStyle(
                  fontSize: 12.2,
                  color: DrivoCheckoutTokens.bodySlate,
                  height: 1.38,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PayoutMetricTile extends StatelessWidget {
  const _PayoutMetricTile({
    required this.icon,
    required this.label,
    required this.description,
  });

  final IconData icon;
  final String label;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: DrivoCheckoutTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: DrivoCheckoutTokens.emeraldDark),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: DrivoCheckoutTokens.bodySlate,
                    height: 1.35,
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

class _PendingStatusStepRow extends StatelessWidget {
  const _PendingStatusStepRow({
    required this.label,
    required this.statusLabel,
    required this.tone,
  });

  final String label;
  final String statusLabel;
  final DrivoNoticeTone tone;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.8,
              fontWeight: FontWeight.w600,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
        ),
        const SizedBox(width: 8),
        DrivoTripStatusPill(label: statusLabel, tone: tone),
      ],
    );
  }
}
