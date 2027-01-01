import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bản ghi đơn đặt xe cục bộ dùng chung giữa luồng Khách thuê và Chủ xe
/// (đặt trong `shared/domain` để tuân thủ Clean Architecture, không import chéo `renter <-> owner`).
@immutable
final class SharedBookingOrder {
  const SharedBookingOrder({
    required this.bookingCode,
    required this.vehicleId,
    required this.vehicleTitle,
    required this.vehiclePlate,
    required this.renterName,
    required this.pickupLabel,
    required this.startAtUtc,
    required this.endAtUtc,
    required this.days,
    required this.totalVnd,
    required this.securityDepositVnd,
    required this.status,
    required this.createdAtUtc,
    this.isEvVehicle = false,
    this.rejectionReason,
  });

  final String bookingCode;
  final String vehicleId;
  final String vehicleTitle;
  final String vehiclePlate;
  final String renterName;
  final String pickupLabel;
  final DateTime startAtUtc;
  final DateTime endAtUtc;
  final int days;
  final int totalVnd;
  final int securityDepositVnd;
  /// `PENDING_OWNER_APPROVAL` | `APPROVED` | `REJECTED` | `CANCELLED` | `COMPLETED`
  final String status;
  final DateTime createdAtUtc;
  final bool isEvVehicle;
  final String? rejectionReason;

  SharedBookingOrder copyWith({
    String? status,
    String? rejectionReason,
  }) {
    return SharedBookingOrder(
      bookingCode: bookingCode,
      vehicleId: vehicleId,
      vehicleTitle: vehicleTitle,
      vehiclePlate: vehiclePlate,
      renterName: renterName,
      pickupLabel: pickupLabel,
      startAtUtc: startAtUtc,
      endAtUtc: endAtUtc,
      days: days,
      totalVnd: totalVnd,
      securityDepositVnd: securityDepositVnd,
      status: status ?? this.status,
      createdAtUtc: createdAtUtc,
      isEvVehicle: isEvVehicle,
      rejectionReason: rejectionReason ?? this.rejectionReason,
    );
  }
}

/// Bus đồng bộ đơn đặt xe trong bộ nhớ (fallback khi dùng tài khoản demo / chưa đăng nhập Supabase).
final class SharedBookingSyncBus extends Notifier<List<SharedBookingOrder>> {
  @override
  List<SharedBookingOrder> build() => const <SharedBookingOrder>[];

  void upsertOrder(SharedBookingOrder order) {
    state = <SharedBookingOrder>[
      order,
      ...state.where((item) => item.bookingCode != order.bookingCode),
    ];
  }

  void updateStatus({
    required String bookingCode,
    required String status,
    String? rejectionReason,
  }) {
    state = state
        .map(
          (item) => item.bookingCode == bookingCode
              ? item.copyWith(status: status, rejectionReason: rejectionReason)
              : item,
        )
        .toList(growable: false);
  }
}

final sharedBookingSyncBusProvider =
    NotifierProvider<SharedBookingSyncBus, List<SharedBookingOrder>>(
      SharedBookingSyncBus.new,
    );
