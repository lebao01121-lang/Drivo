import 'package:material_ui/material_ui.dart';

import '../domain/passport_kyc_entities.dart';

/// Thẻ định danh Hộ chiếu Quốc tế ICAO 9303 NFC & Kiểm tra bằng lái IDP (V2.0 WS 6),
/// song ngữ `vi`/`en`, tương thích Sáng/Tối và cỡ chữ lớn `1.35x` (xuất cho Alchemist Golden).
class PassportKycCard extends StatelessWidget {
  const PassportKycCard({
    required this.passportMaskedNumber,
    required this.nationalityIso3,
    required this.fullName,
    required this.passiveAuthPassed,
    required this.livenessScore,
    required this.licenseType,
    required this.selfDriveEligible,
    required this.legalExplanation,
    this.localeCode = 'vi',
    this.onBookChauffeurPressed,
    this.onContinueSelfDrivePressed,
    super.key,
  });

  final String passportMaskedNumber;
  final String nationalityIso3;
  final String fullName;
  final bool passiveAuthPassed;
  final double livenessScore;
  final InternationalLicenseType licenseType;
  final bool selfDriveEligible;
  final String legalExplanation;
  final String localeCode;
  final VoidCallback? onBookChauffeurPressed;
  final VoidCallback? onContinueSelfDrivePressed;

  bool get _isEn => localeCode.toLowerCase() == 'en';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      key: const Key('passport_kyc_card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.travel_explore_outlined,
                  color: selfDriveEligible ? colors.primary : colors.error,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _isEn
                            ? 'ICAO 9303 e-Passport & IDP'
                            : 'Hộ chiếu ICAO 9303 & Bằng lái IDP',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$fullName · $passportMaskedNumber ($nationalityIso3)',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                _BadgeChip(
                  icon: Icons.nfc,
                  label: passiveAuthPassed
                      ? (_isEn
                            ? 'NFC Passive Auth OK'
                            : 'Chip NFC Passive Auth OK')
                      : (_isEn ? 'NFC Pending' : 'Chờ đọc NFC'),
                  backgroundColor: colors.primaryContainer,
                  foregroundColor: colors.onPrimaryContainer,
                ),
                _BadgeChip(
                  icon: Icons.face_retouching_natural_outlined,
                  label: 'Liveness ${(livenessScore * 100).round()}%',
                  backgroundColor: colors.secondaryContainer,
                  foregroundColor: colors.onSecondaryContainer,
                ),
                _BadgeChip(
                  icon: selfDriveEligible
                      ? Icons.check_circle_outline
                      : Icons.block_outlined,
                  label: selfDriveEligible
                      ? (_isEn ? 'Self-Drive Unlocked' : 'Mở khóa Tự lái')
                      : (_isEn ? 'Self-Drive Locked' : 'Khóa đặt Tự lái'),
                  backgroundColor: selfDriveEligible
                      ? colors.tertiaryContainer
                      : colors.errorContainer,
                  foregroundColor: selfDriveEligible
                      ? colors.onTertiaryContainer
                      : colors.onErrorContainer,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${_isEn ? 'License' : 'Bằng lái'}: ${licenseType.labelForLocale(localeCode)}',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: selfDriveEligible
                    ? colors.primaryContainer.withValues(alpha: 0.35)
                    : colors.errorContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                legalExplanation,
                key: const Key('passport_kyc_legal_explanation'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: selfDriveEligible
                      ? colors.onSurface
                      : colors.onErrorContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (!selfDriveEligible)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const Key('passport_book_chauffeur_cta_btn'),
                  onPressed: onBookChauffeurPressed,
                  icon: const Icon(Icons.directions_car_filled_outlined),
                  label: Text(
                    _isEn
                        ? 'Book Chauffeur Service'
                        : 'Đặt dịch vụ Xe có tài xế',
                  ),
                ),
              )
            else if (onContinueSelfDrivePressed != null)
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  key: const Key('passport_continue_self_drive_btn'),
                  onPressed: onContinueSelfDrivePressed,
                  icon: const Icon(Icons.verified_outlined),
                  label: Text(
                    _isEn ? 'Continue Self-Drive' : 'Tiếp tục thuê xe tự lái',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: foregroundColor),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: foregroundColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
