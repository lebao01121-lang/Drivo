import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/renter_trips_repository_impl.dart';
import '../domain/renter_trips_entities.dart';

final class RenterTripsNotifier extends Notifier<List<RenterTripItem>> {
  @override
  List<RenterTripItem> build() {
    final repo = ref.read(renterTripsRepositoryProvider);
    repo.loadTrips().then((items) {
      state = items;
    });
    return const <RenterTripItem>[];
  }

  void addCreatedTrip(RenterTripItem item) {
    ref.read(renterTripsRepositoryProvider).upsertLocalTrip(item);
    state = <RenterTripItem>[
      item,
      ...state.where((existing) => existing.bookingId != item.bookingId),
    ];
  }
}

final renterTripsNotifierProvider =
    NotifierProvider.autoDispose<RenterTripsNotifier, List<RenterTripItem>>(
      RenterTripsNotifier.new,
    );
