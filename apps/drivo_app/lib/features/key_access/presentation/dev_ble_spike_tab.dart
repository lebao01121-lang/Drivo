import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/env/app_env.dart';
import '../application/key_access_notifier.dart';

/// Tab Dev-only BLE Hardware Keystore / Secure Enclave Spike Lab (WS 6).
///
/// TUYỆT ĐỐI chỉ hiển thị trong môi trường `env.isDev` (`/dev/poc-lab`) — ẩn hoàn toàn ở staging/prod;
/// prod không xin quyền Bluetooth và không chứa `flutter_blue_plus`.
class DevBleSpikeTab extends ConsumerWidget {
  const DevBleSpikeTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = ref.watch(appEnvProvider);
    final theme = Theme.of(context);
    if (!env.isDev) {
      return const Center(
        child: Text('Dev BLE Spike Lab chỉ khả dụng trong flavor DEV.'),
      );
    }

    final state = ref.watch(devBleSpikeNotifierProvider);
    final notifier = ref.read(devBleSpikeNotifierProvider.notifier);
    final report = state.report;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Card(
          color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.45),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'V2.0 BLE Keyless Technical Spike (DEV ONLY)',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  '• Sinh cặp khóa ECDSA P-256 phần cứng trong Android Keystore (StrongBox/TEE) hoặc iOS Secure Enclave.\n'
                  '• Khóa riêng tư không bao giờ xuất khỏi phần cứng.\n'
                  '• Xác thực Offline Token (booking + device + vehicle + [start, end]) và chạy chuỗi bắt tay BLE mô phỏng qua plugin drivo_key_access (KHÔNG dùng flutter_blue_plus, prod không xin quyền Bluetooth).',
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const Key('dev_ble_spike_run_btn'),
                  onPressed: state.isRunning
                      ? null
                      : () => unawaited(notifier.executeSpike()),
                  icon: const Icon(Icons.key_outlined),
                  label: Text(
                    state.isRunning
                        ? 'Đang chạy Hardware Keystore & BLE Handshake...'
                        : 'Chạy Hardware Keypair + BLE Challenge-Response Spike',
                  ),
                ),
              ],
            ),
          ),
        ),
        if (state.errorMessage != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            state.errorMessage!,
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ],
        if (report != null) ...<Widget>[
          const SizedBox(height: 12),
          Card(
            key: const Key('dev_ble_spike_result_card'),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Kết quả BLE Spike (${report.handshakeLatencyMs} ms)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('Key Alias: ${report.keyAlias} (${report.algorithm})'),
                  Text(
                    'Backend lưu khóa: ${report.storageBackend} · StrongBox/SE: ${report.backedByStrongBoxOrSecureEnclave}',
                  ),
                  Text('Engine: ${report.bridgeEngineName}'),
                  Text('Offline Token: ${report.offlineTokenSummary}'),
                  Text('Chữ ký Challenge: ${report.challengeSignaturePreview}'),
                  const Divider(height: 16),
                  Text(
                    'Các bước bắt tay hoàn tất: ${report.completedSteps.join(' -> ')}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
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
