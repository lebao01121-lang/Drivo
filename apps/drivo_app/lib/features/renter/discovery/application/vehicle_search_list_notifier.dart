import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/feature_flags_provider.dart';
import '../../../../core/config/system_config_provider.dart';
import '../data/discovery_repository_impl.dart';
import '../domain/discovery_entities.dart';
import 'renter_home_notifier.dart';

/// Hồ sơ tín nhiệm eKYC & quyền Zero Cọc từ máy chủ cho màn hình Tìm kiếm (BR-11).
final vehicleSearchTrustSummaryProvider = Provider<UserTrustSummary>((ref) {
  return ref.watch(discoveryRepositoryProvider).getUserTrustSummary();
});

/// Chính sách bật/tắt Zero Cọc động từ `SystemConfig` máy chủ (BR-11).
final vehicleSearchServerZeroDepositProvider = Provider<bool>((ref) {
  final config = ref.watch(systemConfigProvider);
  for (final key in const <String>[
    'deposit.zero_deposit_enabled',
    'pricing.zero_deposit_enabled',
  ]) {
    final raw = config.dto.configs[key];
    if (raw is bool) {
      return raw;
    }
    if (raw is String) {
      final normalized = raw.trim().toLowerCase();
      if (normalized == 'true') return true;
      if (normalized == 'false') return false;
    }
  }
  return true;
});

/// Trạng thái màn hình Danh sách Tìm kiếm xe (`/r/search`) chuẩn Clean Architecture.
@immutable
final class VehicleSearchListState {
  const VehicleSearchListState({
    required this.cityCode,
    required this.cityName,
    required this.pickupAddress,
    required this.pickupAddressPresets,
    required this.pickupAtLocal,
    required this.returnAtLocal,
    required this.rentalDays24h,
    required this.viewMode,
    required this.activeQuickFilters,
    required this.sortOption,
    required this.advancedFilter,
    required this.allVehicles,
    required this.filteredVehicles,
    required this.p2pBlurRadiusMeters,
    required this.isTrustScoreLiveMode,
    this.searchQuery = '',
  });

  final String cityCode;
  final String cityName;
  final String pickupAddress;
  final List<String> pickupAddressPresets;
  final DateTime pickupAtLocal;
  final DateTime returnAtLocal;
  final int rentalDays24h;
  final VehicleSearchViewMode viewMode;
  final Set<SearchQuickFilterTag> activeQuickFilters;
  final VehicleSearchSortOption sortOption;
  final AdvancedSearchFilter advancedFilter;
  final List<VehicleSearchCardItem> allVehicles;
  final List<VehicleSearchCardItem> filteredVehicles;
  final int p2pBlurRadiusMeters;
  final bool isTrustScoreLiveMode;
  final String searchQuery;

  String get summaryPillText => formatSearchSummaryPillVi(
    pickupAddress: pickupAddress,
    pickupAtLocal: pickupAtLocal,
    returnAtLocal: returnAtLocal,
    rentalDays24h: rentalDays24h,
  );

  String get resultCountLabelVi =>
      'Tìm thấy ${filteredVehicles.length} xe trống';

  bool get hasActiveSearchQuery => searchQuery.trim().isNotEmpty;

  bool get hasAnyActiveFilters =>
      activeQuickFilters.isNotEmpty ||
      !advancedFilter.isEmpty ||
      hasActiveSearchQuery;

  int get activeAdvancedFilterCount => advancedFilter.activeCount;

  VehicleSearchListState copyWith({
    String? cityCode,
    String? cityName,
    String? pickupAddress,
    List<String>? pickupAddressPresets,
    DateTime? pickupAtLocal,
    DateTime? returnAtLocal,
    int? rentalDays24h,
    VehicleSearchViewMode? viewMode,
    Set<SearchQuickFilterTag>? activeQuickFilters,
    VehicleSearchSortOption? sortOption,
    AdvancedSearchFilter? advancedFilter,
    List<VehicleSearchCardItem>? allVehicles,
    List<VehicleSearchCardItem>? filteredVehicles,
    int? p2pBlurRadiusMeters,
    bool? isTrustScoreLiveMode,
    String? searchQuery,
  }) {
    return VehicleSearchListState(
      cityCode: cityCode ?? this.cityCode,
      cityName: cityName ?? this.cityName,
      pickupAddress: pickupAddress ?? this.pickupAddress,
      pickupAddressPresets: pickupAddressPresets ?? this.pickupAddressPresets,
      pickupAtLocal: pickupAtLocal ?? this.pickupAtLocal,
      returnAtLocal: returnAtLocal ?? this.returnAtLocal,
      rentalDays24h: rentalDays24h ?? this.rentalDays24h,
      viewMode: viewMode ?? this.viewMode,
      activeQuickFilters: activeQuickFilters ?? this.activeQuickFilters,
      sortOption: sortOption ?? this.sortOption,
      advancedFilter: advancedFilter ?? this.advancedFilter,
      allVehicles: allVehicles ?? this.allVehicles,
      filteredVehicles: filteredVehicles ?? this.filteredVehicles,
      p2pBlurRadiusMeters: p2pBlurRadiusMeters ?? this.p2pBlurRadiusMeters,
      isTrustScoreLiveMode: isTrustScoreLiveMode ?? this.isTrustScoreLiveMode,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

/// Bộ điều phối trạng thái Riverpod 3.x `.autoDispose` cho `VehicleSearchListScreen` (`/r/search`).
final class VehicleSearchListNotifier extends Notifier<VehicleSearchListState> {
  static const FilterAndSortSearchVehiclesUseCase _filterAndSortUseCase =
      FilterAndSortSearchVehiclesUseCase();
  static const ComputeTripTotalForSearchUseCase _computeTotalUseCase =
      ComputeTripTotalForSearchUseCase();

  @override
  VehicleSearchListState build() {
    final repo = ref.watch(discoveryRepositoryProvider);
    final config = ref.watch(systemConfigProvider);
    final flags = ref.watch(featureFlagsProvider);
    final trustSummary = ref.watch(vehicleSearchTrustSummaryProvider);
    final serverZeroDepositEnabled = ref.watch(
      vehicleSearchServerZeroDepositProvider,
    );

    final homeCriteria = ref.read(renterHomeNotifierProvider).criteria;
    final initialQuickFilters = _initialQuickFiltersFromHome(homeCriteria);
    final rentalDays = homeCriteria.rentalDays24h.clamp(1, 30);
    final blurRadius = config.p2pPrivacyBlurRadiusMeters > 0
        ? config.p2pPrivacyBlurRadiusMeters
        : 500;
    final minCalendarHealth = config.instantBookMinCalendarHealth > 0
        ? config.instantBookMinCalendarHealth
        : 85.0;

    final catalog = repo.getSearchVehicleCatalog(
      rentalDays24h: rentalDays,
      userZeroDepositUnlocked: trustSummary.isZeroDepositUnlocked,
      serverZeroDepositEnabled: serverZeroDepositEnabled,
      instantBookMinCalendarHealth: minCalendarHealth,
      standardDepositVnd: config.securityDepositSampleVnd.amount,
      luxuryDepositVnd: config.luxurySecurityDepositVnd.amount,
      p2pBlurRadiusMeters: blurRadius,
    );

    final filtered = _filterAndSortUseCase.execute(
      vehicles: catalog,
      cityCode: homeCriteria.cityCode,
      activeQuickFilters: initialQuickFilters,
      advancedFilter: AdvancedSearchFilter.empty,
      sortOption: VehicleSearchSortOption.bestMatch,
      rentalDays24h: rentalDays,
    );

    return VehicleSearchListState(
      cityCode: homeCriteria.cityCode,
      cityName: homeCriteria.cityName,
      pickupAddress: homeCriteria.pickupAddress,
      pickupAddressPresets: repo.getPickupAddressPresets(homeCriteria.cityCode),
      pickupAtLocal: homeCriteria.pickupAtLocal,
      returnAtLocal: homeCriteria.returnAtLocal,
      rentalDays24h: rentalDays,
      viewMode: VehicleSearchViewMode.list,
      activeQuickFilters: Set<SearchQuickFilterTag>.unmodifiable(
        initialQuickFilters,
      ),
      sortOption: VehicleSearchSortOption.bestMatch,
      advancedFilter: AdvancedSearchFilter.empty,
      allVehicles: catalog,
      filteredVehicles: filtered,
      p2pBlurRadiusMeters: blurRadius,
      isTrustScoreLiveMode: flags.isTrustScoreLive,
    );
  }

  Set<SearchQuickFilterTag> _initialQuickFiltersFromHome(
    SearchFilterCriteria criteria,
  ) {
    if (criteria.serviceMode == ServiceMode.ev ||
        criteria.activeQuickFilter == QuickFilterTag.ev) {
      return const <SearchQuickFilterTag>{SearchQuickFilterTag.ev};
    }
    return switch (criteria.activeQuickFilter) {
      QuickFilterTag.zeroDeposit => const <SearchQuickFilterTag>{
        SearchQuickFilterTag.zeroDeposit,
      },
      QuickFilterTag.instantBook => const <SearchQuickFilterTag>{
        SearchQuickFilterTag.instantBook,
      },
      QuickFilterTag.sevenSeats => const <SearchQuickFilterTag>{
        SearchQuickFilterTag.sevenSeats,
      },
      QuickFilterTag.under600k => const <SearchQuickFilterTag>{
        SearchQuickFilterTag.under600k,
      },
      QuickFilterTag.nearbyUnder2Km ||
      QuickFilterTag.ev ||
      null => const <SearchQuickFilterTag>{SearchQuickFilterTag.nearbyUnder2Km},
    };
  }

  void setViewMode(VehicleSearchViewMode mode) {
    if (state.viewMode == mode) {
      return;
    }
    state = state.copyWith(viewMode: mode);
  }

  void setSearchQuery(String query) {
    if (state.searchQuery == query) {
      return;
    }
    _rebuildVisibleVehicles(searchQuery: query);
  }

  void clearSearchQuery() {
    if (state.searchQuery.isEmpty) {
      return;
    }
    _rebuildVisibleVehicles(searchQuery: '');
  }

  void toggleQuickFilter(SearchQuickFilterTag tag) {
    final nextSet = Set<SearchQuickFilterTag>.from(state.activeQuickFilters);
    if (!nextSet.remove(tag)) {
      nextSet.add(tag);
    }
    _rebuildVisibleVehicles(
      activeQuickFilters: Set<SearchQuickFilterTag>.unmodifiable(nextSet),
    );
  }

  void selectSortOption(VehicleSearchSortOption option) {
    if (state.sortOption == option) {
      return;
    }
    _rebuildVisibleVehicles(sortOption: option);
  }

  void applyAdvancedFilter(AdvancedSearchFilter filter) {
    _rebuildVisibleVehicles(advancedFilter: filter);
  }

  void resetAdvancedFilter() {
    _rebuildVisibleVehicles(advancedFilter: AdvancedSearchFilter.empty);
  }

  void clearAllFilters() {
    _rebuildVisibleVehicles(
      activeQuickFilters: const <SearchQuickFilterTag>{},
      advancedFilter: AdvancedSearchFilter.empty,
      searchQuery: '',
    );
  }

  void updateLocationAndDuration({String? pickupAddress, int? rentalDays24h}) {
    final nextAddress =
        (pickupAddress != null && pickupAddress.trim().isNotEmpty)
        ? pickupAddress.trim()
        : state.pickupAddress;
    final nextDays = (rentalDays24h ?? state.rentalDays24h).clamp(1, 30);
    final pickup = state.pickupAtLocal;
    final nextReturn = DateTime(
      pickup.year,
      pickup.month,
      pickup.day + nextDays,
      18,
      0,
    );

    final updatedCatalog = _computeTotalUseCase.applyTripDuration(
      vehicles: state.allVehicles,
      rentalDays24h: nextDays,
    );

    // Đồng bộ hai chiều về Trang chủ Khách thuê.
    final homeNotifier = ref.read(renterHomeNotifierProvider.notifier);
    if (nextAddress != state.pickupAddress) {
      homeNotifier.updatePickupAddress(nextAddress);
    }
    if (nextDays != state.rentalDays24h) {
      homeNotifier.selectRentalDurationDays(nextDays);
    }

    _rebuildVisibleVehicles(
      pickupAddress: nextAddress,
      returnAtLocal: nextReturn,
      rentalDays24h: nextDays,
      allVehicles: updatedCatalog,
    );
  }

  void _rebuildVisibleVehicles({
    String? pickupAddress,
    DateTime? returnAtLocal,
    int? rentalDays24h,
    Set<SearchQuickFilterTag>? activeQuickFilters,
    VehicleSearchSortOption? sortOption,
    AdvancedSearchFilter? advancedFilter,
    List<VehicleSearchCardItem>? allVehicles,
    String? searchQuery,
  }) {
    final nextQuick = activeQuickFilters ?? state.activeQuickFilters;
    final nextSort = sortOption ?? state.sortOption;
    final nextAdvanced = advancedFilter ?? state.advancedFilter;
    final nextDays = rentalDays24h ?? state.rentalDays24h;
    final nextCatalog = allVehicles ?? state.allVehicles;
    final nextSearchQuery = searchQuery ?? state.searchQuery;

    final filtered = _filterAndSortUseCase.execute(
      vehicles: nextCatalog,
      cityCode: state.cityCode,
      activeQuickFilters: nextQuick,
      advancedFilter: nextAdvanced,
      sortOption: nextSort,
      rentalDays24h: nextDays,
      searchQuery: nextSearchQuery,
    );

    state = state.copyWith(
      pickupAddress: pickupAddress,
      returnAtLocal: returnAtLocal,
      rentalDays24h: nextDays,
      activeQuickFilters: nextQuick,
      sortOption: nextSort,
      advancedFilter: nextAdvanced,
      allVehicles: nextCatalog,
      filteredVehicles: filtered,
      searchQuery: nextSearchQuery,
    );
  }
}

final vehicleSearchListNotifierProvider =
    NotifierProvider.autoDispose<
      VehicleSearchListNotifier,
      VehicleSearchListState
    >(VehicleSearchListNotifier.new);
