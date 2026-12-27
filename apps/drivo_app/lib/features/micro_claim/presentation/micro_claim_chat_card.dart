import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../domain/entities/micro_claim_entities.dart';

/// Thẻ Quick Micro-Claim 2 bước (`BR-07`, WS 4) dùng nhúng trong Chat, màn hình Micro-Claim
/// và bộ kiểm thử `alchemist` Golden Test (hỗ trợ `vi`/`en`, sáng/tối, cỡ chữ lớn).
class MicroClaimChatCard extends StatelessWidget {
  const MicroClaimChatCard({
    required this.claimCase,
    this.viewerRole = UserRole.renter,
    this.localeCode = 'vi',
    this.isBusy = false,
    this.onConfirmStep1WithBiometric,
    this.onDeclineToStep2Hold72h,
    this.onRouteToDisputeCenter,
    super.key,
  });

  final MicroClaimCaseEntity claimCase;
  final UserRole viewerRole;
  final String localeCode;
  final bool isBusy;
  final VoidCallback? onConfirmStep1WithBiometric;
  final VoidCallback? onDeclineToStep2Hold72h;
  final VoidCallback? onRouteToDisputeCenter;

  bool get _en => localeCode.toLowerCase() == 'en';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isEscalated = claimCase.isEscalated;
    final badgeColor = switch (claimCase.status) {
      MicroClaimStatus.settledStep1Instant ||
      MicroClaimStatus.settledStep2GarageInvoice => colors.primary,
      MicroClaimStatus.holding72hForGarageQuote => colors.tertiary,
      MicroClaimStatus.escalatedToInsuranceOrDispute => colors.error,
      _ => colors.secondary,
    };
    final badgeBg = switch (claimCase.status) {
      MicroClaimStatus.settledStep1Instant ||
      MicroClaimStatus.settledStep2GarageInvoice => colors.primaryContainer,
      MicroClaimStatus.holding72hForGarageQuote => colors.tertiaryContainer,
      MicroClaimStatus.escalatedToInsuranceOrDispute => colors.errorContainer,
      _ => colors.secondaryContainer,
    };

    final canRenterDecideStep1 =
        !isBusy &&
        !isEscalated &&
        viewerRole == UserRole.renter &&
        claimCase.status == MicroClaimStatus.proposedStep1;

    return Card(
      key: Key('micro_claim_chat_card_${claimCase.claimId}'),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Icon(
                  isEscalated
                      ? Icons.gpp_bad_outlined
                      : Icons.handyman_outlined,
                  size: 18,
                  color: badgeColor,
                ),
                Text(
                  _en
                      ? 'Quick Micro-Claim (2-Step)'
                      : 'Quick Micro-Claim 2 bước',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _en ? claimCase.status.labelEn : claimCase.status.labelVi,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _en
                  ? claimCase.selectedItem.labelEn
                  : claimCase.selectedItem.labelVi,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _en
                  ? 'Exclusion Matrix: ${isEscalated ? 'BLOCKED (Insurance / Dispute required)' : 'Passed (0 exclusions)'} · Cap < ${claimCase.maxCapApplied.format(withSpace: false)}'
                  : 'Ma trận loại trừ: ${isEscalated ? 'BỊ CHẶN (Chuyển Bảo hiểm / Dispute)' : 'Đạt (0 loại trừ)'} · Trần < ${claimCase.maxCapApplied.format(withSpace: false)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: isEscalated ? colors.error : colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            _line(
              context,
              label: _en
                  ? 'Step 1 fixed reference price'
                  : 'Giá tham chiếu Bước 1',
              value: claimCase.selectedItem.fixedPrice.format(withSpace: false),
              highlight: claimCase.status == MicroClaimStatus.proposedStep1,
            ),
            if (claimCase.settledAmount.amount > 0)
              _line(
                context,
                label: _en
                    ? 'Deducted settlement'
                    : 'Số tiền đã đối soát khấu trừ',
                value: claimCase.settledAmount.format(withSpace: false),
                highlight: true,
              ),
            if (claimCase.heldAmountForGarage.amount > 0)
              _line(
                context,
                label: _en
                    ? 'Step 2 hold (${claimCase.garageHoldHours}h garage invoice)'
                    : 'Tạm giữ Bước 2 (${claimCase.garageHoldHours}h chờ hóa đơn garage)',
                value: claimCase.heldAmountForGarage.format(withSpace: false),
                highlight: true,
              ),
            if (claimCase.releasedDepositAmount.amount > 0)
              _line(
                context,
                label: _en
                    ? 'Remaining deposit / pre-auth released'
                    : 'Phần cọc / pre-auth đã giải tỏa',
                value: claimCase.releasedDepositAmount.format(withSpace: false),
              ),
            if (claimCase.garageInvoice != null) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                _en
                    ? 'Garage invoice ${claimCase.garageInvoice!.invoiceCode} (${claimCase.garageInvoice!.garageName}): ${claimCase.garageInvoice!.invoiceAmount.format(withSpace: false)}'
                    : 'Hóa đơn garage ${claimCase.garageInvoice!.invoiceCode} (${claimCase.garageInvoice!.garageName}): ${claimCase.garageInvoice!.invoiceAmount.format(withSpace: false)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.primary,
                ),
              ),
            ],
            if (claimCase.escalationReasonVi != null) ...<Widget>[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colors.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  claimCase.escalationReasonVi!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onErrorContainer,
                  ),
                ),
              ),
            ],
            if (claimCase.biometricProofToken != null) ...<Widget>[
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Icon(Icons.fingerprint, size: 16, color: colors.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _en
                          ? 'Confirmed via biometric re-auth (local_auth)'
                          : 'Đã xác thực sinh trắc học (local_auth)',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (canRenterDecideStep1 ||
                (isEscalated && onRouteToDisputeCenter != null)) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  if (canRenterDecideStep1 &&
                      onConfirmStep1WithBiometric != null)
                    FilledButton.icon(
                      key: const Key('micro_claim_accept_step1_button'),
                      onPressed: onConfirmStep1WithBiometric,
                      icon: const Icon(Icons.fingerprint, size: 18),
                      label: Text(
                        _en ? 'Accept Step 1 (Instant)' : 'Chốt nhanh Bước 1',
                      ),
                    ),
                  if (canRenterDecideStep1 && onDeclineToStep2Hold72h != null)
                    OutlinedButton.icon(
                      key: const Key('micro_claim_decline_step2_button'),
                      onPressed: onDeclineToStep2Hold72h,
                      icon: const Icon(Icons.schedule_outlined, size: 18),
                      label: Text(
                        _en
                            ? 'Decline -> Hold ${claimCase.garageHoldHours}h'
                            : 'Từ chối -> Giữ ${claimCase.garageHoldHours}h chờ garage',
                      ),
                    ),
                  if (isEscalated && onRouteToDisputeCenter != null)
                    FilledButton.tonalIcon(
                      key: const Key('micro_claim_route_dispute_button'),
                      onPressed: onRouteToDisputeCenter,
                      icon: const Icon(Icons.gavel_outlined, size: 18),
                      label: Text(
                        _en
                            ? 'Open Insurance / Dispute Center'
                            : 'Chuyển Bảo hiểm / Dispute Center',
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _line(
    BuildContext context, {
    required String label,
    required String value,
    bool highlight = false,
  }) {
    final theme = Theme.of(context);
    final style = highlight
        ? theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: theme.colorScheme.primary,
          )
        : theme.textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 8),
          Text(value, style: style),
        ],
      ),
    );
  }
}
