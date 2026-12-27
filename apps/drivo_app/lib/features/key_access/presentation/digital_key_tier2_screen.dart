import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/security/security_guard.dart';
import '../application/tier2_digital_key_notifier.dart';
import '../domain/tier2_digital_key_entities.dart';
import 'digital_key_tier2_card.dart';

/// Màn hình Chìa khóa số Tier-2 & Trả xe Offline dưới tầng hầm (`/trips/:bookingId/digital-key`, V2.0 WS 1):
/// - Tự động bật `drivo_secure_screen` (`FLAG_SECURE` / iOS Dynamic Watermark) khi vào màn hình và tắt khi rời màn hình.
/// - Huy chương kết nối BLE/4G [DrivoDigitalKeyRingArtwork] cùng nút Mở khóa / Khóa xe sinh trắc học chuẩn DRIVO.
/// - Biểu ngữ giải thích quyền Bluetooth song ngữ (`neverForLocation`, ZERO vị trí nền) + bán kính 500m foreground.
/// - Dự phòng 3 tầng: L1 BLE/4G -> L2 Keypad OTP -> L3 Hộp khóa khẩn cấp + Kỹ thuật từ xa `<= 5 phút`.
/// - Trả xe Offline dưới tầng hầm: Check-out 16+ điểm + ODO/%SoC -> ký phần cứng + khóa BLE + lưu Drift -> đồng bộ WORM.
class DigitalKeyTier2Screen extends ConsumerStatefulWidget {
  const DigitalKeyTier2Screen({
    required this.bookingId,
    this.vehicleTitle = 'VinFast VF 8 Eco EV',
    this.checkInOdoKm = 24500,
    this.secureScreen,
    super.key,
  });

  final String bookingId;
  final String vehicleTitle;
  final int checkInOdoKm;
  final DrivoSecureScreen? secureScreen;

  @override
  ConsumerState<DigitalKeyTier2Screen> createState() =>
      _DigitalKeyTier2ScreenState();
}

class _DigitalKeyTier2ScreenState extends ConsumerState<DigitalKeyTier2Screen> {
  late final DrivoSecureScreen _secureScreen;
  final TextEditingController _odoCtrl = TextEditingController();
  final TextEditingController _socCtrl = TextEditingController(text: '72');
  int _capturedPoints = 16;
  bool _secureActive = false;

  @override
  void initState() {
    super.initState();
    _secureScreen = widget.secureScreen ?? DrivoSecureScreen();
    unawaited(_setSecure(true));
    _odoCtrl.text = (widget.checkInOdoKm + 120).toString();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        ref
            .read(tier2DigitalKeyNotifierProvider(widget.bookingId).notifier)
            .prefetchTokenAfterContractSign(),
      );
    });
  }

  Future<void> _setSecure(bool enabled) async {
    try {
      await _secureScreen.setSensitiveProtection(
        enabled,
        watermark: enabled
            ? buildSensitiveScreenWatermark(
                screenCode: 'DIGITAL_KEY_BLE',
                sessionTag: widget.bookingId,
              )
            : null,
      );
      if (mounted) {
        setState(() => _secureActive = enabled);
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() => _secureActive = enabled);
      }
    } on PlatformException {
      // Môi trường test không gắn Activity.
    }
  }

  @override
  void dispose() {
    _odoCtrl.dispose();
    _socCtrl.dispose();
    unawaited(_setSecure(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DrivoL10n.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(tier2DigitalKeyNotifierProvider(widget.bookingId));
    final notifier = ref.read(
      tier2DigitalKeyNotifierProvider(widget.bookingId).notifier,
    );
    final localeCode = l10n.locale.languageCode;
    final offlineBundle = state.offlineReturnBundle;

    final String? offlineReturnBadge = offlineBundle == null
        ? null
        : offlineBundle.syncedToWorm
        ? l10n.digitalKeyOfflineReturnSyncedBadge
        : l10n.digitalKeyOfflineReturnQueuedBadge;

    final String? fallbackBadge = state.activeFallbackTicket == null
        ? null
        : (l10n.isEnglish
              ? state.activeFallbackTicket!.instructionsEn
              : state.activeFallbackTicket!.instructionsVi);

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
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                l10n.digitalKeyTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: DrivoCheckoutTokens.deepNavy,
                  height: 1.15,
                ),
              ),
              Text(
                '#${widget.bookingId}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: DrivoCheckoutTokens.mutedGray,
                  height: 1.15,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: DrivoSecureScreenBadge(
                  key: const Key('digital_key_flag_secure_badge'),
                  isActive: _secureActive,
                  label: 'FLAG_SECURE',
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          key: const Key('digital_key_scroll_list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: <Widget>[
            // 1. Huy chương trung tâm DrivoDigitalKeyRingArtwork + nút Mở/Khóa sinh trắc học
            DrivoSectionCard(
              key: const Key('digital_key_hero_card'),
              padding: const EdgeInsets.all(14),
              child: Column(
                children: <Widget>[
                  DrivoDigitalKeyRingArtwork(
                    key: const Key('digital_key_ring_artwork'),
                    isLocked: state.doorLocked,
                    isConnected: state.hasValidOfflineToken,
                    size: 92,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.vehicleTitle,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: DrivoCheckoutTokens.deepNavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: <Widget>[
                      DrivoTripStatusPill(
                        label: state.doorLocked
                            ? (l10n.isEnglish
                                  ? 'Doors Locked'
                                  : 'Cửa đang khóa')
                            : (l10n.isEnglish ? 'Doors Unlocked' : 'Cửa đã mở'),
                        tone: state.doorLocked
                            ? DrivoNoticeTone.info
                            : DrivoNoticeTone.emerald,
                        icon: state.doorLocked
                            ? Icons.lock_rounded
                            : Icons.lock_open_rounded,
                      ),
                      DrivoTripStatusPill(
                        label: state.within500mGeofence
                            ? 'BLE <= 500m (${state.distanceToVehicleMeters.round()}m)'
                            : (l10n.isEnglish ? '4G Remote' : '4G từ xa'),
                        tone: state.within500mGeofence
                            ? DrivoNoticeTone.emerald
                            : DrivoNoticeTone.info,
                        icon: Icons.bluetooth_connected_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: DrivoGradientPillButton(
                          buttonKey: const Key('digital_key_hero_unlock_btn'),
                          height: 42,
                          icon: Icons.fingerprint_rounded,
                          label: l10n.digitalKeyUnlockAction,
                          onPressed: state.isBusy
                              ? null
                              : () => unawaited(
                                  notifier.executeBleCommand(
                                    command: 'unlock',
                                    localizedBiometricReason:
                                        l10n.digitalKeyBiometricPrompt,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('digital_key_hero_lock_btn'),
                          onPressed: state.isBusy
                              ? null
                              : () => unawaited(
                                  notifier.executeBleCommand(
                                    command: 'lock',
                                    localizedBiometricReason:
                                        l10n.digitalKeyBiometricPrompt,
                                  ),
                                ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: DrivoCheckoutTokens.deepNavy,
                            side: const BorderSide(
                              color: DrivoCheckoutTokens.electricTeal,
                              width: 1.3,
                            ),
                            minimumSize: const Size(0, 42),
                            shape: const StadiumBorder(),
                            textStyle: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          icon: const Icon(Icons.lock_outline, size: 17),
                          label: Text(
                            l10n.digitalKeyLockAction,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // 2. Biểu ngữ giải thích quyền Bluetooth & bán kính 500m foreground
            DrivoSectionCard(
              key: const Key('digital_key_ble_rationale_banner'),
              title: l10n.digitalKeyBluetoothRationaleTitle,
              subtitle: l10n.digitalKeyBluetoothRationaleBody,
              icon: Icons.bluetooth_searching_rounded,
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('digital_key_geofence_refresh_btn'),
                  onPressed: state.isBusy
                      ? null
                      : () => unawaited(
                          notifier.checkForegroundGeofenceAndRefresh(
                            userLat: 10.7772,
                            userLng: 106.7011,
                            vehicleLat: 10.7769,
                            vehicleLng: 106.7009,
                          ),
                        ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DrivoCheckoutTokens.deepNavy,
                    side: const BorderSide(
                      color: DrivoCheckoutTokens.electricTeal,
                    ),
                    minimumSize: const Size(double.infinity, 38),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: const Icon(
                    Icons.my_location_outlined,
                    size: 16,
                    color: DrivoCheckoutTokens.electricTealDark,
                  ),
                  label: Text(l10n.digitalKeyRefreshTokenAction),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // 3. Thẻ điều khiển chính nguyên vẹn (Alchemist Golden v20_digital_key_tier2_card)
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x0D0F2336),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Theme(
                data: theme.copyWith(
                  cardTheme: CardThemeData(
                    color: DrivoCheckoutTokens.surfaceWhite,
                    surfaceTintColor: Colors.transparent,
                    elevation: 0,
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(
                        color: DrivoCheckoutTokens.cardBorder,
                      ),
                    ),
                  ),
                ),
                child: DigitalKeyTier2Card(
                  bookingCode: widget.bookingId,
                  vehicleTitle: widget.vehicleTitle,
                  iotBoxId: state.iotBoxId,
                  doorLocked: state.doorLocked,
                  hasValidOfflineToken: state.hasValidOfflineToken,
                  within500mGeofence: state.within500mGeofence,
                  batteryVolts: state.slaHealth.batteryVolts,
                  unlockSlaPercent: state.slaHealth.unlockSuccessRate * 100,
                  activeFallbackLabel: fallbackBadge,
                  offlineReturnStatusLabel: offlineReturnBadge,
                  localeCode: localeCode,
                  showActionButtons: true,
                  onUnlockPressed: state.isBusy
                      ? null
                      : () => unawaited(
                          notifier.executeBleCommand(
                            command: 'unlock',
                            localizedBiometricReason:
                                l10n.digitalKeyBiometricPrompt,
                          ),
                        ),
                  onLockPressed: state.isBusy
                      ? null
                      : () => unawaited(
                          notifier.executeBleCommand(
                            command: 'lock',
                            localizedBiometricReason:
                                l10n.digitalKeyBiometricPrompt,
                          ),
                        ),
                ),
              ),
            ),

            if (state.statusMessage != null) ...<Widget>[
              const SizedBox(height: 8),
              DrivoTrustNoticeBanner(
                tone: DrivoNoticeTone.emerald,
                title: l10n.isEnglish ? 'Keyless Status' : 'Trạng thái khóa số',
                message: state.statusMessage!,
                messageKey: const Key('digital_key_status_message'),
              ),
            ],
            if (state.errorMessage != null) ...<Widget>[
              const SizedBox(height: 8),
              DrivoTrustNoticeBanner(
                tone: DrivoNoticeTone.danger,
                title: l10n.isEnglish ? 'Action Blocked' : 'Cảnh báo kết nối',
                message: state.errorMessage!,
                messageKey: const Key('digital_key_error_message'),
              ),
            ],

            const SizedBox(height: 10),

            // 4. Dự phòng 3 tầng (L1 -> L2 Keypad OTP -> L3 Hộp khóa khẩn cấp + <= 5p Kỹ thuật)
            DrivoSectionCard(
              key: const Key('digital_key_fallback_card'),
              title: l10n.digitalKeyFallbackTitle,
              icon: Icons.layers_outlined,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _fallbackStepRow('L1', l10n.digitalKeyFallbackL1),
                  const SizedBox(height: 4),
                  _fallbackStepRow('L2', l10n.digitalKeyFallbackL2),
                  const SizedBox(height: 4),
                  _fallbackStepRow('L3', l10n.digitalKeyFallbackL3),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      OutlinedButton.icon(
                        key: const Key('digital_key_fallback_l2_btn'),
                        onPressed: state.isBusy
                            ? null
                            : () => unawaited(
                                notifier.escalateFallback(
                                  failedTier: KeylessFallbackTier.l1BleOr4g,
                                  failureReason: 'BLE_SIGNAL_BLOCKED',
                                ),
                              ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: DrivoCheckoutTokens.deepNavy,
                          side: const BorderSide(
                            color: DrivoCheckoutTokens.outlineBorder,
                          ),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        icon: const Icon(Icons.dialpad_outlined, size: 17),
                        label: Text(
                          l10n.isEnglish
                              ? 'L2 Keypad OTP'
                              : 'Dự phòng Tầng 2 (OTP)',
                        ),
                      ),
                      FilledButton.tonalIcon(
                        key: const Key('digital_key_fallback_l3_btn'),
                        onPressed: state.isBusy
                            ? null
                            : () => unawaited(
                                notifier.escalateFallback(
                                  failedTier: KeylessFallbackTier.l2KeypadOtp,
                                  failureReason: 'KEYPAD_UNRESPONSIVE',
                                ),
                              ),
                        style: FilledButton.styleFrom(
                          backgroundColor: DrivoCheckoutTokens.warningAmberBg,
                          foregroundColor: DrivoCheckoutTokens.warningAmberText,
                          shape: const StadiumBorder(
                            side: BorderSide(
                              color: DrivoCheckoutTokens.warningAmberBorder,
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        icon: const Icon(
                          Icons.support_agent_outlined,
                          size: 17,
                        ),
                        label: Text(l10n.digitalKeyEmergencyTechCta),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // 5. Trả xe Offline dưới tầng hầm (16+ điểm -> Ký phần cứng + Khóa BLE -> Drift -> WORM)
            DrivoSectionCard(
              key: const Key('digital_key_offline_return_card'),
              title: l10n.digitalKeyOfflineReturnTitle,
              subtitle: l10n.digitalKeyOfflineReturnSubtitle,
              icon: Icons.garage_outlined,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: const Key('offline_return_odo_field'),
                          controller: _odoCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              DrivoCheckoutTokens.floatingInputDecoration(
                                labelText: 'ODO (km)',
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          key: const Key('offline_return_soc_field'),
                          controller: _socCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              DrivoCheckoutTokens.floatingInputDecoration(
                                labelText: '%SoC / Fuel',
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          l10n.isEnglish
                              ? '16+ pt Check-out photos ready: $_capturedPoints/16'
                              : 'Ảnh Check-out 16+ điểm sẵn sàng: $_capturedPoints/16',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: DrivoCheckoutTokens.deepNavy,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _capturedPoints = _capturedPoints == 16 ? 18 : 16;
                          });
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: DrivoCheckoutTokens.electricTealDark,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          l10n.isEnglish
                              ? 'Toggle 16/18 pts'
                              : 'Đổi 16/18 điểm',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DrivoGradientPillButton(
                    buttonKey: const Key('offline_return_sign_lock_btn'),
                    height: 44,
                    icon: Icons.verified_outlined,
                    label: l10n.digitalKeyOfflineReturnCta,
                    onPressed: state.isBusy
                        ? null
                        : () {
                            final odo =
                                int.tryParse(_odoCtrl.text.trim()) ??
                                widget.checkInOdoKm;
                            final soc = double.tryParse(_socCtrl.text.trim());
                            unawaited(
                              notifier.executeOfflineBasementReturn(
                                capturedPointCount: _capturedPoints,
                                checkInOdoKm: widget.checkInOdoKm,
                                checkOutOdoKm: odo,
                                evSocPercent: soc,
                              ),
                            );
                          },
                  ),
                  if (offlineBundle != null &&
                      !offlineBundle.syncedToWorm) ...<Widget>[
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      key: const Key('offline_return_sync_worm_btn'),
                      onPressed: state.isBusy
                          ? null
                          : () =>
                                unawaited(notifier.syncOfflineBasementReturn()),
                      style: FilledButton.styleFrom(
                        backgroundColor: DrivoCheckoutTokens.iceTintBg,
                        foregroundColor: DrivoCheckoutTokens.deepNavy,
                        minimumSize: const Size(double.infinity, 42),
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                      label: Text(l10n.digitalKeyOfflineReturnSyncCta),
                    ),
                  ],
                  if (offlineBundle != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: DrivoCheckoutTokens.emeraldSoftBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: DrivoCheckoutTokens.emeraldSoftBorder,
                        ),
                      ),
                      child: Text(
                        'SHA-256: ${offlineBundle.payloadSha256.substring(0, 16)}... · '
                        'Monotonic: ${offlineBundle.monotonicTimestampMs} · '
                        'WORM: ${offlineBundle.syncedToWorm ? "SYNCED" : "QUEUED_DRIFT"}',
                        key: const Key('offline_return_bundle_summary'),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: DrivoCheckoutTokens.emeraldDark,
                        ),
                      ),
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

  Widget _fallbackStepRow(String tierTag, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: DrivoCheckoutTokens.iceTintBg,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFF99E2EE)),
          ),
          child: Text(
            tierTag,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.electricTealDark,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            description,
            style: const TextStyle(
              fontSize: 12,
              color: DrivoCheckoutTokens.bodyDark,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
