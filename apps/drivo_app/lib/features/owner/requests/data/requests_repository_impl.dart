import 'dart:convert';

import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../../../core/network/api_client_provider.dart';
import '../domain/request_entities.dart';
import '../domain/requests_repository.dart';

/// Đọc tham số động SLA duyệt yêu cầu đặt xe từ `SystemConfig`.
final class RequestSlaPolicyMapper {
  const RequestSlaPolicyMapper();

  static const String _sandboxFallbackJson = '''
{
  "version": "owner-requests-fallback-v1",
  "updatedAt": "2026-12-13T00:00:00.000Z",
  "configs": {
    "requests.sla_urgent_threshold_minutes": 5,
    "requests.night_window_start_hour_vn": 22,
    "requests.night_window_end_hour_vn": 7
  }
}
''';

  static final PublicSystemConfigResponseDto _fallbackDto =
      PublicSystemConfigResponseDto.fromJson(
        jsonDecode(_sandboxFallbackJson) as Map<String, Object?>,
      );

  RequestSlaPolicy fromSystemConfig(SystemConfigState state) {
    final dto = state.dto;
    int readInt(List<String> keys) =>
        dto.readInt(keys) ?? _fallbackDto.readInt(keys) ?? 0;

    return RequestSlaPolicy(
      approvalSlaMinutes: state.ownerApprovalMinutes,
      urgentThresholdMinutes: readInt(const <String>[
        'requests.sla_urgent_threshold_minutes',
      ]),
      nightWindowStartHourVn: readInt(const <String>[
        'requests.night_window_start_hour_vn',
      ]),
      nightWindowEndHourVn: readInt(const <String>[
        'requests.night_window_end_hour_vn',
      ]),
    );
  }
}

/// Repository xử lý yêu cầu đặt xe (Request-to-Book 1 xe/lần) gọi `DrivoApiClient` kèm `Idempotency-Key`.
final class OwnerRequestsRepositoryImpl implements OwnerRequestsRepository {
  OwnerRequestsRepositoryImpl({
    required this.apiClient,
    required this.isBackendLive,
  }) {
    _seedPreviewRequests();
  }

  final DrivoApiClient apiClient;
  final bool Function() isBackendLive;
  final List<OwnerBookingRequest> _requests = <OwnerBookingRequest>[];

  void _seedPreviewRequests() {
    final now = DateTime.now().toUtc();
    _requests.addAll(<OwnerBookingRequest>[
      OwnerBookingRequest(
        bookingId: 'bk-req-2026-01',
        vehicleId: 'veh-hcm-001',
        vehicleTitle: 'VinFast VF 8 Plus 2025',
        licensePlate: '51K-882.19',
        renterDisplayName: 'Lê Hoàng Nam',
        renterKycVerified: true,
        renterLicenseClass: 'B (Số tự động)',
        startAtUtc: now.add(const Duration(days: 2)),
        endAtUtc: now.add(const Duration(days: 4)),
        createdAtUtc: now.subtract(const Duration(minutes: 4)),
        rentalBase: const Money.vnd(2700000),
        ownerEstimatedNet: const Money.vnd(2041200),
        deliveryRequested: true,
        deliveryAreaMasked: 'Quận 7, TP.HCM (~6 km)',
        status: OwnerRequestStatus.pendingApproval,
      ),
      OwnerBookingRequest(
        bookingId: 'bk-req-2026-02',
        vehicleId: 'veh-hcm-002',
        vehicleTitle: 'Mitsubishi Xpander Cross 2024',
        licensePlate: '51H-456.78',
        renterDisplayName: 'Phạm Thảo Vy',
        renterKycVerified: true,
        renterLicenseClass: 'B2 (AT & MT)',
        startAtUtc: now.add(const Duration(days: 3)),
        endAtUtc: now.add(const Duration(days: 6)),
        createdAtUtc: now.subtract(const Duration(minutes: 11)),
        rentalBase: const Money.vnd(2850000),
        ownerEstimatedNet: const Money.vnd(2154600),
        deliveryRequested: false,
        status: OwnerRequestStatus.pendingApproval,
      ),
    ]);
  }

  @override
  Future<Result<List<OwnerBookingRequest>>> fetchRequests() async {
    return Success<List<OwnerBookingRequest>>(
      List<OwnerBookingRequest>.unmodifiable(_requests),
    );
  }

  @override
  Future<Result<OwnerBookingRequest>> approveRequest({
    required String bookingId,
    required String idempotencyKey,
  }) async {
    final index = _requests.indexWhere((r) => r.bookingId == bookingId);
    if (index < 0) {
      return const FailureResult<OwnerBookingRequest>(
        ValidationFailure(
          code: 'BOOKING_REQUEST_NOT_FOUND',
          message: 'Không tìm thấy yêu cầu đặt xe.',
        ),
      );
    }

    if (isBackendLive()) {
      await apiClient.approveBooking(bookingId, idempotencyKey: idempotencyKey);
    }

    final updated = _requests[index].copyWith(
      status: OwnerRequestStatus.approved,
      decidedAtUtc: DateTime.now().toUtc(),
    );
    _requests[index] = updated;
    return Success<OwnerBookingRequest>(updated);
  }

  @override
  Future<Result<OwnerBookingRequest>> rejectRequest({
    required String bookingId,
    required String reason,
    required String idempotencyKey,
  }) async {
    final index = _requests.indexWhere((r) => r.bookingId == bookingId);
    if (index < 0) {
      return const FailureResult<OwnerBookingRequest>(
        ValidationFailure(
          code: 'BOOKING_REQUEST_NOT_FOUND',
          message: 'Không tìm thấy yêu cầu đặt xe.',
        ),
      );
    }

    if (isBackendLive()) {
      await apiClient.cancelBooking(
        bookingId,
        CancelBookingRequestDto(
          cancelledBy: 'OWNER',
          reason: reason,
          isHolidayBooking: false,
          isNoShow: false,
        ),
        idempotencyKey: idempotencyKey,
      );
    }

    final updated = _requests[index].copyWith(
      status: OwnerRequestStatus.rejected,
      decidedAtUtc: DateTime.now().toUtc(),
      rejectionReason: reason,
    );
    _requests[index] = updated;
    return Success<OwnerBookingRequest>(updated);
  }
}

final requestSlaPolicyMapperProvider = Provider<RequestSlaPolicyMapper>(
  (ref) => const RequestSlaPolicyMapper(),
);

final ownerRequestsRepositoryProvider = Provider<OwnerRequestsRepository>((
  ref,
) {
  final apiClient = ref.watch(drivoApiClientProvider);
  return OwnerRequestsRepositoryImpl(
    apiClient: apiClient,
    isBackendLive: () =>
        ref.read(systemConfigProvider).source == SystemConfigSource.liveBackend,
  );
});
