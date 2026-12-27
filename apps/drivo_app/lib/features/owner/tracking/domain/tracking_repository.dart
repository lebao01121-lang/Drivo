import 'package:drivo_core/drivo_core.dart';

import 'tracking_entities.dart';

/// Hợp đồng truy xuất dữ liệu định vị an ninh GPS 4G & SOP cảnh báo L1–L4 (BR-14).
abstract interface class OwnerTrackingRepository {
  Future<Result<List<VehicleTrackingSnapshot>>> fetchTrackedVehicles();

  Future<Result<VehicleTrackingSnapshot>> refreshVehicleCoarse({
    required String vehicleId,
  });

  /// Mở luồng WebSocket thời gian thực — CHỈ được gọi khi cảnh báo `≥ L3`.
  Stream<VehicleTelemetryPoint> watchRealtimeSecurityStream({
    required String vehicleId,
  });

  Future<Result<SecurityAlertRecord>> acknowledgeAlert({
    required String vehicleId,
    required String alertId,
  });

  /// Giả lập chuyển mức cảnh báo trong sandbox DEV để kiểm thử luồng nâng cấp `< L3` -> `≥ L3`.
  Future<Result<VehicleTrackingSnapshot>> evaluateSimulatedAlertLevel({
    required String vehicleId,
    required SecurityAlertLevel level,
  });

  /// Giả lập cắt dây nguồn thiết bị `PRIMARY_WIRED` trong khi `SECONDARY_HIDDEN_BATTERY` di chuyển
  /// để kiểm chứng đối chiếu chéo Dual-GPS -> L4 tức thì & SLA SOC `< 10m` (V2.0 WS 2).
  Future<Result<VehicleTrackingSnapshot>> simulateDualGpsWireCutTamper({
    required String vehicleId,
  });

  /// Xác nhận tiếp nhận sự cố SOC L4 (ghi nhận timestamp trong khung `< 10m` SLA).
  Future<Result<SocL4SlaIncident>> acknowledgeSocL4Incident({
    required String vehicleId,
    required String ticketId,
  });

  /// Xuất Hồ sơ Pháp lý Công an 1 chạm (WORM + tọa độ realtime — không tắt máy từ xa).
  Future<Result<SocL4SlaIncident>> exportPoliceLegalPack({
    required String vehicleId,
    required String ticketId,
  });
}
