import 'package:drivo_core/drivo_core.dart';

import 'fleet_v15_entities.dart';

/// Hợp đồng truy xuất dữ liệu Mini-SaaS V1.5: P&L theo xe, DPA Luật 91/2025,
/// Đơn khách riêng và cấu hình Miễn thế chấp (Zero-Deposit Opt-In).
abstract interface class FleetV15Repository {
  Future<Result<List<VehiclePnlInput>>> fetchVehiclePnlInputs({
    required String orgId,
    required String periodCode,
  });

  Future<Result<DpaConsentAgreement>> fetchDpaAgreement({
    required String orgId,
  });

  Future<Result<DpaConsentAgreement>> signDpaAgreement({
    required String orgId,
    required String dpaVersion,
    required String signerFullName,
    required String otpCode,
  });

  Future<Result<List<PrivateCustomerOrder>>> fetchPrivateOrders({
    required String orgId,
  });

  Future<Result<PrivateCustomerOrder>> createPrivateOrder({
    required String orgId,
    required String vehicleId,
    required String licensePlate,
    required String vehicleTitle,
    required String customerName,
    required String customerPhone,
    required bool customerDataConsentGranted,
    required String dpaAgreementId,
    required DateTime startAtUtc,
    required DateTime endAtUtc,
    required Money totalRevenue,
    required Money saasServiceFee,
    String note = '',
  });

  Future<Result<List<VehicleZeroDepositPolicy>>> fetchZeroDepositPolicies();

  Future<Result<VehicleZeroDepositPolicy>> updateZeroDepositPolicy({
    required String vehicleId,
    required bool allowZeroDepositOptIn,
    required Money ownerMinDeposit,
  });
}
