import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/guarantee_entities.dart';

/// Thẻ chọn hình thức Bảo đảm chuyến đi theo Hạng Tín nhiệm (WS 1 — BR-11)
/// hỗ trợ song ngữ `vi`/`en`, sáng/tối, cỡ chữ lớn và xuất khẩu cho Alchemist Golden Test.
///
/// Bất biến PCI DSS SAQ-A: Tuyệt đối không hiển thị ô nhập số thẻ / CVV thô.
class GuaranteeSelectorCard extends StatelessWidget {
  const GuaranteeSelectorCard({
    required this.options,
    required this.selectedMethod,
    this.onSelectMethod,
    this.localeCode = 'vi',
    super.key,
  });

  final GuaranteeOptionsSummary options;
  final GuaranteeMethod selectedMethod;
  final ValueChanged<GuaranteeMethod>? onSelectMethod;
  final String localeCode;

  bool get _en => localeCode.toLowerCase() == 'en';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: const Key('guarantee_selector_card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              _en
                  ? 'Trip Guarantee Options (Trust Score BR-11)'
                  : 'Phương thức Bảo đảm chuyến (Hồ sơ Tín nhiệm BR-11)',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            DrivoTrustTierBadge(
              tierCode: options.trustTier.code,
              isLiveMode: options.isTrustScoreLiveMode,
              localeCode: localeCode,
            ),
            const SizedBox(height: 10),
            _OptionTile(
              selected: selectedMethod == GuaranteeMethod.tgttBankDeposit,
              title: _en
                  ? 'TGTT Bank Deposit'
                  : 'Cọc chuyển khoản qua đối tác TGTT',
              amountText: Money.vnd(options.tgttDepositVnd).format(),
              subtitle: _en
                  ? 'Held at licensed PSP/Bank; eligible for 30-day traffic fine hold.'
                  : 'Giữ tại tài khoản đảm bảo TGTT; hỗ trợ giữ đối soát phạt nguội <= 30 ngày.',
              onTap: onSelectMethod == null
                  ? null
                  : () => onSelectMethod!(GuaranteeMethod.tgttBankDeposit),
            ),
            const SizedBox(height: 8),
            _OptionTile(
              key: const Key('guarantee_option_card_preauth'),
              selected: selectedMethod == GuaranteeMethod.cardPreauth,
              title: _en
                  ? 'Card Pre-auth (Hosted 3DS2 · PCI SAQ-A)'
                  : 'Phong tỏa hạn mức thẻ (Hosted 3DS2 · PCI SAQ-A)',
              amountText: Money.vnd(options.cardPreauthHoldVnd).format(),
              subtitle: _en
                  ? 'Hold <= ${options.maxPreauthHoldDays} days only. Never used for 30-day traffic fine hold. Separate MIT consent required.'
                  : 'Hiệu lực phong tỏa tối đa ${options.maxPreauthHoldDays} ngày. Không dùng giữ phạt nguội 30 ngày. Cần đồng ý MIT riêng.',
              badgeText: options.preauthAllowedForTripDuration
                  ? (_en ? 'PCI SAQ-A' : 'PCI SAQ-A')
                  : (_en ? '> 7 days blocked' : 'Quá hạn 7 ngày'),
              onTap:
                  onSelectMethod == null ||
                      !options.preauthAllowedForTripDuration
                  ? null
                  : () => onSelectMethod!(GuaranteeMethod.cardPreauth),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: options.zeroDepositEligible
                    ? theme.colorScheme.primaryContainer.withValues(alpha: 0.45)
                    : theme.colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.65,
                      ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                options.zeroDepositEligible
                    ? (_en
                          ? 'Zero-deposit eligible (LIVE MODE + Tier S + Active GPS + Owner Opt-in).'
                          : 'Đủ 4 điều kiện Miễn cọc (LIVE MODE + Hạng S + Xe có GPS + Chủ xe bật tùy chọn).')
                    : (_en
                          ? 'Zero-deposit locked: requires LIVE MODE + Tier S + Active GPS + Owner Opt-in.'
                          : 'Chưa mở Miễn cọc: cần đủ 4 điều kiện (LIVE MODE + Hạng S + Xe có GPS + Chủ xe cho phép).'),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.selected,
    required this.title,
    required this.amountText,
    required this.subtitle,
    this.badgeText,
    this.onTap,
    super.key,
  });

  final bool selected;
  final String title;
  final String amountText;
  final String subtitle;
  final String? badgeText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant,
            width: selected ? 1.8 : 1.0,
          ),
          color: selected
              ? theme.colorScheme.primaryContainer.withValues(alpha: 0.25)
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  size: 18,
                  color: selected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outline,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  amountText,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (badgeText != null) ...<Widget>[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeText!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
