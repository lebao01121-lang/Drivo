import 'package:drivo_core/drivo_core.dart';
import 'package:material_ui/material_ui.dart';

/// Thẻ tóm tắt Biên bản Bàn giao số hóa 16+ điểm (dùng chung cho Check-in/Check-out
/// và kiểm thử Alchemist Golden Test ở cả `vi`/`en`, sáng/tối, cỡ chữ lớn).
class DrivoHandoverSummaryCard extends StatelessWidget {
  const DrivoHandoverSummaryCard({
    required this.bookingCode,
    required this.handoverTypeLabel,
    required this.capturedPoints,
    required this.requiredPoints,
    required this.odoKm,
    required this.energyLabel,
    required this.sha256Preview,
    required this.serverTimestampLabel,
    required this.isMockedGps,
    this.totalSurcharge = Money.zero,
    this.depositRefundNow,
    this.localeCode = 'vi',
    super.key,
  });

  final String bookingCode;
  final String handoverTypeLabel;
  final int capturedPoints;
  final int requiredPoints;
  final int odoKm;
  final String energyLabel;
  final String sha256Preview;
  final String serverTimestampLabel;
  final bool isMockedGps;
  final Money totalSurcharge;
  final Money? depositRefundNow;
  final String localeCode;

  bool get _en => localeCode.toLowerCase() == 'en';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final complete = capturedPoints >= requiredPoints;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _en
                        ? 'Handover Report · $bookingCode'
                        : 'Biên bản bàn giao · $bookingCode',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _HandoverPill(
                  label: handoverTypeLabel,
                  backgroundColor: colors.secondaryContainer,
                  foregroundColor: colors.onSecondaryContainer,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                _HandoverPill(
                  icon: complete
                      ? Icons.verified_outlined
                      : Icons.camera_alt_outlined,
                  label: _en
                      ? '$capturedPoints/$requiredPoints WORM photos'
                      : '$capturedPoints/$requiredPoints ảnh WORM',
                  backgroundColor: colors.primaryContainer.withValues(
                    alpha: 0.45,
                  ),
                  foregroundColor: colors.onSurface,
                ),
                _HandoverPill(
                  icon: isMockedGps
                      ? Icons.warning_amber_rounded
                      : Icons.gps_fixed,
                  label: isMockedGps
                      ? (_en ? 'MOCK GPS flagged' : 'Cảnh báo MOCK GPS')
                      : (_en ? 'GPS verified' : 'GPS hợp lệ'),
                  backgroundColor: isMockedGps
                      ? colors.errorContainer
                      : colors.primaryContainer.withValues(alpha: 0.35),
                  foregroundColor: isMockedGps ? colors.error : colors.primary,
                ),
              ],
            ),
            const Divider(height: 20),
            Text(
              'ODO: $odoKm km · $energyLabel',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${_en ? "Server time" : "Giờ máy chủ"}: $serverTimestampLabel',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'SHA-256 WORM: $sha256Preview',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            if (depositRefundNow != null) ...<Widget>[
              const Divider(height: 18),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _en ? 'Capped surcharges' : 'Phụ phí có trần',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  Text(
                    totalSurcharge.format(withSpace: false),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _en ? 'Immediate deposit refund' : 'Hoàn cọc ngay',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    depositRefundNow!.format(withSpace: false),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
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

class _HandoverPill extends StatelessWidget {
  const _HandoverPill({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: foregroundColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: foregroundColor, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
