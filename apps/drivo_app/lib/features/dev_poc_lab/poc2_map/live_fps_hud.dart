import 'dart:collection';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// HUD đo FPS & thời gian render từng khung hình theo thời gian thực
/// bằng `SchedulerBinding.instance.addTimingsCallback` để kiểm chứng chuẩn >= 55 FPS (PoC 2).
class LiveFpsHud extends StatefulWidget {
  const LiveFpsHud({this.targetFps = 55, super.key});

  final int targetFps;

  @override
  State<LiveFpsHud> createState() => _LiveFpsHudState();
}

class _LiveFpsHudState extends State<LiveFpsHud> {
  final ListQueue<double> _frameDurationsMs = ListQueue<double>();
  double _currentFps = 60.0;
  double _avgFrameMs = 8.0;
  int _jankFrames = 0;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onFrameTimings);
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onFrameTimings);
    super.dispose();
  }

  void _onFrameTimings(List<FrameTiming> timings) {
    if (!mounted || timings.isEmpty) {
      return;
    }
    for (final timing in timings) {
      final totalMs = timing.totalSpan.inMicroseconds / 1000.0;
      _frameDurationsMs.addLast(totalMs);
      if (totalMs > 16.67) {
        _jankFrames++;
      }
      while (_frameDurationsMs.length > 45) {
        _frameDurationsMs.removeFirst();
      }
    }

    if (_frameDurationsMs.isEmpty) {
      return;
    }
    final avgMs =
        _frameDurationsMs.reduce((a, b) => a + b) / _frameDurationsMs.length;
    final estimatedFps = avgMs <= 0 ? 60.0 : (1000.0 / avgMs).clamp(1.0, 120.0);

    setState(() {
      _avgFrameMs = avgMs;
      _currentFps = estimatedFps;
    });
  }

  @override
  Widget build(BuildContext context) {
    final meetsTarget = _currentFps >= widget.targetFps;
    final bgColor = meetsTarget
        ? const Color(0xDD065F46)
        : const Color(0xDDB45309);

    return Container(
      key: const Key('poc2_fps_hud'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              meetsTarget ? Icons.speed : Icons.warning_amber_rounded,
              color: Colors.white,
              size: 14,
            ),
            const SizedBox(width: 6),
            Text(
              '${_currentFps.toStringAsFixed(0)} FPS · '
              '${_avgFrameMs.toStringAsFixed(1)}ms · '
              'Jank: $_jankFrames',
            ),
          ],
        ),
      ),
    );
  }
}
