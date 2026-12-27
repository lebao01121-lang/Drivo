import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../application/consent_notifier.dart';
import '../domain/consent_entities.dart';

/// Màn hình Đồng ý Dữ liệu Cá nhân Tách lớp (Luật 91/2025/QH15 + NĐ 356/2025).
/// Bắt buộc gồm 4 công tắc độc lập; mục Tiếp thị (4) mặc định TẮT.
/// Không bao giờ gộp thành nút "Đồng ý tất cả".
class ConsentPrivacyScreen extends ConsumerWidget {
  const ConsentPrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = DrivoL10n.of(context);
    final state = ref.watch(consentNotifierProvider);
    final notifier = ref.read(consentNotifierProvider.notifier);
    final requiredGrantedCount =
        (state.selection.basicContract ? 1 : 0) +
        (state.selection.biometricAndId ? 1 : 0);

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
            l10n.consentTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
        ),
        body: SingleChildScrollView(
          key: const Key('consent_privacy_list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const DrivoTrustNoticeBanner(
                key: Key('consent_law91_trust_header'),
                tone: DrivoNoticeTone.emerald,
                icon: Icons.verified_user_rounded,
                title: 'Quyền kiểm soát dữ liệu cá nhân · Luật 91/2025 & NĐ 356/2025',
                message:
                    'Theo Luật Bảo vệ dữ liệu cá nhân 91/2025/QH15 & NĐ 356/2025, '
                    'bạn kiểm soát độc lập từng nhóm dữ liệu dưới đây và có thể rút lại các mục tùy chọn bất cứ lúc nào.',
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  DrivoTripStatusPill(
                    key: const Key('consent_required_progress_pill'),
                    label: '$requiredGrantedCount/2 mục bắt buộc đã bật',
                    tone: state.selection.canProceedCoreRental
                        ? DrivoNoticeTone.emerald
                        : DrivoNoticeTone.info,
                    icon: state.selection.canProceedCoreRental
                        ? Icons.check_circle_rounded
                        : Icons.shield_outlined,
                  ),
                  DrivoTripStatusPill(
                    label: 'Chính sách ${state.selection.policyVersion}',
                    tone: DrivoNoticeTone.info,
                    icon: Icons.policy_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _ConsentPurposeCard(
                cardKey: const Key('consent_card_basic'),
                switchKey: const Key('consent_switch_basic'),
                stepNumber: 1,
                icon: Icons.description_outlined,
                badgeLabel: 'Bắt buộc',
                badgeTone: state.selection.basicContract
                    ? DrivoNoticeTone.emerald
                    : DrivoNoticeTone.info,
                title: l10n.consentBasicTitle,
                subtitle: 'Họ tên, số điện thoại, lịch sử đặt xe và hóa đơn/thuế phục vụ thực hiện hợp đồng thuê xe.',
                value: state.selection.basicContract,
                onChanged: (v) =>
                    notifier.setPurpose(ConsentPurpose.basicContract, v),
              ),
              const SizedBox(height: 10),
              _ConsentPurposeCard(
                cardKey: const Key('consent_card_biometric'),
                switchKey: const Key('consent_switch_biometric'),
                stepNumber: 2,
                icon: Icons.fingerprint_rounded,
                badgeLabel: 'Bắt buộc',
                badgeTone: state.selection.biometricAndId
                    ? DrivoNoticeTone.emerald
                    : DrivoNoticeTone.info,
                title: l10n.consentBiometricTitle,
                subtitle: 'Đọc chip NFC CCCD, kiểm tra khuôn mặt Liveness, GPLX và VNeID chủ xe. Lưu trữ tại Việt Nam; không lưu ảnh gốc trên máy.',
                value: state.selection.biometricAndId,
                onChanged: (v) =>
                    notifier.setPurpose(ConsentPurpose.biometricAndId, v),
              ),
              const SizedBox(height: 10),
              _ConsentPurposeCard(
                cardKey: const Key('consent_card_telematics'),
                switchKey: const Key('consent_switch_telematics'),
                stepNumber: 3,
                icon: Icons.radar_outlined,
                badgeLabel: 'Tùy chọn (Mặc định TẮT)',
                badgeTone: DrivoNoticeTone.info,
                title: l10n.consentTelematicsTitle,
                subtitle: 'App KHÔNG xin quyền vị trí nền. Dữ liệu an ninh xe (nếu xe có thiết bị GPS) chỉ dùng theo SOP chống chiếm đoạt/SOS.',
                value: state.selection.vehicleTelematics,
                onChanged: (v) =>
                    notifier.setPurpose(ConsentPurpose.vehicleTelematics, v),
              ),
              const SizedBox(height: 10),
              _ConsentPurposeCard(
                cardKey: const Key('consent_card_marketing'),
                switchKey: const Key('consent_switch_marketing'),
                stepNumber: 4,
                icon: Icons.campaign_outlined,
                badgeLabel: 'Tùy chọn (Mặc định TẮT)',
                badgeTone: DrivoNoticeTone.warning,
                title: l10n.consentMarketingTitle,
                subtitle: 'Thông báo tính năng mới và ưu đãi. Không ảnh hưởng quyền thuê xe nếu giữ TẮT.',
                value: state.selection.marketingPromotions,
                onChanged: (v) =>
                    notifier.setPurpose(ConsentPurpose.marketingPromotions, v),
              ),
              if (state.errorMessage != null) ...<Widget>[
                const SizedBox(height: 12),
                DrivoTrustNoticeBanner(
                  tone: DrivoNoticeTone.danger,
                  title: 'Cần bật đủ 2 nhóm dữ liệu bắt buộc',
                  message: state.errorMessage!,
                  messageKey: const Key('consent_error_text'),
                ),
              ],
              const SizedBox(height: 18),
              DrivoGradientPillButton(
                buttonKey: const Key('consent_submit_btn'),
                icon: Icons.verified_user_outlined,
                label: state.isSaving
                    ? 'Đang lưu nhật ký đồng ý...'
                    : 'Xác nhận lựa chọn & Tiếp tục',
                onPressed: state.isSaving
                    ? null
                    : () {
                        unawaited(
                          notifier.submitConsents().then((ok) {
                            if (ok && context.mounted) {
                              GoRouter.maybeOf(context)?.go('/r/explore');
                            }
                          }),
                        );
                      },
              ),
              const SizedBox(height: 10),
              const Text(
                'Nhật ký đồng ý tách lớp được lưu có dấu thời gian và có thể điều chỉnh lại trong mục Hồ sơ & Cài đặt.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.8,
                  fontWeight: FontWeight.w500,
                  color: DrivoCheckoutTokens.mutedGray,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConsentPurposeCard extends StatelessWidget {
  const _ConsentPurposeCard({
    required this.cardKey,
    required this.switchKey,
    required this.stepNumber,
    required this.icon,
    required this.badgeLabel,
    required this.badgeTone,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final Key cardKey;
  final Key switchKey;
  final int stepNumber;
  final IconData icon;
  final String badgeLabel;
  final DrivoNoticeTone badgeTone;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return DrivoSectionCard(
      key: cardKey,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            decoration: const BoxDecoration(
              color: DrivoCheckoutTokens.surfaceMuted,
              border: Border(
                bottom: BorderSide(color: DrivoCheckoutTokens.cardBorder),
              ),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: DrivoCheckoutTokens.iceTintBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    size: 15,
                    color: DrivoCheckoutTokens.electricTealDark,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Mục $stepNumber/4',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: DrivoTripStatusPill(
                      label: badgeLabel,
                      tone: badgeTone,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SwitchListTile(
            key: switchKey,
            value: value,
            onChanged: onChanged,
            dense: true,
            contentPadding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
            activeThumbColor: DrivoCheckoutTokens.surfaceWhite,
            activeTrackColor: DrivoCheckoutTokens.electricTeal,
            title: Text(
              title,
              style: const TextStyle(
                fontSize: 13.8,
                fontWeight: FontWeight.w800,
                color: DrivoCheckoutTokens.deepNavy,
                height: 1.25,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w400,
                  color: DrivoCheckoutTokens.bodySlate,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
