import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../domain/entities/offer_entities.dart';

/// Thẻ đề xuất giá dài ngày có rào chắn (WS 4 — Make an Offer) dùng nhúng trong Chat,
/// màn hình Offer và bộ kiểm thử `alchemist` Golden Test (hỗ trợ `vi`/`en`, sáng/tối, cỡ chữ lớn).
class OfferChatCard extends StatelessWidget {
  const OfferChatCard({
    required this.offer,
    this.viewerRole = UserRole.renter,
    this.localeCode = 'vi',
    this.isBusy = false,
    this.onAcceptWithBiometric,
    this.onCounter,
    this.onReject,
    super.key,
  });

  final MakeOfferEntity offer;
  final UserRole viewerRole;
  final String localeCode;
  final bool isBusy;
  final VoidCallback? onAcceptWithBiometric;
  final VoidCallback? onCounter;
  final VoidCallback? onReject;

  bool get _en => localeCode.toLowerCase() == 'en';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final statusColor = switch (offer.status) {
      OfferStatus.accepted => colors.primary,
      OfferStatus.countered => colors.tertiary,
      OfferStatus.rejected || OfferStatus.expired => colors.error,
      OfferStatus.offerSent => colors.secondary,
    };

    final statusBg = switch (offer.status) {
      OfferStatus.accepted => colors.primaryContainer,
      OfferStatus.countered => colors.tertiaryContainer,
      OfferStatus.rejected || OfferStatus.expired => colors.errorContainer,
      OfferStatus.offerSent => colors.secondaryContainer,
    };

    final canAct = !offer.status.isTerminal && !isBusy;
    final showAcceptButton =
        canAct &&
        onAcceptWithBiometric != null &&
        ((viewerRole == UserRole.owner &&
                offer.status == OfferStatus.offerSent) ||
            (viewerRole == UserRole.renter &&
                offer.status == OfferStatus.countered));

    final quote = offer.regeneratedQuote;

    return Card(
      key: Key('offer_chat_card_${offer.offerId}'),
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
                Icon(Icons.local_offer_outlined, size: 18, color: statusColor),
                Text(
                  _en ? 'Make an Offer' : 'Đề xuất giá dài ngày',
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
                    color: statusBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _en ? offer.status.labelEn : offer.status.labelVi,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${offer.vehicleName} · ${offer.rentalDays} ${_en ? 'weekdays (Mon–Fri)' : 'ngày thường (T2–T6)'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            _priceLine(
              context,
              label: _en ? 'Listed daily rate' : 'Giá niêm yết/ngày',
              value: offer.listedDailyRate.format(withSpace: false),
            ),
            _priceLine(
              context,
              label: _en ? 'Renter proposed rate' : 'Khách đề xuất/ngày',
              value: offer.proposedDailyRate.format(withSpace: false),
              highlight: offer.counterDailyRate == null,
            ),
            if (offer.counterDailyRate != null)
              _priceLine(
                context,
                label: _en
                    ? 'Owner counter rate (round ${offer.counterRound})'
                    : 'Chủ xe đề xuất lại (vòng ${offer.counterRound})',
                value: offer.counterDailyRate!.format(withSpace: false),
                highlight: true,
              ),
            if (offer.noteVi != null && offer.noteVi!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                offer.noteVi!,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            if (quote != null) ...<Widget>[
              const Divider(height: 18),
              Container(
                key: const Key('offer_regenerated_quote_box'),
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _en
                          ? 'Regenerated All-in Quote · ${quote.priceQuoteId}'
                          : 'Báo giá All-in mới · ${quote.priceQuoteId}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _priceLine(
                      context,
                      label: _en
                          ? 'Rental (${quote.rentalDays} days)'
                          : 'Tiền thuê (${quote.rentalDays} ngày)',
                      value: quote.rentalSubtotal.format(withSpace: false),
                    ),
                    _priceLine(
                      context,
                      label: _en ? 'Platform service fee' : 'Phí dịch vụ sàn',
                      value: quote.renterServiceFee.format(withSpace: false),
                    ),
                    _priceLine(
                      context,
                      label: _en ? 'Trip insurance' : 'Bảo hiểm chuyến',
                      value: quote.tripInsuranceFee.format(withSpace: false),
                    ),
                    const SizedBox(height: 4),
                    _priceLine(
                      context,
                      label: _en
                          ? 'Total All-in payable'
                          : 'Tổng All-in thanh toán',
                      value: quote.totalCustomerPayable.format(
                        withSpace: false,
                      ),
                      highlight: true,
                    ),
                  ],
                ),
              ),
            ],
            if (offer.biometricProofToken != null) ...<Widget>[
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Icon(Icons.fingerprint, size: 16, color: colors.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _en
                          ? 'Confirmed with biometric re-auth (local_auth)'
                          : 'Đã xác nhận 1 chạm qua sinh trắc học (local_auth)',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (canAct &&
                (showAcceptButton ||
                    onCounter != null ||
                    onReject != null)) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  if (showAcceptButton)
                    FilledButton.icon(
                      key: const Key('offer_card_accept_biometric_button'),
                      onPressed: onAcceptWithBiometric,
                      icon: const Icon(Icons.fingerprint, size: 18),
                      label: Text(
                        _en
                            ? 'Confirm (Biometric)'
                            : 'Chốt 1 chạm (Sinh trắc học)',
                      ),
                    ),
                  if (viewerRole == UserRole.owner &&
                      offer.status == OfferStatus.offerSent &&
                      onCounter != null)
                    FilledButton.tonal(
                      key: const Key('offer_card_counter_button'),
                      onPressed: onCounter,
                      child: Text(_en ? 'Counter' : 'Đề xuất lại'),
                    ),
                  if (onReject != null)
                    OutlinedButton(
                      key: const Key('offer_card_reject_button'),
                      onPressed: onReject,
                      child: Text(_en ? 'Reject' : 'Từ chối'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _priceLine(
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
