import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/system_config_provider.dart';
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

  @override
  OwnerRequestsState build() {
    final policy = ref.watch(requestSlaPolicyProvider);
    final activeRole = ref.watch(ownerActiveFleetRoleProvider);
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
    final result = await repo.fetchRequests();
    if (!ref.mounted) {
      return;
    }
    result.when(
      success: (requests) {
        final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
        state = state.copyWith(
          requests: requests,
          slaByBookingId: _computeSlaMap(requests, nowUtc),
          isLoading: false,
        );
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
      },
    );
  }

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
