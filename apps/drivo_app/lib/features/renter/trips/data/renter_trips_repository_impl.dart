import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/renter_trips_entities.dart';

final class RenterTripsRepositoryImpl implements RenterTripsRepository {
  final List<RenterTripItem> _trips = <RenterTripItem>[
    RenterTripItem(
      bookingId: 'bk_mvp_demo_001',
      vehicleId: 'veh_hcmc_xpander_01',
      vehicleTitle: 'Mitsubishi Xpander AT · 7 chỗ',
      statusApiValue: 'READY_FOR_HANDOVER',
      startAtUtc: DateTime.utc(2026, 12, 20, 2, 0),
      endAtUtc: DateTime.utc(2026, 12, 23, 2, 0),
      totalCustomerVnd: 2970000,
      securityDepositVnd: 15000000,
    ),
    RenterTripItem(
      bookingId: 'bk_mvp_ev_002',
      vehicleId: 'veh_hcmc_vf8_02',
      vehicleTitle: 'VinFast VF 8 Eco · 5 chỗ EV',
      statusApiValue: 'IN_PROGRESS',
      startAtUtc: DateTime.utc(2026, 12, 12, 2, 0),
      endAtUtc: DateTime.utc(2026, 12, 14, 2, 0),
      totalCustomerVnd: 3570000,
      securityDepositVnd: 15000000,
      isEvVehicle: true,
    ),
    RenterTripItem(
      bookingId: 'bk_mvp_done_003',
      vehicleId: 'veh_hcmc_carnival_lux_04',
      vehicleTitle: 'Kia Carnival Signature · 7 chỗ',
      statusApiValue: 'COMPLETED',
      startAtUtc: DateTime.utc(2026, 12, 1, 2, 0),
      endAtUtc: DateTime.utc(2026, 12, 3, 2, 0),
      totalCustomerVnd: 5190000,
      securityDepositVnd: 30000000,
    ),
  ];

  @override
  Future<List<RenterTripItem>> loadTrips() async =>
      List<RenterTripItem>.unmodifiable(_trips);

  @override
  void upsertLocalTrip(RenterTripItem item) {
    _trips.removeWhere((t) => t.bookingId == item.bookingId);
    _trips.insert(0, item);
  }
}

final renterTripsRepositoryProvider = Provider<RenterTripsRepository>(
  (ref) => RenterTripsRepositoryImpl(),
);
