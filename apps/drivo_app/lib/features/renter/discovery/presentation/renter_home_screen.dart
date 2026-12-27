import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/env/app_env.dart';
import '../application/renter_home_notifier.dart';
import '../domain/discovery_entities.dart';
import 'widgets/drivo_zero_deposit_banner.dart';
import 'widgets/hero_search_card.dart';
import 'widgets/nearby_vehicle_card.dart';
import 'widgets/quick_filter_chips_row.dart';
import 'widgets/quick_service_icon_row.dart';
import 'widgets/renter_home_header.dart';
import 'widgets/renter_home_sheets.dart';

/// Màn hình Trang chủ Khách thuê Material 3 (`/r/explore`):
/// Gồm đúng 6 khối theo thiết kế chuẩn DRIVO (`CustomScrollView`, lề ngang `16dp`):
/// 1. Header cá nhân hóa (`DrivoHomeTokens.headerIceBg`),
/// 2. Hero Search Card nổi,
/// 3. Hàng 5 biểu tượng dịch vụ nhanh,
/// 4. Banner `DRIVO ZERO CỌC` chuẩn tuân thủ,
/// 5. Thanh 6 chip lọc nhanh theo thời gian thực,
/// 6. Băng chuyền ngang `Xe trống đặt ngay gần bạn` với minh họa vector offline-first.
class RenterHomeScreen extends ConsumerStatefulWidget {
  const RenterHomeScreen({super.key});

  @override
  ConsumerState<RenterHomeScreen> createState() => _RenterHomeScreenState();
}

class _RenterHomeScreenState extends ConsumerState<RenterHomeScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _onTapAreaSelector() async {
    final state = ref.read(renterHomeNotifierProvider);
    final selected = await showAreaSelectorSheet(
      context,
      areas: state.supportedAreas,
      selectedCityCode: state.criteria.cityCode,
    );
    if (selected != null && mounted) {
      ref.read(renterHomeNotifierProvider.notifier).selectArea(selected);
    }
  }

  Future<void> _onTapPickupLocation() async {
    final state = ref.read(renterHomeNotifierProvider);
    final selected = await showPickupLocationSheet(
      context,
      currentAddress: state.criteria.pickupAddress,
      presets: state.pickupAddressPresets,
    );
    if (selected != null && mounted) {
      ref
          .read(renterHomeNotifierProvider.notifier)
          .updatePickupAddress(selected);
    }
  }

  Future<void> _onTapDateTimeRange() async {
    final state = ref.read(renterHomeNotifierProvider);
    final days = await showDuration24hPickerSheet(
      context,
      selectedDays: state.criteria.rentalDays24h,
    );
    if (days != null && mounted) {
      ref
          .read(renterHomeNotifierProvider.notifier)
          .selectRentalDurationDays(days);
    }
  }

  Future<void> _onTapExpansionService(ServiceMode mode) async {
    final targetRoute = mode == ServiceMode.chauffeur
        ? '/r/chauffeur'
        : '/r/empty-leg';
    await showTransportRoadmapSheet(
      context,
      mode: mode,
      onExplorePartnerService: () {
        if (!mounted) {
          return;
        }
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          unawaited(router.push(targetRoute));
        }
      },
    );
  }

  Future<void> _onTapMonthlyRental() async {
    final cityName = ref.read(renterHomeNotifierProvider).criteria.cityName;
    await showMonthlyRentalConsultationSheet(context, cityName: cityName);
  }

  Future<void> _onTapNotifications() async {
    ref.read(renterHomeNotifierProvider.notifier).markNotificationsRead();
    await showHomeNotificationsSheet(context);
  }

  void _onTapSearchNow() {
    ref.read(renterHomeNotifierProvider.notifier).submitSearch();
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push('/r/search'));
      return;
    }
    if (_scrollController.hasClients) {
      final targetOffset = _scrollController.position.maxScrollExtent;
      unawaited(
        _scrollController.animateTo(
          targetOffset > 0 ? (targetOffset * 0.75).clamp(0.0, targetOffset) : 0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  void _navigatePush(String path) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(path));
    }
  }

  void _navigateGo(String path) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final env = ref.watch(appEnvProvider);
    final homeState = ref.watch(renterHomeNotifierProvider);
    final notifier = ref.read(renterHomeNotifierProvider.notifier);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: ColoredBox(
        color: DrivoHomeTokens.surfaceWhite,
        child: CustomScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Block 1 + Block 2 phủ nền chuyển sắc xanh băng mượt xuống trắng
                  DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: DrivoHomeTokens.headerIceBg,
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          RenterHomeHeader(
                            cityName: homeState.criteria.cityName,
                            trustSummary: homeState.trustSummary,
                            onTapAreaSelector: () =>
                                unawaited(_onTapAreaSelector()),
                            onTapNotifications: () =>
                                unawaited(_onTapNotifications()),
                            onTapAvatar: () => _navigateGo('/r/account'),
                            onTapTrustBadge: () => _navigatePush('/r/trust'),
                          ),
                          HeroSearchCard(
                            criteria: homeState.criteria,
                            onSelectServiceMode: (mode) {
                              if (mode.isExpansionRoadmap) {
                                unawaited(_onTapExpansionService(mode));
                              } else {
                                notifier.selectServiceMode(mode);
                              }
                            },
                            onTapPickupLocation: () =>
                                unawaited(_onTapPickupLocation()),
                            onTapDateTimeRange: () =>
                                unawaited(_onTapDateTimeRange()),
                            onToggleZeroDeposit: notifier.toggleZeroDeposit,
                            onTapSearch: _onTapSearchNow,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Block 3 — 5 biểu tượng dịch vụ nhanh
                  QuickServiceIconRow(
                    onTapSelfDrive: () =>
                        notifier.selectServiceMode(ServiceMode.selfDrive),
                    onTapEv: () => notifier.selectServiceMode(ServiceMode.ev),
                    onTapChauffeur: () => unawaited(
                      _onTapExpansionService(ServiceMode.chauffeur),
                    ),
                    onTapEmptyLeg: () =>
                        unawaited(_onTapExpansionService(ServiceMode.emptyLeg)),
                    onTapMonthly: () => unawaited(_onTapMonthlyRental()),
                  ),

                  // Block 4 — Banner DRIVO ZERO CỌC
                  DrivoZeroDepositBanner(
                    onTap: () => _navigatePush('/r/trust'),
                  ),

                  // Block 5 — 6 chip lọc nhanh
                  QuickFilterChipsRow(
                    activeFilter: homeState.criteria.activeQuickFilter,
                    onToggleFilter: notifier.toggleQuickFilter,
                  ),

                  // Block 6 — Tiêu đề & Băng chuyền xe gần bạn
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            'Xe trống đặt ngay gần bạn',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                              color: DrivoHomeTokens.deepNavy,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          key: const Key('home_view_all_btn'),
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _navigatePush('/r/search'),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Text(
                              'Xem tất cả →',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: DrivoHomeTokens.electricTealDark,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (homeState.filteredVehicles.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        key: const Key('home_empty_vehicles_card'),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: DrivoHomeTokens.quickIconCircleBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: DrivoHomeTokens.cardBorder),
                        ),
                        child: Column(
                          children: <Widget>[
                            const Text(
                              'Chưa có xe phù hợp bộ lọc hiện tại.',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: DrivoHomeTokens.deepNavy,
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              key: const Key('home_reset_filters_btn'),
                              onPressed: notifier.resetFilters,
                              style: OutlinedButton.styleFrom(
                                shape: const StadiumBorder(),
                              ),
                              child: const Text('Đặt lại bộ lọc'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      height: 252,
                      child: ListView.separated(
                        key: const Key('home_nearby_vehicles_carousel'),
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: homeState.filteredVehicles.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final vehicle = homeState.filteredVehicles[index];
                          return NearbyVehicleCard(
                            vehicle: vehicle,
                            onTap: () =>
                                _navigatePush('/r/vehicles/${vehicle.id}'),
                          );
                        },
                      ),
                    ),

                  // Khối DEV-only Phase 0 PoC Lab đặt gọn cuối trang (ẩn hoàn toàn ở staging/prod)
                  if (env.isDev)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                      child: Container(
                        key: const Key('dev_poc_lab_banner'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: DrivoHomeTokens.quickIconCircleBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: DrivoHomeTokens.cardBorder),
                        ),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.science_outlined,
                              size: 20,
                              color: DrivoHomeTokens.electricTealDark,
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'Phase 0 PoC Lab (DEV)',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: DrivoHomeTokens.deepNavy,
                                    ),
                                  ),
                                  Text(
                                    'eKYC NFC · Bản đồ 2.000 pin · 16 điểm offline · TGTT IPN',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: DrivoHomeTokens.mutedGray,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              key: const Key('open_poc_lab_button'),
                              onPressed: () => _navigatePush('/dev/poc-lab'),
                              style: FilledButton.styleFrom(
                                backgroundColor: DrivoHomeTokens.deepNavy,
                                foregroundColor: DrivoHomeTokens.surfaceWhite,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                shape: const StadiumBorder(),
                                textStyle: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              child: const Text('Mở PoC Lab'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
