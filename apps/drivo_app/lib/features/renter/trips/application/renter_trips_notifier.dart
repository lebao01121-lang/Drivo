import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/supabase/supabase_booking_service.dart';
import '../../../../shared/domain/booking_sync_bus.dart';
import '../data/renter_trips_repository_impl.dart';
import '../domain/renter_trips_entities.dart';

final class RenterTripsNotifier extends Notifier<List<RenterTripItem>> {
  StreamSubscription<List<RemoteBookingRecord>>? _realtimeSub;
  List<RenterTripItem> _localItems = const <RenterTripItem>[];
  List<RemoteBookingRecord> _remoteItems = const <RemoteBookingRecord>[];

  @override
  List<RenterTripItem> build() {
    final repo = ref.read(renterTripsRepositoryProvider);
    final supaBookings = ref.read(supabaseBookingServiceProvider);

    ref.onDispose(() {
      unawaited(_realtimeSub?.cancel());
      _realtimeSub = null;
    });

    // Lắng nghe thay đổi từ bus cục bộ (chế độ demo offline).
    ref.listen<List<SharedBookingOrder>>(sharedBookingSyncBusProvider, (
      prev,
      next,
    ) {
      if (ref.mounted) {
        state = _mergeAll(next);
      }
    });

    unawaited(
      repo.loadTrips().then((items) {
        if (!ref.mounted) {
          return;
        }
        _localItems = items;
        state = _mergeAll(ref.read(sharedBookingSyncBusProvider));
      }),
    );

    if (supaBookings.isAvailable) {
      unawaited(
        supaBookings.fetchRenterBookings().then((records) {
          if (!ref.mounted) {
            return;
          }
          _remoteItems = records;
          state = _mergeAll(ref.read(sharedBookingSyncBusProvider));
        }),
      );

      final uid = supaBookings.currentUserId;
      _realtimeSub = supaBookings.watchBookings().listen((records) {
        if (!ref.mounted) {
          return;
        }
        _remoteItems = uid == null
            ? records
            : records
                  .where((r) => r.renterId == uid)
                  .toList(growable: false);
        state = _mergeAll(ref.read(sharedBookingSyncBusProvider));
      });
    }

    return const <RenterTripItem>[];
  }

  Future<void> refresh() async {
    final supaBookings = ref.read(supabaseBookingServiceProvider);
    if (supaBookings.isAvailable) {
      _remoteItems = await supaBookings.fetchRenterBookings();
    }
    if (ref.mounted) {
      state = _mergeAll(ref.read(sharedBookingSyncBusProvider));
    }
  }

  void addCreatedTrip(RenterTripItem item) {
    ref.read(renterTripsRepositoryProvider).upsertLocalTrip(item);
    _localItems = <RenterTripItem>[
      item,
      ..._localItems.where((existing) => existing.bookingId != item.bookingId),
    ];
    state = _mergeAll(ref.read(sharedBookingSyncBusProvider));
  }

  List<RenterTripItem> _mergeAll(List<SharedBookingOrder> busOrders) {
    final byId = <String, RenterTripItem>{};

    // 1. Seed cục bộ
    for (final item in _localItems) {
      byId[item.bookingId] = item;
    }

    // 2. Đơn từ bus cục bộ (demo offline — mới hơn seed)
    for (final order in busOrders) {
      byId[order.bookingCode] = RenterTripItem(
        bookingId: order.bookingCode,
        vehicleId: order.vehicleId,
        vehicleTitle: order.vehicleTitle,
        statusApiValue: _mapToTripStatus(order.status),
        startAtUtc: order.startAtUtc,
        endAtUtc: order.endAtUtc,
        totalCustomerVnd: order.totalVnd,
        securityDepositVnd: order.securityDepositVnd,
        isEvVehicle: order.isEvVehicle,
      );
    }

    // 3. Đơn thật từ Supabase (ưu tiên cao nhất)
    for (final rec in _remoteItems) {
      byId[rec.bookingCode] = RenterTripItem(
        bookingId: rec.bookingCode,
        vehicleId: rec.vehicleId,
        vehicleTitle: rec.vehicleName,
        statusApiValue: _mapToTripStatus(rec.status),
        startAtUtc: rec.startTimeUtc,
        endAtUtc: rec.endTimeUtc,
        totalCustomerVnd: rec.totalVnd,
        securityDepositVnd: 0,
        isEvVehicle:
            rec.vehicleName.toLowerCase().contains('vf ') ||
            rec.vehicleName.toLowerCase().contains('ev'),
      );
    }

    final merged = byId.values.toList(growable: false);
    return List<RenterTripItem>.unmodifiable(merged);
  }

  String _mapToTripStatus(String raw) => switch (raw.toUpperCase()) {
    'PENDING_OWNER_APPROVAL' => 'PENDING_APPROVAL',
    'APPROVED' => 'READY_FOR_HANDOVER',
    'REJECTED' => 'CANCELLED',
    'CANCELLED' => 'CANCELLED',
    'COMPLETED' => 'COMPLETED',
    _ => raw.toUpperCase(),
  };
}

final renterTripsNotifierProvider =
    NotifierProvider.autoDispose<RenterTripsNotifier, List<RenterTripItem>>(
      RenterTripsNotifier.new,
    );
