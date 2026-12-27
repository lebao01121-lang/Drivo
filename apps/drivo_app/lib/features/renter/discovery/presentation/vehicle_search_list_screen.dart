import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../application/vehicle_search_list_notifier.dart';
import '../domain/discovery_entities.dart';
import 'widgets/search_embedded_map_view.dart';
import 'widgets/search_filter_and_sort_sheets.dart';
import 'widgets/search_quick_filter_bar.dart';
import 'widgets/search_result_sort_bar.dart';
import 'widgets/search_summary_app_bar.dart';
import 'widgets/search_view_mode_toggle.dart';
import 'widgets/vehicle_full_width_card.dart';

/// Màn hình Danh sách Tìm kiếm xe Material 3 (`/r/search`):
/// - Thanh tóm tắt tìm kiếm + sửa nhanh địa điểm/số ngày khối 24h + lọc nâng cao đa lớp,
/// - Ô tìm kiếm từ khóa trực tiếp chuẩn nhận diện DRIVO đồng bộ hai chiều với bộ lọc,
/// - Thanh chuyển đổi chế độ xem `Danh sách` | `Bản đồ` giữ nguyên bộ lọc,
/// - 7 chip lọc nhanh cuộn ngang cắt gọn (`Clip.hardEdge`) trong khung màn hình,
/// - Bộ đếm xe trống & menu sắp xếp thời gian thực,
/// - Danh sách thẻ xe dọc toàn chiều rộng hiển thị giá All-in 2 lớp (`giá/ngày` + `Tổng N ngày`)
///   và nút nổi viên thuốc `Bản đồ` ở giữa đáy khi ở chế độ danh sách.
class VehicleSearchListScreen extends ConsumerStatefulWidget {
  const VehicleSearchListScreen({super.key});

  @override
  ConsumerState<VehicleSearchListScreen> createState() =>
      _VehicleSearchListScreenState();
}

class _VehicleSearchListScreenState
    extends ConsumerState<VehicleSearchListScreen> {
  late final TextEditingController _searchController;
  late final FocusNode _searchFocusNode;

  @override
  void initState() {
    super.initState();
    final initialQuery = ref
        .read(vehicleSearchListNotifierProvider)
        .searchQuery;
    _searchController = TextEditingController(text: initialQuery);
    _searchFocusNode = FocusNode();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _handleBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go('/r/explore');
      }
      return;
    }
    Navigator.of(context).maybePop();
  }

  void _openVehicleDetail(BuildContext context, VehicleSearchCardItem vehicle) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push('/r/vehicles/${vehicle.id}'));
    }
  }

  void _handleClearSearchQuery(VehicleSearchListNotifier notifier) {
    if (_searchController.text.isNotEmpty) {
      _searchController.clear();
    }
    notifier.clearSearchQuery();
  }

  Future<void> _openQuickEditSheet(
    BuildContext context,
    VehicleSearchListState state,
  ) async {
    _searchFocusNode.unfocus();
    final result = await showQuickLocationAndDurationSheet(
      context,
      currentAddress: state.pickupAddress,
      addressPresets: state.pickupAddressPresets,
      selectedDays: state.rentalDays24h,
    );
    if (result != null && mounted) {
      ref
          .read(vehicleSearchListNotifierProvider.notifier)
          .updateLocationAndDuration(
            pickupAddress: result.pickupAddress,
            rentalDays24h: result.rentalDays24h,
          );
    }
  }

  Future<void> _openAdvancedFilterSheet(
    BuildContext context,
    VehicleSearchListState state,
  ) async {
    _searchFocusNode.unfocus();
    final result = await showAdvancedSearchFilterSheet(
      context,
      currentFilter: state.advancedFilter,
    );
    if (result != null && mounted) {
      ref
          .read(vehicleSearchListNotifierProvider.notifier)
          .applyAdvancedFilter(result);
    }
  }

  Future<void> _openSortSheet(
    BuildContext context,
    VehicleSearchListState state,
  ) async {
    _searchFocusNode.unfocus();
    final selected = await showSearchSortSheet(
      context,
      currentSort: state.sortOption,
    );
    if (selected != null && mounted) {
      ref
          .read(vehicleSearchListNotifierProvider.notifier)
          .selectSortOption(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(
      vehicleSearchListNotifierProvider.select((s) => s.searchQuery),
      (_, nextQuery) {
        if (_searchController.text != nextQuery) {
          _searchController.value = TextEditingValue(
            text: nextQuery,
            selection: TextSelection.collapsed(offset: nextQuery.length),
          );
        }
      },
    );

    final state = ref.watch(vehicleSearchListNotifierProvider);
    final notifier = ref.read(vehicleSearchListNotifierProvider.notifier);
    final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoSearchTokens.surfaceWhite,
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton:
            state.viewMode == VehicleSearchViewMode.list && !isKeyboardOpen
            ? _FloatingMapPillButton(
                onTap: () => notifier.setViewMode(VehicleSearchViewMode.map),
              )
            : null,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SearchSummaryAppBar(
                summaryText: state.summaryPillText,
                activeAdvancedFilterCount: state.activeAdvancedFilterCount,
                onTapBack: () => _handleBack(context),
                onTapEditSummary: () =>
                    unawaited(_openQuickEditSheet(context, state)),
                onTapAdvancedFilter: () =>
                    unawaited(_openAdvancedFilterSheet(context, state)),
                keywordController: _searchController,
                keywordFocusNode: _searchFocusNode,
                searchQuery: state.searchQuery,
                onSearchQueryChanged: notifier.setSearchQuery,
                onClearSearchQuery: () => _handleClearSearchQuery(notifier),
              ),
              SearchViewModeToggle(
                viewMode: state.viewMode,
                onChanged: notifier.setViewMode,
              ),
              SearchQuickFilterBar(
                activeFilters: state.activeQuickFilters,
                onToggleFilter: notifier.toggleQuickFilter,
              ),
              SearchResultSortBar(
                resultCountLabel: state.resultCountLabelVi,
                sortOption: state.sortOption,
                onTapSort: () => unawaited(_openSortSheet(context, state)),
              ),
              Expanded(
                child: state.viewMode == VehicleSearchViewMode.map
                    ? SearchEmbeddedMapView(
                        vehicles: state.filteredVehicles,
                        blurRadiusMeters: state.p2pBlurRadiusMeters,
                        onTapVehicle: (vehicle) =>
                            _openVehicleDetail(context, vehicle),
                        onClearFilters: notifier.clearAllFilters,
                      )
                    : state.filteredVehicles.isEmpty
                    ? _SearchEmptyStateView(
                        searchQuery: state.searchQuery,
                        hasOtherActiveFilters:
                            state.activeQuickFilters.isNotEmpty ||
                            !state.advancedFilter.isEmpty,
                        onClearSearchQuery: () =>
                            _handleClearSearchQuery(notifier),
                        onClearFilters: notifier.clearAllFilters,
                      )
                    : ListView.separated(
                        key: const Key('search_vehicle_list_view'),
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 84),
                        itemCount: state.filteredVehicles.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          final vehicle = state.filteredVehicles[index];
                          return VehicleFullWidthCard(
                            vehicle: vehicle,
                            onTap: () => _openVehicleDetail(context, vehicle),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingMapPillButton extends StatelessWidget {
  const _FloatingMapPillButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x3300A9C6),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: DrivoSearchTokens.electricTeal,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          key: const Key('search_floating_map_fab'),
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: const SizedBox(
            height: 40,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.map_outlined,
                    size: 18,
                    color: DrivoSearchTokens.surfaceWhite,
                  ),
                  SizedBox(width: 7),
                  Text(
                    'Bản đồ',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: DrivoSearchTokens.surfaceWhite,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchEmptyStateView extends StatelessWidget {
  const _SearchEmptyStateView({
    required this.searchQuery,
    required this.hasOtherActiveFilters,
    required this.onClearSearchQuery,
    required this.onClearFilters,
  });

  final String searchQuery;
  final bool hasOtherActiveFilters;
  final VoidCallback onClearSearchQuery;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final trimmedQuery = searchQuery.trim();
    final isKeywordEmpty = trimmedQuery.isNotEmpty;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 92),
        child: Container(
          key: const Key('search_empty_state'),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: DrivoSearchTokens.searchPillBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: DrivoSearchTokens.cardBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (isKeywordEmpty)
                Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(
                    color: DrivoSearchTokens.activeChipBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.search_off_rounded,
                    size: 28,
                    color: DrivoSearchTokens.electricTealDark,
                  ),
                )
              else
                const Icon(
                  Icons.directions_car_outlined,
                  size: 40,
                  color: DrivoSearchTokens.mutedGray,
                ),
              const SizedBox(height: 10),
              Text(
                isKeywordEmpty
                    ? 'Không tìm thấy xe khớp "$trimmedQuery"'
                    : 'Không tìm thấy xe phù hợp bộ lọc hiện tại',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: DrivoSearchTokens.deepNavy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isKeywordEmpty
                    ? (hasOtherActiveFilters
                          ? 'Hãy thử xóa từ khóa tìm kiếm hoặc đặt lại bộ lọc để xem toàn bộ xe trống sẵn sàng.'
                          : 'Hãy thử từ khóa khác như tên xe, hãng xe, số chỗ, quận hoặc xóa từ khóa tìm kiếm.')
                    : 'Hãy thử nới lỏng điều kiện lọc hoặc xóa bộ lọc để xem toàn bộ xe trống sẵn sàng gần bạn.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: DrivoSearchTokens.bodySlate,
                ),
              ),
              const SizedBox(height: 14),
              if (isKeywordEmpty)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    FilledButton(
                      key: const Key('search_empty_clear_keyword_btn'),
                      onPressed: onClearSearchQuery,
                      style: FilledButton.styleFrom(
                        backgroundColor: DrivoSearchTokens.electricTeal,
                        foregroundColor: DrivoSearchTokens.surfaceWhite,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                      ),
                      child: const Text(
                        'Xóa từ khóa tìm kiếm',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    OutlinedButton(
                      key: const Key('search_clear_filters_btn'),
                      onPressed: onClearFilters,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: DrivoSearchTokens.deepNavy,
                        side: const BorderSide(
                          color: DrivoSearchTokens.outlineBorder,
                        ),
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                      ),
                      child: const Text(
                        'Đặt lại bộ lọc',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                )
              else
                FilledButton(
                  key: const Key('search_clear_filters_btn'),
                  onPressed: onClearFilters,
                  style: FilledButton.styleFrom(
                    backgroundColor: DrivoSearchTokens.electricTeal,
                    foregroundColor: DrivoSearchTokens.surfaceWhite,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 10,
                    ),
                  ),
                  child: const Text(
                    'Xóa bộ lọc',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
