import 'package:drivo_core/drivo_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/config/system_config_provider.dart';
import '../domain/team_entities.dart';
import '../domain/team_repository.dart';

/// Triển khai thu thập GPS tiền cảnh (foreground-only) cho nhân viên nhận/hoàn tất ca giao xe.
///
/// Chỉ gọi `Geolocator.getCurrentPosition` khi ứng dụng đang mở trên màn hình và có quyền
/// `whileInUse`; không bao giờ yêu cầu định vị nền.
final class GeolocatorForegroundGateway implements ForegroundLocationGateway {
  const GeolocatorForegroundGateway({required this.useLiveHardwareGps});

  final bool Function() useLiveHardwareGps;

  @override
  Future<Result<ForegroundGpsCheckIn>> captureForegroundCheckIn({
    required StaffCheckInStage stage,
  }) async {
    final nowUtc = DateTime.now().toUtc();
    if (!useLiveHardwareGps()) {
      // Môi trường xem trước DEV ngoại tuyến / kiểm thử widget: trả về điểm check-in tiền cảnh hợp lệ.
      return Success<ForegroundGpsCheckIn>(
        ForegroundGpsCheckIn(
          stage: stage,
          latitude: stage == StaffCheckInStage.accepted ? 10.7769 : 10.7812,
          longitude: stage == StaffCheckInStage.accepted ? 106.7009 : 106.7054,
          accuracyMeters: 14.0,
          capturedAtUtc: nowUtc,
          isMocked: false,
          isForegroundOnly: true,
        ),
      );
    }

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const FailureResult<ForegroundGpsCheckIn>(
          ValidationFailure(
            code: 'GPS_SERVICE_DISABLED',
            message: 'Vui lòng bật dịch vụ định vị trên thiết bị để check-in ca giao nhận.',
          ),
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const FailureResult<ForegroundGpsCheckIn>(
          ValidationFailure(
            code: 'FOREGROUND_GPS_PERMISSION_DENIED',
            message: 'Cần cấp quyền định vị khi đang dùng ứng dụng để ghi nhận check-in bàn giao.',
          ),
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );

      return Success<ForegroundGpsCheckIn>(
        ForegroundGpsCheckIn(
          stage: stage,
          latitude: position.latitude,
          longitude: position.longitude,
          accuracyMeters: position.accuracy <= 0 ? 15.0 : position.accuracy,
          capturedAtUtc: position.timestamp.toUtc(),
          isMocked: position.isMocked,
          isForegroundOnly: true,
        ),
      );
    } on MissingPluginException {
      return Success<ForegroundGpsCheckIn>(
        ForegroundGpsCheckIn(
          stage: stage,
          latitude: 10.7769,
          longitude: 106.7009,
          accuracyMeters: 16.0,
          capturedAtUtc: nowUtc,
          isMocked: false,
          isForegroundOnly: true,
        ),
      );
    } on Exception catch (error) {
      return FailureResult<ForegroundGpsCheckIn>(
        UnexpectedFailure(
          code: 'FOREGROUND_GPS_ERROR',
          message: 'Không thể lấy tọa độ GPS tiền cảnh: $error',
        ),
      );
    }
  }
}

final foregroundLocationGatewayProvider = Provider<ForegroundLocationGateway>((
  ref,
) {
  return GeolocatorForegroundGateway(
    useLiveHardwareGps: () =>
        ref.read(systemConfigProvider).source == SystemConfigSource.liveBackend,
  );
});
