import 'package:drivo_core/drivo_core.dart';

import '../../fleet/domain/fleet_role.dart';
import 'request_entities.dart';
import 'requests_repository.dart';

/// Tính thời hạn SLA duyệt yêu cầu (15 phút khung ngày + tạm dừng khung giờ đêm UTC+7).
final class EvaluateRequestSlaUseCase {
  const EvaluateRequestSlaUseCase();

  static const Duration _vietnamOffset = Duration(hours: 7);

  /// Xác định mốc hết hạn hiệu lực có xét khung giờ đêm Việt Nam (UTC+7).
  DateTime resolveEffectiveDeadlineUtc({
    required OwnerBookingRequest request,
    required RequestSlaPolicy policy,
  }) {
    if (request.slaDeadlineOverrideUtc != null) {
      return request.slaDeadlineOverrideUtc!.toUtc();
    }

    final createdUtc = request.createdAtUtc.toUtc();
    final createdVn = createdUtc.add(_vietnamOffset);
    final isCreatedAtNight = _isInNightWindow(createdVn.hour, policy);

    if (!isCreatedAtNight) {
      return createdUtc.add(Duration(minutes: policy.approvalSlaMinutes));
    }

    // Nếu yêu cầu đến trong khung giờ đêm, thời hạn SLA mở đầu từ giờ kết thúc khung đêm (VD 07:00 VN).
    final morningVn = createdVn.hour >= policy.nightWindowStartHourVn
        ? DateTime.utc(
            createdVn.year,
            createdVn.month,
            createdVn.day + 1,
            policy.nightWindowEndHourVn,
          )
        : DateTime.utc(
            createdVn.year,
            createdVn.month,
            createdVn.day,
            policy.nightWindowEndHourVn,
          );
    final morningUtc = morningVn.subtract(_vietnamOffset);
    return morningUtc.add(Duration(minutes: policy.approvalSlaMinutes));
  }

  RequestSlaSnapshot call({
    required OwnerBookingRequest request,
    required RequestSlaPolicy policy,
    required DateTime serverNowUtc,
  }) {
    final nowUtc = serverNowUtc.toUtc();
    final deadlineUtc = resolveEffectiveDeadlineUtc(
      request: request,
      policy: policy,
    );
    final remaining = deadlineUtc.difference(nowUtc);

    if (remaining <= Duration.zero) {
      return RequestSlaSnapshot(
        status: RequestSlaStatus.expired,
        remaining: Duration.zero,
        effectiveDeadlineUtc: deadlineUtc,
        isNightWindowActive: false,
      );
    }

    final nowVn = nowUtc.add(_vietnamOffset);
    final isNightNow = _isInNightWindow(nowVn.hour, policy);
    if (isNightNow &&
        remaining > Duration(minutes: policy.approvalSlaMinutes)) {
      return RequestSlaSnapshot(
        status: RequestSlaStatus.nightPaused,
        remaining: remaining,
        effectiveDeadlineUtc: deadlineUtc,
        isNightWindowActive: true,
      );
    }

    final isUrgent =
        remaining <= Duration(minutes: policy.urgentThresholdMinutes);
    return RequestSlaSnapshot(
      status: isUrgent ? RequestSlaStatus.urgent : RequestSlaStatus.active,
      remaining: remaining,
      effectiveDeadlineUtc: deadlineUtc,
      isNightWindowActive: isNightNow,
    );
  }

  bool _isInNightWindow(int hourVn, RequestSlaPolicy policy) {
    final start = policy.nightWindowStartHourVn;
    final end = policy.nightWindowEndHourVn;
    if (start == end) {
      return false;
    }
    if (start > end) {
      return hourVn >= start || hourVn < end;
    }
    return hourVn >= start && hourVn < end;
  }
}

/// Duyệt hoặc từ chối yêu cầu đặt xe kèm kiểm tra quyền, hạn SLA và `Idempotency-Key`.
final class DecideBookingRequestUseCase {
  const DecideBookingRequestUseCase({
    required this.repository,
    this.permissionPolicy = const FleetPermissionPolicy(),
    this.slaEvaluator = const EvaluateRequestSlaUseCase(),
  });

  final OwnerRequestsRepository repository;
  final FleetPermissionPolicy permissionPolicy;
  final EvaluateRequestSlaUseCase slaEvaluator;

  Future<Result<OwnerBookingRequest>> approve({
    required OwnerBookingRequest request,
    required FleetMemberRole actorRole,
    required RequestSlaPolicy policy,
    required DateTime serverNowUtc,
    required String idempotencyKey,
  }) async {
    final auth = permissionPolicy.assertAuthorized(
      actorRole,
      OwnerModuleCapability.decideRequests,
      customMessage: 'Nhân viên giao nhận (FLEET_STAFF) không có quyền duyệt yêu cầu đặt xe.',
    );
    if (auth.isFailure) {
      return auth.map((_) => throw StateError('Unreachable'));
    }

    if (request.status != OwnerRequestStatus.pendingApproval) {
      return const FailureResult<OwnerBookingRequest>(
        ValidationFailure(
          code: 'REQUEST_NOT_PENDING',
          message: 'Yêu cầu này đã được xử lý trước đó.',
        ),
      );
    }

    final sla = slaEvaluator(
      request: request,
      policy: policy,
      serverNowUtc: serverNowUtc,
    );
    if (sla.isExpired) {
      return const FailureResult<OwnerBookingRequest>(
        ValidationFailure(
          code: 'REQUEST_SLA_EXPIRED',
          message: 'Yêu cầu đã quá hạn SLA duyệt — hệ thống tự động hủy và hoàn toàn bộ tiền giữ chỗ cho khách.',
        ),
      );
    }

    if (idempotencyKey.trim().isEmpty) {
      return const FailureResult<OwnerBookingRequest>(
        ValidationFailure(
          code: 'IDEMPOTENCY_KEY_REQUIRED',
          message: 'Thiếu Idempotency-Key cho thao tác duyệt đơn.',
        ),
      );
    }

    return repository.approveRequest(
      bookingId: request.bookingId,
      idempotencyKey: idempotencyKey.trim(),
    );
  }

  Future<Result<OwnerBookingRequest>> reject({
    required OwnerBookingRequest request,
    required FleetMemberRole actorRole,
    required String reason,
    required String idempotencyKey,
  }) async {
    final auth = permissionPolicy.assertAuthorized(
      actorRole,
      OwnerModuleCapability.decideRequests,
      customMessage: 'Nhân viên giao nhận (FLEET_STAFF) không có quyền từ chối yêu cầu đặt xe.',
    );
    if (auth.isFailure) {
      return auth.map((_) => throw StateError('Unreachable'));
    }

    if (request.status != OwnerRequestStatus.pendingApproval) {
      return const FailureResult<OwnerBookingRequest>(
        ValidationFailure(
          code: 'REQUEST_NOT_PENDING',
          message: 'Yêu cầu này không còn ở trạng thái chờ duyệt.',
        ),
      );
    }

    if (reason.trim().length < 5) {
      return const FailureResult<OwnerBookingRequest>(
        ValidationFailure(
          code: 'REJECTION_REASON_REQUIRED',
          message: 'Vui lòng nhập lý do từ chối rõ ràng (tối thiểu 5 ký tự).',
        ),
      );
    }

    if (idempotencyKey.trim().isEmpty) {
      return const FailureResult<OwnerBookingRequest>(
        ValidationFailure(
          code: 'IDEMPOTENCY_KEY_REQUIRED',
          message: 'Thiếu Idempotency-Key cho thao tác từ chối đơn.',
        ),
      );
    }

    return repository.rejectRequest(
      bookingId: request.bookingId,
      reason: reason.trim(),
      idempotencyKey: idempotencyKey.trim(),
    );
  }
}
