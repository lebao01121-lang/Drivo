import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bộ so sánh Golden cho phép sai số khử răng cưa vi điểm giữa các hệ điều hành
/// (Windows DirectWrite/Skia vs Ubuntu FreeType/Skia) trong khi vẫn khóa chặt
/// kích thước ảnh và phát hiện mọi sai lệch bố cục thực tế.
final class _CrossPlatformGoldenFileComparator extends LocalFileComparator {
  _CrossPlatformGoldenFileComparator(
    super.testFile, {
    required this.maxDiffPercent,
  });

  final double maxDiffPercent;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final ComparisonResult result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );

    if (result.passed) {
      result.dispose();
      return true;
    }

    if (result.diffPercent <= maxDiffPercent) {
      debugPrint(
        'Golden "$golden": passed within cross-platform tolerance '
        '(${(result.diffPercent * 100).toStringAsFixed(3)}% <= '
        '${(maxDiffPercent * 100).toStringAsFixed(2)}%).',
      );
      result.dispose();
      return true;
    }

    final String error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}

/// Cấu hình Alchemist cho toàn bộ bộ Golden Test của `apps/drivo_app`:
/// bật CI goldens đa nền tảng (chạy nhất quán giữa Windows dev và Ubuntu CI).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final currentComparator = goldenFileComparator;
  if (currentComparator is LocalFileComparator) {
    goldenFileComparator = _CrossPlatformGoldenFileComparator(
      currentComparator.basedir.resolve('golden_test.dart'),
      maxDiffPercent: 0.03,
    );
  }

  return AlchemistConfig.runWithConfig(
    config: const AlchemistConfig(
      platformGoldensConfig: PlatformGoldensConfig(enabled: false),
      ciGoldensConfig: CiGoldensConfig(enabled: true),
    ),
    run: testMain,
  );
}
