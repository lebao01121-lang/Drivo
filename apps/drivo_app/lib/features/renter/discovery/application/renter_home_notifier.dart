import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/discovery_repository_impl.dart';
import '../domain/discovery_entities.dart';

/// Trạng thái Trang chủ Khách thuê (`/r/explore`) tách lớp chuẩn Clean Architecture.
@immutable
final class RenterHomeState {
  const RenterHomeState({
    required this.trustSummary,
    required this.supportedAreas,
    required this.pickupAddressPresets,
    required this.criteria,
    required this.allVehicles,
    required this.filteredVehicles,
    this.searchTriggerCount = 0,
  });

  final UserTrustSummary trustSummary;
  final List<DiscoveryAreaOption> supportedAreas;
  final List<String> pickupAddressPresets;
  final SearchFilterCriteria criteria;
  final List<VehicleSummaryCard> allVehicles;
  final List<VehicleSummaryCard> filteredVehicles;
  final int searchTriggerCount;

  RenterHomeState copyWith({
    UserTrustSummary? trustSummary,
    List<DiscoveryAreaOption>? supportedAreas,
    List<String>? pickupAddressPresets,
    SearchFilterCriteria? criteria,
    List<VehicleSummaryCard>? allVehicles,
    List<VehicleSummaryCard>? filteredVehicles,
    int? searchTriggerCount,
  }) {
    return RenterHomeState(
      trustSummary: trustSummary ?? this.trustSummary,
      supportedAreas: supportedAreas ?? this.supportedAreas,
      pickupAddressPresets: pickupAddressPresets ?? this.pickupAddressPresets,
      criteria: criteria ?? this.criteria,
      allVehicles: allVehicles ?? this.allVehicles,
      filteredVehicles: filteredVehicles ?? this.filteredVehicles,
      searchTriggerCount: searchTriggerCount ?? this.searchTriggerCount,
    );
  }
}

/// Bộ điều phối trạng thái Riverpod 3.x `.autoDispose` cho `RenterHomeScreen`.
final class RenterHomeNotifier extends Notifier<RenterHomeState> {
  static const FilterHomeVehiclesUseCase _filterUseCase =
      FilterHomeVehiclesUseCase();

  @override
  RenterHomeState build() {
    final repo = ref.watch(discoveryRepositoryProvider);
    final initialCriteria = SearchFilterCriteria.hcmcDefault();
    final catalog = repo.getHomeVehicleCatalog();
    return RenterHomeState(
      trustSummary: repo.getUserTrustSummary(),
      supportedAreas: repo.getSupportedAreas(),
      pickupAddressPresets: repo.getPickupAddressPresets(
        initialCriteria.cityCode,
      ),
      criteria: initialCriteria,
      allVehicles: catalog,
      filteredVehicles: _filterUseCase.execute(
        vehicles: catalog,
        criteria: initialCriteria,
      ),
    );
  }

  void selectArea(DiscoveryAreaOption area) {
    final repo = ref.read(discoveryRepositoryProvider);
    final nextCriteria = state.criteria.copyWith(
      cityCode: area.cityCode,
      cityName: area.displayName,
      pickupAddress: area.defaultPickupAddress,
    );
    state = state.copyWith(
      pickupAddressPresets: repo.getPickupAddressPresets(area.cityCode),
      criteria: nextCriteria,
      filteredVehicles: _filterUseCase.execute(
        vehicles: state.allVehicles,
        criteria: nextCriteria,
      ),
    );
  }

  void selectServiceMode(ServiceMode mode) {
    if (mode.isExpansionRoadmap) {
      return;
    }
    final nextQuickFilter = mode == ServiceMode.ev
        ? QuickFilterTag.ev
        : (state.criteria.activeQuickFilter == QuickFilterTag.ev
              ? QuickFilterTag.nearbyUnder2Km
              : state.criteria.activeQuickFilter);
    final nextCriteria = state.criteria.copyWith(
      serviceMode: mode,
      activeQuickFilter: nextQuickFilter,
    );
    _applyCriteria(nextCriteria);
  }

  void updatePickupAddress(String address) {
    final trimmed = address.trim();
    if (trimmed.isEmpty) {
      return;
    }
    _applyCriteria(state.criteria.copyWith(pickupAddress: trimmed));
  }

  void selectRentalDurationDays(int days24h) {
    final clampedDays = days24h.clamp(1, 30);
    final pickup = state.criteria.pickupAtLocal;
    final nextReturn = DateTime(
      pickup.year,
      pickup.month,
      pickup.day + clampedDays,
      18,
      0,
    );
    _applyCriteria(
      state.criteria.copyWith(
        rentalDays24h: clampedDays,
        returnAtLocal: nextReturn,
      ),
    );
  }

  void toggleZeroDeposit(bool enabled) {
    _applyCriteria(state.criteria.copyWith(zeroDepositOnly: enabled));
  }

  void toggleQuickFilter(QuickFilterTag tag) {
    final isSame = state.criteria.activeQuickFilter == tag;
    if (isSame) {
      final cleared = state.criteria.copyWith(
        clearQuickFilter: true,
        serviceMode: tag == QuickFilterTag.ev
            ? ServiceMode.selfDrive
            : state.criteria.serviceMode,
      );
      _applyCriteria(cleared);
      return;
    }

    final nextServiceMode = tag == QuickFilterTag.ev
        ? ServiceMode.ev
        : (state.criteria.serviceMode == ServiceMode.ev
              ? ServiceMode.selfDrive
              : state.criteria.serviceMode);
    final nextCriteria = state.criteria.copyWith(
      serviceMode: nextServiceMode,
      activeQuickFilter: tag,
      zeroDepositOnly: tag == QuickFilterTag.zeroDeposit
          ? true
          : state.criteria.zeroDepositOnly,
    );
    _applyCriteria(nextCriteria);
  }

  void submitSearch() {
    state = state.copyWith(
      filteredVehicles: _filterUseCase.execute(
        vehicles: state.allVehicles,
        criteria: state.criteria,
      ),
      searchTriggerCount: state.searchTriggerCount + 1,
    );
  }

  void resetFilters() {
    final resetCriteria = SearchFilterCriteria.hcmcDefault().copyWith(
      cityCode: state.criteria.cityCode,
      cityName: state.criteria.cityName,
      pickupAddress: state.criteria.pickupAddress,
    );
    _applyCriteria(resetCriteria);
  }

  void markNotificationsRead() {
    if (state.trustSummary.unreadNotificationCount == 0) {
      return;
    }
    state = state.copyWith(
      trustSummary: UserTrustSummary(
        firstName: state.trustSummary.firstName,
        ekycTrustScore: state.trustSummary.ekycTrustScore,
        maxTrustScore: state.trustSummary.maxTrustScore,
        isZeroDepositUnlocked: state.trustSummary.isZeroDepositUnlocked,
        isEkycVerified: state.trustSummary.isEkycVerified,
        unreadNotificationCount: 0,
      ),
    );
  }

  void _applyCriteria(SearchFilterCriteria nextCriteria) {
    state = state.copyWith(
      criteria: nextCriteria,
      filteredVehicles: _filterUseCase.execute(
        vehicles: state.allVehicles,
        criteria: nextCriteria,
      ),
    );
  }
}

final renterHomeNotifierProvider =
    NotifierProvider.autoDispose<RenterHomeNotifier, RenterHomeState>(
      RenterHomeNotifier.new,
    );
