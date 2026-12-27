import 'package:drivo_core/drivo_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/b2b_driver_entities.dart';

/// Thẻ Chuyến công tác B2B dành cho Tài xế Doanh nghiệp được ủy quyền chuẩn Alchemist Golden (V2.0 WS 4).
///
/// Thể hiện minh bạch:
/// - Doanh nghiệp + Cost Center + huy hiệu `B2B-Ready VAT`.
/// - Trạng thái Hạn mức công nợ trả sau B2B (đối soát TGTT / Chuyển khoản NH — KHÔNG có Ví).
/// - Tách bạch chi phí công ty trả sau vs phần phụ trội cá nhân.
/// - Tuân thủ xác thực cá nhân BR-01 + 16+ điểm bàn giao / Chìa khóa số Tier-2.
/// - Chống tràn (overflow-safe) ở chiều rộng 344px, cỡ chữ 1.35x, Sáng/Tối, VI/EN.
class B2bDriverTripCard extends StatelessWidget {
  const B2bDriverTripCard({
    required this.bookingCode,
    required this.companyName,
    required this.companyTaxCode,
    required this.costCenterCode,
    required this.costCenterName,
    required this.vehicleTitle,
    required this.licensePlate,
    required this.vatReadinessTier,
    required this.tripStatus,
    required this.scheduleLabel,
    required this.pickupLocation,
    required this.corporateBilledAmount,
    required this.personalExcessAmount,
    required this.creditAvailableAmount,
    required this.creditLimitAmount,
    required this.personalKycVerified,
    required this.hasTier2DigitalKey,
    this.handoverPointsCaptured = 0,
    this.localeCode = 'vi',
    this.onStartHandover,
    this.onOpenDigitalKey,
    super.key,
  });

  factory B2bDriverTripCard.fromTrip(
    B2bAssignedTrip trip, {
    required CorporateCreditSummary creditSummary,
    required bool personalKycVerified,
    required String scheduleLabel,
    String localeCode = 'vi',
    VoidCallback? onStartHandover,
    VoidCallback? onOpenDigitalKey,
    Key? key,
  }) {
    return B2bDriverTripCard(
      key: key,
      bookingCode: trip.bookingCode,
      companyName: trip.companyName,
      companyTaxCode: trip.companyTaxCode,
      costCenterCode: trip.costCenterCode,
      costCenterName: trip.costCenterName,
      vehicleTitle: trip.vehicleTitle,
      licensePlate: trip.licensePlate,
      vatReadinessTier: trip.vatReadinessTier,
      tripStatus: trip.status,
      scheduleLabel: scheduleLabel,
      pickupLocation: trip.pickupLocation,
      corporateBilledAmount: trip.corporateBilledAmount,
      personalExcessAmount: trip.personalExcessAmount,
      creditAvailableAmount: creditSummary.availableCredit,
      creditLimitAmount: creditSummary.creditLimit,
      personalKycVerified: personalKycVerified,
      hasTier2DigitalKey: trip.hasTier2DigitalKey,
      handoverPointsCaptured: trip.handoverPointsCaptured,
      localeCode: localeCode,
      onStartHandover: onStartHandover,
      onOpenDigitalKey: onOpenDigitalKey,
    );
  }

  final String bookingCode;
  final String companyName;
  final String companyTaxCode;
  final String costCenterCode;
  final String costCenterName;
  final String vehicleTitle;
  final String licensePlate;
  final B2bVatReadinessTier vatReadinessTier;
  final B2bTripStatus tripStatus;
  final String scheduleLabel;
  final String pickupLocation;
  final Money corporateBilledAmount;
  final Money personalExcessAmount;
  final Money creditAvailableAmount;
  final Money creditLimitAmount;
  final bool personalKycVerified;
  final bool hasTier2DigitalKey;
  final int handoverPointsCaptured;
  final String localeCode;
  final VoidCallback? onStartHandover;
  final VoidCallback? onOpenDigitalKey;

  bool get _isEn => localeCode.toLowerCase().startsWith('en');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final vatReady = vatReadinessTier.isVatReady;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    costCenterCode,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: vatReady
                        ? scheme.tertiaryContainer
                        : scheme.errorContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    vatReady
                        ? (_isEn ? 'B2B-Ready VAT' : 'B2B-Ready · Xuất VAT')
                        : (_isEn ? 'No VAT' : 'Không xuất VAT'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: vatReady
                          ? scheme.onTertiaryContainer
                          : scheme.onErrorContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (hasTier2DigitalKey)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _isEn ? 'Tier-2 Digital Key' : 'Chìa khóa số Tier-2',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSecondaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '$bookingCode · $vehicleTitle',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$licensePlate · $scheduleLabel',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$companyName (MST $companyTaxCode) · $costCenterName',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _SplitRow(
                    label: _isEn
                        ? 'Corporate Postpaid (VAT)'
                        : 'Công ty trả sau (Xuất VAT)',
                    value: corporateBilledAmount.format(),
                    highlightColor: scheme.primary,
                  ),
                  const SizedBox(height: 4),
                  _SplitRow(
                    label: _isEn
                        ? 'Personal Excess (TGTT)'
                        : 'Phụ trội cá nhân (TGTT)',
                    value: personalExcessAmount.format(),
                    highlightColor: personalExcessAmount.amount > 0
                        ? scheme.error
                        : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 4),
                  _SplitRow(
                    label: _isEn
                        ? 'Corp Credit Available'
                        : 'Hạn mức công nợ khả dụng',
                    value:
                        '${creditAvailableAmount.formatCompact()} / ${creditLimitAmount.formatCompact()}',
                    highlightColor: scheme.onSurface,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                _InfoBadge(
                  icon: personalKycVerified
                      ? Icons.verified_user_outlined
                      : Icons.fingerprint_outlined,
                  label: personalKycVerified
                      ? (_isEn
                            ? 'Personal KYC BR-01 OK'
                            : 'eKYC cá nhân BR-01 đạt')
                      : (_isEn
                            ? 'Personal KYC BR-01 Required'
                            : 'Cần eKYC cá nhân BR-01'),
                ),
                _InfoBadge(
                  icon: Icons.fact_check_outlined,
                  label: _isEn
                      ? 'Handover $handoverPointsCaptured/16+ pt'
                      : 'Bàn giao $handoverPointsCaptured/16+ điểm',
                ),
                _InfoBadge(
                  icon: Icons.location_on_outlined,
                  label: pickupLocation,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _isEn ? tripStatus.labelEn : tripStatus.labelVi,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
            if (onStartHandover != null ||
                onOpenDigitalKey != null) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  if (onStartHandover != null)
                    FilledButton.tonalIcon(
                      onPressed: onStartHandover,
                      icon: const Icon(Icons.camera_alt_outlined, size: 16),
                      label: Text(
                        tripStatus == B2bTripStatus.inTrip
                            ? (_isEn
                                  ? '16+ pt Check-out'
                                  : 'Check-out 16+ điểm')
                            : (_isEn ? '16+ pt Check-in' : 'Check-in 16+ điểm'),
                      ),
                    ),
                  if (onOpenDigitalKey != null && hasTier2DigitalKey)
                    OutlinedButton.icon(
                      onPressed: onOpenDigitalKey,
                      icon: const Icon(Icons.vpn_key_outlined, size: 16),
                      label: Text(
                        _isEn ? 'Tier-2 Digital Key' : 'Mở Chìa khóa số',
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
}

class _SplitRow extends StatelessWidget {
  const _SplitRow({
    required this.label,
    required this.value,
    required this.highlightColor,
  });

  final String label;
  final String value;
  final Color highlightColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: highlightColor,
          ),
        ),
      ],
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: theme.colorScheme.primary),
          const SizedBox(width: 4),
          Flexible(child: Text(label, style: theme.textTheme.labelSmall)),
        ],
      ),
    );
  }
}
