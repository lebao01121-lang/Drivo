import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../calendar/application/calendar_controller.dart';
import '../../earnings_tax/application/earnings_controller.dart';
import '../../fines_center/application/fines_controller.dart';
import '../../fleet/application/fleet_controller.dart';
import '../../holiday_deposit/application/holiday_deposit_controller.dart';
import '../../onboarding_vneid/application/onboarding_controller.dart';
import '../../onboarding_vneid/domain/onboarding_entities.dart';
import '../../requests/application/requests_controller.dart';
import '../data/dashboard_repository_impl.dart';
import '../domain/dashboard_entities.dart';
import '../domain/dashboard_usecases.dart';

/// Trạng thái Tổng quan Chủ xe (`/o/dashboard`) tổng hợp từ toàn bộ phân hệ Owner.
final class OwnerDashboardState {
  const OwnerDashboardState({
    required this.summary,
    this.isLoading = false,
    this.errorMessage,
  });

  final OwnerDashboardSummary summary;
  final bool isLoading;
  final String? errorMessage;

  OwnerDashboardState copyWith({
    OwnerDashboardSummary? summary,
    bool? isLoading,
    String? errorMessage,
  }) {
    return OwnerDashboardState(
      summary: summary ?? this.summary,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

final ownerTodayTripsProvider =
    FutureProvider.autoDispose<List<OwnerTodayTrip>>((ref) async {
      final repo = ref.watch(ownerDashboardRepositoryProvider);
      final result = await repo.fetchTodayTrips();
      return result.when(
        success: (trips) => trips,
        failure: (_) => const <OwnerTodayTrip>[],
      );
    });

/// Provider tổng hợp Tổng quan Chủ xe (tự cập nhật động theo mọi phân hệ con & `autoDispose`).
final ownerDashboardSummaryProvider =
    Provider.autoDispose<OwnerDashboardSummary>((ref) {
      final activeRole = ref.watch(ownerActiveFleetRoleProvider);
      final onboardingState = ref.watch(ownerOnboardingControllerProvider);
      final fleetState = ref.watch(ownerFleetControllerProvider);
      final requestsState = ref.watch(ownerRequestsControllerProvider);
      final calendarState = ref.watch(ownerCalendarControllerProvider);
      final finesState = ref.watch(ownerFinesControllerProvider);
      final holidayState = ref.watch(holidayDepositControllerProvider);
      final earningsState = ref.watch(ownerEarningsControllerProvider);
      final todayTripsAsync = ref.watch(ownerTodayTripsProvider);
      final nowUtc = ref.watch(systemConfigProvider).serverAdjustedNowUtc;

      const aggregator = BuildOwnerDashboardSummaryUseCase();
      return aggregator(
        activeFleetRole: activeRole,
        onboardingStatus:
            onboardingState.profile?.onboardingStatus ??
            OwnerOnboardingStatus.approved,
        todayTrips: todayTripsAsync.value ?? const <OwnerTodayTrip>[],
        vehicles: fleetState.vehicles,
        requests: requestsState.requests,
        schedules: calendarState.schedules,
        fines: finesState.fines,
        holidayDeposits: holidayState.deposits,
        earningsSummary: earningsState.summary,
        fleetPolicy: fleetState.policy,
        requestSlaPolicy: requestsState.policy,
        calendarPolicy: calendarState.policy,
        serverNowUtc: nowUtc,
      );
    });
