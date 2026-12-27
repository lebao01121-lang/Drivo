import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

/// Kết quả đọc tọa độ GPS foreground (TUYỆT ĐỐI không xin quyền vị trí nền)
/// kèm cờ `isMocked` chống giả lập vị trí khi bàn giao xe.
@immutable
final class HandoverGpsReading {
  const HandoverGpsReading({
    required this.latitude,
    required this.longitude,
    required this.isMocked,
    required this.sourceLabel,
  });

  final double latitude;
  final double longitude;
  final bool isMocked;
  final String sourceLabel;
}

/// Dịch vụ lấy vị trí foreground qua `geolocator` có phát hiện `isMocked`.
final class HandoverGpsService {
  const HandoverGpsService();

  /// Chỉ xin quyền `WhenInUse` (foreground) khi người dùng đang mở màn bàn giao.
  Future<HandoverGpsReading> readForegroundPosition({
    bool forceSimulatedMockGps = false,
  }) async {
    if (forceSimulatedMockGps) {
      return const HandoverGpsReading(
        latitude: 10.77689,
        longitude: 106.70090,
        isMocked: true,
        sourceLabel: 'Giả lập Mock GPS (Kiểm thử cờ cảnh báo)',
      );
    }

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const HandoverGpsReading(
          latitude: 10.77689,
          longitude: 106.70090,
          isMocked: false,
          sourceLabel: 'TP.HCM Fallback (GPS thiết bị đang tắt)',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const HandoverGpsReading(
          latitude: 10.77689,
          longitude: 106.70090,
          isMocked: false,
          sourceLabel: 'TP.HCM Fallback (Chưa cấp quyền vị trí foreground)',
        );
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 5),
        ),
      );
      return HandoverGpsReading(
        latitude: pos.latitude,
        longitude: pos.longitude,
        isMocked: pos.isMocked,
        sourceLabel: pos.isMocked
            ? 'Geolocator · Phát hiện Mock GPS!'
            : 'Geolocator Foreground GPS',
      );
    } on MissingPluginException {
      return const HandoverGpsReading(
        latitude: 10.77689,
        longitude: 106.70090,
        isMocked: false,
        sourceLabel: 'TP.HCM Sandbox (Test Environment)',
      );
    } catch (_) {
      return const HandoverGpsReading(
        latitude: 10.77689,
        longitude: 106.70090,
        isMocked: false,
        sourceLabel: 'TP.HCM Fallback (Timeout GPS tầng hầm)',
      );
    }
  }
}
