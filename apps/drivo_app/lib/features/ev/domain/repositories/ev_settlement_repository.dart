import 'package:drivo_core/drivo_core.dart';

import '../entities/ev_settlement_entities.dart';

/// Hợp đồng truy xuất chính sách EV, đối soát ΔSoC và kết nối Telemetry OEM OAuth2 (WS 5 — V2.0).
abstract interface class EvSettlementRepository {
  Future<Result<EvSettlementPolicyConfig>> loadPolicyConfig();

  Future<Result<EvBatterySettlementResult>> previewOrSubmitSettlement(
    EvBatterySettlementInput input,
  );

  Future<Result<void>> acknowledgeVGreenCompliance({
    required String bookingId,
    required String actorRole,
  });

  Future<Result<EvOemTelemetrySnapshot>> connectEvOemOAuth({
    required String vehicleId,
    required String oemProvider,
    required bool ownerConsentGranted,
  });

  Future<Result<EvOemTelemetrySnapshot>> fetchEvOemTelemetryOrFallback({
    required String vehicleId,
    required String oemProvider,
    required double fallbackOcrSocPercent,
    required int fallbackOcrRangeKm,
    bool simulateOemOutage = false,
  });

  Future<Result<EvPartnerChargingInvoice>> syncPartnerChargingInvoice({
    required String vehicleId,
    required String bookingId,
    required String partnerStationNetwork,
    required double kwhDelivered,
  });
}
