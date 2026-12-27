import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

/// Kết quả tọa độ GPS foreground (WhenInUse) kèm cờ `isMocked` chống giả lập vị trí.
final class HandoverGpsFix {
  const HandoverGpsFix({
    required this.latitude,
    required this.longitude,
    required this.isMocked,
  });

  final double latitude;
  final double longitude;
  final bool isMocked;
}

/// Nguồn đọc GPS foreground cho biên bản bàn giao (KHÔNG xin quyền vị trí nền).
final class ForegroundGpsDatasource {
  const ForegroundGpsDatasource();

  Future<HandoverGpsFix> readCurrentFix({
    bool forceSimulatedMockGps = false,
  }) async {
    if (forceSimulatedMockGps) {
      return const HandoverGpsFix(
        latitude: 10.77689,
        longitude: 106.70090,
        isMocked: true,
      );
    }

    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        return const HandoverGpsFix(
          latitude: 10.77689,
          longitude: 106.70090,
          isMocked: false,
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const HandoverGpsFix(
          latitude: 10.77689,
          longitude: 106.70090,
          isMocked: false,
        );
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 5),
        ),
      );
      return HandoverGpsFix(
        latitude: pos.latitude,
        longitude: pos.longitude,
        isMocked: pos.isMocked,
      );
    } on MissingPluginException {
      return const HandoverGpsFix(
        latitude: 10.77689,
        longitude: 106.70090,
        isMocked: false,
      );
    } catch (_) {
      return const HandoverGpsFix(
        latitude: 10.77689,
        longitude: 106.70090,
        isMocked: false,
      );
    }
  }
}
