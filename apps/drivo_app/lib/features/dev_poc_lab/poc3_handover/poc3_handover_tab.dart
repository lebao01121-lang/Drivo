import 'dart:async';

import 'package:camera/camera.dart';
import 'package:drivo_media_watermark/drivo_media_watermark.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import '../../../core/storage/drivo_local_database.dart';
import '../../../core/storage/handover_store_provider.dart';
import 'handover_checkpoints.dart';
import 'handover_gps_service.dart';
import 'handover_upload_manager.dart';
import 'isolate_watermark_pipeline.dart';

/// PoC 3 — Bàn giao dẫn hướng 16+ điểm (chặn thư viện), Watermark + SHA-256 trên Isolate,
/// Video Watermark native (Media3 / AVFoundation) và Upload nền `drift` chịu mất sóng tầng hầm.
class Poc3HandoverTab extends ConsumerStatefulWidget {
  const Poc3HandoverTab({super.key});

  @override
  ConsumerState<Poc3HandoverTab> createState() => _Poc3HandoverTabState();
}

class _Poc3HandoverTabState extends ConsumerState<Poc3HandoverTab> {
  static const String _pocBookingId = 'bk_poc3_handover_001';

  late final HandoverEvidenceManager _manager;
  final HandoverGpsService _gpsService = const HandoverGpsService();
  final DrivoMediaWatermark _mediaWatermarkPlugin = DrivoMediaWatermark();

  bool _isBasementOfflineMode = false;
  bool _simulateMockGps = false;
  bool _isCapturing = false;
  bool _isSyncing = false;
  bool _isRunningVideoWatermark = false;

  List<HandoverDraftRecord> _drafts = const <HandoverDraftRecord>[];
  List<UploadQueueRecord> _queue = const <UploadQueueRecord>[];
  HandoverGpsReading? _lastGps;
  int _lastWatermarkMs = 0;
  String? _lastHashPreview;
  String? _videoWatermarkReport;
  String? _cameraStatusNote;

  @override
  void initState() {
    super.initState();
    _manager = HandoverEvidenceManager(
      store: ref.read(handoverLocalStoreProvider),
      apiClient: ref.read(drivoApiClientProvider),
    );
    unawaited(_reloadFromDrift());
  }

  Future<void> _reloadFromDrift() async {
    final store = ref.read(handoverLocalStoreProvider);
    final drafts = await store.listDrafts(_pocBookingId);
    final queue = await store.listUploadQueue(_pocBookingId);
    if (!mounted) {
      return;
    }
    setState(() {
      _drafts = drafts;
      _queue = queue;
    });
  }

  Future<void> _captureCheckpoint(
    HandoverCheckpointSpec spec, {
    required bool tryHardwareCamera,
  }) async {
    if (_isCapturing) {
      return;
    }
    setState(() {
      _isCapturing = true;
      _cameraStatusNote = null;
    });

    try {
      Uint8List? rawBytes;
      if (tryHardwareCamera) {
        rawBytes = await _captureFromHardwareCamera();
      }
      rawBytes ??= await IsolateWatermarkPipeline.generateSyntheticCameraFrame(
        checkpointCode: spec.code,
      );

      final gps = await _gpsService.readForegroundPosition(
        forceSimulatedMockGps: _simulateMockGps,
      );
      final config = ref.read(systemConfigProvider);

      final draft = await _manager.captureAndQueueEvidence(
        bookingId: _pocBookingId,
        checkpointCode: spec.code,
        rawCameraBytes: rawBytes,
        gps: gps,
        serverAdjustedUtc: config.serverAdjustedNowUtc,
        isBasementOfflineMode: _isBasementOfflineMode,
      );

      await _reloadFromDrift();
      if (!mounted) {
        return;
      }
      setState(() {
        _lastGps = gps;
        _lastWatermarkMs = draft.watermarkDurationMs;
        _lastHashPreview =
            '${spec.code}: ${draft.imageWidth}x${draft.imageHeight} · '
            '${draft.watermarkDurationMs}ms (Isolate) · '
            'SHA-256 ${draft.sha256Hash.substring(0, 16)}...';
      });

      if (!_isBasementOfflineMode) {
        await _syncPendingQueue();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCapturing = false;
        });
      }
    }
  }

  Future<Uint8List?> _captureFromHardwareCamera() async {
    CameraController? controller;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        _cameraStatusNote = 'Thiết bị không có camera vật lý — tự chuyển sang khung ảnh camera mô phỏng 2400x1600.';
        return null;
      }
      controller = CameraController(
        cameras.first,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize();
      final xFile = await controller.takePicture();
      _cameraStatusNote = 'Đã chụp trực tiếp từ CameraX/AVFoundation.';
      return await xFile.readAsBytes();
    } on MissingPluginException {
      _cameraStatusNote = 'Môi trường giả lập không có Camera plugin — dùng khung ảnh camera mô phỏng 2400x1600.';
      return null;
    } catch (_) {
      _cameraStatusNote = 'Camera vật lý chưa sẵn sàng trên emulator — dùng khung ảnh camera mô phỏng 2400x1600.';
      return null;
    } finally {
      await controller?.dispose();
    }
  }

  Future<void> _toggleBasementOfflineMode(bool offline) async {
    setState(() {
      _isBasementOfflineMode = offline;
    });
    if (offline) {
      await _manager.pausePendingForOffline(_pocBookingId);
      await _reloadFromDrift();
    } else {
      await _syncPendingQueue();
    }
  }

  Future<void> _syncPendingQueue() async {
    if (_isSyncing) {
      return;
    }
    setState(() {
      _isSyncing = true;
    });
    try {
      await _manager.resumePendingUploads(
        bookingId: _pocBookingId,
        isBasementOfflineMode: _isBasementOfflineMode,
        onProgressTick: () {
          unawaited(_reloadFromDrift());
        },
      );
      await _reloadFromDrift();
    } finally {
      if (mounted) {
        setState(() {
          _isSyncing = false;
        });
      }
    }
  }

  Future<void> _triggerNativeVideoWatermark() async {
    if (_isRunningVideoWatermark) {
      return;
    }
    setState(() {
      _isRunningVideoWatermark = true;
    });

    try {
      final gps =
          _lastGps ??
          await _gpsService.readForegroundPosition(
            forceSimulatedMockGps: _simulateMockGps,
          );
      final config = ref.read(systemConfigProvider);
      final result = await _mediaWatermarkPlugin.applyVideoWatermark(
        VideoWatermarkRequest(
          inputPath: '/sandbox/drivo_walkaround_raw.mp4',
          outputPath: '/sandbox/drivo_walkaround_watermarked.mp4',
          metadata: WatermarkMetadata(
            bookingId: _pocBookingId,
            checkpointCode: 'WALKAROUND_360_VIDEO',
            serverTimestampIso: config.serverAdjustedNowUtc.toIso8601String(),
            latitude: gps.latitude,
            longitude: gps.longitude,
            isMockedGps: gps.isMocked,
            deviceLabel: 'Drivo Phase0 PoC',
          ),
        ),
      );

      if (!mounted) {
        return;
      }
      setState(() {
        _videoWatermarkReport =
            'Native Bridge (${result.engineName}): '
            '${result.success ? "OK" : "ERR"} · ${result.processingDurationMs}ms · '
            'SHA-256 ${result.sha256Hash.substring(0, 14)}... · '
            'Overlay: ${result.appliedOverlayText}';
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _videoWatermarkReport =
            'Pigeon Media3/AVFoundation bridge sẵn sàng (Sandbox fallback: ${error.code}).';
      });
    } on MissingPluginException {
      if (!mounted) {
        return;
      }
      setState(() {
        _videoWatermarkReport = 'Pigeon Media3/AVFoundation bridge sẵn sàng (môi trường test không gắn host native).';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isRunningVideoWatermark = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final config = ref.watch(systemConfigProvider);
    final capturedCodes = _drafts.map((d) => d.checkpointCode).toSet();
    final uploadedCount = _drafts
        .where((d) => d.uploadStatus == EvidenceUploadStatus.uploadedWorm)
        .length;
    final pendingCount = _queue
        .where((t) => t.status != EvidenceUploadStatus.uploadedWorm)
        .length;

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
                        'PoC 3 · Biên bản 16+ điểm · Isolate Watermark · Drift Offline',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Chip(
                      label: Text('${capturedCodes.length}/16 điểm'),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Chính sách chống giả mạo BR-06: Chỉ chụp trực tiếp từ Camera '
                  '(đã khóa bộ chọn thư viện ảnh), kiểm tra isMocked GPS và đồng bộ offset giờ server '
                  '(${config.serverTimeOffset.inMilliseconds}ms).',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  key: const Key('poc3_offline_switch'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Giả lập mất sóng tầng hầm / Chế độ máy bay',
                  ),
                  subtitle: Text(
                    _isBasementOfflineMode
                        ? 'Đang Offline · Ảnh lưu vào Drift SQLite và tạm dừng hàng đợi upload.'
                        : 'Đang Online · Tự động nối lại upload nền tới bucket WORM.',
                  ),
                  value: _isBasementOfflineMode,
                  onChanged: (value) {
                    unawaited(_toggleBasementOfflineMode(value));
                  },
                ),
                SwitchListTile(
                  key: const Key('poc3_mock_gps_switch'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Giả lập cờ MOCK GPS (Kiểm thử cảnh báo)'),
                  subtitle: const Text(
                    'Đóng dải đỏ [MOCK GPS DETECTED] lên watermark & gắn cờ báo cáo về Server.',
                  ),
                  value: _simulateMockGps,
                  onChanged: (value) {
                    setState(() {
                      _simulateMockGps = value;
                    });
                  },
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    FilledButton.icon(
                      key: const Key('poc3_capture_next_sim'),
                      onPressed: _isCapturing
                          ? null
                          : () {
                              final nextSpec = HandoverCheckpointSpec
                                  .required16Points
                                  .firstWhere(
                                    (s) => !capturedCodes.contains(s.code),
                                    orElse: () => HandoverCheckpointSpec
                                        .required16Points
                                        .first,
                                  );
                              unawaited(
                                _captureCheckpoint(
                                  nextSpec,
                                  tryHardwareCamera: false,
                                ),
                              );
                            },
                      icon: const Icon(Icons.camera_enhance_outlined),
                      label: Text(
                        _isCapturing ? 'Đang xử lý Isolate...' : 'Chụp mô phỏng điểm tiếp theo (2400px -> ≤2048px)',
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const Key('poc3_video_watermark_btn'),
                      onPressed: _isRunningVideoWatermark
                          ? null
                          : _triggerNativeVideoWatermark,
                      icon: const Icon(Icons.videocam_outlined),
                      label: const Text(
                        'Video Watermark (Media3/AVFoundation)',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.block),
                      label: const Text('Thư viện ảnh (Đã khóa)'),
                    ),
                  ],
                ),
                if (_cameraStatusNote != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _cameraStatusNote!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ],
                if (_lastHashPreview != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer.withValues(
                        alpha: 0.35,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _lastHashPreview!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (_lastGps != null)
                          Text(
                            'GPS: ${_lastGps!.latitude.toStringAsFixed(5)}, '
                            '${_lastGps!.longitude.toStringAsFixed(5)} · '
                            '${_lastGps!.sourceLabel} · Isolate: ${_lastWatermarkMs}ms',
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ],
                if (_videoWatermarkReport != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _videoWatermarkReport!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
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
                        'Hàng đợi Upload nền (Drift SQLite · background_downloader)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      'WORM: $uploadedCount · Chờ: $pendingCount',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_queue.isEmpty)
                  const Text(
                    'Chưa có ảnh trong hàng đợi. Hãy chụp ít nhất 1 điểm (thử bật chế độ tầng hầm trước rồi tắt để kiểm chứng auto-resume).',
                  )
                else
                  for (final item in _queue.reversed.take(6))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            item.status == EvidenceUploadStatus.uploadedWorm
                                ? Icons.cloud_done_outlined
                                : Icons.cloud_upload_outlined,
                            size: 18,
                            color:
                                item.status == EvidenceUploadStatus.uploadedWorm
                                ? const Color(0xFF0E7C66)
                                : const Color(0xFFD97706),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${item.checkpointCode} · ${item.status.dbValue} '
                              '(${(item.progress * 100).round()}%) · '
                              'SHA ${item.sha256Hash.substring(0, 10)}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Checklist dẫn hướng 16 điểm bắt buộc (BR-06)',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        for (final spec in HandoverCheckpointSpec.required16Points)
          _CheckpointTile(
            spec: spec,
            draft: _drafts
                .where((d) => d.checkpointCode == spec.code)
                .lastOrNull,
            isBusy: _isCapturing,
            onCaptureCamera: () =>
                unawaited(_captureCheckpoint(spec, tryHardwareCamera: true)),
            onCaptureSimulated: () =>
                unawaited(_captureCheckpoint(spec, tryHardwareCamera: false)),
          ),
      ],
    );
  }
}

class _CheckpointTile extends StatelessWidget {
  const _CheckpointTile({
    required this.spec,
    required this.draft,
    required this.isBusy,
    required this.onCaptureCamera,
    required this.onCaptureSimulated,
  });

  final HandoverCheckpointSpec spec;
  final HandoverDraftRecord? draft;
  final bool isBusy;
  final VoidCallback onCaptureCamera;
  final VoidCallback onCaptureSimulated;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final captured = draft != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: captured
              ? const Color(0xFF0E7C66)
              : theme.colorScheme.surfaceContainerHighest,
          foregroundColor: captured
              ? Colors.white
              : theme.colorScheme.onSurface,
          child: Text('${spec.index}'),
        ),
        title: Text(
          '${spec.titleVi} (${spec.code})',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
        subtitle: Text(
          captured
              ? '${draft!.uploadStatus.dbValue} · ${draft!.imageWidth}x${draft!.imageHeight} · '
                    '${draft!.watermarkDurationMs}ms · '
                    '${draft!.isMockedGps ? "MOCK GPS!" : "GPS OK"}'
              : spec.guidanceVi,
          style: theme.textTheme.bodySmall,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            IconButton(
              tooltip: 'Chụp mô phỏng 2400px',
              onPressed: isBusy ? null : onCaptureSimulated,
              icon: const Icon(Icons.bolt_outlined),
            ),
            IconButton(
              tooltip: 'Chụp trực tiếp Camera',
              onPressed: isBusy ? null : onCaptureCamera,
              icon: const Icon(Icons.photo_camera_outlined),
            ),
          ],
        ),
      ),
    );
  }
}
