import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Một tác vụ khởi tạo nền được trì hoãn sang sau khung hình đầu tiên (`addPostFrameCallback`).
@immutable
final class DeferredStartupTask {
  const DeferredStartupTask({required this.name, required this.run});

  final String name;
  final Future<void> Function() run;
}

/// Ảnh chụp đo đạc thời gian khởi động lạnh (`cold start < 2.5s`) phục vụ KPI Phase 4.
@immutable
final class StartupTelemetrySnapshot {
  const StartupTelemetrySnapshot({
    required this.coldStartBudgetMs,
    required this.deferredTasksCompleted,
    required this.completedTaskNames,
    required this.failedTaskNames,
    this.timeToFirstFrame,
    this.deferredInitDuration,
  });

  final int coldStartBudgetMs;
  final Duration? timeToFirstFrame;
  final Duration? deferredInitDuration;
  final bool deferredTasksCompleted;
  final List<String> completedTaskNames;
  final List<String> failedTaskNames;

  bool get meetsColdStartBudget =>
      timeToFirstFrame == null ||
      timeToFirstFrame!.inMilliseconds <= coldStartBudgetMs;

  Map<String, Object?> toTelemetryMap() => <String, Object?>{
    'cold_start_budget_ms': coldStartBudgetMs,
    'time_to_first_frame_ms': timeToFirstFrame?.inMilliseconds,
    'deferred_init_ms': deferredInitDuration?.inMilliseconds,
    'meets_cold_start_budget': meetsColdStartBudget,
    'deferred_tasks_completed': deferredTasksCompleted,
    'completed_tasks_count': completedTaskNames.length,
    'failed_tasks_count': failedTaskNames.length,
  };
}

/// Bộ tối ưu thời gian khởi động lạnh (`cold start < 2.5s`, `lotrinh.md` §4.10):
/// chỉ giữ thiết lập tối thiểu trước `runApp()`, trì hoãn mọi tác vụ nặng
/// (nạp `SystemConfig`, đồng bộ `FeatureFlags`/SPKI Pin, xả hàng đợi Crashlytics,
/// làm ấm `MapAdapter`, nối lại `background_downloader`) sang sau khung hình đầu tiên (`addPostFrameCallback`).
final class StartupOptimizer {
  StartupOptimizer({this.coldStartBudgetMs = 2500});

  final int coldStartBudgetMs;
  final Stopwatch _coldStartWatch = Stopwatch();
  final Stopwatch _deferredWatch = Stopwatch();
  final List<String> _completedTaskNames = <String>[];
  final List<String> _failedTaskNames = <String>[];

  Duration? _timeToFirstFrame;
  Duration? _deferredInitDuration;
  bool _deferredTasksScheduled = false;
  bool _deferredTasksCompleted = false;

  Duration? get timeToFirstFrame => _timeToFirstFrame;
  Duration? get deferredInitDuration => _deferredInitDuration;
  bool get deferredTasksScheduled => _deferredTasksScheduled;
  bool get deferredTasksCompleted => _deferredTasksCompleted;
  List<String> get completedTaskNames =>
      List<String>.unmodifiable(_completedTaskNames);
  List<String> get failedTaskNames =>
      List<String>.unmodifiable(_failedTaskNames);

  bool get meetsColdStartBudget =>
      _timeToFirstFrame == null ||
      _timeToFirstFrame!.inMilliseconds <= coldStartBudgetMs;

  StartupTelemetrySnapshot snapshot() => StartupTelemetrySnapshot(
    coldStartBudgetMs: coldStartBudgetMs,
    timeToFirstFrame: _timeToFirstFrame,
    deferredInitDuration: _deferredInitDuration,
    deferredTasksCompleted: _deferredTasksCompleted,
    completedTaskNames: completedTaskNames,
    failedTaskNames: failedTaskNames,
  );

  void markBootstrapStarted() {
    if (!_coldStartWatch.isRunning) {
      _coldStartWatch.start();
    }
  }

  /// Tương thích ngược: lập lịch danh sách tác vụ vô danh sau khung hình đầu tiên.
  void scheduleAfterFirstFrame(List<Future<void> Function()> deferredTasks) {
    final named = <DeferredStartupTask>[
      for (var i = 0; i < deferredTasks.length; i++)
        DeferredStartupTask(name: 'deferred_task_$i', run: deferredTasks[i]),
    ];
    scheduleNamedAfterFirstFrame(named);
  }

  /// Lập lịch danh sách tác vụ có tên sau khung hình đầu tiên và phát telemetry cold-start.
  void scheduleNamedAfterFirstFrame(
    List<DeferredStartupTask> deferredTasks, {
    void Function(StartupTelemetrySnapshot snapshot)? onTelemetryReady,
  }) {
    if (_deferredTasksScheduled) {
      return;
    }
    _deferredTasksScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_coldStartWatch.isRunning) {
        _coldStartWatch.stop();
        _timeToFirstFrame = _coldStartWatch.elapsed;
      }
      unawaited(
        _runSequentially(deferredTasks, onTelemetryReady: onTelemetryReady),
      );
    });
  }

  Future<void> _runSequentially(
    List<DeferredStartupTask> tasks, {
    void Function(StartupTelemetrySnapshot snapshot)? onTelemetryReady,
  }) async {
    _deferredWatch
      ..reset()
      ..start();
    for (final task in tasks) {
      try {
        await task.run();
        _completedTaskNames.add(task.name);
      } catch (_) {
        // Không để lỗi mạng/plugin nền làm gián đoạn luồng UI khởi động.
        _failedTaskNames.add(task.name);
      }
    }
    _deferredWatch.stop();
    _deferredInitDuration = _deferredWatch.elapsed;
    _deferredTasksCompleted = true;
    onTelemetryReady?.call(snapshot());
  }
}

final startupOptimizerProvider = Provider<StartupOptimizer>(
  (ref) => StartupOptimizer(),
);
