import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../../trust/application/trust_notifier.dart';
import '../application/profile_settings_notifier.dart';
import '../domain/profile_settings_entities.dart';

/// Màn hình Tài khoản, Quyền riêng tư (Luật 91/2025), Đổi ngôn ngữ (`vi`/`en`)
/// & Xóa tài khoản trực tiếp trong ứng dụng (`/r/account`).
class ProfileSettingsScreen extends ConsumerWidget {
  const ProfileSettingsScreen({super.key});

  void _pushRoute(BuildContext context, String path) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(path));
    }
  }

  void _goRoute(BuildContext context, String path) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(path);
    }
  }

  String _initialsOf(String displayName) {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return 'DR';
    }
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts[parts.length - 2].substring(0, 1)}'
            '${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = DrivoL10n.of(context);
    final session = ref.watch(sessionProvider);
    final state = ref.watch(profileSettingsNotifierProvider);
    final notifier = ref.read(profileSettingsNotifierProvider.notifier);
    final trustState = ref.watch(trustNotifierProvider);

    final displayName = session.displayName.isNotEmpty
        ? session.displayName
        : 'Tài khoản Khách thuê';
    final phoneText = session.maskedPhone.isNotEmpty
        ? session.maskedPhone
        : 'Chưa liên kết SĐT';
    final isEkycVerified = session.kycLevel == KycLevel.nfcVerified;
    final ekycLabel = switch (session.kycLevel) {
      KycLevel.nfcVerified => 'eKYC NFC đã xác thực',
      KycLevel.ocrOnly => 'eKYC OCR (chờ NFC)',
      KycLevel.none => 'Chưa định danh eKYC',
    };
    final ekycTone = switch (session.kycLevel) {
      KycLevel.nfcVerified => DrivoNoticeTone.emerald,
      KycLevel.ocrOnly => DrivoNoticeTone.info,
      KycLevel.none => DrivoNoticeTone.warning,
    };

    return ColoredBox(
      color: DrivoCheckoutTokens.surfaceWhite,
      child: SingleChildScrollView(
        key: const Key('profile_settings_scroll_view'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // 1. Branded User Profile Hero Card
            _ProfileHeroCard(
              initials: _initialsOf(displayName),
              displayName: displayName,
              phoneText: phoneText,
              ekycLabel: ekycLabel,
              ekycTone: ekycTone,
              trustTierCode: trustState.profile.tierCode,
              onTapTrustPill: () => _pushRoute(context, '/r/trust'),
            ),
            const SizedBox(height: 12),

            // 2. 4-Button Quick Shortcut Row
            Row(
              children: <Widget>[
                Expanded(
                  child: _ProfileShortcutTile(
                    key: const Key('profile_shortcut_saved'),
                    icon: Icons.favorite_outline_rounded,
                    label: 'Xe yêu thích',
                    onTap: () => _pushRoute(context, '/r/saved'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ProfileShortcutTile(
                    key: const Key('profile_shortcut_inbox'),
                    icon: Icons.forum_outlined,
                    label: 'Hộp thư',
                    onTap: () => _pushRoute(context, '/r/inbox'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ProfileShortcutTile(
                    key: const Key('profile_shortcut_notifications'),
                    icon: Icons.notifications_none_rounded,
                    label: 'Thông báo',
                    onTap: () => _pushRoute(context, '/r/notifications'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ProfileShortcutTile(
                    key: const Key('profile_open_trust_btn'),
                    icon: Icons.verified_user_outlined,
                    label: 'Tín nhiệm',
                    onTap: () => _pushRoute(context, '/r/trust'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // 3. Identity & Mobility Services Menu Section
            DrivoSectionCard(
              title: 'Định danh & Dịch vụ mở rộng',
              icon: Icons.badge_outlined,
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
              child: Column(
                children: <Widget>[
                  DrivoSettingsMenuTile(
                    key: const Key('profile_open_ekyc_btn'),
                    icon: Icons.nfc_rounded,
                    title: 'Định danh CCCD & GPLX',
                    subtitle: 'Xác thực chip NFC, Liveness & hạng bằng BR-01',
                    badgeText: isEkycVerified ? 'Đã xác thực' : 'Bổ sung',
                    badgeTone: isEkycVerified
                        ? DrivoNoticeTone.emerald
                        : DrivoNoticeTone.warning,
                    iconColor: DrivoCheckoutTokens.electricTealDark,
                    onTap: () => _pushRoute(context, '/ekyc'),
                  ),
                  const Divider(
                    height: 1,
                    color: DrivoCheckoutTokens.cardBorder,
                  ),
                  DrivoSettingsMenuTile(
                    key: const Key('profile_open_passport_btn'),
                    icon: Icons.public_rounded,
                    title: 'Hộ chiếu & IDP quốc tế',
                    subtitle: 'Đọc chip ICAO 9303 & kiểm tra IDP Vienna 1968',
                    badgeText: 'ICAO 9303',
                    badgeTone: DrivoNoticeTone.info,
                    iconColor: DrivoCheckoutTokens.electricTealDark,
                    onTap: () => _pushRoute(context, '/ekyc/passport'),
                  ),
                  const Divider(
                    height: 1,
                    color: DrivoCheckoutTokens.cardBorder,
                  ),
                  DrivoSettingsMenuTile(
                    key: const Key('profile_open_b2b_btn'),
                    icon: Icons.directions_car_filled_outlined,
                    title: 'Cổng tài xế B2B',
                    subtitle:
                        'Lịch chuyến doanh nghiệp, Cost Center & hóa đơn VAT',
                    badgeText: 'B2B VAT',
                    badgeTone: DrivoNoticeTone.emerald,
                    iconColor: DrivoCheckoutTokens.emeraldDark,
                    onTap: () => _pushRoute(context, '/b2b/driver'),
                  ),
                  const Divider(
                    height: 1,
                    color: DrivoCheckoutTokens.cardBorder,
                  ),
                  DrivoSettingsMenuTile(
                    key: const Key('profile_open_growth_btn'),
                    icon: Icons.local_offer_outlined,
                    title: 'Kho mã ưu đãi & Giới thiệu',
                    subtitle: 'Mã giảm giá chuyến đi & chia sẻ bạn bè 2 chiều',
                    iconColor: DrivoCheckoutTokens.electricTealDark,
                    onTap: () => _pushRoute(context, '/r/growth'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 4. Language & Privacy (Law 91/2025) Section
            DrivoSectionCard(
              title: 'Ngôn ngữ & Quyền riêng tư (Luật 91/2025)',
              icon: Icons.privacy_tip_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Ngôn ngữ Tiếng Việt / English',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: DrivoCheckoutTokens.deepNavy,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Áp dụng ngay cho giao diện và mẫu hợp đồng',
                              style: TextStyle(
                                fontSize: 11.8,
                                color: DrivoCheckoutTokens.mutedGray,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SegmentedButton<String>(
                        key: const Key('profile_locale_selector'),
                        showSelectedIcon: false,
                        segments: const <ButtonSegment<String>>[
                          ButtonSegment<String>(value: 'vi', label: Text('VI')),
                          ButtonSegment<String>(value: 'en', label: Text('EN')),
                        ],
                        selected: <String>{session.locale.languageCode},
                        onSelectionChanged: (sel) {
                          notifier.switchLocale(
                            sel.first == 'en'
                                ? DrivoLocales.en
                                : DrivoLocales.vi,
                          );
                        },
                      ),
                    ],
                  ),
                  const Divider(
                    height: 20,
                    color: DrivoCheckoutTokens.cardBorder,
                  ),
                  DrivoSettingsMenuTile(
                    key: const Key('profile_open_consent_btn'),
                    icon: Icons.shield_outlined,
                    title: 'Quyền riêng tư & Rút đồng ý Luật 91/2025',
                    subtitle:
                        'Xem chi tiết 4 nhóm đồng ý tách lớp & chính sách',
                    iconColor: DrivoCheckoutTokens.electricTealDark,
                    onTap: () => _pushRoute(context, '/consent'),
                  ),
                  const Divider(
                    height: 1,
                    color: DrivoCheckoutTokens.cardBorder,
                  ),
                  SwitchListTile(
                    key: const Key('profile_withdraw_marketing_switch'),
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: DrivoCheckoutTokens.emeraldGreen,
                    title: const Text(
                      'Nhận thông tin tiếp thị / ưu đãi',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: DrivoCheckoutTokens.deepNavy,
                      ),
                    ),
                    subtitle: const Text(
                      'Có thể rút đồng ý bất cứ lúc nào theo Luật 91/2025.',
                      style: TextStyle(
                        fontSize: 12,
                        color: DrivoCheckoutTokens.mutedGray,
                      ),
                    ),
                    value: session.consents.marketingPromotions,
                    onChanged: notifier.withdrawOptionalMarketing,
                  ),
                  SwitchListTile(
                    key: const Key('profile_telematics_switch'),
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: DrivoCheckoutTokens.emeraldGreen,
                    title: const Text(
                      'Thông báo dữ liệu an ninh từ thiết bị xe',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: DrivoCheckoutTokens.deepNavy,
                      ),
                    ),
                    value: session.consents.vehicleTelematicsNotice,
                    onChanged: notifier.updateTelematicsNotice,
                  ),
                  const Divider(
                    height: 1,
                    color: DrivoCheckoutTokens.cardBorder,
                  ),
                  DrivoSettingsMenuTile(
                    key: const Key('profile_open_auth_btn'),
                    icon: Icons.lock_outline_rounded,
                    title: 'Bảo mật & Đăng nhập OTP',
                    subtitle: 'Quản lý xác thực số điện thoại SMS / Zalo OTP',
                    iconColor: DrivoCheckoutTokens.bodySlate,
                    onTap: () => _pushRoute(context, '/auth'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 5. In-app Account Deletion & Sign Out
            DrivoSectionCard(
              title: l10n.deleteAccountTitle,
              icon: Icons.delete_forever_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    l10n.deleteAccountStatutoryNote,
                    style: const TextStyle(
                      fontSize: 12.2,
                      color: DrivoCheckoutTokens.bodySlate,
                      height: 1.4,
                    ),
                  ),
                  if (state.errorMessage != null) ...<Widget>[
                    const SizedBox(height: 10),
                    DrivoTrustNoticeBanner(
                      tone: DrivoNoticeTone.danger,
                      title: 'Không thể xóa tài khoản',
                      message: state.errorMessage!,
                    ),
                  ],
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('profile_delete_account_btn'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DrivoCheckoutTokens.dangerRed,
                      backgroundColor: DrivoCheckoutTokens.dangerSoftBg,
                      side: const BorderSide(
                        color: DrivoCheckoutTokens.dangerSoftBorder,
                      ),
                      minimumSize: const Size(double.infinity, 44),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: state.isDeleting
                        ? null
                        : () {
                            unawaited(
                              notifier
                                  .deleteAccount(
                                    const AccountDeletionContext(
                                      hasActiveTrip: false,
                                      hasOpenDispute: false,
                                      reconciliationBalanceVnd: 0,
                                    ),
                                  )
                                  .then((ok) {
                                    if (ok && context.mounted) {
                                      _goRoute(context, '/auth');
                                    }
                                  }),
                            );
                          },
                    icon: const Icon(
                      Icons.delete_forever_outlined,
                      size: 18,
                      color: DrivoCheckoutTokens.dangerRed,
                    ),
                    label: Text(
                      state.isDeleting
                          ? 'Đang ẩn danh hóa dữ liệu...'
                          : 'Yêu cầu xóa tài khoản',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 6. Crisp Sign Out Button
            OutlinedButton.icon(
              key: const Key('profile_sign_out_btn'),
              style: OutlinedButton.styleFrom(
                foregroundColor: DrivoCheckoutTokens.deepNavy,
                backgroundColor: DrivoCheckoutTokens.surfaceWhite,
                side: const BorderSide(
                  color: DrivoCheckoutTokens.outlineBorder,
                ),
                minimumSize: const Size(double.infinity, 46),
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () {
                ref.read(sessionProvider.notifier).signOut();
                if (context.mounted) {
                  _goRoute(context, '/auth/login');
                }
              },
              icon: const Icon(
                Icons.logout_rounded,
                size: 18,
                color: DrivoCheckoutTokens.deepNavy,
              ),
              label: const Text('Đăng xuất'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeroCard extends StatelessWidget {
  const _ProfileHeroCard({
    required this.initials,
    required this.displayName,
    required this.phoneText,
    required this.ekycLabel,
    required this.ekycTone,
    required this.trustTierCode,
    required this.onTapTrustPill,
  });

  final String initials;
  final String displayName;
  final String phoneText;
  final String ekycLabel;
  final DrivoNoticeTone ekycTone;
  final String trustTierCode;
  final VoidCallback onTapTrustPill;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const Key('profile_hero_card'),
      decoration: BoxDecoration(
        gradient: DrivoCheckoutTokens.iceHeaderGradient,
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
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 56,
              height: 56,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: DrivoCheckoutTokens.emeraldGreen,
                  width: 2.5,
                ),
              ),
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: DrivoCheckoutTokens.deepNavy,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    initials,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: DrivoCheckoutTokens.surfaceWhite,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: DrivoCheckoutTokens.deepNavy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'SĐT: $phoneText',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: DrivoCheckoutTokens.bodySlate,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      DrivoTripStatusPill(
                        label: ekycLabel,
                        tone: ekycTone,
                        icon: Icons.verified_user_rounded,
                      ),
                      InkWell(
                        key: const Key('profile_trust_shortcut_pill'),
                        borderRadius: BorderRadius.circular(999),
                        onTap: onTapTrustPill,
                        child: DrivoTripStatusPill(
                          label: 'Hạng $trustTierCode · Tín nhiệm',
                          tone: DrivoNoticeTone.info,
                          icon: Icons.workspace_premium_outlined,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileShortcutTile extends StatelessWidget {
  const _ProfileShortcutTile({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DrivoCheckoutTokens.surfaceWhite,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: DrivoCheckoutTokens.surfaceWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DrivoCheckoutTokens.cardBorder),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: DrivoCheckoutTokens.iceTintBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 18,
                  color: DrivoCheckoutTokens.electricTealDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: DrivoCheckoutTokens.deepNavy,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
