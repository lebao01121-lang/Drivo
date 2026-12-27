import 'package:meta/meta.dart';

/// Mục chuyến đi của Khách thuê ánh xạ 1-1 với 12 trạng thái Booking State Machine.
@immutable
final class RenterTripItem {
  const RenterTripItem({
    required this.bookingId,
    required this.vehicleId,
    required this.vehicleTitle,
    required this.statusApiValue,
    required this.startAtUtc,
    required this.endAtUtc,
    required this.totalCustomerVnd,
    required this.securityDepositVnd,
    this.isEvVehicle = false,
  });

  final String bookingId;
  final String vehicleId;
  final String vehicleTitle;
  final String statusApiValue;
  final DateTime startAtUtc;
  final DateTime endAtUtc;
  final int totalCustomerVnd;
  final int securityDepositVnd;
  final bool isEvVehicle;

  bool get canCheckIn => statusApiValue == 'READY_FOR_HANDOVER';
  bool get isActiveInProgress => statusApiValue == 'IN_PROGRESS';
  bool get canReview => statusApiValue == 'COMPLETED';
  bool get canOpenDispute => statusApiValue == 'SETTLEMENT_WINDOW_24H';
}

abstract interface class RenterTripsRepository {
  Future<List<RenterTripItem>> loadTrips();
  void upsertLocalTrip(RenterTripItem item);
}
