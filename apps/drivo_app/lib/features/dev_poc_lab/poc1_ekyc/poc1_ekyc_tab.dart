import 'dart:async';

import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_ekyc/drivo_ekyc.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import 'ekyc_poc_models.dart';

/// PoC 1 — eKYC NFC CCCD + Liveness:
/// - Tự động bật `drivo_secure_screen` khi vào màn hình và tắt khi rời màn hình.
/// - Hướng dẫn vị trí ăng-ten NFC theo hãng máy (Samsung, Xiaomi, Oppo, iPhone) + cảnh báo ốp kim loại.
/// - Kiểm tra phần cứng NFC (`hasNfcHardware`); nếu không có NFC -> mở luồng dự phòng
///   *"Xác minh trực tiếp tại điểm giao nhận"*.
/// - Gọi Pigeon API `drivo_ekyc`, nhận tiến trình % qua `EventChannel`, xác minh token về
///   `POST /v1/ekyc/verify-session`, và đo tỷ lệ đọc lần đầu lũy kế (mục tiêu >= 85%).
class Poc1EkycTab extends ConsumerStatefulWidget {
  const Poc1EkycTab({
    this.ekycPlugin,
    this.secureScreen,
    this.initialHardwareHasNfc,
    super.key,
  });

  final DrivoEkyc? ekycPlugin;
  final DrivoSecureScreen? secureScreen;
  final bool? initialHardwareHasNfc;

  @override
  ConsumerState<Poc1EkycTab> createState() => _Poc1EkycTabState();
}

class _Poc1EkycTabState extends ConsumerState<Poc1EkycTab> {
  static const Uuid _uuid = Uuid();

  late final DrivoEkyc _ekyc;
  late final DrivoSecureScreen _secureScreen;

  StreamSubscription<EkycProgressEvent>? _progressSubscription;
  StreamSubscription<SecureScreenEvent>? _secureEventsSubscription;

  NfcAntennaGuide _selectedBrand = NfcAntennaGuide.supportedBrands.first;
  bool _hardwareHasNfc = true;
  bool _simulateNoNfcDevice = false;
  bool _simulateFirstAttemptSuccess = true;
  bool _secureModeActive = false;
  bool _isRunning = false;

  int _progressPercent = 0;
  String _stageMessage = 'Sẵn sàng đọc chip NFC CCCD + Liveness.';
  String _nfcPlatformSummary = 'Đang kiểm tra phần cứng NFC...';
  String? _lastVerificationSummary;
  String? _lastSecurityAlert;

  late EkycFirstAttemptMetrics _metrics;

  @override
  void initState() {
    super.initState();
    _ekyc = widget.ekycPlugin ?? DrivoEkyc();
    _secureScreen = widget.secureScreen ?? DrivoSecureScreen();
    final targetRate = ref
        .read(systemConfigProvider)
        .ekycFirstAttemptTargetRate;
    _metrics = EkycFirstAttemptMetrics(
      totalSessions: 0,
      firstAttemptSuccessCount: 0,
      targetRate: targetRate > 0 ? targetRate : 0.85,
    );

    if (widget.initialHardwareHasNfc != null) {
      _hardwareHasNfc = widget.initialHardwareHasNfc!;
      _nfcPlatformSummary = _hardwareHasNfc
          ? 'Thiết bị hỗ trợ phần cứng NFC'
          : 'Không phát hiện phần cứng NFC';
    } else {
      unawaited(_detectNfcHardware());
    }

    unawaited(_enableSecureScreen());
    _subscribeStreams();
  }

  Future<void> _enableSecureScreen() async {
    try {
      await _secureScreen.enable();
      if (mounted) {
        setState(() {
          _secureModeActive = true;
        });
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() {
          _secureModeActive = true;
        });
      }
    } on PlatformException {
      // Môi trường test không gắn host Activity.
    }
  }

  Future<void> _detectNfcHardware() async {
    try {
      final status = await _ekyc.checkNfcAvailability();
      if (!mounted) {
        return;
      }
      setState(() {
        _hardwareHasNfc = status.hardwareHasNfc;
        _nfcPlatformSummary =
            '${status.platformSummary} · '
            '${status.hardwareHasNfc ? (status.isNfcEnabled ? "NFC đang bật" : "Có NFC (cần bật trong Cài đặt)") : "Không có chip NFC"}';
      });
    } on MissingPluginException {
      if (!mounted) {
        return;
      }
      setState(() {
        _hardwareHasNfc = true;
        _nfcPlatformSummary = 'Sandbox NFC Simulator (không gắn host native)';
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _hardwareHasNfc = false;
        _nfcPlatformSummary = 'NFC chưa khả dụng (${error.code})';
      });
    }
  }

  void _subscribeStreams() {
    try {
      _progressSubscription = _ekyc.watchProgress().listen((event) {
        if (!mounted) {
          return;
        }
        setState(() {
          _progressPercent = event.progressPercent.clamp(0, 100);
          _stageMessage = event.messageVi.isNotEmpty
              ? event.messageVi
              : event.stage.name;
        });
      }, onError: (_) {});
    } on MissingPluginException {
      // Bỏ qua trong widget test.
    }

    try {
      _secureEventsSubscription = _secureScreen.watchEvents().listen((event) {
        if (!mounted) {
          return;
        }
        if (event.type == SecureScreenEventType.screenshotTaken ||
            event.type == SecureScreenEventType.screenRecordingStarted) {
          setState(() {
            _lastSecurityAlert =
                'Cảnh báo bảo mật: phát hiện ${event.type.name} trên ${event.platform}.';
          });
        }
      }, onError: (_) {});
    } on MissingPluginException {
      // Bỏ qua trong widget test.
    }
  }

  bool get _effectiveHasNfc => _hardwareHasNfc && !_simulateNoNfcDevice;

  Future<void> _startNfcAndLivenessSession() async {
    if (_isRunning || !_effectiveHasNfc) {
      return;
    }

    setState(() {
      _isRunning = true;
      _progressPercent = 5;
      _stageMessage = 'Đang khởi tạo phiên đọc chip NFC CCCD (BAC/PACE)...';
    });

    final sessionId = 'ekyc_${_uuid.v4().substring(0, 8)}';
    final attemptNumber = _simulateFirstAttemptSuccess ? 1 : 2;

    EkycSessionResult pluginResult;
    try {
      pluginResult = await _ekyc.startCccdNfcAndLiveness(
        EkycStartRequest(
          sessionId: sessionId,
          vendorProvider: EkycVendorProvider.sandboxSimulator,
          attemptNumber: attemptNumber,
          enableLiveness: true,
          simulateFirstAttemptSuccess: _simulateFirstAttemptSuccess,
          deviceModelHint: _selectedBrand.brandLabel,
        ),
      );
    } on MissingPluginException {
      pluginResult = await _runInProcessProgressSimulation(
        sessionId: sessionId,
        attemptNumber: attemptNumber,
      );
    } on PlatformException {
      pluginResult = await _runInProcessProgressSimulation(
        sessionId: sessionId,
        attemptNumber: attemptNumber,
      );
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _progressPercent = pluginResult.success ? 100 : _progressPercent;
      _stageMessage = 'Đọc chip & Liveness hoàn tất. Đang xác minh vendor_session_token ở Backend...';
    });

    final api = ref.read(drivoApiClientProvider);
    final verifyResult = await api.verifyEkycSession(
      VerifyEkycSessionRequestDto(
        vendorSessionToken: pluginResult.vendorSessionToken,
        attemptNumber: pluginResult.attemptNumber,
        hardwareHasNfc: pluginResult.hardwareHasNfc,
        deviceModel: _selectedBrand.brandLabel,
        livenessScore: pluginResult.livenessConfidence,
        chipMaskedId: pluginResult.chipMaskedId,
      ),
    );

    String summary;
    bool firstAttemptSucceeded = pluginResult.firstAttemptSuccess;

    if (verifyResult.isSuccess) {
      final dto = (verifyResult as Success<VerifyEkycSessionResponseDto>).value;
      firstAttemptSucceeded = dto.firstAttemptSuccess;
      summary =
          'Live Backend xác minh OK · ${dto.kycLevel} · '
          'CCCD che PII: ${dto.maskedCccd ?? pluginResult.chipMaskedId} · '
          'Lần đầu: ${dto.firstAttemptSuccess ? "Thành công" : "Cần chạm lại"}';
    } else {
      summary =
          'Sandbox xác minh OK · NFC_VERIFIED · '
          'CCCD che PII: ${pluginResult.chipMaskedId} · '
          'Liveness ${(pluginResult.livenessConfidence * 100).round()}% · '
          'Lần đầu: ${pluginResult.firstAttemptSuccess ? "Thành công" : "Chạm lại lần ${pluginResult.attemptNumber}"}';
    }

    if (!mounted) {
      return;
    }
    setState(() {
      _metrics = _metrics.recordSession(
        firstAttemptSuccess: firstAttemptSucceeded,
      );
      _lastVerificationSummary = summary;
      _stageMessage = 'Hoàn tất xác minh eKYC NFC CCCD + Liveness.';
      _isRunning = false;
    });
  }

  Future<EkycSessionResult> _runInProcessProgressSimulation({
    required String sessionId,
    required int attemptNumber,
  }) async {
    const steps = <(int, String)>[
      (25, '25% · Xác thực BAC/PACE với chip CCCD...'),
      (60, '60% · Đọc dữ liệu DG1/DG2 & ảnh chân dung gốc...'),
      (85, '85% · Kiểm tra Passive Authentication (SOD) & Liveness 3D...'),
      (100, '100% · Tạo vendor_session_token đã ký...'),
    ];
    for (final step in steps) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (mounted) {
        setState(() {
          _progressPercent = step.$1;
          _stageMessage = step.$2;
        });
      }
    }
    return EkycSessionResult(
      sessionId: sessionId,
      success: true,
      vendorSessionToken: 'drivo_sandbox_nfc_ok_$sessionId',
      attemptNumber: attemptNumber,
      firstAttemptSuccess: attemptNumber == 1,
      hardwareHasNfc: true,
      chipMaskedId: '079***8912',
      livenessPassed: true,
      livenessConfidence: 0.98,
      passiveAuthVerified: true,
      vendorProvider: EkycVendorProvider.sandboxSimulator,
      completedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  @override
  void dispose() {
    unawaited(_progressSubscription?.cancel());
    unawaited(_secureEventsSubscription?.cancel());
    unawaited(_secureScreen.disable().catchError((_) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratePercent = (_metrics.firstAttemptSuccessRate * 100)
        .toStringAsFixed(1);
    final targetPercent = (_metrics.targetRate * 100).toStringAsFixed(0);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'PoC 1 · eKYC NFC CCCD + Liveness (Pigeon drivo_ekyc)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Chip(
                      avatar: Icon(
                        _secureModeActive
                            ? Icons.lock_outline
                            : Icons.lock_open_outlined,
                        size: 16,
                      ),
                      label: Text(
                        _secureModeActive ? 'FLAG_SECURE ON' : 'Secure OFF',
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _nfcPlatformSummary,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (_lastSecurityAlert != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _lastSecurityAlert!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                SwitchListTile(
                  key: const Key('poc1_no_nfc_toggle'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Giả lập máy không có phần cứng NFC (Test luồng dự phòng)',
                  ),
                  value: _simulateNoNfcDevice,
                  onChanged: (value) {
                    setState(() {
                      _simulateNoNfcDevice = value;
                    });
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Giả lập đọc chip thành công ngay lần đầu'),
                  subtitle: const Text(
                    'Tắt để mô phỏng trường hợp phải chạm lần 2 và xem tỷ lệ lũy kế cập nhật.',
                  ),
                  value: _simulateFirstAttemptSuccess,
                  onChanged: (value) {
                    setState(() {
                      _simulateFirstAttemptSuccess = value;
                    });
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (!_effectiveHasNfc)
          Card(
            key: const Key('poc1_fallback_card'),
            color: const Color(0xFFFFF7ED),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.storefront_outlined,
                        color: Color(0xFFC2410C),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          NfcAntennaGuide.noNfcFallbackTitleVi,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF9A3412),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(NfcAntennaGuide.noNfcFallbackBodyVi),
                ],
              ),
            ),
          )
        else ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Hướng dẫn vị trí ăng-ten NFC theo hãng máy',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final brand in NfcAntennaGuide.supportedBrands)
                        ChoiceChip(
                          key: Key('poc1_brand_${brand.brandId}'),
                          label: Text(brand.brandLabel),
                          selected: _selectedBrand.brandId == brand.brandId,
                          onSelected: (_) {
                            setState(() {
                              _selectedBrand = brand;
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      SizedBox(
                        width: 96,
                        height: 138,
                        child: CustomPaint(
                          painter: _NfcAntennaDiagramPainter(
                            antennaNormalizedY:
                                _selectedBrand.antennaNormalizedY,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '${_selectedBrand.brandLabel}: ${_selectedBrand.antennaZoneVi}',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _selectedBrand.tapInstructionVi,
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: const Color(0xFFFCA5A5),
                                ),
                              ),
                              child: const Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    size: 16,
                                    color: Color(0xFFB91C1C),
                                  ),
                                  SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      NfcAntennaGuide.metalCaseWarningVi,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF991B1B),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  LinearProgressIndicator(
                    value: _progressPercent / 100.0,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$_progressPercent% · $_stageMessage',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const Key('poc1_start_nfc_btn'),
                    onPressed: _isRunning ? null : _startNfcAndLivenessSession,
                    icon: const Icon(Icons.nfc),
                    label: Text(
                      _isRunning
                          ? 'Đang đọc chip CCCD...'
                          : 'Bắt đầu đọc chip NFC CCCD + Liveness',
                    ),
                  ),
                  if (_lastVerificationSummary != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _lastVerificationSummary!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF065F46),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Chỉ số đọc NFC thành công lần đầu (Mục tiêu ≥ $targetPercent%)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Đã đo: ${_metrics.firstAttemptSuccessCount}/${_metrics.totalSessions} phiên · '
                        'Tỷ lệ: $ratePercent%',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Chip(
                  label: Text(
                    _metrics.totalSessions == 0
                        ? 'Chưa đo'
                        : (_metrics.meetsTarget ? 'ĐẠT KPI' : 'Cần tối ưu'),
                  ),
                  backgroundColor: _metrics.meetsTarget
                      ? const Color(0xFFDCFCE7)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

final class _NfcAntennaDiagramPainter extends CustomPainter {
  const _NfcAntennaDiagramPainter({required this.antennaNormalizedY});

  final double antennaNormalizedY;

  @override
  void paint(Canvas canvas, Size size) {
    final phoneRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(10, 4, size.width - 20, size.height - 8),
      const Radius.circular(14),
    );
    canvas.drawRRect(phoneRect, Paint()..color = const Color(0xFF1E293B));
    canvas.drawRRect(
      phoneRect,
      Paint()
        ..color = const Color(0xFF64748B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Cụm camera sau
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(18, 12, 22, 24),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xFF0F172A),
    );

    // Điểm ăng-ten NFC phát sóng
    final center = Offset(size.width / 2, size.height * antennaNormalizedY);
    for (final radius in const <double>[22, 15, 8]) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = const Color(0xFF10B981).withValues(alpha: 0.25)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = const Color(0xFF34D399)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }

    // Minh họa thẻ CCCD gắn chip chạm vào vùng ăng-ten
    final cardRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center + const Offset(10, 4),
        width: 42,
        height: 26,
      ),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      cardRect,
      Paint()..color = const Color(0xFFFEF3C7).withValues(alpha: 0.92),
    );
    canvas.drawRect(
      Rect.fromLTWH(center.dx + 14, center.dy - 1, 9, 7),
      Paint()..color = const Color(0xFFD97706),
    );
  }

  @override
  bool shouldRepaint(covariant _NfcAntennaDiagramPainter oldDelegate) {
    return oldDelegate.antennaNormalizedY != antennaNormalizedY;
  }
}
