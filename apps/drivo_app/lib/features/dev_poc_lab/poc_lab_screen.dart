import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/env/app_env.dart';
import '../../../core/config/system_config_provider.dart';
import '../key_access/presentation/dev_ble_spike_tab.dart';
import 'poc1_ekyc/poc1_ekyc_tab.dart';
import 'poc2_map/poc2_map_tab.dart';
import 'poc3_handover/poc3_handover_tab.dart';
import 'poc4_payment/poc4_payment_tab.dart';

/// Màn hình **Phase 0 PoC Lab** (`/dev/poc-lab`) — CHỈ hiển thị khi `env == dev`,
/// hoàn toàn ẩn & bị chặn route ở `staging` / `prod`.
class PocLabScreen extends ConsumerStatefulWidget {
  const PocLabScreen({this.initialTabIndex = 0, super.key});

  final int initialTabIndex;

  @override
  ConsumerState<PocLabScreen> createState() => _PocLabScreenState();
}

class _PocLabScreenState extends ConsumerState<PocLabScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      unawaited(ref.read(systemConfigProvider.notifier).refreshFromBackend());
    });
  }

  @override
  Widget build(BuildContext context) {
    final env = ref.watch(appEnvProvider);
    final config = ref.watch(systemConfigProvider);

    if (!env.isDev) {
      return Scaffold(
        appBar: AppBar(title: const Text('Không khả dụng')),
        body: const Center(
          child: Text('Phase 0 PoC Lab chỉ được bật ở môi trường DEV.'),
        ),
      );
    }

    return DefaultTabController(
      length: 5,
      initialIndex: widget.initialTabIndex.clamp(0, 4),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Phase 0 PoC Lab (DEV)'),
          actions: <Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                avatar: Icon(
                  config.source == SystemConfigSource.liveBackend
                      ? Icons.cloud_done_outlined
                      : Icons.developer_mode_outlined,
                  size: 16,
                ),
                label: Text(
                  config.source == SystemConfigSource.liveBackend
                      ? 'Config: Live'
                      : 'Config: Sandbox',
                ),
                onPressed: config.isRefreshing
                    ? null
                    : () {
                        unawaited(
                          ref
                              .read(systemConfigProvider.notifier)
                              .refreshFromBackend(),
                        );
                      },
              ),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: <Tab>[
              Tab(
                key: Key('poc_tab_1'),
                icon: Icon(Icons.nfc),
                text: 'PoC 1 · eKYC',
              ),
              Tab(
                key: Key('poc_tab_2'),
                icon: Icon(Icons.map_outlined),
                text: 'PoC 2 · Bản đồ 2K',
              ),
              Tab(
                key: Key('poc_tab_3'),
                icon: Icon(Icons.fact_check_outlined),
                text: 'PoC 3 · Bàn giao',
              ),
              Tab(
                key: Key('poc_tab_4'),
                icon: Icon(Icons.qr_code_2),
                text: 'PoC 4 · TGTT',
              ),
              Tab(
                key: Key('poc_tab_5_ble_spike'),
                icon: Icon(Icons.key_outlined),
                text: 'Spike · BLE Keystore',
              ),
            ],
          ),
        ),
        body: const TabBarView(
          physics: NeverScrollableScrollPhysics(),
          children: <Widget>[
            Poc1EkycTab(),
            Poc2MapTab(),
            Poc3HandoverTab(),
            Poc4PaymentTab(),
            DevBleSpikeTab(),
          ],
        ),
      ),
    );
  }
}
