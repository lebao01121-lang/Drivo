import 'package:material_ui/material_ui.dart';

/// Thẻ Chìa khóa số Tier-2 (V2.0 WS 1) song ngữ `vi`/`en`, tương thích Sáng/Tối
/// và an toàn không tràn chữ ở cỡ chữ lớn `1.35x` (xuất cho Alchemist Golden).
class DigitalKeyTier2Card extends StatelessWidget {
  const DigitalKeyTier2Card({
    required this.bookingCode,
    required this.vehicleTitle,
    required this.iotBoxId,
    required this.doorLocked,
    required this.hasValidOfflineToken,
    required this.within500mGeofence,
    required this.batteryVolts,
    required this.unlockSlaPercent,
    this.activeFallbackLabel,
    this.offlineReturnStatusLabel,
    this.localeCode = 'vi',
    this.showActionButtons = false,
    this.onUnlockPressed,
    this.onLockPressed,
    super.key,
  });

  final String bookingCode;
  final String vehicleTitle;
  final String iotBoxId;
  final bool doorLocked;
  final bool hasValidOfflineToken;
  final bool within500mGeofence;
  final double batteryVolts;
  final double unlockSlaPercent;
  final String? activeFallbackLabel;
  final String? offlineReturnStatusLabel;
  final String localeCode;
  final bool showActionButtons;
  final VoidCallback? onUnlockPressed;
  final VoidCallback? onLockPressed;

  bool get _isEn => localeCode.toLowerCase() == 'en';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final lowBattery = batteryVolts > 0 && batteryVolts < 11.8;

    return Card(
      key: const Key('digital_key_tier2_card'),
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
                  doorLocked ? Icons.lock_outline : Icons.lock_open_outlined,
                  color: doorLocked ? colors.primary : colors.tertiary,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _isEn
                            ? 'Tier-2 Digital Key · $bookingCode'
                            : 'Chìa khóa số Tier-2 · $bookingCode',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$vehicleTitle · $iotBoxId',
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
                _StatusPill(
                  icon: doorLocked ? Icons.lock : Icons.lock_open,
                  label: doorLocked
                      ? (_isEn ? 'Doors Locked' : 'Cửa đang khóa')
                      : (_isEn ? 'Doors Unlocked' : 'Cửa đã mở'),
                  backgroundColor: doorLocked
                      ? colors.primaryContainer
                      : colors.tertiaryContainer,
                  foregroundColor: doorLocked
                      ? colors.onPrimaryContainer
                      : colors.onTertiaryContainer,
                ),
                _StatusPill(
                  icon: Icons.verified_user_outlined,
                  label: hasValidOfflineToken
                      ? (_isEn
                            ? 'Ed25519 Offline Token'
                            : 'Token Ed25519 sẵn sàng')
                      : (_isEn ? 'Token Refresh Needed' : 'Cần nạp Token'),
                  backgroundColor: colors.secondaryContainer,
                  foregroundColor: colors.onSecondaryContainer,
                ),
                _StatusPill(
                  icon: Icons.bluetooth_connected,
                  label: within500mGeofence
                      ? (_isEn ? 'BLE <= 500m' : 'BLE <= 500m')
                      : (_isEn ? '4G Remote' : '4G từ xa'),
                  backgroundColor: colors.surfaceContainerHighest,
                  foregroundColor: colors.onSurface,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: <Widget>[
                Text(
                  _isEn
                      ? 'Battery: ${batteryVolts.toStringAsFixed(1)}V${lowBattery ? ' (Low)' : ' (OK)'}'
                      : 'Ắc quy: ${batteryVolts.toStringAsFixed(1)}V${lowBattery ? ' (Thấp)' : ' (Ổn định)'}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: lowBattery ? colors.error : colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  _isEn
                      ? 'Unlock SLA: ${unlockSlaPercent.toStringAsFixed(1)}%'
                      : 'SLA mở khóa: ${unlockSlaPercent.toStringAsFixed(1)}%',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            if (activeFallbackLabel != null &&
                activeFallbackLabel!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colors.tertiaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  activeFallbackLabel!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            if (offlineReturnStatusLabel != null &&
                offlineReturnStatusLabel!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  offlineReturnStatusLabel!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            if (showActionButtons ||
                onUnlockPressed != null ||
                onLockPressed != null) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  if (showActionButtons || onUnlockPressed != null)
                    FilledButton.icon(
                      key: const Key('digital_key_card_unlock_btn'),
                      onPressed: onUnlockPressed,
                      icon: const Icon(Icons.lock_open_outlined, size: 18),
                      label: Text(_isEn ? 'Unlock' : 'Mở khóa'),
                    ),
                  if (showActionButtons || onLockPressed != null)
                    FilledButton.tonalIcon(
                      key: const Key('digital_key_card_lock_btn'),
                      onPressed: onLockPressed,
                      icon: const Icon(Icons.lock_outline, size: 18),
                      label: Text(_isEn ? 'Lock' : 'Khóa xe'),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 6),
            Text(
              _isEn
                  ? 'Foreground BLE (neverForLocation) · Zero remote engine cut-off.'
                  : 'Bluetooth foreground (neverForLocation) · Cấm ngắt máy từ xa.',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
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
