import 'package:drivo_core/drivo_core.dart';

import '../../calendar/domain/calendar_entities.dart';
import '../../calendar/domain/calendar_usecases.dart';
import '../../earnings_tax/domain/earnings_entities.dart';
import '../../fines_center/domain/fines_entities.dart';
import '../../fleet/domain/fleet_entities.dart';
import '../../fleet/domain/fleet_role.dart';
import '../../fleet/domain/fleet_usecases.dart';
import '../../holiday_deposit/domain/holiday_deposit_entities.dart';
import '../../onboarding_vneid/domain/onboarding_entities.dart';
import '../../requests/domain/request_entities.dart';
import '../../requests/domain/request_usecases.dart';
import 'dashboard_entities.dart';

/// Tổng hợp số liệu Tổng quan Chủ xe thuần Dart, tuân thủ nghiêm ngặt giới hạn quyền `FLEET_STAFF`.
final class BuildOwnerDashboardSummaryUseCase {
  const BuildOwnerDashboardSummaryUseCase({
    this.permissionPolicy = const FleetPermissionPolicy(),
    this.complianceEvaluator = const EvaluateVehicleLegalComplianceUseCase(),
    this.slaEvaluator = const EvaluateRequestSlaUseCase(),
    this.calendarHealthEvaluator = const EvaluateCalendarHealthUseCase(),
  });

  final FleetPermissionPolicy permissionPolicy;
  final EvaluateVehicleLegalComplianceUseCase complianceEvaluator;
  final EvaluateRequestSlaUseCase slaEvaluator;
  final EvaluateCalendarHealthUseCase calendarHealthEvaluator;

  OwnerDashboardSummary call({
    required FleetMemberRole activeFleetRole,
    required OwnerOnboardingStatus onboardingStatus,
    required List<OwnerTodayTrip> todayTrips,
    required List<OwnerVehicle> vehicles,
    required List<OwnerBookingRequest> requests,
    required List<VehicleCalendarSchedule> schedules,
    required List<TrafficFineCase> fines,
    required List<HolidayCommitmentDeposit> holidayDeposits,
    required OwnerEarningsSummary? earningsSummary,
    required FleetPolicyConfig fleetPolicy,
    required RequestSlaPolicy requestSlaPolicy,
    required CalendarPolicyConfig calendarPolicy,
    required DateTime serverNowUtc,
  }) {
    final canViewFinance = permissionPolicy.canPerform(
      activeFleetRole,
      OwnerModuleCapability.viewEarningsAndTax,
    );

    final pendingRequests = requests
        .where((r) => r.status == OwnerRequestStatus.pendingApproval)
        .toList(growable: false);
    var urgentSlaCount = 0;
    for (final request in pendingRequests) {
      final sla = slaEvaluator(
        request: request,
        policy: requestSlaPolicy,
        serverNowUtc: serverNowUtc,
      );
      if (sla.status == RequestSlaStatus.urgent) {
        urgentSlaCount++;
      }
    }

    var expiringDocsCount = 0;
    var autoHiddenCount = 0;
    for (final vehicle in vehicles) {
      final report = complianceEvaluator(
        vehicle: vehicle,
        policy: fleetPolicy,
        nowUtc: serverNowUtc,
      );
      if (report.hasAnyWarning) {
        expiringDocsCount++;
      }
      if (report.shouldAutoHide || vehicle.autoHidden) {
        autoHiddenCount++;
      }
    }

    var totalHealth = 0.0;
    var instantBookEligibleCount = 0;
    for (final schedule in schedules) {
      final eval = calendarHealthEvaluator(
        schedule: schedule,
        policy: calendarPolicy,
        serverNowUtc: serverNowUtc,
      );
      totalHealth += eval.score;
      if (eval.instantBookEligible) {
        instantBookEligibleCount++;
      }
    }
    final avgHealth = schedules.isEmpty ? 0.0 : totalHealth / schedules.length;

    final openFinesCount = fines
        .where((f) => f.status != TrafficFineStatus.settled)
        .length;

    final holidayDepositActive = holidayDeposits.any(
      (d) => d.status == HolidayDepositStatus.activeHeldAtTgtt,
    );

    return OwnerDashboardSummary(
      activeFleetRole: activeFleetRole,
      onboardingStatus: onboardingStatus,
      canViewFinanceSummary: canViewFinance,
      pendingEarnings: canViewFinance
          ? (earningsSummary?.pendingEarnings ?? Money.zero)
          : Money.zero,
      reconciliationBalance: canViewFinance
          ? (earningsSummary?.reconciliationBalance ?? Money.zero)
          : Money.zero,
      rollingReserveHeld: canViewFinance
          ? (earningsSummary?.rollingReserveHeld ?? Money.zero)
          : Money.zero,
      todayTrips: List<OwnerTodayTrip>.unmodifiable(todayTrips),
      pendingRequestsCount: pendingRequests.length,
      urgentSlaRequestsCount: urgentSlaCount,
      averageCalendarHealthScore: avgHealth,
      instantBookEligibleVehiclesCount: instantBookEligibleCount,
      totalVehiclesCount: vehicles.length,
      expiringDocumentsCount: expiringDocsCount,
      autoHiddenVehiclesCount: autoHiddenCount,
      openTrafficFinesCount: openFinesCount,
      holidayDepositActive: holidayDepositActive,
      payoutLockedUntilUtc: canViewFinance
          ? earningsSummary?.payoutLockedUntilUtc
          : null,
    );
  }
}
