import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../app/env/app_env.dart';
import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import '../../../core/realtime/spki_pinned_websocket_connector.dart';
import 'payment_poc_controller.dart';

/// PoC 4 — Thanh toán Sandbox TGTT End-to-End:
/// - Bật `drivo_secure_screen` (FLAG_SECURE / che App Switcher) khi hiển thị VietQR.
/// - Deep Link (`app_links`) `drivo://payment/return?orderId=...` chỉ chuyển sang
///   *"Đang chờ xác nhận đối soát từ TGTT"* (KHÔNG bao giờ tự đổi `CONFIRMED`).
/// - Chỉ IPN HMAC server-to-server -> sổ cái kép -> WebSocket `/ws` mới xác nhận `CONFIRMED`.
class Poc4PaymentTab extends ConsumerStatefulWidget {
  const Poc4PaymentTab({
    this.secureScreen,
    this.enablePlatformStreams = true,
    super.key,
  });

  final DrivoSecureScreen? secureScreen;
  final bool enablePlatformStreams;

  @override
  ConsumerState<Poc4PaymentTab> createState() => _Poc4PaymentTabState();
}

class _Poc4PaymentTabState extends ConsumerState<Poc4PaymentTab> {
  late final DrivoSecureScreen _secureScreen;
  late final PaymentPocMachine _machine;

  StreamSubscription<Uri>? _deepLinkSubscription;
  WebSocketChannel? _wsChannel;
  StreamSubscription<Object?>? _wsSubscription;

  bool _secureModeActive = false;
  PaymentPocState _state = const PaymentPocState(
    mode: PaymentPocMode.localSandbox,
    stage: PaymentPocUiStage.idle,
    bookingStatus: BookingStatus.pendingPayment,
  );

  @override
  void initState() {
    super.initState();
    _secureScreen = widget.secureScreen ?? DrivoSecureScreen();
    _machine = PaymentPocMachine(apiClient: ref.read(drivoApiClientProvider));
    unawaited(_setSecureScreen(true));
    if (widget.enablePlatformStreams) {
      _listenDeepLinks();
    }
  }

  Future<void> _setSecureScreen(bool enabled) async {
    try {
      await _secureScreen.setSecureModeEnabled(enabled);
      if (mounted) {
        setState(() {
          _secureModeActive = enabled;
        });
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() {
          _secureModeActive = enabled;
        });
      }
    } on PlatformException {
      // Bỏ qua lỗi plugin trong môi trường test không gắn Activity.
    }
  }

  void _listenDeepLinks() {
    try {
      final appLinks = AppLinks();
      _deepLinkSubscription = appLinks.uriLinkStream.listen((uri) {
        if (!mounted) {
          return;
        }
        setState(() {
          _state = _machine.handleReturnDeepLink(_state, uri);
        });
      }, onError: (_) {});
    } on MissingPluginException {
      // Không có AppLinks platform channel trong unit/widget test.
    } catch (_) {
      // Bỏ qua an toàn.
    }
  }

  Future<void> _connectWebSocket(String bookingId) async {
    await _closeWebSocket();
    if (!widget.enablePlatformStreams || !mounted) {
      return;
    }
    final env = ref.read(appEnvProvider);
    final localWs = ref.read(localWsUrlProvider);
    final baseWs = env.isDev && localWs.isNotEmpty ? localWs : env.wsUrl;
    if (baseWs.isEmpty) {
      return;
    }

    try {
      final uri = Uri.parse('$baseWs?bookingId=$bookingId');
      final connector = ref.read(spkiPinnedWebSocketConnectorProvider);
      final channel = await connector.connect(uri);
      if (!mounted) {
        await channel.sink.close();
        return;
      }
      _wsChannel = channel;
      _wsSubscription = channel.stream.listen(
        (message) {
          if (!mounted) {
            return;
          }
          final updated = _machine.handleWebSocketPayload(_state, message);
          if (updated != null) {
            setState(() {
              _state = updated.copyWith(wsConnected: true);
            });
          }
        },
        onError: (_) {
          if (mounted) {
            setState(() {
              _state = _state.copyWith(wsConnected: false);
            });
          }
        },
      );
      if (mounted) {
        setState(() {
          _state = _state.copyWith(wsConnected: true);
        });
      }
    } catch (_) {
      // Backend cục bộ chưa mở WS: vẫn vận hành mượt bằng Local Sandbox.
    }
  }

  Future<void> _closeWebSocket() async {
    await _wsSubscription?.cancel();
    _wsSubscription = null;
    await _wsChannel?.sink.close();
    _wsChannel = null;
  }

  Future<void> _createBookingAndQr() async {
    if (_state.isBusy) {
      return;
    }
    setState(() {
      _state = _state.copyWith(isBusy: true);
    });
    final config = ref.read(systemConfigProvider);
    // Giá mẫu 1 xe từ catalog sandbox (tính toán thuế/phí/cọc dùng 100% SystemConfig).
    final nextState = await _machine.createTestBookingAndIntent(
      config: config,
      sampleVehicleDailyRateVnd: 900000,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _state = nextState.copyWith(isBusy: false);
    });
    if (nextState.bookingId != null &&
        nextState.mode == PaymentPocMode.liveBackend) {
      unawaited(_connectWebSocket(nextState.bookingId!));
    }
  }

  void _simulateWalletDeepLinkReturn() {
    final intent = _state.paymentIntent;
    if (intent == null) {
      return;
    }
    final uri = Uri.parse(intent.returnDeepLink);
    setState(() {
      _state = _machine.handleReturnDeepLink(_state, uri);
    });
  }

  Future<void> _triggerServerToServerIpn() async {
    if (_state.isBusy) {
      return;
    }
    setState(() {
      _state = _state.copyWith(isBusy: true);
    });
    final nextState = await _machine.triggerVerifiedServerIpn(_state);
    if (!mounted) {
      return;
    }
    setState(() {
      _state = nextState.copyWith(isBusy: false);
    });
  }

  @override
  void dispose() {
    unawaited(_deepLinkSubscription?.cancel());
    unawaited(_closeWebSocket());
    unawaited(_secureScreen.disable().catchError((_) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final config = ref.watch(systemConfigProvider);
    final intent = _state.paymentIntent;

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
                        'PoC 4 · Thanh toán TGTT E2E (VietQR · App Links · HMAC IPN · WS)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Chip(
                      label: Text(
                        _state.mode == PaymentPocMode.liveBackend
                            ? 'Live Backend'
                            : 'Local Sandbox',
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    Chip(
                      avatar: Icon(
                        _secureModeActive
                            ? Icons.verified_user_outlined
                            : Icons.shield_outlined,
                        size: 16,
                      ),
                      label: Text(
                        _secureModeActive
                            ? 'FLAG_SECURE đang bật'
                            : 'Chế độ bảo vệ màn hình',
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    Chip(
                      label: Text(
                        'Trạng thái: ${_state.bookingStatus.apiValue}',
                      ),
                      backgroundColor:
                          _state.bookingStatus == BookingStatus.confirmed
                          ? const Color(0xFFDCFCE7)
                          : const Color(0xFFFEF3C7),
                      visualDensity: VisualDensity.compact,
                    ),
                    Chip(
                      label: Text(
                        'Giữ lịch: ${config.bookingHoldTtlMinutes}p · '
                        'Cọc đặt: ${(config.bookingDepositRate * 100).round()}%',
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  key: const Key('poc4_status_banner'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _state.bookingStatus == BookingStatus.confirmed
                        ? const Color(0xFF0E7C66).withValues(alpha: 0.14)
                        : theme.colorScheme.secondaryContainer.withValues(
                            alpha: 0.45,
                          ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _state.statusBanner,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    FilledButton.icon(
                      key: const Key('poc4_create_booking_btn'),
                      onPressed: _state.isBusy ? null : _createBookingAndQr,
                      icon: const Icon(Icons.qr_code_2),
                      label: const Text('1. Tạo đơn PENDING_PAYMENT & VietQR'),
                    ),
                    FilledButton.tonalIcon(
                      key: const Key('poc4_simulate_deeplink_btn'),
                      onPressed: _state.canSimulateReturnDeepLink
                          ? _simulateWalletDeepLinkReturn
                          : null,
                      icon: const Icon(Icons.open_in_new),
                      label: const Text(
                        '2. Mở giả lập App Ví & Quay về qua Deep Link',
                      ),
                    ),
                    FilledButton.icon(
                      key: const Key('poc4_trigger_ipn_btn'),
                      onPressed: _state.canTriggerServerIpn && !_state.isBusy
                          ? _triggerServerToServerIpn
                          : null,
                      icon: const Icon(Icons.verified_outlined),
                      label: const Text(
                        '3. Kích hoạt Giả lập TGTT Gửi IPN Server-to-Server',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (intent != null) ...[
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'VietQR Thanh toán qua TGTT · Đơn ${intent.bookingId}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Số tiền giữ chỗ (30%): ${Money.vnd(intent.amountVnd).format()} · '
                    'Tổng chuyến All-in: ${Money.vnd(_state.totalCustomerVnd).format()}',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                      child: QrImageView(
                        data: intent.vietQrPayload,
                        size: 168,
                        backgroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Return Deep Link: ${intent.returnDeepLink}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_state.ledgerLines.isNotEmpty) ...[
          const SizedBox(height: 10),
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
                          'Biên lai Sổ cái kép · ${_state.ledgerJournalId}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Chip(
                        label: Text(
                          _state.isLedgerBalanced
                              ? 'Cân bằng Debit = Credit'
                              : 'Lệch sổ cái',
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final line in _state.ledgerLines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '• ${line.accountCode}: '
                        'Nợ ${Money.vnd(line.debitVnd).format()} | '
                        'Có ${Money.vnd(line.creditVnd).format()} — ${line.memo}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        if (_state.auditTrail.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Nhật ký chuyển trạng thái bất biến (Audit Trail)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final entry in _state.auditTrail)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('• $entry', style: theme.textTheme.bodySmall),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
