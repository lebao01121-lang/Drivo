import 'package:drivo_core/drivo_core.dart';

import 'chauffeur_entities.dart';

/// Hợp đồng kho dữ liệu cho WS 3: Dịch vụ Có tài xế biển vàng, Empty-Leg & RFQ.
abstract interface class ChauffeurRepository {
  Future<Result<List<ChauffeurOffering>>> fetchChauffeurOfferings({
    String? cityCode,
  });

  Future<Result<ChauffeurBooking>> createChauffeurBooking({
    required ChauffeurOffering offering,
    required String pickupAddress,
    required String dropoffAddress,
    required DateTime pickupAtUtc,
    required List<PassengerManifestEntry> passengers,
    required ElectronicTransportContract contract,
    required String idempotencyKey,
  });

  Future<Result<List<EmptyLegDeal>>> fetchEmptyLegDeals({String? cityCode});

  Future<Result<ChauffeurBooking>> bookEmptyLegCharter({
    required EmptyLegDeal deal,
    required List<PassengerManifestEntry> passengers,
    required ElectronicTransportContract contract,
    required String idempotencyKey,
  });

  Future<Result<List<RfqRequest>>> fetchRfqRequests();

  Future<Result<RfqRequest>> submitRfqRequest({
    required RfqEventType eventType,
    required String title,
    required String cityCode,
    required List<String> stops,
    required DateTime eventStartAtUtc,
    required DateTime eventEndAtUtc,
    required int passengerCount,
    required int requestedSeatClass,
    required String notes,
    required String idempotencyKey,
  });

  Future<Result<RfqRequest>> awardRfqBid({
    required String rfqId,
    required String bidId,
    required String idempotencyKey,
  });

  Future<Result<List<DriverDispatchOrder>>> fetchDriverDispatchOrders();

  Future<Result<DriverDispatchOrder>> transitionDriverDispatch({
    required String dispatchId,
    required DriverDispatchStatus nextStatus,
    required String idempotencyKey,
  });
}
