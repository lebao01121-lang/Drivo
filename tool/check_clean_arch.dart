import 'dart:io';

/// Bộ kiểm tra tĩnh Clean Architecture cho monorepo Drivo (`lotrinh.md` §4.4):
/// Thực thi luật phụ thuộc `presentation -> application -> domain <- data`
/// trên mọi feature MVP trong `apps/drivo_app/lib/features/`.
void main(List<String> args) {
  final rootDir = Directory.current;
  final featuresDir = Directory(
    '${rootDir.path}${Platform.pathSeparator}apps${Platform.pathSeparator}'
    'drivo_app${Platform.pathSeparator}lib${Platform.pathSeparator}features',
  );

  if (!featuresDir.existsSync()) {
    stderr.writeln('Không tìm thấy thư mục: ${featuresDir.path}');
    exitCode = 1;
    return;
  }

  final importRegex = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''');
  final violations = <String>[];
  var checkedFiles = 0;

  for (final entity in featuresDir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) {
      continue;
    }

    final normalizedPath = entity.path.replaceAll('\\', '/');
    // Bỏ qua sandbox PoC Phase 0 nội bộ (`dev_poc_lab`).
    if (normalizedPath.contains('/features/dev_poc_lab/')) {
      continue;
    }

    final layer = _detectLayer(normalizedPath);
    if (layer == null) {
      continue;
    }

    checkedFiles++;
    final lines = entity.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final match = importRegex.firstMatch(line);
      if (match == null) {
        continue;
      }
      final uri = match.group(1)!;
      final lineNumber = i + 1;

      if (uri.startsWith('package:bloc/') ||
          uri.startsWith('package:flutter_bloc/')) {
        violations.add(
          '$normalizedPath:$lineNumber — Cấm dùng BLoC (chỉ dùng flutter_riverpod 3.x): $uri',
        );
      }

      if (uri.contains('ffmpeg_kit_flutter') ||
          uri.contains('flutter_blue_plus')) {
        violations.add(
          '$normalizedPath:$lineNumber — Phát hiện gói bị cấm: $uri',
        );
      }

      switch (layer) {
        case _ArchLayer.domain:
          if (_isForbiddenInDomain(uri)) {
            violations.add(
              '$normalizedPath:$lineNumber — Tầng domain/ chỉ được import dart:*, meta, drivo_core hoặc domain/ khác: $uri',
            );
          }
        case _ArchLayer.data:
          if (_referencesLayer(uri, 'presentation') ||
              _referencesLayer(uri, 'application')) {
            violations.add(
              '$normalizedPath:$lineNumber — Tầng data/ không được phụ thuộc presentation/ hoặc application/: $uri',
            );
          }
        case _ArchLayer.application:
          if (_referencesLayer(uri, 'presentation')) {
            violations.add(
              '$normalizedPath:$lineNumber — Tầng application/ không được phụ thuộc presentation/: $uri',
            );
          }
        case _ArchLayer.presentation:
          if (_referencesLayer(uri, 'data')) {
            violations.add(
              '$normalizedPath:$lineNumber — Tầng presentation/ không được import trực tiếp data/ (phải đi qua application/): $uri',
            );
          }
      }
    }
  }

  if (violations.isNotEmpty) {
    stderr.writeln(
      'Clean Architecture lint FAILED (${violations.length} vi phạm trên $checkedFiles tệp):',
    );
    for (final violation in violations) {
      stderr.writeln('  - $violation');
    }
    exitCode = 1;
    return;
  }

  stdout.writeln(
    'Clean Architecture lint PASSED: 0 violations across $checkedFiles feature layer files.',
  );
}

enum _ArchLayer { domain, data, application, presentation }

_ArchLayer? _detectLayer(String normalizedPath) {
  if (normalizedPath.contains('/domain/')) {
    return _ArchLayer.domain;
  }
  if (normalizedPath.contains('/data/')) {
    return _ArchLayer.data;
  }
  if (normalizedPath.contains('/application/')) {
    return _ArchLayer.application;
  }
  if (normalizedPath.contains('/presentation/')) {
    return _ArchLayer.presentation;
  }
  return null;
}

bool _referencesLayer(String uri, String layerName) {
  return uri.contains('/$layerName/') || uri.startsWith('$layerName/');
}

bool _isForbiddenInDomain(String uri) {
  if (_referencesLayer(uri, 'data') ||
      _referencesLayer(uri, 'application') ||
      _referencesLayer(uri, 'presentation')) {
    return true;
  }
  if (uri.startsWith('dart:')) {
    return false;
  }
  if (uri.startsWith('package:')) {
    const allowedPrefixes = <String>[
      'package:drivo_core/',
      'package:meta/',
      'package:freezed_annotation/',
      'package:collection/',
    ];
    for (final prefix in allowedPrefixes) {
      if (uri.startsWith(prefix)) {
        return false;
      }
    }
    if (uri.startsWith('package:drivo_app/') && uri.contains('/domain/')) {
      return false;
    }
    return true;
  }
  // Relative imports in domain/ may only stay inside domain/ (not data/application/presentation/core).
  if (uri.contains('/core/') || uri.startsWith('../core/')) {
    return true;
  }
  return false;
}
