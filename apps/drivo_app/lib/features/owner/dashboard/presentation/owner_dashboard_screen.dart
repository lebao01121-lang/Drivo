import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/domain/session_state.dart' hide FleetMemberRole;
import '../../fleet/domain/fleet_role.dart';
import '../application/dashboard_controller.dart';
import '../domain/dashboard_entities.dart';
import 'widgets/owner_shared_widgets.dart';

/// Màn hình Tổng quan của Chủ xe (`/o/dashboard`).
///
/// Hiển thị chuyến đi hôm nay, cảnh báo SLA duyệt đơn 15 phút, huy hiệu `Calendar Health`,
/// tóm tắt "Thu nhập chờ thanh toán (Số dư đối soát)" và điều hướng nhanh đến mọi phân hệ Chủ xe
/// (bao gồm điều phối tài xế biển vàng `/o/driver-dispatch`).
class OwnerDashboardScreen extends ConsumerWidget {
  const OwnerDashboardScreen({this.onNavigateRoute, super.key});

  /// Callback tùy chọn giúp điều hướng hoặc kiểm thử widget độc lập không cần GoRouter.
  final void Function(String routePath)? onNavigateRoute;

  void _openRoute(BuildContext context, String routePath) {
    final handler = onNavigateRoute;
    if (handler != null) {
      handler(routePath);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (routePath == '/o/calendar' ||
          routePath == '/o/requests' ||
          routePath == '/o/fleet' ||
          routePath == '/o/earnings') {
        router.go(routePath);
      } else {
        router.push(routePath);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = DrivoL10n.of(context);
    final summary = ref.watch(ownerDashboardSummaryProvider);

    return ColoredBox(
      color: DrivoOwnerTokens.surfaceMuted,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: <Widget>[
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              const double minBannerWidth = 520;
              final theme = Theme.of(context);
              final banner = Theme(
                data: theme.copyWith(
                  filledButtonTheme: FilledButtonThemeData(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                child: DrivoRoleBanner(
                  activeRole: DrivoUiRole.owner,
                  onSwitchRole: () {
                    ref
                        .read(sessionProvider.notifier)
                        .switchRole(UserRole.renter);
                  },
                ),
              );
              if (constraints.maxWidth >= minBannerWidth) {
                return banner;
              }
              return FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: SizedBox(width: minBannerWidth, child: banner),
              );
            },
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Tổng quan Chủ xe · Mini-SaaS',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: DrivoOwnerTokens.deepNavy,
                    letterSpacing: -0.25,
                    height: 1.25,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _FleetRoleBadge(role: summary.activeFleetRole),
            ],
          ),
          const SizedBox(height: 12),
          if (summary.canViewFinanceSummary)
            _FinanceHeroSection(
              l10n: l10n,
              summary: summary,
              onOpenEarnings: () => _openRoute(context, '/o/earnings'),
            )
          else
            const DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.info,
              icon: Icons.lock_outline_rounded,
              title: 'Chế độ Nhân viên giao nhận (FLEET_STAFF)',
              message:
                  'Tài khoản Nhân viên giao nhận (FLEET_STAFF): ẩn số liệu tài chính, '
                  'giá thuê và tài khoản ngân hàng. Chỉ mở Lịch xe và Check-in/Check-out.',
            ),
          const SizedBox(height: 14),
          _OperationalKpiGrid(
            summary: summary,
            onOpenRequests: () => _openRoute(context, '/o/requests'),
            onOpenCalendar: () => _openRoute(context, '/o/calendar'),
            onOpenFleet: () => _openRoute(context, '/o/fleet'),
            onOpenFines: () => _openRoute(context, '/o/fines'),
          ),
          const SizedBox(height: 14),
          DrivoSectionCard(
            title: 'Chuyến đi hôm nay (${summary.todayTrips.length})',
            subtitle: 'Theo dõi lịch giao nhận & bàn giao xe trong ngày',
            icon: Icons.directions_car_rounded,
            child: summary.todayTrips.isEmpty
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: DrivoOwnerTokens.surfaceMuted,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: DrivoOwnerTokens.cardBorder),
                    ),
                    child: const Row(
                      children: <Widget>[
                        Icon(
                          Icons.event_available_rounded,
                          size: 20,
                          color: DrivoOwnerTokens.electricTealDark,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Không có chuyến giao/nhận nào diễn ra hôm nay.',
                            style: TextStyle(
                              fontSize: 13,
                              color: DrivoOwnerTokens.bodySlate,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Column(
                    children: <Widget>[
                      for (
                        int i = 0;
                        i < summary.todayTrips.length;
                        i++
                      ) ...<Widget>[
                        _TodayTripRow(trip: summary.todayTrips[i]),
                        if (i < summary.todayTrips.length - 1)
                          const Divider(
                            height: 16,
                            color: DrivoOwnerTokens.cardBorder,
                          ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          DrivoSectionCard(
            title: 'Điều hướng nhanh phân hệ Chủ xe',
            subtitle:
                'Truy cập đầy đủ mọi công cụ vận hành, tài chính & mở rộng',
            icon: Icons.grid_view_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const _QuickActionCategoryLabel(label: 'Vận hành & Đội xe'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _OwnerQuickActionPill(
                      key: const Key('owner_nav_onboarding'),
                      icon: Icons.verified_user_outlined,
                      label: 'VNeID & TK Ngân hàng',
                      accentColor: DrivoOwnerTokens.emeraldDark,
                      onTap: () => _openRoute(context, '/o/onboarding'),
                    ),
                    _OwnerQuickActionPill(
                      key: const Key('owner_nav_fleet'),
                      icon: Icons.garage_outlined,
                      label: 'Đội xe & Pháp lý',
                      accentColor: DrivoOwnerTokens.electricTealDark,
                      onTap: () => _openRoute(context, '/o/fleet'),
                    ),
                    _OwnerQuickActionPill(
                      key: const Key('owner_nav_calendar'),
                      icon: Icons.calendar_month_outlined,
                      label: 'Lịch xe 2 chạm',
                      accentColor: DrivoOwnerTokens.electricTealDark,
                      onTap: () => _openRoute(context, '/o/calendar'),
                    ),
                    _OwnerQuickActionPill(
                      key: const Key('owner_nav_requests'),
                      icon: Icons.timer_outlined,
                      label: 'Yêu cầu SLA (${summary.pendingRequestsCount})',
                      accentColor: summary.urgentSlaRequestsCount > 0
                          ? DrivoOwnerTokens.dangerRed
                          : DrivoOwnerTokens.electricTealDark,
                      onTap: () => _openRoute(context, '/o/requests'),
                    ),
                    _OwnerQuickActionPill(
                      key: const Key('owner_nav_driver_dispatch'),
                      icon: Icons.local_taxi_outlined,
                      label: 'Điều phối tài xế biển vàng',
                      accentColor: DrivoOwnerTokens.deepNavy,
                      onTap: () => _openRoute(context, '/o/driver-dispatch'),
                    ),
                  ],
                ),
                if (summary.canViewFinanceSummary) ...<Widget>[
                  const SizedBox(height: 14),
                  const _QuickActionCategoryLabel(
                    label: 'Tài chính, Giá & Tuân thủ',
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      _OwnerQuickActionPill(
                        key: const Key('owner_nav_pricing'),
                        icon: Icons.sell_outlined,
                        label: 'Giá Preset & Phụ phí',
                        accentColor: DrivoOwnerTokens.electricTealDark,
                        onTap: () => _openRoute(context, '/o/pricing'),
                      ),
                      _OwnerQuickActionPill(
                        key: const Key('owner_nav_earnings'),
                        icon: Icons.account_balance_outlined,
                        label: 'Thu nhập & Thuế NĐ 117',
                        accentColor: DrivoOwnerTokens.emeraldDark,
                        onTap: () => _openRoute(context, '/o/earnings'),
                      ),
                      _OwnerQuickActionPill(
                        key: const Key('owner_nav_holiday_deposit'),
                        icon: Icons.celebration_outlined,
                        label: 'Ký quỹ Lễ Tết',
                        accentColor: DrivoOwnerTokens.warningAmberText,
                        onTap: () => _openRoute(context, '/o/holiday-deposit'),
                      ),
                      _OwnerQuickActionPill(
                        key: const Key('owner_nav_fines'),
                        icon: Icons.gavel_outlined,
                        label:
                            'Trung tâm Phạt nguội (${summary.openTrafficFinesCount})',
                        accentColor: DrivoOwnerTokens.ownerNavyLight,
                        onTap: () => _openRoute(context, '/o/fines'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const _QuickActionCategoryLabel(
                    label: 'Mini-SaaS & An ninh đội xe',
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      _OwnerQuickActionPill(
                        key: const Key('owner_nav_team'),
                        icon: Icons.groups_2_outlined,
                        label: 'Đội ngũ RBAC & Giao ca',
                        accentColor: DrivoOwnerTokens.deepNavy,
                        onTap: () => _openRoute(context, '/o/team'),
                      ),
                      _OwnerQuickActionPill(
                        key: const Key('owner_nav_pnl'),
                        icon: Icons.analytics_outlined,
                        label: 'Lãi/Lỗ P&L & DPA',
                        accentColor: DrivoOwnerTokens.emeraldDark,
                        onTap: () => _openRoute(context, '/o/pnl'),
                      ),
                      _OwnerQuickActionPill(
                        key: const Key('owner_nav_tracking'),
                        icon: Icons.gps_fixed_outlined,
                        label: 'Bản đồ An ninh GPS',
                        accentColor: DrivoOwnerTokens.electricTealDark,
                        onTap: () => _openRoute(context, '/o/tracking'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FleetRoleBadge extends StatelessWidget {
  const _FleetRoleBadge({required this.role});

  final FleetMemberRole role;

  @override
  Widget build(BuildContext context) {
    final isOwner = role == FleetMemberRole.fleetOwner;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 152),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: isOwner
              ? DrivoOwnerTokens.iceTintBg
              : DrivoOwnerTokens.warningAmberBg,
          shape: StadiumBorder(
            side: BorderSide(
              color: isOwner
                  ? const Color(0xFF99E2EE)
                  : DrivoOwnerTokens.warningAmberBorder,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                isOwner
                    ? Icons.admin_panel_settings_outlined
                    : Icons.badge_outlined,
                size: 14,
                color: isOwner
                    ? DrivoOwnerTokens.electricTealDark
                    : DrivoOwnerTokens.warningAmberText,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  role.labelVi,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isOwner
                        ? DrivoOwnerTokens.deepNavy
                        : DrivoOwnerTokens.warningAmberText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FinanceHeroSection extends StatelessWidget {
  const _FinanceHeroSection({
    required this.l10n,
    required this.summary,
    required this.onOpenEarnings,
  });

  final DrivoL10n l10n;
  final OwnerDashboardSummary summary;
  final VoidCallback onOpenEarnings;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DrivoOwnerHeroBalanceCard(
          key: const Key('owner_dashboard_hero_balance_card'),
          title: l10n.pendingEarningsTitle,
          amountLabel: summary.pendingEarnings.format(),
          subtitle: l10n.tgttPayoutNotice,
          secondaryLabel: 'Khoản dự phòng (Rolling reserve)',
          secondaryValue: summary.rollingReserveHeld.format(),
          trailing: TextButton(
            onPressed: onOpenEarnings,
            style: TextButton.styleFrom(
              backgroundColor: DrivoOwnerTokens.surfaceWhite.withValues(
                alpha: 0.16,
              ),
              foregroundColor: DrivoOwnerTokens.surfaceWhite,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: StadiumBorder(
                side: BorderSide(
                  color: DrivoOwnerTokens.surfaceWhite.withValues(alpha: 0.35),
                ),
              ),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Chi tiết'),
          ),
        ),
        if (summary.payoutLockedUntilUtc != null) ...<Widget>[
          const SizedBox(height: 10),
          DrivoTrustNoticeBanner(
            tone: DrivoNoticeTone.danger,
            icon: Icons.lock_clock_rounded,
            title: 'Tạm khóa chi trả 72h do đổi TK ngân hàng',
            message:
                'Đang tạm khóa chi trả 72h do đổi TK ngân hàng đến '
                '${formatVietnamDateTime(summary.payoutLockedUntilUtc!)}.',
          ),
        ],
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: DrivoOwnerTokens.surfaceWhite,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: DrivoOwnerTokens.cardBorder),
          ),
          child: const Row(
            children: <Widget>[
              Icon(
                Icons.receipt_long_outlined,
                size: 16,
                color: DrivoOwnerTokens.electricTealDark,
              ),
              SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: Text(
                  'Thuế GTGT/TNCN khấu trừ (NĐ 117/2025)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: DrivoOwnerTokens.bodySlate,
                  ),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Text(
                  'Cấu hình từ Backend',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: DrivoOwnerTokens.deepNavy,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OperationalKpiGrid extends StatelessWidget {
  const _OperationalKpiGrid({
    required this.summary,
    required this.onOpenRequests,
    required this.onOpenCalendar,
    required this.onOpenFleet,
    required this.onOpenFines,
  });

  final OwnerDashboardSummary summary;
  final VoidCallback onOpenRequests;
  final VoidCallback onOpenCalendar;
  final VoidCallback onOpenFleet;
  final VoidCallback onOpenFines;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onOpenCalendar,
                child: DrivoOwnerKpiTile(
                  icon: Icons.favorite_rounded,
                  label: 'Calendar Health',
                  value:
                      '${summary.averageCalendarHealthScore.toStringAsFixed(0)}/100',
                  subtitle:
                      '${summary.instantBookEligibleVehiclesCount}/${summary.totalVehiclesCount} xe đạt Instant Book',
                  accentColor: DrivoOwnerTokens.emeraldGreen,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onOpenRequests,
                child: DrivoOwnerKpiTile(
                  icon: Icons.timer_rounded,
                  label: 'Yêu cầu SLA 15p',
                  value: '${summary.pendingRequestsCount} chờ duyệt',
                  subtitle: summary.urgentSlaRequestsCount > 0
                      ? '${summary.urgentSlaRequestsCount} đơn sắp quá hạn SLA'
                      : 'Ổn định theo SLA',
                  accentColor: summary.urgentSlaRequestsCount > 0
                      ? DrivoOwnerTokens.dangerRed
                      : DrivoOwnerTokens.electricTeal,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onOpenFleet,
                child: DrivoOwnerKpiTile(
                  icon: Icons.description_rounded,
                  label: 'Pháp lý Đội xe',
                  value: '${summary.expiringDocumentsCount} cảnh báo',
                  subtitle:
                      '${summary.autoHiddenVehiclesCount} xe đang tự động ẩn',
                  accentColor: summary.autoHiddenVehiclesCount > 0
                      ? DrivoOwnerTokens.dangerRed
                      : DrivoOwnerTokens.electricTealDark,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onOpenFines,
                child: DrivoOwnerKpiTile(
                  icon: Icons.gavel_rounded,
                  label: 'Phạt nguội & Lễ Tết',
                  value: '${summary.openTrafficFinesCount} hồ sơ mở',
                  subtitle: summary.holidayDepositActive
                      ? 'Ký quỹ Lễ Tết: Đã giữ TGTT'
                      : 'Chưa ký quỹ đợt Lễ tới',
                  accentColor: DrivoOwnerTokens.ownerNavyLight,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TodayTripRow extends StatelessWidget {
  const _TodayTripRow({required this.trip});

  final OwnerTodayTrip trip;

  @override
  Widget build(BuildContext context) {
    final isCheckIn = trip.actionType == 'CHECK_IN';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isCheckIn
                ? DrivoOwnerTokens.iceTintBg
                : DrivoOwnerTokens.emeraldSoftBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isCheckIn
                  ? const Color(0xFF99E2EE)
                  : DrivoOwnerTokens.emeraldSoftBorder,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            isCheckIn ? Icons.key_rounded : Icons.assignment_turned_in_rounded,
            size: 20,
            color: isCheckIn
                ? DrivoOwnerTokens.electricTealDark
                : DrivoOwnerTokens.emeraldDark,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${trip.vehicleTitle} (${trip.licensePlate})',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: DrivoOwnerTokens.deepNavy,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${trip.bookingId} · Khách: ${trip.renterDisplayName}',
                style: const TextStyle(
                  fontSize: 12,
                  color: DrivoOwnerTokens.bodySlate,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                trip.statusLabel,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: DrivoOwnerTokens.mutedGray,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        DecoratedBox(
          decoration: ShapeDecoration(
            color: isCheckIn
                ? DrivoOwnerTokens.iceTintBg
                : DrivoOwnerTokens.emeraldSoftBg,
            shape: StadiumBorder(
              side: BorderSide(
                color: isCheckIn
                    ? const Color(0xFF99E2EE)
                    : DrivoOwnerTokens.emeraldSoftBorder,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Text(
              isCheckIn ? 'Check-in' : 'Check-out',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: isCheckIn
                    ? DrivoOwnerTokens.electricTealDark
                    : DrivoOwnerTokens.emeraldDark,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickActionCategoryLabel extends StatelessWidget {
  const _QuickActionCategoryLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: DrivoOwnerTokens.mutedGray,
        letterSpacing: 0.6,
      ),
    );
  }
}

class _OwnerQuickActionPill extends StatelessWidget {
  const _OwnerQuickActionPill({
    required this.icon,
    required this.label,
    required this.accentColor,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DrivoOwnerTokens.surfaceMuted,
      shape: const StadiumBorder(
        side: BorderSide(color: DrivoOwnerTokens.cardBorder),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 16, color: accentColor),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: DrivoOwnerTokens.deepNavy,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
