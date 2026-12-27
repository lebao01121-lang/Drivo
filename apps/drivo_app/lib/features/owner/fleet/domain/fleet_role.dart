import 'package:drivo_core/drivo_core.dart';

/// Vai trò thành viên trong Tổ chức/Đội xe ở MVP (`lotrinh.md` §5.4 & BRS §1).
///
/// Phạm vi MVP chỉ có đúng 2 vai trò:
/// - [fleetOwner]: Chủ bãi / Chủ xe cá nhân — toàn quyền vận hành, giá, tài chính, ngân hàng.
/// - [fleetStaff]: Nhân viên giao nhận — chỉ xem/cập nhật lịch bận và thực hiện Check-in/Check-out;
///   bị khóa hoàn toàn khỏi cấu hình giá, thu nhập, thuế, ký quỹ và tài khoản ngân hàng.
enum FleetMemberRole {
  fleetOwner('FLEET_OWNER', 'Chủ bãi xe'),
  fleetStaff('FLEET_STAFF', 'Nhân viên giao nhận');

  const FleetMemberRole(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;

  static FleetMemberRole fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final role in FleetMemberRole.values) {
      if (role.apiValue == normalized) {
        return role;
      }
    }
    return FleetMemberRole.fleetOwner;
  }
}

/// Danh mục quyền thao tác trong phân hệ Chủ xe (chỉ phục vụ 2 vai trò MVP).
enum OwnerModuleCapability {
  viewCalendar,
  manageCalendarBlocks,
  executeHandover,
  viewRequests,
  decideRequests,
  manageVehicles,
  managePricing,
  viewEarningsAndTax,
  manageBankSettings,
  manageHolidayDeposit,
  manageTrafficFines,
  manageFleetStaff,
}

/// Quy tắc kiểm tra phân quyền nội bộ cho 2 vai trò MVP (`FLEET_OWNER`, `FLEET_STAFF`).
final class FleetPermissionPolicy {
  const FleetPermissionPolicy();

  static const Set<OwnerModuleCapability> _staffAllowedCapabilities =
      <OwnerModuleCapability>{
        OwnerModuleCapability.viewCalendar,
        OwnerModuleCapability.manageCalendarBlocks,
        OwnerModuleCapability.executeHandover,
      };

  /// Trả về `true` nếu [role] được phép thực hiện [capability].
  bool canPerform(FleetMemberRole role, OwnerModuleCapability capability) {
    return switch (role) {
      FleetMemberRole.fleetOwner => true,
      FleetMemberRole.fleetStaff => _staffAllowedCapabilities.contains(
        capability,
      ),
    };
  }

  /// Trả về [FailureResult] với mã `FLEET_STAFF_FORBIDDEN` nếu vai trò không đủ quyền.
  Result<void> assertAuthorized(
    FleetMemberRole role,
    OwnerModuleCapability capability, {
    String? customMessage,
  }) {
    if (canPerform(role, capability)) {
      return const Success<void>(null);
    }
    return FailureResult<void>(
      ValidationFailure(
        code: 'FLEET_STAFF_FORBIDDEN',
        message: customMessage ?? 'Nhân viên giao nhận (FLEET_STAFF) chỉ được xem/cập nhật lịch xe và thực hiện Check-in/Check-out.',
      ),
    );
  }
}
