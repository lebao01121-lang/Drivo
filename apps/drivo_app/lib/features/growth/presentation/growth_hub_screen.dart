import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../application/growth_notifier.dart';
import '../domain/growth_entities.dart';

/// Màn hình Đa thành phố, Kho mã ưu đãi DRIVO, Giới thiệu bạn bè 2 chiều
/// & Ưu đãi khách thuê quay lại (`/r/growth`, WS 2).
class GrowthHubScreen extends ConsumerStatefulWidget {
  const GrowthHubScreen({super.key});

  @override
  ConsumerState<GrowthHubScreen> createState() => _GrowthHubScreenState();
}

class _GrowthHubScreenState extends ConsumerState<GrowthHubScreen> {
  final TextEditingController _voucherCtrl = TextEditingController(
    text: 'DRIVO150K',
  );

  static const List<({String code, String label})> _expansionPreviewCities =
      <({String code, String label})>[
        (code: 'DAD', label: 'Đà Nẵng'),
        (code: 'CXR', label: 'Nha Trang'),
        (code: 'PQC', label: 'Phú Quốc'),
      ];

  @override
  void dispose() {
    _voucherCtrl.dispose();
    super.dispose();
  }

  Future<void> _copyReferralCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã sao chép mã giới thiệu $code'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _notifyExpansionCity(String cityLabel) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Ưu đãi khu vực $cityLabel đang triển khai theo lộ trình đa thành phố V2.0.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DrivoL10n.of(context);
    final state = ref.watch(growthNotifierProvider);
    final notifier = ref.read(growthNotifierProvider.notifier);

    return Scaffold(
      backgroundColor: DrivoCheckoutTokens.surfaceWhite,
      appBar: AppBar(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        surfaceTintColor: Colors.transparent,
        foregroundColor: DrivoCheckoutTokens.deepNavy,
        elevation: 0,
        scrolledUnderElevation: 0,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: DrivoCheckoutTokens.cardBorder,
          ),
        ),
        title: const Text(
          'Kho mã ưu đãi DRIVO',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: DrivoCheckoutTokens.deepNavy,
            letterSpacing: -0.2,
          ),
        ),
      ),
      body: SingleChildScrollView(
        key: const Key('growth_hub_scroll_view'),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _GrowthHeaderCard(
              promoVaultTitle: l10n.promoVaultTitle,
              activeCity: state.activeCity,
              hanoiEnabled: state.hanoiEnabled,
              expansionCities: _expansionPreviewCities,
              onSelectCity: notifier.switchCity,
              onSelectPreviewCity: _notifyExpansionCity,
            ),
            const SizedBox(height: 14),
            _VoucherVaultCard(
              promoVaultTitle: l10n.promoVaultTitle,
              voucherCtrl: _voucherCtrl,
              state: state,
              onApplyCode: (code) => unawaited(notifier.applyVoucherCode(code)),
            ),
            const SizedBox(height: 14),
            _ReferralCard(
              title: l10n.referralTitle,
              referral: state.referral,
              onCopyCode: () =>
                  unawaited(_copyReferralCode(state.referral.referralCode)),
            ),
            const SizedBox(height: 14),
            _RepeatRenterDiscountCard(benefit: state.repeatBenefit),
            const SizedBox(height: 14),
            const DrivoTrustNoticeBanner(
              key: Key('growth_antifraud_banner'),
              tone: DrivoNoticeTone.info,
              icon: Icons.verified_user_outlined,
              title: 'Bảo vệ biên CM2 & Kiểm duyệt Anti-Fraud thời gian thực',
              message:
                  'Mọi mã giảm giá trong Kho mã ưu đãi đều được đối chiếu tự động '
                  'chống đặt chéo thiết bị và giữ ổn định chất lượng đội xe.',
            ),
          ],
        ),
      ),
    );
  }
}

class _GrowthHeaderCard extends StatelessWidget {
  const _GrowthHeaderCard({
    required this.promoVaultTitle,
    required this.activeCity,
    required this.hanoiEnabled,
    required this.expansionCities,
    required this.onSelectCity,
    required this.onSelectPreviewCity,
  });

  final String promoVaultTitle;
  final DrivoCityCode activeCity;
  final bool hanoiEnabled;
  final List<({String code, String label})> expansionCities;
  final ValueChanged<DrivoCityCode> onSelectCity;
  final ValueChanged<String> onSelectPreviewCity;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: DrivoCheckoutTokens.iceHeaderGradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: const ShapeDecoration(
                    color: DrivoCheckoutTokens.electricTeal,
                    shape: StadiumBorder(),
                  ),
                  child: const Text(
                    'KHO MÃ ƯU ĐÃI DRIVO',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: DrivoCheckoutTokens.surfaceWhite,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    activeCity.displayNameVi,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: DrivoCheckoutTokens.electricTealDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              promoVaultTitle,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: DrivoCheckoutTokens.deepNavy,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Chọn khu vực để xem các mã giảm giá hợp lệ cho chuyến thuê tự lái của bạn.',
              style: TextStyle(
                fontSize: 12.2,
                color: DrivoCheckoutTokens.bodySlate,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              key: const Key('growth_city_selector'),
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  _CityPill(
                    key: const Key('growth_city_sgn'),
                    label: 'TP.HCM',
                    selected: activeCity == DrivoCityCode.sgn,
                    onTap: () => onSelectCity(DrivoCityCode.sgn),
                  ),
                  const SizedBox(width: 8),
                  _CityPill(
                    key: const Key('growth_city_han'),
                    label: hanoiEnabled ? 'Hà Nội' : 'Hà Nội (Gate 1)',
                    selected: activeCity == DrivoCityCode.han,
                    onTap: () => onSelectCity(DrivoCityCode.han),
                  ),
                  for (final city in expansionCities) ...<Widget>[
                    const SizedBox(width: 8),
                    _CityPill(
                      key: Key('growth_city_${city.code.toLowerCase()}'),
                      label: city.label,
                      selected: false,
                      isPreview: true,
                      onTap: () => onSelectPreviewCity(city.label),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CityPill extends StatelessWidget {
  const _CityPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.isPreview = false,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool isPreview;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? DrivoCheckoutTokens.electricTeal
          : DrivoCheckoutTokens.surfaceWhite,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? DrivoCheckoutTokens.electricTeal
              : DrivoCheckoutTokens.outlineBorder,
          width: selected ? 1.4 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.location_on_outlined,
                size: 14,
                color: selected
                    ? DrivoCheckoutTokens.surfaceWhite
                    : (isPreview
                          ? DrivoCheckoutTokens.mutedGray
                          : DrivoCheckoutTokens.electricTealDark),
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.2,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected
                      ? DrivoCheckoutTokens.surfaceWhite
                      : (isPreview
                            ? DrivoCheckoutTokens.bodySlate
                            : DrivoCheckoutTokens.deepNavy),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VoucherVaultCard extends StatelessWidget {
  const _VoucherVaultCard({
    required this.promoVaultTitle,
    required this.voucherCtrl,
    required this.state,
    required this.onApplyCode,
  });

  final String promoVaultTitle;
  final TextEditingController voucherCtrl;
  final GrowthUiState state;
  final ValueChanged<String> onApplyCode;

  @override
  Widget build(BuildContext context) {
    return DrivoSectionCard(
      key: const Key('growth_voucher_vault_card'),
      icon: Icons.confirmation_number_outlined,
      title: promoVaultTitle,
      subtitle: 'Nhập trực tiếp hoặc chọn nhanh thẻ ưu đãi khả dụng',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const Key('growth_voucher_input'),
                  controller: voucherCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: DrivoCheckoutTokens.floatingInputDecoration(
                    labelText: 'Nhập mã ưu đãi',
                    hintText: 'DRIVO150K',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              DrivoGradientPillButton(
                buttonKey: const Key('growth_apply_voucher_btn'),
                label: 'Áp dụng',
                height: 48,
                expand: false,
                onPressed: state.isApplying
                    ? null
                    : () => onApplyCode(voucherCtrl.text),
              ),
            ],
          ),
          if (state.appliedVoucher != null &&
              state.appliedVoucher!.applied) ...<Widget>[
            const SizedBox(height: 10),
            DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.emerald,
              title: 'Đã áp dụng ưu đãi chuyến đi',
              message: state.appliedVoucher!.messageVi,
              messageKey: const Key('growth_voucher_applied_text'),
            ),
          ],
          if (state.errorMessage != null) ...<Widget>[
            const SizedBox(height: 10),
            DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.danger,
              title: 'Chưa thể áp dụng mã ưu đãi',
              message: state.errorMessage!,
              messageKey: const Key('growth_voucher_error_text'),
            ),
          ],
          const SizedBox(height: 14),
          if (state.vouchers.isEmpty)
            const DrivoEmptyStateCard(
              icon: Icons.confirmation_number_outlined,
              title: 'Chưa có mã ưu đãi khả dụng',
              message: 'Các chương trình ưu đãi mới theo thành phố sẽ xuất hiện tại Kho mã ưu đãi DRIVO.',
            )
          else
            for (var i = 0; i < state.vouchers.length; i++) ...<Widget>[
              _buildVoucherTicket(state.vouchers[i]),
              if (i < state.vouchers.length - 1) const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  Widget _buildVoucherTicket(VoucherOfferEntity offer) {
    final isApplied =
        state.appliedVoucher != null &&
        state.appliedVoucher!.applied &&
        state.appliedVoucher!.code.toUpperCase() == offer.code.toUpperCase();
    final citiesLabel = offer.cityCodes.map((c) => c.apiCode).join(' · ');

    return DrivoVoucherTicketCard(
      key: Key('growth_voucher_ticket_${offer.code.toLowerCase()}'),
      code: offer.code,
      title: offer.titleVi,
      subtitle:
          'Từ ${offer.minRentalDays} ngày · Đơn tối thiểu ${Money.vnd(offer.minSubtotalVnd).format()} · $citiesLabel',
      badgeText: '-${Money.vnd(offer.discountAmountVnd).format()}',
      isApplied: isApplied,
      actionKey: Key('growth_voucher_use_${offer.code.toLowerCase()}'),
      onApply: () {
        voucherCtrl.text = offer.code;
        onApplyCode(offer.code);
      },
    );
  }
}

class _ReferralCard extends StatelessWidget {
  const _ReferralCard({
    required this.title,
    required this.referral,
    required this.onCopyCode,
  });

  final String title;
  final ReferralProgramSummary referral;
  final VoidCallback onCopyCode;

  @override
  Widget build(BuildContext context) {
    return DrivoSectionCard(
      key: const Key('growth_referral_card'),
      icon: Icons.card_giftcard_outlined,
      title: title,
      subtitle:
          'Nhận mã giảm ${Money.vnd(referral.rewardPerValidTripVnd).format()} cho cả hai khi bạn bè hoàn tất chuyến đầu',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: DrivoCheckoutTokens.iceTintBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF99E2EE)),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Mã giới thiệu của bạn',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: DrivoCheckoutTokens.bodySlate,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        referral.referralCode,
                        key: const Key('growth_referral_code_text'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: DrivoCheckoutTokens.deepNavy,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  key: const Key('growth_copy_referral_btn'),
                  onPressed: onCopyCode,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: DrivoCheckoutTokens.surfaceWhite,
                    foregroundColor: DrivoCheckoutTokens.deepNavy,
                    side: const BorderSide(
                      color: DrivoCheckoutTokens.electricTeal,
                    ),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(
                    Icons.copy_rounded,
                    size: 15,
                    color: DrivoCheckoutTokens.electricTealDark,
                  ),
                  label: const Text(
                    'Sao chép',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              DrivoTripStatusPill(
                label: 'Thành công: ${referral.successfulReferrals} lượt',
                tone: DrivoNoticeTone.emerald,
                icon: Icons.check_circle_outline_rounded,
              ),
              DrivoTripStatusPill(
                label: 'Chờ đối soát: ${referral.pendingReferrals} lượt',
                tone: DrivoNoticeTone.info,
                icon: Icons.hourglass_bottom_rounded,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Link chia sẻ: ${referral.shareUrl}\n'
            'Quy tắc mở khóa: Ưu đãi phát hành vào Kho mã ưu đãi sau khi chuyến đầu tiên đạt COMPLETED + '
            '${referral.unlockDaysAfterCompletedTrip} ngày không tranh chấp hoặc hoàn tiền.',
            style: const TextStyle(
              fontSize: 12,
              color: DrivoCheckoutTokens.bodySlate,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _RepeatRenterDiscountCard extends StatelessWidget {
  const _RepeatRenterDiscountCard({required this.benefit});

  final RepeatRenterBenefit benefit;

  @override
  Widget build(BuildContext context) {
    final standardPct = (benefit.platformFeeDiscountRate * 100).toStringAsFixed(
      1,
    );
    final sameOwnerPct = (benefit.sameOwnerBoostedDiscountRate * 100)
        .toStringAsFixed(1);

    return DrivoSectionCard(
      key: const Key('growth_repeat_renter_card'),
      icon: Icons.workspace_premium_outlined,
      title: 'Ưu đãi khách thuê quay lại',
      subtitle: 'Tự động giảm phí dịch vụ nền tảng trên các chuyến kế tiếp',
      trailing: DrivoTripStatusPill(
        label: '${benefit.completedTripsCount} chuyến',
        tone: DrivoNoticeTone.emerald,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _DiscountMetricTile(
              label: 'Giảm phí sàn chuẩn',
              value: '$standardPct%',
              accentColor: DrivoCheckoutTokens.electricTealDark,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _DiscountMetricTile(
              label: 'Thuê lại cùng Chủ xe',
              value: '$sameOwnerPct%',
              accentColor: DrivoCheckoutTokens.emeraldDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscountMetricTile extends StatelessWidget {
  const _DiscountMetricTile({
    required this.label,
    required this.value,
    required this.accentColor,
  });

  final String label;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: DrivoCheckoutTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: DrivoCheckoutTokens.bodySlate,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: accentColor,
            ),
          ),
        ],
      ),
    );
  }
}
