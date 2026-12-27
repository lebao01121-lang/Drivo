import 'package:drivo_core/drivo_core.dart';

import '../../fleet/domain/fleet_role.dart';
import 'calendar_entities.dart';

/// Đánh giá Sức khỏe lịch (`Calendar Health`) và điều kiện mở `Instant Book` (BR-12).
final class EvaluateCalendarHealthUseCase {
  const EvaluateCalendarHealthUseCase();

  CalendarHealthEvaluation call({
    required VehicleCalendarSchedule schedule,
    required CalendarPolicyConfig policy,
    required DateTime serverNowUtc,
  }) {
    final reasons = <String>[];
    final hoursSinceUpdate = serverNowUtc
        .toUtc()
        .difference(schedule.lastCalendarUpdatedAtUtc.toUtc())
        .inHours;
    final isStale = hoursSinceUpdate > policy.staleCalendarHoursThreshold;

    if (schedule.calendarHealthScore < policy.instantBookMinHealthScore) {
      reasons.add(
        'Điểm Sức khỏe lịch (${schedule.calendarHealthScore.toStringAsFixed(0)}/100) '
        'thấp hơn ngưỡng tối thiểu ${policy.instantBookMinHealthScore.toStringAsFixed(0)} điểm.',
      );
    }

    if (schedule.cancellationRatePercent > policy.maxCancellationRatePercent) {
      reasons.add(
        'Tỷ lệ hủy đơn (${schedule.cancellationRatePercent.toStringAsFixed(1)}%) '
        'vượt ngưỡng ${policy.maxCancellationRatePercent.toStringAsFixed(1)}%.',
      );
    }

    if (isStale) {
      reasons.add(
        'Lịch chưa được cập nhật trong hơn ${policy.staleCalendarHoursThreshold} giờ qua.',
      );
    }

    return CalendarHealthEvaluation(
      score: schedule.calendarHealthScore,
      instantBookEligible: reasons.isEmpty,
      isStale: isStale,
      blockingReasons: List<String>.unmodifiable(reasons),
    );
  }
}

/// Kiểm tra trùng khung giờ nửa mở `[start - buffer, end + buffer)` giống ràng buộc PostgreSQL GiST.
final class ValidateCalendarBlockUseCase {
  const ValidateCalendarBlockUseCase({
    this.permissionPolicy = const FleetPermissionPolicy(),
  });

  final FleetPermissionPolicy permissionPolicy;

  Result<void> call({
    required VehicleCalendarSchedule schedule,
    required DateTime startAtUtc,
    required DateTime endAtUtc,
    required FleetMemberRole actorRole,
    String? ignoreBlockId,
  }) {
    final auth = permissionPolicy.assertAuthorized(
      actorRole,
      OwnerModuleCapability.manageCalendarBlocks,
    );
    if (auth.isFailure) {
      return auth;
    }

    final start = startAtUtc.toUtc();
    final end = endAtUtc.toUtc();
    if (!end.isAfter(start)) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'CALENDAR_RANGE_INVALID',
          message: 'Thời điểm kết thúc phải sau thời điểm bắt đầu.',
        ),
      );
    }

    final buffer = Duration(minutes: schedule.bufferMinutes);
    final candidateStart = start.subtract(buffer);
    final candidateEnd = end.add(buffer);

    for (final existing in schedule.blocks) {
      if (ignoreBlockId != null && existing.id == ignoreBlockId) {
        continue;
      }
      final existingStart = existing.startAtUtc.toUtc().subtract(buffer);
      final existingEnd = existing.endAtUtc.toUtc().add(buffer);
      final overlaps =
          candidateStart.isBefore(existingEnd) &&
          existingStart.isBefore(candidateEnd);
      if (overlaps) {
        return FailureResult<void>(
          ValidationFailure(
            code: 'CALENDAR_OVERLAP_CONFLICT',
            message:
                'Khung giờ xung đột với lịch "${existing.reason.labelVi}" (đã tính thời gian đệm ${schedule.bufferMinutes} phút).',
          ),
        );
      }
    }

    return const Success<void>(null);
  }
}

/// Kiểm tra cấu hình thời gian đệm giữa các chuyến trong khung cho phép của `SystemConfig`.
final class ValidateBufferMinutesUseCase {
  const ValidateBufferMinutesUseCase({
    this.permissionPolicy = const FleetPermissionPolicy(),
  });

  final FleetPermissionPolicy permissionPolicy;

  Result<int> call({
    required int bufferMinutes,
    required CalendarPolicyConfig policy,
    required FleetMemberRole actorRole,
  }) {
    final auth = permissionPolicy.assertAuthorized(
      actorRole,
      OwnerModuleCapability.manageVehicles,
      customMessage: 'Chỉ Chủ bãi xe (FLEET_OWNER) mới được thay đổi cấu hình thời gian đệm mặc định.',
    );
    if (auth.isFailure) {
      return auth.map((_) => 0);
    }

    if (bufferMinutes < policy.minBufferMinutes ||
        bufferMinutes > policy.maxBufferMinutes) {
      return FailureResult<int>(
        ValidationFailure(
          code: 'BUFFER_OUT_OF_RANGE',
          message:
              'Thời gian đệm giữa các chuyến phải từ ${policy.minBufferMinutes} đến ${policy.maxBufferMinutes} phút.',
        ),
      );
    }

    return Success<int>(bufferMinutes);
  }
}
