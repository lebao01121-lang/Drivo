import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../../../core/supabase/supabase_booking_service.dart';
import '../../../../shared/domain/booking_sync_bus.dart';
import '../../fleet/application/fleet_controller.dart';
import '../../fleet/domain/fleet_role.dart';
import '../data/requests_repository_impl.dart';
import '../domain/request_entities.dart';
import '../domain/request_usecases.dart';

/// Trạng thái danh sách yêu cầu đặt xe (Request-to-Book 1 xe/lần) & bộ đếm SLA 15 phút.
final class OwnerRequestsState {
  const OwnerRequestsState({
    required this.policy,
    required this.activeRole,
    required this.requests,
    required this.slaByBookingId,
    this.isLoading = false,
    this.processingBookingId,
    this.errorMessage,
    this.feedbackMessage,
  });

  final RequestSlaPolicy policy;
  final FleetMemberRole activeRole;
  final List<OwnerBookingRequest> requests;
  final Map<String, RequestSlaSnapshot> slaByBookingId;
  final bool isLoading;
  final String? processingBookingId;
  final String? errorMessage;
  final String? feedbackMessage;

  bool get canDecideRequests => const FleetPermissionPolicy().canPerform(
    activeRole,
    OwnerModuleCapability.decideRequests,
  );

  int get pendingCount => requests
      .where((r) => r.status == OwnerRequestStatus.pendingApproval)
      .length;

  OwnerRequestsState copyWith({
    RequestSlaPolicy? policy,
    FleetMemberRole? activeRole,
    List<OwnerBookingRequest>? requests,
    Map<String, RequestSlaSnapshot>? slaByBookingId,
    bool? isLoading,
    String? processingBookingId,
    bool clearProcessing = false,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return OwnerRequestsState(
      policy: policy ?? this.policy,
      activeRole: activeRole ?? this.activeRole,
      requests: requests ?? this.requests,
      slaByBookingId: slaByBookingId ?? this.slaByBookingId,
      isLoading: isLoading ?? this.isLoading,
      processingBookingId: clearProcessing
          ? null
          : (processingBookingId ?? this.processingBookingId),
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

final requestSlaPolicyProvider = Provider.autoDispose<RequestSlaPolicy>((ref) {
  final sysConfig = ref.watch(systemConfigProvider);
  final mapper = ref.watch(requestSlaPolicyMapperProvider);
  return mapper.fromSystemConfig(sysConfig);
});

/// Controller Riverpod 3.x (`autoDispose`) cho luồng duyệt yêu cầu đặt xe (SLA 15p + khung đêm).
final class OwnerRequestsController extends Notifier<OwnerRequestsState> {
  static const Uuid _uuid = Uuid();
  static const EvaluateRequestSlaUseCase _slaEvaluator =
      EvaluateRequestSlaUseCase();

  StreamSubscription<List<RemoteBookingRecord>>? _realtimeSub;
  Timer? _pollTimer;
  List<OwnerBookingRequest> _baseRequests = const <OwnerBookingRequest>[];
  List<RemoteBookingRecord> _remoteRequests = const <RemoteBookingRecord>[];

  @override
  OwnerRequestsState build() {
    final policy = ref.watch(requestSlaPolicyProvider);
    final activeRole = ref.watch(ownerActiveFleetRoleProvider);
    final supaBookings = ref.read(supabaseBookingServiceProvider);

    ref.onDispose(() {
      unawaited(_realtimeSub?.cancel());
      _realtimeSub = null;
      _pollTimer?.cancel();
      _pollTimer = null;
    });

    // Đồng bộ ngay khi Khách thuê đặt xe trong chế độ demo cục bộ.
    ref.listen<List<SharedBookingOrder>>(sharedBookingSyncBusProvider, (
      prev,
      next,
    ) {
      if (ref.mounted) {
        _emitMerged(next);
      }
    });

    // Đồng bộ Realtime + polling dự phòng 8s từ Supabase `public.bookings`.
    if (supaBookings.isAvailable) {
      _realtimeSub = supaBookings.watchBookings().listen(
        (records) {
          if (!ref.mounted) {
            return;
          }
          _remoteRequests = records;
          _emitMerged(ref.read(sharedBookingSyncBusProvider));
        },
        onError: (_) {
          // Đã có polling dự phòng 8s đảm bảo vẫn đồng bộ liên tục.
        },
      );
      _pollTimer = Timer.periodic(const Duration(seconds: 8), (_) {
        if (ref.mounted) {
          unawaited(_refreshRemoteSilently());
        }
      });
    }

    Future<void>.microtask(loadRequests);
    return OwnerRequestsState(
      policy: policy,
      activeRole: activeRole,
      requests: const <OwnerBookingRequest>[],
      slaByBookingId: const <String, RequestSlaSnapshot>{},
      isLoading: true,
    );
  }

  Future<void> loadRequests() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    final repo = ref.read(ownerRequestsRepositoryProvider);
    final supaBookings = ref.read(supabaseBookingServiceProvider);
    final result = await repo.fetchRequests();
    if (supaBookings.isAvailable) {
      _remoteRequests = await supaBookings.fetchOwnerBookings();
    }
    if (!ref.mounted) {
      return;
    }
    result.when(
      success: (requests) {
        _baseRequests = requests;
        final merged = _mergeRequests(
          ref.read(sharedBookingSyncBusProvider),
        );
        final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
        state = state.copyWith(
          requests: merged,
          slaByBookingId: _computeSlaMap(merged, nowUtc),
          isLoading: false,
        );
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
      },
    );
  }

  Future<void> _refreshRemoteSilently() async {
    final supaBookings = ref.read(supabaseBookingServiceProvider);
    if (!supaBookings.isAvailable) {
      return;
    }
    final latest = await supaBookings.fetchOwnerBookings();
    if (!ref.mounted) {
      return;
    }
    _remoteRequests = latest;
    _emitMerged(ref.read(sharedBookingSyncBusProvider));
  }

  void _emitMerged(List<SharedBookingOrder> busOrders) {
    final merged = _mergeRequests(busOrders);
    final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    state = state.copyWith(
      requests: merged,
      slaByBookingId: _computeSlaMap(merged, nowUtc),
      isLoading: false,
    );
  }

  List<OwnerBookingRequest> _mergeRequests(List<SharedBookingOrder> busOrders) {
    final byId = <String, OwnerBookingRequest>{};

    // 1. Seed mẫu
    for (final req in _baseRequests) {
      byId[req.bookingId] = req;
    }

    // 2. Đơn từ bus cục bộ (demo offline)
    for (final order in busOrders) {
      final netVnd = (order.totalVnd * 0.85).round();
      byId[order.bookingCode] = OwnerBookingRequest(
        bookingId: order.bookingCode,
        vehicleId: order.vehicleId,
        vehicleTitle: order.vehicleTitle,
        licensePlate: order.vehiclePlate,
        renterDisplayName: order.renterName,
        renterKycVerified: true,
        renterLicenseClass: 'B (Số tự động)',
        startAtUtc: order.startAtUtc,
        endAtUtc: order.endAtUtc,
        createdAtUtc: order.createdAtUtc,
        rentalBase: Money.vnd(order.totalVnd),
        ownerEstimatedNet: Money.vnd(netVnd),
        deliveryRequested: order.pickupLabel.isNotEmpty,
        deliveryAreaMasked: order.pickupLabel.isNotEmpty
            ? order.pickupLabel
            : null,
        status: _mapRemoteStatus(order.status),
        rejectionReason: order.rejectionReason,
      );
    }

    // 3. Đơn thật từ Supabase (ưu tiên cao nhất)
    for (final rec in _remoteRequests) {
      final netVnd = (rec.totalVnd * 0.85).round();
      byId[rec.bookingCode] = OwnerBookingRequest(
        bookingId: rec.bookingCode,
        vehicleId: rec.vehicleId,
        vehicleTitle: rec.vehicleName,
        licensePlate: rec.vehiclePlate.isNotEmpty ? rec.vehiclePlate : '51K-888.88',
        renterDisplayName: rec.renterName,
        renterKycVerified: true,
        renterLicenseClass: 'B (Số tự động)',
        startAtUtc: rec.startTimeUtc,
        endAtUtc: rec.endTimeUtc,
        createdAtUtc: rec.createdAtUtc,
        rentalBase: Money.vnd(rec.totalVnd),
        ownerEstimatedNet: Money.vnd(netVnd),
        deliveryRequested: rec.pickupLabel.isNotEmpty,
        deliveryAreaMasked: rec.pickupLabel.isNotEmpty ? rec.pickupLabel : null,
        status: _mapRemoteStatus(rec.status),
        rejectionReason: rec.rejectionReason.isNotEmpty
            ? rec.rejectionReason
            : null,
      );
    }

    final list = byId.values.toList(growable: false)
      ..sort((a, b) => b.createdAtUtc.compareTo(a.createdAtUtc));
    return List<OwnerBookingRequest>.unmodifiable(list);
  }

  OwnerRequestStatus _mapRemoteStatus(String raw) => switch (raw.toUpperCase()) {
    'APPROVED' || 'CONFIRMED' => OwnerRequestStatus.approved,
    'REJECTED' || 'CANCELLED' => OwnerRequestStatus.rejected,
    'EXPIRED' => OwnerRequestStatus.expired,
    _ => OwnerRequestStatus.pendingApproval,
  };

  /// Cập nhật đếm ngược SLA trực tiếp mỗi giây từ đồng hồ server.
  void refreshSlaCountdowns([DateTime? customNowUtc]) {
    final nowUtc =
        customNowUtc ?? ref.read(systemConfigProvider).serverAdjustedNowUtc;
    state = state.copyWith(
      slaByBookingId: _computeSlaMap(state.requests, nowUtc),
    );
  }

  Future<Result<OwnerBookingRequest>> approveRequest(String bookingId) async {
    final target = state.requests
        .where((r) => r.bookingId == bookingId)
        .firstOrNull;
    if (target == null) {
      const err = ValidationFailure(
        code: 'BOOKING_REQUEST_NOT_FOUND',
        message: 'Không tìm thấy yêu cầu đặt xe.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<OwnerBookingRequest>(err);
    }

    state = state.copyWith(processingBookingId: bookingId, clearMessages: true);
    final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    // Đồng bộ quyết định duyệt sang Supabase & bus cục bộ.
    final isSyncedOrder =
        _remoteRequests.any((r) => r.bookingCode == bookingId) ||
        ref
            .read(sharedBookingSyncBusProvider)
            .any((o) => o.bookingCode == bookingId);

    if (isSyncedOrder) {
      final supaBookings = ref.read(supabaseBookingServiceProvider);
      if (supaBookings.isAvailable) {
        await supaBookings.updateBookingDecision(
          bookingCodeOrId: bookingId,
          status: 'APPROVED',
          assignOwner: true,
        );
      }
      ref
          .read(sharedBookingSyncBusProvider.notifier)
          .updateStatus(bookingCode: bookingId, status: 'APPROVED');
      final updated = target.copyWith(
        status: OwnerRequestStatus.approved,
        decidedAtUtc: nowUtc,
      );
      if (ref.mounted) {
        final nextList = state.requests
            .map((r) => r.bookingId == bookingId ? updated : r)
            .toList(growable: false);
        state = state.copyWith(
          requests: List<OwnerBookingRequest>.unmodifiable(nextList),
          slaByBookingId: _computeSlaMap(nextList, nowUtc),
          clearProcessing: true,
          feedbackMessage:
              'Đã duyệt đơn ${updated.bookingId}. Khách thuê sẽ thấy trạng thái cập nhật ngay.',
        );
      }
      return Success<OwnerBookingRequest>(updated);
    }

    final useCase = DecideBookingRequestUseCase(
      repository: ref.read(ownerRequestsRepositoryProvider),
    );
    final result = await useCase.approve(
      request: target,
      actorRole: state.activeRole,
      policy: state.policy,
      serverNowUtc: nowUtc,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (updated) {
        final nextList = state.requests
            .map((r) => r.bookingId == bookingId ? updated : r)
            .toList(growable: false);
        state = state.copyWith(
          requests: List<OwnerBookingRequest>.unmodifiable(nextList),
          slaByBookingId: _computeSlaMap(nextList, nowUtc),
          clearProcessing: true,
          feedbackMessage:
              'Đã duyệt đơn ${updated.bookingId}. Hệ thống đã khóa lịch cứng và sinh Hợp đồng điện tử.',
        );
        return Success<OwnerBookingRequest>(updated);
      },
      failure: (failure) {
        state = state.copyWith(
          clearProcessing: true,
          errorMessage: failure.message,
        );
        return FailureResult<OwnerBookingRequest>(failure);
      },
    );
  }

  Future<Result<OwnerBookingRequest>> rejectRequest({
    required String bookingId,
    required String reason,
  }) async {
    final target = state.requests
        .where((r) => r.bookingId == bookingId)
        .firstOrNull;
    if (target == null) {
      const err = ValidationFailure(
        code: 'BOOKING_REQUEST_NOT_FOUND',
        message: 'Không tìm thấy yêu cầu đặt xe.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<OwnerBookingRequest>(err);
    }

    state = state.copyWith(processingBookingId: bookingId, clearMessages: true);
    final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final isSyncedOrder =
        _remoteRequests.any((r) => r.bookingCode == bookingId) ||
        ref
            .read(sharedBookingSyncBusProvider)
            .any((o) => o.bookingCode == bookingId);

    if (isSyncedOrder) {
      final supaBookings = ref.read(supabaseBookingServiceProvider);
      if (supaBookings.isAvailable) {
        await supaBookings.updateBookingDecision(
          bookingCodeOrId: bookingId,
          status: 'REJECTED',
          rejectionReason: reason,
          assignOwner: true,
        );
      }
      ref
          .read(sharedBookingSyncBusProvider.notifier)
          .updateStatus(
            bookingCode: bookingId,
            status: 'REJECTED',
            rejectionReason: reason,
          );
      final updated = target.copyWith(
        status: OwnerRequestStatus.rejected,
        decidedAtUtc: nowUtc,
        rejectionReason: reason,
      );
      if (ref.mounted) {
        final nextList = state.requests
            .map((r) => r.bookingId == bookingId ? updated : r)
            .toList(growable: false);
        state = state.copyWith(
          requests: List<OwnerBookingRequest>.unmodifiable(nextList),
          slaByBookingId: _computeSlaMap(nextList, nowUtc),
          clearProcessing: true,
          feedbackMessage:
              'Đã từ chối đơn ${updated.bookingId}. Khách thuê đã nhận thông báo.',
        );
      }
      return Success<OwnerBookingRequest>(updated);
    }

    final useCase = DecideBookingRequestUseCase(
      repository: ref.read(ownerRequestsRepositoryProvider),
    );
    final result = await useCase.reject(
      request: target,
      actorRole: state.activeRole,
      reason: reason,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (updated) {
        final nextList = state.requests
            .map((r) => r.bookingId == bookingId ? updated : r)
            .toList(growable: false);
        state = state.copyWith(
          requests: List<OwnerBookingRequest>.unmodifiable(nextList),
          slaByBookingId: _computeSlaMap(nextList, nowUtc),
          clearProcessing: true,
          feedbackMessage:
              'Đã từ chối đơn ${updated.bookingId}. TGTT tự động hoàn toàn bộ tiền giữ chỗ cho khách.',
        );
        return Success<OwnerBookingRequest>(updated);
      },
      failure: (failure) {
        state = state.copyWith(
          clearProcessing: true,
          errorMessage: failure.message,
        );
        return FailureResult<OwnerBookingRequest>(failure);
      },
    );
  }

  Map<String, RequestSlaSnapshot> _computeSlaMap(
    List<OwnerBookingRequest> requests,
    DateTime nowUtc,
  ) {
    final map = <String, RequestSlaSnapshot>{};
    for (final request in requests) {
      map[request.bookingId] = _slaEvaluator(
        request: request,
        policy: state.policy,
        serverNowUtc: nowUtc,
      );
    }
    return Map<String, RequestSlaSnapshot>.unmodifiable(map);
  }
}

final ownerRequestsControllerProvider =
    NotifierProvider.autoDispose<OwnerRequestsController, OwnerRequestsState>(
      OwnerRequestsController.new,
    );
