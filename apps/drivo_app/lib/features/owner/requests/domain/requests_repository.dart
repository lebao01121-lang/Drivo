import 'package:drivo_core/drivo_core.dart';

import 'request_entities.dart';

/// Hợp đồng truy vấn và duyệt/từ chối yêu cầu đặt xe (kèm `Idempotency-Key`).
abstract interface class OwnerRequestsRepository {
  Future<Result<List<OwnerBookingRequest>>> fetchRequests();

  Future<Result<OwnerBookingRequest>> approveRequest({
    required String bookingId,
    required String idempotencyKey,
  });

  Future<Result<OwnerBookingRequest>> rejectRequest({
    required String bookingId,
    required String reason,
    required String idempotencyKey,
  });
}
