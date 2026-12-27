import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Báo cáo kết quả dọn dẹp bộ đệm RAM và tệp ảnh/video tạm sau khi tải lên WORM/eKYC.
@immutable
final class TempEvidenceCleanupReport {
  const TempEvidenceCleanupReport({
    required this.filesWiped,
    required this.bytesOverwritten,
    required this.buffersWiped,
    this.skippedVirtualPaths = 0,
    this.failedPaths = const <String>[],
  });

  final int filesWiped;
  final int bytesOverwritten;
  final int buffersWiped;
  final int skippedVirtualPaths;
  final List<String> failedPaths;

  bool get isClean => failedPaths.isEmpty;
}

/// Dịch vụ vệ sinh bộ nhớ & tệp chứng cứ tạm thời (`TempEvidenceCacheCleaner`, Phase 4):
/// - Ghi đè byte `0x00` và xóa ngay các tệp ảnh/video tạm (eKYC CCCD/GPLX/Passport, bàn giao 16+ điểm)
///   sau khi máy chủ xác nhận đã lưu bền vững vào kho WORM.
/// - Xóa trắng (zero-fill) toàn bộ bộ đệm `Uint8List` tạm trong RAM ngay khi hoàn tất hoặc `dispose()`.
/// - Tuân thủ Luật BVDLCN 91/2025: tuyệt đối không lưu ảnh giấy tờ tùy thân lâu dài trên thiết bị.
final class TempEvidenceCacheCleaner {
  TempEvidenceCacheCleaner({DateTime Function()? clock})
    : _clock = clock ?? (() => DateTime.now().toUtc());

  final DateTime Function() _clock;
  final List<Uint8List> _trackedBuffers = <Uint8List>[];

  int _totalFilesWiped = 0;
  int _totalBytesOverwritten = 0;
  int _totalBuffersWiped = 0;

  int get totalFilesWiped => _totalFilesWiped;
  int get totalBytesOverwritten => _totalBytesOverwritten;
  int get totalBuffersWiped => _totalBuffersWiped;
  int get trackedBufferCount => _trackedBuffers.length;

  /// Đăng ký bộ đệm ảnh tạm trong RAM để đảm bảo chắc chắn được xóa trắng khi `dispose()`.
  void registerEphemeralBuffer(Uint8List buffer) {
    if (buffer.isNotEmpty) {
      _trackedBuffers.add(buffer);
    }
  }

  /// Ghi đè toàn bộ byte trong bộ đệm RAM bằng `0x00`.
  bool wipeBuffer(Uint8List buffer) {
    if (buffer.isEmpty) {
      return false;
    }
    buffer.fillRange(0, buffer.length, 0);
    _trackedBuffers.remove(buffer);
    _totalBuffersWiped++;
    return true;
  }

  /// Xóa trắng mọi bộ đệm RAM đã đăng ký (gọi trên `dispose()` hoặc sau khi hoàn tất phiên eKYC).
  int wipeAllTrackedBuffers() {
    var count = 0;
    for (final buffer in _trackedBuffers) {
      if (buffer.isNotEmpty) {
        buffer.fillRange(0, buffer.length, 0);
        count++;
      }
    }
    _trackedBuffers.clear();
    _totalBuffersWiped += count;
    return count;
  }

  /// Kiểm tra đường dẫn ảo (dùng trong unit/widget test hoặc sandbox không ghi đĩa).
  static bool isVirtualPath(String path) {
    final trimmed = path.trim();
    return trimmed.isEmpty ||
        trimmed.startsWith('memory://') ||
        trimmed.startsWith('camera://') ||
        trimmed.startsWith('/sandbox/');
  }

  /// Ghi đè `0x00` lên nội dung tệp tạm trên đĩa rồi xóa tệp an toàn.
  /// Trả về số byte đã ghi đè (`0` nếu đường dẫn ảo hoặc tệp không tồn tại).
  Future<int> secureWipeFile(String filePath) async {
    if (isVirtualPath(filePath)) {
      return 0;
    }
    final file = File(filePath);
    if (!file.existsSync()) {
      return 0;
    }
    final length = await file.length();
    if (length > 0) {
      final zeroChunk = Uint8List(length < 65536 ? length : 65536);
      final raf = await file.open(mode: FileMode.writeOnly);
      try {
        var remaining = length;
        while (remaining > 0) {
          final writeLen = remaining < zeroChunk.length
              ? remaining
              : zeroChunk.length;
          await raf.writeFrom(zeroChunk, 0, writeLen);
          remaining -= writeLen;
        }
        await raf.flush();
      } finally {
        await raf.close();
      }
    }
    await file.delete();
    _totalFilesWiped++;
    _totalBytesOverwritten += length;
    return length;
  }

  /// Xóa an toàn hàng loạt tệp ảnh/video tạm sau khi máy chủ xác nhận upload WORM thành công.
  Future<TempEvidenceCleanupReport> wipeConfirmedUploadedFiles(
    Iterable<String> localFilePaths, {
    Iterable<Uint8List> buffers = const <Uint8List>[],
  }) async {
    var filesWiped = 0;
    var bytesOverwritten = 0;
    var skippedVirtual = 0;
    final failedPaths = <String>[];

    for (final rawPath in localFilePaths) {
      if (isVirtualPath(rawPath)) {
        skippedVirtual++;
        continue;
      }
      try {
        final file = File(rawPath);
        if (!file.existsSync()) {
          continue;
        }
        final overwritten = await secureWipeFile(rawPath);
        filesWiped++;
        bytesOverwritten += overwritten;
      } catch (_) {
        failedPaths.add(rawPath);
      }
    }

    var buffersWiped = 0;
    for (final buffer in buffers) {
      if (wipeBuffer(buffer)) {
        buffersWiped++;
      }
    }

    return TempEvidenceCleanupReport(
      filesWiped: filesWiped,
      bytesOverwritten: bytesOverwritten,
      buffersWiped: buffersWiped,
      skippedVirtualPaths: skippedVirtual,
      failedPaths: List<String>.unmodifiable(failedPaths),
    );
  }

  /// Quét dọn các tệp tạm mồ côi quá hạn (mặc định > 24h) trong thư mục cache tạm.
  Future<TempEvidenceCleanupReport> sweepStaleTempDirectory(
    Directory directory, {
    Duration maxAge = const Duration(hours: 24),
  }) async {
    if (!directory.existsSync()) {
      return const TempEvidenceCleanupReport(
        filesWiped: 0,
        bytesOverwritten: 0,
        buffersWiped: 0,
      );
    }
    final cutoff = _clock().subtract(maxAge);
    final stalePaths = <String>[];
    await for (final entity in directory.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) {
        continue;
      }
      try {
        final stat = await entity.stat();
        if (stat.modified.toUtc().isBefore(cutoff)) {
          stalePaths.add(entity.path);
        }
      } catch (_) {
        // Bỏ qua tệp đã bị xóa song song.
      }
    }
    return wipeConfirmedUploadedFiles(stalePaths);
  }

  void dispose() {
    wipeAllTrackedBuffers();
  }
}

final tempEvidenceCacheCleanerProvider = Provider<TempEvidenceCacheCleaner>((
  ref,
) {
  final cleaner = TempEvidenceCacheCleaner();
  ref.onDispose(cleaner.dispose);
  return cleaner;
});
