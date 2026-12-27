import 'package:drivo_core/drivo_core.dart';

import 'fleet_entities.dart';
import 'fleet_role.dart';

/// Hợp đồng truy xuất & quản lý Đội xe, giấy tờ pháp lý và Tổ chức/Nhân viên giao nhận.
abstract interface class FleetRepository {
  Future<Result<List<OwnerVehicle>>> fetchVehicles();

  Future<Result<OwnerVehicle>> submitVehicle(
    OwnerVehicle vehicle, {
    required String idempotencyKey,
  });

  Future<Result<OwnerVehicle>> updateDeliveryConfig({
    required String vehicleId,
    required VehicleDeliveryConfig config,
  });

  Future<Result<OwnerVehicle>> updateMaintenanceSchedule({
    required String vehicleId,
    required VehicleMaintenanceSchedule schedule,
  });

  Future<Result<FleetOrganization>> fetchOrganization();

  Future<Result<FleetMember>> inviteFleetStaff({
    required String fullName,
    required String phoneNumber,
    required String idempotencyKey,
  });

  Future<Result<void>> removeFleetStaff({required String memberId});

  Future<Result<FleetMemberRole>> getActiveFleetRole();

  Future<Result<FleetMemberRole>> setActiveFleetRole(FleetMemberRole role);
}
